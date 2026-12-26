# 0001 — Native edge map: `__coag_edge(prev, cur)` at basic-block boundaries

Status: **proposal, not a merged PR** · owner: R4/R23 (`cov` lane) · target: `anomalyco/blood`, branch `dev`
Pinned reference tree: `86b9e80ecd76ccedc7a710cb8e320a061f2cd4dd` (`dev`, 2026-12-25).
Related: `compiler/eval/coverage.blood`, `compiler/eval/vm_exec.blood`,
`compiler/runner/selected_test_exec.blood`, `compiler/llvm/body/{function,terminators}.blood`,
`compiler/llvm/llvm_unit_entry.blood`, `coag.cov` (`ARCHITECTURE.md` §6.4),
ADR-002 (`docs/decisions/ADR-002-parity.md`).

This document is the design and implementation plan for the single compiler change coag depends on.
No patch was opened against `anomalyco/blood` from this row and no number in this document is a
measurement of the native pass, because the pass does not exist yet. Until it lands
`coag.cov.native_available()` is `false`, `NativeProbe` contributes no coverage, and
`coag.cov` is VM-only.

## Summary of the change

Blood has **no C++ LLVM pass pipeline**: `compiler/llvm` lowers `BirModule` to textual LLVM IR
(`IrFnDef`, `compiler/llvm/ir.blood`) and clang compiles the text. The "pass" is therefore two
things a Blood contributor implements in Blood itself:

1. an **emitter hook** at basic-block terminator lowering that emits a call to a runtime helper;
2. a **runtime helper** in `rt.ll` that writes a caller-provided 64 KiB byte map using the exact
   `compiler/eval/coverage.blood` slot, saturating counter and bucket rules.

It is opt-in through the existing guided-search switch (`blood test --fuzz`, i.e.
`TestPolicy.source = .Search`) on the native engine (`--engine native`); no new CLI flag,
environment variable, or config knob is added. A build that is not a guided-native build emits
byte-identical IR to today's compiler.

## Problem

`blood test --fuzz` steers its corpus with `blood.eval.EdgeCoverage` (a 64 KiB `u8` map, block-edge
slots from `edge_slot`, hit-count classes from `edge_bucket`). The map exists only in the BIR VM:
`compiler/eval/coverage.blood` is the sole owner, and the native engine emits no edge counters. A
campaign that runs targets natively (R8 and `coag.fit`) therefore has no edge novelty signal unless
the native code writes the same map.

The map's ABI must stay Blood's. coag never re-derives coverage from a source walk; the compiler
owns code layout and therefore the edge set.

## What the tree does today (pinned at `86b9e80`)

