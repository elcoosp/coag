# coag — SPEC (frozen semantics)

Status: **frozen** (R39, 2026-12-29) · toolchain: Blood **v0.0.26** · version: **0.2.0**

This is the normative specification of `coag`. It states the properties the library may never break,
independent of how the implementation achieves them. The invariant registry `inv.json` maps every
public API to one or more invariants; `PROOF_HOLES.md` enumerates every escape. When the code and this
file disagree, this file wins and the code is a defect.

Doctrine: [proof-first-doctrine.md](https://github.com/elcoosp/coag) applied to every library — every
property is guaranteed at the lowest tier it can be had at; tests are the explicitly justified residue.

---

## 1. Scope and vocabulary

- **Record** — one COG1 corpus entry: a draw sequence plus spans, semantic tags, edge novelty, failure
  id, energy and execution time.
- **Store** — append-only, content-addressed corpus directory of framed COG1 records.
- **Campaign** — a seeded, optionally parallel run of a `Target` over `max_execs` / `max_secs`,
  folding trials into one `EdgeMap`, one `Fit` and one `Store`.
- **Schedule** — for `coag.sched`, one interleaving of deterministic fibers chosen off the same tape as
  the target's data draws.
- **Ledger** — append-only JSONL file of `coag.report.Entry` lines (schema v1).
- **Tape** — `std.Tape`, the single source of nondeterminism in the whole library.

Public packages: `coag` (facade constant), `coag.corpus`, `coag.campaign`, `coag.sched`, `coag.cov`
(including the differential), `coag.fit`, `coag.gram`, `coag.report`, `coag.tape`, `coag.cli.api`, `coag.cli`.

---

## 2. COG1 corpus record

### 2.1 Encoding

All integers little-endian, fixed width, no varints.

Header (16 bytes):

| offset | size | field | meaning |
|---:|---:|---|---|
| 0 | 4 | `magic` | ASCII `"COG1"` |
| 4 | 1 | `version` | `1` |
| 5 | 1 | `kind` | `0 Seed | 1 Mutation | 2 Failure | 3 Promoted` |
| 6 | 1 | `flags` | bit0 `has_failure`, bit1 `has_spans`, bit2 `has_tags`, bit3 `has_edges` |
| 7 | 1 | `reserved` | `0` |
| 8 | 4 | `origin` | `u32` — worker-local iteration index (informational only) |
| 12 | 4 | `parent` | content-id reference index (`0` = none) |

Body (after the 16-byte header), fields in this canonical order — any other order is a different
record:

| order | field | encoding |
|---:|---|---|
| 1 | `draws` | `len u32`, then `len × u64` |
| 2 | `spans` | `len u16`, then `len × (u32 len_slot, u32 start)`; `decode` sets `end = start` |
| 3 | `tags` | `len u16`, then `len × u64`, sorted |
| 4 | `edges` | `len u16`, then `len × (u32 slot, u8 bucket)`, sorted novelty set |
| 5 | `failure` | `u64` (`0` = none) |
| 6 | `energy` | `u32` |
| 7 | `exec_ns` | `u64` (informational; excluded from the content id) |

Content id: 32-byte BLAKE3 (`std.hash.blake3`) over the body only, i.e. the bytes after the 16-byte
header (`coag.corpus.id_of` on encoded bytes returns exactly this). `encode` produces header + body.
The encoder writes kind `2` when `failure != 0`, otherwise kind `0`, with `origin = 0` and `parent = 0`;
kinds `1` and `3` remain reserved wire values.

### 2.2 Decode rules (frozen)

- `decode(encode(r))` encodes back to the **same byte sequence** as `encode(r)` (not merely an equal
  record struct): the encoder is canonical, spans reconstruct `end = start`.
- Decoding is total on arbitrary bytes: it returns a `Record` or `coag.corpus.Error.Corrupt { at, why }`.
  It never traps, reads out of bounds, overflows, or silently truncates.
- Magic, version (`1`), reserved byte (`0`), span bounds (`len_slot`, `start` ≤ `draws.len()`), missing
  bytes and trailing bytes are validated; a violation is `Error.Corrupt`.
- Record counts must fit the COG1 widths (`draws` ≤ `u32::MAX`, `spans`/`tags`/`edges` ≤ `65535`).
  `encode`, `encode_into`, `record_id` and `Store.put` all refuse an out-of-width record with
  `Error.Corrupt { at: 0, why: "record exceeds COG1 field width" }`; `encode_into` writes no byte on
  refusal, so a truncated count is never written (R76, closing audit finding F-01).
  `coag.corpus.fits_widths(r)` is the single predicate every path checks; it also requires every
  span's `len_slot` and `start` to fit the u32 span fields (COR-10, gate G118), so the writer
  never truncates a span field either.
- Accepted non-canonical inputs (frozen as known holes, see `PROOF_HOLES.md`): `decode` ignores the
  `kind` and `flags` bytes and does not require `tags`/`edges` to be sorted; `encode` does not sort them
  either. Only the encoder's own output is canonical.
- `encode_into(r, out)` appends the same bytes to a caller buffer and returns their count. It is
  allocation-free by contract (`@budget(max_heap_allocs: 0)` on the public body): `out` must have
  `encoded_len(r)` spare bytes of capacity, otherwise the call fails `Error.Full` without writing a
  byte (R113, ADR-026).

---

## 3. Corpus store

- The store is **append-only**: a record is written once as a framed COG1 record (length + CRC32C +
  body). No update, no rewrite, no truncation.
- On `Store.open(options)` the store scans frames, verifies CRC32C and rebuilds the id list. A corrupt
  frame fails closed with `Error.Corrupt { at }`; the store never truncates silently.
- Content-addressed: `put` derives the record id from the body; the same body returns the same `Id`
  and writes no second copy (idempotent). A `put` past `max_entries` fails `Error.Full`.
- `put_many` appends every novel record of a batch with one segment write (the same framed COG1
  bytes), skips duplicates, and fails `Error.Full` before writing when the batch would pass
  `max_entries`.
- `Store.get(id)` returns the record view, `Store.len()` the record count, `Store.ids()` all ids in a
  **sorted total order by content id** (every scan/tie-break sorts by content id); `Store.ids_into(out)`
  fills a caller buffer with the same order.
- `coag.tape.Tape.replay_arena_swap(arena)` loads a parent arena and returns the previous arena buffer
  for reuse, matching `replay_arena` draw-for-draw.
- The store is single-writer (the campaign coordinator). Reads are mmap-free slices.
- `Store.minimise(target)` is a deterministic greedy set-cover over `(slot, bucket)` pairs restricted
  to `Slots` (empty = every slot), tie-broken by content id: same input set → same output list on
  every machine, independent of insertion order. `kept` is sorted by content id and `headroom` is the
  fraction of records removed.
- Failure dedup key is `(failure id, top-8 edge signature)`. `duplicates` returns the full dedup group
  sorted; `kept` returns the ShortLex-smallest draws (`std.tape.shortlex_lt`), never the first seen.
- `regress_line`/`append_regress` emit one regression line whose `bt1_` token comes only from
  `std.tape.replay_token`.
- The store is a cache; growth is bounded by `max_entries`.

---

## 4. Campaign determinism contract

> **The tape is the only nondeterminism.** Wall clock, PRNG outside a tape, hash-map iteration order,
> address values, worker count and thread interleaving never influence a target's choice sequence, a
> verdict, or a recorded witness.

1. **Seed algebra.** `worker_seed = splitmix_word(seed, worker + 1)`;
   `trial_seed(seed, worker, iteration) = splitmix_word(worker_seed(seed, worker), iteration + 1)`.
   The integrated campaign uses a global trial index: `trial_seed(seed, 0, i)`, with
   `Context { worker: 0, iteration: i, seed }` and a tape from `std.tape.fresh(trial_seed)`. Physical
   worker ids are never exposed.
2. **Same seed → same witnesses at any worker count.** With the same seed, options and
   `stop_on_failure: false`, the failure set, witness tokens, corpus trajectory, novel-edge count and
   ledger counts are identical at 1 and 8 workers (only where an iteration executes changes).
3. **Strict serial replay.** A failing witness is replayed alone on a fresh tape built from its draws
   (`std.Tape.replaying_strict` + `check_exact`), through the same entry point, and must reproduce the
   same `FailureId` before it is recorded or promoted. A witness that only fails under a schedule is a
   `coag.sched` witness, whose schedule is part of the tape.
4. **No clock in a target.** `exec_timeout_ns` and `max_secs` can cancel a run but never decide a
   verdict: a timed-out candidate is `Unknown(.BudgetExceeded)`, never `Violated`, and never enters
   the corpus.
5. **Verdicts.** `run` returns `pkg/verify` `Proof<Verdict>` — `Sampled` with zero violations,
   `Violated` after a strict replay, or `Unknown` (`.BudgetExceeded`, `.DriftedReplay`, `.NoTrials`,
   `.AllRejected`). `Proved` is not emitted by the sampler.
6. **Coordinator-owned state.** Workers never touch the store, `Fit` or `EdgeMap`; the coordinator is
   the only writer and folds results back in global trial-index order. Cancellation is cooperative
   (`CancelSource`, polled once per iteration); no target call is made after cancel.
7. **Trap handling is deferred**: pure Blood cannot catch a native trap, so a trap aborts the process
   (non-zero exit) and never becomes a silent pass.
8. **Pooled execution is semantics-preserving.** The additive `Target.run_pooled` hook writes the
   same edge list (order, slot, bucket), rejection flag and optional failure into a caller-owned
   `ExecPool`, whose `edges`, `scratch` and `failure` slot the driver clears before each execution. Its default
   delegates to `run`, and a pooled target must agree with `run` on the same tape; the tape is still
   the only nondeterminism.
9. **Fast-tape execution is semantics-preserving (R49 experiment).** `coag.tape.Tape` implements the
   same draw surface and produces the same draw stream, width clamping, strict-replay drift sentence
   and used-draw prefix as `std.Tape`. The additive `Target.fast_tape` / `run_fast` /
   `run_pooled_fast` hook defaults to `false` so every existing `Target` keeps the `std.Tape`
   contract; a target that opts in must return the same edges, decisions and witnesses on the same
   seed, and strict serial replay still uses `std.Tape.replaying_strict` and reproduces the same
   `FailureId`.

---

## 5. Scheduling lane (`coag.sched`)

- A `Plan` selects `threads`, `steps`, `depth` and `Mode` (`.Pct` or `.Dpor`). Hostile plans
  (0, 1, many, max-u32) clamp: steps ≤ 4096, draws ≤ 12 000, no trap, no unbounded allocation.
- **One tape**: schedule picks and target data draws are consumed from the same tape in execution
  order. Therefore a witness is one `bt1_` token; `run`/`run_report` replay on a fresh tape;
  `replay` is strict (`Tape.replaying_strict` + `check_exact`) and a mismatch is `Error.Drift`.
- **PCT**: a priority permutation is drawn at creation; after `depth` change points priorities are
  redrawn; the highest-priority runnable fiber runs until it blocks or calls `yield_point`.
- **Frames**: one frame = one schedule pick, marked with `Tape.mark(0, at)`, so `ShrinkCursor.for_frames`
  deletes a schedule decision without touching unframed data draws; deletion that drifts is rejected
  and `minimised` records a real shrink only.
- **History**: targets bracket operations with `Sched.begin(key, tag)` / `Sched.end(call, answer)`;
  `Sched.history` maps `HistCall` to `verify.Call<A>` (completed / indeterminate); `Spec.linearizable`
  and `Spec.conform` decide the verdict. `coag.sched` reports `Violated` only when the oracle says so.
- **Owned primitives** (`Cell`, `Chan`, `Lock`): every access calls `yield_point`. `Cell.get` reads;
  `Cell.set`, `Chan.send`/`recv`, `Lock.lock`/`unlock` write. DPOR records access sets only for these
  primitives; races on raw std types, atomics, files or channels are out of scope.
- **DPOR** (`explore` / `explore_seeded` with `.Dpor`): sleep-set DFS over fiber choices, vector
  clocks compute happens-before and race candidates, reports `complete`, `truncated`, `pruned`,
  `races`, `runs`, `steps`. Races are reported, not proven absent. Each execution uses a fresh epoch
  and `std.tape.fresh(0)` data.
- **Race campaign** (`race_campaign` / `race_replay`): deduplicates oracle-confirmed witnesses by
  `FailureId`, keeps one `bt1_` token per witness, bounds the exploration budget, and reproduces the
  same witness token and `FailureId` on replay.

---

## 6. Coverage (`coag.cov`)

- ABI parity with `compiler/eval/coverage.blood`: `EDGE_SLOTS = SAT_SLOTS = 65536`; the edge map is
  2 × 64 KiB reused; bucket classes are `0,1,2,3,4-7,8-15,16-31,32-127,128+`; `slot(prev,next) =
  ((prev >> 1) ^ next) & 0xffff`; `bucket`/`slot` match the 16 bucket + 11 slot golden vectors.
- `EdgeMap` lifecycle: `begin` opens a run, `touch`/`touch_edge`/`add` write, `finish` yields the
  `Novelty` {newly covered edge count, 9-class histogram, milestone set} and leaves
  `novel_slots` as the ascending novelty set (ADR-025), `discard` clears without growing
  allocation, out-of-map slots are ignored. `Novelty.count` is the newly covered edge count.
- `VmProbe` mirrors the interpreter's `EdgeCoverage` semantics and is pinned to the golden vectors.
  `native_available()` is `false`; `NativeProbe` contributes no novelty; the native pass is a proposal
  (`docs/upstream/0001-native-edge-map.md`).
- Differential plumbing: engine tuple names `vm/draws` and `vm/seed` live and `native`, `wasm`
  deferred (`wasm_available() == false`); replaying a corpus across available engines compares the
  observable quantities (newly covered count, bucket histogram, milestone set), never raw slots; a
  planted divergence is `Violated` with `DiffDiverge`; `ledger_entry` carries the same verdict fields
  plus an `engines` tuple at schema v1.

---

## 7. Fitness (`coag.fit`)

- `score(r) = edges * |novelty edges(r)| + semantic * Σ_s Δ_s`, with each risen semantic milestone
  contributing `1.0` (`semantic_delta` = `milestones.len()`).
- `energy(p) = clamp(1 + floor(score), 1, max_energy) / (1 + hits(p)) ^ (mode == .Fast ? 1 + decay *
  hits(p) : 1)`, clamped to `[1, max_energy]`. The formula is checked against its reference oracle and
  the declared mutants are caught by `verify.breaks`.
- Selection: `.Explore` round-robins the sorted corpus; `.Exploit`/`.Fast` draw uniform with
  probability `explore_ratio`, else take the max-energy record; `.Rare` replaces the uniform arm with
  the rarest edge slot. Ties keep the earliest id in sorted order. Selection draws come from
  `std.rand.seeded(campaign_seed)` held in `Fit.new`, so the schedule is reproducible from the seed
  alone.
- Mutation operators are the VM runner's (sweep, bit-flip, byte-havoc, arith ±1..16, splice,
  trim/extend), width-masked to the tape's used width.
