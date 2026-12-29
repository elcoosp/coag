# ADR-016 — batched corpus store append (`Store.put_many`)

- Status: accepted
- Row: R36 (real-disk persistence benchmark and append hotspot)
- Date: 2026-12-29
- Consumers: `coag.corpus`, `coag.campaign`
- Amends: ARCHITECTURE §6.1, SPEC §3

## Context

`Store.put` opened, wrote and closed the active segment once per novel record. On the real
filesystem (`std.sys.SystemFs`) that open/write/close triad dominated the persistence path: 30
novel records cost ~0.9 ms per store round in a `blood profile` timing run. A framed COG1 record
(`length + CRC32C + body`) is self-delimiting, so consecutive frames can share one append without
changing the on-disk format or the fail-closed `Store.open` scan.

## Decisions

1. Add `pub fn coag.corpus.Store.put_many(mut s: Store, rs: [Record]) -> u64 needs { std.sys.Fs }
   fails { Error }`. It encodes and CRC-frames every novel record of `rs` into one buffer, appends
   that buffer once to the active `seg-NNNN.cog`, then updates the record/id lists and returns the
   number of records stored.
2. Duplicate bodies (already in the store or repeated inside the same batch) are skipped; a batch
   that would exceed `max_entries` fails `Error.Full` before anything is written; an oversized
   record still fails `Error.Corrupt`. A record written through `put_many` is byte-identical on
   disk to one written by `put`, so `Store.open`'s CRC32C fail-closed scan and every stored-id
   guarantee are unchanged.
3. `coag.campaign` buffers the novel non-failure records of a round and flushes them once through
   `put_many`. Failure records still go through the dedup path (`Store.kept` + `Store.put`) after
   flushing any pending batch, so dedup sees every earlier record. If a batch fails, the
   coordinator falls back to per-record `put` so the cap and idempotence behaviour is identical.
4. `Store.put` remains the single-record API with its existing contract.
