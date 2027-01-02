# ADR-026 — `encode_into` fails `Error.Full` on a short buffer and is allocation-free by contract

- Status: accepted (R113)
- Date: 2027-01-02
- Invariant: COR-07 (tier T0)
- Consumers: `coag.corpus` (`encode`, `Store.put_many`), `coag.cli`, gates G1 and G113

## Context

`coag.corpus.encode_into(r, out)` appended the COG1 encoding to a caller `std.bytes.Bytes` and
grew that buffer when it had too little capacity. The zero-allocation property COR-07 therefore
held only when the caller happened to size the buffer, and was pinned by a private `@budget`
wrapper in gate G1 instead of on the public body (the row's target was T0: "the direct `@budget`
annotation").

## Decision

`encode_into` is allocation-free by construction:

1. It checks `out.cap() - out.len() >= coag.corpus.encoded_len(r)` after the width check and before
   writing a single byte.
2. When the buffer is short it fails `coag.corpus.Error.Full`, writing nothing.
3. The public body carries `@budget(max_heap_allocs: 0)`; the width check keeps `Error.Corrupt`
   first so an out-of-width record is still refused as corrupt.

Callers that need a growing buffer allocate the capacity they need first: `encode` already
reserves enough (`64 + 8 draws + 5 edges + 8 tags + 8 spans >= encoded_len`), and `Store.put_many`
now reserves `encoded_len(r)` before each record.

## Consequences

- A caller that passes a tight buffer gets a named `Error.Full` instead of a silent reallocation;
  no byte is written on the refusal path.
- The zero-allocation property is enforced by the compiler annotation on the public function: any
  allocation inside the body traps (`heap_budget_exceeded`) on every call, in every test.
- New gate G113 pins the boundary: every record of a bounded family encodes into an
  exactly-sized buffer, fails `Error.Full` with the buffer untouched when it is one byte short, and
  an out-of-width record still fails `Error.Corrupt` before the capacity check.
