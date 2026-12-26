<div align="center">
  <img src="https://cdn.jsdelivr.net/gh/elcoosp/coag@main/docs/logo.png" alt="coag logo" width="300"/>
  <p>
    <strong>A campaign engine for Blood's property-testing and fuzzing stack: persistent corpus, parallel coverage-guided runs, schedule-exploring witnesses that replay bit-for-bit.</strong><br/>
    Blood ships the deterministic choice tape, the shrinker, the 64 KiB edge map, <code>Proof&lt;A&gt;</code> verdicts and a Wing–Gong linearizability checker; <code>blood test --fuzz</code> drives them in one in-memory, VM-only campaign. coag runs them as persistent, parallel, schedule-exploring campaigns and records every failure as a <code>bt1_</code> token that shrinks and replays serially. Written in Blood, for people fuzzing Blood programs.
  </p>
  <p>
    <a href="https://github.com/anomalyco/blood"><img src="https://img.shields.io/badge/blood-%E2%89%A5%200.0.23-B3122E?style=flat-square" alt="Requires Blood 0.0.23 or later"/></a>
    <a href="ROADMAP.md"><img src="https://img.shields.io/badge/status-pre--1.0-6b7280?style=flat-square" alt="Status: pre-1.0"/></a>
    <a href="ARCHITECTURE.md"><img src="https://img.shields.io/badge/docs-architecture-6b7280?style=flat-square" alt="Architecture documentation"/></a>
    <a href="evidence"><img src="https://img.shields.io/badge/evidence-every%20gate%20measured-6b7280?style=flat-square" alt="Every gate has a measured evidence file"/></a>
    <a href="LICENSE-MIT"><img src="https://img.shields.io/badge/license-MIT%20OR%20Apache--2.0-6b7280?style=flat-square" alt="License: MIT OR Apache-2.0"/></a>
  </p>
  <p>
    <a href="#quickstart">Quickstart</a> •
    <a href="#features">Features</a> •
    <a href="#how-it-works">How it works</a> •
    <a href="#usage">Usage</a> •
    <a href="#status-and-limits">Status</a>
  </p>
</div>

