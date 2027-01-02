# Changelog

## Unreleased

### Fixed

- Gate G16 uses `stop_on_failure: false`, so the grammar campaign's witness and shrink length are
  seed-deterministic (the determinism invariant only covers a campaign that runs every planned
  exec); the CI gate is no longer load-dependent.
- `coag.corpus.encode`, `encode_into` and `record_id` fail closed with `Error.Corrupt` on a record
  whose counts exceed the COG1 field widths instead of silently truncating them (audit finding
  F-01, ADR-024, invariant COR-09, gate G76). `Store.put`/`put_many` reuse the shared
  `coag.corpus.fits_widths` predicate.

### Changed

- New invariant SCH-07 at T2: the scheduler witness-history client id can no longer alias — client
  fibers are capped at `coag.sched.MAX_CLIENTS` (65,535), `coag.sched.client_id` is a total,
  injective u64 → u16 mapping used by `Sched.begin`, and `Core.new_fork` refuses a fork at the cap
  instead of truncating the fiber id (gate G119, exhaustive over tid 0..=65,536). Registry is
  49 invariants: 11 T0 / 33 T2 / 5 T4.

- Invariant COR-10 added at T0: `fits_widths` now also rejects a span whose `len_slot` or
  `start` exceeds u32, so the `WidthOk` witness covers the span fields `write_cog1` narrows and a
  span field can no longer encode truncated (gate G118). Registry is 48 invariants:
  11 T0 / 32 T2 / 5 T4.

- Invariant COR-09 raised from T2 to T0: COG1 count widths are enforced by a `WidthOk` witness
  (ADR-029) — `Record.checked` is the only constructor, the private `write_cog1` is the only
  place a count is narrowed, and every public encoder path reaches it through `encode_into`.
  Gate G117 pins the structure and the 65535/65536 boundary. Registry distribution is now
  10 T0 / 32 T2 / 5 T4.

- `coag.campaign.Ctx` is renamed to `coag.campaign.Context` (ADR-028), the one pre-existing lint
  advice in the tree; `blood lint` now reports 0 findings. Consumers, docs and `inv.json`'s CAM-01
  API list updated.

- COR-09's target is corrected from T0 to T2 (ADR-027): the width is a runtime predicate over
  four public `Vec` count fields, so T0 needs a bounded-count type. The data-model row is recorded
  as planned R117 with the measured blast radius (82 `Record` literals in 34 files). The registry
  now has no row below its own target: 9 T0 / 33 T2 / 5 T4.

- `coag.cli.api.ids_bytes` measures a record with `coag.corpus.encoded_len` instead of encoding a
  copy of it.
- Invariant COR-01 raised from T4 to T2: gate G77 enumerates a bounded COG1 record domain
  exhaustively (576 decodable records over the draws/spans/tags/edges/failure/energy/exec_ns
  shapes) and checks record equality and byte-identical re-encode for every one, plus the
  `id_of`/`record_id` agreement over the draws x tags sub-domain. Registry distribution is now
  7 T0 / 4 T2 / 36 T4 of 47.
- Invariant COR-02 raised from T4 to T2: gate G78 enumerates every buffer of length 0, 1 and 2
  over the whole 256-value alphabet (65,793 inputs) and every single-byte mutation at every offset
  of three encoded records with all 256 replacement values, asserting the decoder returns a record
  or the named `Error.Corrupt` for every one. Registry distribution is now 7 T0 / 5 T2 / 35 T4.
