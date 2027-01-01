# ADR-024 — COG1 encoders fail closed on an out-of-width record

- Status: accepted
- Row: R76 (corpus)
- Date: 2027-01-01
- Amends: the `coag.corpus.encode` / `encode_into` / `record_id` contract in ARCHITECTURE §6
- Consumers: `coag.corpus.Store.put`, `Store.put_many`, `coag.cli.api` (`ids_bytes` now uses
  `encoded_len`), the corpus tests, and gates G1, G17, G31, G32, G42, G55, M4.

## Context

Audit finding F-01 (PROOF_HOLES §6) recorded that `encode` and `encode_into` were total
functions that silently truncated a count which did not fit its COG1 field width
(`draws` in `u32`, `spans`/`tags`/`edges` in `u16`). Only `Store.put` and `Store.put_many`
validated the widths, with the same four-clause condition copied into both, and with the
message `record exceeds COG1 field width`. Calling `encode` directly on an over-wide record
wrote bytes that decode to a different record; the invariant COR-01 had to be scoped to
"records within the COG1 field widths" to stay true.

## Decision

The width check moves into the encoder and is shared:

```blood
pub fn coag.corpus.fits_widths(view Record) -> bool
pub fn coag.corpus.encode(Record) -> Vec<u8> fails { Error }
pub fn coag.corpus.encode_into(Record, mut out: std.bytes.Bytes) -> u64 fails { Error }
pub fn coag.corpus.record_id(Record) -> Id fails { Error }
```

`encode_into` checks `fits_widths` before writing a single byte and fails with
`Error.Corrupt { at: 0, why: "record exceeds COG1 field width" }`; `encode` propagates it and
`record_id` with it. `Store.put` and `Store.put_many` drop their duplicated guards and let the
encoder refuse. `Error.Corrupt` is used rather than a new variant: it is the failure the store
already reported for the same condition, so no consumer sees a new error shape.

The invariant registry gains COR-09 (gate G76), and SPEC §2.2 records the refusal.

## Consequences

- A truncated count can no longer be written by any encoder path.
- `encode`, `encode_into` and `record_id` are now fallible; every call site uses `?` inside a
  `fails { coag.corpus.Error }` function or a test block.
- The zero-allocation `@budget(max_heap_allocs: 0)` wrappers keep their guarantee: the guard is
  four length comparisons on a view.
- `coag.cli.api.ids_bytes` stops encoding a copy of every record to measure its length and uses
  `coag.corpus.encoded_len`, which no longer needs to fail.
