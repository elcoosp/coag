# ADR-023 — pooled `Target` execution: the failure payload moves into `ExecPool`

- Status: accepted
- Row: R68 (campaign)
- Date: 2027-01-01
- Amends: ADR-021 (`ExecPool`, `PooledCoverage`)
- Consumers: every `coag.campaign.Target` that overrides `run_pooled` or `run_pooled_fast` (the
  defaults in the trait are updated with the contract), `coag.cli.api.BenchTarget`, the gate
  fixtures, and any external package implementing the pooled hooks.

## Context

ADR-021 made the edge and scratch buffers caller-owned so a target no longer allocates per
execution. The release profile after R67 (evidence/R67.md) still showed ~800 B of copies per
execution inside `slice_trial_fast`, a large part of it the 128-byte `PooledCoverage` struct that
carried `Option<Failure>` by value through the return and the append. The failure case is rare:
a target that fails writes one detail string, every passing trial merely copied a `None`.

## Decision

`PooledCoverage` becomes a one-byte `@derive(Copy, Eq)` record with `rejected: bool`, and the
failure payload moves into the caller-owned `ExecPool`:

```blood
pub struct ExecPool {
    pub edges: Vec<coag.corpus.EdgeBucket>,
    pub scratch: Vec<u8>,
    pub failure: Option<Failure>,
}
```

A target that fails writes `pool.failure` and returns normally; the driver takes it out of the
pool (`std.Option.take`) only when it is set, and clears the pool between executions as before.
`Target.run` and `Target.run_pooled`'s default implementations are updated with the contract.

## Consequences

- Passing trials no longer copy a 128-byte struct; only the rare failing trial touches the
  `Option<Failure>` string.
- This is a pre-1.0 contract break: an external implementor of `run_pooled` / `run_pooled_fast`
  must write `pool.failure` and return `PooledCoverage { rejected }`, and construct
  `ExecPool { edges, scratch, failure }`. There is no compatibility shim (AGENTS.md §3).
- Correctness is unchanged: the same failure detail reaches the same witness and strict replay —
  gate G68 asserts the failure path at 1/4/8 workers alongside the existing G54/G56/G67 gates.
- Registered work: gate G68, evidence/R68.md; `inv.json` CAM-01 still covers the pair.
