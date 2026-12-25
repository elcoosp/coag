# 0001 — Native edge map: `__coag_edge(prev, cur)` at basic-block boundaries

Status: **proposal, not a merged PR** · owner: R4 (`cov` lane) · target: `anomalyco/blood`, branch `dev`
Related: `compiler/eval/coverage.blood`, `compiler/runner/selected_test_exec.blood` (guided search),
`coag.cov` (`ARCHITECTURE.md` §6.4), ADR-002 (`docs/decisions/ADR-002-parity.md`).

This document is the design and benchmark plan for the single compiler change coag depends on. No
patch was opened against `anomalyco/blood` from this row and no number in this document is a
measurement of the native pass, because the pass does not exist yet. Until it lands
`coag.cov.native_available()` is `false`, `NativeProbe` contributes no coverage, and
`coag.cov` is VM-only.

## Problem

`blood test --fuzz` steers its corpus with `blood.eval.EdgeCoverage` (a 64 KiB `u8` map, block-edge
slots from `edge_slot`, hit-count classes from `edge_bucket`). The map exists only in the BIR VM:
`compiler/eval/coverage.blood` is the sole owner, and the native engine emits no edge counters. A
campaign that runs targets natively (R8 and `coag.fit`) therefore has no edge novelty signal unless
the native code writes the same map.

The map's ABI must stay Blood's. coag never re-derives coverage from a source walk; the compiler
owns code layout and therefore the edge set.

## Proposal

An LLVM instrumentation pass, opt-in through the same guided-search path that turns on
`EdgeCoverage` today, emitting one call per basic-block transition:

```llvm
; prev = edge_loc(function, from_bb), cur = edge_loc(function, to_bb), both u32
call void @__coag_edge(i32 %prev, i32 %cur)
```

### What `__coag_edge` does

The runtime helper is the already-defined map owner, one pointer check and one increment:

```
if (map == null) return;                          // pass is opt-in, like EdgeCoverage.on
slot = ((prev >> 1) ^ cur) & 0xFFFF;              // same edge_slot as coverage.blood
if (run[slot] == 0) touched[touched_len++] = slot;
if (run[slot] < 255) run[slot] += 1;              // saturating u8 counter
```

- `map` is a caller-provided 64 KiB `run` byte array plus the run's touched list; `bits` (the
  highest raw count per slot across earlier candidates) and the bucket comparison stay where they
  are today (`EdgeCoverage.finish_run`), so `coag.cov.EdgeMap` and the interpreter agree by
  construction: same 64 KiB layout, same slot function, same bucket classes
  `0,1,2,3,4–7,8–15,16–31,32–127,128+`, same rule that a slot is newly covered only when its
  bucket class strictly rises.
- `prev`/`cur` are `u32` edge locations computed per function/block the same way the interpreter
  computes `edge_loc(func, bb)` (`splitmix_mix(coverage_site_id(func, bb)) & 0xFFFF`, or an
  equivalent per-function hash chosen to keep directionality); both are constants for a given
  build, so the call is a constant-argument helper that the optimiser can inline to a compare, a
  shift/xor/mask, and a saturating add.
- Instrumented sites: every terminator to each successor basic block (conditional branch,
  unconditional branch, switch/fallthrough), plus call edges at call/return boundaries so a call
  does not silently reset the predecessor cursor. Entry blocks are noted the way the VM's `enter`
  notes them for milestone sites; no synthetic entry edge is invented.

### Opt-in, with no new CLI flag

The pass is enabled through the existing guided-search hook (`blood test --fuzz` and
`selected_test_exec`'s `GuidedCases`, which already constructs `EdgeCoverage.watch(...)` only
when searching). No new CLI flag, environment variable, or config knob is added:
`--fuzz`/guided search is the existing switch, and a non-guided run leaves the map pointer null and
pays one predicate per block boundary, exactly as `EdgeCoverage.on == false` does in the VM.

The seal between the compiler and coag is a small runtime symbol (`__coag_edge`) and the 64 KiB
byte layout. If the host does not provide the symbol/map, code is unchanged; there is no second map
and no source-level edge id table in coag.

## Parity definition (ADR-002)

Raw slot ids are **not** comparable across engines: the VM's BIR blocks and LLVM's blocks are
different CFGs, so the same source edge can hash to different slots. Parity is therefore defined on
observable, engine-independent quantities, over the same recorded corpus and the same input
sequence:

1. the **count of newly covered edges** per candidate and in total (slots whose bucket class rose);
2. the **bucket histogram** of those newly covered edges over the nine classes `0..8`;
3. the **semantic milestone set** (source-level `coverage_site_id(func, bb)`, packed
   `function << 32 | block`), which is source-level and must match exactly.

Within one engine, `bucket`, `slot` and the `finish` rule are byte-for-byte identical to
`compiler/eval/coverage.blood`; gate G4 pins them with the golden vectors in
`cov/fixtures/golden.txt` (copied from `edge_bucket`/`edge_slot`, which are `priv` upstream).

## Cost budget

- **Target: ≤ 5% wall-clock overhead** on the repository's own bench set (as measured by
  `blood bench`), pass on versus pass off.
- **Not measured yet.** The pass does not exist in this toolchain, so no overhead figure and no
  native-vs-VM throughput ratio is claimed in this row. The ratio is recorded as unmeasured in
  `evidence/G4.md`; no 10× figure is asserted until a pass build produces one.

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
