# TLA+ model — multi-worker campaign round

`coag.campaign.run` splits one planned round across `workers` tasks: each worker gets a
contiguous slice of the planned trial indices, runs its slice, and raises the shared
cancel token on the first failure when `stop_on_failure` is set; the slices are merged
after every worker joins. That is the one part of the campaign whose safety is a claim
about interleavings — a trial that started before another worker cancelled, the accounting
of those overlapped trials, and whether the failure the cancel was raised for survives the
merge. `specs/coag_campaign.tla` is a bounded TLA+ model of that protocol, checked by
TLC (sTLA+ v1.14.0, no JVM).

| File | Role |
|---|---|
| `specs/coag_campaign.tla` | model: `Workers = {0, 1}`, `N = 4` planned trial indices, slices `[0,2)` and `[2,4)`, `FailAt` the indices whose trial reports a failure; actions `Start(w)`, `Finish(w)`, `LoopExit(w)`, `Merge` |
| `specs/coag_campaign.cfg` | main config: `stop_on_failure` on, `FailAt = {1}`, all guards on |
| `specs/coag_campaign-nostop.cfg` | second `ok` config: `StopOnFailure = FALSE`, `FailAt = {1, 3}` — every planned trial executes exactly once |
| `specs/coag_campaign-mutant-slice-repeat.cfg` | mutant: `Advance = FALSE` — a worker re-runs the last index of its slice → `Partition` violated |
| `specs/coag_campaign-mutant-cancel-pass.cfg` | mutant: `CancelOnPass = TRUE` — a passing trial raises the token → `CancelOnlyAfterFailure` violated |
| `specs/coag_campaign-mutant-no-share.cfg` | mutant: `ShareCancel = FALSE` — the failing worker stops alone, the token stays clear → `StopAfterFailure` violated |
| `specs/coag_campaign-mutant-loop-ignores-cancel.cfg` | mutant: `LoopStops = FALSE` — the loop top ignores the token and the worker walks its whole slice → `OverlapBounded` violated |
| `specs/coag_campaign-mutant-drop-failing.cfg` | mutant: `KeepFailing = FALSE` — the failing result is not appended → `MergeSeesFailure` violated |
| `specs/coag_campaign-mutant-skip-last-merge.cfg` | mutant: `SkipLastMerge = TRUE` — the highest worker's slice never reaches the merge (`FailAt = {3}`) → `MergeSeesFailure` violated |
| `specs/coag_campaign-live.cfg` | liveness: `SPECIFICATION LiveSpec` (weak fairness on every enabled step) + `PROPERTY Terminated` (`<>merged`) |
| `specs/coag_campaign-mutant-live-stalled.cfg` | liveness mutant: `ExitEnabled = FALSE` — the workers finish their slices but never leave the loop, so `Merge` is never enabled → `Terminated` violated |
| `specs/tla.runs` | manifest: 3 `ok` runs and 7 mutant `violation` runs |
| `specs/trace.map` | maps each model action to the Blood step it stands for (`Action<TAB>template with {param}`) |
| `specs/traces/coag-skip-last-merge.trace.md` | worked example: the `mutant-skip-last-merge` counterexample as a step table |
| `specs/traces/coag-skip-last-merge_test.blood` | draft Blood test skeleton replayed from that trace (not compiled) |
| `tools/tla/trace.sh`, `tools/tla/trace2blood.py` | counterexample → trace table (+ draft test) converter |
| `tools/tla/tlc.sh` | pinned sTLA+ v1.14.0 runner (downloads once into `STLA_HOME`, checks sha256 for macOS arm64 and Linux x86_64/arm64) |
| `tools/tla/gate.sh` | gate: runs every `specs/tla.runs` line, fails on zero work, requires a passing `ok` run and a failing `violation` run, writes `--json gates/TLA1.json` |
| `gates/TLA1.json` | gate record |

## Run

```sh
tools/tla/gate.sh                                  # exit 0 when every verdict matches
tools/tla/gate.sh --json gates/TLA1.json           # regenerate the gate record
tools/tla/tlc.sh specs/coag_campaign.tla specs/coag_campaign.cfg   # one config directly
```

The gate fails on zero work: a config that generates no states fails, the manifest must
contain at least one `ok` and one `violation` run, and every run must match its expected
verdict.

## What is modelled

One round of `coag.campaign.run` with `workers` tasks:

- the planned trial indices `0 .. N-1` are partitioned into contiguous slices
  `[w*N/workers, (w+1)*N/workers)`, the same arithmetic as `worker_slice`
  (`lo = worker * n / workers`, `hi = (worker + 1) * n / workers`);
- a worker's loop top breaks when `stop_on_failure` and the shared cancel token is set
  (`LoopExit`), otherwise it starts the next index of its slice (`Start`);
