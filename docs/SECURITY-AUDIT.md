# coag — security audit (R29)

Date: 2026-12-28 · Toolchain: Blood 0.0.25 · Row: R29 · Regression gate: `gates/g29.blood`
(`blood test -k 'gate G29'`). Findings were confirmed by writing adversarial tests against the
pre-fix code and re-measuring after the fixes. Raw gate output and measured numbers are in
`evidence/G29.md`; the trust boundaries are in [THREAT-MODEL.md](THREAT-MODEL.md).

## 1. `coag.corpus` — COG1 decode and `Store.open`

Attacks tried (all must return `coag.corpus.Error`, never trap or allocate unboundedly):

| Input | Result before | Result after |
|---|---|---|
| Truncated header/body, short body | `Error.Corrupt` | `Error.Corrupt` |
| `draws` declared length `0xffff_ffff` with no body | `Error.Corrupt` (`need()` before push) | `Error.Corrupt` |
| `edges`/`tags`/`spans` declared count with missing bytes | `Error.Corrupt` | `Error.Corrupt` |
| Bad magic, version, nonzero reserved, trailing bytes | `Error.Corrupt` | `Error.Corrupt` |
| Span `len_slot`/`start` past `draws.len()` | **Accepted** (record decoded with impossible span) | `Error.Corrupt` (`span out of range`, finding R29-01) |
| Random byte corpus (2048 deterministic inputs, half prefixed with a valid COG1 header) | no trap; all rejected `Corrupt` | same, 2048/2048 `Corrupt`, 0 unexpected |
| `Store.open`: frame longer than remaining bytes / truncated frame header | `Error.Corrupt` | `Error.Corrupt` |
| `Store.open`: valid CRC with garbage body | `Error.Corrupt` from `decode` | `Error.Corrupt` |
| `Store.open`: bad CRC | `Error.Corrupt` | `Error.Corrupt` |
| `Store.open`: duplicate identical frame | deduplicated, `len == 1` | same |
| `Store.open`: file `seg-4294967295.cog` (`u32::MAX` segment) | **Trap: integer_overflow** at `max_seg + 1u32` (finding R29-02) | `Error.Corrupt` (`segment index overflow`) |
| `Store.put`: record with 70 000 edges (or > `u16` spans/tags, > `u32` draws) | **silently wrote a frame with truncated `u16` count that `decode` rejects** (finding R29-03) | `Error.Corrupt` before any write; store stays unchanged |

Root fixes:
- `corpus/corpus.blood`: `decode` validates span fields against the decoded draw count; `Store.open`
  refuses a segment counter that would overflow `u32`; `Store.put` validates record field counts fit
  the COG1 fixed widths (`draws` `u32`, `spans`/`tags`/`edges` `u16`) before encoding.
- No `Vec.with_capacity(declared)` driven by a decoded length exists in the corpus codec; only
  `encode`/`Store.put` pre-size from actual owned slice lengths.

## 2. `coag.gram` — EBNF reader and derivation

| Attack | Result before | Result after |
|---|---|---|
| 5 000 nested `(` in a rule (or 200 000, tried) | **SIGSEGV stack overflow** in `parse_atom`/`parse_seq` recursion (finding R29-04) | `Error.Limit { at }`, parse nesting capped at 64 |
| 1 100 rules | parsed/allocated without a cap (finding R29-05) | `Error.Limit { at }` (rule cap 1024) |
| Rule chain `r0 = r1 r1; ...; r14 = "x"` | minimal derivation grows to 16 KiB (exponential in rule count) (finding R29-06) | `Error.Limit { at }` (minimal derivation cap 4096 bytes; expression-node cap 4096) |
| Cyclic rules `a = a;` / `a = a "x";` | `Error.Unproductive` | `Error.Unproductive` (unchanged) |
| Recursive branching grammar `a = "(" a a ")" | "x";` with `max_depth = u32::MAX` | unbounded work/output (finding R29-07) | bounded: `max_depth` clamped to 64, 200 000 node visits, 1 048 576 output bytes; output ≤ cap |
| 20 nested repetitions `((...("x"*)*...)*)` | output explodes multiplicatively (finding R29-07) | bounded by the same caps; output ≤ cap |
| Normal JSON-subset grammar, seed derivation | in-language result | unchanged (`s3.len() >= 4` sanity test) |

Root fixes (ADR-015): new `coag.gram.Error.Limit { at }`; parser depth/rule/node counters; minimal
derivation byte cap checked while concatenating; `dir` clamps `max_depth` and carries a node/byte
budget through `derive_node`. Under a malicious grammar the output may be a bounded truncated prefix;
well-formed small grammars behave as before.

## 3. `coag.report` — ledger JSON, SARIF, ratchet, frame

