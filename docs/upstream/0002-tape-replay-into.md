# 0002 — Tape: replay from a caller-owned draw buffer (`Tape.replaying_into`)

Status: **proposal, not a merged PR** · owner: R48 (`campaign` lane) · target: `anomalyco/blood`
Related: `std/tape.blood` (`std.Tape`, `std.Tape.replaying`, `std.Tape.used_draws`), `coag.campaign`
(`ARCHITECTURE.md` §6.2), ADR-021 (`docs/decisions/ADR-021-pooled-target-execution.md`),
`evidence/G47.md`, `evidence/G48.md`.

## Problem

A campaign executes a target once per trial. The trial tape is materialised by
`std.Tape.replaying(draws: Vec<u64>)` from a draw buffer the campaign produces by mutating the
parent's draws. `std.Tape` records the draws it consumed privately and has no way to hand that
record back or to start again from an existing buffer, so every trial pays:

- one fresh tape construction from the draw vector (`Tape.replaying` clone ≈ 20 ns in
  `evidence/G47.md`), and
- one allocation of the consumed-draw record that `std.Tape.used_draws` returns
  (`std.Tape.used_draws(t) -> Vec<u64>`), which the campaign needs on every recorded candidate.

ADR-021 removed the target's per-execution allocations from the campaign
(`evidence/G48.md`), which left these two tape costs as the largest single item the campaign itself
still owns: the remaining per-execution budget is mutation (~59 ns), the tape (~20 ns plus the
record allocation), the coverage fold (~60 ns) and the loop tail.

`coag` cannot remove them: the tape's draw record is private to `std/tape.blood`, and
`used_draws` hands back an owned vector.

## Proposed change (additive, no new knob)

```blood
/// Starts a tape on `draws` without taking ownership of the buffer: the tape copies the draws it
/// will replay into caller-provided storage and returns its used draws into `record` instead of a
/// fresh vector.
pub fn std.Tape.replaying_into(mut draws: [u64], mut record: Vec<u64>) -> std.Tape

/// Resets a tape in place to the start of a new replay, keeping its record allocation.
pub fn std.Tape.reset(mut t: std.Tape, mut draws: [u64])
```

Contract:

- `replaying_into` is `replaying` with a reused record buffer; identical draw sequence, identical
  `used_draws` output, identical drift/reject/tracing semantics.
- `reset` starts a new replay on an existing tape; the previous record contents are discarded, the
  capacity is kept. A `Tape` that has not been reset behaves exactly as today.
- No change to `Tape.replaying`, `Tape.replaying_strict` or `Tape.used_draws`; no new CLI flag,
  environment variable or config knob.

## Expected gain (not yet measured)

The proposal removes the per-trial record allocation and the tape clone, i.e. the ~20 ns tape item
of `evidence/G47.md` plus one allocator round-trip per recorded candidate. That is a fraction of
the 1.7× gap to the coverage-collecting floor (`evidence/G48.md`); this proposal does not claim it
closes the gap and no number here is a measurement of the proposed API, because the API does not
exist yet.

## Why the campaign does not work around it

`coag` never reimplements tape semantics (AGENTS.md §1): a choice sequence, its replay and its
drift check belong to `std.Tape`. Pooled target storage was possible without touching upstream
because a target is coag's own contract (ADR-021); tape storage is not.
