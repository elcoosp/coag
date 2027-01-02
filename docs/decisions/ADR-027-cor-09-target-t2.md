# ADR-027 — COR-09's target is corrected from T0 to T2

- Status: accepted (R115); superseded by ADR-029 (R117, COR-09 raised to T0)
- Date: 2027-01-02
- Invariant: COR-09 (tier T2, target T2)
- Follow-up: R117 (bounded-count newtypes on `coag.corpus.Record`) in `ROADMAP.md`

## Context

COR-09 — every COG1 encoder path refuses an out-of-width record with `Error.Corrupt` and writes
nothing — is enforced at T2 by gate G88 (128-record boundary enumeration over the u16 counts) and
by gate G76 (write-nothing / no store growth on refusal). Its registry target was T0.

The T0 statement is a dependent count type: the COG1 wire format bounds the counts (`draws` in
u32, `spans`/`tags`/`edges` in u16), but `coag.corpus.Record` carries them as four public `Vec`
fields, so a record can be built at any width and the encoder's `fits_widths` predicate is a
runtime check.

## Measured blast radius of the T0 route

A bounded-count newtype on `Record` (as directed in R114's ruling) was scoped before touching
code:

- `coag.corpus.Record { ... }` literals appear **82 times in 34 files**, 31 of them gate files
  (every gate that builds a corpus fixture).
- Direct `.draws` / `.spans` / `.tags` / `.edges` accesses run into the hundreds across the
  library (`corpus`, `campaign`, `fit`, `cli`) and the gates.
- Converting the four fields means touching the encoder/decoder, `Store`, `fit.record_score`, the
  CLI and every gate fixture in one change — a data-model wave, not a wave's tail.

## Decision

COR-09's target is corrected to **T2**, the tier it is actually enforced at: no row may sit
below its own target, and the registry must not claim a tier the data model cannot yet reach. The
type-level guarantee is not dropped: the bounded-count newtype is recorded as planned row **R117**
in `ROADMAP.md`, with the blast-radius measurement above.

## Consequences

- The registry has no row below its target: 9 T0 / 33 T2 / 5 T4 of 47.
- COR-09 stays T2 with gate G88 as its artifact and gate G76 keeping the refusal-path pins.
- R117, if scheduled, moves the width into the construction of the count types; the invariant then
  moves to T0 and this ADR is superseded.
