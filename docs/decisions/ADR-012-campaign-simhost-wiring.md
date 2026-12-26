# ADR-012 — `coag.campaign` per-trial `std.sim.SimHost` wiring

- Status: accepted
- Row: R14 (`campaign`, SimHost)
- Date: 2026-12-26
- Consumers: `coag.campaign`, `gates/g14.blood`
- Amends: ARCHITECTURE.md §6.2 (additive only, no existing signature changed)

## Context

ADR-007 recorded the gap "no per-worker SimHost wiring": `coag.campaign.Target` is a pure trait
(ADR-008), and Blood traits cannot declare `needs`, so a target cannot reach a `std.sim.SimHost`
capability from its `run`. `std.sim.SimHost` is a bundle of lexically provided services
(`SimTapeStore`, `SimClockStore`, `SimNetStore`, `SimDisk`, `SimEnvStore`, `SimHost`), and a
`provide` block may be opened inside a pure function (the compiler accepts it; verified against
`blood 0.0.23`), so a target can create and drive a fresh simulated host per trial by itself. What
was missing is a contract that makes the trial tape and the SimHost share one draw stream, and a
hook that marks a target as SimHost-driven so existing targets and signatures stay untouched.

`std.sim` is the owner of the simulated clock/fs/net/random (AGENTS.md §1); coag only moves the
trial tape in and out of `std.sim.TapeCtrl` so every simulated choice lands on the same tape as
the target's data.

## Decisions

1. **Optional hook on `Target`.** `coag.campaign.Target` gains
   `fn sim_host() -> bool { false }`, a defaulted method: existing target impls compile unchanged.
   A target that returns `true` declares that its `run` provides a fresh `std.sim.SimHost` for the
   iteration and drives it from the trial tape.
2. **One tape for data and simulated host.** Two campaign helpers move the trial tape through
   `std.sim.TapeCtrl`:
   - `pub fn coag.campaign.sim_host_enter(move tape: std.Tape) needs { std.sim.TapeCtrl }`
     installs the trial tape as the host's tape (`TapeCtrl.load_tape`), preserving its mode
     (`Explore`, `ShrinkCandidate`, `StrictReplay`), RNG state, cursor and drift record;
   - `pub fn coag.campaign.sim_host_leave() -> std.Tape needs { std.sim.TapeCtrl }` takes the
     updated tape back out (leaving a fresh placeholder so the checkout gate is released) after
     every target-data draw and every `std.sys.Random` / `Env.disk_faults_from_tape` draw has
     been recorded on it.
   The returned tape is reassigned to `run`'s tape, so `run`'s `used_draws`, the `bt1_` witness
   token and strict replay (`std.Tape.replaying_strict` + `check_exact`) cover the simulated
   sequence exactly.
3. **Fresh host per trial, no cross-worker sharing.** The target opens the SimHost layers inside
   its own `run`, so each trial — on any worker — creates isolated clock, disk, net, env and
   random state from its own tape. Nothing is shared between workers, so the failure set and
   digests are identical at `workers: 1` and `workers: 8`.
4. **Driver unchanged.** `run`, `replay`, the trial seed algebra, strict replay, folding and the
   ledger keep their contracts; `dsim_host()` is read as an opt-in declaration (the driver's
   replay and draw capture work for both kinds of target without a branch).

## Consequences

- A SimHost target carries the short `provide { std.sim.SimTapeStore, ..., std.sim.SimHost }`
  block and the enter/leave calls in its `run`; pure targets are unaffected.
- Simulated draws are part of the witness tape, so a `bt1_` token reproduces the exact simulated
  clock/fs/net/random sequence, not just the target's data choices.
- The gate `G14` (gates/g14.blood) exercises a fixture target that observes tape-driven clock
  steps and `SimFs` faults, compares a digest on replay, and checks worker-count invariance.
