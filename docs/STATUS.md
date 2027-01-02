# Status

Updated: 2026-01-01 · release: **v0.3.14** · toolchain: **Blood 0.0.30**

| | |
| --- | --- |
| Library + CLI | `coag.corpus`, `coag.campaign`, `coag.sched`, `coag.cov`, `coag.fit`, `coag.gram`, `coag.report`, `coag.tape`, `coag.cli` — 130 `.blood` files |
| Proof registry | [SPEC.md](../SPEC.md) + `inv.json` — 47 invariants (7 T0, 17 T2, 23 T4), every public API covered; gate G39 |
| Gates | 225 gate tests (`blood test -k 'gate G'`) + 5 meta-gates (`meta M1`..`M5`); every gate has its raw output under [evidence/](evidence/) |
| Static checks | `blood check` ok; `blood lint` exits 0 with one pre-existing advice (`coag.campaign.Ctx` naming), no warnings |
| External consumer | green — `.github/workflows/external-consumer.yml` builds a throwaway package from the GitHub dependency; last completed run: success |
| Consumption | `docs/consuming.md` — caps and grants per package, pin `github:elcoosp/coag@v0.3.3` |
| Release notes | [CHANGELOG.md](CHANGELOG.md) |

## Open rows

R49-R51 are merged (v0.2.8): `coag.tape.Tape` behind the additive `Target.fast_tape` hook, gates G49/G50 ([evidence/G49.md](../evidence/G49.md), [evidence/G50.md](../evidence/G50.md)).

R28 is done: `coag.cli` renders its typed `coag.cli.api.Error` variants through thrombin `v0.2.0`
([evidence/G28.md](../evidence/G28.md)); R27 is done: argv parsing through aorte v0.1.2
([evidence/G27.md](../evidence/G27.md)). Everything on [ROADMAP.md](ROADMAP.md) is `done`.

## Known limits

- Native coverage guidance is a proposal ([docs/upstream/0001-native-edge-map.md](docs/upstream/0001-native-edge-map.md)); `coag.cov.native_available()` is `false`, campaigns are VM-only.
- WASM execution is unavailable with the current toolchain linker; the engine tuple names `wasm` and `native` as deferred.
- DPOR observes only coag's owned primitives (`Cell`, `Chan`, `Lock`).
- The G2 scaling gate skips with a diagnostic on a heavily loaded host; the threshold was never lowered.
- `pkg/tui` is not wired (plain-text report frame); native traps cannot be caught in pure Blood (ADR-007).
