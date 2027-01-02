# coag — roadmap (swarm)

Status: draft v1 · this file is the **single source of truth** for row status. A row is done only when its
gate has an evidence file (`evidence/G<n>.md`) and this file's status line says `done`.

Toolchain: Blood **v0.0.30** (workspace pin). Everything below is pure Blood — no `.sh`, no `.py`, no heavy YAML.

---

## Machine-readable status (updated by the closing agent of each row, in the same commit as its gate)

```yaml
rows:
  - id: R0  status: done  gate: G0  deps: []          est_agent_days: 2  lane: skeleton
  - id: R1  status: done  gate: G1  deps: [R0]        est_agent_days: 3  lane: corpus
  - id: R2  status: done  gate: G2  deps: [R0, R1]    est_agent_days: 4  lane: campaign
  - id: R3  status: done  gate: G3  deps: [R0]        est_agent_days: 4  lane: sched
  - id: R3b status: done  gate: G3b deps: [R3]        est_agent_days: 3  lane: sched
  - id: R14 status: done gate: G14 deps: [R2]        est_agent_days: 2  lane: campaign
  - id: R15 status: done gate: G15 deps: [R3, R3b]   est_agent_days: 2  lane: sched
  - id: R4  status: done  gate: G4  deps: [R1]        est_agent_days: 5  lane: cov
  - id: R5  status: done  gate: G5  deps: [R1, R2]    est_agent_days: 3  lane: fit
  - id: R6  status: done  gate: G6  deps: [R0]        est_agent_days: 3  lane: gram
  - id: R7  status: done  gate: G7  deps: [R2]        est_agent_days: 2  lane: report
  - id: R8  status: done  gate: G8  deps: [R4, R2]    est_agent_days: 2  lane: cov
  - id: R9  status: done  gate: G9  deps: [R2, R4, R5, R7]  est_agent_days: 2  lane: campaign
  - id: R11  status: done gate: M1-M5 deps: [R0, R1, R2, R4, R5, R8]  est_agent_days: 1  lane: skeleton
  - id: R13 status: done gate: G13 deps: []          est_agent_days: 1  lane: docs
  - id: R12 status: done  gate: G12 deps: [R2]  est_agent_days: 0.5  lane: campaign
  - id: R10 status: done  gate: G10 deps: [R1, R2, R7]  est_agent_days: 2  lane: cli
  - id: R17 status: done gate: G17 deps: []          est_agent_days: 0.5 lane: docs
  - id: R19 status: done gate: G19 deps: [R17]      est_agent_days: 0.5 lane: docs
  - id: R16 status: done gate: G16 deps: [R6, R2]  est_agent_days: 1  lane: gram
  - id: R18 status: done gate: G18 deps: [R2]  est_agent_days: 0.5 lane: campaign
  - id: R21 status: done gate: G21 deps: [R2, R7]  est_agent_days: 0.5 lane: report
  - id: R20 status: done gate: G20 deps: [R2, R3, R6, R7, R13]  est_agent_days: 1  lane: docs
  - id: R22 status: done gate: G22 deps: [R2, R14]  est_agent_days: 0.5 lane: campaign
  - id: R23 status: done gate: G23 deps: [R4]  est_agent_days: 0.5  lane: cov
  - id: R24 status: done gate: G24 deps: [R2]  est_agent_days: 0.5  lane: docs
  - id: R25 status: done gate: G25 deps: [R10]  est_agent_days: 0.5  lane: cli
  - id: R26 status: done gate: G26 deps: [R24, R25]  est_agent_days: 0.5  lane: cli
  - id: R27 status: done gate: G27 deps: [R26]  est_agent_days: 1  lane: cli   # coag.cli rebuilt on aorte (issue #5, scoped with AORT-1)
  - id: R28 status: done gate: G28 deps: [R27]  est_agent_days: 0.5  lane: cli  # thrombin for CLI error reporting
  - id: R31 status: done gate: G31 deps: [R1, R2, R22]  est_agent_days: 1  lane: soak  # invariants and soak
  - id: R29 status: done gate: G29 deps: [R1, R2, R6, R7, R10]  est_agent_days: 1  lane: security
  - id: R30 status: done gate: G30 deps: [R21, R2]  est_agent_days: 0.5  lane: report
  - id: R32 status: done gate: G32 deps: [R29, R31]  est_agent_days: 0.5  lane: security  # post-0.0.26 hardening pass
  - id: R33 status: done gate: G33 deps: [R3, R3b, R15] est_agent_days: 0.5 lane: sched
  - id: R34 status: done gate: G34 deps: [R27, R28]  est_agent_days: 0.5  lane: cli
  - id: R35 status: done gate: G35 deps: [R2, R30]  est_agent_days: 0.5  lane: campaign
  - id: R36 status: done gate: G36 deps: [R1, R2, R30]  est_agent_days: 0.5  lane: report  # real-disk persistence benchmark
  - id: R37 status: done gate: G37 deps: [R2, R35]  est_agent_days: 0.5  lane: campaign  # adaptive round batching
  - id: R38 status: done gate: G38 deps: [R2, R22]  est_agent_days: 0.5  lane: campaign  # width-preserving mutation and witness round trip
  - id: R39 status: done gate: G39 deps: [R0]  est_agent_days: 0.5  lane: docs  # proof-first doctrine
  - id: R40 status: done gate: G40 deps: [R2, R5, R35, R37]  est_agent_days: 0.5  lane: fit  # fit.next scan throughput recovery
  - id: R42 status: done gate: G42 deps: [R2, R5, R35, R40]  est_agent_days: 0.5  lane: campaign  # coordinator per-exec overhead cut
  - id: R43 status: done gate: G43 deps: [R2, R5, R35, R40, R42]  est_agent_days: 0.5  lane: campaign  # second coordinator overhead pass (SOTA-informed)
  - id: R44 status: done gate: G44 deps: [R2, R5, R35, R40, R42, R43]  est_agent_days: 0.5  lane: campaign  # third coordinator overhead pass and coverage floor baseline
  - id: R45 status: done gate: G45 deps: [R2, R39]  est_agent_days: 0.5  lane: docs  # README/top-level docs refresh and doc-drift gate
  - id: R46 status: done gate: G46 deps: [R2, R5, R35, R40, R42, R43, R44]  est_agent_days: 0.5  lane: campaign  # fourth coordinator overhead pass and setup-cost cut
  - id: R47 status: gated gate: G47 deps: [R2, R5, R35, R40, R42, R43, R44, R46]  est_agent_days: 0.5  lane: campaign  # fifth coordinator overhead pass: clock sampling and per-exec front-end
  - id: R48 status: gated gate: G48 deps: [R2, R5, R35, R40, R42, R43, R44, R46, R47]  est_agent_days: 0.5  lane: campaign  # pooled Target contract: reuse tape and edge buffers
  - id: R49 status: done gate: G49 deps: [R2, R5, R35, R40, R42, R43, R44, R46, R47, R48]  est_agent_days: 1  lane: campaign  # coag-owned fast tape behind additive Target opt-in (merged in v0.2.8)
  - id: R50 status: done gate: G50 deps: [R2, R5, R35, R40, R42, R43, R44, R46, R47, R48, R49]  est_agent_days: 0.5  lane: campaign  # fast-path cost cut: sorted Id lookups and short edge-scan trim
  - id: R52 status: gated gate: G52 deps: [R2, R5, R35, R40, R42, R43, R44, R46, R47, R48, R49, R50]  est_agent_days: 0.5  lane: campaign  # mutation operator cost audit: inline-always, bit-identical differential guard
  - id: R53 status: gated gate: G53 deps: [R2, R5, R35, R40, R42, R43, R44, R46, R47, R48, R49, R50, R52]  est_agent_days: 0.5  lane: campaign  # override-in-place fast replay: parent arena + read-time mutation override
  - id: R54 status: gated gate: G54 deps: [R2, R5, R35, R40, R42, R43, R44, R46, R47, R48, R49, R50, R52, R53]  est_agent_days: 0.5  lane: campaign  # arena override on the multi-worker fast slices
  - id: R62 status: gated gate: G55 deps: [R2, R5, R35, R40, R42, R43, R44, R46, R47, R48, R49, R50, R52, R53, R54]  est_agent_days: 0.5  lane: campaign  # adversarial campaign soak across the fast-tape paths
  - id: R66 status: gated gate: G56 deps: [R2, R5, R35, R40, R42, R43, R44, R46, R47, R48, R49, R50, R52, R53, R54]  est_agent_days: 0.5  lane: campaign  # multi-worker used-draw arena: no per-exec used_draws allocation
  - id: R67 status: gated gate: G67 deps: [R2, R5, R35, R40, R42, R43, R44, R46, R47, R48, R49, R50, R52, R53, R54, R66]  est_agent_days: 0.5  lane: campaign  # worker_slice bookkeeping and tape_get fast read cut
  - id: R68 status: gated gate: G68 deps: [R2, R5, R35, R40, R42, R43, R44, R46, R47, R48, R49, R50, R52, R53, R54, R66, R67]  est_agent_days: 0.5  lane: campaign  # pooled failure in the pool, bulk edge append and direct arena used_append
  - id: R69 status: gated gate: G69 deps: [R2, R5, R35, R40, R42, R43, R44, R46, R47, R48, R49, R50, R52, R53, R54, R66, R67, R68]  est_agent_days: 0.5  lane: campaign  # coordinator fold offsets, shadow merge and reused round buffers
  - id: R70 status: gated gate: G70 deps: [R2, R5, R35, R40, R42, R43, R44, R46, R47, R48, R49, R50, R52, R53, R54, R66, R67, R68, R69]  est_agent_days: 0.5  lane: fit  # plan_round single-entry energy cache and inline lookups
  - id: R71 status: gated gate: G71 deps: [R2, R5, R35, R40, R42, R43, R44, R46, R47, R48, R49, R50, R52, R53, R54, R66, R67, R68, R69, R70]  est_agent_days: 0.5  lane: campaign  # per-worker round scratch reuse
  - id: R72 status: gated gate: G72 deps: [R2, R5, R35, R40, R42, R43, R44, R46, R47, R48, R49, R50, R52, R53, R54, R66, R67, R68, R69, R70, R71]  est_agent_days: 0.5  lane: campaign  # parent arena swap and reused corpus id buffer
  - id: R73 status: gated gate: G73 deps: [R2, R5, R35, R40, R42, R43, R44, R46, R47, R48, R49, R50, R52, R53, R54, R66, R67, R68, R69, R70, R71, R72]  est_agent_days: 0.5  lane: campaign  # worker-side coverage prefilter and derived trial specs
  - id: R74 status: gated gate: G74 deps: [R2, R5, R35, R40, R42, R43, R44, R46, R47, R48, R49, R50, R52, R53, R54, R66, R67, R68, R69, R70, R71, R72, R73]  est_agent_days: 0.5  lane: fit  # plan_round selection fast path: hoisted explore threshold and precomputed division
  - id: R117 status: gated gate: G117 deps: []  est_agent_days: 1.5  lane: corpus  # COG1 width witness on the private writer (COR-09 to T0)
```

Status vocabulary: `todo` → `active` → `gated` (gate green, waiting on review) → `done`; `blocked: <reason>`
when it genuinely is. **Never `done` without `evidence/G<n>.md`.**

Total ≈ 31 agent-days across a wide DAG; the critical path is `R0 → R1 → R4 → R8` (13 days), every other row
runs in parallel off its deps.

```mermaid
flowchart LR
  R0 --> R1 --> R2
  R0 --> R3 --> R3b
  R1 --> R4 --> R8
  R1 --> R5
  R2 --> R5
  R0 --> R6
  R2 --> R7
  R2 --> R8
```