- The per-bucket EWMA (`Fit.watermark`, α = 0.25) is diagnostic and does not steer selection in v1.
- `score`, `width_mask` and `mutate_plan` are allocation-free by contract
  (`@budget(max_heap_allocs: 0)` on their public bodies). `mutate_draws` appends into a caller
  vector and is allocation-free too: `out` must have `base.len() + 1` spare slots
  (`requires`, runtime-checked: a violating call traps `requires_violation`), while `mutate`
  pre-reserves the buffer it returns.

---

## 8. Grammar derivation (`coag.gram`)

- `Grammar.parse` accepts the documented EBNF subset (alternatives, sequence, `* + ?` repetition,
  groups, literal strings, char classes; first production is the start rule) and rejects anything else
  with `Error.Syntax`; resource caps are `TERMINAL_RUN_CAP = 8`, `MAX_REPEAT = 8`,
  `MAX_DERIVE_DEPTH = 64`, `MAX_DERIVE_NODES = 200_000`, `MAX_DERIVED_BYTES = 1_048_576`,
  `SHRINK_STEPS = 512`.
- `dir`/`dir_str` consume only the tape: each alternative is a `pick`, each repetition count a `pick`,
  each terminal/char-class run a length from `uint_span(1, cap)`, every repeat iteration a `Tape.mark`
  span (deleting a span shrinks the derivation in one probe). Derivation is deterministic and always
  produces a string in the language.
