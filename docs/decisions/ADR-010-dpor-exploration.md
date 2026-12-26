# ADR-010 — DPOR exploration over owned primitives (`Mode.Dpor`)

Status: accepted (R3b, lane `sched`). Consumers: `coag.sched` race campaigns (R15, ADR-013),
`coag.examples`, tests and gates.

## Context

R3b asks for access sets on `coag.sched`'s owned primitives, vector-clock happens-before from the
recorded trace, sleep sets, and a `Mode.Dpor` that explores distinct equivalence classes instead
of all interleavings. The R3 scheduler is a re-run loop: every schedule step re-enters the body
closure from the start and advances one fiber by one operation, driven by draws off a single
`std.Tape`. DPOR needs to (a) see read/write accesses, which only the owned primitives can report,
and (b) enumerate schedules deterministically, which a tape-driven PCT cannot.

## Decision

- One entry point, `coag.sched.explore<R>(plan, body, visit) -> Dpor`. `plan.mode` selects the
  enumeration: `.Pct` sweeps seeds `0, 1, 2, …` (one complete interleaving per quiescent seed run,
  the same `run_report` schedule R3 shipped); `.Dpor` runs a sleep-set depth-first walk over fiber
  choice prefixes. `visit(choices, result)` is called once per complete interleaving and returning
  `false` stops the search; the exploration budget is the caller's (how many leaves it accepts).
- `Dpor` reports what the walk spent: `complete` (leaves visited), `truncated` (executions cut by
  the per-execution `plan.steps` budget), `pruned` (choices a sleep set skipped), `races`
  (reversal candidates the trace's clocks exposed), `runs` and `steps`.
- Access sets: each owned primitive records `(object, read|write)` for every live operation —
  `Cell.get` reads, `Cell.set` writes, `Chan.send`/`Chan.recv` and `Lock.lock`/`Lock.unlock` write.
  Object ids are assigned lazily at first touch from a per-execution counter (so the k-th first
  touch of an execution names the same object in every execution sharing that prefix); ids live
  on the primitive and are never reset, so a collision can only coarsen dependence.
- Happens-before: `Trace.clocks` builds vector clocks over the recorded trace from program order
  plus every conflicting access; `Trace.races` counts reversal candidates (a transition and the
  last conflicting transition before it by another fiber, with no transition of its own fiber in
  between).
- Sleep sets: at a choice point every runnable fiber is tried unless it sleeps; taking fiber `t`
  keeps a sleeping fiber in the child's sleep set only when it is independent of `t`, and after a
  child is explored `t` sleeps for the remaining siblings. Dependence is a conflict between the
  access sets of the two next transitions (unknown access is treated as dependent).
- Every `explore` execution has a fresh epoch, and the owned primitives reset to their initial
  state at the first live access of a new epoch. This is how a captured `Cell`/`Chan`/`Lock` is
  reused across executions: Blood rejects two closures that alias the same captured variable, so a
  separate "re-create the world" closure cannot be passed beside the body.
- `Report.complete` says whether a run reached quiescence inside the step budget.
- `Cell.new` and `Cell.set` gain a `std.Clone` bound: the cell keeps its initial value for the
  epoch reset. `Chan`/`Lock` reset to empty/unlocked without bounds.

## Consequences

- Scope limit, stated: only fibers forked through `coag.sched` and operations on `Cell`, `Chan`,
  and `Lock` are observed. A race on raw `std` types (atomics, channels, files) is invisible to
  DPOR, and its accesses are never recorded. Local operations (`draw`, `begin`/`end`,
  `yield_point`, `fork`) carry an empty access set and are independent of everything.
- DPOR executions draw data from a fresh `std.tape.fresh(0)` tape per execution, so data choices
  are a function of the schedule prefix alone; the tape still owns data, it no longer owns the
  schedule under `.Dpor`.
- `run`/`run_report`/`replay` are unchanged: `run` executes one tape-driven PCT schedule for
  either `Mode`; `explore` is the only DPOR entry point.
- A model whose state is created inside the `run` body is out of scope for `explore`: stateful
  primitives must be created before the call and captured, as R3 already required.
