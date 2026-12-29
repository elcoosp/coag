# ADR-018 — second coordinator-overhead pass (`Fit.record_hits`, `Fit.next_at`, `EdgeMap.commit_uniform_slots`)

- Status: accepted
- Row: R43 (further campaign overhead reduction, SOTA-informed)
- Date: 2026-12-30
- Consumers: `coag.cov`, `coag.corpus`, `coag.fit`, `coag.campaign`
- Amends: ADR-017 (extends the R42 fast paths; existing pub signatures and semantics stay unchanged)

## Context

R42 moved the 1-worker corpus-on campaign from ~477k to ~1.02M exec/s. The R43 profile
(evidence/G43.md) splits the remaining 1.95 ms/2000-exec run into: worker work 0.9 ms (tape
mutation and `std.Tape.replaying` copy, target run, per-trial timeout/commit bookkeeping), fold
0.65 ms (per-trial edge normalisation + commit, `fit.record` per pick transition, record puts),
plan 0.21 ms (per-pick parent dedup scan and `fit.next`), and one-off allocation setup (~0.16 ms).
None of that is target work.

## Decisions

1. Add `pub fn Fit.record_hits(mut f: Fit, id: coag.corpus.Id, times: u64)`. It adds `times`
   selections of `id` to the per-parent hit counts and updates the same hit/energy caches and
   `best_valid` invalidation that `times` successive `coag.fit.record(..., id, ...)` calls would;
   `times == 0` is a no-op. `coag.fit.record` delegates to the same `bump_hit` with `times = 1`,
   so its semantics are unchanged.
2. Add `pub fn coag.fit.next_at(mut f: Fit, s: Schedule, corp: view coag.corpus.Store) -> (Pick, u64)`.
   It performs the same selection as `coag.fit.next` and also returns the chosen parent's index in
   the sorted corpus id list (`Store.ids()`), or `std.u64.MAX` when the corpus is empty. The
   campaign uses that index to deduplicate pick parents and to tally per-parent hit counts in
   O(1); hits are applied once per round via `Fit.record_hits`, which is equivalent because
   `fit.next` only reads hits on the next round. The cached-store stale check (`Store.get` on the
   first cached id) is kept, so a cached `Fit` never serves one store's ids to another store.
3. Add `pub fn EdgeMap.commit_uniform_slots(mut m: EdgeMap, slots: [u32], cls: u8, mut novel_out:
   Vec<u32>) -> (u64, u64)`. For a candidate whose edges all share bucket class `cls` it commits
   each slot in order through the same `commit_one` rule, ignores out-of-map slots, and ignores
   repeated slots (a repeated commit of the same class does not rise). The campaign uses it for
   short uniform-bucket candidates (the common case) after verifying the bucket class; mixed
   candidates keep the dedupe-to-max path (`commit_candidate` / `commit_marked`, which clears
   `novel_out` before filling it).
4. The single-worker path of `coag.campaign.run` executes and folds each trial inline, in the
   same global trial order as the multi-worker fold: coverage commit, pick-hit tally, failure
   replay (shared `handle_failure` helper) and novel-record pending push. Trial results no longer
   round-trip through a `Vec<TrialResult>`; the multi-worker path is unchanged. The tape remains
   the only nondeterminism.
5. `Tape.replaying` reads the worker's reusable mutation buffer directly (`mut_buf`), removing
   the `std.slice.to_vec` temporary per mutated trial; the target still gets a fresh replay tape.
   The single-worker timeout check uses one clock read per trial (the interval since the previous
   trial completed, which upper-bounds the trial duration, so a trial that alone exceeds
   `exec_timeout_ns` is still cancelled); the multi-worker path keeps the two-read exact check.
6. `EdgeMap.new` leaves the per-run `run` buffer unallocated until `touch`/`add` first needs it
   (`ensure_run`), and sizes the `touched`/`novel` lists modestly (they grow on use). The
   campaign allocates its 64 KiB mark map lazily only when a candidate has more than 8 edges.
   `Store.put_many` stores one clone per fresh record and accumulates the body length directly
   (`body.len()`), keeping `Store.bytes` identical. `coag.fit.mutate` copies `base` once via
   `std.slice.to_vec` and mutates in place through a shared `mutate_core`; `mutate_draws` keeps
   its append-and-mutate contract.
7. Determinism is untouched: trial order, coverage commit order, corpus trajectory and `fit`
   state transitions are bit-identical at 1, 4 and 8 workers.

## Consequences

- New pub APIs `coag.fit.Fit.record_hits`, `coag.fit.next_at` and
  `coag.cov.EdgeMap.commit_uniform_slots`, registered in `inv.json` under FIT-01 and COV-03.
- No existing gate threshold is lowered; gate G43 adds a >= 1,500,000 exec/s 1-worker
  corpus-on floor with the 37 novel-edge count preserved.
