# Status

Updated: 2026-12-28 · release: **v0.1.0** · toolchain: **Blood 0.0.25**

| | |
| --- | --- |
| Library + CLI | `coag.corpus`, `coag.campaign`, `coag.sched`, `coag.cov`, `coag.fit`, `coag.gram`, `coag.report`, `coag.cli` — 65 `.blood` files |
| Gates | 67 gate tests (`blood test -k 'gate G'`) + 5 meta-gates (`meta M1`..`M5`); every gate has its raw output under [evidence/](evidence/) |
| Static checks | `blood check` ok, `blood lint` 0 findings |
| External consumer | green — `.github/workflows/external-consumer.yml` builds a throwaway package from the GitHub dependency; last completed run: success |
| Consumption | `docs/consuming.md` — caps and grants per package, pin `github:elcoosp/coag@v0.1.0` |
| Release notes | [CHANGELOG.md](CHANGELOG.md) |

## Open rows

- **R27** — rebuild `coag.cli` on aorte (scoped with AORT-1 in issue #5). `todo`.
- **R28** — thrombin for CLI error reporting. `todo`, after R27.

Everything else on [ROADMAP.md](ROADMAP.md) is `done`.

## Known limits

- Native coverage guidance is a proposal ([docs/upstream/0001-native-edge-map.md](docs/upstream/0001-native-edge-map.md)); `coag.cov.native_available()` is `false`, campaigns are VM-only.
- WASM execution is unavailable with the current toolchain linker; the engine tuple names `wasm` and `native` as deferred.
- DPOR observes only coag's owned primitives (`Cell`, `Chan`, `Lock`).
- The G2 scaling gate skips with a diagnostic on a heavily loaded host; the threshold was never lowered.
- `pkg/tui` is not wired (plain-text report frame); native traps cannot be caught in pure Blood (ADR-007).
