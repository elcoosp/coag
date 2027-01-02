# ADR-025 — `EdgeMap.finish` leaves the novelty set sorted

- Status: accepted
- Row: R96 (coverage)
- Date: 2027-01-02
- Amends: the `coag.cov.EdgeMap.finish` / `EdgeMap.novel_slots` contract in ARCHITECTURE §6
- Consumers: `coag.campaign` (which consumes the sorted-novelty contract through the `commit_*`
  paths and its own sort, never through `finish`), the `coag.cov` tests, gates G4, G29, G42, G90
  and G96.

## Context

Invariant COV-03 stated that `begin`/`finish` yields the sorted novelty set, and `SPEC.md` defines a
record's edge field as a sorted novelty set. The implementation pushed each risen slot in `touched`
order and never sorted, so two in-map slots touched as `touch(1)` then `touch(0)` came back as
`[1, 0]`. The campaign masked this by sorting `novel_slots` itself before writing the record; a
direct caller of `EdgeMap.finish` had no such guarantee.

## Decision

`EdgeMap.finish` sorts its novelty buffer in place after folding the run:

```blood
std.slice.sort_u32(mut m.novel)
```

`novel_slots` is therefore the ascending novelty set for every caller, matching COV-03 and the
COG1 record's `edges` field. The sort runs in place on the buffer `EdgeMap.new` allocated and moves
no buffer; `std.slice.sort_u32` is a radix sort that uses stack scratch for small inputs and falls
back to heap scratch above ~16 K elements, so a novelty set that large can allocate transiently.
The campaign's per-candidate novelty sets are far below that size.

## Consequences

- `EdgeMap.novel_slots` is ascending after `finish`. The campaign keeps its own sort: it guards the
  `commit_*` paths, which still fill `novel_slots` in `touched` order, and it is idempotent on the
  now-sorted `finish` output.
- `coag.cov` gains gate G96, a T2 enumeration of the lifecycle over every operation sequence of
  length up to three (585 sequences on a two-slot alphabet plus one out-of-map slot), with the
  sorted novelty set pinned against an independent two-slot model.
- COV-03 rises from T4 to T2.
