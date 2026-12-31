--------------------------- MODULE coag_campaign ---------------------------
(*
  TLA+ model of coag's multi-worker campaign round (CAM-03, CAM-07).

  Modelled from coag/campaign/campaign.blood:
    run                        resolves `workers`, plans a round of `planned`
                               trials, builds `specs[0..planned)` and calls
                               `std.tasks.run_workers` with `worker_slice`.
    worker_slice               worker w gets the contiguous slice
                               [w*n/workers, (w+1)*n/workers) of the planned
                               trial indices. Loop top: break when
                               `stop_on_failure /\ cancel.is_cancelled()`;
                               run trial; `saw_cancel = stop_on_failure
                               /\ cancel.is_cancelled()` after the trial
                               (counted in `overlapped`); append the result;
                               on a failing trial with `!saw_cancel` call
                               `cancel.cancel()`.
    run (multi-worker merge)   after all workers join, the slices are merged
                               in worker order: every failed result goes
                               through `handle_failure`, which keeps one
                               canonical witness per (failure key, top-8 edge
                               signature) — the witness set is the result's
                               failing indices as seen by the merge.

  Shape: Workers = {0, 1} and N = 4 planned trials 0..3, so slices are
  [0,2) and [2,4). A trial index either reports the failure in FailAt or
  passes. Each trial is split into Start (loop top / in flight) and Finish
  (result appended, cancel possibly raised), because the race that matters
  is a trial that started before another worker raised the cancel token and
  finishes after it.

  Guards (TRUE in the main config; each mutant config switches one off and
  TLC must find a counterexample):
    Advance       TRUE: the worker moves on after a trial (mutant: re-runs
                        the last index of its slice).
    KeepFailing   TRUE: a failing trial's result is appended (mutant: the
                        failing result is dropped before the merge).
    CancelOnPass  FALSE: only a failing trial raises the token (mutant: a
                        passing trial also cancels).
    ShareCancel   TRUE: a failure sets the shared cancel token (mutant: the
                        worker only stops itself, the token stays clear).
    LoopStops     TRUE: the loop top honours the token (mutant: the worker
                        keeps executing its whole slice after cancellation).
    SkipLastMerge TRUE: the merge reads every worker's slice (mutant: the
                        highest worker's slice is not merged).
    ExitEnabled   TRUE: a finished or cancelled worker leaves the loop (mutant:
                        the worker never becomes done, so the merge never runs).

  Liveness: LiveSpec adds weak fairness for every enabled step; Terminated
  (<>merged) is checked in the `live` config, and the `mutant-live-stalled`
  config (ExitEnabled = FALSE) starves the merge: the workers finish their
  slices but never leave the loop, so Merge is never enabled.

  Invariants: Partition (each planned index executes at most once),
  SlicesContain (a worker only executes indices of its own slice),
  CancelOnlyAfterFailure, StopAfterFailure, OverlapBounded (at most one
  trial per worker finishes after the token is raised), MergeSeesFailure,
  AllExecuted (with stop_on_failure off, every planned index executes).

  Bounds: 2 workers, 4 trials, one failure site per config.
*)
EXTENDS Naturals, FiniteSets

CONSTANTS
  Workers,        \* worker ids, e.g. {0, 1}
  N,              \* planned trial count (indices 0..N-1)
  FailAt,         \* subset of 0..N-1 whose trial reports a failure
  StopOnFailure,  \* options.stop_on_failure
  Advance,        \* TRUE: worker advances past a finished trial
  KeepFailing,    \* TRUE: a failing result is appended
  CancelOnPass,   \* FALSE: only a failing trial raises the token
  ShareCancel,    \* TRUE: a failure sets the shared cancel token
  LoopStops,      \* TRUE: the loop top honours the cancel token
  SkipLastMerge,  \* TRUE: the merge reads every worker's slice
  ExitEnabled     \* TRUE: a worker leaves its slice when done or cancelled

W == Cardinality(Workers)
Lo(w) == (w * N) \div W
Hi(w) == ((w + 1) * N) \div W
Idx == 0 .. N - 1
Top == CHOOSE w \in Workers : \A v \in Workers : v <= w

VARIABLES
  next,          \* [Workers -> 0..N], next trial index to start
  phase,         \* [Workers -> {"idle","running","done"}]
  cur,           \* [Workers -> 0..N], index in flight
  done,          \* [Workers -> SUBSET Idx], appended results
  failDone,      \* [Workers -> SUBSET Idx], executed failing trials
  overlaps,      \* [Workers -> 0..2], trials finished after the token
  cancelled,     \* BOOLEAN, the shared cancel token
  times,         \* [Idx -> 0..2], executions per planned index
  merged,        \* BOOLEAN, the merge has run
  mergedFailures \* SUBSET Idx, failure witnesses the merge recorded

vars == <<next, phase, cur, done, failDone, overlaps, cancelled, times,
          merged, mergedFailures>>