- Derivation work is bounded on any grammar (recursion, nesting, deep derivations stop with
  `Error.Limit` / a bounded result, never an infinite loop or unbounded allocation).
- `gram.Target`/`Check` drive a grammar campaign (`derive`/`feed`/`run`): a checker verdict is turned
  into a `FailureId`; witnesses shrink with `ShrinkCursor` and strict-replay.

---

## 9. Report and ledger

- Ledger line schema is stable at `SCHEMA_VERSION = 1`; one append-only JSONL file per campaign per CI
  run; `append` writes exactly one JSON object line per call.
- `Entry` shape: `schema_version`, `campaign`, `run` (wall clock, informational), `execs`,
  `exec_per_s` (informational), `edges`, `edge_buckets`, `milestones`, `corpus {entries, minimised,
  bytes}`, `fitness {mode, mean_energy, explore_ratio}`, `verdict`, `failures[{id, kind, token,
  minimised}]`. `run` and `exec_per_s` are excluded from determinism comparisons.
- `sarif` emits SARIF 2.1.0 with one rule per present `FailureKind`, each witness token in its result
  properties; hostile strings are escaped.
- `compare` compares `(edges, edge_buckets, milestones)` lexicographically: equal or higher is `Pass`
  (`exit_code 0`); a drop is `Regress { field, baseline, current }` (`exit_code 1`). `ratchet` grades
  the last non-empty line of each ledger; `ratchet_at` grades explicit line indices; hostile ledger
  lines fail with a named error, never a trap.
