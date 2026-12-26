# ADR-004 — who builds witness histories for linearizability

Status: accepted (R3, lane `sched`). Consumers: `coag.sched` race campaigns (R15, ADR-013),
`coag.examples` quickstart, tests and gates.

## Context

`coag.sched` finds interleavings over its owned primitives and must hand a history to
`Spec.linearizable` (`pkg/verify`) without reimplementing the oracle or the tape. §11 item 4
asks who turns a schedule witness into `verify.Call` values and how clients/keys are mapped.

## Decision

- `coag.sched` builds the history. The target brackets its own operations with
  `Sched.begin(key, tag) -> call_id` and `Sched.end(call_id, answer)`, so the client is the stable
  fiber id, the key is caller-chosen, and the answer is part of the recorded action.
- `Sched.history<A>(s, f)` turns the recorded `HistCall` list into `Vec<verify.Call<A>>`, mapping
  each operation to the model action `A` through the caller's `f`; completed calls use
  `Call.completed`, still-open calls use `Call.indeterminate`. `coag.sched` never interprets the
  action: the model's `step`/`named` implementation owns the abstract state and naming.
- The oracle decides guilt. `coag.sched` reports a schedule witness; only `Spec.try_linearizable` /
  `Spec.linearizable` returning `Proof.Violated` makes it a bug, and that `FailureId` is the one the
  gate replays and shrinks under.
- The tape remains the single witness: schedule choices (PCT permutation, change points, one
  runnable-pick draw per step) and target `Sched.draw` data choices share one `std.Tape`, and the
  `bt1_` token comes only from `std.tape.replay_token` (via `run_report`) and is replayed strictly
  through `coag.sched.replay` (`std.Tape.replaying_strict` + `std.tape.check_exact`).
- Frames for `ShrinkCursor.for_frames` are the per-step runnable-pick draws, marked with
  `std.Tape.mark(0, at)` so deleting a frame removes one schedule decision without touching the
  target's unframed data draws.

## Consequences

- Scope limit: only fibers created through `coag.sched` and its `Cell`/`Chan`/`Lock` primitives are
  observed; a race on raw `std` types is invisible. `Mode.Dpor` is the offline DPOR path added by
  R3b (ADR-010).
- Owned stateful primitives must be created before `run` and captured by the body closure, because
  the cooperative re-run loop invokes the body once per schedule step and re-executes its locals.