---

## Lanes — one directory owner per row (swarms do not collide)

| Lane | Owns (write) | Reads | Never edits |
|---|---|---|---|
| `skeleton` | `package.blood`, `coag.blood`, `blood-lint.json`, `gates/`, `fixtures/`, this file | everything | package bodies |
| `corpus` | `corpus/`, `fixtures/corpus/` | upstream `std/tape.blood`, `std/hash.blood` | any other lane |
| `campaign` | `campaign/` | `coag.corpus`, `coag.fit`, `coag.cov` | other lanes |
| `sched` | `sched/` | `std/tasks.blood`, `pkg/verify/linear.blood` | other lanes |
| `cov` | `cov/`, `docs/upstream/` | `compiler/eval/coverage.blood`, `compiler/runner/fuzz.blood` | compiler PR branch ≠ main repo |
| `fit` | `fit/` | `coag.corpus`, `coag.cov`, `compiler/runner/fuzz.blood` | other lanes |
| `gram` | `gram/` | `pkg/grammar`, `std/tape.blood` | other lanes |
| `report` | `report/`, `ledger/` | `coag.campaign` types | other lanes |
| `docs` | `README.md`, `examples/`, `evidence/G13.md`, this file's R13 row | everything | lane code |

Cross-lane contract changes go through `docs/decisions/ADR-NNN-*.md` **first**, then one commit touching the
contract, then the lane that consumes it. A row that finds a missing upstream helper stops and files the
gap (see `AGENTS.md`).

---

## Meta-gates (permanent, every row keeps them green)

| Id | What | How |
|---|---|---|
| M1 **mutation** | coag's own logic caught by mutation | `verify.breaks` on corpus codec, cmin, fitness score; `assert_all_break` |
| M2 **determinism** | same seed, same witness, on VM; same witness after re-shard across worker counts | replay a recorded `bt1_` under `workers: 1, 4, 8` → identical `FailureId` |
| M3 **budget** | `@budget(max_heap_allocs: 0)` on hot helpers | private test wrappers, upstream idiom |
| M4 **goldens** | COG1 encode/decode + edge `bucket`/`slot` vectors byte-identical across VM / native / WASM | `fixtures/` |
| M5 **drift-fuzz** | the driver itself is diff-fuzzed (VM vs native verdicts on the same tape) | `tools/diff-fuzz` pattern, scoped to `coag.campaign.replay` |

---

## R0 — skeleton, contracts, goldens foundation

**Depends:** none. **Est:** 2 agent-days. **Lane:** skeleton.

Deliver:

- `package.blood` with `caps: []`, `test_caps: [.Clock, .Env, .Fs, .Scheduler, .Stdio]`, test batch, and one
  child `package.blood` per §3 directory (dotted names `coag.corpus` … `coag.report`, `namespace coag.<x>`
  in every file, siblings listed in `deps` — required since v0.0.23 for scoped dot-calls).
- `coag.blood` facade: docs only.
- Public signature skeletons of §6 (bodies `fail .Todo` or minimal), so every lane compiles against a fixed
  contract from hour one.
- `blood-lint.json` `{"lexicon": true}`; `.gitignore` for `.coag/`, `out/`.
- `fixtures/` seeded from upstream: a handful of `bt1_` tokens generated by real `blood test` runs, one
  corpus record per kind, edge bucket vectors.

**Gate G0** — `blood test -k "gate G0"`: workspace loads; every package's public surface compiles; COG1
round-trip is byte-identical across VM, native, WASM for every fixture (M4); `blood check` and `blood lint`
are clean on the whole tree.

---

## R1 — `coag.corpus`

**Depends:** R0. **Est:** 3 agent-days. **Lane:** corpus.

Deliver: `Id`, `Record`, COG1 encode/decode (§5.1), segmented append-only store with CRC and fail-closed
open, `Store.put/get/len/ids`, `minimise` (greedy set-cover, deterministic ties), failure dedup by
`(FailureId, top-8 edge sig)`, ShortLex tie-break via `std.tape.shortlex_lt`, promotion writer that emits
`regress:` lines via `std.tape.replay_token`. ADR-001 (corpus growth policy) merged.

**Gate G1** — `blood test -k "gate G1"`: on a fixture corpus of ≥ 500 recorded entries, `minimise` keeps
**≤ 60% of records at equal edge-bucket coverage** (≥ 40% reduction), deterministic across 3 runs and two
process invocations; dedup collapses every duplicate pair; corrupt frame → `Error.Corrupt` (not a
truncation); M1 mutation gate on encode/decode/cmin; M3 budget on encode into a caller buffer.

---

## R2 — `coag.campaign`

**Depends:** R0, R1. **Est:** 4 agent-days. **Lane:** campaign.

Deliver: `Options`, `Target`, `run`, `replay`; `PoolTasks` fan-out with `SplitMix64` seed algebra (§4.1);
one `SimHost` + arena per worker; `Channel` to a single store writer; `CancelSource` stop on first violation;
coordinator-side strict replay (`std.Tape.replaying_strict`) before any recording; telemetry (exec/s,
accepted/rejected, corpus growth) as ledger-ready `Stats`. ADR for trap handling on the native engine.

**Gate G2** — `blood test -k "gate G2"`: on a CPU-bound reference target, exec/s scales with workers at
`1, 2, 4, 8` (≥ 3.5× from 1 to 8, or a documented memory-bandwidth ceiling with numbers); every recorded
failure replays identically **serially** and under `workers: 1, 4, 8` (M2); cancel stops within one iteration
(measured); zero heap allocation growth across 10⁴ iterations of the driver loop (M3 on the loop body).

---

## R3 — `coag.sched` (PCT)

**Depends:** R0. **Est:** 4 agent-days. **Lane:** sched.

Deliver: `Plan`, `Sched`, `run`, `fork`, `yield_point`; owned primitives `Cell`/`Chan`/`Lock`; PCT priority
assignment + depth change points drawn from the **same tape** as data (§6.3); joint-tape witness →
`bt1_`; history builder to `Call` list for `Spec.linearizable`; sort/renumber of fiber ids stable across
replays. ADR-004 (who builds histories) merged.

**Gate G3** — `blood test -k "gate G3"`: a seeded KV model with a known lost-update race is found within
the configured step budget; its witness replays to the same `FailureId` on a fresh tape; `Spec.linearizable`
confirms it; shrinking with `ShrinkCursor.for_frames` reduces the schedule to a minimal frame count (report
the before/after frame counts in the evidence).

## R3b — `coag.sched` (DPOR)

**Depends:** R3. **Est:** 3 agent-days. **Lane:** sched.

Deliver: access sets on owned primitives, vector-clock happens-before, sleep sets; `Mode.Dpor` selects
exploration offline over the recorded trace. Scope limit documented: only owned primitives are observed.

**Gate G3b** — `blood test -k "gate G3b"`: on the same KV model, DPOR explores **fewer** complete
interleavings than PCT at equal bug-finding on a bounded space (numbers in evidence), and never reports a
false `Violated` (oracle confirms every witness).

---

## R15 — race campaigns

**Depends:** R3, R3b. **Est:** 2 agent-days. **Lane:** sched (`sched/`, `gates/g15.blood`, `evidence/G15.md`).

Deliver: `coag.sched.race_campaign` (ADR-012): driven by a campaign seed, runs a bounded number
of PCT or DPOR explorations of a user-supplied body over the owned primitives through
`explore_seeded`; every visited history is fed to the caller's `Spec.linearizable` /
`Spec.conform` oracle; oracle-confirmed violations are deduplicated by `FailureId`, minimised
(`ShrinkCursor.for_frames` for PCT, shortest prefix for DPOR), strictly replayed, and recorded as
`bt1_` tokens. Same campaign seed → same witness set and traces.

**Gate G15** — `blood test -k "gate G15"`: a seeded KV race model run through the race campaign
finds the lost-update race within the leaf budget; every recorded witness replays strictly and is
oracle-confirmed; the same seed reproduces the same `FailureId` set and token; two different
seeds produce different exploration traces (counts and tokens in evidence); DPOR mode finds and
replays the same race.

---

## R4 — native coverage (compiler PR) — **critical path**

**Depends:** R1. **Est:** 5 agent-days. **Lane:** cov.

Deliver: `docs/upstream/0001-native-edge-map.md` (proposal, ABI, cost budget ≤ 5%, parity definition);
implementation branch of the pass against `anomalyco/blood` in a fork, PR opened upstream; `coag.cov.Probe`,
`EdgeMap`, `bucket`/`slot` with golden vectors from the upstream implementation; `VmProbe` wired to the
interpreter map; `NativeProbe` behind the pass. ADR-002 (parity definition) merged.

**Gate G4** — `blood test -k "gate G4"`: bucket/slot golden vectors match upstream byte-for-byte (M4); the
same recorded corpus steers both engines and yields the same **newly-covered edge count and bucket histogram**
per §6.4; native target is **≥ 10×** the VM `--fuzz` throughput per core on the reference target (evidence
prints both numbers); the PR is open with CI green or merged.

Interim state if the PR stalls: `coag.cov` stays VM-only, `coag.fit` runs on the semantic signal alone, and
R8 is marked `blocked: upstream PR`. Do not fake the map.

---

## R5 — `coag.fit`

**Depends:** R1, R2. **Est:** 3 agent-days. **Lane:** fit.

Deliver: `Schedule`, `Mode`, `Pick`, `next`, `record`, `score`; mutation operators lifted from
`compiler/runner/fuzz.blood` with width-masking; AFLFast-style energy with hit decay; `.Rare` picks the
rarest bucket; semantic half from `ReachTracker` watermarks; selection RNG derived from the campaign seed.
ADR-003 (watermark normalisation) merged.

**Gate G5** — `blood test -k "gate G5"`: fixed budget and seed, ledger shows `.Fast` covering **strictly
more** bucket classes than `.Explore` on both reference targets across 3 seeds; selection sequence is
reproducible from the seed alone; `fit.score` is allocation-free (M3); `verify.breaks` mutation gate on the
energy formula (M1).

---

## R6 — `coag.gram`

**Depends:** R0. **Est:** 3 agent-days. **Lane:** gram.

Deliver: `Grammar`, `dir`, `dir_str`; tape-driven derivation with marks per repeat; ADR-005 (`pkg/grammar`
reuse decision) merged. Subset only: EBNF → bytes.

**Gate G6** — `blood test -k "gate G6"`: on the repo's own expression grammar or a JSON subset, generated
inputs are always accepted by the reference parser; deep branches of that parser are reached (report depth
distribution); deleting one span from a derivation yields a shorter accepted input (shrink-by-deletion works
in one probe); a seeded parser bug planted in the fixture is found and shrunk to a small input.

---

## R7 — `coag.report`

**Depends:** R2. **Est:** 2 agent-days. **Lane:** report.

Deliver: `Entry`, `append` (JSONL, `schema_version: 1`), `sarif` (2.1.0, one rule per `FailureKind`),
`ratchet`, `render` (`pkg/tui`); CI-style consumer script as a Blood test. ADR-006 (retention) merged.

**Gate G7** — `blood test -k "gate G7"`: ledger line round-trips through `std.json`; SARIF validates against
the golden schema shape and carries one finding per promoted failure with its `bt1_` token in `properties`;
ratchet returns non-zero on a seeded coverage drop and zero on equal coverage; TUI renders a 16-row frame
snapshot matching its golden.

---

## R8 — WASM campaigns + native-vs-WASM differential

