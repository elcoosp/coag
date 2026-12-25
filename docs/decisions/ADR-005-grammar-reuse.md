# ADR-005 — `pkg/grammar` reuse decision for `coag.gram`

- Status: accepted
- Date: 2026-12-25
- Row: R6 (`coag.gram`)
- Consumers: none outside `coag.gram`

## Context

ARCHITECTURE.md §6.6 asks `coag.gram.Grammar` to reuse `pkg/grammar`'s EBNF types when they are
public enough to depend on, and to carry a small EBNF reader for the subset it needs otherwise.

## Finding

Upstream `pkg/grammar` (checked at Blood v0.0.23, `~/.capy/work/blood-ref/pkg/grammar`) is a
constrained-decoding engine:

- `pkg/grammar/package.blood` declares `ffi: Ffi { symbols: ["bg_*"] }`; the package's public
  surface is the C11 ABI wrapper (`bg_compile_ebnf`, `bg_compile_ebnf_ex` and the opaque
  `Matcher`/`CompiledGrammar` handles).
- Its EBNF compiler (`ebnf.blood`, `ebnf/*.blood`, `types.blood`) has **no public EBNF node types**
  — its definitions are private to the package, and it lowers EBNF directly into a token-mast
  instruction program over a vocabulary handle.
- That model answers "which tokens may come next" for a decoder; it has no public AST a
  derivation generator could walk and no tape-driven generator.

## Decision

`coag.gram` does not depend on `pkg/grammar`. It carries a small, pure-Blood EBNF reader for the
documented subset (`Alternatives | sequence | repetition * + ? | groups | literal strings |
char classes`, first production is the start rule; see `coag.gram.Grammar.parse` for the exact
meta-grammar). Derivation walks the compiler's own arena and emits bytes from `std.Tape` draws.

This keeps the `coag.gram` package at `caps: []`, with no FFI and no C library dependency, and
lets `Tape.mark` spans mark repeat iterations directly (the upstream matcher has no spans).

## Consequences

- The supported EBNF subset is documented in `gram/gram.blood` and `gram/README.md`; anything
  outside it (imports, lookahead, weighted choices) is rejected with `coag.gram.Error.Syntax`
  rather than silently approximated.
- No parser generator and no regex engine are introduced.
