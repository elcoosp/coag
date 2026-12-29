# Benchmarks — coag vs `blood test --fuzz`

Date: 2026-12-28 · Code commit: `c8227af1209ea85b61678b26a764bc4529bd8c7a` · Toolchain: `blood 0.0.25 (store vintage #e480e909)`

Host: Mac mini, **Apple M4**, **10 logical CPUs** (`sysctl -n machdep.cpu.brand_string` / `hw.ncpu`), macOS arm64.
The machine is shared and was loaded: 1-minute load average **24.02** at the coag run and **22.86** at the
`--fuzz` run (earlier in the same session the load was 50–60 and every number was 2–4× lower; see
[evidence/G30.md](../evidence/G30.md)). Treat these as a snapshot, not a stable rank: the host gave
±2.5× run-to-run spread.

## What is compared

One target, expressed twice, on the same work: draw a 1..=4 digit decimal number whose leading digit is
non-zero from the tape, then check the reference JSON-number rule (`coag.examples.demo_json_number_ok`).
The property always holds, so neither harness stops early on a failure.

- **coag side** — `coag.cli.api.BenchTarget` (`cli/api/bench.blood`), run through `coag.cli.api.bench` /
  `coag.campaign.run`. Measured in the native-compiled `gate G30` test with `std.sys.MemFs`; best of 5
  runs per cell (the least load-sensitive summary on a shared host), 2000 execs per cell except the
  256-exec cell. `corpus=on` uses `max_entries: 256`; `corpus=off` uses `max_entries: 0` (every put is
  rejected as full, the only supported way to run without storing records).
- **fuzz side** — `coag.cli.api.bench fuzz json-number property`, a `(seed: u64, mut tape: std.Tape)`
  property test in `cli/api/bench.blood`, driven by `blood test --fuzz 2s`. `ran` is the printed candidate
  count (`search_seconds: 2`), `edges=28` is the VM's real basic-block coverage, `corpus=1`.

Both today collect edge coverage through the VM edge-map design (`coag.cov.native_available()` is `false`;
the native coverage pass is a proposal, `docs/upstream/0001-native-edge-map.md`). **One real confound:**
`blood test --fuzz` executes the property in the VM interpreter (it refuses native, `--engine vm`), while
the coag harness runs as native-compiled test code. That flatters coag; the tie below is therefore a
loss on a strictly like-for-like VM basis.

## Results

<!-- G30:TABLE:START -->
| row | workers | corpus | execs | elapsed | exec/s |
|---|---|---|---|---|---|
| coag-1w-corpus | 1 | on | 2000 | 143.4 ms | 13,948 |
| coag-8w-corpus | 8 | on | 2000 | 105.2 ms | 19,003 |
| coag-1w-bare | 1 | off | 2000 | 3.38 ms | 591,621 |
| coag-8w-bare | 8 | off | 2000 | 2.77 ms | 720,753 |
| coag-1w-256 | 1 | on | 256 | 1.95 ms | 131,565 |
| blood test --fuzz 2s (median of 5) | 1 | built-in | 28,228 / 2 s | 2.38–4.78 s wall | 14,114 |
| blood test --fuzz 256 | 1 | built-in | 256 | 0.57 s wall | 449 |
| blood test --fuzz 50 | 1 | built-in | 50 | 0.48 s wall | 104 |
| blood test --list (startup baseline) | – | – | 0 | 0.10 s wall | – |
<!-- G30:TABLE:END -->

`blood test --fuzz 2s` ran 16,562 / 28,228 / 31,978 / 58,235 / 22,498 candidates in its five runs
(8,281–29,118 exec/s; median 14,114). Each stopped at `search_seconds: 2` with `edges=28`, `corpus=1`.
The wall times above include process start plus the 2 s search window; `--list` shows the startup baseline
was 0.10 s on a warm cache in this session.

## Where coag loses

