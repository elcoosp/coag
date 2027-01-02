# ADR-028 — `coag.campaign.Ctx` is renamed to `coag.campaign.Context`

- Status: accepted (R116)
- Date: 2027-01-02
- Invariant: CAM-01 (API list updated)
- Consumers: every `Target.run` implementation (`coag.campaign`, `coag.gram`, `coag.cli`,
  `coag.examples`, the gates and the `ci/consumer` crate)

## Context

The one lint advice left in the tree was a naming one: `coag.campaign.Ctx` ended with `Ctx`, and
`blood lint` asks for the spelled-out name. It had been carried as a known pre-existing finding
for several waves; every `blood lint` run printed it, so a genuinely new advice could hide behind
it.

## Decision

Rename the public struct `coag.campaign.Ctx` to `coag.campaign.Context` (same three fields:
`worker`, `iteration`, `seed`), and update every consumer: the library, the gates, the examples,
the CI consumer crate, `README.md`, `docs/consuming.md` and `SPEC.md`; `inv.json`'s CAM-01 API
list follows the new name. Historical ADRs keep the old name as written history.

## Consequences

- `blood lint` now reports `0 lint findings` — the baseline is clean, so a new advice is visible
  immediately.
- No behaviour change: the struct is the same and the rename is mechanical across 38 `.blood`
  files plus the docs.
