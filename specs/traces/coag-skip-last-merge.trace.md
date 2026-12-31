# TLC counterexample: coag-skip-last-merge

- Model: `specs/coag_campaign.tla`
- Config: `specs/coag_campaign-mutant-skip-last-merge.cfg`
- Violated invariant: `MergeSeesFailure` — `Error: Invariant MergeSeesFailure is violated.`
- Steps: 7
- Generated from a TLC counterexample by `tools/tla/trace.sh` (sTLA+ v1.14.0 / TLC 2026.12.16).

| # | Action | Parameters | Changed variables (before -> after) |
|---|---|---|---|
| 1 | `Start` | w = 1 | `cur`: `{"0": 0, "1": 0}` -> `{"0": 0, "1": 2}`; `phase`: `{"0": "idle", "1": "idle"}` -> `{"0": "idle", "1": "running"}` |
| 2 | `Finish` | w = 1 | `done`: `{"0": [], "1": []}` -> `{"0": [], "1": [2]}`; `next`: `{"0": 0, "1": 2}` -> `{"0": 0, "1": 3}`; `phase`: `{"0": "idle", "1": "running"}` -> `{"0": "idle", "1": "idle"}`; `times`: `{"0": 0, "1": 0, "2": 0, "3": 0}` -> `{"0": 0, "1": 0, "2": 1, "3": 0}` |
| 3 | `Start` | w = 1 | `cur`: `{"0": 0, "1": 2}` -> `{"0": 0, "1": 3}`; `phase`: `{"0": "idle", "1": "idle"}` -> `{"0": "idle", "1": "running"}` |
| 4 | `Finish` | w = 1 | `cancelled`: `false` -> `true`; `done`: `{"0": [], "1": [2]}` -> `{"0": [], "1": [2, 3]}`; `failDone`: `{"0": [], "1": []}` -> `{"0": [], "1": [3]}`; `next`: `{"0": 0, "1": 3}` -> `{"0": 0, "1": 4}`; `phase`: `{"0": "idle", "1": "running"}` -> `{"0": "idle", "1": "idle"}`; `times`: `{"0": 0, "1": 0, "2": 1, "3": 0}` -> `{"0": 0, "1": 0, "2": 1, "3": 1}` |
| 5 | `LoopExit` | w = 0 | `phase`: `{"0": "idle", "1": "idle"}` -> `{"0": "done", "1": "idle"}` |
| 6 | `LoopExit` | w = 1 | `phase`: `{"0": "done", "1": "idle"}` -> `{"0": "done", "1": "done"}` |
| 7 | `Merge` | — | `merged`: `false` -> `true` |
