# ADR-013 — race campaigns: seeded exploration with oracle-confirmed, deduplicated witnesses

- Status: accepted
- Row: R15 (`sched`, race campaigns)
- Date: 2026-12-26
- Consumers: `coag.sched` (and tests/gates); no other lane consumes it yet

## Context

R3/R3b shipped `coag.sched.run` (one tape-driven PCT schedule), `coag.sched.replay`, and
`coag.sched.explore` (a bounded PCT/DPOR walk whose visit callback only received the schedule and
the body result). A *race campaign* needs four things that entry point did not expose together:

1. exploration driven by a campaign seed, so two campaigns with different seeds do different
   work while the same campaign seed reproduces the same result;
2. the per-leaf `Report` (data draws, frame spans, frame/step counts, `bt1_` token) so a violating
   leaf can be recorded as a replayable witness;
3. one place that feeds the history through the `Sched.history` builder and the caller's
   `Spec.linearizable` / `Spec.conform` oracle, records only oracle-confirmed violations, dedupes
   by `FailureId`, keeps the minimal witness and strictly replays it before reporting it;
4. a DPOR path whose forced schedule can be replayed as well as a PCT tape witness.

The scheduler package cannot import `coag.campaign` (ARCHITECTURE §3 no-cycles rule), so this
entry point lives in `coag.sched` and reuses the existing scheduler core, tape token codec,
owned primitives, `ShrinkCursor.for_frames` and the `verify` oracle rather than replacing them.

## Decision

- **Seeded exploration.** Add `coag.sched.explore_seeded(seed, plan, body, visit)`. It is
  `explore` with two changes: under `.Pct` the seed ladder is `splitmix_word(seed, i + 1)` (the
  existing `std.rand` mixing, no new PRNG); under `.Dpor` every execution's data tape is
  `std.tape.fresh(seed)`. `visit` additionally receives the per-leaf `Report`. The existing
  `explore` keeps its exact seed ladder (`0, 1, 2, ...`, DPOR data `fresh(0)`) and signature, by
  delegating to the shared internal walker; G3b's numbers are unchanged.
- **Race campaign.** Add `coag.sched.race_campaign<A: std.Clone + std.Copy>(RaceOptions, body,
  oracle) -> RaceReport`. `RaceOptions { name, seed, budget, plan, shrink, max_shrink_steps,
  max_frame_steps }`. `budget` bounds complete interleavings visited. The body returns the
  history it built with `Sched.history`; the oracle maps that history to
  `Option<verify.FailureId>` (e.g. `Spec.try_linearizable` returning `.Violated { id, .. }`).
  The campaign visits leaves with `explore_seeded`, evaluates the oracle, dedupes oracle-confirmed
  violations by `FailureId` keeping the fewest frames/steps/draws then earliest visit, shrinks
  PCT witnesses with `ShrinkCursor.for_frames`, and strictly replays each retained `bt1_` token
  through `race_replay` + the oracle before recording it.
- **Witnesses.** `RaceWitness { id, token, schedule, draws, frames, steps, visits, minimised }`.
  `token` is produced only by `std.tape.replay_token`. Under `.Pct` the tape carries the schedule;
  under `.Dpor` the explicit schedule prefix is part of the witness.
- **Serial replay.** `coag.sched.race_replay<A>(plan, token, schedule, epoch, body)` decodes the
  token, builds a `std.Tape.replaying_strict` tape, and runs the body once (forced prefix under
  `.Dpor`), returning `RaceReplay { result, exact, ok }`. `epoch` is caller-chosen so the owned
  primitives' epoch reset gives each replay a fresh model state even when the body closure
  captures them.
- **Determinism.** The campaign seed alone drives exploration and data; everything else is a
  function of the visited schedules and histories. Same seed -> identical witness set, tokens and
  trace list; different seeds -> different exploration traces (gate G15).

## Consequences

- `coag.sched` gains public `RaceOptions`, `RaceWitness`, `RaceReport`, `explore_seeded`,
  `race_campaign`, `RaceReplay`, `race_replay`; no existing signature changes. `run`/`replay`
  and `explore` remain as before.
- DPOR witnesses replay through the explicit `schedule` prefix because DPOR schedules are not
  tape-drawn; the token still owns the data draws and is validated strictly. DPOR witnesses are
  deduplicated by shortest prefix candidate but are not passed to `ShrinkCursor.for_frames`
  (which shrinks tape frames, not forced prefixes).
- Only owned primitives (`Cell`/`Chan`/`Lock`) are observed, as in R3b; the scope limit is
  unchanged.
- A caller whose oracle returns a different `FailureId` for a replayed candidate gets no
  witness and a `drifts` count instead of a silent record.
