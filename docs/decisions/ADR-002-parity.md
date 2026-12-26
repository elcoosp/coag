# ADR-002 — Cross-engine coverage parity is bucket-class novelty, not raw slot ids

Status: accepted (R4) · consumers: `coag.cov`, `coag.fit`, `coag.corpus` (`edges`), `coag.campaign`,
`coag.report` (edge totals) · related: `docs/upstream/0001-native-edge-map.md`, `ARCHITECTURE.md`
§6.4/§11 · amended by: ADR-006 (ratchet compares the scalar ledger totals).

## Context

`coag.cov` reads edge coverage from two engines once the upstream pass lands:

- the BIR VM's `EdgeCoverage` (`compiler/eval/coverage.blood`), whose slots come from
  `edge_loc(func, bb)` over BIR function/block ids;
- LLVM-instrumented native code, whose blocks are a different CFG over the same source.

Both write the same 64 KiB `u8` map and use the same `edge_slot(prev, next) = ((prev >> 1) ^ next) &
0xFFFF` and the same bucket classes `0,1,2,3,4–7,8–15,16–31,32–127,128+`. But the inputs to
`edge_slot` are per-engine block locations, so the same source edge can land in different slots on
VM and native. Comparing raw slot ids across engines would produce false novelty (an engine change
looks like new coverage) and miss real regressions (an edge that moved slot).

## Decision

Parity between engines is defined on observable quantities over the same recorded corpus and input
sequence, never on raw slot ids:

1. **newly covered edge count** — slots whose bucket class rose in a run (and the total across runs);
2. **bucket histogram** — those newly covered edges counted over the nine bucket classes;
3. **semantic milestone set** — source-level `coverage_site_id(func, bb)` (`function << 32 | block`),
   which is engine-independent and must match exactly.

Within one engine, `bucket`, `slot`, the saturating counter and the `finish` rule are byte-for-byte
identical to `compiler/eval/coverage.blood`, pinned by golden vectors (`cov/fixtures/golden.txt`,
gate G4). Slots are still what a corpus record stores in its `edges` field (a sorted novelty set of
`(slot, bucket)`): the comparison is per engine, and cross-engine comparisons use the three items
above.

Raw slot ids are compared only within the same engine/build; a corpus grown on one engine is not
re-graded against another engine's slot ids.

## Consequences

- `coag.fit` scores edge novelty from the engine it is running on; the semantic watermark signal is
  the cross-engine half and is always available.
- Gate G4 checks the VM side of this definition against the golden corpus today and records the
  native side as absent (`native_available() == false`, ratio unmeasured). When the pass lands, the
  same gate can drive both probes over the recorded corpus and compare the two counts/histograms.
- `coag.report`'s ratchet compares `(edges, bucket histogram, milestone set)` lexicographically
  across ledgers, never raw cross-engine slot sets.
- `coag.corpus.Record.edges` remains a sorted `(slot, bucket)` list; consumers must not interpret a
  slot id from one engine as meaningful on another.
