# coag — agent rules

`coag` is a Blood library + CLI: the campaign engine that drives Blood's existing property-testing and
fuzzing stack (choice tapes, shrinker, edge map, verdicts, model checker, simulated host) as persistent,
parallel, coverage-guided, schedule-exploring campaigns.

Read, in order: this file → [ARCHITECTURE.md](ARCHITECTURE.md) → your row in [ROADMAP.md](ROADMAP.md).
Your row names your lane, your directory, your gate and its numeric threshold. Do not modify files owned by
another lane (table in ROADMAP.md § Lanes).

---

## 1. The rule that matters: build on Blood, never beside it

Before writing any helper, open the upstream owner and use it:

| If you are about to write… | Stop and use |
|---|---|
| a choice sequence, replay token, span, drift check | `std.Tape`, `std.tape.replay_token`, `decode_token`, `delete_span`, `shortlex_lt` (`std/tape.blood`) |
| a shrinker | `std.tape.ShrinkCursor`, `ShrinkCursor.for_frames` (`std/tape/shrink.blood`) |
| a seeded PRNG or seed derivation | `std.rand` (`seeded`, `splitmix_mix`, `splitmix_word`) |
| a generator or `sometimes` bucket | `std.Gen`, `std.gen.open_from(mut tape)` |
| an edge counter, bucket class, edge slot | `compiler/eval/coverage.blood` (`EDGE_MAP_BYTES`, `edge_slot`, `edge_bucket`, `EdgeCoverage`) |
| mutation operators | `compiler/runner/fuzz.blood` (lift them, keep width-masking) |
| a verdict, failure id, witness type | `pkg/verify` (`Proof<A>`, `FailureId`, `Witness<A>`, `TrialOptions`) |
| a reachability watermark or swarm mask | `pkg/verify/reach.blood` (`ReachTracker`, `SwarmMask`) |
| a linearizability or conformance oracle | `Spec.linearizable`, `Spec.conform` (`pkg/verify`) |
| a simulated clock/net/fs | `std.sim.SimHost` and friends |
| a content hash | `std.hash.blake3` |
| cancellation, fibers, fan-out | `std.tasks` (`CancelSource`, `fiber_spawn`, `PoolTasks`) |
| a mutation-testing gate | `verify.breaks`, `assert_all_break` (`pkg/verify/break_gate.blood`) |

If the helper you need is not in that table and not upstream-owned, **query the live tree before writing
it**: `blood show <symbol>` and `blood map <dir> --sig`. If it is still missing upstream, stop, write the gap
in your evidence file under `## Upstream gaps`, and work around it only if the row can still meet its gate.

Reimplementing any line of the table fails the row's review, not its tests.

---

## 2. Toolchain and loop

```sh
export PATH="$HOME/.blood/bin:$PATH"
blood --version            # must be >= v0.0.25 (workspace pin); if behind: blood update
blood load .               # once per store
blood test -k 'gate G1'    # your gate
blood test coag/corpus     # your lane's tests
blood check && blood lint  # finish gate, once at the end
```

- Inner loop: edit, `blood test`. Finish gate: `blood check` + `blood lint` (plus `blood build` if you touched
  the CLI).
- `blood test` exits `2` on zero matches — that is not a pass.
- Reference a symbol by asking `blood show --sig <sym>`; do not copy signature inventories into markdown.

---

## 3. Language rules (Blood, and only Blood)

- Write Blood for code, tests, and repo tooling. No new `.sh`, `.py`, `.ps1`, heavy YAML. Config is
  `package.blood` / `blood-lint.json`.
- `pub` on every exported item and exported field, `priv` on every hidden helper and field. Never leave a bare
  item.
- No `unsafe`, no FFI, no `try`/`catch`-swallowing. Every library failure is a named variant of the package's
  flat `Error` enum; library paths never panic or `unwrap`.
- Match upstream style: path is the first word (`coag.corpus.Store.open`), no stutter, verb predicts
  ownership, `Options` for configuration, `@derive(...)` instead of hand-written impls, `fn(A) -> B` for
  capture-free callbacks, `A -> B` for borrowed.
- `///` only for contracts the signature cannot state. Test titles are sentences. One `assert` per fact.
- No `@deprecated`, no legacy wrappers, no compat shims — pre-1.0, delete the old path.

---

## 4. Determinism and cost (non-negotiable)

1. **The tape is the only nondeterminism.** Never read wall clock, `Random` outside a tape, hash-map
   iteration order, addresses, or worker count inside a target's choices. A campaign is a function of its
   seed.
2. **Witnesses replay serially.** Anything recorded as a failure is first replayed alone on a fresh tape
   (`std.Tape.replaying_strict`) and must reproduce the same `FailureId`. If it only reproduces under a
   schedule, the schedule belongs to the tape (`coag.sched`).
3. **`bt1_` tokens only from `std.tape.replay_token`.** Never format a token by hand.
4. **Content ids are BLAKE3 of the body.** No timestamps, worker ids or iteration counters in a record.
5. **Allocation budget.** `@budget(max_heap_allocs: 0)` on hot helpers (edge map ops, encode/decode into a
   caller buffer, `fit.score`, `slot`), tested through a private wrapper. Reuse buffers; arenas per worker;
   `Shared<T>` only at worker boundaries; `CachePadded` only for counters.
