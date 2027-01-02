# ADR-029 — COG1 count widths are enforced by a `WidthOk` witness on the private writer

- Status: accepted (R117)
- Date: 2027-01-02
- Invariant: COR-09 (tier T0)
- Consumers: `coag.corpus` (`encode`, `encode_into`, `record_id`, `Store.put`), gates G76, G88, G113, G117

## Context

COR-09 was enforced at T2: every COG1 encoder path calls `fits_widths` before writing, so an
out-of-width record fails `Error.Corrupt` and nothing is written. Its T0 statement is a
construction argument: the count narrowing (`to_u32` for draws, `to_u16` for spans/tags/edges)
may only be reached for records whose counts fit.

The R115 scoping considered newtyping the four `Record` count fields (`Draws`, `Spans`, `Tags`,
`Edges`). That changes 82 `Record` literals across 34 files (31 gate files) plus hundreds of
field accesses, and it needs ownership moves through `encode`/`encode_into` that the read-borrow
signature and the `@budget(max_heap_allocs: 0)` contract (COR-07) forbid.

## Decision

Enforce the width with a typed witness instead of newtyping the fields:

- `coag.corpus.WidthOk` (`@derive(Copy)`) has a private field and exactly one constructor:
  `coag.corpus.Record.checked(r: view Record) -> WidthOk fails { Error }`, which fails
  `Error.Corrupt` past a wire width.
- The COG1 writer `priv fn write_cog1(r: view Record, ok: WidthOk, mut out: std.bytes.Bytes)`
  is private and requires the witness; it is the only place in `corpus/corpus.blood` that narrows
  a record count (`to_u32` / `to_u16`).
- `encode_into` calls `Record.checked` before the capacity check and then the writer; `encode`,
  `record_id` and `Store.put` reach the writer only through `encode_into`.

Gate G117 pins both halves: the source structure (private witness, private writer, narrowings
nowhere else) and the boundary (65536 spans/tags/edges have no witness and write nothing, 65535
do).

## Consequences

- A truncated COG1 count is unrepresentable: the narrowing casts cannot be reached without a
  witness. COR-09 moves to T0.
- `Record` keeps its public `Vec` count fields (no fixture or caller changes), and
  `fits_widths` remains the single predicate behind the witness.
- A caller inside `coag.corpus` could still pair a witness with a different record; the private
  of the writer and the single call site in `encode_into` are what gate G117's structure check
  pins.
