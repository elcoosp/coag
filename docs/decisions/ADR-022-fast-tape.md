# ADR-022 — coag-owned fast tape behind an additive `Target` opt-in (R49 experiment)

- Status: experiment (branch `exp-fast-tape`, not merged)
- Row: R49 (campaign, experiment authorised by Louis)
- Date: 2026-12-30
- Consumers: `coag.tape` (new package), `coag.campaign.Target` (additive methods with defaults),
  the single-worker campaign loop, and `coag.cli.api.BenchTarget` (overrides the fast hook);
  every existing `Target` keeps the `std.Tape` contract through the defaults.

## Context

R48 left the 1-worker corpus-on campaign at 2,692,848 exec/s against the coverage-collecting bare
baseline (4,560,566) and the plain driver (10,180,292) (evidence/G48.md). The remaining per-exec
budget was mutation (~59 ns), `std.Tape.replaying` cloning the draw record (~20 ns) plus the
`used_draws` record allocation, the campaign edge fold (~60 ns) and the loop tail (~29 ns). The
`std.Tape` draw record is private and 0.0.28 has no reset/replay-into API, so coag could not reuse
its tape buffer.

## Decision

1. Add `coag.tape.Tape`: an owned, reusable draw buffer (`Vec<u64>`) plus cursor with the same draw
   surface as `std.Tape`. It is reset in place (`reset_fresh`, `replay_into`, `replay_strict_into`),
   can swap its buffer with the caller's mutated candidate vector without copying (`replay_swap`),
   and exposes the consumed prefix without allocating (`used_view`, `used_into`, `used_draws`).
   `coag.tape.Source` is the shared draw-surface trait implemented for both tapes so differential
   tests can drive the same operation sequence through either.
2. Extend `coag.campaign.Target` additively with `fast_tape() -> bool { false }`,
   `run_fast(tape: coag.tape.Tape, ctx) -> Coverage` and
   `run_pooled_fast(tape, ctx, pool) -> PooledCoverage`. The default `run_fast` materialises a
   `std.Tape`, calls `run` and copies the used draws back; the default `run_pooled_fast` delegates
   to `run_fast`. No existing target changes.
3. Both campaign loops branch on `T.fast_tape()`: the single-worker loop keeps one `coag.tape.Tape`
   per round, feeds it the mutated candidate buffer via `replay_swap` (or `reset_fresh` when the
   pick has no parent), and calls `T.run_pooled_fast`; each multi-worker slice keeps one fast tape
   per worker, resets/replays it per trial the same way, and calls `T.run_pooled_fast`. A
   `TrialResult` carries the used-draw `Vec<u64>` instead of a tape value, and `handle_failure`
   receives the used-draw `Vec<u64>` directly, so both tape types and both worker paths feed the
   same strict serial replay (`std.Tape.replaying_strict`) and `std.tape.replay_token` witness
   code.
4. `BenchTarget` opts in: its fast helpers draw directly through `coag.tape.Tape` into `ExecPool`.

## Semantics and exclusions

`coag.tape.Tape` is semantically identical to `std.Tape` on the shared draw surface: fresh seed
stream (SplitMix64, same rejection sampling), recorded reads and width clamping in shrink mode,
strict-replay drift sentences, past-record draws from seed 0, `mark`/`enter`/`leave`/`assume`/
`reject`/`set_draw_limit`/`draw_limit_hit`, and the used-draw prefix. It does not implement
`std.Tape` witness tracing (`set_tracing`/`show`/`trace`), boundary-biased fresh streams
(`fresh_biased`) or `std.tape.zeros`; a target needing those stays on the `std.Tape` contract.
Equivalence is enforced by T4 differential tests (`TAPE-01`, gate G49) over seeds, operation
sequences, clamping and strict replay; strict serial replay of witnesses still uses
`std.Tape.replaying_strict`.

## Consequences

- `coag.tape` is a new public package registered under `TAPE-01`; `Target` gains three additive
  methods with defaults; no existing signature or gate threshold is lowered (G49 raises the
  1-worker corpus-on floor from 2.6M to 3.0M). Multi-worker slices use the same fast tape per
  worker, keeping the same witnesses, `FailureId`s and witness tokens at 1/4/8 workers and on
  strict serial replay.
- In an optimized build (`blood test --release`) the fast tape campaign beats the same campaign
  running the std tape path by ~1.5× (evidence/G49.md), and removes the per-exec tape clone and
  the per-record used-draw allocation.
- In the default dev test build, user packages are compiled unoptimized while the stdlib store is
  precompiled optimized, so `coag.tape.Tape`'s draw calls are slower than optimized `std.Tape`
  calls and the fast path is ~8% slower there. The dev-mode headline is unchanged; this build-mode
  asymmetry is recorded as an honest gap in evidence/G49.md.
- The experiment does not close the gap to the coverage-collecting baseline: mutation, edge
  folding and coordinator work still dominate the remaining budget.
