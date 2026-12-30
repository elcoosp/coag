# ADR-019 — third coordinator-overhead pass (`EdgeMap.commit_edges`, sorted-id store index)

- Status: accepted
- Row: R44 (cut the remaining campaign overhead toward the 2× floor, SOTA-informed)
- Date: 2026-12-30
- Consumers: `coag.cov`, `coag.corpus`, `coag.campaign`
- Amends: ADR-018 (extends the R43 fast paths; existing pub signatures and semantics stay unchanged)

## Context

R43 brought the 1-worker corpus-on campaign to ~1.55M exec/s (6.6× the bare native driver).
The R44 profile (evidence/G44.md) attributes the remaining ~1.3 ms/2000-exec run to: target
`T.run` ~0.36 ms, coverage commit ~0.27 ms, plan/`fit.next_at` ~0.11 ms, mutation+tape build
~0.06 ms, bookkeeping ~0.07 ms and store writes/round setup ~0.1 ms. Everything except the
target run (and the edge list the target itself builds) is campaign overhead.

## Decisions

1. Add `pub fn EdgeMap.commit_edges(mut m: EdgeMap, edges: [coag.corpus.EdgeBucket], mut
   novel_out: Vec<u32>) -> (u64, u64)`. It commits one candidate's raw edge list directly into
   committed coverage, deduplicated to the max bucket class per slot, ignoring bucket 0 and
   out-of-map slots, appending each newly covered slot to `novel_out` in first-seen order and
   returning `(novel_edges, class_mask)` exactly as normalising the list and calling
   `commit_bucket` per slot does. A uniform-bucket candidate (the common case) commits in one
   pass over the edge list without a slot-list copy; short mixed candidates use stack arrays.
   `coag.campaign` calls it for every candidate with at most 8 edges in both the single-worker
   inline path and the multi-worker fold, replacing `commit_uniform_slots` plus the campaign's
   own same-bucket scan and dedupe.
2. `EdgeMap.commit_one` drops its redundant `bucket(was)` comparison: for these bucket classes
   `raw > was` already implies the class rose, so a rising commit is always novel.
   `EdgeMap.commit_uniform_slots` hoists the class `raw`/mask shift out of the slot loop and
   commits through the same rule as before.
3. `coag.corpus.Store` keeps a private sorted index (`ord`) over its insertion-order id/record
   arrays. `Store.get`, `has_id` and `Store.ids` use it (binary search / already-sorted output)
   instead of a linear content-id scan and an insertion sort per call. The insertion-order
   arrays, `Store.ids()`'s sorted result, `duplicates`' sorted result and every record alignment
   are unchanged; `put`/`put_many`/`open` maintain the index.
4. The cache-staleness property is untouched: `coag.fit` still checks the cached first id against
   the store on every pick, now through `Store.get`'s binary search, so a cached `Fit` never
   serves one store's ids to another store.

## Consequences

- `coag.cov.EdgeMap.commit_edges` is registered in `inv.json` under COV-03 and covered by gate
  G44's equivalence test against deduplicated `commit_bucket` commits.
- `coag.corpus.Store` gains one private field; no public signature changes.
- Trial order, coverage commit order, corpus trajectory and `fit` state stay bit-identical at
  1, 4 and 8 workers.
- No existing gate threshold is lowered; gate G44 adds a >= 2,500,000 exec/s 1-worker
  corpus-on floor with the 37 novel-edge count preserved.
