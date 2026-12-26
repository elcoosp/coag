# coag

coag is the **campaign engine** for Blood's property-based testing and fuzzing stack. Blood already
ships the substrate — `std.Tape` records and replays every choice as a `bt1_` token, `ShrinkCursor`
shrinks a failing tape, the VM keeps a 64 KiB edge map, `pkg/verify` supplies `Proof<A>`,
`FailureId`, reachability watermarks and `Spec.linearizable`, and `std.sim.SimHost` simulates the
world from one tape — but `blood test --fuzz` runs one campaign in one process, in memory, VM-only.
coag adds the missing half: a persistent content-addressed minimised corpus, parallel deterministic
campaigns with serial replay of every witness, schedule exploration (PCT then DPOR) on the same
tape as the data, coverage-guided hybrid fitness, tape-driven grammar generation, and a campaign
ledger with SARIF and a CI ratchet. It drives Blood's tape, shrinker, PRNG, edge map, verdict and
model checker; it never reimplements them.

## Toolchain

Toolchain pin: **Blood 0.0.23**.

```sh
export PATH="$HOME/.blood/bin:$PATH"
blood --version          # must print 0.0.23
```

If it prints an older default, select the pin once: `blood toolchain default 0.0.23`.

## Running the gates and tests

```sh
blood load .                                 # once per store
blood test -k 'gate G'                       # every gate G0..G17 (44 tests)
blood test -k 'quickstart' --show-output     # the runnable example below
blood test -k 'coag.corpus.tests'            # one lane's tests; same for coag.campaign.tests, ...
blood test campaign/campaign_tests.blood     # or point at a test file
blood check && blood lint
```

A gate is green when its command prints `ok ... failed=0`; each gate's measured numbers live in
[`evidence/G<n>.md`](evidence/). `blood test -k` exits `2` on zero matches — that is not a pass.

## Modules

- **`coag.corpus`** — persistent COG1 corpus store (append-only CRC-checked frame log, fail-closed open),
  content ids as BLAKE3 of the record body, deterministic greedy `Store.minimise` set-cover,
  failure dedup by `(FailureId, top-8 edge sig)` and `regress:` lines built from `std.tape.replay_token`.
- **`coag.campaign`** — parallel campaign driver: `coag.campaign.run<T: Target>(Options) -> Run`,
  deterministic per-worker seeds, cooperative cancel, coordinator-only corpus writer, strict serial
  replay of every witness before it is recorded, and the ledger entry.
- **`coag.sched`** — PCT schedule exploration (and offline DPOR via `coag.sched.explore`) over
  deterministic fibers with owned `Cell`/`Chan`/`Lock` primitives; schedule draws and data draws
  come from one tape, so the schedule is part of the `bt1_` witness.
- **`coag.cov`** — edge-map client with the VM's 64 KiB ABI (`bucket`, `slot`, `EdgeMap`,
  `VmProbe`), plus the engine-availability tuple and the differential replay in `cov/diff.blood`.
- **`coag.fit`** — power schedules (`.Explore`, `.Exploit`, `.Fast`, `.Rare`), hybrid edge +
  semantic watermark fitness, mutation operators lifted from the VM runner with width-masking,
  reproducible selection from the campaign seed.
- **`coag.gram`** — tape-driven EBNF derivation (`Grammar.parse`, `dir`, `dir_str`) with one
  `Tape.mark` span per repeat iteration, so a derivation shrinks by one span deletion. See
  [`gram/README.md`](gram/README.md) for the accepted subset.
- **`coag.report`** — campaign ledger line (JSONL, `schema_version: 1`), SARIF 2.1.0, 16-row text
  frame, and the CI ratchet (`coag.report.ratchet` / `compare`, exit code 0 or 1).
- **`coag.cli`** — the `coag` binary (`run`, `replay`, `corpus cmin`, `ratchet`), with testable
  handlers in `coag.cli.api`.

## Quickstart

The checked-in example is [`examples/quickstart.blood`](examples/quickstart.blood): it runs the
built-in campaign example against a real corpus and ledger, then schedules two fibers on one tape
and replays the witness strictly. From the repository root:

```sh
blood load .
blood test -k 'quickstart' --show-output
```

Real output on this tree (Blood 0.0.23):

```text
query-v2 test scope=workspace
coag.examples.quickstart: run the built-in campaign example and read its ledger line and corpus (depth 0, Direct) native
  pass cases=1
examples/quickstart.blood:32: campaign=coag-example seed=0xC0A90013 execs=512 edges=23 edge_buckets=1 failures=93 verdict=Violated
examples/quickstart.blood:44: corpus entries=32 minimised=16 covered_slots=23 headroom=0.5

coag.examples.quickstart: schedule two fibers on one tape and replay the witness strictly (depth 0, Direct) native
  pass cases=1
examples/quickstart.blood:72: sched calls=2 frames=10 steps=10 complete=false token=bt1_10_coag.sche
examples/quickstart.blood:83: sched replay exact=true

ok listed=0 picked=2 executed=2 passed=2 failed=0 skipped=0 refused=0
```

The campaign call behind the first block (`coag.campaign.run_campaign_example` is the merged
library-level example, `coag.campaign.run<ExampleTarget>` with one worker, a `.Fast` schedule, a
4096-entry corpus and a ledger line):