**Depends:** R4, R2. **Est:** 2 agent-days. **Lane:** cov.

Deliver: corpus replay on the WASM target; property-level differential (same tape → same verdict on native
and WASM, drift on mismatch); ledger records the engine tuple.

**Gate G8** — `blood test -k "gate G8"`: a fixture corpus replays with byte-identical verdicts on VM, native
and WASM; a planted engine divergence is detected as `Violated` with kind `DiffDiverge`; the differential run
fits the M5 drift-fuzz harness.

---

## R13 — user-facing docs

**Depends:** none. **Est:** 1 agent-day. **Lane:** docs.

Deliver: root `README.md` (thesis, toolchain pin, gate/test commands, one-line module map,
copy-pasteable quickstart, 4-bullet determinism contract, honest limitations, status table
mirroring this file) and `examples/quickstart.blood`, a runnable example on the real filesystem
that drives `coag.campaign.run_campaign_example`, `coag.corpus.Store`, `coag.sched.run_report` /
`coag.sched.replay` and `coag.report`.

**Gate G13** — `blood test -k "gate G13"` plus the quickstart command run: the README's code blocks
are real (the quickstart runs and its output is in `evidence/G13.md`), and every claim in the
README matches a measured evidence line or an explicit limitation.
## R12 — stabilise the G2 scaling gate

**Depends:** R2. **Est:** 0.5 agent-day. **Lane:** campaign (gate file in `gates/g2.blood`).

`gates/g2.blood`'s scaling test timed out (30 s default) and reported 93 % on a shared host at
load ~30, although the clean measurement was 6.43× (evidence/G2.md). Re-measure with an equal
per-worker window (`max_execs = 2000 * workers`, `G2_ROUNDS` 2000), three interleaved best-of-N
rounds with alternating worker order, and assert the **minimum** per-round 8/1 ratio ≥ 350 %.
Blood 0.0.23 exposes no CPU time or load average to a `caps: []` package (see evidence/G12.md
Upstream gaps), so host contention is diagnosed from the spread of the 1-worker rates across
rounds: when the minimum ratio is below 350 % and the rate spread ≥ 120 % (or the host exposes
< 4 runnable workers) the test calls `std.test.skip` with the raw rates instead of a false green;
a stable low ratio still fails. Also records the `coag.campaign.Options.max_secs` defect found
while sizing the window (its deadline timer restarts per worker slice).

**Gate G12** — `blood test -k "gate G2"` on `evidence/G12.md`'s commit: the other three G2 tests
pass and the scaling case reports either a pass with ratio ≥ 350 % on an unloaded host or a
diagnostic `skip` under host load; `blood check` and `blood lint` clean. Status stays `active`
until a green scaling pass is observed on an unloaded host; evidence/G12.md records the loaded-host
skip observed on 2026-12-26. No threshold was lowered.

---
## R10 — the coag CLI

**Depends:** R1, R2, R7. **Est:** 2 agent-days. **Lane:** cli.

Deliver: `cli/` package `coag.cli` with entry `coag.cli.main`; subcommands `run` (`--seed`,
`--execs`, `--workers`, `--ledger`), `replay <bt1_>`, `corpus cmin --dir`, and
`ratchet --baseline A --current B` (exit 0/1 via `coag.report.ratchet`). Handlers live in the
nested `coag.cli.api` package so `gates/` can test them without depending on the entry package
(Blood 0.0.23 native solve refuses generics in a depended-on entry package).

**Gate G10** — `blood test -k "gate G10"`: each subcommand handler returns the expected result
on a fixture (run emits a ledger, replay reproduces a recorded `FailureId`, cmin reduces entries
and bytes, ratchet exits 1 on a coverage drop and 0 on equal coverage); `blood build` produces
a binary that runs (`evidence/G10.md`).

## R14 — per-worker simulated host

**Depends:** R2. **Est:** 2 agent-days. **Lane:** campaign (`campaign/`, `gates/g14.blood`).

Deliver: an optional `Target.sim_host() -> bool` hook and `coag.campaign.sim_host_enter` /
`sim_host_leave` helpers (ADR-012) that move the trial tape through `std.sim.TapeCtrl`, so a
target runs inside a fresh `std.sim.SimHost` per iteration (clock, fs faults, net and random all
drawn from the same tape as its data). No existing signature changes.

**Gate G14** — `blood test -k "gate G14"`: a fixture target observes simulated clock steps and
`SimFs` faults that vary with the seed; replay of a witness reproduces the exact simulated
sequence (compared by digest); the campaign reproduces the same failure set with workers `1` and
`8`; same trial seed yields the same simulated fault sequence.
## R17 — contract sync

**Depends:** none. **Est:** 0.5 agent-day. **Lane:** docs (`ARCHITECTURE.md`, `README.md` fact fixes,
`gates/g17.blood`, `evidence/G17.md`, this row).

The architecture was written before the lanes; ADR-001..011 amended several contracts. Rewrite the
affected ARCHITECTURE sections so they state what shipped, mark deferred work (native coverage pass,
WASM, native trap catching, `pkg/tui` binding, SoA/SIMD tables, campaign `ReachTracker` wiring) as
deferred, and add a "Contract delta" table mapping each ADR to the section that reflects it.

**Gate G17** — `blood test -k 'gate G17'`: the architecture's externally visible invariants hold
in-process — `EDGE_SLOTS == SAT_SLOTS == 65536`, the nine bucket-class boundaries, `SCHEMA_VERSION
== 1`, frame constants, documented `Options`/`Schedule`/`Plan` field names and defaults, COG1
header/version and body-only content id, ratchet exit codes, and the live/deferred engine tuple.

---
## R16 — grammar-driven campaign

**Depends:** R6, R2. **Est:** 1 agent-day. **Lane:** gram (`gram/campaign.blood`, `gates/g16.blood`).

Deliver: a `coag.gram.Check` checker trait, a `coag.gram.Target<C>` implementing
`coag.campaign.Target` that derives one input per trial with `coag.gram.dir` and runs the checker,
`coag.gram.derive<C>` / `feed<C>` pure-tape helpers, and `coag.gram.run<C>(Options) -> Report`
which shrinks each recorded campaign witness with `std.tape.ShrinkCursor` under the same-`FailureId`
predicate and strictly replays the shrunk `bt1_` token. Grammar inputs stay pure tape. ADR-012
records the `coag.gram -> coag.campaign` dependency direction.

**Gate G16** — `blood test -k "gate G16"`: with the G6 JSON-subset grammar and seeded mutant
parser, the grammar campaign finds the bug, the shrunk witness is accepted by the reference parser
and rejected by the mutant, its `bt1_` token replays to the same `FailureId`, the witness is no
larger than G6's shrunk size (measured 715 → 2 bytes, ≤ G6's 2), and one-span deletion shrinks a
derivation through the campaign path in one probe (29 → 25, 2 steps). Numbers in `evidence/G16.md`.

---
## R18 — bound `max_secs` correctly

**Depends:** R2. **Est:** 0.5 agent-day. **Lane:** campaign (`campaign/`, `gates/g18.blood`).

R12 recorded in `evidence/G12.md` that `coag.campaign.Options.max_secs` did not bound a run: each
worker slice started a fresh `std.time.Timer`, so the deadline never accumulated across rounds and
`max_execs: 0, max_secs: 1` ran until the test timeout. Measure the deadline from the run-start
timer once, check it before each round and before each trial so a run stops within one iteration
after the deadline, and return `Unknown(.BudgetExceeded)` (never `Violated`, never a silent pass).

**Gate G18** — `blood test -k "gate G18"`: with `max_execs: 0` and `max_secs: 2` an open-ended
campaign stops within one iteration after the deadline and returns `Unknown(.BudgetExceeded)`
(elapsed and exec count reported); a campaign with `max_secs: 0` still completes its exec budget.
## R19 — decision-record hygiene

**Depends:** R17. **Est:** 0.5 agent-day. **Lane:** docs (`docs/decisions/`, `gates/g19.blood`,
`evidence/G19.md`).

Fix stale ADR H1 numbers and cross-references without renaming files, refresh stale consumer/amends
lines to the merged tree, add `docs/decisions/README.md` as a one-line index (number, title, status,
row), and keep it mechanically checked.

**Gate G19** — `blood test -k 'gate G19'`: the index lists every `ADR-*.md` file in
`docs/decisions/` and every ADR H1 number matches its filename.

## R21 — bench ledger harness

**Depends:** R2, R7. **Est:** 0.5 agent-day. **Lane:** report (`cli/api/bench.blood`,
`gates/g21.blood`, `evidence/G21.md`).

Deliver a small benchmarking helper over `coag.campaign` that measures, for a given campaign
target, exec count, elapsed ns, exec/s, edges and corpus entries, returned as a JSON-encodable
`coag.cli.api.BenchRow`. It lives in `coag.cli.api` because `coag.report` is below
`coag.campaign` in the dependency graph. Timing is recorded, never asserted on.

**Gate G21** — `blood test -k 'gate G21'`: a 2000-exec campaign target returns a `BenchRow` with
`execs == 2000`, `exec_per_s > 0`, and the row round-trips through `std.json`; measured timing
numbers are printed and recorded in evidence without timing thresholds.
## R20 — runnable examples suite

**Depends:** R2, R3, R6, R7, R13. **Est:** 1 agent-day. **Lane:** docs (`examples/`, `gates/g20.blood`, `evidence/G20.md`).

Deliver runnable, idempotent examples beyond the quickstart covering the merged stack end to end:
a seeded KV race campaign with the `Spec.linearizable` oracle, a JSON-subset grammar campaign
with a seeded multi-digit defect, a `Target.sim_host()` campaign observing simulated clock/fs
faults, and a CLI-free campaign-run -> `report.Entry` ledger -> `report.ratchet` flow.

**Gate G20** — `blood test -k 'gate G20'`: every example test in `examples/` runs green in the
normal suite and the gate calls the four exported example entry points and checks their results
(witness token replay, shrunk grammar witness, simulated-host digest replay, ratchet pass and
exit code); `blood check` and `blood lint` clean.

## R22 — fix sim-host drift under `stop_on_failure: false`

**Depends:** R2, R14. **Est:** 0.5 agent-day. **Lane:** campaign (`campaign/`, `gates/g22.blood`,
`evidence/G22.md`).

`evidence/G20.md` reported that with `stop_on_failure: false` a 128-exec simulated-host campaign
observed `stats.drifts > 0` on mutated trials. Root cause: `coag.fit.mutate` masks a mutated slot
with `safe_width(parent_draw)` (a power-of-two bound), so a mutated draw can exceed the width the
target actually passed to `std.Tape.pick`; the clamping `Tape.replaying` trial silently read it as
`0`, and the raw draw was then handed to the strict replay, which reports a width drift. Fix the
campaign to canonicalise a failing trial's draws by replacing each out-of-width slot with the `0`
the clamping trial read and re-checking strictly until `std.tape.check_exact` is `None`; only then
record the witness and its `bt1_` token. Add a regression test and gate.

**Gate G22** — `blood test -k 'gate G22'`: a simulated-host campaign with `stop_on_failure: false`
over 256 execs reports `drifts == 0`, `replayed == failures`, and every recorded witness replays
serially through `coag.campaign.replay` to the same `FailureId` (counts recorded in
`evidence/G22.md`).

---

## Definition of done for any row

1. Its gate test exists in `gates/`, title starts with `gate G<n>`, and runs green: `blood test -k "gate G<n>"`.
2. `evidence/G<n>.md` holds: date, commit, exact command, raw output tail, measured numbers, and — for any
   threshold — the ledger excerpt that produced it.