| Concern | Owner | Exact place |
|---|---|---|
| Map width | `compiler/eval/coverage.blood` | `EDGE_MAP_BYTES = 65536` (line 14) |
| Slot hash | `compiler/eval/coverage.blood` | `edge_slot(prev, next) = ((prev >> 1) ^ next) & (EDGE_MAP_BYTES - 1)` (line 19) |
| Block location | `compiler/eval/coverage.blood` | `edge_loc(func, bb) = splitmix_mix(coverage_site_id(func, bb)) & (EDGE_MAP_BYTES - 1)`, `coverage_site_id = (func << 32) | bb` (lines 25–26, 190) |
| Hit classes | `compiler/eval/coverage.blood` | `edge_bucket`: `0,1,2,3,4-7,8-15,16-31,32-127,128+` (lines 30–39) |
| Per-run state | `compiler/eval/coverage.blood` | `EdgeCoverage { run, bits, touched, sites, seen, milestones, hits, covered }` |
| Reset | `compiler/eval/coverage.blood` | `edge_reset_run` (line 123), `begin_run` (142), `discard_run` (166) |
| Record an edge | `compiler/eval/coverage.blood` | `touch_edge(func, from, to)` (148): slot = `edge_slot(edge_loc(func, from), edge_loc(func, to))`; append to `touched` when run slot is 0; saturate at 255 |
| Fold a run | `compiler/eval/coverage.blood` | `finish_run` (173): bucket rise against `bits`, update `hits`/`covered`, drain `touched` |
| Milestones | `compiler/eval/coverage.blood` | `enter(func, 0)` (158), `note_site(func, bb)` (193), sites from `coverage_milestone_sites(m)` (220) |
| VM calls | `compiler/eval/vm_exec.blood` | `cov.enter(cid, 0)` at 207 and 577; `cov.touch_edge` + `cov.note_site` at 250–251 and 636–637 (branch/switch transitions only; returns record no edge) |
| Guided loop (VM) | `compiler/runner/selected_test_exec.blood` | `GuidedCases` (1687); `guided_start` calls `EdgeCoverage.watch(coverage_milestone_sites(m))` (1694); `begin_run` (1817); `discard_run` on skip/reject (1840, 1864); `guided_record` calls `finish_run` (1727) and grows the corpus (1729–1731) |
| Engine gate | `compiler/runner/selected_test_exec.blood` | `selected_engine` line 194 forces VM when `p.source is .Search`; `run_native_prop` line 850 refuses `.Search` |
| Terminator lowering | `compiler/llvm/body/terminators.blood` | `push_term_core` (230) matches `Jump`/`Branch`/`Switch`/`Trap`/`Interrupt`/`Return`; `push_term` (344), `push_term_with_idioms` (419), `push_term_tre` (361) |
| Function block walk | `compiler/llvm/body/function.blood` | `emit_function_blocks` (434): block label at 515; terminator dispatch at 709/714/716/718 |
| Emit context | `compiler/llvm/llvm_body.blood` | `FnCtx` (line 5), `Emit` (line 675) |
| Entry harness | `compiler/llvm/llvm_unit_entry.blood` | `push_entry_prop_loop` (946), the `-p` property loop around the dispatch call |
| Entry spec | `compiler/llvm/llvm_unit.blood` / `compiler/emit/entry.blood` | `EntryIrSpec` (477), built at `entry.blood` line 518 |
| Runtime decls | `compiler/llvm/runtime/sigs.blood` | `RT_SIGS: [RtSig; 94]` (732), `runtime_decls` (1028) |
| Runtime bodies | `compiler/llvm/llvm_rt_prelude.blood`, `compiler/llvm/llvm_unit_rt.blood` | `write_unit_runtime` (356) assembles `rt.ll` |
| Per-unit input | `compiler/llvm/llvm_unit_input.blood` | `UnitInput` (156); one option must reach every shard |

`edge_bucket` and `edge_slot` are currently `priv`. The native path must not fork them: export
them (or move them and `edge_loc` into a shared `compiler` helper) and call them from the emitter
and runtime-declaration tests.

## Instrumentation ABI

The emitter emits, per function, a call at each **taken** basic-block transition:

```llvm
; prev = edge_loc(func, from_bb), cur = edge_loc(func, to_bb), both map-local u32 constants
call void @__coag_edge(i32 %prev, i32 %cur)
```

- `prev` and `cur` are compile-time constants computed with the **same** `edge_loc(func, bb)`
  formula as `compiler/eval/coverage.blood` (`splitmix_mix((func << 32) | bb) & 0xffff`), using
  the BIR function index and BIR block ids. Do not hash LLVM block names; the slot function is
  Blood's.
- The runtime helper computes the slot with Blood's formula:
  `slot = ((prev >> 1) ^ cur) & 0xffff`. Map width is 65536 bytes; counters are saturating `u8`.
- The bucket classes are exactly `0,1,2,3,4-7,8-15,16-31,32-127,128+`; a slot is newly covered
  only when its class strictly rises against the campaign's `bits` array, exactly as
  `EdgeCoverage.finish_run`.
- Instrumented sites: every `Jump` (`br`), both arms of `Branch`, every arm plus default of
  `Switch`. `Return`, `Trap` and `Interrupt` record no edge, matching `vm_exec.blood`. Do not
  invent an entry edge or a call/return edge.
- Because a conditional branch must count only the taken arm, lower each `Branch`/`Switch` arm
  through a tiny trampoline label:
  ```llvm
  br i1 %cond, label %coag_e_1, label %coag_e_2
  coag_e_1:
    call void @__coag_edge(i32 123, i32 456)
    br label %bb_<then>
  coag_e_2:
    call void @__coag_edge(i32 123, i32 789)
    br label %bb_<else>
  ```
  For an unconditional `Jump`, the call can sit directly before the `br`. The final branch must
  keep `TermTarget`'s loop-idiom/guard target label so existing idiom lowering still enters the
  precheck.
- Milestone sites: emit `@__coag_site(i32 %func, i32 %bb)` at entry to every watched block
  (every block that calls a `sometimes`/`reachable` definition, as
  `coverage_milestone_sites` computes), and at function entry block 0; it is idempotent per
  campaign. That mirrors `cov.enter(func, 0)` and `cov.note_site(func, next)` without a per-edge
  site call.