```blood
let run: coag.campaign.Run = coag.campaign.run_campaign_example(
    0xC0A9_0013u64,
    512u64,
    ".coag/quickstart/corpus",
    ".coag/quickstart/ledger.jsonl",
)?
```

It writes the COG1 corpus under `.coag/quickstart/corpus/` and appends one JSON line per run to
`.coag/quickstart/ledger.jsonl`; reopen the store with `coag.corpus.Store.open(coag.corpus.Options
{ dir, max_entries })`, read it with `coag.corpus.Store.len` / `.ids` / `.get` /
`.minimise(store, coag.corpus.Slots { slots: [] })`, and render the ledger entry with
`coag.report.render(entry)` or `coag.report.sarif(entry)`. The second block uses
`coag.sched.run_report(tape, coag.sched.Plan { threads: 2, steps: 24, depth: 3, mode: .Pct }, body)`,
`coag.sched.Cell.new` / `Cell.get` / `Cell.set`, and `coag.sched.replay(plan, report.token, body)`.

## Determinism contract

1. **The tape is the only nondeterminism.** Wall clock, hash-map order, addresses, worker count and
   thread interleaving never influence a target's choices or the verdict. Campaign seed `S` gives
   worker `w` `splitmix_word(S, w + 1)` and iteration `i` `splitmix_word(worker_seed, i + 1)`.
2. **Witnesses replay serially.** Every recorded failure is replayed alone on
   `std.Tape.replaying_strict` and must reproduce the same `FailureId` before it is recorded; a
   witness that only fails under a schedule carries that schedule in the tape.
3. **`bt1_` tokens come only from `std.tape.replay_token`**, never formatted by hand.
4. **Ids are content ids.** A record is addressed by BLAKE3 of its body and every scan/tie-break
   sorts by content id. Ledger `run` (wall clock) and `exec_per_s` are informational and excluded
   from determinism comparisons.

## Limitations

- **Native coverage is a proposal.** The LLVM edge-map pass is specified in
  [`docs/upstream/0001-native-edge-map.md`](docs/upstream/0001-native-edge-map.md); it is not
  merged. `coag.cov.native_available()` is `false`, `NativeProbe` yields no novelty, and the
  native-vs-VM throughput ratio (the 10× target) is unmeasured.
- **WASM is unavailable.** The host `wasm-ld` cannot link LLVM 23 bitcode and `blood test` exposes
  no WASM engine, so `coag.cov.wasm_available()` is `false`; gate G8 compares the two VM replay
  modes (`vm/draws` vs `vm/seed`) and records `native`/`wasm` as deferred, not as passing.
- **DPOR is scoped to owned primitives.** `coag.sched` observes only fibers forked through it and
  operations on `coag.sched.Cell` / `Chan` / `Lock`; races on raw std types are invisible. DPOR is
  the offline `coag.sched.explore` path (`Mode.Dpor`); `run`/`run_report` stay PCT.
- **`coag.cov.VmProbe`** mirrors the interpreter edge-map semantics in-library and is pinned by
  golden vectors (16 bucket, 11 slot) rather than holding a live `EdgeCoverage` handle.
- **The `coag` CLI is a thin shell.** `blood build` produces the `coag` binary (`cli/main.blood`);
  its subcommands drive the built-in example campaign, replay, corpus cmin and ratchet. Native trap
  catching is unimplemented (ADR-007): a trap aborts instead of becoming a finding.
- **`Ctx.worker` is the logical worker id (0)** by design; physical worker ids are not exposed, so
  worker count cannot change target choices.

## Status

Mirrors [`ROADMAP.md`](ROADMAP.md) (single source of truth; rows flip to `done` only after review
and merge). Every `done` row has its evidence file.

| Row | Lane | Gate | Status | Evidence |
|---|---|---|---|---|
| R0 | skeleton | G0 | done | [G0](evidence/G0.md) |
| R1 | corpus | G1 | done | [G1](evidence/G1.md) |
| R2 | campaign | G2 | done | [G2](evidence/G2.md) |
| R3 | sched (PCT) | G3 | done | [G3](evidence/G3.md) |
| R3b | sched (DPOR) | G3b | done | [G3b](evidence/G3b.md) |
| R4 | cov (native coverage) | G4 | done | [G4](evidence/G4.md) — proposal only, native absent |
| R5 | fit | G5 | done | [G5](evidence/G5.md) |
| R6 | gram | G6 | done | [G6](evidence/G6.md) |
| R7 | report | G7 | done | [G7](evidence/G7.md) |
| R8 | cov (differential) | G8 | done | [G8](evidence/G8.md) — WASM/native deferred |
| R9 | campaign (integration) | G9 | done | [G9](evidence/G9.md) |
| R10 | cli | G10 | done | [G10](evidence/G10.md) |
| R11 | meta-gates (M1–M5) | M1–M5 | done | [M11](evidence/M11.md) |
| R12 | campaign (G2 scaling stabilisation) | G12 | active | [G12](evidence/G12.md) |
| R13 | docs (this README) | G13 | done | [G13](evidence/G13.md) |
| R17 | docs (contract sync) | G17 | gated | [G17](evidence/G17.md) |

Architecture, contracts and ADRs: [`ARCHITECTURE.md`](ARCHITECTURE.md) and
[`docs/decisions/`](docs/decisions/). Agent rules: [`AGENTS.md`](AGENTS.md).