3. `blood check` and `blood lint` clean on the touched tree; `blood test` on the lane's tests green.
4. Meta-gates M1–M5 still green for the touched code.
5. `ROADMAP.md` status line flipped in the same commit, with an ADR if a contract changed.
6. No stub left where the gate claims behaviour; honest gaps listed under `## Known gaps` in the evidence.

---

## R23 — upstream native edge map: implementation-ready spec

**Depends:** R4. **Est:** 0.5 agent-day. **Lane:** cov (`docs/upstream/`,
`gates/g23.blood`, `evidence/G23.md`).

Extend `docs/upstream/0001-native-edge-map.md` into a spec a Blood contributor can implement
without re-deriving the design: pinned reference line numbers, the exact emitter/runtime/harness
files to touch, the `__coag_edge` + `__coag_cov_*` ABI, how the caller-owned 64 KiB buffer is
bound and reset (`begin_run`/`discard_run`/`finish_run` semantics), opt-in with no new CLI flag,
parity tests, and open questions. No compiler is edited here.

**Gate G23** — `blood test -k 'gate G23'`: the proposal and `cov/cov.blood` agree on the edge map
invariants (`EDGE_SLOTS == 65536`, bucket classes `0,1,2,3,4-7,8-15,16-31,32-127,128+`), and the
proposal names the ABI, lifecycle and exact upstream files so drift is caught.

---

## R24 — flagship demo target: a legible planted parser bug

**Depends:** R2. **Est:** 0.5 agent-day. **Lane:** docs (`examples/`, `gates/g24.blood`,
`evidence/G24.md`).

Add `coag.examples.DemoParserTarget`: draws a 1..=4 digit string from tape spans, checks a planted
JSON-number parser against the reference rule (a run of digits, no leading zero unless "0"), and
fails with the human detail `parser rejects a valid number: "<input>"` under FailureId suite
`coag.demo` when they disagree. The seeded bug rejects every multi-digit number (mirrors the G16
mutant). `coag.examples.demo_campaign(seed)` runs it with sensible defaults and returns the `Run`;
`coag.examples.demo_shrink(witness)` shrinks with `std.tape.ShrinkCursor` and strictly replays the
shrunk `bt1_` token.

**Gate G24** — `blood test -k 'gate G24'`: the campaign finds the bug, the shrunk witness is tiny
(≤ 4 bytes, printable digit string), and its `bt1_` token replays through `coag.campaign.replay` to
the same `FailureId`. Numbers and the witness bytes are in `evidence/G24.md`.
## R25 — human output for the CLI

**Depends:** R10. **Est:** 0.5 agent-day. **Lane:** cli (`cli/`, `gates/g25.blood`,
`evidence/G25.md`).

Deliver: a human-readable report renderer in `coag.cli.api` (`Style` `Plain`/`Color`,
`style_for`, `render_run`, `render_replay`, `render_cmin`, `render_ratchet`, `strip_ansi`)
wired into `cli/main.blood` with a `--color` flag on every subcommand. Plain output is the
default and uses aligned labelled blocks: header (campaign, hex seed, workers), divider,
stats with thousands separators and units, a `FAIL` block (detail, shrunk witness size,
`FailureId`, `bt1_` token) and a `next` block with the exact replay command; replay reads as
a confirmation (`✔ reproduced  <FailureId>` / `✔ passes`). Colour is ANSI only (red/green
verdict, cyan token, dim labels) and a non-empty `NO_COLOR` forces plain. The existing
`run_text`/`replay_text`/`cmin_text`/`ratchet_text` keep their outputs so G10 stays stable.

**Gate G25** — `blood test -k 'gate G25'`: plain report has the header, stats, `FAIL` and
`next` blocks and is deterministic; colour wraps only with ANSI and strips clean to plain;
`NO_COLOR` forces plain; replay confirms reproduction and passes; `blood build
coag.cli.main` still succeeds and its run prints the new report (`evidence/G25.md`).

---

## R26 — `coag demo`: the guided three-beat command

**Depends:** R24, R25. **Est:** 0.5 agent-day. **Lane:** cli (`cli/`, `gates/g26.blood`,
`evidence/G26.md`).

Deliver: a `coag demo` subcommand (`--seed`, `--execs`, `--workers`, `--color`) that runs the
flagship `DemoParserTarget` campaign over a fresh default store (`.coag/demo-corpus`, ledger
`.coag/demo-ledger.jsonl`), shrinks the witness with `demo_shrink`, and renders a three-beat
narrative: a one-line premise naming the target and its reference rule; the campaign report
blocks; the shrunk witness as readable text (`"10"`, 2 bytes) with before/after size,
`FailureId` and `bt1_` token; the live strict-replay confirmation (`✔ reproduced`); and a
`next` block with the replay command, `blood test -k 'gate G24'` and the store/ledger paths.
Plain by default; `--color` opts into ANSI and a non-empty `NO_COLOR` keeps it plain.
`coag.examples.demo_campaign_with` carries the explicit budget/workers/store so the flags are
the ones that actually run; `demo_campaign` keeps its G24 defaults.

**Gate G26** — `blood test -k 'gate G26'`: on a fresh store the demo runs end to end and its
rendered output contains the premise line, a `FAIL` block with the readable witness `"10"`,
its `FailureId` and `bt1_` token, and the replay confirmation; rendering is deterministic,
colour strips back to plain, and `NO_COLOR` forces plain (`evidence/G26.md`).

---

## R31 — invariants and soak

**Depends:** R1, R2, R22. **Est:** 1 agent-day. **Lane:** soak (`gates/g31.blood`,
`evidence/G31.md`).

Deliver property and soak tests over the shipped campaign/corpus invariants: COG1 encode/decode
round-trip over random records, store `put` idempotence and insertion-order-independent
`minimise`, narrow-width mutated witness canonicalisation over a deterministic seed fuzz, and a
short soak (32 seeds x 512 execs) checking zero drifts, serial witness replays and non-decreasing
edge coverage across an increasing-budget ladder.

**Gate G31** — `blood test -k 'gate G31'`: all four property/soak tests pass; the soak records
zero drifts, replays every witness through `coag.campaign.replay` to the same `FailureId`, and the
budget ladder never lowers cumulative novel edges or corpus size (`evidence/G31.md`).
## R29 — security: threat model, parser audit, adversarial corpus

**Depends:** R1, R2, R6, R7, R10. **Est:** 1 agent-day. **Lane:** security (`docs/THREAT-MODEL.md`,
`docs/SECURITY-AUDIT.md`, `gates/g29.blood`, `evidence/G29.md`).

Deliver a threat model for everything coag accepts from outside its trust boundary, a per-parser
audit of the COG1 corpus decoder and store frame scanner, the EBNF reader and derivation engine,
the ledger/SARIF codec, the CLI argument surface, and hostile-target outputs; fix every reachable
trap or unbounded-work path at its root; and add a deterministic adversarial-corpus regression gate
(`gates/g29.blood`) covering truncated/oversized/overflowing/non-canonical COG1 inputs, valid-CRC
garbage frames, out-of-range spans and edge slots, deep/cyclic/explosive grammars, JSON injection
strings and hostile ledger lines, malformed `bt1_` tokens, and a target returning huge edge vectors
and huge detail strings.

**Gate G29** — `blood test -k 'gate G29'`: every adversarial input returns a named `Error` variant
or a bounded `Option.None`/`Unknown` result, never a trap, OOB index, integer overflow, or
unbounded allocation; the deterministic random-byte corpus loop never traps; JSON/SARIF output
round-trips hostile strings; hostile ledger lines and `bt1_` tokens fail cleanly; and a hostile
target's ledger/stats stay bounded (measured numbers in `evidence/G29.md`).
## R30 — honest benchmarks vs `blood test --fuzz`

**Depends:** R21, R2. **Est:** 0.5 agent-day. **Lane:** report (`cli/api/bench.blood`,
`docs/BENCHMARKS.md`, `gates/g30.blood`, `evidence/G30.md`).

Deliver a reproducible committed harness comparing `coag.campaign` against Blood's built-in VM
fuzzer (`blood test --fuzz 2s`) on the same target expressed twice: a `coag.campaign.Target`
(`coag.cli.api.BenchTarget`) and a `(seed, mut tape)` property test, both checking the JSON-number
rule on a 1..=4 digit draw. Measure exec/s at 1 and 8 workers with corpus on and off, a tiny
256-exec budget, fuzz `2s` / `256` / `50` candidate budgets, and startup overhead. Record hardware,
exact commands and raw output. State plainly where coag loses (corpus-on cost, 8-worker scaling
under contention, no automatic basic-block coverage) and that the comparison has a native-vs-VM
confound.

**Gate G30** — `blood test -k 'gate G30'`: the harness runs and prints the table (no timing
thresholds asserted); the `G30:TABLE` block in `docs/BENCHMARKS.md` matches `evidence/G30.md`;
`docs/BENCHMARKS.md` has a `Where coag loses` section.

## R32 — post-0.0.26 hardening pass

**Depends:** R29, R31. **Est:** 0.5 agent-day. **Lane:** security (`gates/g32.blood`,
`evidence/G32.md`).

Re-run the security and soak lanes on the 0.0.26 toolchain and add the two inputs the 0.0.26 upgrade
made new: structural mutations of an encoded COG1 record (truncate, bit flip, trailing byte) and a
wider soak (64 seeds at four workers). The mutated bytes must land in `Error.Corrupt` or decode and
re-encode to themselves; the soak must keep zero drifts and replay every witness.

**Gate G32** — `blood test -k 'gate G32'`: 4096 mutated encodings all accepted-and-stable or refused as
`Error.Corrupt`; the 64-seed soak shows zero drifts and 100 % strict replays (numbers in
`evidence/G32.md`).

## R33 — adversarial pass on the schedule lane

**Depends:** R3, R3b, R15. **Est:** 0.5 agent-day. **Lane:** sched (`gates/g33.blood`,
`evidence/G33.md`, `sched/`).

Give `coag.sched` its first adversarial pass: zero, one and many tasks (including duplicate
identical tasks), max-u32 plan threads/steps/depth, too-short and malformed `bt1_` tapes, bad race
seeds and zero/huge budgets, out-of-range DPOR schedules, explosive interleaving spaces, and
shrinking odd-frame schedule witnesses. Every input returns a named error or a bounded result;
hardening clamps plan threads/steps and race budget/exploration runs, rejects drifted shrink
candidates, and records `minimised` only when a candidate actually shrank.

**Gate G33** — `blood test -k 'gate G33'`: degenerate/huge plans stay bounded (steps ≤ 4096, draws
≤ 12,000), short/malformed tapes return `Error.Drift`/`Error.Malformed`, hostile race seeds and
budgets stay within the measured caps, and an odd-frame shrunk witness strict-replays to the same
`FailureId` (numbers in `evidence/G33.md`).

## R34 — adversarial pass over aorte argv and thrombin error rendering

**Depends:** R27, R28. **Est:** 0.5 agent-day. **Lane:** cli (`gates/g34.blood`, `evidence/G34.md`).

The CLI gained two new surfaces on 0.0.26 — the aorte argv parser and the thrombin diagnostic
renderer. Feed both hostile input: empty tokens, `--`, `--seed=-1` and u64 overflow, repeated flags,
unknown flags, a ledger path with newlines and quotes, a 256-case deterministic argv fuzz, and error
detail carrying ANSI escapes, control characters and a 4 KiB string. Every input must end in a parser
verdict or a bounded diagnostic, never a trap.