### Runtime helper

`@__coag_edge` is the only per-edge code. It must allocate nothing and be callable with a null
map:

```text
if run == null: return                        ; pass disabled / unbound
slot = ((prev >> 1) ^ cur) & 0xFFFF           ; edge_slot
if run[slot] == 0: touched[touched_len++] = slot
if run[slot] < 255: run[slot] += 1            ; saturating u8
```

The helper also holds `touched_len` and a per-run pending milestone list. A null map is the
"off" state and is exactly one load and branch per transition, like `EdgeCoverage.on == false` in
the VM.

## The 64 KiB buffer: ownership, bind and run lifecycle

The pass never allocates or owns coverage state. The **caller** (the emitted TestBatch harness in
`entry.ll`, or coag's native harness) owns the buffers:

- `run: [65536 x i8]` — per-candidate raw counters;
- `touched: [65536 x u32]` — dirty-slot list, plus a `u64` length;
- `bits: [65536 x i8]` — highest raw count seen across committed candidates.

For the TestBatch harness, the first three are static BSS globals in `entry.ll` (no heap
allocation, allocated once per process). At `prop_init`, the harness calls:

```llvm
call void @__coag_cov_bind(ptr @coag_run, ptr @coag_touched, ptr @coag_touched_len)
```

`__coag_cov_bind(ptr run, ptr touched, ptr touched_len)` stores the pointers; binding `(null,
null)` disables. A guided build is compiled with `CoagCovMode.Guided`; every other build has
`CoagCovMode.Off`, emits no `__coag_edge` call at all, and remains byte-identical to today's IR.

Run lifecycle mirrors `EdgeCoverage` one-for-one:

| VM `EdgeCoverage` | Native runtime | Harness call site (per candidate) |
|---|---|---|
| `begin_run` → `edge_reset_run` | `__coag_cov_begin()` clears every slot in `touched`, clears `touched`, resets `hits`/milestones | before the dispatch call |
| `discard_run` → `edge_reset_run` | `__coag_cov_discard()` is the same reset, without folding into `bits` | on skipped/rejected/drifted candidates |
| `finish_run` | `__coag_cov_finish(ptr bits)` folds run into `bits` by bucket rise, updates `hits`/`covered`, commits milestone sites, drains `touched` | after dispatch, before the next trial |

The per-candidate order is the one `selected_test_exec.blood` already uses in the VM loop
(begin at 1817; discard at 1840/1864; record/finish at 1870 → 1727): begin before the candidate,
discard on reject/skip/drift, finish on pass or ordinary failure. The bucket fold must have one
owner: either the runtime helper implements the exact `edge_bucket` rule from
`coverage.blood`, or the host folds the raw touched `(slot, count)` pairs through its own
`EdgeMap`/`EdgeCoverage`. Do not implement two different fold rules; parity tests pin whichever
side is emitted to the golden vectors.

For communication from a native child to `blood test`'s parent runner, write the touched
`(u32 slot, u8 count)` pairs to a side snapshot file when the child is a guided-native child;
extend the internal `-p` argv (an internal harness protocol, not a CLI flag) with the snapshot
path. The parent feeds the pairs through its own `EdgeMap`/`EdgeCoverage` and keeps policy there.
For coag, `NativeProbe.snapshot` reads that same snapshot into `EdgeMap.add` and leaves
`EdgeMap.finish` unchanged.

## Exact file list for the upstream PR

All paths relative to `anomalyco/blood`.

1. `compiler/eval/coverage.blood` — make `EDGE_MAP_BYTES`, `edge_slot`, `edge_loc` and
   `edge_bucket` `pub` (or move them to a shared `compiler/coverage_spec.blood`). Keep the
   `EdgeCoverage` semantics untouched; add a comment that the native helper mirrors
   `begin_run`/`discard_run`/`finish_run`.
2. `compiler/llvm/llvm_body.blood` — add `CoagCovMode { Off, Guided }` and a `.Off` field to
   `FnCtx` (line 5) and `Emit` (line 675). `.Off` must leave emitted bytes unchanged.
3. `compiler/llvm/llvm_unit_input.blood` — carry `coag_cov: CoagCovMode = .Off` on `UnitInput`
   (line 156) so every shard of a guided build is instrumented identically.
4. `compiler/llvm/body/function.blood` — in `emit_function_blocks` (line 434), emit
   `@__coag_site` at watched block entries (and block 0), and call a new `push_coag_edges`
   helper before the terminator dispatch at lines 709–718. `Function`/`FnCtx` needs the module
   function index and the BIR block id; both are available in `run.ctx.f` / the block loop.
5. `compiler/llvm/body/terminators.blood` — add `push_coag_edge` and the branch/switch trampoline
   emitter used by `emit_function_blocks`; `push_term_core` (line 230) keeps its current job and
   is wrapped, not rewritten. Cover `TermTarget.LoopIdioms` / `LoopGuards` so targets still
   resolve to their precheck label.
6. `compiler/llvm/runtime/sigs.blood` — add `RT_SIGS` rows for `@__coag_edge`,
   `@__coag_site`, `@__coag_cov_bind`, `@__coag_cov_begin`, `@__coag_cov_finish` and their
   globals; bump the `[RtSig; 94]` length and update the positional assertions in
   `compiler/llvm/llvm_rt_sigs_tests.blood` (e.g. `table[93]`).
7. `compiler/llvm/llvm_rt_prelude.blood` (and its callers in `compiler/llvm/llvm_unit_rt.blood`,
   `write_unit_runtime` at line 356) — emit the helper bodies into `rt.ll` only for
   `CoagCovMode.Guided`; use the same `edge_bucket` formula. `compiler/llvm/runtime/freestanding.blood`
   gets a stub or the feature stays off for Wasm.
8. `compiler/llvm/llvm_unit.blood` — add `coag_cov: CoagCovMode = .Off` to `EntryIrSpec`
   (line 477), and pass it to the entry emitter.
9. `compiler/llvm/llvm_unit_entry.blood` — in `push_entry_prop_loop` (line 946), declare the
   static `run`/`touched`/`touched_len`/`bits` buffers, call `@__coag_cov_bind` at `prop_init`,
   and wrap the dispatch call with `__coag_cov_begin`, the reject/drift `__coag_cov_discard`, and
   `__coag_cov_finish` (plus snapshot emission in the guided-native mode). The `-p` parser gains
   the internal snapshot path argument.
10. `compiler/emit/entry.blood` — build the `EntryIrSpec` (line 518) with `coag_cov` set from the
    build request; only a guided-native test build sets `.Guided`.
11. `compiler/runner/selected_test_exec.blood` — in `selected_engine` (line 194), stop forcing VM
    for `.Search` only when the request is explicitly native and guided coverage is available;
    in `run_native_prop` (line 850), replace the `.Search` refusal with the native guided path
    that passes the snapshot path and folds the touched pairs through the same corpus update as
    `guided_record` (lines 1727–1734). No new CLI flag: `--fuzz` and the existing `--engine
    native` are the switch.
12. Tests: new `compiler/llvm/coag_cov_tests.blood` (IR shape, Off byte-identity, trampolines,
    no return edge); reset/finish unit tests compiled with clang; golden formula vectors equal to
    `coag/cov/fixtures/golden.txt` (16 bucket, 11 slot); end-to-end parity corpus test.

## Parity definition (ADR-002)

Raw slot ids are **not** comparable across engines: the VM's BIR blocks and LLVM's blocks are
different CFGs, so the same source edge can hash to different slots after inlining/threading.
Parity is therefore defined on observable, engine-independent quantities, over the same recorded
corpus and the same input sequence:

1. the **count of newly covered edges** per candidate and in total (slots whose bucket class rose);
2. the **bucket histogram** of those newly covered edges over the nine classes `0..8`;
3. the **semantic milestone set** (source-level `coverage_site_id(func, bb)`, packed
   `function << 32 | block`), which is source-level and must match exactly.

Within one engine, `bucket`, `slot` and the `finish` rule are byte-for-byte identical to
`compiler/eval/coverage.blood`; gate G4 pins them with the golden vectors in
`cov/fixtures/golden.txt` (copied from `edge_bucket`/`edge_slot`, which are `priv` upstream).

### Parity test plan

- Golden vector call test: a tiny clang-compiled driver calls the emitted `__coag_edge` on the
  16 bucket and 11 slot vectors and asserts the counter/bucket values equal the golden file.
- IR shape test: a BIR module with `Branch` emits exactly one `__coag_edge` call per arm on
  separate paths, a `Return` emits none, `CoagCovMode.Off` emits byte-identical IR, and the
  deterministic constants follow `edge_loc`.
- Lifecycle test: `begin → edges → discard → begin → edges → finish` yields the same novelty as
  one clean run; a repeated `begin → finish` yields zero hits; a bucket-class rise is counted
  once and its histogram entry is in classes `0..8`.
- End-to-end: run the same recorded corpus through VM and native and compare the three ADR-002
  quantities element-wise. Milestone set comparison uses the packed `function << 32 | block` ids.

## Cost budget

- **Target: ≤ 5% wall-clock overhead** on the repository's own bench set (as measured by
  `blood bench`), pass on versus pass off.
