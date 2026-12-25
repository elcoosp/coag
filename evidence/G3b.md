# G3b — `coag.sched` DPOR evidence

- Date: 2026-12-25
- Commit: `5c0bea2cacb608fe11e0f64948ee3194abc99134` (branch `r3b-dpor`)
- Toolchain: Blood 0.0.23 (`blood --version` → `blood 0.0.23 (#d1b78d0b, store vintage #ce5d0f30)`)
- Gate command: `blood test -k 'gate G3b' --show-output`

## Raw output tail

```
blood 0.0.23 (#d1b78d0b, store vintage #ce5d0f30)
query-v2 test scope=workspace
coag.gates.gate G3b: DPOR explores fewer complete interleavings than PCT at equal bug-finding (depth 0, Direct) native
  pass cases=1
gates/g3b.blood:110: G3b budget=64 pct_complete=64 pct_truncated=17 pct_violations=19 pct_runs=81 pct_steps=3710
gates/g3b.blood:111: G3b budget=64 dpor_complete=16 dpor_truncated=0 dpor_pruned=138 dpor_races=12 dpor_violations=8 dpor_runs=409 dpor_steps=7739

ok listed=0 picked=1 executed=1 passed=1 failed=0 skipped=0 refused=0
```

Lane tests: `blood test sched` → `ok listed=0 picked=5 executed=5 passed=5 failed=0 skipped=0 refused=0`.
`blood check` → `ok: check`; `blood lint` → `ok: 0 lint findings`.

R3 non-regression: `blood test -k 'gate G3:' --show-output` still prints
`G3 seed=0 steps=80 id=kv-race history linearizability frames_before=80 spans_before=80 frames_after=12 spans_after=12 best_draws=24 accepted=9 shrink_steps=47` (same numbers as `evidence/G3.md`).

## Measured numbers

Both explorations run the *same* KV lost-update model as G3 (one `Cell<u64>` key, two workers that
`Cell.get`, `draw(2)` a delay, `yield_point` on 0, `Cell.set(v + 1)`, bracketed by
`Sched.begin/end`), with `Plan { threads: 2, steps: 96, depth: 3 }` and the **exploration budget of
64 complete interleavings** (`budget=64`, printed in both lines); the oracle is
`Spec.try_linearizable` against the KV model.

| exploration | complete interleavings | truncated runs | oracle-confirmed violations | executions | schedule steps |
|---|---:|---:|---:|---:|---:|
| `Mode.Pct` (seed sweep, budget 64) | 64 | 17 | 19 | 81 | 3710 |
| `Mode.Dpor` (sleep-set DFS) | 16 | 0 | 8 | 409 | 7739 |

- DPOR explores **16** complete interleavings — strictly fewer than PCT's **64** at the same
  budget: the bounded space is exhausted at 16 leaves (`dpor_truncated=0`, 138 choices pruned by
  sleep sets, `dpor_races=12` reversal candidates from the trace's vector clocks), while PCT uses
  the whole budget (`pct_complete=64`).
- Equal bug-finding: both explorations' first violation carries the same oracle id
  `kv-race history linearizability` (asserted in the gate).
- Every reported witness is oracle-confirmed: a violation is counted only after
  `Spec.try_linearizable` returned `Proof.Violated` for that history (8 of the 16 DPOR leaves are
  lost updates).
- Access sets: `Cell.get`/`Chan.recv` record a read, `Cell.set`/`Chan.send`/`Lock.lock`/
  `Lock.unlock` record a write, on the object id the primitive takes at first touch; the
  vector-clock happens-before is built from the recorded trace (program order plus conflicting
  accesses).

## Why DPOR costs more executions for fewer leaves

DPOR re-runs a prefix from scratch for each choice point it visits (409 executions, 7739 steps for
16 leaves) — the R3 scheduler has no state snapshot to resume from. The gate's metric is
**complete interleavings explored**, not wall time: 16 leaves versus 64 complete PCT executions.

## Known gaps

- Scope limit: DPOR observes only fibers forked through `coag.sched` and operations on its owned
  `Cell`, `Chan`, `Lock`; races on raw `std` types are invisible and unrecorded. Local operations
  (`draw`, `begin`/`end`, `yield_point`, `fork`) carry no accesses and are treated as independent.
- Object ids are first-touch, per-execution; two distinct objects first touched in different
  executions can collide and only coarsen dependence (never lose a class).
- `run`/`run_report`/`replay` keep the PCT schedule under either `Mode`; `Mode.Dpor` is the
  offline `explore` entry point only (ADR-007).
- Model note: gate G3's private `KvModel.step` accepts `got == s` while its workers report
  `v + 1`; G3b's oracle uses the post-increment model `got == s + 1` that G3's own description
  states ("from 0 answers 1, then 2"), so a legitimate sequential history is not Violated. With
  G3's literal model every history would be Violated and "oracle-confirmed" would be vacuous.

## Upstream gaps

None blocking. One workaround worth noting: Blood rejects two closures passed to the same call
when both alias the same captured variable, so `explore` could not take a separate "rebuild the
world" callback next to the body; instead each execution carries a fresh epoch and the owned
primitives reset themselves to their initial state at the first live access of a new epoch.