**Gate G34** — `blood test -k 'gate G34'`: 25 hostile vectors + 256 fuzz vectors all end in a parse
or a usage verdict (exit 2, or 0 for help/version); the renderer keeps a 4 KiB `why` bounded and the
diagnostic carries its `COAG-CLI` code (numbers in `evidence/G34.md`).

## R35 — campaign corpus-on scaling (8 workers)

**Depends:** R2, R30. **Est:** 0.5 agent-day. **Lane:** campaign (`campaign/campaign.blood`,
`gates/g35.blood`, `evidence/G35.md`).

The 2026-12-29 G30 benchmark measured 0.79× throughput at 8 workers with the corpus on
(40,887 vs 51,614 exec/s) despite 1.15× corpus-off scaling. Profiling the coordinator loop
showed the serialised cost: a populated corpus capped a round at 16 picks, so a 2000-exec run
paid 112 worker barriers and 1775 `coag.fit.next` calls (~32 ms of the 39 ms 1-worker run).
Plan the same 1024-pick batch the empty-store path already used, so the round count drops to 2
and fit planning stops being the bottleneck; no threshold is lowered and the tape stays the only
nondeterminism.

**Gate G35** — `blood test -k 'gate G35'`: the G30 harness's corpus-on 1-worker and 8-worker
cells (best of 5, fresh stores, same seed) measure the 8-worker rate at least 1 worker's
(scale ≥ 100% vs the 0.79× baseline) and the 1-worker rate above 100,000 exec/s, with identical
novel-edge count and corpus size at both worker counts; the gate skips under measured host
instability the way G2 does (numbers in `evidence/G35.md`).

## R36 — real-disk persistence benchmark and append hotspot

**Depends:** R1, R2, R30. **Est:** 0.5 agent-day. **Lane:** report/corpus
(`corpus/corpus.blood`, `campaign/campaign.blood`, `gates/g36.blood`, `evidence/G36.md`,
`docs/BENCHMARKS.md`).

G30/G35 measured the "persistent corpus" on `std.sys.MemFs` (RAM), so the public numbers were not
disk numbers. Add a gate that runs the same `BenchTarget` (2000 execs, 1 and 8 workers, best of 5)
on `std.sys.SystemFs` against a `/tmp` scratch corpus whose novel records really append to
`seg-NNNN.cog`, clean the scratch, and put the SystemFs (disk) row next to the MemFs (RAM) row in
the benchmark page. `blood profile` blamed the per-record open/write/close in `Store.put` /
`append_bytes`; add `Store.put_many` (ADR-016) so a round's novel records share one append, with
the same frames and fail-closed CRC scan, and flush from the campaign coordinator.

**Gate G36** — `blood test -k 'gate G36'`: the SystemFs and MemFs cells both complete 2000 execs
per rep at 1 and 8 workers, real `seg-NNNN.cog` bytes are on disk, the scratch is removed, and the
G36 table block in `docs/BENCHMARKS.md` equals the one in `evidence/G36.md` (numbers in
`evidence/G36.md`).

## R37 — adaptive round batching

**Depends:** R2, R35. **Est:** 0.5 agent-day. **Lane:** campaign (`campaign/campaign.blood`,
`gates/g37.blood`, `evidence/G37.md`).

R35's constant 1024-pick batch amortised the per-round worker barrier and serial fit scan but
delayed corpus feedback: the G30 2000-exec corpus-on run dropped from 37 to 33 novel edges. Replace
the constant with a deterministic ramp on round and store length: an 8-pick seed round on an empty
store, a 128-pick warm-up round that feeds those novel records back as parents, then the
steady-state 1024-pick batch. The batch is a pure function of the deterministic round number and
`coag.corpus.Store.len`, both worker-invariant, so the tape remains the only nondeterminism.

**Gate G37** — `blood test -k 'gate G37'`: the G30 harness's corpus-on cells (best of 5,
interleaved 1 and 8 workers) recover at least 37 novel edges (the pre-R35 count; measured 37, with
the 256-exec early cell at R35's 32) while keeping the 1-worker rate above the G35 floor (100,000
exec/s) and 8-worker scaling at least 1 worker, and a 512-exec campaign with failures yields
identical witness tokens, novel-edge count and corpus size across 1, 4 and 8 workers (numbers and
load in `evidence/G37.md`).

## R38 — width-preserving mutation and witness round trip

**Depends:** R2, R22. **Est:** 0.5 agent-day. **Lane:** campaign (`cli/api/commands.blood`,
`gates/g38.blood`, `evidence/G38.md`).

Blood 0.0.26 keeps the tape's per-slot draw widths private (`std.Tape` exposes no width/bound
query and `PropSlot` is not public), so `coag.fit.mutate` keeps its power-of-two safe-width mask
and the campaign keeps `drift_slot` canonicalisation of out-of-width draws. Fix `coag replay` on a
demo witness: `coag.cli.api.replay_token` dispatches on the token's suite so a `coag-demo` token
replays `DemoParserTarget` and reproduces the sighting instead of drifting on `ExampleTarget`.

**Gate G38** — `blood test -k 'gate G38'`: a demo sighting's `bt1_` token decodes and re-encodes
identically, `coag.cli.api.replay_token` reproduces its `FailureId`, and the draws reconstruct the
input bytes (`std.text.from_utf8_lossy`) byte-for-byte against the sighting; a `run_example`
witness and a narrow-width (non-power-of-two) campaign's witnesses round-trip with zero drifts and
in-width canonical draws (numbers in `evidence/G38.md`).

## R39 — adopt the proof-first doctrine (SPEC, inv.json, PROOF_HOLES, gate G39)

**Depends:** R0. **Est:** 0.5 agent-day. **Lane:** docs (`SPEC.md`, `inv.json`, `PROOF_HOLES.md`,
`gates/g39.blood`, `evidence/G39.md`, `AGENTS.md`).

Apply the proof-first doctrine (`~/.capy/drive/captain-bloody/specs/proof-first-doctrine.md`) to
coag without changing runtime behaviour: freeze the semantics in `SPEC.md` (COG1 layout and codec,
store invariants, campaign determinism, scheduling lane, fitness, grammar, report/ledger, CLI), stand
up the invariant registry `inv.json` (Blood 0.0.26 has no TOML reader; `std.json` is the readable
equivalent) mapping every public API to at least one invariant with tier, target, mechanism, artifact,
gate, status and a required justification for T4 rows, enumerate every escape in `PROOF_HOLES.md`,
and lock the doctrine into `AGENTS.md`.

**Gate G39** — `blood test -k 'gate G39'`: the registry parses, covers every public `pub` declaration
in the library sources, every T4 row carries a justification, no tier is above its target, every
invariant's gate and artifact exist in the tree, and the registry agrees with `SPEC.md` (47
invariants, 10 T0, 32 T2, 5 T4 at R117 — the live numbers are `inv.json` and the gate's own
assertions; `evidence/G39.md` is the R39 snapshot and is marked as such).

## R40 — recover the `coag.fit.next` scan throughput cost

**Depends:** R2, R5, R35, R37. **Est:** 0.5 agent-day. **Lane:** fit (`fit/fit.blood`,
`gates/g40.blood`, `evidence/G40.md`).

R37's 8/128/1024 ramp recovered the 37 novel edges but cost the 1-worker corpus-on rate
(530k -> 261k exec/s): every `coag.fit.next` call re-sorted the store ids and, on each exploit
pick, `max_energy_index` walked all ids through `Store.get` + `Fit.hits_of`, an `O(n²)` scan
against the now-larger early store (20-25 entries). Cache the sorted ids and per-record scores in
`Fit` for the unchanged `Store.len` and schedule weights: selection order, tie breaks and every
`pub` signature are unchanged, the tape remains the only nondeterminism, and the cache rebuilds
once per round (append-only store) instead of once per pick.

**Gate G40** — `blood test -k 'gate G40'`: the G30 harness's 1-worker corpus-on and corpus-off
cells (best of 5, interleaved) complete 2000 execs, keep at least 37 novel edges, and reach the
1-worker corpus-on rate >= 400,000 exec/s (measured 599,101-607,679 exec/s, up from ~261k) with
corpus-on/bare >= 50% (measured 67%); G35's 100,000 floor and G37's thresholds are unchanged.
It skips only under the documented >= 120% host spread. Numbers, ABBA and load in
`evidence/G40.md`.



## R42 — close the campaign 20x per-exec overhead

**Depends:** R2, R5, R35, R40. **Est:** 0.5 agent-day. **Lane:** campaign (`campaign/campaign.blood`,
`cov/cov.blood`, `corpus/corpus.blood`, `fit/fit.blood`, `gates/g42.blood`, `evidence/G42.md`).

The R41 headline put the 1-worker corpus-on campaign at ~500k exec/s against a 10.2M exec/s plain
native driver — a 20.3x gap that is the campaign's own coordinator work. Explicit `std.time.Timer`
marks (evidence/G42.md) put it in the fold (per-trial edge normalisation + `EdgeMap` merge), the
planner (`fit.next` re-computing energy per pick and cloning parent draws per trial), and the worker
(per-trial mutation buffers and eager `used_draws`). R42 moves the fold onto a reusable
normalisation buffer and a direct bucket-class commit (`EdgeMap.commit_bucket` /
`commit_marked`), deduplicates pick parents per round, reuses one mutation buffer per worker
(`coag.fit.mutate_draws`), caches per-id hits/energies and the best-energy index in `Fit`, tracks
store bytes in O(1) (`Store.bytes` / `encoded_len`), optimises `Store.minimise` without changing
its greedy order/tie-break, bypasses the task pool at `workers == 1`, and keeps the result tape
instead of eagerly copying draws. Every existing `pub` signature and semantics contract is
unchanged; the tape remains the only nondeterminism and the 37-edge/25-entry corpus is preserved
(ADR-017).

**Gate G42** — `blood test -k 'gate G42'`: the 1-worker corpus-on `BenchTarget` cell reaches
>= 1,000,000 exec/s (best of 7 interleaved reps, up from the G41 ~500k headline and G40's
400,000 floor — thresholds of G35/G37/G40/G41 untouched), keeps >= 37 novel edges and a
non-empty corpus, and the new `commit_bucket`, `encoded_len`, `Store.bytes` and `mutate_draws`
contracts agree with their slow paths. It skips only under the documented >= 120% host spread.
Numbers, ABBA pairs and load in `evidence/G42.md`.


## R43 — second coordinator overhead pass (SOTA-informed)

**Depends:** R2, R5, R35, R40, R42. **Est:** 0.5 agent-day. **Lane:** campaign
(`campaign/campaign.blood`, `cov/cov.blood`, `corpus/corpus.blood`, `fit/fit.blood`,
`gates/g43.blood`, `evidence/G43.md`).

R42 left the 1-worker corpus-on campaign at ~1.02M exec/s (10.0x behind the 10.2M plain native
driver). Explicit `std.time.Timer` marks in evidence/G43.md put the remaining 1.95 ms/2000-exec
campaign in the fold/commit path, per-trial tape construction, per-pick hit tallies, and
allocation setup (EdgeMap run buffer, marks map, parent lookup). Drawing on the fuzzer literature
(AFLFast's low-frequency energy schedule, AFL++/libFuzzer's rare-feature weighting and in-process
persistent-mode bookkeeping, and the seed-scheduling survey work on cheap coordinator state),
R43 keeps the campaign's own bookkeeping off the hot path without changing coverage-guided
semantics: `EdgeMap.commit_uniform_slots` commits same-class candidates in one tight loop,
`Fit.next_at` returns the sorted corpus index so parent lookup and hit tallies are O(1) by index
(`Fit.record_hits` applies batched hit counts once per round), the single-worker path executes
and folds a trial inline (no result slice round trip), `Tape.replaying` reads the reusable
mutation buffer directly (one fewer temporary Vec per trial), lazy allocation defers the mark
map and the EdgeMap run buffer until needed, `Store.put_many` stores only one record clone, and
the single-worker timeout check uses one clock read per trial. Every existing `pub` signature and
gate threshold is unchanged; the tape remains the only nondeterminism and the 37-edge /
25-entry corpus is preserved (ADR-018).

