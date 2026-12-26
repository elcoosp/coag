# ADR-009 — Engine identifier tuple and the differential verdict contract

Status: accepted (R8) · consumers: `coag.cov` (`diff.blood`), differential ledger rows,
`coag.gates` (G8); `coag.report` not wired (`report.Entry` has no `engines`) · related:
`ARCHITECTURE.md` §5.2, §6.4, §8; ROADMAP R8; ADR-002; ADR-006; ADR-007.

## Context

R8 requires the campaign ledger to name the engines that produced a verdict, and a differential run
that replays a recorded corpus on several engines and compares verdicts. Two constraints shape what
is runnable today:

- `coag.cov` is VM-only (ADR-002, gate G4): the native edge-map pass does not exist, and
  `coag.cov.native_available()` is `false`.
- `blood build --target wasm32-unknown-unknown` fails on this toolchain because the host `wasm-ld`
  is LLD 22 against LLVM 23 bitcode (`Invalid summary version 14`), and `blood test` has no WASM
  execution engine (`--engine vm|native` only). A WASM module links only with a manual
  `BLOOD_WASM_LD` override, and still cannot be executed in-process by a Blood test.

`coag.report.Entry` (ADR-006) carries `schema_version: 1` verdict fields but no engine tuple, and
the report lane owns `report/`.

## Decision

1. **Engine tuple in the ledger.** A differential ledger line carries `engines: Vec<str>`, the
   ordered engine identifiers that produced the compared verdicts. The identifiers are
   `vm/draws`, `vm/seed` (available), and `native`, `wasm` (named, deferred). `coag.cov.EngineTuple`
   owns the tuple and its available/deferred constructors; `coag.cov.LedgerEntry` emits the same
   `schema_version: 1` verdict fields as `coag.report.Entry` plus `engines`, and round-trips through
   `std.json`. `report.Entry` is owned by the report lane and gains the additive `engines` field in
   its own follow-up; no report file is changed by R8.
2. **Differential is a per-case, same-tape verdict comparison.** Each fixture case becomes a
   `bt1_` token with `std.tape.replay_token` and is decoded with `std.tape.decode_token`; every
   engine evaluates the same decoded seed and draws. Verdict bytes are compared exactly; the first
   disagreement produces `verify.Proof.Violated` with
   `verify.FailureId.in_suite(target, "diff", verify.FailureKind.DiffDiverge)`.
3. **Runnable engines today.** `vm/draws` replays the recorded draws with `Tape.replaying_strict`
   and requires `std.tape.check_exact` to report no drift; `vm/seed` rebuilds the tape from
   `std.tape.fresh(seed)` and requires the draws it consumed to equal the recorded draws. The two
   are independent `std.Tape` evaluation paths over the same witness; a target that ignores the
   engine mode must produce identical verdict bytes on both.
4. **Deferred engines and their reasons.** `native` is deferred because there is no in-process
   native tape-replay engine in this toolchain and the R4 native coverage pass is absent; `wasm` is
   deferred because the default wasm32 link fails (LLD 22 vs LLVM 23 bitcode) and a `blood test`
   process has no WASM executor. The differential reports `wasm_available() == false` and
   `coag.cov.native_available() == false`; no WASM or native verdict is fabricated.
5. **Reuse `pkg/verify`.** The verdict lattice, `FailureId`, `FailureKind.DiffDiverge` and proof
   payload are upstream types; `coag.cov` adds no second verdict type. Because `TapeWitness` has no
   public constructor (ADR-007), the differential proof carries `Witness.Trace` and the `bt1_`
   token of the diverging case is recorded on the ledger failure row.

## Consequences

- Every differential ledger row is self-describing about which engines agreed, and a future
  native/WASM engine only adds an identifier to `EngineTuple` and a branch to `engine_mode`.
- `blood test -k 'gate G8'` is runnable on the VM today and proves byte-identical agreement on the
  fixture corpus plus detection of a planted engine divergence; the native/WASM cross-check remains
  explicitly deferred until the R4 pass and a wasm32 link/runtime exist.