![coag demo: run a 256-execution campaign on 2 workers, minimise its corpus, replay a failure token](https://cdn.jsdelivr.net/gh/elcoosp/coag@main/docs/demo.gif)

## Quickstart

Requires Blood 0.0.23 or later on macOS 15+ arm64 or Linux x86-64-v3, plus git.

```bash
curl -fsSLO https://raw.githubusercontent.com/anomalyco/blood/HEAD/tools/install/install.sh
sh install.sh
export PATH="$HOME/.blood/bin:$PATH"
git clone https://github.com/elcoosp/coag && cd coag
blood load .
blood test -k 'gate G0'
```

```text
ok: load
ok listed=0 picked=4 executed=4 passed=4 failed=0 skipped=0 refused=0
```

Run every gate of the project, then the runnable example:

```bash
blood test -k 'gate G'                       # 59 gate tests across G0..G23 and M1..M5
blood test -k 'quickstart' --show-output     # the campaign + scheduler example
```

```text
ok listed=0 picked=2 executed=2 passed=2 failed=0 skipped=0 refused=0
examples/quickstart.blood:32: campaign=coag-example seed=0xC0A90013 execs=512 edges=23 edge_buckets=1 failures=152 verdict=Violated
examples/quickstart.blood:44: corpus entries=38 minimised=16 covered_slots=23 headroom=0.5789473684210527
examples/quickstart.blood:72: sched calls=2 frames=10 steps=10 complete=false token=bt1_10_coag.sche
```

> [!NOTE]
> `blood test -k` exits `2` on zero matches — that is not a pass. Each gate's numbers live in [`evidence/`](evidence/).

## Features

- **Persistent, minimised corpus.** COG1 records are content-addressed by BLAKE3 and stored in an append-only CRC-checked log; greedy `Store.minimise` kept **122 of 600** entries at equal coverage — 80% smaller ([evidence/G1.md](evidence/G1.md)).
- **Parallel campaigns, deterministic witnesses.** Workers get SplitMix64-derived seeds, the coordinator is the only corpus writer, and every failure is strict-replayed serially first: **1203/1203** replays reproduced the same `FailureId` ([evidence/G2.md](evidence/G2.md)). exec/s scaled from 70,043 at 1 worker to 326,336 at 8 on a CPU-bound target — 466% ([evidence/G12.md](evidence/G12.md)).
- **Schedule exploration on the same tape.** PCT (then DPOR over owned `Cell`/`Chan`/`Lock` primitives) draws priorities and data from one tape, so the schedule is part of the `bt1_` witness: the KV lost-update race was found in 80 steps, oracle-confirmed by `Spec.linearizable`, and shrunk to 12 frames ([evidence/G3.md](evidence/G3.md)); DPOR explored 16 complete interleavings where PCT needed 64 ([evidence/G3b.md](evidence/G3b.md)).
- **Hybrid fitness with power schedules.** Energy comes from edge-bucket novelty plus reachability watermark deltas; `.Fast` covered 109 bucket classes against 106 for round-robin `.Explore` ([evidence/G5.md](evidence/G5.md)).
- **Grammar campaigns.** EBNF derivations are drawn from the tape (one span per repetition, so deleting a repetition is one shrink probe); a seeded parser bug shrank from 715 bytes to 2 ([evidence/G16.md](evidence/G16.md)).
- **Simulated host per trial.** An optional `Target.sim_host()` hook routes the trial tape through `std.sim.SimHost`, so clock, fs faults, net and random vary with the seed and replay exactly ([evidence/G14.md](evidence/G14.md)).
- **Ledger, SARIF and a CI ratchet.** Every campaign emits a `schema_version: 1` JSONL row; `ratchet` exits non-zero on any bucket-class, edge-count or milestone drop ([evidence/G7.md](evidence/G7.md)).

## How it works

One campaign iteration is one tape. `coag.fit` picks a parent from the corpus and the energy for it, the worker runs the target on a fresh tape derived from the campaign seed, and the coordinator folds the result into one `EdgeMap`, one `Fit` and the single `corpus.Store` writer. Failures are strict-replayed, shrunk with `std.tape.ShrinkCursor` and returned as `bt1_` tokens.

```mermaid
flowchart TB
  CLI["coag (facade + CLI)"] --> CAMP["coag.campaign"]
  CAMP --> CORP["coag.corpus"]
  CAMP --> FIT["coag.fit"]
  CAMP --> COV["coag.cov"]
  CAMP --> SCHED["coag.sched"]
  CAMP --> GRAM["coag.gram"]
  CAMP --> REP["coag.report"]
  FIT --> CORP
  FIT --> COV
  CORP --> TAPE["std.Tape · bt1_ · ShrinkCursor"]
  SCHED --> TASKS["std.tasks · CancelToken · fibers"]
  CAMP --> VERIFY["pkg/verify · Proof · FailureId · ReachTracker"]
  CAMP --> SIM["std.sim.SimHost"]
  REP --> LEDGER[("ledger/*.jsonl")]
```

The full contract, wire formats and module surfaces are in [ARCHITECTURE.md](ARCHITECTURE.md); the design decisions behind each amendment are in [docs/decisions/](docs/decisions/).

## Usage

### Run the shipped example

```bash
blood build coag.cli.main -o coag
./coag run --seed 3232301066 --execs 256 --workers 2 --ledger ledger.jsonl
```

```text
verdict=Violated
execs=256 exec_per_s=475026
edges=24 edge_buckets=1 milestones=0
corpus.entries=13 corpus.minimised=12 corpus.bytes=1056
failures=21
token=bt1_12_coag-example_7204577530465901098_365985663_1439981972
```

### Library

A target is a type implementing `coag.campaign.Target`; `coag.campaign.run<T>(options)` drives it and returns a `Proof` plus the ledger row:

```blood
@derive(Copy)
struct Split {}

impl coag.campaign.Target for Split {
    fn name() -> str { "split" }
    fn run(mut tape: std.Tape, mut ctx: coag.campaign.Ctx) -> coag.campaign.Coverage {
        let n: u64 = tape.uint_span(0u64, 63u64)
        if n == 63u64 {
            let id: verify.FailureId = verify.FailureId.in_suite("demo", "split", verify.FailureKind.Custom("edge"))
            return coag.campaign.Coverage.fail(id, "n = 63")
        }
        coag.campaign.Coverage.pass()
    }
}
```

Then run it:

```blood
let run: coag.campaign.Run = coag.campaign.run<Split>(coag.campaign.Options {
    name: "split",
    seed: 42u64,
    workers: 4u64,
    max_execs: 4096u64,
    ledger: "ledger/split.jsonl",
})?
```

Working end-to-end code (campaign, corpus, scheduler and ledger) is in [examples/quickstart.blood](examples/quickstart.blood); four more runnable examples live in [`examples/`](examples/); the snippet above is asserted by [examples/readme_split.blood](examples/readme_split.blood).

### CLI

| Command | What it does |
| --- | --- |
| `run` | Run the built-in example campaign and print its ledger summary (`--seed`, `--execs`, `--workers`, `--ledger`) |
| `replay <token>` | Strict-replay one `bt1_` token against the example target |
| `corpus cmin --dir DIR` | Minimise a corpus directory and report before/after counts and bytes |
| `ratchet --baseline A --current B` | Compare the last ledger line of two ledgers; exit 1 on a coverage drop |

### Gate the CI

```bash
blood test -k 'gate G'      # gates, then
./coag ratchet --baseline ledger/main.jsonl --current ledger/branch.jsonl
```

## Determinism contract

- The tape is the only nondeterminism: no wall clock, no unseeded `Random`, no hash-map order, no worker count inside a target's choices.
- A campaign is a function of its seed; re-sharding across 1–8 workers yields the same failure set (meta-gate M2).
- Every recorded witness is replayed alone on a fresh tape and must reproduce the same `FailureId` before it is stored or promoted.
- Every `bt1_` token comes from `std.tape.replay_token`; content ids are BLAKE3 of the record body, with no timestamps or counters.

## Status and limits

> [!IMPORTANT]
> Pre-1.0 and moving fast. Tested on macOS 15+ arm64 with Blood 0.0.23; the workspace pins that toolchain. Interfaces may change without notice before 1.0.

Known limits, measured or scoped:

- Native coverage guidance exists as a proposal — [docs/upstream/0001-native-edge-map.md](docs/upstream/0001-native-edge-map.md) — not a merged compiler change; `coag.cov.native_available()` is `false` and campaigns are VM-only.
- WASM execution is unavailable with the current toolchain linker (`wasm-ld` version mismatch); the engine tuple names `wasm` and `native` as deferred.
- DPOR observes only coag's owned primitives (`Cell`, `Chan`, `Lock`), not arbitrary std types.
- The G2 wall-clock scaling gate skips with a diagnostic on a heavily loaded host instead of failing; the threshold (3.5× from 1 to 8 workers) was never lowered.
- `pkg/tui` is not wired: the report frame is plain text.
- Native trap catching is a documented gap ([ADR-007](docs/decisions/ADR-007-campaign-driver-and-traps.md)).

## Learn more

- [ARCHITECTURE.md](ARCHITECTURE.md) — thesis, wire formats, module contracts, deferred work.
- [ROADMAP.md](ROADMAP.md) — every row, its gate and its measured threshold.
- [evidence/](evidence/) — the raw output and numbers behind each gate.
- [docs/decisions/](docs/decisions/) — ADRs, with an index in [docs/decisions/README.md](docs/decisions/README.md).
- [examples/](examples/) — runnable campaigns: quickstart, race, grammar, simulated host, scripted ledger flow.