6. **No speculative heuristics.** Profile with `blood profile` before optimising; a gate threshold is only
   met by a measured ledger number.

---

## 5. Proof-first doctrine (permanent)

**Every library is defined by the properties it can never break. Code is an implementation detail of
those properties. A property is guaranteed at the lowest possible tier; tests are the
explicitly-justified residue, and the residue shrinks monotonically.**

Full text: `~/.capy/drive/captain-bloody/specs/proof-first-doctrine.md`.

| Tier | Name | Mechanism (Blood) | When |
|---|---|---|---|
| **T0** | Construction / compiler theorem | linear/non-`Copy` types, newtypes, type-state, `needs`/`fails` effects, comptime assert/fold, smart constructors, `@budget`, structural gates | every build |
| **T1** | Contracts | `ensures` / `requires`, debug-checked; trap-site audit | every `blood test` |
| **T2** | Bounded / exhaustive | exhaustive FSM/small-domain BFS, SMT bitvector, `std.sim` schedule + crash-prefix enumeration, translation validation | per-commit shallow / nightly deep |
| **T3** | Unbounded / kernel | `pkg/verify` proofs, algebraic lemmas (`pkg/verify` shared lemmas) | nightly + on change |
| **T4** | Residue | fuzz targeted at an INV-id, conformance corpora, external oracles, physical timing | scheduled, shrinking |

Rules:

1. Every invariant has exactly one current tier and a target tier; the ratchet only lowers
   (T4 → T0). A row may not sit above its target, and silent tier-raising fails gate G39.
2. Every T4 row needs a non-empty `justification`: why it cannot be T0–T3. "We haven't tried" is not
   a justification.
3. Make it true by construction before proving it. Fuzz/sim are counterexample-search instruments
   aimed at declared invariants, not a quality blanket; a violation pins a minimal repro in the
   registry, is fixed, and the obligation is re-discharged.
4. Spec-first: `SPEC.md` (frozen semantics) + `inv.json` (invariant registry, every public API ≥ 1
   invariant) + `PROOF_HOLES.md` (every escape enumerated and justified) before any feature code.
   The registry is the source of truth for `STATUS.md`; adding a feature requires adding its
   invariants first, and no test ships without an INV-id.
5. Gate G39 (`gates/g39.blood`, `blood test -k 'gate G39'`) enforces the registry: parses, covers
   every public API, justifies T4, keeps tiers within targets, resolves every gate and artifact, and
   agrees with `SPEC.md`.


---

## 6. Row protocol

1. **Claim**: set your row to `active` in ROADMAP.md's machine-readable block (first commit).
2. **Branch**: `r<n>-<slug>` from `main`. One row per branch. Do not rebase another lane's branch.
3. **Contract changes** (any `pub` signature in ARCHITECTURE.md §6): write `docs/decisions/ADR-NNN-title.md`
   first, then change the contract and its consumers in one commit. If another lane consumes it, say so in
   the ADR header.
4. **Gate**: the gate test lives in `gates/` with a title starting `gate G<n>`; run it; then write
   `evidence/G<n>.md` with date, commit sha, exact command, raw output tail, measured numbers and (for any
   threshold) the ledger excerpt proving it.
5. **Close**: flip the row to `gated` when the gate is green and evidence is written; `done` after review.
   `blocked: <one-line reason>` is legitimate and preferred over a partial claim. Never `done` without
   evidence.
6. **Report back** in the row's final message: what shipped, the measured gate numbers, anything unverified,
   and any upstream gap you hit.

---

## 7. Definition of done

- [ ] `blood test -k 'gate G<n>'` green, from a clean checkout and a fresh store.
- [ ] `evidence/G<n>.md` written with real captured output.
- [ ] `blood check` and `blood lint` clean on every file you touched.
- [ ] Meta-gates M1–M5 (ROADMAP.md) still green for the code you touched.
- [ ] No file outside your lane modified (except the ROADMAP status line and your ADR).
- [ ] No stub behind a gate claim; honest gaps listed under `## Known gaps`.
- [ ] Docs changed in the same commit as the behaviour they describe.

---

## 8. Forbidden

- Writing `.sh`, `.py`, or CI YAML to do what a Blood test can do. Exception: `tools/tla/` is the TLA
  gate kit (tlc runner, TLC mutation gate, `trace2blood.py`), shipped verbatim across Blood repos;
  it ships no build, test or tooling logic a Blood test covers.
- Reading another lane's private types or reaching into its `priv` items.
- Adding a flag, env var, or config knob that does not exist yet (or advertising an unimplemented one).
- Editing the toolchain locally to make a gate pass; the compiler change is the PR in R4, nothing else.
- Marking a gate green on a smaller input, a weaker threshold, or a skipped test.
- Recording a witness that has not been replayed serially.
- Copying a signature inventory into markdown instead of pointing at `blood show`.

---

## 9. The two failures to avoid

- **Duplicate**: building something the table in §1 already owns. The fix is always to delete your version.
- **Unverified**: a claim about coverage, scaling or race-finding that has no ledger line behind it.

Both show up in review, and both cost a full re-run of the row.
