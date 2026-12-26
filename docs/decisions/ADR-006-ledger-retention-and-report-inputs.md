# ADR-006 — Ledger retention and `coag.report` inputs

Status: accepted (R7) · consumers: `coag.report`, `coag.campaign` (ledger), `coag.cli.api`
(ratchet), `coag.examples`, CI ratchet · related: `ARCHITECTURE.md` §5.2, §6.7, §11 item 6.

## Context

ARCHITECTURE §11 item 6 asks whether a campaign ledger is one file per campaign per CI run or a
rolling last-N. R7 also has to settle two shape questions left open by §6.7:

- §6.7 sketches `sarif(Run)` and `render(Run) -> TuiFrame`, but `coag.campaign.Run` (R2) does not
  exist yet and `pkg/tui` is not reachable from the installed package store.
- §5.2 fixes the ledger line (`schema_version: 1`, `edges`, `edge_buckets`, `milestones`, ...) as
  scalar totals, while §6.7 describes the ratchet as comparing a "bucket histogram" and "milestone
  set" lexicographically.

## Decision

1. **Retention: one append-only ledger per campaign per CI run** —
   `ledger/<campaign>.jsonl`, one JSON object per line (`coag.report.append`). A CI run appends one
   line per campaign; the ledger is never rewritten in place. The ratchet grades the **last**
   non-empty line of each file (`ratchet(baseline, current)`) or explicit 0-based line indexes
   (`ratchet_at`). Rotating or dropping old CI files is the CI's policy, outside the library.
2. **Ledger input stands in for `Run`** — `sarif(Entry)` and `render(Entry)` take the §5.2 ledger
   entry: it already carries `campaign`, `verdict`, and the failure list, so no second run model is
   invented. `coag.campaign.Run` carries `ledger: coag.report.Entry` (ADR-011), built on the
   campaign side; nothing in `coag.report` changed.
3. **Ratchet compares the ledger scalars lexicographically** — `(edges, edge_buckets, milestones)`.
   `edge_buckets` and `milestones` are the §5.2 totals; any drop returns `Verdict.Regress`, whose
   `exit_code` is `1`. Equal or larger is `Verdict.Pass` (exit code `0`).
4. **TUI frame is plain text for now** — `pkg/tui` exists in the upstream source tree
   (`~/.capy/work/blood-ref/pkg/tui`) but `blood pkg info tui` reports it is not in the installed
   package store, and adding it would pull a `.Env`/terminal-FFI dependency chain the workspace
   cannot fetch. `render(Entry) -> Frame` therefore emits a deterministic 16-row plain-text frame
   (golden `report/fixtures/frame_golden.txt`); the `TuiFrame` binding is deferred until `tui` is
   published. The frame shape is the snapshot the gate compares.

## Consequences

- Ledger files are append-only audit logs; a CI job can keep the file across runs and the ratchet
  still compares against the baseline run's last line.
- `coag.report` depends only on `std` (no `pkg/tui`, no `pkg/verify`).
- The `bt1_` token in SARIF `properties.token` is whatever the ledger recorded; `coag.report`
  never formats or validates tokens by hand (`std.tape.replay_token` owns them).
