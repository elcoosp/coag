# ADR-017 — coordinator-overhead fast paths (`EdgeMap.commit_bucket`, `mutate_draws`, `Store.bytes`)

- Status: accepted
- Row: R42 (close the campaign 20x per-exec overhead)
- Date: 2026-12-29
- Consumers: `coag.cov`, `coag.corpus`, `coag.fit`, `coag.campaign`
- Amends: none (existing pub signatures and semantics are unchanged)

## Context

The R41 headline measured the 1-worker corpus-on campaign at ~500k exec/s against a 10.2M
exec/s plain native driver. Explicit `std.time.Timer` marks (evidence/G42.md) put the cost in
three coordinator paths: per-trial edge normalisation and `EdgeMap` begin/add/finish
(≈0.7 ms/2000 execs), per-trial `TrialSpec`/parent clones and mutation buffers (≈0.9 ms), and
per-round `fit.next` energy recomputation plus store scans (≈0.6 ms). None of that is target
work; it is the campaign's own bookkeeping.

## Decisions

1. Add `pub fn coag.cov.EdgeMap.commit_bucket(mut m: EdgeMap, at: u32, cls: u8) -> bool`.
   For a normalised candidate edge (one slot, its bucket class `1..=8`) it commits the class
   directly into the map's committed coverage and returns whether the class rose, exactly like
   `begin` + `add(bucket_class_count(cls))` + `finish` for that single slot. The per-run `run`
   buffer and `novel_slots` are untouched by this call; `begin`/`add`/`finish` keep their
   existing contract.
   `pub fn coag.cov.EdgeMap.commit_marked(mut m: EdgeMap, touched: [u32], mut marks: Vec<u8>,
   mut novel_out: Vec<u32>) -> (u64, u64)` is the batch form over a campaign-owned mark map:
   it walks `touched`, clears each mark, commits its class and returns the novel-edge count
   and class bitmask (filling `novel_out` for failure witnesses).
2. Add `pub fn coag.fit.mutate_draws(base, widths, has_tape, state, slot, sweep, other,
   mut out: Vec<u64>) -> bool`. It writes the same mutated draw sequence as `coag.fit.mutate`
   into a caller-owned buffer and returns the same `swept` flag; `coag.fit.mutate` now
   delegates to it and remains the allocating public entry point. The campaign reuses one
   scratch buffer per worker instead of allocating a fresh mutation vector per trial; the tape
   still copies the candidate into its own record, as `std.Tape.replaying` documents.
3. Add `pub fn coag.corpus.Store.bytes(s: Store) -> u64` and `pub fn coag.corpus.encoded_len(r:
   view Record) -> u64`. `Store.bytes` is the total COG1 body bytes of the distinct stored
   records (the ledger's `corpus.bytes`), maintained on `open`/`put`/`put_many`; `encoded_len`
   is the exact COG1 body length without encoding into a fresh buffer. Both equal the old
   `corpus_bytes` result: `open` counts each unique frame's `flen`, and `put`/`put_many` add the
   encoded body length of each newly stored record.
4. `coag.campaign.run` now folds each trial's raw edges into a reusable normalisation
   buffer before committing them to the `EdgeMap` (the same max-bucket-per-slot normalisation
   as before), deduplicates pick parents once per round (draws and safe widths are identical
   for every mutation of a pick), derives plan seeds/states from the hoisted worker seed,
   keeps the result tape instead of eagerly extracting `used_draws`, bypasses the task pool
   when `workers == 1`, and accumulates per-round stats locally. `coag.fit.Fit` caches
   per-id hits and energies and the best-energy index, invalidating only the entries whose
   hit counts changed. `Store.minimise` uses precomputed per-record keys and a covered bitset
   but keeps the identical greedy order, tie-break and output.
5. Every existing `pub` signature and semantics contract is unchanged; coverage, novel edges
   (37 on the G40 seed), corpus entries (25) and worker-invariant determinism are preserved.
   The tape remains the only nondeterminism.

## Consequences

- 1-worker corpus-on throughput on the G30 BenchTarget moves from ~500k to >=1M exec/s
  (evidence/G42.md), with the corpus-off cell and the 37-edge count intact.
- `coag.cov`, `coag.corpus`, `coag.fit` each expose one small helper (plus `encoded_len` and
  `mutate_draws`) whose invariants are registered in `inv.json`; no gate threshold was lowered.
