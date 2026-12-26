# ADR-008 — `coag.campaign.Target` is a static-dispatch trait, not a `fn` pointer field

- Status: accepted
- Row: R2 (`campaign`), amends ARCHITECTURE.md §6.2 and ADR-007 decision 3
- Date: 2026-12-25
- Consumers: every `coag.campaign.Target` implementation (`coag.gram.Target<C>`, gate fixtures) and
  all `coag.campaign.run<T>` callers

## Context

ARCHITECTURE.md §6.2 writes:

```blood
pub struct coag.campaign.Target {
    pub name: str,
    pub run: fn(mut std.Tape, mut Ctx) -> Coverage,
}
```

In Blood v0.0.23 the structural marker traits `std.Portable` and `std.Shareable` are derived from a
type's parts, and a bare `fn` type is neither. The access checker therefore refuses any parallel
callback that captures a `fn` pointer or a struct containing one, with `worker_violation`
("parallel callbacks can only read captures … Generic captures and direct fork views must be
Shareable; values moved across threads must be Portable"). The rejection was reproduced against
`std.tasks.run_workers`, `std.tasks.par_map`, `scope`/`fork`, `std.sync.Channel<fn …>`,
`std.sys.Thread.spawn` and a `Cursor`-style heap box; a runtime `fn` value is also refused where
`par_map` expects a closure parameter. `std.tasks.par_map(items, named_fn)` works only because the
callback is statically known at the call site.

A campaign with `workers = 1, 2, 4, 8` cannot execute a runtime `fn` target on worker threads in
this toolchain. It is an upstream gap, not a missing helper: no public std facility turns a Blood
function pointer into a portable word (bitcast/cast intrinsics are numeric-only and `std.Unsafe`
is not granted to `caps: []` packages).

## Decision

`coag.campaign.Target` is a trait, and the driver is generic over it:

```blood
pub trait coag.campaign.Target {
    fn name() -> str;
    fn run(mut tape: std.Tape, mut ctx: Ctx) -> Coverage;
}
pub fn coag.campaign.run<T: Target>(options: Options) -> Run needs { … } fails { Error }
pub fn coag.campaign.replay<T: Target>(options: Options, token: str) -> Run
```

The worker loop is compiled once per target type; no runtime callback value crosses a thread
boundary, so `std.tasks.run_workers` on `PoolTasks` executes the workers in parallel. Everything
else in §6.2 (`Options`, `Run`, `Stats`, `Witness`, `Ctx`, `Coverage`, `Verdict`, `run`, `replay`)
keeps its meaning; `Target.name` becomes an associated function of the implementation.

## Consequences

- Callers implement `coag.campaign.Target` on a marker type and call `coag.campaign.run::<MyTarget>(opts)`.
- The target's code pointer can no longer be chosen at runtime (e.g. from a table of targets); such
  a caller needs one marker type per target. This is the same constraint `std.tasks` imposes on
  every parallel callback in this toolchain.
- When Blood makes `fn` pointers shareable (or an upstream `CallbackShareable` opt-in lands), a
  `fn`-pointer adapter can be added beside the trait; no current consumer depends on one.