- Invariant COR-03 raised from T4 to T2: gate G79 replays every byte prefix of a three-record store
  segment into a fresh store (each prefix either opens on a frame boundary with exactly the complete
  records, retrievable by content id, or fails `Error.Corrupt` at that frame's start offset) and
  flips every byte of a stored frame body so the CRC32C check refuses each one. Registry
  distribution is now 7 T0 / 6 T2 / 34 T4.
- Invariant TAPE-01 raised from T4 to T2: gate G80 enumerates every operation sequence of length
  0..=3 over an 8-operation draw alphabet on two seeds (1,170 comparisons) and every replay record
  of length 0..=2 over {0, 1, 7, u64::MAX} crossed with every sequence of length 0..=2 (1,533
  comparisons), asserting identical draws, identical used-draw prefix and identical strict-replay
  exactness against `std.Tape`. Registry distribution is now 7 T0 / 7 T2 / 33 T4.

### Performance

- R85 re-profile on the campaign shape (4M execs, 4 workers, `MemFs`): 3.332B instructions
  (833/exec, from 3.400B at R74). A target-stub ablation puts `BenchTarget` itself at 59% of the
  run; the remaining 41% shows no single dominant line. See `evidence/R85.md`.
- Invariant CLI-04 raised from T4 to T2 (target also T2): gate G86 enumerates every argument vector
  of length 0..3 over an eight-token alphabet (585 vectors) and requires a parser verdict — parsed
  or the documented usage exit — for every one. Registry distribution is now 7 T0 / 8 T2 / 32 T4.
- Invariant RPT-03 raised from T4 to T2 (target also T2): gate G87 enumerates every failure-kind
  sequence of length 0..3 over a four-kind alphabet (85 sequences) and asserts one rule per
  distinct kind, one result and token per failure, and escaping of a hostile kind on one JSON line.
  Registry distribution is now 7 T0 / 9 T2 / 31 T4.
- Invariant COR-09 raised from T4 to T2: gate G88 enumerates the COG1 width boundary domain (spans,
  tags and edges each in {0, 1, 65535, 65536} x draws in {0, 1} = 128 records) and asserts the
  width predicate, the `Error.Corrupt` refusal and the round trip for each. Registry distribution is
  now 7 T0 / 10 T2 / 30 T4.
- Invariant COV-05 raised from T4 to T2 (target also T2): gate G89 enumerates every engine tuple
  of length 0..2 over the five-name alphabet (31 tuples) and asserts each is compared or refused
  as an invalid spec, plus `engine_mode` over the same alphabet and the planted divergence as
  Violated on the two-engine tuple. Registry distribution is now 7 T0 / 11 T2 / 29 T4.
- Invariant COV-04 raised from T4 to T2 (target also T2): gate G90 enumerates every transition
  sequence of length 0..3 over a four-transition alphabet (85 sequences) plus one transition
  repeated 0..300 times, asserting the touched count, the snapshot novelty and `reset`. Registry
  distribution is now 7 T0 / 12 T2 / 28 T4.
- Invariant RPT-02 raised from T4 to T2: gate G91 enumerates every hostile string of length 0..2
  over a six-character alphabet (43 strings) as the campaign name and the failure id/kind/token,
  asserting the JSON round trip and that 43 appends leave exactly 43 ledger lines. Registry
  distribution is now 7 T0 / 13 T2 / 27 T4.
- Invariant COR-08 raised from T4 to T2: gate G92 enumerates 3 suites x 3 seeds x 13 draw vectors
  (117 combinations) and asserts the regression line carries exactly the `std.tape.replay_token`
  token, that it decodes back to the same suite/seed/draws, and that 117 appends leave 117 lines.
  Registry distribution is now 7 T0 / 14 T2 / 26 T4.
- Invariant FIT-03 raised from T4 to T0: `coag.fit.score`, `width_mask`, `mutate_plan` and
  `mutate_draws` carry `@budget(max_heap_allocs: 0)` on their public bodies; `mutate_draws`
  requires `base.len() + 1` spare slots in the caller vector (pre-reserved by `mutate` and by the
  campaign paths). Gate G114 pins the source markers and the bounded matrices. Registry
  distribution is now 9 T0 / 33 T2 / 5 T4.
- Invariant COR-07 raised from T4 to T0: `coag.corpus.encode_into` carries
  `@budget(max_heap_allocs: 0)` on its public body and now fails `Error.Full` (writing nothing) when
  the caller buffer has fewer than `encoded_len(r)` spare bytes instead of growing it (ADR-026);
  `Store.put_many` reserves `encoded_len(r)` per record. Gate G113 pins the byte boundary (16
  exact-fit records, 16 one-byte-short refusals, an out-of-width record still `Error.Corrupt`, and
  the annotation on the public body). Registry distribution is now 8 T0 / 33 T2 / 6 T4.
- Invariant CLI-03 raised from T4 to T2: gate G112 is a bounded command-flow model over MemFs
  (run seed {1,2} x execs {8,16} x workers {1,2}, replay of every failing run, corpus cmin over
  those corpora, a 6-pair ratchet matrix exiting 1 only on a drop, the demo from seed {1,2}, and
  plain/colour render equality for every renderer). Registry distribution is now
  7 T0 / 33 T2 / 7 T4.
- Invariant CLI-02 raised from T4 to T2: gate G111 renders every string of length 0..2 over the
  8-character hostile alphabet as the detail of all three error variants (219 combinations) in both
  styles, asserting exit code 2, the COAG-CLI-001..003 code prefix, printable plain bytes, colour
  stripping to the plain text and the length bound, plus the 8-case NO_COLOR matrix and all five
  subcommands with and without --color. Registry distribution is now 7 T0 / 32 T2 / 8 T4.
- Invariant CAM-07 raised from T4 to T2: gate G110 replays all 64 draw vectors over the alphabet
  0..7 of a narrow two-lane target, asserting replay agrees with the direct strict run (56
  out-of-width vectors refused as DriftedReplay, the 8 in-width ones identical), that all 80
  single-position out-of-width mutations are refused while their zeroed vector replays to the
  same FailureId, and that 8 seeds x 64 execs record zero drifts and strict-replay every witness
  from its decoded token. The unbounded soak stays in gate G31. Registry distribution is now
  7 T0 / 31 T2 / 9 T4.
- Invariant CAM-05 raised from T4 to T2: gate G109 enumerates the zero-deadline matrix
  max_execs {1,2,8,32} (exact exec budget, no budget_exceeded) and the one-second deadline
  boundary on a spinning target (budget_exceeded, BudgetExceeded proof, elapsed in 0.9-12 s).
  Registry distribution is now 7 T0 / 30 T2 / 10 T4.
- Invariant CAM-03 raised from T4 to T2: gate G108 runs a failing target over seed {0,1} x
  max_execs {16,32} at workers 1, 8 and 1 again, asserting the same failure set, witness tokens,
  executed count and ledger verdict. Registry distribution is now 7 T0 / 29 T2 / 11 T4.
- Gate G45 now scans the whole tree: `tape/` and `specs/traces/` join its directory list, so the
  committed counts are the real totals (145 `.blood` files, 337 tests, 242 gate tests) instead of
  a 13-directory subset. `docs/STATUS.md`'s date is current.
- Invariant CAM-02 raised from T4 to T2: gate G106 runs a failing target over seed {0,1} x
  max_execs {8,16} and asserts every recorded witness token replays strictly to the same FailureId
  (stats.replayed == 1). Registry distribution is now 7 T0 / 28 T2 / 12 T4.
- Invariant GRM-04 raised from T4 to T2: gate G105 runs the grammar campaign on
  `S = "a" | "b" S | "c"` with a planted checker bug over seed {0,1} x max_execs {8,16}, asserting
  the campaign finds, shrinks (length never grows, shrunk input still fails) and strictly replays
  each witness to the same FailureId, plus a one-span deletion probe. Registry distribution is now
  7 T0 / 27 T2 / 13 T4.
- Invariant SCH-05 raised from T4 to T2: gate G104 runs one two-worker body per owned primitive
  (Lock mutual-exclusion increment, unlocked Cell increment, two sends into a capacity-2 Chan)
  over steps {64,128} x mode {Pct, Dpor}, deciding every complete history with the
  linearizability oracle: Lock and Chan never violated, the unlocked Cell lost update violated at
  least once. Registry distribution is now 7 T0 / 26 T2 / 14 T4.
- Invariant SCH-04 raised from T4 to T2: gate G103 runs the KV lost-update race campaign over
  seed {0,1} x budget {1,2,8} x mode {Pct, Dpor} (12 campaigns, each twice), asserting the counter
  bounds, deduplicated witness list sorted by FailureId, identical repeat run and `race_replay`
  reproducing each witness's FailureId. Registry distribution is now 7 T0 / 25 T2 / 15 T4.
- Invariant SCH-03 raised from T4 to T2: gate G102 explores a two-task lost-update body over the
  plan grid steps {12..16} x depth {0,1} (10 points) under both `.Pct` and `.Dpor`, asserting the
  counter bounds (complete + truncated <= runs, steps <= runs * steps, races <= runs, pruned <=
  steps), that DPOR completes strictly fewer complete interleavings than PCT at the 9 points where
  PCT completes, and that every DPOR execution reads the same fresh-tape draws. Registry
  distribution is now 7 T0 / 24 T2 / 16 T4.
- Invariant GRM-02 raised from T4 to T2: gate G101 sweeps every reader resource bound over its
  boundary values (rule count, nesting depth, literal length, alternation size) and pins the exact
  error variant — `Error.Limit` just past each documented cap, `Error.Empty` for an empty source,
  `Error.Unproductive` for `S = S ;` and `S = "b" S ;`, `Error.UnknownRule` for a missing rule.
  Registry distribution is now 7 T0 / 23 T2 / 17 T4.
- Invariant SCH-02 raised from T4 to T2: gate G100 runs a bounded plan grid (steps {1,2,3} x depth
  {0,1} x tasks {0,1} x seed {0,1,2} = 36 runs) asserting the report token equals
  `std.tape.replay_token("coag.sched", 0, draws)`, that replay on that token is exact, that a token
  with the last draw dropped fails `Error.Drift`, and that histories carry a completed call and an
  open one. Registry distribution is now 7 T0 / 22 T2 / 18 T4.
- Invariant GRM-03 raised from T4 to T2: gate G99 enumerates every draw sequence of length 0..2
  over {0,1,2} at max_depth 0..2 on the grammar `S = "a" | "b" S | "x" "c"?` (39 derivations),
  asserting the output is in the language by an independent recognizer, that two fresh tapes with
  the same draws derive the same bytes and consume the same draws, that `dir_str` equals `dir` as
  bytes, and that counted repetition, set difference and brace grouping are each refused with
  `Error.Syntax`. Registry distribution is now 7 T0 / 21 T2 / 19 T4.
- Invariant FIT-01 raised from T4 to T2: gate G98 enumerates the seeded selection grid (4 modes x
  corpus size {0,1,2} x seed {0,1,2} = 36 combinations, four selections each, two Fit instances
  compared step by step) and the fitness arithmetic grid (mode x hits{0..4} x edges{0,1,2} x
  milestones{0,1,2} x max_energy{0,1,64} = 540 evaluations), pinning the score identity, the energy
  bounds and its monotonicity in hits and score. Registry distribution is now 7 T0 / 20 T2 / 20 T4.
- Invariant SCH-01 raised from T4 to T2: gate G97 enumerates the boundary grid of the clamped plan
  state space (threads x steps in {0,1,2} x depth x tasks x seed = 216 plans) plus the max-u32
  step boundary (24 task-free plans), running each twice and asserting steps <= max(1,
  min(plan.steps, 4096)), frames <= steps, draws <= 12,000, duplicate-task determinism, quiescence
  for task-free max-u32 plans, and that a max-u32 plan whose body never quiesces spends its
  budget and stops. Registry distribution is now 7 T0 / 19 T2 / 21 T4.
- `EdgeMap.finish` now leaves the novelty set sorted (in place, no allocation), so `novel_slots`
  matches the COV-03 statement and the COG1 sorted-novelty field for every caller; the campaign's
  own sort is kept as the guard for the `commit_*` paths (ADR-025).
- Invariant COV-03 raised from T4 to T2: gate G96 enumerates every EdgeMap operation sequence of
  length 0..3 over an eight-operation alphabet (585 sequences, 209 finishes) on a two-slot map plus
  an out-of-map slot, matching an independent model on `covered`, `Novelty.count`, the histogram
  and the sorted `novel_slots`. Registry distribution is now 7 T0 / 18 T2 / 22 T4.
- Invariant COR-06 raised from T4 to T2: gate G95 enumerates every dedup group of size 0..3 over a
  14-record alphabet (the seven draw sequences of length 0..2 over {0,1} x two salts = 470 groups),
  each stored with a failure-key outsider and a signature outsider: `Store.duplicates` returns
  exactly the group sorted by content id and excludes both outsiders, and `Store.kept` returns the
  ShortLex-smallest draws with the smaller content id on a tie (`None` for an empty group).
  Registry distribution is now 7 T0 / 17 T2 / 23 T4.
- Invariant COR-05 raised from T4 to T2: gate G94 enumerates every record set of size 0..3 over an
  eight-record alphabet (four edge-set shapes x two salts = 93 sets) and every insertion order of
  each set (401 orders, each on its own store), asserting `Store.ids` is the strictly ascending
  content-id total order that holds every put id, `Store.ids_into` fills a caller buffer with that
  same list, and `Store.minimise` returns the same kept id list as the ascending insertion order
  (308 order comparisons), with the covered slots, the ascending kept ids and the headroom pinned.
  Registry distribution is now 7 T0 / 16 T2 / 24 T4.
- Invariant COR-04 raised from T4 to T2: gate G93 enumerates every put sequence of length 0..2 over
  a three-record alphabet (13 sequences) plus the `max_entries` boundary for `put`
  (3 x 4 grid) and `put_many` (2 x 3 grid), asserting content ids, idempotence, `Error.Full` and
  that a refused batch writes nothing. Registry distribution is now 7 T0 / 15 T2 / 25 T4.
- `docs/STATUS.md` now states the real lint result (exit 0 with one pre-existing `Ctx` advice).

- `plan_round` no longer tests energy staleness per pick: a hit bump marks the entry stale and
  lists its index, and the round refreshes those energies once before the pick loop. Release
  micro-driver instructions drop 6.18B -> 5.76B (-6.9%) over 100k rounds of batch 1024; the picks,
  energies and selector state are unchanged (gates G70/G74 differential, new gate G81).
- `rarest_index` reuses `Fit`-owned scratch lists for its slot tally instead of allocating two
  vectors per `.Rare` pick: the `.Rare` micro-driver goes 287.1K -> 454 allocations at an
  unchanged instruction count (gate G82).
- `sync_cache` refills `ids_cache` through `Store.ids_into` and clears `cache` instead of
  replacing both vectors, so a rebuild on a weight change keeps its buffers: a rebuild-heavy
  micro-driver goes 895 -> 605 allocations (gate G83).

## v0.4.0 — 2027-01-01

Blood **0.0.30** toolchain migration.

### Changed

- `workspace.blood` pin 0.0.30; `blood pkg update` refreshed config/toml/verify to the 0.0.30
  store (`c28f09053cb2`); `blood rewrite --to 0.0.30 --from 0.0.29` reported no source changes.
- Docs pins (README badge and "Requires Blood", ARCHITECTURE, ROADMAP, STATUS, BENCHMARKS header,
  issue template, gate G13's assertion) moved to 0.0.30.

### Verified

- On 0.0.30: `blood check` ok, `blood lint` exit 0 with the single pre-existing `Ctx` naming
  advice (no new rule fires), full suite 286 picked / 282 passed / 0 failed / 4 host-load skips.

## v0.3.14 — 2027-01-01

R74: the fit selection primitives stop paying for 64-bit division.

### Changed

- `coag.fit` derives pow2 flag/mask and a Barrett reciprocal (via `std.u64.mul_hi`) in `sync_cache`
  and uses `below_synced` (bit-identical to `Rng.below`) plus an exact
  `explore_threshold(ratio) = ceil(ratio * 2^53)` for the explore test.
- Gate G74: verbatim old planner vs new over 8 schedules x 4 corpora x 3 seeds x 5 rounds with
  interleaved `record_hits` and `next_at` probes, boundary explore ratios, allocation-free loop.

### Measured

- Micro-driver cycles 2.007B -> 1.603B (-20%, IPC 2.75 -> 3.84); 4M 4-worker campaign
  instructions -3.1%; plan_round timer 43.4 -> 34.7 ms (directional, load 15-17).

## Unreleased — R74

R74: `plan_round` selection fast path — hoisted explore threshold and precomputed division.

### Changed

- `sync_cache` precomputes the cache length's rejection skip, power-of-two mask and Barrett
  reciprocal; `Rng.below` in the planner becomes an exact multiply-high reduction with the same
  rejection behaviour and draws.
- `plan_round` hoists the `Rng.unit() < explore_ratio` test to an integer threshold on
  `word >> 11` (exact for every ratio, including 0, 1, negatives and boundary values).
- Gate G74: verbatim old planner differential over 8 schedules x 4 corpora x 3 seeds x 5 rounds,
  boundary ratios, and an allocation-free loop.

### Measured

- Release micro-driver (100k rounds x 1024 picks, 200-record store): 2.01B -> 1.60B cycles
  (-20%, IPC 2.75 -> 3.84); the 4M-exec 4-worker campaign drops 3.508B -> 3.400B instructions
  (-3.1%) with unchanged allocations (4.4K / 3.2 MiB).

## v0.3.13 — 2027-01-01

R73: workers skip the per-trial slice copies for candidates that cannot raise a coverage class.

### Changed

- Each worker keeps a round-start snapshot of the shadow class mask and skips the edge and
  used-draw slice copies when no candidate bucket can rise above it and the trial did not fail
  (the mask only grows, failures are always kept); the coordinator fold is unchanged.
- `TrialSpec` materialisation is replaced by per-pick cumulative spans from which workers derive
  identical specs.
- Gate G73: hostile target at 1/4/8 workers and std-4, witness equality, strict replay, repeated
  determinism and an allocation-free loop.

### Measured

- Release timings on the 4M-exec 4-worker campaign (load ~17): fold 33.0 -> 11.1 ms, workers
  104.6 -> 93.1 ms, instructions 3.920B -> 3.540B (-9.7%).

## Unreleased — R73

R73: workers prefilter coverage candidates against a round-start class snapshot and derive
their trial specs; the coordinator fold no longer sees payloads that cannot change coverage.

### Changed

- `WorkerScratch` carries a per-worker snapshot of the shadow class mask, synced before a round
  only when the previous round raised a class; `slice_trial_fast` and `slice_trial_std` skip
  the edge and used-draw copies for a passing trial whose edges cannot raise the snapshot
  (`may_rise`), leaving `edge_len`/`used_len` zero so the fold takes no edge or record branch.
- The coordinator no longer builds a `TrialSpec` per trial; `round_pick_span` records one
  cumulative trial count per pick and each worker derives the same `TrialSpec` from its pick
  cursor, with the same worker split bounds.
- Gate G73: the every-fold-branch hostile target at 1/4/8 workers and on the std tape (stats,
  ledger, corpus ids, witnesses, `bt1_` tokens, strict replays), repeat determinism and an
  allocation-free budget loop.

### Measured

- Round-level phase split on the 4M-exec 4-worker campaign (load 17, median run): fold 33.0 →
  11.1 ms, workers 104.6 → 93.1 ms, total 183.7 → 149.3 ms; `blood profile` instructions
  3.920B → 3.540B (−9.7%), cycles 1.120B → 0.982B (load-noisy, no ABBA claim).

## v0.3.12 — 2027-01-01

R72: the per-round parent arena and the `Store.ids` snapshot are reused instead of allocated.

### Added

- `coag.tape.Tape.replay_arena_swap(t, move arena) -> Vec<u64>` installs an arena and returns the
  previous buffer; `coag.corpus.Store.ids_into(s, mut out)` fills a caller buffer with the sorted
  ids. Registered under TAPE-01 / COR-05.
- Gate G72: swap vs `replay_arena` over 48 mutation plans, allocation-free swap and `ids_into`,
  `ids_into` vs `Store.ids` over 120 insertion orders, a 4,096-exec hostile campaign at 1/4/8
  workers and a repeated-run determinism check.

### Measured

- `blood profile --alloc` (host load 40-45, no ABBA): 23.9K -> 4.4K allocations, 18.6 -> 3.3 MiB
  on the 4M-exec 4-worker campaign.

## Unreleased — R72

R72: the per-round parent arena and the round corpus id snapshot are reused instead of allocated.

### Added

- `coag.tape.Tape.replay_arena_swap(mut t, move arena) -> Vec<u64>` installs the parent draw arena
  and returns the previous arena buffer for reuse (mirrors `replay_swap`).
- `coag.corpus.Store.ids_into(s, mut out)` fills a caller buffer with the sorted content ids,
  clearing it first and reusing its allocation (same order as `Store.ids`).
- Gate G72: swap-vs-arena draw differential, zero-allocation warm paths, `ids_into` permutation
  differential, and a 4,096-exec hostile campaign matching the std-tape path at 1, 4 and 8
  workers, strict replays and repeat determinism.

### Changed

- `WorkerScratch` carries the parent arena buffer; `worker_slice` (and the serial fast path in
  `run`) fills it and swaps it into the fast tape, keeping the returned previous arena for the
  next round instead of allocating a new arena per round.
- The coordinator keeps `round_cids` across rounds and fills it with `Store.ids_into`.
- inv.json TAPE-01/COR-05 register the two new public APIs.

### Measured

- `blood profile --alloc` on the 4M-exec 4-worker campaign (load 40-44, no ABBA): allocations
  23.9K → 4.4K, bytes 18.6 MiB → 3.3 MiB; the per-round arena site (15,654 allocs) and the
  `Store.ids` snapshot (3,907 allocs) are gone, leaving the stdlib per-round `<std.rt>` slots
  (3,905 allocs, 1.7 MiB) as the top site.

## v0.3.11 — 2027-01-01

R71: the multi-worker campaign reuses one scratch set per worker instead of allocating per round.

### Changed

- Per-worker `WorkerScratch` slots (results, edges, used, failures, parent offsets, `ExecPool`,
  mutation buffer, fast tape) are created once for `workers > 1`, cleared per round and returned
  after the coordinator fold.
- Gate G71: hostile fast-tape target over 4,096 executions at 4 and 8 workers against the serial
  path (stats, ledger, trajectory, witnesses, `bt1_` tokens) plus a repeated-run determinism check.

### Measured

- `blood profile --alloc` (host load 62-66, no ABBA): 227.0K -> 24.0K allocations (-89.4%),
  510.0 MiB -> 41.6 MiB (-91.8%); instructions 4.36B -> 4.19B.

## Unreleased — R71

R71: the multi-worker coordinator reuses one scratch buffer per worker across rounds.

### Added

- Gate G71: a fast-tape hostile target over 4,096 execs (many rounds, edge shapes, rejections and
  failures) matches the serial campaign at 1, 4 and 8 workers on stats, ledger, corpus trajectory,
  witnesses and `bt1_` tokens; a repeated 4-worker campaign is deterministic.

### Changed

- `WorkerScratch` keeps the per-worker slice `results`/`edges`/`used`/`failures` buffers, the
  parent offsets, `ExecPool`, `mut_buf` and `coag.tape.Tape` across rounds; `worker_slice` clears
  and reserves them instead of allocating and freeing per round. Outputs unchanged.

### Measured

- `blood profile --alloc` on the 4M-exec 4-worker campaign (load 62): allocations 227.0K → 24.0K,
  bytes 510.0 MiB → 41.6 MiB (top site now the per-round parent arena at 30.9 MiB). Interleaved
  release profile: instructions 4.36B → 4.19B, cycles 1.53B → 1.43B.

## v0.3.10 — 2027-01-01

R70: the fit energy cache is one entry per corpus id.

### Changed

- `coag.fit.Fit` keeps a single `Vec<EnergyEntry>` (score, hits, energy, energy_hits) instead of
  four parallel per-id vectors; `cached_energy`/`energy_at` share one bounds check and inline;
  `max_energy_index` scans the entry list. No public API change.
- Gate G70 compares `plan_round` against a verbatim copy of the old planner across 8 schedules x
  4 corpora x 3 seeds x 5 rounds, plus an allocation-free helper check.

### Measured

- Release profile delta (host load 55-80, no ABBA): 4.457B -> 4.272B instructions (-4.2%),
  allocations unchanged.

## Unreleased — R70

R70: `fit.plan_round` reads one per-id energy cache entry and inlines the cache-hit path.

### Added

- Gate G70: `plan_round` differential against a verbatim old-planner reference over all schedule
  modes, corpus shapes and hit updates, plus an allocation-free round/cache-hit budget check.

### Changed

- `Fit` keeps one `Vec<EnergyEntry>` (score, hits, energy, energy_hits) instead of four parallel
  vectors; `cached_energy` and `energy_at` fast paths are inline-always and share a single bounds
  check, and `max_energy_index` scans the entry list directly. Outputs unchanged.

### Measured

- Release profile delta (host load 55-80, no ABBA): 4.457B -> 4.272B instructions (-4.2%;
  1,114 -> 1,068 insns/exec), cycles 1.585B -> 1.555B (-1.9%, load-noisy); allocations unchanged
  at 227.0K / 510.0 MiB.

## v0.3.9 — 2027-01-01

R69: the coordinator's multi-worker fold reuses its scratch and commits through the shadow class.

### Changed

- `TrialResult` drops `edge_lo`/`used_lo` (48 bytes; offsets derived per slice), the multi-worker
  fold commits short candidates through the 1-worker shadow-class check and long ones through
  `shadow_commit_large` (`commit_candidate` removed), and the round scratch
  (`specs`, `hit_by_idx`, `parent_lookup`) is reused across rounds.
- Gate G69: hostile target covering every fold branch at 1/4/8 workers with witness edges compared.
- `docs/decisions/README.md` now indexes ADR-023 (gate G19 was red on `main`).

### Measured

- Release profile delta (host load 40-80, no ABBA): 4.465B -> 4.433B instructions (-0.7%, inside
  the PMU spread), allocation bytes 940.2 MiB -> 510.0 MiB (-45.7%).

## Unreleased — R69

R69: the coordinator fold derives result offsets, merges short candidates through the shadow
class map, and reuses round scratch buffers.

### Added

- Gate G69: hostile edge-shape campaign equality at 1/4/8 workers and std-4 (empty, bucket-0,
  out-of-map, duplicate uniform/mixed, rising uniform, >8-edge long lists, failures, rejected),
  repeated 4-worker determinism, and allocation-free helper check.

### Changed

- `TrialResult` drops `edge_lo`/`used_lo` (48 bytes); the multi-worker fold derives each result's
  slice offsets from the running slice lengths.
- The multi-worker fold commits short candidates via the shadow class buffer (syncing
  `EdgeMap.commit_edges` only on a bucket rise) and long candidates via `shadow_commit_large`;
  `commit_candidate` is removed.
- The fold defers the used-draw slice and pick energy into failure/novelty branches, counts
  `round_execs` per slice, drops `have_pick` for a `cur_pick` sentinel, and reuses `specs`,
  `hit_by_idx` and `parent_lookup` across rounds (their buffers are cleared and refilled, no
  per-round re-allocation).

### Measured

- Release 4M-exec 4-worker profile (interleaved, host load 40-80): instructions 4.465B ->
  4.433B (-0.7%, 1,116 -> 1,108/exec), cycles 1.624B -> 1.560B (load-noisy), allocations
  238.7K -> 227.0K and 940 MiB -> 510 MiB allocated (-45.7% bytes).

## v0.3.8 — 2027-01-01

R68: the pooled execution record gets a failure slot, and the arena append gets faster.

### Changed (pre-1.0 contract break, ADR-023)

- `PooledCoverage` is a `@derive(Copy, Eq)` record of `rejected: bool`; the failure payload moves
  into a new `ExecPool.failure: Option<Failure>` that the target writes and the driver takes only
  when set. Every pooled target in the repo is migrated.
- Slices append edges with one `append_copy` instead of a per-edge push loop, and
  `Tape.used_append` reads a pure parent-arena prefix directly.
- Gate G68 covers the failure slot, the used-draw boundary matrix, the allocation-free read path,
  1/4/8-worker determinism and a host-relative rate cell.

### Measured

- Release profile delta (host load 58-74, no ABBA): 4.260B -> 4.164B instructions (-2.3%),
  `slice_trial_fast` self time 12.5% -> 7.0%.

## Unreleased — R68

R68: the pooled failure rides in the caller-owned pool, edges append in bulk, and the used-draw
append reads a pure arena prefix directly.

### Added

- Gate G68: `used_append` vs `used_draws` differential across every override/trim/extend/append
  boundary, arena read differential, allocation-free helper check, 1/4/8-worker failing-campaign
  equality, and the host-relative 4-worker rate cell.

### Changed

- `PooledCoverage` is `{ rejected: bool }`; a pooled target writes its failure into the new
  `ExecPool.failure`, removing the 128-byte per-trial return copy and zero-init.
- `slice_trial_fast` / `slice_trial_std` append the pool's edges with one `Vec.append_copy`.
- `Tape.used_append` reads a pure parent-arena prefix directly (override branch only), and is
  `@inline(always)`.
- The multi-worker fold no longer re-clears `edge_touched`, and the benchmark target no longer
  clears the driver-owned pool buffers twice.

### Measured

- Release profile delta (host load ~70, no ABBA): 4.260B -> 4.164B instructions (-2.3%, -24
  insns/exec); `slice_trial_fast` self time 12.5% -> 7.0% in the sampled profile.

## v0.3.7 — 2027-01-01

R67: slim the multi-worker trial result and the tape read path.

### Changed

- `TrialResult` is `Copy` with `fail_at: u64` indexing a per-slice `failures: Vec<Failure>`, so
  the per-execution 120-byte `Option<Failure>` copy is gone (~800 B of copies per exec).
- Slices append their results directly, `T.fast_tape()` is hoisted out of the slice loop, and
  `tape_get` tests `i < app_base` before the override slot.
- Gate G67 covers the arena read path, the allocation-free helper, a half-failing target at
  1/4/8 workers and a host-relative 4-worker rate cell.

### Measured

- Release profile delta (host load 71-76, no ABBA): 4.624B -> 4.433B instructions (-4.1%),
  `worker_slice` self time 14.5% -> 3.1%.

## Unreleased — R67

R67: the multi-worker slice bookkeeping stops copying a failure payload per trial and the fast
tape read path loses a branch and a checked add.

### Added

- Gate G67: override-boundary differential of the arena read path (none/head/mid/tail/extend/
  trim/empty), an allocation-free read/append helper check, a ~50%-failing 1/4/8-worker
  trajectory + witness equality test, and the host-relative 4-worker rate cell.

### Changed

- `TrialResult` carries a `fail_at` index into a per-slice `failures` table instead of an
  `Option<Failure>`; `slice_trial_fast` / `slice_trial_std` append edges, used draws, results
  and rare failures directly to the slice, and `T.fast_tape()` is hoisted out of the slice loop.
- `coag.tape.tape_get` tests `i < app_base` before the override slot and uses wrapping
  arithmetic for the arena/draw indices.

### Measured

- Release profile delta (4-worker 4M-exec campaign, host load 71-76, no ABBA): median
  4.624B -> 4.433B instructions (-4.1%, ~1,156 -> ~1,108 insns/exec); the sampled
  `worker_slice` self time falls from 14.5% to 3.1% (sampled release profile).

## v0.3.6 — 2027-01-01

R66: the multi-worker fast slices stop allocating a used-draw vector per execution.

### Added

- `coag.tape.Tape.used_append(t, mut out) -> u64` writes the consumed draws into a caller buffer.
- Gate G56: 12,288-case differential of `used_draws` against the arena slice (grown / shrunk /
  swept / zero-draw cells), an allocation-free helper check and 1/4/8-worker campaign equality.

### Changed

- `TrialResult` carries `(used_lo, used_len)` into a per-slice `used` arena; the coordinator
  materialises a `Vec` only when it builds a record or a failure case.

### Measured

- Release profile delta (host load 99-250, no ABBA): 6.142B -> 4.536B instructions (-26.2%),
  allocations 4.21M -> 223.0K.

## v0.3.5 — 2026-01-01

R64: close the G55 soak review nits.

### Changed

- The soak's witness equality compares every `Witness` field (incl. `worker` and `edges`), and
  the trajectory equality compares the whole `report.Entry` except the two timing fields.
- The two wall-clock bounds are host-relative by calibration instead of fixed multiples.
- The hostile target picks 16 explicit deterministic edge shapes; the smallest budget is 80 so the
  deterministic exec floor stays above the >= 6000 guard.

## v0.3.4 — 2026-01-01

R62: adversarial campaign soak (gate G55).

### Added

- Gate G55: 54 randomised campaigns over the std tape, the coag fast tape and the multi-worker
  arena path at 1/4/8 workers against a hostile target (out-of-range slots, buckets > 8, bucket 0,
  duplicate slots, ~12 KB failure details, rejected trials), asserting strict witness replay and
  `bt1_` decoding, cross-worker determinism, budget axes, store containment and corpus id
  order/idempotence. 6,672 execs, 204 witnesses, 219 rejected, 0 drifts; no defect found.

## Unreleased

R66: the multi-worker used-draw arena (gate G56).

### Changed

- `coag.campaign` no longer copies each multi-worker trial's consumed draws into a fresh `Vec`
  (`Tape.used_draws`, one heap allocation per execution). Each worker slice appends them into its
  own `TrialSlice.used` arena through `coag.tape.Tape.used_append`; `TrialResult` carries
  `(used_lo, used_len)` offsets and the coordinator copies the slice only for the rare novel record
  or failure case. Instruction count on the 4-worker 4M-exec campaign drops 26% (6.14B -> 4.54B)
  and heap allocations 4.21M -> 223K with identical stats, records and witnesses.

### Added

- `coag.tape.Tape.used_append`: appends the consumed draws to a caller buffer and returns the
  appended count (the same prefix `used_draws` returns), reusing the buffer's allocation.
- `gates/g56.blood` (4 tests): `used_append` equals `used_draws` on 12,288 randomised mutated
  replays, the append helper is allocation-free, witnesses/FailureIds/`bt1_` tokens/corpus
  trajectory match at 1, 4 and 8 workers, and the 4-worker corpus-on campaign clears the
  host-relative coverage-floor ratio.

R64: G55 soak review nits closed. The witness snapshot compares `worker` and `edges`; the
ledger trajectory compares every worker-invariant `coag.report.Entry` field (only the wall-clock
`run` and `exec_per_s` are excluded); both wall-clock assertions are host-relative
(`4 * measured_exec_ns + 2 s`); the hostile target emits 16 explicit edge shapes from the tape
draw; the smallest exec budget rose 48 -> 80 so the aggregate exec guard stays above 6,000.

R62: adversarial campaign soak across the fast-tape paths (gate G55).

### Added

- `gates/g55.blood` (4 tests): randomised 1/4/8-worker campaign soak over the std tape, the
  coag fast tape and the multi-worker slice arena override with a hostile target; budget-axis
  bounds; hostile-store integrity; random corpus id order/uniqueness/idempotent puts.

## v0.3.3 — 2026-01-01

R59 + R61: the timing gates are host-relative so CI passes on slow shared runners.

### Changed

- Every timing gate (G35, G37, G40, G42, G43, G44, G46-G50, G52-G54) asserts a continuous
  coverage-floor ratio against the same-window `bench_plain_cov` baseline:
  `required_pct(cov) = clamp(30 + (cov - 5M) * 30 / 15M, 30, 60)`; the absolute exec/s floors and
  their fast-host re-assert are gone.
- Each of those gates also asserts `bare_ratio_pct >= 55%` (corpus-on vs corpus-off, same binary)
  as the build- and host-independent regression net.

## v0.3.2 — 2026-01-01

R58: two invariants re-discharged at tier T2 with exhaustive proofs.

### Changed

- RPT-04 (ratchet comparator) and RPT-05 (render frame / `Frame.text` truncation) move T4 -> T2:
  729-case exhaustive comparator model over `{0,1,2}^3 x {0,1,2}^3`, 308-case width/char-width sweep,
  9-case failure-count sweep and 85-case `Frame.text` line enumeration against independent
  references (gates/g7.blood).
- Registry distribution is now 7 T0 / 3 T2 / 36 T4; CLI-04, TAPE-01 and COV-02 stay T4 with
  updated justifications.

## v0.3.1 — 2026-12-31

Clears the two lint advices the 0.0.29 toolchain introduced.

### Changed

- `coag.campaign.handle_failure` takes a private `FailureCase` struct instead of six separate
  parameters (12 -> 6).
- `coag.sched.run_core` takes a private `RunMode { Quiet, Pct, Dpor }` enum instead of two
  boolean flags.
- No public API moved; `blood lint` is back to the single pre-existing `Ctx` naming advice.

## v0.3.0 — 2026-12-31

Blood **0.0.29** toolchain migration, and the first TLA model of the campaign round.

### Changed

- `workspace.blood` pin 0.0.29; `blood pkg update` refreshed config/toml/verify to the 0.0.29 store
  (`e81cbcb1b714`). `blood rewrite --to 0.0.29 --from 0.0.28` found no source changes to apply.
- Docs pins (README badge and "Requires Blood", ARCHITECTURE, ROADMAP, STATUS, BENCHMARKS header,
  issue template, gate G13's assertion) moved to 0.0.29.

### Added

- `specs/` TLA model of the multi-worker campaign round (slice arithmetic, cancel handling, merge
  failure witnesses) with a TLC gate and six mutants; `tools/tla/` runners.

### Verified

- On 0.0.29: `blood check` ok, `blood lint` exit 0 (three advice items, two new rule kinds),
  full suite 246 picked / 232 passed / 3 load-flake failures that pass on rerun / 11 host-load
  skips, gate G13 and G45 green.

## v0.2.11 — 2026-12-31

R54: the R53 arena-override replay now runs on the multi-worker fast slices too.

### Changed

- \`worker_slice\` builds its own immutable per-slice arena of the round's parent records and
  replays every trial through \`coag.fit.mutate_plan\` + \`coag.tape.Tape.replay_mutated\`, so the
  multi-worker fast path no longer copies parent draws per execution.
- Gate G54: 9,216-trial multi-parent differential against the old copy-then-mutate stream, arena
  read-only check, allocation-free hot helper and 1/4/8-worker determinism, plus a 6,000,000
  exec/s 4-worker corpus-on floor (a regression net: 16,000,000 was never observed green under
  host load).

### Measured

- Release profile delta (host load 78-110, no clean ABBA): ~1.5-1.8% fewer instructions.

## Unreleased — 2026-12-31

R54: the multi-worker fast slices replay the parent arena with a read-time override instead of
copying and mutating the parent draws per execution.

### Changed

- `campaign/campaign.blood`: each `worker_slice<T>` builds its own immutable arena of the round's
  parent records once and `slice_trial_fast` applies the mutation through
  `coag.fit.mutate_plan` + `coag.tape.Tape.replay_mutated`, matching the R53 1-worker fast loop.
  No public API change; the std path and strict serial replay are untouched.

### Added

- Gate G54 with a 9,216-trial differential against the multi-worker copy-then-mutate slice path,
  an arena read-only check, a 1/4/8-worker witness/token/corpus-trajectory determinism test, an
  allocation-free hot-helper budget check, and a 6,000,000 exec/s 4-worker corpus-on floor.

### Measured

- Release profile delta (host load 78-92, no clean ABBA): ~1.5-1.8% fewer instructions (~25
  insns/exec); cycles inconclusive under load.

## v0.2.10 — 2026-12-31

R53: mutated trials replay an arena with an in-place override instead of copying the parent's
draws per execution.

### Added

- `coag.fit.MutationPlan` and the allocation-free `coag.fit.mutate_plan`; `mutate_draws` keeps its
  previous body.
- `coag.tape.Tape.replay_arena` / `Tape.replay_mutated` (one arena per round, single-slot
  read-time override, `used_view` materialises an overridden or appended prefix).
- Gate G53 with a 16,000-case differential against the old copy-then-mutate stream, plus a
  6,000,000 exec/s 1-worker corpus-on timing cell.

### Measured

- Release profile delta (host load 60-110, no clean ABBA): ~4.9% fewer instructions (~37 insns/exec).

## v0.2.9 — 2026-12-31

R52: mutation operator cost cut (bit-identical).

### Changed

- \`coag.fit.mutate_draws\` is \`@inline(always)\` (body untouched); every other candidate
  measured in R52 (bulk \`slice.copy_from\`, branchless ladder, unrolled push, reserve+indexed
  copy) was neutral or worse and was reverted.
- Gate G52 embeds the previous body as a reference and checks 24,000 randomised cases produce
  identical buffers and swept flags, plus a 5,000,000 exec/s 1-worker corpus-on timing cell.

### Measured

- Release profile delta (host load 50-280, no clean ABBA): ~1.5% fewer instructions and 2-4%
  fewer cycles in the 1-worker corpus-on campaign.

## v0.2.8 — 2026-12-31

R49-R51: the coag-owned fast tape, hardened, audited and merged.

### Added

- `coag.tape.Tape` (new package `tape/`): an owned reusable choice tape mirroring the `std.Tape`
  draw surface (`pick`, `pick_any`, `uint_span`, `int_span`, `bool`, `enter`/`leave`, `assume`,
  `reject`, `mark`, `step_in`, `drift`, draw limits, `used_view`/`used_into`, `check_exact`),
  with in-place `reset_fresh` / `replay_into` / `replay_strict_into` / `replay_swap`.
- `coag.campaign.Target` gains additive `fast_tape() -> bool`, `run_fast`, `run_pooled_fast`
  (defaults delegate through `std.Tape`); `BenchTarget` opts in.
- ADR-022, inv.json TAPE-01, gates G49/G50, evidence G49/G50.

### Changed

- The single-worker loop and every worker slice reuse one fast tape per worker.
- Fit hits and the corpus id cache are Id-sorted with binary search; the coordinator parent cache
  is an Id-sorted `ParentRef` table; the short edge scan reads the pool view once.

### Measured

- Adversarial differential of `coag.tape.Tape` against `std.Tape`: ~522k cases, ~6.8M operations,
  zero divergences.
- Release ABBA: 31,372,549 exec/s (R50) vs the plain native driver 34,164,090 (0.92x) and the
  coverage-collecting bare baseline 24,328,532 (1.29x).

## v0.2.7 — 2026-12-30

R48 pooled Target contract (ADR-021) plus the R47 review fix.

### Added

- ADR-021: an additive `Target.run_pooled(mut tape, mut ctx, mut pool: ExecPool) -> PooledCoverage`
  whose default calls `run`; `ExecPool { edges, scratch }` is cleared and reused by the campaign's
  single-worker loop and by every worker slice, and `BenchTarget` overrides it.
- inv.json CAM-01 covers the pooled pair; SPEC §4 and ARCHITECTURE §6.2 describe the contract.

### Fixed

- Single-worker hit tally counted executions per pick instead of one selection per pick, which
  diverged from the multi-worker tally once an energy exceeded 1 (found by the R47 blind review).
- Multi-worker slices keep their edge lists in one per-slice arena instead of a `Vec` per trial.

### Measured

- ABBA gate G48: 1-worker corpus-on 2,359,302 -> 2,692,848 exec/s (1.14x); 3.8x behind the plain
  driver (10,180,292) and 1.7x the coverage-collecting floor (4,560,566).

## v0.2.6 — 2026-12-30

R47 overhead pass 5.

### Changed

- Campaign clock sampling is amortised: one \`Timer.elapsed_ns()\` per 64 executions when no
  deadline is set and \`exec_timeout_ns >= 1 s\`; tighter bounds keep the exact per-exec clock.
- Hit tallies are folded once per pick instead of per execution; a campaign-wide parent cache keyed
  by corpus record id computes draws and widths once; loop-invariant option loads hoisted.
- ABBA gate G47: 1-worker corpus-on **2,227,377 -> 2,346,613 exec/s** (1.05x); gate pass 2,360,809;
  4.3x behind the plain native driver, 1.9x the coverage-collecting floor.

## v0.2.5 — 2026-12-30

R46 overhead pass 4 on top of the 0.0.28 migration.

### Changed

- `coag.cov.EdgeMap.new` and the shadow class buffer use `Vec.zeroed_u8`; `commit_edges` pre-scans
  the edge list; the single-worker loop hoists the round pick buffers; `coag.fit.Fit.plan_round`
  arithmetic kept in registers; `coag.corpus.Store.put_many` reuses one `Bytes` buffer and inserts
  into sorted indices by binary search.
- ABBA gate G46: 1-worker corpus-on **1,772,460 -> 2,203,754 exec/s** (1.24x, load 37.65 -> 39.47);
  4.6x behind the plain native driver (10,180,292), 2.07x the coverage-collecting floor (4,560,566).

## v0.2.4 — 2026-12-30

Blood **0.0.28** toolchain migration (completes the v0.2.1–v0.2.3 code fixes: this is the first tag
whose `workspace.blood` pin is 0.0.28).

### Changed

- `workspace.blood` pin 0.0.28; `blood pkg update` refreshed config/toml/verify to the 0.0.28 store.
- `coag.report.fit_end` returns an owned slice (`s[0..end].clone()`): 0.0.28 refuses returning a
  view of a read parameter.
- `coag.cov` bucket-class masks clamp the class to `1..=8` before shifting (`class_bit`), fixing a
  `shift_out_of_bounds` trap in `EdgeMap.commit_edges` when a target reports a bucket class > 63.
- README/ARCHITECTURE/ROADMAP/STATUS/BENCHMARKS/issue template moved to the 0.0.28 pin.

## v0.2.0 — 2026-12-29

Pins **Blood 0.0.26** (`toolchain: "0.0.26"` in `workspace.blood`) and follows its dependency rules.

### Changed

- `coag.cli` reports command failures through thrombin `v0.2.0` (`github:elcoosp/thrombin@v0.2.0`,
  pinned by tag in `cli/api/package.blood`): `coag.cli.api.Error` derives `thrombin.Error` with codes
  `COAG-CLI-001..003` and severity `critical`, and `main` prints thrombin's `Graphical` diagnostic
  (honouring `--color` / `NO_COLOR`) instead of the hand-rolled `coag: ...` line. Exit codes stay 0
  (ok), 1 (ratchet regression) and 2 (bad args / command failure). Caps unchanged; thrombin declares
  `caps: []`.
- `coag.cli` parses argv through `aorte v0.1.2` (`github:elcoosp/aorte@v0.1.2`, pinned by tag in
  `cli/package.blood`) instead of `std.cli` directly; the five commands, flags, defaults, help
  pages, plain output and exit codes are unchanged. Hidden `--aorte-explain`/`--aorte-diagram`
  directives and the `__complete` protocol are additive. Caps are unchanged.
- The pure command tree (`Command`, `CorpusCommand`) moves to `coag.cli.api` (`cli/api/commands.blood`),
  so `coag.cli` stays the only package carrying `.Process` and `.Stdio`; `dispatch` and `main` stay there.
- Every package now declares the packages it references: `verify` in `coag.cov`, `coag.cli` and
  `coag.gates`; `coag`, `coag.campaign` and `coag.report` in the ones that use them.
- `verify` pin refreshed with `blood pkg update`.
- The halyard-plan workflow installs the prebuilt `halyard v0.1.0` binary instead of building from source.
- R32: mutated COG1 bytes stay inside `Error.Corrupt` or re-encode identically; a 64-seed soak at four
  workers keeps zero drifts. R33: the schedule lane clamps `Plan.threads`/`Plan.steps`, caps the DPOR run
  count and race budget, and shrink rejects drifted candidates.

## v0.1.0 — 2026-12-27

First tagged release. Requires **Blood 0.0.25** (`toolchain: "0.0.25"` in `workspace.blood`).

### Modules

- `coag.corpus` — COG1 content-addressed records (BLAKE3 of the body), append-only CRC-checked
  segmented log, fail-closed open, deterministic greedy `Store.minimise`, failure dedup by
  `(FailureId, top-8 edge sig)`, `regress:` promotion lines built from `std.tape.replay_token`.
- `coag.campaign` — parallel campaign driver (`run<T: Target>`, `replay<T: Target>`), SplitMix64
  per-worker seeds, cooperative cancel, single corpus writer, strict serial replay of every
  witness before recording, per-iteration `std.sim.SimHost` hook (ADR-012), canonicalised mutated
  draws so strict replay never drifts, ledger entry emitted per run, `max_secs` deadline that
  actually bounds a run.
- `coag.sched` — PCT exploration and offline DPOR with sleep sets over owned `Cell`/`Chan`/`Lock`
  primitives on a single tape, oracle-confirmed histories (`Spec.linearizable`), shrink with
  `ShrinkCursor.for_frames`, seeded race campaigns (`race_campaign`).
- `coag.cov` — 64 KiB edge-map client matching the VM map ABI (`bucket`, `slot`, `EdgeMap`,
  `Novelty`), VM probe live, native probe compiled out behind the upstream proposal, engine
  differential (`diff.blood`) with a planted divergence surfaced as `Violated(DiffDiverge)`.
- `coag.fit` — `.Explore`/`.Exploit`/`.Fast`/`.Rare` power schedules, energy from edge-bucket
  novelty plus reachability watermark deltas, mutation operators lifted from the VM runner.
- `coag.gram` — EBNF derivation driven by the tape (one `Tape.mark` span per repetition), grammar
  campaign adapter.
- `coag.report` — JSONL ledger (`schema_version: 1`), SARIF 2.1.0, ratchet, 16-row text frame.
- `coag.cli` — `coag demo`, `run`, `replay`, `corpus cmin`, `ratchet`; `--color` with `NO_COLOR`
  support; plain by default.

### Packaging

- Every package declares its own `caps`; external consumers pin the repo from GitHub
  (`blood pkg add github:elcoosp/coag@v0.1.0 --path campaign --name coag.campaign --caps …`).
  See [docs/consuming.md](docs/consuming.md) for the caps and grants per package.
- `ci/consumer/` + `.github/workflows/external-consumer.yml` build a throwaway consumer from the
  GitHub dependency on every push.

### Verification

- 67 gate tests (`blood test -k 'gate G'`) and 5 meta-gates (`meta M1`..`M5`), each with its raw
  output committed under `evidence/`.
- `blood check` clean, `blood lint` 0 findings, on Blood 0.0.25.

### Known issues

- Native coverage guidance is a proposal ([docs/upstream/0001-native-edge-map.md](docs/upstream/0001-native-edge-map.md)),
  not a merged compiler change: `coag.cov.native_available()` is `false` and campaigns are VM-only.
- WASM execution is unavailable with the current toolchain linker; the engine tuple names `wasm`
  and `native` as deferred.
- DPOR observes only coag's owned primitives (`Cell`, `Chan`, `Lock`).
- The G2 scaling gate (wall-clock, threshold 3.5× from 1 to 8 workers) skips with a diagnostic on a
  heavily loaded host instead of failing; the threshold was never lowered.
- `pkg/tui` is not wired: the report frame is plain text.
- Native trap catching is not available in pure Blood ([ADR-007](docs/decisions/ADR-007-campaign-driver-and-traps.md)).