- `render` emits a deterministic 16-row × 78-column plain-text frame matching the golden snapshot;
  `Frame.text` truncates multibyte strings on a scalar boundary without trapping. The `pkg/tui`
  binding is deferred.
- SARIF and the frame are conformance residue (`gates/g7.blood`), not proof tiers.

---

## 10. CLI contract

- The command tree is typed (`@derive(cli.Command)` via aorte v0.1.2): `coag run`, `coag demo`,
  `coag replay <token>`, `coag corpus cmin`, `coag ratchet`. Flags and defaults are as declared on
  `coag.cli.api.Command`; `--color` is honoured unless `NO_COLOR` is set; help, version and the
  hidden `--aorte-explain`/`--aorte-diagram` directives stay byte-identical to the baseline.
- Errors are rendered as thrombin v0.2.0 diagnostics with codes `COAG-CLI-001..003`, severity
  `critical` = exit 2. Hostile detail text stays printable and bounded; ANSI is stripped for plain
  output.
- Exit codes: success 0; ratchet regression 1; usage / error 2. `run` writes a ledger line when its
  ledger path is non-empty; `replay` reproduces the recorded `FailureId`; `corpus cmin` reports
  before/after counts and bytes; `demo` finds, shrinks and replays the planted bug.
- `coag.cli.main` and `coag.cli.ext` expose the aorte entry point and metadata; hostile argv never
  escapes a parser verdict or traps.