**Gate G43** — `blood test -k 'gate G43'`: the 1-worker corpus-on `BenchTarget` cell reaches
>= 1,500,000 exec/s (best of 7 interleaved reps, up from the R42 headline 1,016,324 — thresholds
of G35/G37/G40/G41/G42 untouched), keeps >= 37 novel edges and a non-empty corpus, and the new
`commit_uniform_slots`, `next_at` and `record_hits` contracts agree with their slow paths. It
skips only under the documented >= 120% host spread. Numbers, ABBA pairs and load in
`evidence/G43.md`.


## R44 — third coordinator overhead pass and coverage floor baseline

**Depends:** R2, R5, R35, R40, R42, R43. **Est:** 0.5 agent-day. **Lane:** campaign
(`campaign/campaign.blood`, `cov/cov.blood`, `corpus/corpus.blood`, `fit/fit.blood`,
`cli/api/bench.blood`, `gates/g44.blood`, `evidence/G44.md`).

R43 left the 1-worker corpus-on campaign at 1,550,286 exec/s (6.6x the 10.18M plain native
driver). R44 profiles the remaining cost per phase: target `T.run` is fixed target work, while
planning, coverage commit, mutation argument passing and store lookup are campaign overhead.
The campaign now commits uniform edge candidates inline against a 64 KiB shadow class buffer
(syncing the canonical `EdgeMap` only on a rise), plans each round through `Fit.plan_round`
(one cache sync and a compact cidx/energy result instead of a `TrialSpec` slice), looks up
store records through a hash-sorted index with an exact id verify and a two-word content
fingerprint, inlines the mutation operators into `Fit.mutate_draws`, and keeps the 37 novel
edges / 25 corpus entries bit-identical across 1/4/8 workers (ADR-019). A
`coag.cli.api.bench_plain_cov` coverage-collecting bare baseline (plain driver + the same edge
build + `EdgeMap.commit_edges`) isolates the unavoidable coverage cost from the campaign
scheduler. No existing gate threshold is lowered.

**Gate G44** — `blood test -k 'gate G44'`: the 1-worker corpus-on `BenchTarget` cell reaches
>= 1,700,000 exec/s (best of 7 interleaved reps) with >= 37 novel edges and a non-empty corpus;
`commit_edges` matches the deduplicated `commit_bucket` rule, `plan_round` matches repeated
`next_at`, `Store.fingerprint` tracks content, and the bare coverage baseline runs the same
property. It skips only under the documented >= 120% host spread. Numbers, ABBA pairs, load and
the floor analysis are in `evidence/G44.md`.


## R45 — README/top-level docs refresh and doc-drift gate

**Depends:** R2, R39. **Est:** 0.5 agent-day. **Lane:** docs (`README.md`, `docs/STATUS.md`,
`docs/CLAIMS.md`, `gates/g45.blood`, `evidence/G45.md`, `ROADMAP.md`).

A night of landings left the README and top-level docs quoting numbers from earlier rows: the
badges and STATUS/CLAIMS counts still said 208 tests / 128 gate tests / 93 `.blood` files, the
quickstart advertised gates only up to G33, and the examples line still said "four more" when
`examples/` had seven more runnable files. This row refreshes the prose and makes the quoted
numbers self-checking: gate G45 reads README.md, docs/STATUS.md, docs/CLAIMS.md,
docs/BENCHMARKS.md, inv.json and workspace.blood and fails when any quoted number disagrees with
the tree. Each check logs both the quoted and tree values before asserting; the gate asserts
non-empty work so an empty scan or registry fails instead of passing vacuously. The test count is
the `test "` declarations outside `ci/consumer` (the external-consumer fixture is built by its
own workflow, which is why `blood test --list` reports one fewer than a raw tree count).

**Gate G45** — `blood test -k 'gate G45'`: badge tests-N / gates-N, STATUS and CLAIMS gate
counts, STATUS invariant count vs inv.json, STATUS `.blood` file count, the README toolchain
badge vs workspace.blood, the README headline performance numbers vs the docs/BENCHMARKS.md
headline table, and the README quickstart gate range all match the tree. Numbers and raw output
are in `evidence/G45.md`.


## R46 — fourth coordinator overhead pass and setup-cost cut

**Depends:** R2, R5, R35, R40, R42, R43, R44. **Est:** 0.5 agent-day. **Lane:** campaign
(`campaign/campaign.blood`, `cov/cov.blood`, `corpus/corpus.blood`, `fit/fit.blood`,
`gates/g46.blood`, `evidence/G46.md`).

R44 left the 1-worker corpus-on campaign at 1,786,910 exec/s. R46's profile found the largest
remaining cuttable chunk was not the steady-state loop but fixed campaign setup: two 64 KiB
`EdgeMap.new` maps were filled byte-by-byte and a third 64 KiB shadow class buffer did the
same, costing ~340 µs before the first trial. The maps and shadow buffer now use
`Vec.zeroed_u8`; the coverage commit pre-scans uniform short candidates read-only and only
commits on a rise; `Fit.plan_round` advances the planned count arithmetically instead of an
inner per-mutation loop; round pick buffers are hoisted; and `Store.put_many` encodes through
one reusable buffer while the sorted/hash store indices binary-search and shift with
`std.slice.copy_within`. All public signatures, `@budget` contracts, gate thresholds, 37 novel
edges / 25 entries and 1/4/8-worker determinism are unchanged.

**Gate G46** — `blood test -k 'gate G46'`: the 1-worker corpus-on `BenchTarget` cell reaches
>= 2,000,000 exec/s (best of 7 interleaved reps) with >= 37 novel edges and a non-empty corpus;
`EdgeMap.new`/`commit_edges` fast paths, sorted store indices and capped `plan_round` stay
exact. It skips only under the documented >= 120% host spread. Numbers, ABBA pairs, load and
the updated floor analysis are in `evidence/G46.md`.

## R47 — fifth coordinator overhead pass: clock sampling and the per-exec front-end

**Depends:** R2, R5, R35, R40, R42, R43, R44, R46. **Est:** 0.5 agent-day. **Lane:** campaign
(`campaign/campaign.blood`, `gates/g47.blood`, `evidence/G47.md`).

R46 left the 1-worker corpus-on campaign at 2,203,754 exec/s (2.07× the 4,560,566 exec/s
coverage floor). R47 profiles the single-worker loop again: with `max_secs == 0` the deadline
check short-circuits, so one `std.time.Timer.elapsed_ns()` per execution remains the dominant
cuttable coordinator cost (~16–30 ns), alongside per-exec pick hit tallies and per-round parent
lookups. The campaign now samples the monotonic clock once per 64 executions when there is no
wall deadline and `exec_timeout_ns` is at least one second (any single execution above the
bound is still caught; smaller bounds keep the exact per-exec clock, and the worker slice path
does the same), accumulates `Fit.record_hits` batches once per pick instead of per execution,
keeps a campaign-wide parent cache keyed by record id (records are immutable, so a parent's
draws and widths are reused across rounds without `Store.get`), hoists loop-invariant option
loads, and folds the ledger energy sum into the parent loop. Public signatures, `@budget`
contracts, gate thresholds of earlier gates, the 37 novel edges / 25 entries, and 1/4/8-worker
determinism are unchanged; the tape remains the only nondeterminism.

**Gate G47** — `blood test -k 'gate G47'`: the 1-worker corpus-on `BenchTarget` cell reaches
>= 2,300,000 exec/s (best of 7 interleaved reps) with >= 37 novel edges and a non-empty corpus;
an execution-timeout campaign on the exact per-exec clock path (0.5 s) and on the amortised
path (60 s) produce identical execs, edges and entries. It skips only under the documented
>= 120% host spread and fails on zero work. Numbers, ABBA pairs, load and the updated floor
analysis are in `evidence/G47.md`.

## R48 — pooled Target contract: reuse tape and edge buffers

**Depends:** R2, R5, R35, R40, R42, R43, R44, R46, R47. **Est:** 0.5 agent-day. **Lane:** campaign
(`campaign/campaign.blood`, `cli/api/bench.blood`, `gates/g48.blood`, `evidence/G48.md`).

The R47 campaign pays a fresh `Coverage` edge vector and a fresh target input buffer on every
execution, the same allocations the coverage-collecting bare baseline pays. R48 adds an additive
pooled execution hook to `coag.campaign.Target` (`run_pooled` with a caller-owned `ExecPool`
edge/scratch buffer, defaulting to `run` so every existing target and the `sim_host` path keep
their exact behaviour). The campaign driver reuses one pool per worker and `BenchTarget` writes
its input and edges into it, so the steady-state target path allocates nothing. The tape remains
the only nondeterminism, witnesses still strict-replay to the same `FailureId`, and the 37 novel
edges / 25 entries and 1/4/8-worker determinism are preserved.

**Gate G48** — `blood test -k 'gate G48'`: the 1-worker corpus-on `BenchTarget` cell reaches
>= 2,600,000 exec/s (best of 7 interleaved reps) with >= 37 novel edges and a non-empty corpus,
the pooled target produces the same edges as the unpooled `run` path, and the campaign stays
serially replayable. It skips only under the documented >= 120% host spread and fails on zero
work. Numbers, ABBA pairs against both baselines, load and the floor analysis are in
`evidence/G48.md`.

## R49 — experiment: coag-owned fast tape to beat the stdlib tape

**Depends:** R2, R5, R35, R40, R42, R43, R44, R46, R47, R48. **Est:** 1 agent-day. **Lane:** campaign
(`tape/tape.blood`, `campaign/campaign.blood`, `cli/api/bench.blood`, `gates/g49.blood`,
`evidence/G49.md`). Merged to `main` in v0.2.8 after blind audit, hardening and adversarial fuzz.

`coag.tape.Tape` owns its draw buffer, exposes the same draw surface as `std.Tape` through the
`coag.tape.Source` trait, resets/replays in place (`reset_fresh`, `replay_into`, `replay_swap`,
`replay_strict_into`), and returns its consumed prefix without allocating (`used_view`, `used_into`).
The additive `Target.fast_tape` / `run_fast` / `run_pooled_fast` hook defaults to `false`, so every
existing target keeps the `std.Tape` contract; `BenchTarget` opts in and the single-worker campaign
loop reuses one tape per round. Differential evidence against `std.Tape` (seeds, operation shapes,
clamping, strict drift sentences, used draws) is in `tape/tape_tests.blood` and gate G49.

**Gate G49** — `blood test --release -k 'gate G49'`: the fast-tape 1-worker corpus-on campaign
reaches >= 3,000,000 exec/s with >= 37 novel edges and a non-empty corpus; the fast tape matches
`std.Tape` draw for draw, and fast-path witnesses/FailureIds/strict replays match the std path at
1/4/8 workers. The timing cell skips only under the documented >= 120% host spread. The gate's
timing floor is run in release mode because dev builds compile coag unoptimized while the stdlib
store is precompiled optimized (evidence/G49.md records both modes).

## R50 — fast-path cost cut: Id-sorted lookups and the short edge scan

