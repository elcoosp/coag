# coag — threat model

Status: R29 security baseline · 2026-12-28 · toolchain Blood 0.0.25.

This document states what coag trusts, what it does not, and which attacker-controlled inputs the
library and CLI must survive without trapping, hanging, or amplifying memory. The per-input audit and
the fixes are in [SECURITY-AUDIT.md](SECURITY-AUDIT.md); the regression gate is `gates/g29.blood`
(`blood test -k 'gate G29'`).

## 1. Assets

| Asset | Why it matters |
|---|---|
| Process availability | A seed, corpus, grammar, ledger or token from outside must not crash, hang, or OOM the caller (CI runner, test process, CLI). |
| Corpus store integrity | COG1 records are content-addressed campaign evidence; a malformed frame must fail closed, never be silently truncated or mis-decoded. |
| Witness / replay identity | A `bt1_` token must replay to the same tape or be rejected as `Unknown`; malformed tokens must never panic. |
| Ledger / SARIF integrity | Ledgers feed the CI ratchet and downstream tools; strings from targets/witnesses must be JSON-escaped and hostile ledger lines must fail cleanly. |
| Verdict correctness | A resource failure must not become a false `Passed`/`Violated` verdict; invalid input is an error or `Unknown`, never a silent pass. |

## 2. Trust boundaries and inputs

| Boundary | Input | Owner | Trust |
|---|---|---|---|
| Corpus on disk | COG1 segment files (`seg-NNNN.cog`, frames `len u32 | crc32c u32 | body`) and canonical COG1 bodies | `coag.corpus` (`decode`, `Store.open`, `Store.put`) | **Untrusted** — a corpus can be copied, checked out, shared or crafted; every frame/body is validated fail-closed. |
| Grammar source | EBNF subset text passed to `coag.gram.Grammar.parse`, then derived by `dir` / `dir_str` | `coag.gram` | **Untrusted** — source text and `max_depth` are caller-supplied; the reader and derivation are bounded (ADR-015). |
| Ledger / SARIF input | JSONL lines read by `coag.report.ratchet*`; witness strings encoded into ledger and SARIF | `coag.report` | **Untrusted** — ledger files may be tampered with; witness strings may contain quotes, newlines and control bytes. |
| CLI arguments | argv, file paths, `bt1_` tokens | `coag.cli` / `coag.cli.api` | **Untrusted** — supplied by a local user or CI job; parsing/decoding failures return named errors/exit codes. |
| Campaign target output | `Coverage.edges` (slot, bucket), `Coverage.failure.detail`, tape draws | `coag.campaign` consumers (`Target`) | **Untrusted for resource bounds** — a target is compiled-in code and is not sandboxed, but its returned edge vectors and detail strings must not corrupt or unboundedly grow the coordinator, store or ledger. |
| Aggregate campaign statistics | `Stats`, `Entry`, `CorpusStat`, `FitnessStat` | `coag.campaign` / `coag.report` | Derived fixed-shape counters; a hostile target cannot make the ledger line grow with edge vectors or detail. |

Capabilities enforce the environment boundary: every library package declares `caps: []`; only the
CLI entry `coag.cli` declares filesystem/process/clock/env/scheduler/stdio capabilities, and tests
provide explicit `MemFs` / test environments. `coag` is pure Blood with zero `unsafe` and no foreign
interface.

## 3. Attackers

- **Malicious or accidental corpus provider** — writes or corrupts `seg-*.cog` frames, declares huge
  lengths/counts, puts garbage behind a valid CRC, uses an extreme segment number, or supplies a
  record whose counts exceed the COG1 fixed widths.
- **Malicious grammar author** — deeply nested EBNF, cyclic rules, rules whose minimal derivation
  grows exponentially, or nested repetitions that would explode string size or recursion.
- **Hostile ledger/injection source** — supplies a ledger line with broken JSON, wrong root/field
  types, extreme nesting, or witness strings containing JSON metacharacters/control bytes; expects
  to break the ratchet or inject fields into SARIF.
- **Hostile CLI caller / CI job** — passes malformed `bt1_` tokens (bad prefix/length, huge `z<k>`
  runs, overflowing numbers, non-canonical separators), weird paths, or missing files.
- **Hostile or buggy target** — returns out-of-map edge slots, huge edge vectors (100 000+ entries),
  a full 65 536-slot map, or huge failure detail strings on every execution.
