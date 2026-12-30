# ADR-019 — third coordinator-overhead pass (`EdgeMap.commit_edges`, store index/fingerprint, `Fit.plan_round`)

- Status: accepted
- Row: R44 (cut the remaining campaign overhead toward the coverage floor, SOTA-informed)
- Date: 2026-12-30
- Consumers: `coag.cov`, `coag.corpus`, `coag.fit`, `coag.campaign`, `coag.cli.api`
- Amends: ADR-018 (extends the R43 fast paths; existing pub signatures and semantics stay unchanged)

## Context

R43 brought the 1-worker corpus-on campaign to ~1.55M exec/s (6.6× the bare native driver).
The R44 profile (evidence/G44.md) attributes the remaining ~1.2 ms/2000-exec run to: target
`T.run` ~0.34 ms, mutation + `Tape.replaying` ~0.23 ms, coverage commit ~0.19 ms, plan/selection
~0.05 ms, bookkeeping ~0.08 ms and store/round work ~0.1 ms. Everything except the target run
(and the edge list the target itself builds) is campaign overhead; a coverage-collecting bare
baseline isolates the cost no coverage-guided fuzzer can avoid.

## Decisions

1. Add `pub fn EdgeMap.commit_edges(mut m: EdgeMap, edges: [coag.corpus.EdgeBucket], mut
   novel_out: Vec<u32>) -> (u64, u64)`. It commits one candidate's raw edge list directly into
   committed coverage, deduplicated to the max bucket class per slot, ignoring bucket 0 and
   out-of-map slots, appending each newly covered slot to `novel_out` in first-seen order and
   returning `(novel_edges, class_mask)` exactly as normalising the list and calling
   `commit_bucket` per slot does. The uniform-bucket common case commits in a single pass over
   the edge list (with a rollback if a later edge differs, then the stack dedupe path);
   `coag.campaign` uses it for every candidate with more than 8 edges and to sync the canonical
   map after the shadow fast path below. `coag.cov` now depends on `coag.corpus` (the
   `EdgeBucket` type) and therefore declares the `.Fs` capability its dependency requires;
   `coag.fit`, `coag.campaign`, `coag.gram`, `gates` and `coag.cli.api` list the matching
   `.Fs` cap on their `coag.cov` dependency. No capability is used at runtime by `coag.cov`
   beyond what the type dependency declares.
2. `EdgeMap.commit_one` drops its redundant `bucket(was)` comparison (for these bucket classes
   `raw > was` already implies the class rose) and `commit_uniform_slots` hoists the class
   `raw`/mask shift out of the slot loop.
3. `coag.corpus.Store` keeps private sorted indices: `ord` (content-id order, used by
   `Store.ids`) and a hash-sorted `hord` over the new `hids` array (used by `Store.get` with an
   exact id comparison to rule out a hash collision). `Store.ids` is an already-sorted copy
   instead of a per-call insertion sort. A private two-word content fingerprint
   (`tag_lo`/`tag_hi`, folded from the id hashes on open/put/put_many) is exposed as
   `pub fn coag.corpus.Store.fingerprint(s: Store) -> (u64, u64)`. `coag.fit` uses the
   fingerprint to invalidate its cross-store cache in O(1) instead of scanning the id list on
   every pick; insertion-order arrays, alignments, sorted `Store.ids`, sorted `duplicates` and
   every record operation are unchanged.
4. Add `pub fn coag.fit.plan_round(mut f: Fit, s: Schedule, corp: view coag.corpus.Store,
   batch: u64, remaining: u64, has_cap: bool, mut cidx_out: Vec<u64>, mut energy_out:
   Vec<u32>) -> u64`. It synchronises the fit cache once for the round and appends the same
   pick sequence `next_at` would produce for `batch` calls against that store (including the
   `std.u64.MAX` index and energy 1 for every pick before the corpus has entries), returning the
   number of trials the picks cover once each pick's mutations are expanded under the optional
   `remaining` cap. `coag.campaign.run` plans each round with it and resolves parents from the
   returned corpus indices, storing only compact `cidx`/`energy`/parent-slot vectors instead of
   a `TrialSpec` slice for the single-worker path. The multi-worker path still materialises its
   `TrialSpec` slice for `worker_slice`.
5. `coag.campaign.run` keeps a 64 KiB shadow class buffer mirroring the committed class of each
   slot. The single-worker hot path commits a uniform candidate inline against that shadow and
   calls `EdgeMap.commit_edges`/`commit_marked` only when a slot actually rose; mixed and
   long candidates use the same mirror helpers (`shadow_commit_mixed`, `shadow_commit_large`,
   `shadow_commit_small`) and sync the canonical map so both states stay identical. The
   `cover`ed count and every novelty result stay those of the canonical map.
6. `coag.fit.mutate_draws` contains the mutation operators directly (its previous
   `mutate_core` helper was a second call per trial); `coag.fit.mutate` now delegates to
   `mutate_draws` instead of duplicating the copy. The operator sequence, widths and output are
   unchanged.
7. `coag.cli.api.bench_plain_cov` is added: the plain driver's property plus the same synthetic
   edge list and one `EdgeMap.commit_edges` per iteration, with no corpus, mutation or fitness.
   It is the coverage-collecting bare baseline for the floor analysis; `bench_plain` is
   unchanged.
8. Determinism is untouched: trial order, coverage commit order, corpus trajectory and `fit`
   state transitions stay bit-identical at 1, 4 and 8 workers.

## Consequences

- New public APIs `coag.cov.EdgeMap.commit_edges`, `coag.corpus.Store.fingerprint`,
  `coag.fit.plan_round` and `coag.cli.api.bench_plain_cov` are registered in `inv.json` under
  COV-03, COR-05, FIT-01 and CLI-05, and covered by gate G44.
- No existing pub signature or gate threshold is lowered; gate G44 adds a >= 1,700,000 exec/s
  1-worker corpus-on floor with the 37 novel-edge and 25-entry counts preserved.
- The coverage-collecting bare baseline and per-phase attribution are recorded in
  evidence/G44.md.
