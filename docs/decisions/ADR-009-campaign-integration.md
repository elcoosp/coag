# ADR-009 — `coag.campaign` integration: fitness schedule, deterministic rounds, ledger output

- Status: accepted
- Row: R9 (`campaign`, integration)
- Date: 2026-12-25
- Consumers: `coag.campaign`, `coag.fit`, `coag.cov`, `coag.report` (read-only)
- Amends: ADR-007 decision 1 (`fitness` deferred), ARCHITECTURE §6.2 (`Options`, `Run`), and the
  per-worker seed ladder in §4.1 where it would let worker count change the corpus trajectory.

## Context

ADR-007 deferred the `fitness: coag.fit.Schedule` field of `coag.campaign.Options` until R5 landed
the type. R9 closes that gap and makes the campaign loop drive `coag.fit`, `coag.cov` and
`coag.report` together. The pre-integration driver split independent iteration ladders across
workers, so the set of trial seeds and the corpus/fitness state depended on `workers`; a fixed seed
did not reproduce the same failure set or ledger numbers at workers 1 and 8. Rounding the picks
through a shared corpus snapshot is what makes the integrated campaign a function of its seed
alone.

## Decisions

1. **`Options` carries the fitness schedule and a ledger path.**
   `Options.fitness: coag.fit.Schedule = .{}` (default `.Fast`), and `Options.ledger: str = ""`
   (empty means no file is written; a non-empty path appends one ledger line through
   `coag.report.append`). `Options.corpus` remains `coag.corpus.Options` and is what `Store.open`
   receives. `campaign/package.blood` adds `coag.fit`, `coag.cov` and `coag.report` deps.

2. **Deterministic rounds, workers execute only.** The coordinator selects a fixed-size batch of
   `coag.fit.next` picks from the current corpus snapshot, expands each pick into `mutations`
   (energy) trial specs, and hands the concrete specs to `run_workers`. Workers never touch the
   store, `Fit`, or `EdgeMap`: they execute one tape per spec and return the candidate's draws,
   coverage edges and failure. Results are folded back in global trial-index order by the
   coordinator, which runs the single `EdgeMap`, calls `coag.fit.record` once per pick, and is the
   only writer to the `Store`. The batch size and trial indices are independent of `workers`, so
   the corpus trajectory, edge counts, and failure set are identical at workers 1 and 8 when
   `stop_on_failure` is false. `stop_on_failure` cancellation remains cooperative and racy by
   design; every recorded witness is still strictly replayed serially.

3. **Trial seed algebra.** Global trial index `i` uses `trial_seed(seed, 0, i)` (the existing
   `splitmix_word` ladder) and `Ctx { worker: 0, iteration: i, seed }`. Physical worker ids are not
   exposed to targets: exposing them would make a target's choices depend on worker count and
   violate ARCHITECTURE §4. The seed-algebra helpers remain public and unchanged.

4. **Fitness, coverage novelty and persistence.** For each trial the coordinator feeds the target's
   reported edge slots into one `coag.cov.EdgeMap` (`begin`/`add`/`finish`); the `Novelty` drives
   `fit.record` and `Stats.novel_edges`, and the candidate's novel slots become the record's
   `edges`. Accepted candidates with novel edges and strictly replayed failures are written to
   `coag.corpus.Store`; `Stats.recorded` counts new store entries. `Stats.novel_edges` is the sum
   of `EdgeMap` novelty edges.

5. **Ledger entry.** `Run` gains `ledger: coag.report.Entry`, built at the end of `run()` from the
   stats, the schedule, the store summary (`entries`, `minimised`, `bytes`) and the witnesses. If
   `Options.ledger` is non-empty the entry is appended as one JSONL line. The `run` timestamp (wall
   clock) and `exec_per_s` are informational and non-deterministic; every other ledger field is
   part of the determinism comparison. `replay` returns a ledger entry with `run = "replay"` and
   its single-trial stats.

## Consequences

- A campaign's failure set and ledger counts are reproducible from the seed across worker counts
  (with `stop_on_failure: false`), at the cost of a round barrier before newly written corpus
  records can influence selection.
- `coag.fit`, `coag.cov` and `coag.report` are consumed through their existing public contracts;
  no file outside `campaign/` changes.
- The ledger `run` field is wall clock and must be excluded from any equality comparison, as
  `exec_per_s` must be.