- **Corpus on costs 42× throughput.** 13,948 exec/s with the corpus on vs 591,621 exec/s with it off
  (`max_entries: 0`), at 1 worker. The persistent-record path (COG1 encode + BLAKE3 id + store put) is
  the dominant cost of a small target.
- **Parallel scaling is weak once the corpus is on.** 8 workers gave only 1.36× over 1 worker
  (13,948 → 19,003 exec/s) on a 10-CPU host at load ~24. A second run of the same harness at load ~54
  measured 8 workers *slower* than 1 (4,075 → 2,049 exec/s, 0.50×). The single-writer corpus and the
  host contention eat the worker gain; the G2 CPU-only scaling gate's 3.5× is not reproduced here.
- **No automatic basic-block coverage.** `blood test --fuzz` gets 28 real VM edges for free; coag reports
  61 edges, but they are slots the target itself declared (`BenchTarget` builds them from the drawn
  length and digits). A target that does not instrument its own branches gives coag's fitness nothing to
  steer on. Until the native coverage pass lands, coag's guidance is only as good as the target's
  hand-written edge list.
- **VM-to-VM it loses outright.** The coag side is native-compiled and the fuzz side is interpreted; even
  so the single-worker corpus-on rates tie (13,948 vs 14,114 exec/s). Strip coag's native advantage and
  the built-in VM fuzzer wins on raw target throughput. Without the corpus, coag's native loop is 42×
  faster (591,621 exec/s) — that is the driver plus a compiled target, not the campaign's stored state.
- **No standalone CLI entry point for the benchmark.** The fuzz numbers are whole-process wall clock
  (`blood test --fuzz`); the coag cells are in-process `run` timings inside a compiled test. The
  256-exec "tiny budget" did *not* show a coag loss here (1.95 ms in-process); it is simply not
  apples-to-apples with `blood test --fuzz 256` (0.57 s wall, mostly startup).

## What coag adds, and what it costs

| feature | cost in this benchmark |
|---|---|
| persistent corpus (COG1 records, content ids, store puts) | 42× slower than corpus off at 1 worker |
| parallel workers | 1.36× at 8 workers with corpus on; 0.50× under heavy host load (one run) |
| target-declared coverage edges + fitness/energy schedules | +61 edges reported; automatic coverage absent |
| strict serial replay of failures, ledger/ratchet reporting | not exercised (property never fails) |

What the built-in fuzzer adds for free: zero-setup `blood test --fuzz`, real VM basic-block coverage,
in-memory candidate corpus; it is single-threaded and has no persistent record store.

## How to re-run

```sh
export PATH="$HOME/.blood/bin:$PATH"
blood --version                       # must print 0.0.26

# coag side (prints the measured rows, best of 5 per cell; no timing thresholds asserted)
blood --db /tmp/g30fresh load .
blood --db /tmp/g30fresh test -k 'gate G30' --show-output

# fuzz side (same target, judged by the VM fuzzer for 2 s)
blood --db /tmp/g30fresh test -k 'bench fuzz' --fuzz 2s

# fixed candidate budgets and startup baseline
blood --db /tmp/g30fresh test -k 'bench fuzz' --fuzz 256
blood --db /tmp/g30fresh test -k 'bench fuzz' --fuzz 50
blood --db /tmp/g30fresh test -k 'bench fuzz' --list
```

The numbers above are the 2026-12-28 run recorded in [evidence/G30.md](../evidence/G30.md); the gate
asserts only that the harness runs, prints the five coag rows, and that this page's table block equals
the one in the evidence file.

## Quiet-window re-run attempts

- 2026-12-29 03:17 Europe/Paris (agreed quiet window 03:00–03:40, slot 03:16): **blocked** — the 1-minute
  load average was 32.01 (15-minute 18.48) when the slot opened, so no cell was re-measured. The table
  above therefore remains the 2026-12-28 run at load ~24 on Blood 0.0.25.
