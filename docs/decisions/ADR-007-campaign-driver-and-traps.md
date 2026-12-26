# ADR-007 — `coag.campaign` driver contract clarifications and native trap handling

- Status: accepted
- Row: R2 (`campaign`)
- Date: 2026-12-25
- Consumers: `coag.campaign`, every `coag.campaign.run<T>` caller (`coag.fit` via `Options.fitness`,
  `coag.report` via `Run.ledger`, `coag.gram`, `coag.cli.api`, `coag.examples`, gates)
- Amended by: ADR-008 (decision 3), ADR-011 (decision 1)

## Context

ARCHITECTURE.md §6.2 fixes `Options`, `Target`, `Run`, `run` and `replay` for `coag.campaign`, but names
types it does not define (`Ctx`, `Coverage`, `Verdict`, `Stats`, `Witness`), refers to a `coag.fit.Schedule`
field that does not exist yet (R5 has only a skeleton `MODULE` constant), and §9 asks for trap handling on
the native engine without an upstream mechanism to catch traps.

## Decisions

1. **`fitness` field deferred.** `Options` ships without `fitness: coag.fit.Schedule` until R5 lands that
   type. Adding a reference to a non-existent type would force a cross-lane edit in `fit/`. R5 adds the
   field (and its default) in one commit once `coag.fit.Schedule` exists.
2. **Capability additions on `run`.** `run` needs `std.sys.Clock` (enforce `max_secs` and
   `exec_timeout_ns`, report `Stats.elapsed_ns`/`Stats.exec_per_s`) and `std.sys.Env` (resolve `workers: 0`
   as `BLOOD_JOBS`, falling back to `Tasks.width()` when unset or invalid). `replay` stays capability-free.
3. **Target surface.** `Target` is a static-dispatch trait (ADR-008 supersedes the `fn`-pointer
   struct of §6.2 because Blood 0.0.23 cannot carry a `fn` pointer across a worker boundary);
   its `run(mut std.Tape, mut Ctx) -> Coverage` method is the capture-free entry point.
   `Ctx { worker, iteration, seed }` is per-execution metadata. `Coverage { edges, failure, rejected }`
   carries the edge-bucket novelty and the optional `Failure { id: verify.FailureId, detail }`;
   `FailureId` comes from `pkg/verify`, never invented. `Verdict` is the `Proof<A>` payload
   (`Passed | Failed`); `Run.proof` is `verify.Proof<Verdict>`.
4. **Parallel driver shape.** Workers run through `std.tasks.run_workers` (one worker loop each, both
   under `Tasks.Deterministic` and `PoolTasks`); each returns its counters and failure events, which the
   coordinator alone replays strictly (`std.Tape.replaying_strict` + `std.tape.check_exact`) and writes to
   `coag.corpus.Store`. When `stop_on_failure` is set, a worker cancels the shared per-run `CancelSource`
   as soon as it observes a failure; every worker polls its token once per iteration. `run_workers`'s
   `Vec<WorkerOutcome>` is the results buffer (no shared mutable structure crosses a worker).
5. **Proof witness payload.** `verify.TapeWitness` has no public constructor (`make_tape_witness` and
   `protocol` are private to `verify`), so `Proof.Violated.witness` is `verify.Witness.Trace` carrying the
   `Failed` verdict, while the `bt1_` token lives on `Witness.token` (produced only by
   `std.tape.replay_token`) and replays through `coag.campaign.replay`. This is recorded as an upstream gap.
6. **Native trap handling.** Pure Blood has no trap-catching construct, so on the native engine a target
   that traps aborts the process (non-zero exit); a campaign can never turn a trap into a silent pass
   because the process never returns. On the VM lane traps likewise terminate the run. When upstream
   exposes a guarded catch (or a trap report on the runner boundary), `coag.campaign` maps it to
   `Proof.Violated` with `FailureKind.Custom("trap")` as ARCHITECTURE §9 requires. Until then this is an
   explicit, documented gap; no fake catch is built.