- **Not in scope:** a remote network attacker (coag has no daemon or network service); an attacker
  who already controls the compiled target code or the Blood toolchain itself.

## 4. Mitigations shipped

- **Fail-closed COG1 decoding** (`coag.corpus.decode`): bounds-checked lengths before allocation,
  magic/version/reserved/trailing-byte checks, span range check, `Error.Corrupt` for every malformed
  body. Declared lengths are validated against remaining bytes, so no `Vec.with_capacity(declared)`
  allocation is driven by an untrusted count.
- **Fail-closed store open** (`coag.corpus.Store.open`): frame length/CRC validation before slicing,
  valid-CRC garbage body rejected by `decode`, `u32` segment-index overflow and unencodable record
  counts rejected with `Error.Corrupt` (`Store.put` rejects draws > `u32` max or spans/tags/edges >
  `u16` max instead of writing a truncated frame).
- **Bounded grammar reader/derivation** (`coag.gram`, ADR-015): parse nesting depth ≤ 64, ≤ 1024
  rules, ≤ 4096 expression nodes, minimal derivation ≤ 4096 bytes, derivation `max_depth` clamped to
  64 and bounded by 200 000 node visits / 1 048 576 output bytes; limits return `Error.Limit`.
- **JSON-safe reporting and bounded decode** (`coag.report`): ledger/SARIF built with `std.json`
  encoding (escaping quotes, backslashes, newlines and control characters); frame truncation walks
  back to a UTF-8 character boundary; hostile ledger JSON fails with `std.json.Bad`/`std.Malformed`
  (upstream nesting depth ceiling enforced) and ratchet inputs return `Error.Empty`/`Error.Missing`.
- **CLI/token hardening** (`coag.cli.api`): `bt1_` decoding is delegated to upstream
  `std.tape.decode_token` (validated before allocation, 1 048 576-draw ceiling); malformed tokens
  become `Proof.Unknown(InvalidSpec)` with zero failures. Path/open failures map to named
  `coag.cli.api.Error` variants.
- **Bounded target outputs** (`coag.cov`, `coag.campaign`): `EdgeMap.touch`/`add` ignore slots at or
  past the 64 KiB map; the coordinator normalises/deduplicates/orders target edge vectors into a
  fixed 64 KiB scratch map in `O(n + map)` time, drops bucket-0 entries, and bounds record/ledger
  growth. A full-map record that cannot fit the COG1 `u16` edge count is rejected by `Store.put`.
- **Verification**: deterministic adversarial gate `gates/g29.blood` (12 tests: malformed/truncated/
  oversized/huge-span COG1, valid-CRC garbage, frame/segment attacks, 2048-input random-byte fuzz,
  graph/grammar attacks, JSON injection and hostile ledger lines, multibyte render, hostile CLI
  tokens/paths, hostile target edges/detail, out-of-map edge map). Results: `evidence/G29.md`.

## 5. Out of scope and residual risks

- **Target code is not sandboxed.** A target is in-process Blood code; it can allocate, spin, read
  files through its own capabilities, or return arbitrarily large tape draws/detail. `exec_timeout_ns`
  is measured after an execution returns and cannot preempt a spinning target. Use the OS/CI timeout
  as the outer backstop.
- **No authenticity of corpus/ledger files.** BLAKE3 content ids and CRC32C detect corruption, not
  tampering; a writer with filesystem access can replace corpus files. Fail-closed parsing protects
  the reader, not provenance.
- **Large but valid inputs** are processed in proportion to their size (e.g. a huge valid segment
  file or valid giant ledger); there is no configured byte quota in the library. OS/disk limits apply.
- **Grammars that exceed the R29 bounds** are rejected with `Limit`; a grammar within the bounds but
  with an expensive derivation returns a bounded (possibly truncated) prefix rather than an error.
  Well-formed small grammars keep the existing "derivation in the language" behaviour.
- **Upstream toolchain**: `std.json`, `std.tape.decode_token`, `std.hash`, and the Blood runtime are
  trusted to uphold their documented limits; a compiler/runtime bug or a native trap is not catchable
  in pure Blood (ADR-007).
- **Local CLI paths**: path strings are passed to OS filesystem calls; symlink/traversal protection is
  the caller's responsibility (no privilege separation, no chroot). Error paths return named errors.
- **Worker count / wall-clock** are informational and not attacker-steerable input.