| Attack | Result before | Result after |
|---|---|---|
| Witness/entry strings containing `"`, `\`, `\n`, tab, control byte `0x01` | `std.json` escaped them correctly | verified: `Entry` round-trips through `std.json.encode`/`decode` and `append` writes one JSON line; SARIF decodes as `std.json.Value` and contains no raw newline |
| PR-style injection kind `kind" ,"edges":999\n\` in SARIF | n/a (escaped by `std.json`) | decoded SARIF is valid `std.json.Value`, contains the escaped quote sequence, and has no raw newline |
| Ledger lines: `{`, `[]`, missing fields, wrong field type, 2 000-deep `[[[…]]]` | `std.json.Bad`/`std.Malformed` (upstream `MAX_DEPTH`) | `std.json.Bad`/`std.Malformed`, ratchet fails cleanly; missing file → named I/O error |
| Multibyte campaign/witness string crossing the 76-byte frame width | **Trap: `utf8_boundary`** in `fit_end` (`s[0..width]`) (finding R29-08) | `fit_end` walks back to `is_char_boundary`; rendered frame stays 16 rows and each row ≤ `FRAME_WIDTH + 2` bytes |

Root fixes: `report/report.blood` `fit_end` truncates on a UTF-8 boundary. Output escaping remains
`std.json.encode` (no hand-built JSON); decode failure handling stays a named error set.

## 4. `coag.cli` / `coag.cli.api`

| Attack | Result |
|---|---|
| Hostile `bt1_` tokens: `""`, `"bt1_"`, bad suite length, `z999999999`, u64-overflowing number, `__1`, arbitrary text | `coag.cli.api.replay_token` returns a `Run` whose proof is `Proof.Unknown` (invalid spec), zero failures; no panic. Token decode is upstream `std.tape.decode_token`, which validates before allocating and caps at 1 048 576 draws. |
| Corrupt corpus directory via `corpus_cmin` | named `coag.cli.api.Error.Corpus`, no trap |
| Path containing quote/newline (`/g29-weird "x"\npath`) | either an empty `CminReport` (directory created) or a named error; no trap |
| Missing/hostile ledger via `coag.cli.api.ratchet` | named `coag.cli.api.Error.Ratchet` |
| Built binary (`blood build coag.cli.main -o out/coag`) | builds and runs `--help` |

CLI entry argv parsing is covered by the existing `cli/cli_tests.blood`; `main` maps parse errors to
usage text and dispatch errors to `coag.cli.api.Error` with exit code 2. No new CLI dependency or
flag was added.

## 5. Hostile target output (DoS)

| Attack | Result before | Result after |
|---|---|---|
| `EdgeMap.add(0xffff_ffff, 1)` / `touch(65536)` | **Trap: bounds_check** at `cov/cov.blood:92` (finding R29-09) | ignored; map stays within its 64 KiB (1 valid edge recorded) |
| Target returns 100 000 out-of-map edges + 500 000-byte detail on every failure (4-exec campaign) | **Trap** on `EdgeMap.add` (and `sorted_buckets` was `O(n²)` in candidate count) | campaign completes; ledger line **805 bytes**; 4 failures/4 execs; stats/ledger stay bounded |
| Target returns all 65 536 valid map slots | would overflow COG1 `u16` edge count if persisted | `Store.put` rejects with `Corrupt`; campaign completes (`execs=1`, `recorded=0`, `corpus=0`) without trap |

Root fixes:
- `cov/cov.blood`: `EdgeMap.touch` and `EdgeMap.add` ignore `at >= EDGE_SLOTS`.
- `campaign/campaign.blood`: target edge vectors are normalised into a reusable 64 KiB mark array
  (`accumulate_edges`/`drain_edges`), deduplicated, sorted, dropping bucket-0 entries and slots
  outside the map, before the coordinator sees them; `sorted_buckets` no longer rebuilds an `O(n²)`
  unique list; `novel_edges` uses a binary search over the sorted normalised vector; `replay` also
  normalises edges. Failure detail is not copied into the ledger (`report_failures` only carries
  id/kind/token), so a huge detail cannot inflate the ledger line.

## 6. Cross-cutting checks

- `rg -n 'unsafe|unwrap|expect\(' --glob '*.blood'` returns no match in the tree (no unsafe, no
  panicking unwraps in library paths).
- `blood check` ok; `blood lint` 0 findings; `blood test corpus gram report cov campaign cli` 59/59
  passed; `blood test -k 'gate G'` 78 passed + 1 documented G2 host-load skip, 0 failed;
  `blood test -k 'meta M'` 5/5 passed.
- Gate G29: 12/12 tests passed from a fresh store (see `evidence/G29.md`).

## 7. Residual gaps

- Target code is in-process and not sandboxed; a target can still burn CPU/memory in its own
  execution or return a huge tape (each draw is recorded by `std.Tape`), which is outside the
  coordinator-side bounds fixed here. `exec_timeout_ns` is a post-execution measurement, not a
  preemptive kill (ADR-007).
- No byte-size quota for valid corpus segment files or valid huge ledger files; processing is
  proportional to the valid input size. Operating-system limits remain the backstop.
- Derivation of an adversarial grammar within the R29 bounds can return a truncated prefix rather
  than an error; documented in ADR-015 and the threat model.
- Corpus/ledger CRC/BLAKE3 are integrity checks, not authentication; no signing or provenance.
- Non-canonical but valid COG1 headers (kind values 1/3 reserved, flags bits not cross-checked
  against body presence, origin/parent ignored) are accepted; they decode to the same record fields
  and do not affect memory safety or verdicts.