---

## 11. Invariant registry

`inv.json` is the registry (Blood has no TOML reader in the toolchain, `std.json` is the readable
equivalent; see `PROOF_HOLES.md`). Registry: 49 invariants (11 T0, 33 T2, 5 T4, 0 T1/T3). Every
invariant carries `id`, `statement`, `tier`, `target`, `mechanism`, `artifact`, `gate`, `status`,
`justification` (required and non-empty iff `tier == "T4"`), and the list of public APIs it covers.
Gate G39 enforces: the registry parses; every public `pub` declaration in the library sources is
covered by ≥1 invariant; T4 rows have a non-empty justification; no row's tier is above its target;
every row's gate exists in `gates/` as `gate G<n>`; every id appears in this SPEC and the counts
match.

| id | one line | tier | target |
|---|---|---|---|
| FAC-01 | facade version constant | T0 | T0 |
| COR-01 | COG1 byte round trip + BLAKE3 body id | T2 | T2 |
| COR-02 | decoder total, fail-closed `Corrupt` | T2 | T2 |
| COR-03 | store append-only, CRC, fail-closed open | T2 | T2 |
| COR-04 | `put` idempotent content-addressed, `Full` cap | T2 | T2 |
| COR-05 | `ids` sorted, `minimise` deterministic set-cover | T2 | T2 |
| COR-06 | dedup group and ShortLex `kept` | T2 | T2 |
| COR-07 | `encode_into` zero-allocation | T0 | T0 |
| COR-08 | regress line `bt1_` from `replay_token` | T2 | T2 |
| COR-09 | COG1 encoders refuse an out-of-width record | T0 | T0 |
| COR-10 | span len_slot/start bounded by the same width witness | T0 | T0 |
| CAM-01 | typed `Target` + `Proof` as only verdict | T0 | T0 |
| CAM-02 | serial strict replay reproduces `FailureId` | T2 | T2 |
| CAM-03 | same seed → same failures at any worker count | T2 | T2 |
| CAM-04 | tape only nondeterminism; corpus-on scaling | T4 | T4 |
| CAM-05 | budget axes: deadline bounds, zero deadline complete | T2 | T2 |
| CAM-06 | hostile target output fails cleanly | T4 | T4 |
| CAM-07 | soak zero drifts, every witness replays | T2 | T2 |
| SCH-01 | plan bounds, degenerate/huge plans clamp | T2 | T2 |
| SCH-02 | one tape, strict replay, `Error.Drift` | T2 | T2 |
| SCH-03 | DPOR prunes complete interleavings | T2 | T2 |
| SCH-04 | race campaign dedup, oracle-confirmed witnesses | T2 | T2 |
| SCH-05 | owned primitives bracket every access | T2 | T2 |
| SCH-07 | witness-history client id cannot alias | T2 | T2 |
| SCH-06 | scheduling module constant and `Mode` enum | T0 | T0 |
| COV-01 | edge map ABI constants 65536 | T0 | T0 |
| COV-02 | `bucket`/`slot` golden parity with upstream | T4 | T4 |
| COV-03 | `EdgeMap` lifecycle deterministic and bounded | T2 | T2 |
| COV-04 | `VmProbe` golden parity, native absent | T2 | T2 |
| COV-05 | differential engine tuple and divergence detection | T2 | T2 |
| FIT-01 | seeded selection reproducible | T2 | T2 |
| FIT-02 | energy formula matches oracle, mutants caught | T2 | T2 |
| FIT-03 | `score` allocation-free, width-masked mutate | T0 | T0 |
| FIT-04 | `.Fast` beats `.Explore` on reference targets | T4 | T4 |
| GRM-01 | grammar resource caps are constants | T0 | T0 |
| GRM-02 | bounded derivation work on any grammar | T2 | T2 |
| GRM-03 | derivations tape-only, deterministic, in-language | T2 | T2 |
| GRM-04 | grammar campaign finds, shrinks, replays | T2 | T2 |
| RPT-01 | schema and frame constants frozen | T0 | T0 |
| RPT-02 | `Entry` JSON round trip, one line per append | T2 | T2 |
| RPT-03 | SARIF 2.1.0 one rule per kind | T2 | T2 |
| RPT-04 | ratchet compare and exit codes | T2 | T2 |
| RPT-05 | 16-row frame matches golden | T2 | T2 |
| CLI-01 | typed aorte command tree | T0 | T0 |
| CLI-02 | titled thrombin diagnostics, hostile detail bounded | T2 | T2 |
| CLI-03 | subcommand outputs and exit codes | T2 | T2 |
| CLI-04 | hostile argv never traps, help stable | T2 | T2 |
| CLI-05 | benchmark harness table matches evidence | T4 | T4 |
| TAPE-01 | fast tape draw-for-draw equivalence with `std.Tape` | T2 | T2 |
