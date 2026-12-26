# ADR-003 — semantic fitness units and watermark normalisation

Status: accepted · owner: R5 (`coag.fit`) · consumers: `coag.fit`, `coag.campaign`

## Context

ARCHITECTURE.md §11 item 3 proposes normalising semantic watermark deltas per site (per-site EWMA)
so that noisy sites do not weigh the same as stable ones. `coag.fit.score` is part of the
`@budget(max_heap_allocs: 0)` hot path and takes only `(Schedule, coag.cov.Novelty)`, so it can
neither allocate a per-site table nor read mutable state.

## Decision

1. One candidate's semantic signal is the list of semantic buckets that rose, carried in
   `coag.cov.Novelty.milestones`. Each rise is a normalised delta of `1.0`
   (`coag.fit.semantic_delta` returns `milestones.len() as f64`). `score` is therefore
   `edges * |novelty edges| + semantic * Σ_s Δ_s` with `Δ_s ∈ {0, 1}`.
2. `Fit.record` updates per-bucket hit counts and a diagnostic EWMA with α = 0.25
   (`Fit.watermark`, exposed for callers and tests). It is not an input to `score` in v1; a
   later revision may use it for selection weights without changing the §6.5 score signature.
3. The selection stream is `std.rand.seeded(campaign_seed)` held in `Fit.new(seed)`. `.Explore`
   round-robins the sorted corpus; `.Exploit` and `.Fast` draw uniform with probability
   `explore_ratio`, otherwise take the max-energy record; `.Rare` replaces the uniform arm with
   the rarest edge slot. Ties keep the earliest id in the store's sorted order.
4. `Pick.mutations` is the assigned energy (at least 1), the AFL-style count of children one
   parent selection buys. Energy is the §6.5 formula, exposed as `coag.fit.energy` for the
   mutation gate.

## Consequences

- `fit.score` stays allocation-free and pure.
- Semantic deltas are unweighted in v1; the EWMA is observable but not steering. That is an
  explicit, recorded limitation rather than an accidental omission.
- Adding `Fit`, `Mutation`, `mutate`, `energy`, `width_mask` and `semantic_delta` as public
  helpers does not alter any §6.5 public signature.
