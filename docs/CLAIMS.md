# Claims

Every public claim in the README points at a measurement committed in this repository.

| Claim | Measurement | Evidence |
| --- | --- | --- |
| Corpus minimisation keeps coverage and drops 80% of the corpus | 600 records → 122 kept, equal (slot, bucket) pairs | [evidence/G1.md](../evidence/G1.md) |
| Parallel campaigns scale with workers | 70,043 → 326,336 exec/s from 1 to 8 workers (466%) | [evidence/G12.md](../evidence/G12.md) |
| Witnesses replay serially | 1203 / 1203 strict replays reproduced the `FailureId` | [evidence/G2.md](../evidence/G2.md) |
| PCT finds the KV lost-update race | found in 80 steps, oracle-confirmed, shrunk to 12 frames | [evidence/G3.md](../evidence/G3.md) |
| DPOR explores fewer complete interleavings | 16 complete vs 64 budget-spent for PCT | [evidence/G3b.md](../evidence/G3b.md) |
| `.Fast` beats `.Explore` | 109 vs 106 bucket classes across 3 seeds | [evidence/G5.md](../evidence/G5.md) |
| Grammar witnesses shrink | 715 bytes → 2 bytes, 23 shrink steps | [evidence/G16.md](../evidence/G16.md) |
| Ratchet fails on a coverage drop | drop 7181 → 7139 → `Regress { field: "edges" }`, exit 1 | [evidence/G7.md](../evidence/G7.md) |
| Gate suite | 180 gate tests (`-k 'gate G'`) + 5 meta-gates (`-k 'meta M'`) | [evidence/](../evidence/) |
| Zero `unsafe` | no `unsafe` token in any `*.blood` file | `rg -n 'unsafe' --glob '*.blood'` returns nothing |
| Determinism | same seed → same witness and failure set at workers 1/4/8 | [evidence/M11.md](../evidence/M11.md) |

## How to re-run a claim

```sh
blood load .
blood test -k 'gate G'        # every gate
blood test -k 'meta M'        # meta-gates M1..M5
```

Each gate's raw output tail and the numbers it asserts are in its `evidence/G<n>.md` file.

## What is not claimed

- Native coverage guidance is a proposal ([docs/upstream/0001-native-edge-map.md](upstream/0001-native-edge-map.md)); no native throughput number is claimed.
- WASM execution is unavailable with the current toolchain linker.
- DPOR covers only coag's owned primitives (`Cell`, `Chan`, `Lock`).