- **Not measured yet.** The pass does not exist in this toolchain, so no overhead figure and no
  native-vs-VM throughput ratio is claimed in this row. The ratio is recorded as unmeasured in
  `evidence/G4.md`; no 10× figure is asserted until a pass build produces one.
- Non-guided builds emit no calls (`CoagCovMode.Off`), so they cannot regress. Guided builds pay
  one load/test per transition when the map is unbound and one helper call plus map update when
  bound.

### Benchmark plan (when the pass is implemented)

1. **Microbenchmark** (Clang, same ABI): a tight loop over a fixed block-transition trace calling
   `__coag_edge` into a 64 KiB map; report ns/edge for (a) null-map check only, (b) full map
   update, averaged over enough iterations to be outside timer noise. This bounds the per-edge cost.
2. **Bench set**: build the repository's bench targets (`blood bench`) twice from the same commit,
   once with the pass opt-in off and once on a guided run, and compare the reported median wall
   times per bench. Report overhead % per bench and the worst case.
3. **Gate**: pass merges only if every bench in the set is within 5% (or an exception is documented
   with numbers); the PR includes the captured `blood bench` output.
4. **End-to-end**: once merged, R8/`coag.fit` measure native vs VM `--fuzz` exec/s per core on the
   reference target. That number lives in that row's evidence, not in this proposal.