**Depends:** R2, R5, R35, R40, R42, R43, R44, R46, R47, R48, R49. **Est:** 0.5 agent-day. **Lane:** campaign
(`campaign/campaign.blood`, `fit/fit.blood`, `gates/g50.blood`, `evidence/G50.md`). Branch
`exp-fast-tape-r51` off `exp-fast-tape`; merged in v0.2.8.

The R49 fast tape removed the tape clone and per-record allocation, but release profiling of the
1-worker corpus-on loop still put a large share of time in `Id` equality: `fit.bump_hit` scanned
`f.hits` and `f.ids_cache` linearly, `sync_cache` called `hits_of` per id, and the coordinator's
parent-slot lookup scanned `parent_ids` per picked id. R50 keeps `f.hits` sorted by `Id` and
queries it with a private binary search, binary-searches the Id-sorted `ids_cache`, stores parent
references in an Id-sorted table looked up by binary search, and trims the fast loop's short
uniform edge scan to read the pooled edge slice once. Draws, mutations, selection sequence,
coverage commits, corpus trajectory and witness replay are unchanged.

**Gate G50** — `blood test --release -k 'gate G50'`: the fast-tape 1-worker corpus-on campaign
reaches >= 4,000,000 exec/s (raised from G49's 3,000,000) with >= 37 novel edges and a non-empty
corpus, the mixed-bucket and >8-edge commit branches match the std path at 1 and 4 workers, and
the timing cell skips only under the documented >= 120% host spread. ABBA numbers against both
baselines and the profiled before/after are in `evidence/G50.md`.

## R52 — mutation operator cost audit: inline-always and the bit-identical guard

**Depends:** R2, R5, R35, R40, R42, R43, R44, R46, R47, R48, R49, R50. **Est:** 0.5 agent-day.
**Lane:** campaign (`fit/fit.blood`, `gates/g52.blood`, `evidence/G52.md`).

Release profiling of the 1-worker corpus-on fast loop put `coag.fit.mutate_draws` at ~22–25% of
samples. Stubbing the operator out of the same 6M-exec profile run shows where the cost is: the
operator accounts for ~187M instructions and ~0.39B cycles per 6M execs (its own 73.6
instructions / 34 cycles per call on a fixed 8-draw parent), of which the parent-draw copy loop
is ~9M instructions but ~129M cycles because the push chain serialises on the vector length.
Every bit-identical rewrite of the copy loop (reserve + indexed write, bulk `slice.copy_from`
into a reusable scratch buffer, branchless mutation ladder, unrolled push loop) measured neutral
or worse in the real campaign, because the corpus' parent records are only 2–5 draws long where
the generic slice-copy loop setup does not beat the push loop (`evidence/G52.md` has the
numbers). What ships is `@inline(always)` on `coag.fit.mutate_draws`, which keeps the operator
body in the single-worker fast loop (4.52B -> 4.45B instructions and ~1.18B -> ~1.12B cycles for
the same 6M-exec release run). The operator's output is unchanged bit for bit.

**Gate G52** — `blood test --release -k 'gate G52'`: the fast-tape 1-worker corpus-on campaign
reaches >= 5,000,000 exec/s (raised from G50's 4,000,000) with >= 37 novel edges and a non-empty
corpus, the timing cell skips only under the documented >= 120% host spread, and the operator
matches a verbatim copy of the previous implementation on 24,000 randomised inputs (lengths
0..96, widths including 0/1/powers of two/`u64.MAX`, every mutation class, both tape modes,
empty/matching/mismatching `other`, empty and prefilled output buffers), asserting identical
buffers and swept flags.


## R53 — override-in-place fast replay: parent arena and read-time mutation override

**Depends:** R2, R5, R35, R40, R42, R43, R44, R46, R47, R48, R49, R50, R52. **Est:** 0.5 agent-day.
**Lane:** campaign (`fit/fit.blood`, `tape/tape.blood`, `campaign/campaign.blood`, `gates/g53.blood`,
`evidence/G53.md`).

R52 measured the per-exec mutation path at ~31 instructions but ~65 cycles, latency-bound on the
parent-draw copy loop (a 2–5 draw parent costs ~21 cycles just to copy) plus the SplitMix/modulo
ladder. R53 removes the per-exec copy: the 1-worker fast loop builds a per-round arena of all parent
draws once, `coag.fit.mutate_plan` computes the mutation's single-slot override (or trim/extend
length) without touching a buffer, and `coag.tape.Tape.replay_arena` +
`coag.tape.Tape.replay_mutated` set a read-time override on the arena record per execution. The draw
stream and `used_draws` are identical to the copy-then-mutate path; the multi-worker fast slice path
keeps the copy path, and the std path is untouched.

**Gate G53** — `blood test --release -k 'gate G53'`: the fast-tape 1-worker corpus-on campaign
reaches >= 6,000,000 exec/s (raised from G52's 5,000,000) with >= 37 novel edges and a non-empty
corpus, the timing cell skips only under the documented >= 120% host spread, the override path
matches `mutate_draws` + replay on a 16,000-case randomised corpus across every mutation class and
width, and the fast campaign matches the std path at 1 and 4 workers.

## R54 — arena override on the multi-worker fast slices

**Depends:** R2, R5, R35, R40, R42, R43, R44, R46, R47, R48, R49, R50, R52, R53. **Est:** 0.5 agent-day.
**Lane:** campaign (`campaign/campaign.blood`, `gates/g54.blood`, `evidence/G54.md`).

R53 gave the 1-worker fast loop the immutable parent arena and the read-time mutation override, but
the multi-worker `worker_slice<T>` fast path still copied the parent draws and mutated a fresh `Vec`
per execution. R54 builds each worker slice's own arena of the round's parent records once (workers
never share mutable state), computes the mutation plan and calls
`coag.tape.Tape.replay_mutated` per trial, so 4/8-worker campaigns get the same per-exec copy removal.
The tape stream, `used_draws`, witnesses, `FailureId`s, `bt1_` tokens and corpus trajectory stay
identical to the copy-then-mutate path and across worker counts; strict serial replay and the std
path are untouched.

**Gate G54** — `blood test --release -k 'gate G54'`: the 4-worker fast-tape corpus-on campaign
reaches the >= 6,000,000 exec/s floor (G53 had no multi-worker rate floor) with >= 37 novel
edges and a non-empty corpus, skipping only under the documented >= 120% host spread; the slice
arena override matches the copy-then-mutate slice path on a 9,216-trial randomised multi-parent
corpus across every mutation class and width; the slice arena is read-only after build; the plan +
override helper is allocation-free; and witnesses, `FailureId`s, `bt1_` tokens and corpus trajectory
match at 1/4/8 workers.

## R62 — adversarial campaign soak across the fast-tape paths

**Depends:** R2, R5, R35, R40, R42, R43, R44, R46, R47, R48, R49, R50, R52, R53, R54. **Est:** 0.5 agent-day.
**Lane:** campaign (`gates/g55.blood`, `evidence/R62.md`).

A long randomised soak of the campaign across the std tape, the coag fast tape and the multi-worker
slice arena override at 1, 4 and 8 workers. Seeds, `max_execs`, corpus `max_entries`,
`stop_on_failure` and fitness mode vary per case while a hostile target emits out-of-range slots,
buckets above 8, bucket 0, duplicate and empty edge lists, long failure details and rejected trials.
Every campaign asserts worker-independent failure sets/stats/corpus trajectory (CAM-03), strict
witness replay and `bt1_` decode (CAM-02), tape-only nondeterminism (CAM-04), budget-axis bounds
(CAM-05), hostile-output containment (CAM-06) and corpus id order/uniqueness/idempotent puts
(COR-04, COR-05).

**Gate G55** — `blood test -k 'gate G55'`: 54 soak campaigns (6,672 execs, 204 witnesses, 219
rejected, zero drifts), 12 hostile-store runs, budget-axis runs for `max_execs`/`max_secs`/
`exec_timeout_ns`, and 6 randomised corpus stores (280 puts, 100 full rejections).

## R66 — multi-worker used-draw arena: no per-exec `used_draws` allocation

**Depends:** R2, R5, R35, R40, R42, R43, R44, R46, R47, R48, R49, R50, R52, R53, R54. **Est:** 0.5 agent-day.
**Lane:** campaign (`campaign/campaign.blood`, `tape/tape.blood`, `gates/g56.blood`, `evidence/R66.md`).

R54 left the multi-worker fast slice copying every trial's consumed draws into a fresh `Vec`
(`Tape.used_draws`), one heap allocation per execution, although only the rare novel record or
failure ever reads them. R66 appends each trial's consumed draws into the slice's own
`TrialSlice.used` arena through `coag.tape.Tape.used_append`, keeps `(used_lo, used_len)` on
`TrialResult`, and has the coordinator copy the slice only when it builds a record or a failure
case (`std.slice.to_vec`). The used-draw stream, witnesses, `FailureId`s, `bt1_` tokens and corpus
trajectory stay identical, and the 1-worker inline path and std tape path are unchanged in kind.

**Gate G56** — `blood test --release -k 'gate G56'`: `used_append` equals `used_draws` on 12,288
randomised mutated replays (grown, shrunk, swept and empty plans), the append helper is
allocation-free under `@budget(max_heap_allocs: 0)`, witnesses/FailureIds/`bt1_` tokens/corpus
trajectory match at 1, 4 and 8 workers, and the 4-worker corpus-on fast tape campaign clears the
host-relative coverage-floor ratio with >= 37 novel edges.

## R67 — worker_slice bookkeeping and fast tape_get cut

**Lane:** campaign (`campaign/campaign.blood`, `tape/tape.blood`, `gates/g67.blood`, `evidence/R67.md`).

The R66 profile left `worker_slice` (13.1% self), `tape_get` (10.1%) and `slice_trial_fast` (7.1%)
as the top coag-owned costs. `TrialResult` carried a full `Option<Failure>` (120 bytes) so every
trial copied the `PooledCoverage` round trip (~800 bytes of copies per execution) into the slice
result vector, and `Tape.tape_get` checked the override slot before the arena bound with a
checked offset add. R67 replaces the per-result failure payload with a failure index into a
per-slice `failures` table (the slice helpers append edges, used draws, result and rare failure
themselves), hoists `T.fast_tape()` out of the slice loop, and reorganises `tape_get` to test
`i < app_base` first and use wrapping arithmetic for the arena index. The emitted stream, used
draws, edges, records, hits, witnesses and `FailureId`s stay bit-identical.

**Gate G67** — `blood test --release -k 'gate G67'`: the arena read path matches the
copy-then-mutate replay across every override boundary (none/head/mid/tail/extend/trim/empty on
parent lengths 0..8 over a shifted arena), the fast read/append helpers stay allocation-free under
`@budget(max_heap_allocs: 0)`, a ~50%-failing target at 1, 4 and 8 workers matches the serial
campaign stats, corpus trajectory, witnesses, `bt1_` tokens and strict replays, and the 4-worker
corpus-on fast tape campaign clears the host-relative coverage-floor ratio with >= 37 novel edges.

## R68 — pooled failure in the pool, bulk edge append and direct arena used_append

**Lane:** campaign (`campaign/campaign.blood`, `tape/tape.blood`, `cli/api/bench.blood`, `gates/g68.blood`, `evidence/R68.md`).

The R67 profile left `slice_trial_fast` (12.5% self), `run` (8.5%), `tape_get` (7.7%) and
`uint_span` (4.8%) as the top coag-owned costs. Every pooled trial still returned a 128-byte
`PooledCoverage` (a 120-byte `Option<Failure>` plus `rejected`) through a zero-initialised stack
copy, the slice copied the target's edges one `Vec.push` at a time, and `used_append` re-read the
arena prefix through `tape_get`'s arena-bound branch. R68 moves the failure into the caller-owned
`ExecPool.failure` so `PooledCoverage` is a single `rejected` byte, appends the pool's edges with
one `Vec.append_copy`, reads pure arena prefixes directly in `Tape.used_append`, and removes the
duplicated driver/bench/touched clears. The emitted stream, used draws, edges, records, hits,
witnesses and `FailureId`s stay bit-identical.

**Gate G68** — `blood test --release -k 'gate G68'`: `used_append` equals `used_draws` across every
override, trim, extend and append boundary over parent lengths 0..8 and a fresh Explore tape, the
arena read path matches copy-then-mutate, the read/append helpers stay allocation-free under
`@budget(max_heap_allocs: 0)`, a ~50%-failing target at 1, 4 and 8 workers matches the serial
campaign stats, corpus trajectory, witnesses, `bt1_` tokens and strict replays, and the 4-worker
corpus-on fast tape campaign clears the host-relative coverage-floor ratio with >= 37 novel edges.

## R69 — coordinator fold offsets, shadow merge and reused round buffers

**Lane:** campaign (`campaign/campaign.blood`, `gates/g69.blood`, `evidence/R69.md`).

The R68 profile left the coordinator `coag.campaign.run` (10-14% self) as the top coag-owned cell.
Inside `run`, the per-result fold loop on the 4M-exec 4-worker campaign was the biggest part:
each `TrialResult` stored `(edge_lo, edge_len, used_lo, used_len)` pairs (64 bytes) and the
coordinator re-validated both slice bounds per result, `commit_candidate` cleared
`novel_slots` and called `EdgeMap.commit_edges` on every candidate, the `used` slice and
`pick_energy` were computed unconditionally, and the round scratch (`specs` at 4x planned
capacity, `hit_by_idx`, `parent_lookup`) was reallocated every round. R69 derives each result's
edge and used-draw offsets from the running slice lengths (48-byte `TrialResult`), commits short
fold candidates through the 1-worker path's shadow-class check (calling `EdgeMap.commit_edges`
only when a bucket actually rises) and long candidates through `shadow_commit_large`, defers the
used-draw slice and pick energy into the rare failure/novelty branches, and reuses the round
scratch vectors across rounds (with `specs` grown from the planned count instead of a 4x hint).
The emitted stream, used draws, edges, records, hits, witnesses and `FailureId`s stay
bit-identical.

**Gate G69** — `blood test --release -k 'gate G69'`: a hostile target whose candidates cover every
fold branch (empty, bucket-0, out-of-map slot, duplicate uniform, rising uniform, mixed buckets,
duplicate mixed, >8-edge long lists) plus failures and rejected trials matches the serial campaign
stats, ledger, corpus trajectory, witnesses (including witness edges), `bt1_` tokens and strict
replays at 1, 4 and 8 workers and on the std tape at 4 workers; a repeated 4-worker run over every
shape replays identically; and the arena read/mutation/used-draw helpers stay allocation-free.

## R70 — plan_round single-entry energy cache and inline lookups

**Lane:** fit (`fit/fit.blood`, `gates/g70.blood`, `evidence/R70.md`).

R69's profile left `coag.fit.plan_round` at ~12% of coordinator wall (`energy_at`,
`max_energy_index`, `cached_energy`): every pick performed a bounds-checked lookup across four
parallel per-id vectors (`scores_cache`, `hits_cache`, `energy_cache`, `energy_hits`) on the
out-of-line helper path. R70 merges those four vectors into one `Vec<EnergyEntry>` (score, hits,
energy, energy_hits) so the common cache hit is one bounds check and one entry load, and marks
the lookup and `energy_at` fast path inline-always. `max_energy_index` scans the single entry
list directly. The planned count, picks, energies, hit counts, selection order, cache validity
conditions and round schedule stay bit-identical.

