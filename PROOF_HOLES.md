# coag — proof-hole ledger

Status: audited 2026-12-29 (R39) against main `26e1887`, Blood 0.0.26.

Every escape from the proof-first tier ladder is enumerated here. A hole is closed only when its
mechanism moves up a tier or the hole is removed; new holes require a row here and an invariant in
`inv.json` (or an explicit open finding in `evidence/G39.md`).

## 1. Unsafe / FFI / comptime escapes

| kind | count | evidence |
|---|---:|---|
| `unsafe` blocks | 0 | `rg -n '\bunsafe\b' --glob '*.blood'` returns nothing |
| FFI / `extern` / `--allow-ffi` | 0 | `rg -n '\bextern\b|\bffi\b' --glob '*.blood'` returns nothing |
| `comptime` escapes | 0 | no `comptime` construct in the tree; all constants are compile-time `const` |
| `unwrap` / panicking helpers in library paths | 0 | library sources return named `Error` variants through `fails {}` |

## 2. Accepted non-canonical inputs (frozen behaviour, not changed in R39)

These are accepted by public decoders/constructors today. None is a memory-safety hole; each is an
unchecked normalisation obligation recorded so the spec is honest.

| id | hole | where | disposition |
|---|---|---|---|
| H-NC-1 | `decode` ignores the `kind` byte (any `u8`) | `corpus/corpus.blood` `decode` | accepted; reserved kinds 1/3 remain wire values; invariant COR-02 covers only fail-closed on malformed headers |
| H-NC-2 | `decode` ignores the `flags` byte and never checks it against the presence of spans/tags/edges/failure | `corpus/corpus.blood` `decode` | accepted; re-encode recomputes canonical flags |
| H-NC-3 | `decode` does not require `tags` or `edges` to be sorted, and `encode` writes them in caller order | `corpus/corpus.blood` `encode`/`decode` | accepted; canonical-form guarantee is limited to encoder-produced records |
| H-NC-4 | **closed in R76**: `encode`/`encode_into` used to truncate counts wider than the COG1 fields (`to_u32`/`to_u16`) with no failure surface | `corpus/corpus.blood` `encode_into` | no longer a hole: the width guard moved into the encoder (`coag.corpus.fits_widths`), and `encode`, `encode_into`, `record_id` and `Store.put` all fail `Error.Corrupt` on an out-of-width record (invariant COR-09, gate G76) |
| H-NC-5 | `id_of` returns BLAKE3 of the empty string for a buffer of ≤16 bytes instead of failing | `corpus/corpus.blood` `id_of` | total by design; only `encode` output is a valid input |
| H-NC-6 | `decode` accepts spans with `len_slot`/`start` up to `draws.len()` but does not validate that later edits keep the span consistent | upstream `std.tape.Span` contract | upstream-owned; `ShrinkCursor` rejects drifted candidates |

## 3. Format deviation: registry substrate

The proof-first doctrine's example registry is `inv.toml`. The Blood 0.0.26 standard library has **no
TOML reader** (`blood show std.toml` is "not found"; only `std.json` exists and `aorte.load_toml_snapshot`
is a private CLI-config helper, not a public parser with a `caps: []` library surface). The registry is
therefore **`inv.json`**, parsed with `std.json.decode` as `@derive(std.Json)` structs inside gate G39.
The schema is the doctrine's: one `[[inv]]` table → one object in `invariants[]`, same fields, tier
strings `T0..T4`, T4 justification required. No heavy YAML and no new `.sh`/`.py` were added.

## 3b. Fast-tape exclusions (R49-R51, merged in v0.2.8)

`coag.tape.Tape` is a coag-owned tape used only behind the additive `Target.fast_tape` opt-in
(ADR-022). It is a differential-tested mirror of the `std.Tape` draw surface, not a general
replacement, and the following `std.Tape` facilities are deliberately excluded from it (a target that
needs them keeps `fast_tape() == false` and the `std.Tape` contract):

- witness tracing (`std.Tape.set_tracing` / `show` / `trace`) — excluded; no fast-path target uses it;
- boundary-biased fresh streams (`std.tape.fresh_biased` / `explore_boundary_*`) and `std.tape.zeros`;
- shrink spans are recorded (`mark`) but not exposed through a shrink-cursor API.

The equivalence itself is discharged at T2 over the bounded draw-state domain (`TAPE-01`, gate
G80; the seeded differential corpus stays in gate G49) — the stdlib draw behaviour is reachable
only through its public API, so the long-sequence and arena-swap residue remains there. Strict
serial replay of witnesses stays on `std.Tape.replaying_strict` and is unchanged.

## 4. Upstream assumptions (pinned, not re-proved in coag)

