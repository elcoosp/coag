# coag — architecture

Status: draft v1 · owned by R0 (this file is the contract; R0 turns §6 signatures into compiling `pub` skeletons)
Toolchain pin: Blood **v0.0.23** (`blood --version`; installed on this machine 2026-12-25)
Upstream reference: [anomalyco/blood](https://github.com/anomalyco/blood), branch `dev`

---

## 0. What coag is

coag is the **campaign engine** for Blood's property-based testing and fuzzing stack.

Blood already ships the substrate. `std.Tape` records every choice, replays deterministically, and emits
`bt1_` tokens. `std.tape.ShrinkCursor` shrinks a failing tape (ShortLex, span deletion, frame plans for
sequences of steps). `compiler/eval/coverage.blood` keeps a 64 KiB edge map with bucket classes. `pkg/verify`
supplies `Proof<A>`, `FailureId`, `ReachTracker` watermarks, `SwarmMask`, `Spec.linearizable` (Wing–Gong
with Lowe's memo) and a `regress:`/`replay:` contract. `std.sim.SimHost` simulates clock, random, net and fs
from one tape. `blood test --fuzz` runs all of it — **in one VM process, one campaign, corpus capped at 4096
in memory, VM-only**.

coag adds the half that is missing:

1. a **persistent, content-addressed, minimised corpus** (`coag.corpus`);
2. **parallel campaigns** with deterministic per-worker seeds, cooperative stop, and serial replay of any
   witness (`coag.campaign`);
3. **schedule exploration** — PCT first, DPOR next — on deterministic fibers, with the schedule drawn off
   the *same* tape so the schedule is part of the `bt1_` witness (`coag.sched`);
4. **coverage guidance in the native engine**, behind one documented ABI shared with the VM map
   (`coag.cov`, plus one upstream compiler PR);
5. **hybrid fitness** — edge novelty *and* semantic watermark deltas — with power schedules (`coag.fit`);
6. **grammar-driven generation** that shrinks like a tape (`coag.gram`);
7. a **campaign ledger** (JSONL), SARIF, a TUI, and a CI ratchet (`coag.report`).

Every witness coag produces is still a `bt1_` token replayable by `blood test --replay`. Nothing in coag
replaces a tape, a shrinker, a verdict, or a model checker. It drives them.

### What coag is not

- Not a test framework. `std.test`, `verify.property`, `verify.check`, `verify.compare` stay the entry points
  for authoring.
- Not a shrinker. `ShrinkCursor` shrinks; coag calls it and caches its reports.
- Not a scheduler runtime. `coag.sched` is a scheduler **on top of** deterministic fibers, not a threads runtime.
- Not a reimplemented coverage map. The map's ABI is Blood's; coag is a client of it.
- Not a service. Libraries + one CLI (`coag`), no daemon, no network, no database.

---

## 1. Upstream grounding — the reuse contract

Verified against `dev` source on 2026-12-25. **coag never re-creates the right column.**

| Need | Owner (do not reimplement) | What coag binds to |
|---|---|---|
| Choice sequence, replay, drift | `std/tape.blood` (`std.Tape`, `TapeMode`, `Drift`, `replay_token`, `decode_token`, `delete_span`, `replace_slot`, `shortlex_lt`, `PropSlot`) | `Tape.draw/pick/bool/uint_span/int_span/bytes/mark/used_draws`; `bt1_` codec for every witness |
| Shrinking | `std/tape/shrink.blood` (`ShrinkCursor`, `for_frames`, `Stats`, `Stage`) | `ShrinkCursor.for_frames` for schedule+data frames; `record_tape`/`record_reject` |
| Deterministic PRNG | `std/rand.blood` (SplitMix64: `seeded`, `splitmix_mix`, `splitmix_word`, `stream_bytes`) | seed derivation per worker and per iteration |
| Generation | `std/gen.blood` (`std.Gen.*`, `gen.open_from(mut tape)`, `close_into`) | grammar and structural generators consume the same tape |
| Edge map (VM) | `compiler/eval/coverage.blood` (`EdgeCoverage`, `EDGE_MAP_BYTES = 65536`, `edge_slot(prev,next) = ((prev>>1)^next) & 0xffff`, `edge_bucket`, `begin_run`/`finish_run`/`discard_run`/`interesting`, milestones) | ABI parity: same 64 KiB, same bucket classes `0,1,2,3,4–7,8–15,16–31,32–127,128+` |
| Mutations (VM runner) | `compiler/runner/fuzz.blood` (sweep, bit-flip, byte-havoc, arith, splice, trim/extend, width-masked) | mutation operators are lifted from this file, not reinvented; width-masking from the draw width of `std.Tape` |
| Verdicts, failure identity, replay | `pkg/verify` (`Proof<A>`, `FailureId`, `FailureKind`, `Witness<A>`, `Replay<F>`, `TrialOptions { replay:, regress: }`) | coag returns `Proof`; never invents a second verdict type |
| Reachability / watermarks | `pkg/verify/reach.blood` (`ReachTracker`, `SwarmMask`) | semantic fitness signal; swarm masks for per-worker diversity |
| Model checking / conformance | `pkg/verify` (`Spec.explore`, `Spec.conform`, `Spec.linearizable`, `Spec.liveness`) | schedule witnesses are handed to `Spec.linearizable` / `Spec.conform` as the oracle |
| Simulated environment | `std/sim/*` (`SimHost`, `SimRandom`, `SimNet`, `SimFs`, `SimDisk`) | one tape drives the whole environment per iteration |
| Concurrency | `std/tasks.blood` (`CancelToken`, `CancelSource`, `fiber_spawn`, `PoolTasks`) | cooperative cancellation, fibers for `coag.sched` |
| Mutation gate | `pkg/verify/break_gate.blood` (`verify.breaks`, `assert_all_break`) | meta-gate on coag itself |
| Hashing / codecs | `std/hash.blood` (`std.hash.blake3`, `blake3_keyed`), `@derive(bind.Pack)` | content ids, record codec |

**If a need is not in this table and not plainly upstream-owned, check `blood show <path>` before writing a
line of helper.** The rule is upstream `AGENTS.md`'s "extend the owner, never mirror locally", applied to a
downstream consumer.

---

## 2. System map

```mermaid
flowchart TB
  CLI["coag (facade + CLI)"]
  CLI --> CAMP["coag.campaign<br/>N workers · stop coopératif · rejeu sériel"]
  CAMP --> CORP["coag.corpus<br/>COG1 store · cmin · dédup · promotion"]
  CAMP --> FIT["coag.fit<br/>power schedules · fitness hybride"]
  CAMP --> COV["coag.cov<br/>client edge map · parité VM/natif"]
  CAMP --> SCHED["coag.sched<br/>PCT puis DPOR · tape joint"]
  CAMP --> GRAM["coag.gram<br/>dérivation EBNF sur tape"]
  CAMP --> REP["coag.report<br/>ledger · SARIF · TUI · ratchet"]
  FIT --> CORP
  FIT --> COV
  CORP --> TAPE["std.Tape · bt1_ · ShrinkCursor"]
  SCHED --> TASKS["std.tasks · CancelToken · fibers"]
  CAMP --> VERIFY["pkg/verify · Proof · FailureId · ReachTracker"]
  CAMP --> SIM["std.sim.SimHost"]
  CAMP --> TASKS
  COV -. "ABI 64 KiB" .-> VM["compiler/eval/coverage.blood"]
  COV -. "ABI 64 KiB (PR upstream)" .-> NAT["compiler/llvm hook"]
  REP --> LEDGER[("ledger/*.jsonl")]
  REP --> SARIF[("out/*.sarif")]
```

---

## 3. Package layout and dependency rules

```
coag/
  package.blood            # Package { name: "coag", caps: [], test_caps: [.Clock, .Env, .Fs, .Scheduler, .Stdio] }
  coag.blood               # facade: docs + re-exports only
  corpus/                  # coag.corpus
  campaign/                # coag.campaign
  sched/                   # coag.sched
  cov/                     # coag.cov
  fit/                     # coag.fit
  gram/                    # coag.gram
  report/                  # coag.report
  gates/                   # gate tests, one file per gate (titles start with "gate G<n>")
  fixtures/                # goldens: corpus bytes, tokens, ledger lines
  docs/decisions/          # ADR-NNN-*.md, one per contract change
  docs/upstream/           # the compiler PR proposals
  ledger/                  # campaign ledgers (committed only if a gate reads them)
```

Rules:

- Each directory above is a real boundary (own `package.blood`, e.g. `name: "coag.corpus"`), because each is
  a capability with an independent consumer. No further subdivision until a folder exceeds ~15 non-test files
  (upstream style limit).
- Since v0.0.23, a scoped dot-call into a sibling package requires it in the manifest: every child package
  lists its coag siblings under `deps: [Dep { name: "coag.corpus" }]` (and `test_deps` for test-only edges).
  Packages without a `namespace` line get one (`namespace coag.corpus`).
- `coag.corpus` depends on nothing in coag. `coag.fit` depends on `coag.corpus` + `coag.cov`. `coag.campaign`
  is the only package that depends on all others. `coag.report` reads plain data, never the store.
- No cycles. `coag.cov` and `coag.sched` never import `coag.campaign`.
- Tests are `*_tests.blood` in a `"tests"` batch, upstream convention.
- `caps: []` for every library package. Only the CLI declares `.Fs`, `.Env`, `.Stdio`, `.Clock`, `.Scheduler`.
  `test_caps` may add `.Clock`, `.Env`, `.Fs`, `.Scheduler`, `.Stdio` for the test batch.

---

## 4. The determinism axiom

> **The only source of nondeterminism in a coag campaign is `std.Tape`. Wall clock, hash-map iteration
> order, address values, worker count and thread interleaving may never influence a target's choice
> sequence or the verdict.**

Consequences, all enforced by gate G0 and meta-gate M2:

1. **Seed algebra.** Campaign seed `S`. Worker `w` out of `W` gets `worker_seed = splitmix_word(S, w + 1)`.
   Iteration `i` of worker `w` gets `trial_seed = splitmix_word(worker_seed, i + 1)` and a tape via
   `std.tape.fresh(trial_seed)` (or `fresh_biased` when the fitness mode asks). Worker count changes *which*
   iteration executes where, never *what* an iteration does.
2. **Witnesses are serial.** A failing witness is replayed by the coordinator, alone, on a fresh tape built
   from its draws (`std.Tape.replaying_strict`), through the same entry point, and must fail identically
   (`FailureId` equal) before it is recorded or promoted. A witness that only fails under a particular
   interleaving is a `coag.sched` witness, whose schedule is part of the tape — never a flaky report.
3. **No clock in a target.** `exec_timeout_ns` cancels a run, it does not decide anything: a timed-out
   candidate is `Unknown(.BudgetExceeded)`, never `Violated` and never enters the corpus.
4. **Derived ids are content ids.** Records are addressed by BLAKE3 of their body. Iteration numbers, worker
   ids and timestamps live in the ledger, not in the record.
5. **Corpus order is total.** Every scan, tie-break or cmin iteration sorts by content id before comparing.

---

## 5. Wire formats

### 5.1 COG1 corpus record

Little-endian, fixed header, varints (LEB128) for the rest.

```
offset  size  field
0       4     magic        "COG1"
4       1     version      1
5       1     kind         0 Seed | 1 Mutation | 2 Failure | 3 Promoted
6       1     flags        bit0 has_failure  bit1 has_spans  bit2 has_tags  bit3 has_edges
7       1     reserved     0
8       4     origin       u32 LE — worker-local iteration index that produced it (informational only)
12      4     parent       content id ref index into the segment (0 = none)
16      …     body         varints
```

Body order (canonical — any other order is a different record):

| field | encoding | meaning |
|---|---|---|
| `draws` | `len u32`, then `len × u64` | the tape, exactly `Tape.used_draws()` |
| `spans` | `len u16`, then `len × (u32 len_slot, u32 start)` | `Tape.mark` spans, for shrink-by-deletion |
| `tags` | `len u16`, then `len × u64` | sorted semantic bucket ids (reach sites hit / watermarks raised) |
| `edges` | `len u16`, then `len × (u32 slot, u8 bucket)` | sorted novelty set only: slots whose bucket class rose |
| `failure` | `u64` | `FailureId` (0 = none) |
| `energy` | `u32` | assigned energy at last selection |
| `exec_ns` | `u64` | last measured execution time (informational; excluded from content id) |

Content id: 32 bytes from `std.hash.blake3` over `body` only.

Storage: `.coag/corpus/seg-NNNN.cog`, append-only frames `len u32 | crc32c u32 | body`. `Store.open` scans
frames, verifies CRC, rebuilds `Map<Id, Loc>`. A corrupt frame fails closed with
`coag.corpus.Error.Corrupt { at }`; the store never truncates silently. Writing is single-writer (the
coordinator), reading is `mmap`-free slices.

### 5.2 Campaign ledger line (`ledger/<campaign>.jsonl`)

One JSON object per line, written by `coag.report`. `schema_version: 1` stays stable (upstream rule).

```json
{"schema_version":1,"campaign":"kv-race","run":"2026-12-25T18:00:00Z","execs":1048576,"exec_per_s":48211,
 "edges":7181,"edge_buckets":9,"milestones":12,"corpus":{"entries":2048,"minimised":311,"bytes":1884160},
 "fitness":{"mode":"fast","mean_energy":4.2,"explore_ratio":0.7},
 "verdict":"Sampled","failures":[{"id":"0x9f3a…","kind":"Linearizability","token":"bt1_…","minimised":true}]}
```

### 5.3 Regress promotion

A promoted failure becomes one line in `regress/<suite>.regress`, formatted so a test can feed it to
`TrialOptions.regress` (upstream `pkg/verify` contract). The `bt1_` token comes from
`std.tape.replay_token(name, seed, draws)`; coag never formats tokens by hand.

---

## 6. Modules

Signatures below are the **public contract**. R0 makes them compile as skeletons; each row implements them.
All names follow upstream style: path is the first word, verb predicts ownership, `Options` for configuration,
`Error` for the package failure set, `pub`/`priv` always written.

### 6.1 `coag.corpus` — persistent, minimised corpus

```blood
pub struct coag.corpus.Id { priv limbs: [u32; 8] }   // @derive(Copy, Eq, Ord, Hash, Show)
pub struct coag.corpus.Record {
    pub draws: Vec<u64>, pub spans: Vec<std.tape.Span>, pub tags: Vec<u64>,
    pub edges: Vec<EdgeBucket>, pub failure: u64, pub energy: u32, pub exec_ns: u64,
}
pub struct coag.corpus.Options { pub dir: str = ".coag/corpus", pub max_entries: u64 = 65536 }
pub fn coag.corpus.Store.open(Options) -> Store needs { std.sys.Fs } fails { Error }
pub fn Store.put(mut s: Store, move Record) -> Id fails { Error }
pub fn Store.get(s: Store, Id) -> Option<view Record>
pub fn Store.len(s: Store) -> u64
pub fn Store.ids(s: Store) -> []Id                                   // sorted, total order

pub struct coag.corpus.Overview { pub covered: Vec<u32>, pub reduced: Vec<Id>, pub headroom: f64 }
pub fn Store.minimise(s: Store, Slots) -> Minimised                     // greedy set-cover, deterministic
pub fn Store.duplicates(s: Store, FailureId, TopSig) -> Vec<Id>          // crash dedup key
pub fn coag.corpus.encode(Record) -> Vec<u8>                            // COG1 body
pub fn coag.corpus.decode([u8]) -> Record fails { Error }
```

Invariants:

- `decode(encode(r))` is byte-identical to `encode(r)` on VM, native and WASM (gate G0). Golden files in
  `fixtures/corpus/`.
- `minimise` is a set-cover over edge slots, tie-broken by content id: same input set → same output list
  on every machine.
- Dedup key for failures is `(FailureId, blake3(top 8 edge slots sorted))`. The kept record is the ShortLex
  smallest (`std.tape.shortlex_lt`), never the first seen.
- `put` is idempotent: same body → same id, no second write.
- Budget: `put`/`decode` on a preallocated buffer (`@budget(max_heap_allocs: 0)` where the caller supplies
  the buffer).

### 6.2 `coag.campaign` — the parallel driver

```blood
pub struct coag.campaign.Options {
    pub name: str, pub seed: u64 = 0, pub workers: u64 = 0,        // 0 = BLOOD_JOBS
    pub max_execs: u64 = 0, pub max_secs: u64 = 0,                 // 0 = unlimited on that axis
    pub stop_on_failure: bool = true, pub corpus: coag.corpus.Options = .{},
    pub exec_timeout_ns: u64 = 5_000_000_000, pub fitness: coag.fit.Schedule = .{},
}
pub struct coag.campaign.Target {
    pub name: str,
    pub run: fn(mut std.Tape, mut Ctx) -> Coverage,   // capture-free code pointer (fn, not closure)
}
pub struct coag.campaign.Run { pub proof: Proof{Verdict}, pub stats: Stats, pub failures: Vec<Witness> }
pub fn coag.campaign.run(Options, Target) -> Run needs { Tasks, std.sys.Fs } fails { Error }
pub fn coag.campaign.replay(Options, Target, token: str) -> Run      // serial, strict, one tape
```

Shape:

- `run` opens the corpus, forks `workers` on `PoolTasks`, each worker owns its `SimHost` and one arena,
  and loops: `coag.fit.next` gives a parent + mutation; the worker executes one tape (`fresh(trial_seed)`
  then tape-guided mutation over the parent's draws); results go over a `Channel` to the coordinator, which
  is the *only* writer to the store.
- Counters (`execs`, `novelty`, `violations`) are `std.sync.CachePadded` accumulators; no shared mutable
  structure crosses a worker except the channel.
- Stopping: a `CancelSource` per run; the coordinator cancels on first `Violated` when `stop_on_failure`.
  Every worker polls `token.is_cancelled()` once per iteration and exits through `defer`.
- On `Violated`: witness is replayed alone (`replay_strict`) by the coordinator *before* it can be recorded,
  shrunk with `ShrinkCursor` (or `for_frames` for `coag.sched`), and then stored as kind `Failure`.

Invariants:

- **Replay independence**: replaying any recorded failure serially reproduces the same `FailureId`, always.
  Exec options that would change semantics (`workers`) are ignored during replay.
- `run` returns `Proof{Verdict}` from `pkg/verify` — `Proved` only when the target declares its space
  bounded; otherwise `Sampled` / `Violated` / `Unknown`.
- No target call is made after cancel; the process exits within one iteration.
- Scaling gate G2 measures exec/s at 1, 2, 4, 8 workers on a fixed seed budget and requires near-linear.

### 6.3 `coag.sched` — exploring interleavings

A deterministic scheduler over `std.tasks` fibers. It is deliberately **scoped**: it controls fibers created
through `coag.sched`, and primitives it owns (`coag.sched.Cell<T>`, `coag.sched.Chan<T>`, `coag.sched.Lock`).
It does not observe arbitrary code.

```blood
pub struct coag.sched.Plan { pub threads: u32 = 2, pub steps: u32 = 24, pub depth: u32 = 3,
                             pub mode: Mode = .Pct }                       // @derive(Copy)
pub enum coag.sched.Mode { Pct, Dpor }
pub fn coag.sched.run(mut std.Tape, Plan, body: |Sched| -> R) -> R needs { Tasks }
pub fn Sched.fork(mut s: Sched, f: || -> R) -> Task{R}
pub fn Sched.yield_point(mut s: Sched)                             // every coop primitive calls this
```

How the schedule is drawn (PCT):

1. each fiber gets a priority `pick(threads)` at creation (a permutation is drawn for `n` threads, then
   priorities are the ranks);
2. after `depth` change points — positions drawn uniformly from the tape — priorities are redrawn from a
   fresh permutation;
3. the runnable fiber with the highest priority runs until it blocks or calls a `yield_point`.

The schedule picks and the data picks are consumed from **one tape**, in execution order. Therefore:

- the witness is one `bt1_` token (`std.tape.replay_token`), replayable by the same `run` on a fresh tape;
- `ShrinkCursor.for_frames(tape, max_steps, max_frame_steps)` shrinks it — one frame = one schedule decision —
  deleting a change point without touching data;
- the final history is converted to `Call`s and handed to `Spec.linearizable` (or `Spec.conform` against an
  abstract `Model`) to *decide* whether the witness is a real bug. coag reports `Violated` only when the
  oracle says so.

DPOR (`Mode.Dpor`, row R3b) needs read/write visibility, so it runs only on the owned primitives: each
`Cell`/`Chan` records its access set, the scheduler computes happens-before from the trace, and sleep sets
prune equivalent interleavings. Explorations that need races on raw std types are out of scope — state it.

### 6.4 `coag.cov` — edge coverage on both engines

```blood
pub const coag.cov.EDGE_SLOTS: u64 = 65536;
pub const coag.cov.SAT_SLOTS: u64 = 65536;
pub fn coag.cov.bucket(count: u8) -> u8          // 0 1 2 3 4–7 8–15 16–31 32–127 128+
pub fn coag.cov.slot(prev: u32, next: u32) -> u32

pub trait coag.cov.Probe { fn snapshot(mut self, out: mut EdgeMap) }
pub struct coag.cov.EdgeMap { priv run: Vec<u8>, priv bits: Vec<u8> }   // 2 × 64 KiB, reused, never reallocated
pub struct coag.cov.VmProbe  { .. }      // reads the interpreter's EdgeCoverage via a hook
pub struct coag.cov.NativeProbe { .. }   // same ABI, emitted by the compiler pass (R4)
pub fn EdgeMap.begin(mut m: EdgeMap), .finish(mut m: EdgeMap) -> Novelty, .discard(mut m: EdgeMap)
```

Parity contract (the only interesting part):

- `bucket` and `slot` are tested against `compiler/eval/coverage.blood` with golden vectors — change upstream
  means change the golden in one commit (gate G4).
- The native pass emits per-basic-block `__coag_edge(prev, cur)` calls writing the same byte array with the
  same saturating counter, so `EdgeMap` semantics are identical by construction. `slots` differ between
  engines (different CFGs); parity is defined on **bucket-class novelty**, not on raw slot ids: the same
  corpus must yield the same *count of newly covered edges and the same bucket histogram* (G4), and the same
  semantic milestone set (these are source-level ids, `coverage_site_id(func, bb)`).
- Until the pass lands, `coag.cov` is VM-only and fitness falls back to the semantic signal (below).
  **Never** fake native coverage by re-deriving coverage from a source walk; the compiler owns that.

Upstream PR plan lives in `docs/upstream/0001-native-edge-map.md` (R4 writes it, with the measured VM
exec/s baseline and a Clang-built microbenchmark).

Semantic fallback: `ReachTracker.watermark` / `maximize` / `minimize` deltas across `Gen.sometimes` buckets
are always available, on both engines, and are the semantic half of the fitness.

### 6.5 `coag.fit` — power schedules and hybrid fitness

```blood
pub struct coag.fit.Schedule { pub mode: Mode = .Fast, pub explore_ratio: f64 = 0.7,
                               pub decay: f64 = 0.05, pub max_energy: u32 = 64,
                               pub edges: f64 = 1.0, pub semantic: f64 = 2.0 }
pub enum coag.fit.Mode { Explore, Exploit, Fast, Rare }              // round-robin, max-energy, AFLFast, rarest-bucket
pub struct coag.fit.Pick { pub parent: Option{coag.corpus.Id}, pub mutations: u32, pub energy: u32 }
pub fn coag.fit.next(mut Fit, Schedule, corp: view Store) -> Pick
pub fn coag.fit.record(mut Fit, Pick, Novelty)                       // updates hit counts + watermarks
pub fn coag.fit.score(s: Schedule, novelty: Novelty) -> f64

score(r) = s.edges * |novelty edges(r)| + s.semantic * Σ_s Δ watermark_s(r)
energy(p) = clamp(1 + floor(score), 1, max_energy) / (1 + hits(p)) ^ (mode == .Fast ? 1 + decay * hits(p) : 1)
```

- **Novelty** is the pair `(edge slots whose bucket class rose, semantic buckets that rose)`.
- Selection mixes: with probability `explore_ratio` pick uniformly (or rare-first in `.Rare`), else pick the
  max-energy seed. The draw comes from a seeded `std.rand.Rng` derived from the campaign seed: selection is
  reproducible, and therefore so is the schedule order.
- Mutation operators are the VM runner's (`sweep`, bit-flip, byte-havoc, arith ±1..16, splice, trim, extend),
  applied to the draw sequence and width-masked to the tape's used width. They are lifted, not rewritten.
- Gate G5: on a fixed budget and seed, `.Fast` covers strictly more buckets than `.Explore` round-robin on
  the two reference targets, measured by the ledger (not by assertion).

### 6.6 `coag.gram` — grammar-driven generation on a tape

```blood
pub struct coag.gram.Grammar { .. }        // EBNF productions, reusing pkg/grammar/ebnf where its types are public
pub fn coag.gram.dir(Grammar, mut std.Tape, max_depth: u32) -> Vec<u8>     // derivation is pure tape
pub fn coag.gram.dir_str(Grammar, mut std.Tape, max_depth: u32) -> str
```

- Each alternative choice is a `t.pick(n)`; each repetition count a `t.pick(k + 1)`; each terminal run a
  length from `t.uint_span(1, cap)`; every repeat iteration is a `Tape.mark` span, so deleting an iteration
  shrinks in one probe.
- The output is a byte string fed to the target (a parser, decoder, or validator). The target's verdict is
  unrelated to coag — `coag.gram` only guarantees the string is in the language.
- Fallback if `pkg/grammar`'s EBNF parser is not public: coag carries a *small* EBNF reader for the subset it
  needs and says so in the ADR. No parser generator, no general-purpose regex engine.

### 6.7 `coag.report` — ledger, SARIF, TUI, ratchet

```blood
pub struct coag.report.Entry { .. }                                    // §5.2 line
pub fn coag.report.append(path: str, Entry) needs { std.sys.Fs }
pub fn coag.report.sarif(Run) -> str                                   // SARIF 2.1.0, one rule per FailureKind
pub fn coag.report.ratchet(baseline: str, current: str) -> Verdict     // exit 1 on any bucket-class drop
pub fn coag.report.render(Run) -> TuiFrame                             // pkg/tui
```

The ratchet is the only CI-facing piece: reading two ledgers and comparing `(edges, bucket histogram,
milestone set)` lexicographically. A campaign that loses coverage fails CI; a corpus that grows without
coverage gain fails with `headroom == 0` message.

---

## 7. Performance and allocation contract

Upstream's own numbers are the bar. Constraints below are testable and gate-enforced.

| Rule | Where | Gate |
|---|---|---|
| `@budget(max_heap_allocs: 0)` on hot-path helpers (edge map ops, corpus encode/decode into a caller buffer, `fit.score`, `slot`) | private test wrappers, upstream idiom | M3 |
| `EdgeMap` is 2 × 64 KiB, allocated once per worker, cleared by touched-list (VM `discard_run` pattern) | `coag.cov` | G4 |
| Corpus entries in an arena, per-worker; only ids cross the channel | `coag.campaign` | G2 |
| `@derive(std.SoA)` for per-edge tables; `std.simd.u8x32` for edge comparisons | `coag.cov`, `coag.fit` | M3 |
| No `global` mutable state; `CachePadded` counters at boundaries only; `Shared<T>` only across workers | `coag.campaign` | review |
| 24-byte zero-RC buffers (`buf<T>`/`str` ≤ 23 B inline) for ids and names; no `Vec` per iteration | all | review |
| Workers = `BLOOD_JOBS` default, no arbitrary cap (upstream rule) | `coag.campaign` | G2 |

Scale target (G2/G4): ≥ 10× the VM `--fuzz` per-core throughput once native coverage exists, and not slower
than `--fuzz` before it. Measured, not asserted.

---

## 8. Verdict and trust ladder

coag's output is `pkg/verify`'s `Proof<A>`, unchanged. Mapping the whole product onto it:

| Outcome | Verdict | Meaning |
|---|---|---|
| exhaustive model, no violation | `Proved` | bounded certificate from `Spec.explore` |
| sampled + zero violations | `Sampled` | evidence, never a proof |
| witness replayed + shrunk + oracle-confirmed | `Violated { id, detail, witness, secondary }` | bug |
| 0 accepted trials | `Unknown(.AllRejected)` | nothing was tested — CI red |
| timeout / budget | `Unknown(.BudgetExceeded)` | never counted as a pass |
| replay drift | `Unknown(.DriftedReplay)` | target changed under the corpus → corpus invalidated |

coag adds no claim type. "Unaudited" applies to `std.hash`'s BLAKE3 (non-cryptographic use here) and is noted
wherever the ledger reports a hash, matching upstream's honesty convention.

---

## 9. Failure model

- Every package has one flat `Error` enum (`coag.corpus.Error`) with condition-named variants (`Corrupt`,
  `NotFound`, `Closed`, `Budget`). No `panic`, no `unwrap` in library paths.
- I/O lives at the CLI edge; library packages take `needs { std.sys.Fs }` only where they must (`Store`,
  `report.append`) and offer `provide { std.sys.MemFs }` tests.
- A target that traps is a **finding**, not a crash: the worker wraps the iteration in the runner's guarded
  path, catches the trap as the VM runner does, and reports it as a `Violated` with `FailureKind.Custom("trap")`.
  If a trap cannot be caught on the native engine, the campaign reports `Unknown(.Internal)` and the ledger
  says so — never a silent pass.
- Cancel is cooperative and observable (`CancelToken`); an in-flight iteration finishes or aborts, its
  result is discarded, the join happens before `run` returns.

---

## 10. Upstream work coag depends on (the only compiler change)

One PR to `anomalyco/blood` (R4): an LLVM pass emitting `__coag_edge(prev: u32, cur: u32)` at basic-block
boundaries, writing a caller-provided 64 KiB byte array — the same layout `EdgeCoverage` uses. Preconditions
for the PR: `docs/upstream/0001-native-edge-map.md` accepted in review terms (no new CLI flag; the map is
opt-in through an existing hook), a benchmark showing the cost ≤ 5% on the repo's own bench set, and golden
parity vectors between `bucket`/`slot` and the compiler owner.

Until merged, the `NativeProbe` path is compiled out and `coag.cov` documents VM-only. coag's own repository
never patches the toolchain; the PR is the seam.

---

## 11. Open questions (each gets an ADR before the row that needs it)

1. **Corpus growth policy** — when does a corpus stop being a cache and start being a fixture? Proposal:
   `fixtures/manifest.blood` pins a small promoted set; everything else is regenerated. ADR-001 (R1).
2. **Cross-engine slot parity** — is bucket-histogram parity enough for a campaign steered by a mixed corpus,
   or do we need a stable source-level edge id? ADR-002 (R4).
3. **Semantic fitness units** — a watermark delta is a `f64` in `[0,1]` per site; summing across sites
   weights noisy sites equally. Proposal: per-site EWMA normalisation. ADR-003 (R5).
4. **Model checker invocation** — `Spec.linearizable` decides a history; who builds histories from schedule
   witnesses, and what is the client/key mapping? ADR-004 (R3).
5. **`pkg/grammar` reuse** — whether its EBNF node types are public enough to depend on. ADR-005 (R6).
6. **Ledger retention** — one file per campaign per CI run, or a rolling last-N? ADR-006 (R7).

---

## 12. Gate index

Gates, owners and thresholds live in [ROADMAP.md](ROADMAP.md); this section only fixes the convention:
gate `<n>` is a test whose title starts with `gate G<n>` in `gates/`, runnable with
`blood test -k "gate G<n>"`, and its evidence file is `evidence/G<n>.md` (command, date, raw output tail,
ledger excerpt). A status flip in ROADMAP.md without its evidence file is not a pass.