**Gate G70** — `blood test --release -k 'gate G70'`: the planner matches a verbatim copy of the
old planner over a randomised matrix of all four schedule modes, explore ratios 0/0.4/0.5/0.7/1,
decays, energy caps (including 0/1), edge/semantic weights, empty/small/varied corpora and
between-round hit updates, round by round and on a post-round `next_at` probe; and the round
plan plus cache-hit update stay allocation-free under `@budget(max_heap_allocs: 0)`.

## R71 — per-worker round scratch reuse

**Lane:** campaign (`campaign/campaign.blood`, `gates/g71.blood`, `evidence/R71.md`).

R69/R70 left the per-round worker-slice churn at the top of `blood profile --alloc`: 227.0K
allocations / 510.0 MiB on a 4M-exec 4-worker campaign, with `worker_slice`'s `results` (48 B ×
15,616), `edges` and `used` buffers (8 B × 15,616 each) plus the arena growth reallocs and the
per-worker `ExecPool`/fast tape dominating. R71 gives each worker a persistent `WorkerScratch`
(result/edge/used/failure vectors, parent offsets, `ExecPool`, `mut_buf`, fast tape) that lives
across rounds; `worker_slice` clears and reserves it instead of allocating and freeing per round,
and the coordinator returns the result buffers to the same scratch after folding. Counts,
trajectories, witnesses and `FailureId`s stay bit-identical.

**Gate G71** — `blood test --release -k 'gate G71'`: a fast-tape hostile target (varied edge
lists, rejections, periodic failures) over 4,096 execs (many reused rounds) matches the serial
campaign at 1, 4 and 8 workers on stats, ledger, corpus trajectory, witnesses and `bt1_` tokens;
a repeated 4-worker campaign over 2,048 execs replays identically.

## R72 — parent arena swap and reused corpus id buffer

**Lane:** campaign (`campaign/campaign.blood`, `tape/tape.blood`, `corpus/corpus.blood`,
`gates/g72.blood`, `evidence/R72.md`).

R71 left the per-round parent arena (`std.buf.reserve` 11.8 MiB, 15,654 allocs on a 4M-exec
4-worker campaign in the R72 profile) and the round `Store.ids` snapshot (3.8 MiB, 3,907 allocs)
as the top allocation sites. R72 adds `coag.tape.Tape.replay_arena_swap`, which installs a new
parent arena and returns the previous arena buffer for reuse (mirroring `replay_swap`), so each
worker's `WorkerScratch` keeps an arena buffer that alternates across rounds instead of
allocating one per round; and `coag.corpus.Store.ids_into`, which fills a caller buffer with the
same sorted id order, so the coordinator's `round_cids` buffer is reused across rounds. Draws,
records, witnesses, `FailureId`s and trajectories stay bit-identical.

**Gate G72** — `blood test --release -k 'gate G72'`: `replay_arena_swap` is draw-identical to
`replay_arena` over 48 mutation plans and returns the previous arena intact; warm swap and
`ids_into` helpers allocate nothing under `@budget(max_heap_allocs: 0)`; `ids_into` equals
`Store.ids` across insertion-order permutations and overwrites a dirty buffer; and a fast-tape
hostile target over 4,096 execs matches the std-tape campaign at 1, 4 and 8 workers on stats,
ledger, corpus ids, witnesses, `bt1_` tokens and strict replays, with a repeated 4-worker
determinism check.

## R73 — worker-side coverage prefilter and derived trial specs

**Lane:** campaign (`campaign/campaign.blood`, `gates/g73.blood`, `evidence/R73.md`).

R70's sampled profile showed workers parked most of the time; a release round-level phase split
on the 4M-exec 4-worker campaign showed the wall is 57% worker phase and 43% serial coordinator
(plan 17%, fold 18%, setup 6%, post 2%). The fold almost never needs the payload: on the
campaign, 39 novel edges are discovered across 4M trials. R73 gives each worker a round-start
snapshot of the shadow class mask (resynced only after a round that raised a class) and has
the slice helpers drop a passing trial's edge and used-draw payload when no edge can raise that
mask and the trial did not fail — the coordinator fold then sees only candidates that could
change coverage. The round setup also stops materialising a `TrialSpec` per trial: the picks
carry a cumulative trial span and the workers derive the same specs from a pick cursor.
Counts, trajectories, witnesses, corpus ids and `FailureId`s stay bit-identical.

**Gate G73** — `blood test --release -k 'gate G73'`: the G69 every-fold-branch hostile target
plus a shape that raises the same slots' buckets across rounds, at 1, 4 and 8 workers and on the
std tape, on stats, ledger, corpus ids, witnesses, `bt1_` tokens and strict replays; a repeated
4-worker determinism check; and an allocation-free `@budget(max_heap_allocs: 0)` helper loop.

## R74 — plan_round selection fast path: hoisted explore threshold and precomputed division

**Lane:** fit (`fit/fit.blood`, `gates/g74.blood`, `evidence/R74.md`).

R73's release split left `plan_round` at 30.5 ms (20% of wall) as the largest coag-owned serial
cell. A release micro-driver (256-record store, 1024-pick rounds) with ablation builds split it:
selection is ~65% of instructions and ~85% of cycles (the `Rng.unit() < explore_ratio` test plus
`Rng.below(n)` on the explore path), `energy_at` ~27% of instructions, the pick loop and output
pushes ~18%, and `sync_cache` ~0.2% once warm. R74 precomputes what the round loop proved
invariant: `sync_cache` derives the cache length's rejection skip, power-of-two mask and Barrett
reciprocal (`std.u64.mul_hi`), and `plan_round` hoists an integer threshold `ceil(ratio * 2^53)`
for the `Rng.unit() < explore_ratio` test — exact because both sides scale `word >> 11` by
`2^-53`. Picks, energies, hit counts, selection order, round schedule and tie-breaks stay
bit-identical.

**Gate G74** — `blood test --release -k 'gate G74'`: a verbatim copy of the old planner (single
`EnergyEntry` cache, `Rng.unit`/`Rng.below` selection) compared against `plan_round` over
8 schedules x 4 corpora x 3 seeds x 5 rounds with interleaved `record_hits` and `next_at`
probes; boundary explore ratios (-0.5 to 1.5); and an allocation-free
`@budget(max_heap_allocs: 0)` loop.

## R117 — COG1 width witness makes the encoder truncation-free (COR-09 to T0, gated)

**Depends:** ADR-027, ADR-029. **Est:** 1.5 agent-day. **Lane:** corpus (`corpus/corpus.blood`,
`gates/g117.blood`, `evidence/G117.md`).

ADR-027 corrected COR-09's target from T0 to T2 pending a construction argument. R115 scoped the
per-field newtype route and measured it: `coag.corpus.Record { ... }` literals appear 82 times in
34 files (31 gate files), plus hundreds of `.draws`/`.spans`/`.tags`/`.edges` accesses, and the
ownership moves the newtypes need conflict with the read-borrow signatures and the
`@budget(max_heap_allocs: 0)` contract (COR-07). R117 takes the same construction argument in a
smaller form (ADR-029): `coag.corpus.WidthOk` has a private field and one constructor,
`Record.checked`, which fails `Error.Corrupt` past a wire width; the private `write_cog1` is the
only place a record count is narrowed (`to_u32` / `to_u16`) and every public encoder path reaches
it through `encode_into`. `Record` keeps its public `Vec` fields, so no fixture changes.

**Gate G117** — `blood test -k 'gate G117'`: the source carries the private witness, the private
writer taking `ok: WidthOk`, and the narrowings nowhere outside that writer (not in
`encode_into`'s body); 65536 spans, tags or edges have no witness and `encode_into` fails
`Error.Corrupt` writing nothing, while 65535 do.