## Open questions for the implementer

1. **Jump threading, tail-call elimination and loop idioms** can bypass or duplicate BIR blocks.
   Proposal: when `CoagCovMode.Guided` is on, disable `jump_thread`, `tail_fail`/TRE and
   loop-idiom rewrites for the instrumented body (or instrument after them) so edge counts stay
   comparable with the VM. Decide with the ≤5% bench numbers.
2. **Milestone predicate sharing**: `coverage_milestone_sites`/`reach_milestone_name` live in
   `compiler/eval/coverage.blood` and are needed by `compiler/llvm` too. Parse the BIR `m.names`
   and block calls once in a shared `compiler` helper rather than duplicating the substring rule.
3. **Exporting `edge_slot`/`edge_bucket`/`edge_loc`**: recommended, so the emitter and runtime
   tests use the one owner. Keeping them `priv` means the native helper must copy all three and
   be pinned by goldens; either way, the goldens must be checked in upstream tests.
4. **Snapshot transport**: the existing 64-byte `PropSlot` cannot carry 64 KiB. Proposal: a side
   file of touched `(u32 slot, u8 count)` pairs written once per candidate in guided-native mode,
   read by the parent runner; keep the 64-byte slot for trial progress only.
5. **Wasm32**: `compiler/llvm/runtime/freestanding.blood` has a 32-bit runtime; keep
   `CoagCovMode.Off` there until a Wasm benchmark and snapshot path exist. Native x86-64/AArch64
   first.
6. **Inlining duplication**: an inlined callee's blocks get the same `edge_loc` constants as its
   standalone body, so its edges are counted under the same slot ids. Confirm that
   `note_site`/`__coag_site` idempotence keeps the milestone set identical; add an inline test.

## Out of scope

- No change to `std.Tape`, PRNG, shrinker, verdict, corpus record format (`edges` stays the sorted
  novelty set), or the VM map's semantics.
- No new CLI flag, environment variable, or config knob.
- No replacement for the semantic signal: milestones remain source-level and both engines always
  report them.

## Upstream notes

- `edge_bucket` and `edge_slot` are `priv` in `compiler/eval/coverage.blood`. This proposal does not
  require exporting them; the native helper and `coag.cov` copy the two formulas and are pinned to
  the goldens. If upstream prefers one owner, exporting them is a compatible follow-up.
- The existing opt-in is the guided-search hook (`GuidedCases` / `EdgeCoverage.watch`); the pass
  should read the same switch rather than introduce a second one.
- `coag.cov.EDGE_SLOTS` is `65536` and its bucket classes are
  `0,1,2,3,4-7,8-15,16-31,32-127,128+`; gate G23 checks this proposal, `cov/cov.blood` and the
  runtime constants stay in sync, and `coag.cov.NativeProbe` stays empty until those invariants
  land upstream.
