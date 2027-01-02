# coag — architecture

Status: shipped contract, synced to the merged lanes and ADR-001..011 by R17 · originally owned by R0
Toolchain pin: Blood **v0.0.30** (`workspace.blood` `toolchain: "0.0.30"`)
Upstream reference: [anomalyco/blood](https://github.com/anomalyco/blood), branch `dev`

Sections below state what is shipped in this tree. Deferred work (native coverage pass, WASM, native
trap catching, the `pkg/tui` binding, `@derive(std.SoA)`/SIMD tables) is marked **deferred**.

## Contract delta

| ADR | Contract change | Reflected in |
|---|---|---|
| ADR-001 | corpus growth policy; `EdgeBucket`, `Slots`, `Minimised`, `TopSig`; `put` needs `Fs`; `ids` returns owned `Vec`; span wire omits `end`; id over body | §5.1, §6.1 |
| ADR-002 | cross-engine parity is newly-covered count + bucket histogram + milestone set, never raw slots | §6.4 |
| ADR-003 | semantic delta is the count of risen milestones (Δ ∈ {0,1}); EWMA is diagnostic, not steering | §6.5 |
| ADR-004 | `coag.sched` builds histories (`begin`/`end`/`history`), oracle decides, frames are schedule picks | §6.3 |
| ADR-005 | `coag.gram` carries a small EBNF reader instead of depending on `pkg/grammar` | §6.6 |
| ADR-006 | one append-only ledger per campaign per run; `sarif`/`render` take `Entry`; ratchet compares scalars; frame is 16-row plain text | §5.2, §6.7 |
| ADR-007 | campaign `Options`/capabilities, target surface, coordinator-only writer, `Witness.Trace` payload, trap catching deferred | §6.2, §9, §10 |
| ADR-008 | `coag.campaign.Target` is a static-dispatch trait, `run<T: Target>(Options)` | §6.2 |
| ADR-009 | engine tuple in differential ledger lines (`vm/draws`, `vm/seed` live; `native`, `wasm` deferred); same-tape verdict comparison | §5.2, §6.4 |
| ADR-010 | `Mode.Dpor` is the offline `coag.sched.explore` path over owned primitives | §6.3 |
| ADR-011 | deterministic rounds driven by the coordinator; `trial_seed(seed, 0, i)`; `Options.fitness`, `Options.ledger`; `Run.ledger` | §4, §6.2 |
| ADR-016 | batched corpus append `Store.put_many`; campaign flushes a round's novel records once | §5.1, §6.1 |
| ADR-021 | pooled target execution: `ExecPool` edge/scratch buffers and the additive `Target.run_pooled` hook | §6.2 |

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
4. **coverage guidance** — a VM-side edge-map client with the upstream ABI and an engine-availability
   tuple for the differential (`coag.cov`); the native edge-map pass is **deferred** (proposal only,
   `docs/upstream/0001-native-edge-map.md`);
5. **hybrid fitness** — edge novelty and a semantic-milestone term in the score, with power schedules
   (`coag.fit`); the campaign currently feeds the edge half, milestone wiring from `ReachTracker` deferred;
6. **grammar-driven generation** that shrinks like a tape (`coag.gram`);
7. a **campaign ledger** (JSONL), SARIF, a 16-row plain-text frame, and a CI ratchet (`coag.report`),
   plus a small `coag` CLI (`coag.cli`).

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
| Edge map (VM) | `compiler/eval/coverage.blood` (`EdgeCoverage`, `EDGE_MAP_BYTES = 65536`, `edge_slot(prev,next) = ((prev>>1)^next) & 0xffff`, `edge_bucket`, `begin_run`/`finish_run`/`discard_run`/`interesting`, milestones) | ABI parity: same 64 KiB, same bucket classes `0,1,2,3,4–7,8–15,16–31,32–127,128+`; `coag.cov` mirrors the semantics and is pinned by golden vectors (the native pass is deferred) |
| Mutations (VM runner) | `compiler/runner/fuzz.blood` (sweep, bit-flip, byte-havoc, arith, splice, trim/extend, width-masked) | mutation operators are lifted from this file, not reinvented; width-masking from the draw width of `std.Tape` |
| Verdicts, failure identity, replay | `pkg/verify` (`Proof<A>`, `FailureId`, `FailureKind`, `Witness<A>`, `Replay<F>`, `TrialOptions { replay:, regress: }`) | coag returns `Proof`; never invents a second verdict type |
| Reachability / watermarks | `pkg/verify/reach.blood` (`ReachTracker`, `SwarmMask`) | semantic fitness signal; swarm masks for per-worker diversity |
| Model checking / conformance | `pkg/verify` (`Spec.explore`, `Spec.conform`, `Spec.linearizable`, `Spec.liveness`) | schedule witnesses are handed to `Spec.linearizable` / `Spec.conform` as the oracle |
| Simulated environment | `std/sim/*` (`SimHost`, `SimRandom`, `SimNet`, `SimFs`, `SimDisk`) | one tape drives the whole environment per iteration |
| Concurrency | `std/tasks.blood` (`CancelToken`, `CancelSource`, `fiber_spawn`, `PoolTasks`) | cooperative cancellation, fibers for `coag.sched` |
| Mutation gate | `pkg/verify/break_gate.blood` (`verify.breaks`, `assert_all_break`) | meta-gate on coag itself |
| Hashing / codecs | `std/hash.blood` (`std.hash.blake3`, `blake3_keyed`), `@derive(bind.Pack)` | content ids, record codec |
| CLI argv, help, completions | `aorte` (`github:elcoosp/aorte`, tag `v0.1.2`) | `aorte.run_args` over the `@derive(cli.Command)` tree in `coag.cli.api`; `--aorte-explain` / `--aorte-diagram` directives and the `__complete` reply protocol |
| CLI error diagnostics | `thrombin` (`github:elcoosp/thrombin`, tag `v0.2.0`, `caps: []`) | `@derive(thrombin.Error)` on `coag.cli.api.Error`, rendered through `thrombin.Handler.Graphical` (codes `COAG-CLI-001..003`, severity `critical` = exit 2) with `--color` / `NO_COLOR` |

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
  CAMP --> REP["coag.report<br/>ledger · SARIF · frame · ratchet"]
  CLI --> CLIP["coag.cli<br/>run · replay · corpus cmin · ratchet"]
  FIT --> CORP
  FIT --> COV
  CORP --> TAPE["std.Tape · bt1_ · ShrinkCursor"]
  SCHED --> TASKS["std.tasks · CancelToken · fibers"]
  CAMP --> VERIFY["pkg/verify · Proof · FailureId"]
  CAMP -. "deferred (target-owned)" .-> SIM["std.sim.SimHost"]
  CAMP --> TASKS
  COV -. "ABI 64 KiB" .-> VM["compiler/eval/coverage.blood"]
  COV -. "ABI 64 KiB (deferred: upstream pass)" .-> NAT["compiler/llvm hook"]
  REP --> LEDGER[("ledger/*.jsonl")]
  REP --> SARIF[("out/*.sarif")]
```

---

## 3. Package layout and dependency rules

```
coag/
  package.blood            # Package { name: "coag", caps: [], test_caps: [.Clock, .Env, .Fs, .Scheduler, .Stdio] }
  coag.blood               # facade: docs + VERSION constant only
  corpus/                  # coag.corpus
  campaign/                # coag.campaign
  sched/                   # coag.sched
  cov/                     # coag.cov
  fit/                     # coag.fit
  gram/                    # coag.gram
  report/                  # coag.report (fixtures/frame_golden.txt)
  cli/                     # coag.cli: entry package (main)
  cli/api/                 # coag.cli.api: handlers, testable without the entry package
  examples/                # coag.examples: runnable quickstart
  gates/                   # gate tests, one file per gate (titles start with "gate G<n>")
  docs/decisions/          # ADR-NNN-*.md, one per contract change
  docs/upstream/           # the compiler PR proposal (0001-native-edge-map.md)
  ledger/                  # campaign ledgers (committed only if a gate reads them)
```

There is no top-level `fixtures/` directory: golden files live with their owner (`cov/fixtures/`,
`report/fixtures/`, `gates/meta_cog1_golden.txt`), and large corpora are generated deterministically
inside tests (ADR-001).

Rules:

- Each directory above is a real boundary (own `package.blood`, e.g. `name: "coag.corpus"`), because each is
  a capability with an independent consumer. No further subdivision until a folder exceeds ~15 non-test files
  (upstream style limit).
- Since v0.0.23, a scoped dot-call into a sibling package requires it in the manifest: every child package
  lists its coag siblings under `deps: [Dep { name: "coag.corpus" }]` (and `test_deps` for test-only edges).
  Packages without a `namespace` line get one (`namespace coag.corpus`).
- `coag.corpus` depends on nothing in coag. `coag.fit` depends on `coag.corpus` + `coag.cov`.
  `coag.campaign` depends on `coag.corpus`, `coag.cov`, `coag.fit`, `coag.report` and `verify` (not
  `coag.sched`). `coag.report` reads plain data, never the store. `coag.cli.api` wraps the campaign
  packages for the CLI; `coag.cli` is the entry package that parses argv through aorte (`v0.1.2`,
  GitHub tag, declared in `cli/package.blood` together with a direct `config` edge so aorte's
  config capability stays inside the existing `coag.cli` ceiling), and renders command failures
  through thrombin (`v0.2.0`, `caps: []`, declared in `cli/api/package.blood`).
- No cycles. `coag.cov` and `coag.sched` never import `coag.campaign`.
- Tests are `*_tests.blood` in a `"tests"` batch, upstream convention.
- `caps: []` for every library package, including `coag.cli.api`. Only the CLI entry package
  `coag.cli` declares `.Clock`, `.Env`, `.Fs`, `.Process`, `.Scheduler`, `.Stdio`. `test_caps` may add
  `.Clock`, `.Env`, `.Fs`, `.Scheduler`, `.Stdio` for the test batch.

---

## 4. The determinism axiom

> **The only source of nondeterminism in a coag campaign is `std.Tape`. Wall clock, hash-map iteration
> order, address values, worker count and thread interleaving may never influence a target's choice
> sequence or the verdict.**

Consequences, enforced by gates G2/G9 and meta-gate M2:

1. **Seed algebra.** The public helpers keep the ladder: worker `w` gets
   `worker_seed = splitmix_word(S, w + 1)`, iteration `i` gets
   `trial_seed = splitmix_word(worker_seed, i + 1)` (`coag.campaign.worker_seed`, `trial_seed`).
   The integrated campaign (ADR-011) drives fixed coordinator-selected rounds where **global trial
   index `i`** uses `trial_seed(S, 0, i)` and `Context { worker: 0, iteration: i, seed: S }`, with a tape
   from `std.tape.fresh(trial_seed)`. Physical worker ids are never exposed, so worker count changes
   only where an iteration executes, never the trial-seed sequence, corpus trajectory, or ledger
   counts (with `stop_on_failure: false`).
2. **Witnesses are serial.** A failing witness is replayed by the coordinator, alone, on a fresh tape built
   from its draws (`std.Tape.replaying_strict`), through the same entry point, and must fail identically
   (`FailureId` equal) before it is recorded or promoted. A witness that only fails under a particular
   interleaving is a `coag.sched` witness, whose schedule is part of the tape — never a flaky report.
3. **No clock in a target.** `exec_timeout_ns` cancels a run, it does not decide anything: a timed-out
   candidate is `Unknown(.BudgetExceeded)`, never `Violated` and never enters the corpus.
4. **Derived ids are content ids.** Records are addressed by BLAKE3 of their body (the bytes after the
   16-byte header). Iteration numbers, worker ids and timestamps live in the ledger, not in the record.
5. **Corpus order is total.** Every scan, tie-break or cmin iteration sorts by content id before comparing.

---

## 5. Wire formats

### 5.1 COG1 corpus record

Little-endian, fixed header, fixed-width fields throughout (no varints).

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
| `spans` | `len u16`, then `len × (u32 len_slot, u32 start)` | `Tape.mark` spans, for shrink-by-deletion; `decode` reconstructs `end = start` (ADR-001) |
| `tags` | `len u16`, then `len × u64` | sorted semantic bucket ids (reach sites hit / watermarks raised) |
| `edges` | `len u16`, then `len × (u32 slot, u8 bucket)` | sorted novelty set only: slots whose bucket class rose |
| `failure` | `u64` | `FailureId` (0 = none) |
| `energy` | `u32` | assigned energy at last selection |
| `exec_ns` | `u64` | last measured execution time (informational; excluded from content id) |

Content id: 32 bytes from `std.hash.blake3` over `body` only (the bytes after the 16-byte header);
`encode` returns header + body and frames store those bytes. The shipped encoder writes kind `2`
when `failure != 0`, otherwise kind `0`, and writes `origin` and `parent` as `0`; kinds `1` and `3`
remain reserved wire values (ADR-001).

`Store.open` scans frames, verifies CRC, and rebuilds the id/record lists. A corrupt frame fails
closed with `coag.corpus.Error.Corrupt { at }`; the store never truncates silently. Writing is
single-writer (the campaign coordinator), reading is `mmap`-free slices. `Options.max_entries` caps
the store: a `put` past the cap fails `Error.Full` (ADR-001).

### 5.2 Campaign ledger line (`ledger/<campaign>.jsonl`)

One JSON object per line, written by `coag.report.append` (called by `coag.campaign.run` when
`Options.ledger` is non-empty). The shape is `coag.report.Entry`; `schema_version: 1` stays stable
(upstream rule). `run` (wall clock) and `exec_per_s` are informational and excluded from determinism
comparisons. A differential ledger line (`coag.cov.diff.ledger_entry`) carries the same verdict
fields plus an `engines` tuple (ADR-009).

```json
{"schema_version":1,"campaign":"kv-race","run":"2026-12-25T18:00:00Z","execs":1048576,"exec_per_s":48211,
 "edges":7181,"edge_buckets":9,"milestones":12,"corpus":{"entries":2048,"minimised":311,"bytes":1884160},
 "fitness":{"mode":"fast","mean_energy":4.2,"explore_ratio":0.7},
 "verdict":"Sampled","failures":[{"id":"0x9f3a…","kind":"Linearizability","token":"bt1_…","minimised":true}]}
```

### 5.3 Regress promotion

A promoted failure becomes one line in `regress/<suite>.regress`, formatted so a test can feed it to
`TrialOptions.regress` (upstream `pkg/verify` contract). `coag.corpus.regress_line` builds the line
and `coag.corpus.append_regress` appends it. The `bt1_` token comes from
`std.tape.replay_token(name, seed, draws)`; coag never formats tokens by hand.

---

## 6. Modules

Signatures below are the **shipped public contract**, amended by ADR-001..011. Ask
`blood show --sig <symbol>` for a live signature.
All names follow upstream style: path is the first word, verb predicts ownership, `Options` for configuration,
`Error` for the package failure set, `pub`/`priv` always written.

### 6.1 `coag.corpus` — persistent, minimised corpus

```blood
pub struct coag.corpus.Id { priv limbs: [u32; 8] }          // @derive(Copy, Eq, Ord, Hash, Show)
pub struct coag.corpus.EdgeBucket { pub slot: u32, pub bucket: u8 }
pub struct coag.corpus.Record {
    pub draws: Vec<u64>, pub spans: Vec<std.tape.Span>, pub tags: Vec<u64>,
    pub edges: Vec<EdgeBucket>, pub failure: u64, pub energy: u32, pub exec_ns: u64,
}
pub struct coag.corpus.Options { pub dir: str = ".coag/corpus", pub max_entries: u64 = 65536 }
pub enum coag.corpus.Error { Corrupt { at: u64, why: str }, NotFound, Closed, Io { why: str }, Full }

pub struct coag.corpus.Slots { pub slots: Vec<u32> }        // empty = every slot
pub struct coag.corpus.Minimised { pub kept: Vec<Id>, pub covered: Vec<u32>, pub headroom: f64 }
pub struct coag.corpus.Overview { pub covered: Vec<u32>, pub reduced: Vec<Id>, pub headroom: f64 }
pub struct coag.corpus.TopSig { pub slots: Vec<u32> }        // sorted unique lowest 8 slots

pub fn coag.corpus.Store.open(Options) -> Store needs { std.sys.Fs } fails { Error }
pub fn Store.put(mut s: Store, move Record) -> Id needs { std.sys.Fs } fails { Error }
pub fn Store.put_many(mut s: Store, [Record]) -> u64 needs { std.sys.Fs } fails { Error }  // one buffered append
pub fn Store.get(s: Store, Id) -> Option<view Record>
pub fn Store.len(s: Store) -> u64
pub fn Store.ids(s: Store) -> Vec<Id>                        // sorted, total order
pub fn Store.ids_into(s: Store, mut out: Vec<Id>)            // sorted ids into a caller buffer
pub fn Store.minimise(s: Store, Slots) -> Minimised          // greedy set-cover, deterministic
pub fn Store.duplicates(s: Store, u64, TopSig) -> Vec<Id>    // crash dedup key (record failure key)
pub fn Store.kept(s: Store, u64, TopSig) -> Option<Id>       // ShortLex-smallest of a dedup group

pub fn coag.corpus.fits_widths(view Record) -> bool          // counts and span fields fit the COG1 widths
pub fn coag.corpus.encode(Record) -> Vec<u8> fails { Error }  // COG1 header + body
pub fn coag.corpus.encode_into(Record, mut out: std.bytes.Bytes) -> u64 fails { Error }  // caller buffer, 0 allocs
pub fn coag.corpus.decode([u8]) -> Record fails { Error }
pub fn coag.corpus.id_of([u8]) -> Id                         // BLAKE3 of bytes[16..]
pub fn coag.corpus.record_id(Record) -> Id fails { Error }
pub fn coag.corpus.top_sig([EdgeBucket]) -> TopSig
pub fn coag.corpus.regress_line(str, u64, Record) -> str     // bt1_ token from std.tape.replay_token
pub fn coag.corpus.append_regress(str, str, u64, Record) needs { std.sys.Fs } fails { Error }
```

Invariants:

- `decode(encode(r))` is byte-identical to `encode(r)` across engines (gate G0); COG1 goldens are
  `gates/meta_cog1_golden.txt`, and the round-trip is tested on generated records.
- `minimise` is a greedy set-cover over `(slot, bucket)` pairs (restricted to `Slots`, or every slot
  when empty), tie-broken by content id: same input set → same output list on every machine. `kept` is
  sorted by content id and `headroom` is the fraction of records removed (ADR-001).
- Dedup key for failures is `(record failure key, top-8 edge signature)`; the kept record is the
  ShortLex smallest draws (`std.tape.shortlex_lt`), never the first seen.
- `put` is idempotent: same body → same id, no second write; past `max_entries` it fails `Error.Full`.
  `put_many` appends all novel records of a batch with one segment write and fails `Error.Full` before
  writing anything when the batch would pass `max_entries`; the on-disk frames are identical to `put` (ADR-016).
- Budget: `encode_into` on a caller-supplied buffer and the store/decode hot paths carry
  `@budget(max_heap_allocs: 0)` test wrappers (meta-gate M3).

### 6.2 `coag.campaign` — the parallel driver

```blood
pub struct coag.campaign.Options {
    pub name: str, pub seed: u64 = 0, pub workers: u64 = 0,        // 0 = BLOOD_JOBS (Env, fallback Tasks.width)
    pub max_execs: u64 = 0, pub max_secs: u64 = 0,                 // 0 = unlimited on that axis
    pub stop_on_failure: bool = true, pub corpus: coag.corpus.Options = .{},
    pub exec_timeout_ns: u64 = 5_000_000_000, pub fitness: coag.fit.Schedule = .{},
    pub ledger: str = "",                                          // "" = write no ledger line
}
pub struct coag.campaign.ExecPool {                                // ADR-021 caller-owned buffers
    pub edges: Vec<coag.corpus.EdgeBucket>, pub scratch: Vec<u8>,
    pub failure: Option<Failure>,                                  // R68: failure rides the pool
}
pub struct coag.campaign.PooledCoverage {
    pub rejected: bool,                                            // R68: one-byte pooled return
}
pub trait coag.campaign.Target {                                   // ADR-008 static dispatch
    fn name() -> str;
    fn run(mut tape: std.Tape, mut ctx: Context) -> Coverage;
    fn sim_host() -> bool { false }                                // ADR-012
    fn run_pooled(mut tape: std.Tape, mut ctx: Context, mut pool: ExecPool) -> PooledCoverage;
                                                                    // default: calls run, moves edges + failure (ADR-021)
}
pub struct coag.campaign.Context { pub worker: u64, pub iteration: u64, pub seed: u64 }
pub struct coag.campaign.Coverage {
    pub edges: Vec<coag.corpus.EdgeBucket>, pub failure: Option<Failure>, pub rejected: bool,
}
pub struct coag.campaign.Failure { pub id: verify.FailureId, pub detail: str }
pub struct coag.campaign.Stats { pub execs: u64, ... }             // accepted/rejected/failures/recorded/...
pub struct coag.campaign.Witness { pub id: verify.FailureId, pub detail: str, pub token: str, ... }
pub enum coag.campaign.Verdict { Passed, Failed }
pub struct coag.campaign.Run {
    pub proof: verify.Proof<Verdict>, pub stats: Stats, pub failures: Vec<Witness>,
    pub ledger: coag.report.Entry,
}
pub fn coag.campaign.run<T: Target>(Options) -> Run
    needs { std.tasks.Tasks, std.sys.Fs, std.sys.Clock, std.sys.Env } fails { Error }
pub fn coag.campaign.replay<T: Target>(Options, token: str) -> Run  // serial, strict, one tape
```

Shape (ADR-007, ADR-011):

- `run` opens the corpus and drives fixed-size **coordinator rounds**: `coag.fit.next` picks a parent and
  energy on the current corpus snapshot, the coordinator expands each pick into mutation trial specs, and
  `std.tasks.run_workers` executes the concrete trials. Workers never touch the store, `Fit`, or `EdgeMap`;
  they return each trial's draws, edge buckets, and optional failure. The coordinator folds results back in
  global trial-index order through one `coag.cov.EdgeMap`, one `coag.fit.Fit`, and is the *only* writer to
  the store. Batch size and trial indices are independent of `workers`.
- Each worker owns one `ExecPool` and clears its edge/scratch buffers before every `run_pooled` call, so a
  pooled target writes its edges into a reusable caller-owned buffer instead of allocating a fresh
  `Coverage` edge vector per execution. The default `run_pooled` delegates to `run`, so existing targets
  and the `sim_host` path are unchanged (ADR-021).
- `Context` is derived from the global trial index (`worker: 0`, `iteration: i`, `seed: S`); physical worker ids
  are not exposed. Workers execute through `std.tasks.run_workers` (`Tasks` provided by the caller).
- Stopping: a `CancelSource` per run; when `stop_on_failure` is set, a worker cancels it on first observed
  failure and every worker polls its token once per iteration. Cancellation is cooperative and racy by
  design; recorded witnesses are unaffected.
- On `Violated`: the coordinator replays the witness alone, strictly (`std.Tape.replaying_strict` +
  `std.tape.check_exact`), before it can be recorded; the witness token comes only from
  `std.tape.replay_token`. Because `verify.TapeWitness` has no public constructor (upstream gap), the
  proof's witness payload is `verify.Witness.Trace` and the `bt1_` token lives on `Witness.token`.
- `Options.ledger`, when non-empty, appends the `Run.ledger` entry through `coag.report.append`.

Invariants:

- **Replay independence**: replaying any recorded failure serially reproduces the same `FailureId`, always.
  Exec options that would change semantics (`workers`, `stop_on_failure`) are ignored during replay.
- `run` returns `Proof{Verdict}` from `pkg/verify` — `Sampled` with zero violations, `Violated` after a
  strict replay, or `Unknown` (`.BudgetExceeded`, `.DriftedReplay`, `.NoTrials`, `.AllRejected`). `Proved`
  is not emitted by the sampler; a bounded proof comes from the model checker.
- Determinism: same seed, corpus, and options produce the same failure set and ledger fields (except wall
  clock `run` and `exec_per_s`) at workers 1 and 8 when `stop_on_failure` is false (gate G9, M2).
- No target call is made after cancel; the worker exits within one iteration.
- Scaling gate G2 measures exec/s at 1, 2, 4, 8 workers; on loaded hosts it may report a diagnostic skip
  (R12 / evidence/G12.md) rather than a false green.
- Trap handling is **deferred** (ADR-007): pure Blood cannot catch a native trap, so a trap aborts the
  process (non-zero exit) and never becomes a silent pass.

### 6.3 `coag.sched` — exploring interleavings

A deterministic scheduler over `std.tasks` fibers. It is deliberately **scoped**: it controls fibers created
through `coag.sched`, and primitives it owns (`coag.sched.Cell<T>`, `coag.sched.Chan<T>`, `coag.sched.Lock`).
It does not observe arbitrary code.

```blood
pub struct coag.sched.Plan { pub threads: u32 = 2, pub steps: u32 = 24, pub depth: u32 = 3,
                             pub mode: Mode = .Pct }                       // @derive(Copy)
pub enum coag.sched.Mode { Pct, Dpor }
pub fn coag.sched.run<R>(mut std.Tape, Plan, body: |Sched| -> R) -> R
pub fn coag.sched.run_report<R>(mut std.Tape, Plan, body: |Sched| -> R) -> (R, Report)
pub fn coag.sched.replay<R>(Plan, token: str, body: |Sched| -> R) -> Replayed<R> fails { Error }
pub fn coag.sched.explore<R>(Plan, body: |Sched| -> R, visit: |Vec<u64>, R| -> bool) -> Dpor

pub fn Sched.fork<R>(mut s: Sched, f: || -> R) -> Task<R>
pub fn Sched.yield_point(mut s: Sched)                  // every owned primitive calls this
pub fn Sched.draw(s: Sched, n: u64) -> u64              // target data draws off the same tape
pub fn Sched.begin(mut s: Sched, key: u64, tag: u64) -> u64   // ADR-004 history bracket
pub fn Sched.end(mut s: Sched, call: u64, answer: u64)
pub fn Sched.history<A>(s: Sched, f: |HistCall| -> A) -> Vec<verify.Call<A>>
pub fn Sched.calls(s: Sched) -> Vec<HistCall>

pub struct coag.sched.Report { pub token: str, pub frames: u64, pub steps: u64,
    pub draws: Vec<u64>, pub spans: Vec<std.tape.Span>, pub drifted: bool, pub complete: bool }
pub struct coag.sched.Dpor { pub complete: u64, pub truncated: u64, pub pruned: u64,
    pub races: u64, pub runs: u64, pub steps: u64 }
pub struct coag.sched.Cell<T> / Chan<T> / Lock    // owned primitives
```

How the schedule is drawn (PCT):

1. each fiber gets a priority `pick(threads)` at creation (a permutation is drawn for `n` threads, then
   priorities are the ranks);
2. after `depth` change points — positions drawn uniformly from the tape — priorities are redrawn from a
   fresh permutation;
3. the runnable fiber with the highest priority runs until it blocks or calls a `yield_point`.

The schedule picks and the data picks are consumed from **one tape**, in execution order. Therefore:

- the witness is one `bt1_` token (`std.tape.replay_token`), replayable by `run`/`run_report` on a fresh
  tape and strictly replayed by `coag.sched.replay` (`Tape.replaying_strict` + `check_exact`, `Error.Drift`
  on mismatch);
- `ShrinkCursor.for_frames(tape, max_steps, max_frame_steps)` shrinks it — one frame = one schedule pick,
  marked with `Tape.mark(0, at)`, so deleting a frame removes one schedule decision without touching the
  target's unframed data draws;
- the history is built by the target through `Sched.begin(key, tag)` / `Sched.end(call, answer)`
  (ADR-004): `Sched.history` maps `HistCall` to `verify.Call<A>` (completed calls `Call.completed`,
  open calls `Call.indeterminate`), and `Spec.linearizable` / `Spec.try_linearizable` / `Spec.conform`
  decide whether the witness is a real bug. `coag.sched` reports `Violated` only when the oracle says so.

DPOR (`Mode.Dpor`, ADR-010) runs through `coag.sched.explore`: `plan.mode` selects `.Pct` (sweeps seeds)
or `.Dpor` (sleep-set DFS over fiber choices). Access sets are recorded only by the owned primitives —
`Cell.get` reads; `Cell.set`, `Chan.send`/`recv`, `Lock.lock`/`unlock` write — and the trace's vector
clocks compute happens-before and race candidates. `Dpor` reports `complete`/`truncated`/`pruned`/`races`/
`runs`/`steps`. `run`/`run_report`/`replay` stay tape-driven PCT; each `explore` execution uses a fresh
epoch and data from `std.tape.fresh(0)`. Races on raw std types (atomics, channels, files) are out of
scope and invisible.

### 6.4 `coag.cov` — edge coverage client and engine tuple

```blood
pub const coag.cov.EDGE_SLOTS: u64 = 65536;
pub const coag.cov.SAT_SLOTS: u64 = 65536;
pub fn coag.cov.bucket(count: u8) -> u8          // 0 1 2 3 4–7 8–15 16–31 32–127 128+
pub fn coag.cov.slot(prev: u32, next: u32) -> u32

pub struct coag.cov.Novelty { pub edges: u64, pub histogram: [u64; 9], pub milestones: Vec<u64> }
pub trait coag.cov.Probe { fn snapshot(mut self, out: mut EdgeMap) }
pub struct coag.cov.EdgeMap { priv run: Vec<u8>, priv bits: Vec<u8>, ... }  // 2 × 64 KiB, reused
pub struct coag.cov.VmProbe { .. }          // mirrors interpreter EdgeCoverage semantics
pub struct coag.cov.NativeProbe {}          // deferred: contributes no novelty
pub fn EdgeMap.new() -> EdgeMap
pub fn EdgeMap.begin(mut m: EdgeMap), .touch(...), .touch_edge(prev, next), .add(at, count),
       .discard(mut m: EdgeMap), .finish(mut m: EdgeMap) -> Novelty,
       .novel_slots(m) -> [u32], .covered(m) -> u64
pub fn coag.cov.native_available() -> bool   // false until the upstream pass lands
```

Differential plumbing lives beside it in `cov/diff.blood` (ADR-009): `EngineTuple.available()`
(`vm/draws`, `vm/seed`), `EngineTuple.deferred()` (`native`, `wasm`), `engine_mode`, `wasm_available()`
(false), `DiffTarget`, `replay_corpus`, `DiffRun`, and `ledger_entry` (a `schema_version: 1` line plus
`engines`).

Parity contract (ADR-002):

- `bucket` and `slot` are tested against `compiler/eval/coverage.blood` with golden vectors — 16 bucket and
  11 slot vectors in `cov/fixtures/golden.txt`; change upstream means change the golden in one commit
  (gate G4).
- Parity between engines is defined on observable quantities over the same recorded corpus: (1) newly
  covered edge count, (2) the bucket histogram over the nine classes, (3) the semantic milestone set
  (`coverage_site_id(func, bb)` = `function << 32 | block`). Raw slot ids are compared only within the same
  engine/build.
- `coag.cov.VmProbe` mirrors the interpreter's `EdgeCoverage` semantics in-library (`EdgeCoverage` is not a
  reachable dependency) and is pinned to the golden vectors rather than holding a live handle. The native
  pass is **deferred** (`native_available() == false`, `NativeProbe` yields no novelty); the 10× native
  throughput ratio is unmeasured. **Never** fake native coverage from a source walk; the compiler owns it.

The upstream PR proposal lives in `docs/upstream/0001-native-edge-map.md` (proposal, not a merged PR).

Semantic signal: `coag.fit` accepts a `Novelty.milestones` list (ADR-003), and a target may feed
`ReachTracker.watermark` / `maximize` / `minimize` deltas across `Gen.sometimes` buckets through it.
The shipped campaign currently populates only the edge half (`EdgeMap.finish` returns empty
`milestones`); wiring `ReachTracker` into the campaign is deferred. `std.sim.SimHost` is likewise
target-owned and not instantiated by `coag.campaign`.

### 6.5 `coag.fit` — power schedules and hybrid fitness

```blood
pub struct coag.fit.Schedule { pub mode: Mode = .Fast, pub explore_ratio: f64 = 0.7,
                               pub decay: f64 = 0.05, pub max_energy: u32 = 64,
                               pub edges: f64 = 1.0, pub semantic: f64 = 2.0 }
pub enum coag.fit.Mode { Explore, Exploit, Fast, Rare }              // round-robin, max-energy, AFLFast, rarest-bucket
pub struct coag.fit.Pick { pub parent: Option{coag.corpus.Id}, pub mutations: u32, pub energy: u32 }
pub struct coag.fit.Mutation { pub draws: Vec<u64>, pub swept: bool }
pub struct coag.fit.Fit { .. }
pub fn coag.fit.Fit.new(seed: u64) -> Fit
pub fn coag.fit.next(mut Fit, Schedule, corp: view Store) -> Pick
pub fn coag.fit.record(mut Fit, Pick, Novelty)                       // updates hit counts + EWMA
pub fn coag.fit.score(s: Schedule, novelty: Novelty) -> f64
pub fn coag.fit.energy(s: Schedule, hits: u64, raw_score: f64) -> u32
pub fn coag.fit.semantic_delta(novelty: Novelty) -> f64
pub fn coag.fit.mutate(...) -> Mutation
pub struct coag.fit.MutationPlan { pub swept: bool, pub len: u64, pub at: u64, pub value: u64 }
pub fn coag.fit.mutate_plan(base: [u64], widths: [u64], has_tape: bool, state: u64, slot: u64, sweep: u64, other: [u64]) -> MutationPlan
pub fn coag.fit.width_mask(widths: [u64], idx: u64) -> u64

score(r) = s.edges * |novelty edges(r)| + s.semantic * Σ_s Δ_s     // Δ_s ∈ {0,1} (ADR-003)
energy(p) = clamp(1 + floor(score), 1, max_energy) / (1 + hits(p)) ^ (mode == .Fast ? 1 + decay * hits(p) : 1)
```

- **Novelty** is the pair `(edge slots whose bucket class rose, semantic buckets that rose)`. Each risen
  semantic milestone contributes a normalised delta of `1.0` (`semantic_delta` returns
  `milestones.len()`); the per-bucket EWMA (`Fit.watermark`, α = 0.25) is diagnostic and does not steer
  selection in v1 (ADR-003).
- Selection: `.Explore` round-robins the sorted corpus; `.Exploit` and `.Fast` draw uniform with
  probability `explore_ratio`, else take the max-energy record; `.Rare` replaces the uniform arm with the
  rarest edge slot. Ties keep the earliest id in sorted order. The draw comes from
  `std.rand.seeded(campaign_seed)` held in `Fit.new`: selection is reproducible, and therefore so is the
  schedule order.
- Mutation operators are the VM runner's (`sweep`, bit-flip, byte-havoc, arith ±1..16, splice, trim, extend),
  applied to the draw sequence and width-masked to the tape's used width. They are lifted, not rewritten.
- The fast tape path (R53) builds a per-round arena of parent draws once, computes a `MutationPlan`
  without copying the parent draws, and sets a read-time override through
  `coag.tape.Tape.replay_arena` + `coag.tape.Tape.replay_mutated` per execution (the round arena
  is swapped in through `coag.tape.Tape.replay_arena_swap` so the previous arena buffer is reused
  as the next round's, R72); the draw stream and
  `used_draws` equal the copy-then-mutate replay. R54 gives each multi-worker slice its own immutable
  arena of the round's parent records (built once per slice, never shared between workers) and the
  same `MutationPlan` + read-time override per trial. R66 removes the per-exec `used_draws` copy
  from that path: each slice appends the consumed draws to its own `TrialSlice.used` arena via
  `coag.tape.Tape.used_append`, the trial result keeps `(used_lo, used_len)` offsets, and the
  coordinator lifts the slice only for a record or a failure case. R67 replaces the per-trial
  `Option<Failure>` payload with a `fail_at` index into a per-slice failure table (rare failures
  are appended once), has `slice_trial_fast`/`slice_trial_std` append the trial's edges, draws,
  result and failure directly to the slice, and reads the arena through a `tape_get` that tests the
  arena bound before the override slot with wrapping index arithmetic.
- Gate G5: on a fixed budget and seed, `.Fast` covers strictly more buckets than `.Explore` round-robin on
  the two reference targets, measured by the ledger (not by assertion).

### 6.6 `coag.gram` — grammar-driven generation on a tape

```blood
pub struct coag.gram.Grammar { priv ... }  // compiled EBNF subset; own reader (ADR-005)
pub fn coag.gram.Grammar.parse(src: str) -> Grammar fails { Error }
pub fn coag.gram.dir(g: Grammar, mut t: std.Tape, max_depth: u32) -> Vec<u8>     // pure tape
pub fn coag.gram.dir_str(g: Grammar, mut t: std.Tape, max_depth: u32) -> str
```

- `coag.gram` does not depend on `pkg/grammar` (ADR-005): upstream's EBNF compiler exposes no public node
  types and is a constrained-decoding matcher, not a tape-driven generator. coag carries a small pure-Blood
  reader for the documented subset (`Alternatives | sequence | repetition * + ? | groups | literal strings |
  char classes`, first production is the start rule; `gram/README.md`). Anything outside it is rejected with
  `coag.gram.Error.Syntax`, never silently approximated. No parser generator, no regex engine.
- Each alternative choice is a `t.pick(n)`; each repetition count a `t.pick`; each terminal/char-class run a
  length from `t.uint_span(1, cap)`; every repeat iteration is a `Tape.mark` span, so deleting an iteration
  shrinks in one probe.
- The output is a byte string fed to the target (a parser, decoder, or validator). The target's verdict is
  unrelated to coag — `coag.gram` only guarantees the string is in the language.

### 6.7 `coag.report` — ledger, SARIF, frame, ratchet

```blood
pub const coag.report.SCHEMA_VERSION: u32 = 1
pub const coag.report.FRAME_WIDTH: u64 = 78
pub const coag.report.FRAME_ROWS: u64 = 16
pub struct coag.report.Entry { pub schema_version: u32, pub campaign: str, pub run: str,
    pub execs: u64, pub exec_per_s: u64, pub edges: u64, pub edge_buckets: u64,
    pub milestones: u64, pub corpus: CorpusStat, pub fitness: FitnessStat,
    pub verdict: str, pub failures: Vec<Failure> }
pub enum coag.report.Verdict { Pass, Regress { field: str, baseline: u64, current: u64 } }
pub fn coag.report.append(path: str, Entry) needs { std.sys.Fs } fails { std.sys.IoError }
pub fn coag.report.sarif(Entry) -> str                                 // SARIF 2.1.0, one rule per FailureKind
pub fn coag.report.compare(baseline: Entry, current: Entry) -> Verdict
pub fn coag.report.ratchet(baseline: str, current: str) -> Verdict
    needs { std.sys.Fs } fails { std.sys.IoError, std.Malformed, std.json.Bad, Error }
pub fn coag.report.ratchet_at(baseline: str, baseline_line: u64, current: str, current_line: u64)
    -> Verdict needs { std.sys.Fs } fails { ... }
pub fn coag.report.render(Entry) -> Frame                              // 16-row plain-text frame
pub fn coag.report.Frame.text(Frame) -> str
```

One append-only ledger per campaign per CI run (ADR-006): `ratchet` grades the last non-empty line of
each file (or the explicit line indexes of `ratchet_at`) and compares `(edges, edge_buckets, milestones)`
lexicographically; a drop returns `Verdict.Regress`, whose `exit_code` is `1`. `sarif` and `render` take
an `Entry` (no second run model). `render` emits a deterministic 16-row plain-text frame
(`report/fixtures/frame_golden.txt`); the `pkg/tui` binding is **deferred** because `tui` is not in the
installed package store. `coag.report` depends only on `std`.

---

## 7. Performance and allocation contract

Upstream's own numbers are the bar. Constraints below are testable and gate-enforced.

| Rule | Where | Gate |
|---|---|---|
| `@budget(max_heap_allocs: 0)` on hot-path helpers (edge map ops, corpus `encode_into` into a caller buffer, `fit.score`, `slot`, driver loop) | private test wrappers, upstream idiom | M3 |
| `EdgeMap` is 2 × 64 KiB, allocated once per `EdgeMap.new`, cleared by touched-list (VM `discard_run` pattern) | `coag.cov` | G4 |
| Coordinator folds worker outcomes in trial-index order; only owned results cross the worker boundary; no shared mutable state except the `CancelSource` | `coag.campaign` | G2/G9 |
| `@derive(std.SoA)` per-edge tables and `std.simd.u8x32` edge comparisons | — | **deferred** (not shipped) |
| No `global` mutable state; per-run arrays are allocated once | `coag.campaign` | review |
| Workers default = `BLOOD_JOBS` (fallback `Tasks.width()`), no arbitrary cap | `coag.campaign` | G2 |

Scale target (G2/G4): ≥ 10× the VM `--fuzz` per-core throughput is **unmeasured** while the native coverage
pass is deferred; the 8-worker scaling gate is G2. Measured, not asserted.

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

- Every package has one flat `Error` enum (`coag.corpus.Error`, `coag.campaign.Error`,
  `coag.sched.Error`, `coag.report.Error`, `coag.gram.Error`, …) with condition-named variants (e.g.
  `Corrupt`, `NotFound`, `Closed`, `Io`, `Full`, `Store`, `Ledger`, `InvalidOptions`, `Malformed`,
  `Overflow`, `Drift`, `Empty`, `Missing`, `Syntax`, `Duplicate`, `UnknownRule`, `Unproductive`). No
  `panic`, no `unwrap` in library paths.
- I/O lives at the CLI edge; library packages take `needs { std.sys.Fs }` only where they must (`Store`,
  `Store.put`, `report.append`, `append_regress`) and offer `provide { std.sys.MemFs }` tests.
- **Trap handling is deferred** (ADR-007): pure Blood has no trap-catching construct, so a target that
  traps terminates the process (non-zero exit) on the native lane and on the VM lane; it is never turned
  into a silent pass. When upstream exposes a guarded catch, `coag.campaign` maps it to `Proof.Violated`
  with `FailureKind.Custom("trap")`.
- Cancel is cooperative and observable (`CancelToken`); an in-flight iteration finishes or aborts, its
  result is discarded, the join happens before `run` returns.

---

## 10. Upstream work coag depends on (the only compiler change)

One PR to `anomalyco/blood` (R4): an LLVM pass emitting `__coag_edge(prev: u32, cur: u32)` at basic-block
boundaries, writing a caller-provided 64 KiB byte array — the same layout `EdgeCoverage` uses. Preconditions
for the PR: `docs/upstream/0001-native-edge-map.md` accepted in review terms (no new CLI flag; the map is
opt-in through an existing hook), a benchmark showing the cost ≤ 5% on the repo's own bench set, and golden
parity vectors between `bucket`/`slot` and the compiler owner.

Status: **deferred** — the proposal exists (`docs/upstream/0001-native-edge-map.md`), no PR is open, and
`coag.cov.native_available()` is `false`. `coag.cov` is VM-only (`VmProbe` mirrors the map semantics);
coag's own repository never patches the toolchain; the PR is the seam.

---

## 11. Open questions (each resolved by an ADR)

1. **Corpus growth policy** — resolved by ADR-001: the store is a cache, the committed fixture set is
   small, and growth is bounded by `max_entries` (`Error.Full`).
2. **Cross-engine slot parity** — resolved by ADR-002: three observable quantities (newly covered count,
   bucket histogram, semantic milestone set); raw slot ids are per-engine.
3. **Semantic fitness units** — resolved by ADR-003: each risen milestone contributes 1.0; the per-bucket
   EWMA (α = 0.25) is diagnostic in v1 and does not steer `score`.
4. **Model checker invocation** — resolved by ADR-004: `coag.sched` builds `HistCall` histories via
   `begin`/`end`/`history`; the oracle decides guilt.
5. **`pkg/grammar` reuse** — resolved by ADR-005: no dependency; a small EBNF reader ships in `coag.gram`.
6. **Ledger retention** — resolved by ADR-006: one append-only file per campaign per CI run; ratchet
   grades the last non-empty line (or an explicit line index).
7. **Campaign target surface and trap handling** — resolved by ADR-007 and ADR-008: a static-dispatch
   `Target` trait; trap catching deferred.
8. **Differential engine tuple** — resolved by ADR-009: `engines` on differential ledger lines;
   `vm/draws` and `vm/seed` live, `native` and `wasm` deferred.
9. **DPOR entry point** — resolved by ADR-010: offline `coag.sched.explore` with `.Dpor`.
10. **Campaign integration** — resolved by ADR-011: deterministic coordinator rounds, global trial index,
    `Options.fitness` and `Options.ledger`, `Run.ledger`.

Also deferred and recorded as known gaps: the native edge-map pass, WASM execution, native trap catching,
the `pkg/tui` frame binding, and `@derive(std.SoA)`/SIMD edge tables.

---

## 12. Gate index

Gates, owners and thresholds live in [ROADMAP.md](ROADMAP.md); this section only fixes the convention:
gate `<n>` is a test whose title starts with `gate G<n>` in `gates/`, runnable with
`blood test -k "gate G<n>"`, and its evidence file is `evidence/G<n>.md` (command, date, raw output tail,
ledger excerpt). A status flip in ROADMAP.md without its evidence file is not a pass. Gate G17
(`gates/g17.blood`) checks this document's externally visible invariants (ABI constants, bucket
boundaries, named option fields, engine availability tuple).