Every assumption below is owned by an upstream package and is pinned by version/tag in `workspace.blood`
/ `package.blood`; coag cites it rather than re-proving it.

| id | assumption | owner | pin |
|---|---|---|---|
| U-1 | `std.Tape` draw stream, `bt1_` token codec, `replaying_strict` and `check_exact` semantics (mirrored by `coag.tape.Tape` behind TAPE-01 for the fast path) | `std/tape.blood` | Blood 0.0.28 |
| U-2 | `ShrinkCursor.for_frames` frame deletion semantics and ShortLex minimality | `std/tape/shrink.blood` | Blood 0.0.26 |
| U-3 | SplitMix64 seed algebra (`seeded`, `splitmix_word`, `splitmix_mix`) | `std/rand.blood` | Blood 0.0.26 |
| U-4 | `std.hash.blake3` and `std.hash.crc32c` correctness; BLAKE3 is **unaudited for cryptographic use** (non-cryptographic content addressing here) | `std/hash.blood` | Blood 0.0.26 |
| U-5 | Edge-map ABI constants and bucket classes (`EDGE_MAP_BYTES = 65536`, `edge_slot`, `edge_bucket`) | `compiler/eval/coverage.blood` | Blood 0.0.26; golden vectors `cov/fixtures/golden.txt` |
| U-6 | `pkg/verify` `Proof<A>`, `FailureId`, `Witness<A>`, `Spec.linearizable`/`Spec.conform` oracle soundness | `pkg/verify` | Blood 0.0.26 |
| U-7 | `std.tasks` cooperative cancellation and `PoolTasks` fiber scheduling | `std/tasks.blood` | Blood 0.0.26 |
| U-8 | `std.sys.Fs` append and atomic write semantics (the store's crash behaviour is inherited from `std.os`; no crash-prefix model is built yet) | `std/sys` | Blood 0.0.26 |
| U-9 | aorte argv parsing, help/completion and directive protocol | `aorte` | `v0.1.2` (git tag) |
| U-10 | thrombin diagnostic rendering, error codes and exit-code severity | `thrombin` | `v0.2.0` (git tag) |
| U-11 | `std.sim.SimHost` simulated clock/fs/net determinism when a target uses it | `std/sim` | Blood 0.0.26 |

## 5. Deferred features that are holes by absence (documented, not claimed)

- **Native edge-map pass** — proposal only (`docs/upstream/0001-native-edge-map.md`);
  `coag.cov.native_available()` is `false`, `NativeProbe` contributes no novelty, the 10× native
  throughput ratio is unmeasured. Invariant COV-04 records the absence.
- **WASM engine** — unavailable with the current toolchain linker; named `wasm` in the engine tuple and
  declared deferred (COV-05).
- **Native trap catching** — pure Blood cannot catch a native trap; a trapping target aborts the process
  with a non-zero exit and never becomes a silent pass (ADR-007). Campaign invariants cover only the
  error-returning surface.
- **`pkg/tui` frame binding** — not wired; the plain-text 16-row frame is shipped and golden-tested.
- **`@derive(std.SoA)` / SIMD edge tables** — deferred, not shipped.
- **ReachTracker milestone wiring into the campaign** — `EdgeMap.finish` populates only the edge half
  today; the semantic term is exercised by unit tests and the `Fit` invariants, not by a campaign target.

## 6. Findings from the R39 audit (F-01 closed in R76; F-02 and F-03 open)

| finding | detail | invariant affected |
|---|---|---|
| F-01 | **closed in R76**: `encode`/`encode_into`/`record_id` now fail closed with `Error.Corrupt` on an out-of-width record through the shared `fits_widths` predicate, writing no byte; `Store.put`/`put_many` reuse that predicate instead of their own copy. Invariant COR-09, gate G76 | COR-01, COR-09 |
| F-02 | `decode` accepts any `kind`/`flags` byte and unsorted `tags`/`edges`, so "canonical record" is an encoder property only | COR-02, COR-01 (documented as H-NC-1..3) |
| F-03 | T4 rows are 17 of 47 invariants (7 T0, 23 T2, 17 T4; R58 raised RPT-04/RPT-05 with exhaustive small-domain proofs, R76 added COR-09, R77 raised COR-01 with a bounded exhaustive COG1 domain and R78 raised COR-02 with an exhaustive short-buffer and single-byte-mutation domain); the strongest current enforcement is targeted tests, not model-checking or SMT. Tiers are honest, not aspirational. | all T4 rows |

No invariant in `inv.json` is asserted false by the current tree. F-01 was a real silent-truncation
defect and is now fixed (R76); F-02 and F-03 are over-claims the audit narrowed to what the tree
checks (see `evidence/G39.md` for the raw analysis).
