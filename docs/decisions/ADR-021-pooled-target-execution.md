# ADR-021 — pooled `Target` execution: caller-owned edge and scratch buffers

- Status: accepted
- Row: R48 (campaign, contract change authorised by Louis)
- Date: 2026-12-30
- Consumers: every `coag.campaign.Target` implementation (default hook keeps existing targets
  unchanged), `coag.campaign.run` / `worker_slice`, and `coag.cli.api.BenchTarget` (overrides the
  hook); `coag.gram.Target<C>` and the gate fixtures keep the default.

## Context

R47 left the 1-worker corpus-on campaign at 2,346,613 exec/s against a 4,560,566 exec/s
coverage-collecting bare baseline (`coag.cli.api.bench_plain_cov`). The per-execution breakdown
(evidence/G47.md) puts ~189 ns in the target's `T.run`, including a fresh `Vec<u8>` for the drawn
input and a fresh `Vec<EdgeBucket>` for the edge list, and the `Coverage` wrapper moves that second
vector into the campaign. The coverage-collecting bare baseline pays those same per-iteration
allocations, so the campaign cannot reach it while the target must allocate a fresh output vector
for every execution.

The existing `Target.run` contract returns an owned `Coverage`, so a target has nowhere to write
its edges except a new vector. Making the buffers caller-owned removes the allocation without
changing what the target computes. The tape itself is still borrowed in place; `std.Tape` has no
in-place reset and `Tape.replaying` copies its draw record, which is an upstream limitation recorded
in evidence/G48.md.

## Decision

Add an additive pooled entry point to the `coag.campaign.Target` trait, with a default
implementation that delegates to `run`:

```blood
pub struct coag.campaign.ExecPool {
    pub edges: Vec<coag.corpus.EdgeBucket>,
    pub scratch: Vec<u8>,
}
pub struct coag.campaign.PooledCoverage {
    pub failure: Option<Failure>,
    pub rejected: bool,
}
pub trait coag.campaign.Target {
    fn name() -> str;
    fn run(mut tape: std.Tape, mut ctx: Ctx) -> Coverage;
    fn sim_host() -> bool { false }
    fn run_pooled(mut tape: std.Tape, mut ctx: Ctx, mut pool: ExecPool) -> PooledCoverage {
        let cov: Coverage = Self.run(mut tape, mut ctx);
        pool.edges = cov.edges;
        PooledCoverage { failure: cov.failure, rejected: cov.rejected }
    }
}
```

Contract:

- The campaign driver owns one `ExecPool` per worker and clears `pool.edges` and `pool.scratch`
  before every execution, then calls `T.run_pooled`. A pooled target writes its edge buckets into
  `pool.edges` in the same order `run` would have returned them, uses `pool.scratch` for its own
  reusable input bytes, and returns only the failure/rejection decision.
- The tape is still passed by mutable borrow, so the driver reads the used draws on a failure or a
  novel record exactly as before. `PooledCoverage` never owns topology.
- The default `run_pooled` calls `run` and moves its edge vector into `pool.edges`, so every
  existing target (grammar adapters, `sim_host` targets, gate fixtures) keeps its exact behaviour
  and the `Target.run` path is unchanged.
- `coag.cli.api.BenchTarget` overrides `run_pooled`: it draws into `pool.scratch`, writes the
  synthetic edges into `pool.edges`, and returns the same `PooledCoverage` decisions. Its `run`
  implementation stays unchanged.

## Consequences

- `coag.campaign.ExecPool` and `coag.campaign.PooledCoverage` are new public APIs registered in
  `inv.json` under CAM-01 (no new invariant row; the registry stays at 45).
- The 1-worker campaign avoids the target's input and edge-vector allocation per execution; each
  worker slice appends the pooled edges to one slice-local arena and records a `(lo, len)` pair on
  its `TrialResult`, so the coordinator still folds results in global index order with no
  per-trial allocation.
- Determinism is untouched: the pooled hook returns exactly the edges `run` would return, so the
  trial-seed sequence, coverage commit, corpus trajectory and strict witness replay stay
  bit-identical at 1, 4 and 8 workers.
- No existing `pub` signature or gate threshold is lowered; `Target.run` and the `sim_host`
  contract remain valid.