TypeOK ==
  /\ next \in [Workers -> 0..N]
  /\ phase \in [Workers -> {"idle", "running", "done"}]
  /\ cur \in [Workers -> 0..N]
  /\ done \in [Workers -> SUBSET Idx]
  /\ failDone \in [Workers -> SUBSET Idx]
  /\ overlaps \in [Workers -> 0..2]
  /\ cancelled \in BOOLEAN
  /\ times \in [Idx -> 0..2]
  /\ merged \in BOOLEAN
  /\ mergedFailures \in SUBSET Idx

Init ==
  /\ next = [w \in Workers |-> Lo(w)]
  /\ phase = [w \in Workers |-> "idle"]
  /\ cur = [w \in Workers |-> 0]
  /\ done = [w \in Workers |-> {}]
  /\ failDone = [w \in Workers |-> {}]
  /\ overlaps = [w \in Workers |-> 0]
  /\ cancelled = FALSE
  /\ times = [i \in Idx |-> 0]
  /\ merged = FALSE
  /\ mergedFailures = {}

Start(w) ==
  /\ phase[w] = "idle"
  /\ next[w] < Hi(w)
  /\ ~(StopOnFailure /\ LoopStops /\ cancelled)
  /\ phase' = [phase EXCEPT ![w] = "running"]
  /\ cur' = [cur EXCEPT ![w] = next[w]]
  /\ UNCHANGED <<next, done, failDone, overlaps, cancelled, times,
                 merged, mergedFailures>>

Finish(w) ==
  LET i == cur[w]
      saw == StopOnFailure /\ cancelled
      failed == i \in FailAt
  IN /\ phase[w] = "running"
     /\ phase' = [phase EXCEPT ![w] = "idle"]
     /\ next' = [next EXCEPT ![w] =
                   IF Advance \/ i /= Hi(w) - 1 THEN i + 1 ELSE i]
     /\ done' = [done EXCEPT ![w] =
                   IF KeepFailing \/ ~failed THEN done[w] \cup {i}
                   ELSE done[w]]
     /\ failDone' = [failDone EXCEPT ![w] =
                       IF failed THEN failDone[w] \cup {i} ELSE failDone[w]]
     /\ overlaps' = [overlaps EXCEPT ![w] =
                       IF saw /\ overlaps[w] < 2 THEN overlaps[w] + 1
                       ELSE overlaps[w]]
     /\ times' = [times EXCEPT ![i] =
                    IF times[i] < 2 THEN times[i] + 1 ELSE times[i]]
     /\ cancelled' = (cancelled
                       \/ (StopOnFailure
                           /\ ((failed /\ ~saw /\ ShareCancel)
                                \/ (~failed /\ CancelOnPass))))
     /\ UNCHANGED <<cur, merged, mergedFailures>>

LoopExit(w) ==
  /\ ExitEnabled
  /\ phase[w] = "idle"
  /\ (next[w] >= Hi(w) \/ (StopOnFailure /\ LoopStops /\ cancelled))
  /\ phase' = [phase EXCEPT ![w] = "done"]
  /\ UNCHANGED <<next, cur, done, failDone, overlaps, cancelled, times,
                 merged, mergedFailures>>

Merge ==
  /\ ~merged
  /\ \A w \in Workers : phase[w] = "done"
  /\ merged' = TRUE
  /\ mergedFailures' =
       LET ws == IF SkipLastMerge THEN Workers \ {Top} ELSE Workers
       IN { i \in Idx : \E w \in ws : i \in (done[w] \cap FailAt) }
  /\ UNCHANGED <<next, phase, cur, done, failDone, overlaps, cancelled, times>>

Next ==
  \/ \E w \in Workers : Start(w)
  \/ \E w \in Workers : Finish(w)
  \/ \E w \in Workers : LoopExit(w)
  \/ Merge
  \/ merged /\ UNCHANGED vars

Spec == Init /\ [][Next]_vars

StartStep == \E w \in Workers : Start(w)
FinishStep == \E w \in Workers : Finish(w)
ExitStep == \E w \in Workers : LoopExit(w)

Fairness ==
  /\ WF_vars(StartStep)
  /\ WF_vars(FinishStep)
  /\ WF_vars(ExitStep)
  /\ WF_vars(Merge)

LiveSpec == Init /\ [][Next]_vars /\ Fairness

Terminated == <>merged

Partition == \A i \in Idx : times[i] <= 1

SlicesContain == \A w \in Workers : \A i \in done[w] : i >= Lo(w) /\ i < Hi(w)

CancelOnlyAfterFailure ==
  cancelled => \E w \in Workers : failDone[w] /= {}

StopAfterFailure ==
  (\E w \in Workers : failDone[w] /= {}) => (~StopOnFailure \/ cancelled)

OverlapBounded == \A w \in Workers : overlaps[w] <= 1

MergeSeesFailure ==
  merged =>
    ((\E w \in Workers : failDone[w] /= {}) => mergedFailures /= {})

AllExecuted ==
  (~StopOnFailure /\ merged) => (\A i \in Idx : times[i] = 1)

=============================================================================