- completing a trial (`Finish`) appends the result to the slice (`done[w]`), records a
  failing trial in `failDone[w]`, samples `saw_cancel = stop_on_failure &&
  cancel.is_cancelled()` **after** the trial and counts it in `overlaps[w]`, and raises
  the shared token when the trial failed, `stop_on_failure` is set and `saw_cancel` was
  false — the `if has_failure && stop_on_failure && !saw_cancel { cancel.cancel() }` line
  of `worker_slice`;
- after every worker is `done`, `Merge` records the failure witnesses the merge saw:
  every failing result in the merged slices. This is `handle_failure` / `put_failure`'s
  `Store.kept(failure, sig)` dedup reduced to "which failing indices reached the merge".

Splitting a trial into `Start` and `Finish` is what makes the cancellation race visible: a
trial can start while the token is clear and finish after another worker raised it. That
is exactly the trial `overlapped` counts.

State: `next`, `phase`, `cur` (per worker), `done` and `failDone` (per worker sets of
indices), `overlaps` (per worker), `cancelled` (the shared token), `times` (executions per
planned index), `merged`, `mergedFailures`.

## Invariants

| Invariant | Statement | Why it matters |
|---|---|---|
| `TypeOK` | all variables in their bounded domains | model sanity |
| `Partition` | every planned index executes at most once (`times[i] <= 1`) | slices never overlap, no trial runs twice |
| `SlicesContain` | a worker's executed indices lie in its own slice | the slice arithmetic is respected |
| `CancelOnlyAfterFailure` | `cancelled` implies some executed trial failed | the token is only ever raised for a real failure |
| `StopAfterFailure` | an executed failure under `stop_on_failure` implies `cancelled` | the first failure is never left local to one worker |
| `OverlapBounded` | at most one trial per worker finishes after the token is raised | the waste of a cancel is bounded by one in-flight trial per worker |
| `MergeSeesFailure` | when the merge has run and a failure was executed, `mergedFailures` is non-empty | the failure the cancel was raised for is not lost in the merge (CAM-07 witness stability) |
| `AllExecuted` | with `stop_on_failure` off, every planned index executes exactly once | worker-count independence of the trial set under `stop_on_failure = false` (CAM-03) |

`CAM-03` (same seed and options give the same failure set at any worker count) and `CAM-07`
(recorded witnesses replay to the same FailureId) get bounded T2 evidence from the two `ok`
configs plus the mutant pins; neither INV entry changes tier here.

## Liveness

`LiveSpec` is `Init /\ [][Next]_vars` plus weak fairness on the four enabled steps
(`StartStep`, `FinishStep`, `ExitStep`, `Merge`); `Terminated == <>merged`. The `live`
config holds: under a fair schedule every worker leaves its slice (cancelled or finished)
and the merge runs. The `mutant-live-stalled` config sets `ExitEnabled = FALSE` so the
loop never exits and `Merge` is never enabled; TLC reports `Temporal property Terminated
was violated` — the merge cannot be starved by a worker that stops making progress.

## What is not modelled

- Timing (`max_secs`, `exec_timeout_ns`), coverage edge maps and the corpus store: budget
  bounds and the edge novelty bookkeeping are tested in `gates/g18.blood`, `gates/g35.blood`.
- The seed algebra and the deterministic tape: `trial_seed` / `worker_seed` are tested in
  `gates/g9.blood`; the model treats a trial as atomic with an outcome drawn from `FailAt`.
- Round planning (`fit.plan_round`, `round_picks`) and the fitness energy split: the model
  starts from a fixed planned index list, which is what `worker_slice` receives.

## Reading a counterexample

A mutant trace is short: `Start(0)`, `Finish(0)`, `Start(0)`, `Finish(0)` for
`mutant-slice-repeat` shows index 1 executed twice; the `mutant-loop-ignores-cancel` trace
shows worker 1 finishing indices 2 and 3 with `overlaps[1] = 2`. `tools/tla/trace.sh` in the
kit can turn a saved TLC trace into a `docs` step list and a `_test.blood` draft when a
mutant regression needs a replayable pin.

## Replaying a counterexample

The `mutant-skip-last-merge` counterexample is committed as a step table: worker 1 runs
trial 2 (passes), trial 3 (fails and raises the token), both workers leave the loop, the
merge runs and `MergeSeesFailure` is violated because the mutant skipped the highest
worker's slice. Regenerate it with:

```sh
tools/tla/trace.sh specs/coag_campaign.tla specs/coag_campaign-mutant-skip-last-merge.cfg \
  --map specs/trace.map --name coag-skip-last-merge --save
```

`trace.sh` runs the pinned TLC with `-dumpTrace json` in a scratch copy (nothing is
written into the repo), then `trace2blood.py` writes into `specs/traces/`:

- `coag-skip-last-merge.trace.md` — one row per step (`#`, action, parameters, the
  variables that changed before -> after) plus the violated invariant;
- `coag-skip-last-merge_test.blood` — a draft test skeleton: `test "tla trace
  coag-skip-last-merge"`, one `// step i: Action(args)` per step with the mapped Blood
  call from `specs/trace.map` (a comment here: the round's steps are `worker_slice` /
  `run` internals, not standalone calls). It is not compiled.
