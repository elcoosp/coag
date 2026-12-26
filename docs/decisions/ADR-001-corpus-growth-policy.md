# ADR-001 — corpus growth policy (R1)

Status: accepted · 2026-12-25 · row R1 (lane `corpus`) · consumers: `coag.campaign`, `coag.fit`,
`coag.gram`, `coag.cli.api`, `coag.examples`, `coag.gates` (read-only through `coag.corpus`).

## Context

`coag.corpus` is the persistent, content-addressed corpus of ARCHITECTURE §5.1/§6.1. A campaign can
grow it without bound, so the repository needs one rule for what is committed and what is regenerated,
and the §6.1 skeletons need a few concrete type shapes that the signatures name but do not define.

## Decision

1. **The store is a cache, not a fixture.** `.coag/corpus/seg-NNNN.cog` is regenerated and never
   committed (`.gitignore` already ignores `.coag/`). Committed fixtures live with their owner
   (ARCHITECTURE §3); a committed corpus fixture is only the small pinned promoted set, and a gate
   that needs a large corpus generates it deterministically in the test (`std.rand.seeded`), as G1
   does (600 records, seed `0xC0A9_0001`).
2. **Promotion is an explicit line.** A promoted failure is written as a `regress:` line carrying the
   `bt1_` token from `std.tape.replay_token` (`coag.corpus.regress_line`, `append_regress`). Nothing
   else copies a witness into a fixture, and no token is formatted by hand.
3. **Growth is bounded.** `Options.max_entries` caps the store; a `put` past the cap fails
   `Error.Full` instead of silently dropping records. Frames stay append-only; `Store.open` verifies
   every CRC and fails closed with `Error.Corrupt` without truncating the file.
4. **Concrete shapes named by §6.1.**
   - `EdgeBucket { pub slot: u32, pub bucket: u8 }`.
   - `Slots { pub slots: Vec<u32> }`; empty means every slot present in the store. `minimise` covers
     `(slot, bucket)` pairs restricted to those slots (stronger than slot-only cover, so bucket-class
     coverage is preserved).
   - `Minimised { pub kept: Vec<Id>, pub covered: Vec<u32>, pub headroom: f64 }`; `kept` is sorted by
     content id, `headroom` is the fraction of records removed.
   - `TopSig { pub slots: Vec<u32> }`: sorted unique lowest 8 edge slots, built by `top_sig(edges)`.
     `duplicates` / `kept` take the `u64` stored in `Record.failure` as the `FailureId` component
     (the upstream `verify.FailureId` stays the verdict-side type; the record keeps its 64-bit key).
5. **Elaborations of §6.1 signatures.** `Store.put` carries `needs { std.sys.Fs }` because it appends
   a frame (the skeleton omitted it), and `Store.ids` returns an owned `Vec<Id>` because the sorted
   list cannot be a view into the store. `Store.get` remains `Option<view Record>`.
6. **COG1 span wire is §5.1 verbatim.** The body stores `(len_slot, start)` only; `decode` reconstructs
   `Span { len_slot, start, end: start }`. Preserving `Span.end` would need a wire change, out of
   scope for R1.
7. **Content id is BLAKE3 over the body only**, excluding the 16-byte header. `encode` returns the full
   record (header + body); frames store those bytes.

## Consequences

- Corpus growth cannot leak into git history; a reproducible failure enters the repository only via a
  promoted `regress:` line.
- The `minimise` result preserves every `(slot, bucket)` pair present in the input, so it can be used
  directly by the campaign and coverage lanes without rechecking bucket classes.
- `Span.end` is informational after a COG1 round-trip until a future wire-format ADR extends §5.1.
