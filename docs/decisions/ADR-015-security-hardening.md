# ADR-015 — security hardening for untrusted inputs

- Date: 2026-12-28
- Status: accepted
- Row: R29 (security)
- Consumers: `coag.corpus`, `coag.gram`, `coag.report`, `coag.cov`, `coag.campaign`, `coag.cli.api`

## Context

coag parses or decodes bytes and strings it does not control: on-disk COG1 corpus frames, EBNF
grammar text, ledger JSONL lines, `bt1_` replay tokens, CLI arguments, and the edge vectors and
failure detail strings a `coag.campaign.Target` returns. The R29 audit found reachable traps and
unbounded-work paths in those inputs (see `docs/SECURITY-AUDIT.md` and `evidence/G29.md`).

## Decision

Add one named failure variant so the EBNF reader can reject inputs that exceed its resource
bounds instead of crashing or silently doing unbounded work:

```blood
pub enum coag.gram.Error {
    Empty,
    Syntax { at: u64 },
    Duplicate { at: u64 },
    UnknownRule { at: u64 },
    Unproductive { at: u64 },
    Limit { at: u64 },        // new in R29
}
```

The reader enforces documented bounds and reports `Limit` at the source offset where the bound was
crossed:

- parse nesting depth at most `MAX_PARSE_DEPTH` (private, 64);
- at most `MAX_GRAMMAR_RULES` rules (private, 1024) and `MAX_GRAMMAR_NODES` expression nodes
  (private, 4096);
- the shortest (minimal) derivation of any node at most `MAX_MINIMAL_BYTES` bytes (private, 4096);
- `coag.gram.dir` clamps its caller-supplied `max_depth` to the public `coag.gram.MAX_DERIVE_DEPTH`
  (64) and bounds the derivation by the public `coag.gram.MAX_DERIVE_NODES` (200000) node visits
  and `coag.gram.MAX_DERIVED_BYTES` (1048576) output bytes. A hostile grammar that exhausts either
  budget yields a bounded (possibly truncated) prefix instead of exhausting memory or stack.

No other public signature changes. The remaining R29 fixes are defensive changes inside existing
contracts, so every affected path keeps returning an existing named `Error` variant:

- `coag.corpus.decode` rejects spans whose `len_slot` or `start` is past the decoded draw count with
  `Error.Corrupt`.
- `coag.corpus.Store.open` rejects a segment list that would overflow the `u32` segment counter with
  `Error.Corrupt`; `Store.put` rejects a record whose field counts do not fit the COG1 fixed widths
  (draws `u32`, spans/tags/edges `u16`) with `Error.Corrupt` instead of writing a frame that cannot
  decode.
- `coag.cov.EdgeMap.touch`/`add` ignore slots at or past `EDGE_SLOTS` (the 64 KiB map) instead of
  indexing out of bounds; `coag.campaign` normalises target-returned edge vectors to the map range,
  deduplicates them in bounded time, and drops bucket-0 entries before they reach the coordinator.
- `coag.report.render` truncates frame rows at a UTF-8 character boundary instead of trapping on a
  multibyte witness/campaign string; JSON/SARIF output continues to use `std.json` escaping.
