# ADR-012 — grammar campaign adapter: a `Check` trait and a shrinking wrapper

- Status: accepted
- Date: 2026-12-26
- Row: R16 (`coag.gram`, adapter in `gram/campaign.blood`, gate `gates/g16.blood`)
- Consumers: `coag.gates` (G16), callers of `coag.gram.run<C>`
- Amends: the dependency direction in ARCHITECTURE.md §3 ("`coag.campaign` is the only package that
  depends on all others"): `coag.gram` now depends on `coag.campaign` (never the reverse, so the
  package graph stays acyclic).

## Context

R16 turns a grammar into a `coag.campaign` target: each trial derives one input from the trial tape
with `coag.gram.dir`, runs a checker on it, and reports the outcome. The shrinking requirement adds
the campaign shrinker (`std.tape.ShrinkCursor`) to the grammar path on failure.

Two constraints shape the contract:

1. ADR-008 made `coag.campaign.Target` a static-dispatch trait because a `fn` value is not
   `Shareable` in Blood 0.0.23. A runtime `fn` pointer checker cannot cross the worker boundary for
   the same reason.
2. `Target.run` receives only the tape and `Ctx`, so the grammar and checker must be statically
   addressable rather than captured in a runtime value.

## Decision

`coag.gram` adds a checker trait and a target adapter:

```blood
pub trait coag.gram.Check {
    fn name() -> str;
    fn grammar() -> str;                       // EBNF subset source
    fn max_depth() -> u32;                     // rule-reference cap for coag.gram.dir
    fn check(input: [u8]) -> Option<coag.campaign.Failure>;
}
pub struct coag.gram.Target<C: Check> {}       // implements coag.campaign.Target
pub fn coag.gram.run<C: Check>(options: coag.campaign.Options) -> Report
```

- The adapter derives the input from the trial tape with `C.grammar()` parsed by
  `coag.gram.Grammar.parse` and `C.max_depth()`; a parse failure rejects the trial (`rejected: true`)
  rather than fabricating a pass. A `Some(failure)` from `C.check` becomes
  `coag.campaign.Coverage.fail(failure.id, failure.detail)`; otherwise the trial passes.
  `C.grammar()` is re-parsed per trial so no grammar value has to cross a worker boundary.
- `coag.gram.feed<C>(tape)` exposes the same derive-and-check step for replay/shrink callers, and
  `coag.gram.derive<C>(tape)` exposes the derivation alone. Both are pure functions of the tape and
  the static checker, so a recorded `bt1_` token reproduces the same `FailureId`.
- The adapter reports edge-bucket coverage derived from the input bytes through `coag.cov.slot`
  (no local edge map or bucket function), so the campaign's fitness loop can keep and mutate
  interesting inputs.
- On failure `coag.gram.run` shrinks the witness with `std.tape.ShrinkCursor.new` under the
  predicate "derives an input for which `C.check` returns the same `FailureId`". The shrunk draws
  are replayed strictly through `std.tape.replay_token` (never a hand-built token) and through
  `coag.campaign.replay<Target<C>>`; the resulting `Sighting` records the token, input, before/after
  lengths and shrink steps. The raw `coag.campaign.Run` is kept in `Report.run` for its proof, stats
  and ledger entry.

A function-pointer checker is not offered: Blood 0.0.23 refuses to move `fn` values across worker
boundaries (ADR-008). Callers write one marker type implementing `coag.gram.Check` per checker,
just as they write one `coag.campaign.Target` marker per target.

## Consequences

- `gram/package.blood` adds deps on `coag.campaign`, `coag.corpus`, `coag.cov` (the latter two for
  the `Failure`/`EdgeBucket` types the adapter reports). No cycle: `coag.campaign` does not depend on
  `coag.gram`.
- The grammar is parsed once per trial; that is deterministic and cheap for the small EBNF subset.
  Parsing a grammar once and sharing it would require a shareable runtime value, which this
  toolchain does not provide.
- Shrunk witnesses are returned in `Report.witnesses`; the raw campaign ledger (`Report.run.ledger`)
  keeps the pre-shrink token, because `coag.campaign.run` writes it before shrinking runs. Callers
  reporting a shrunk token should use `Report.witnesses[i].token`.
