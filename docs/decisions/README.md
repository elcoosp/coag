# coag — architecture decision records

One-line index of the accepted decisions, built from the files in this directory. File names are
stable (cited by code and evidence); a later ADR amends an earlier one with a note in its header,
never by renaming a file.

| ADR | Title | Status | Row |
|---|---|---|---|
| [ADR-001](ADR-001-corpus-growth-policy.md) | corpus growth policy (R1) | accepted | R1 (corpus) |
| [ADR-002](ADR-002-parity.md) | Cross-engine coverage parity is bucket-class novelty, not raw slot ids | accepted | R4 (cov) |
| [ADR-003](ADR-003-watermark-normalisation.md) | semantic fitness units and watermark normalisation | accepted | R5 (fit) |
| [ADR-004](ADR-004-history-builder.md) | who builds witness histories for linearizability | accepted | R3 (sched) |
| [ADR-005](ADR-005-grammar-reuse.md) | `pkg/grammar` reuse decision for `coag.gram` | accepted | R6 (gram) |
| [ADR-006](ADR-006-ledger-retention-and-report-inputs.md) | Ledger retention and `coag.report` inputs | accepted | R7 (report) |
| [ADR-007](ADR-007-campaign-driver-and-traps.md) | `coag.campaign` driver contract clarifications and native trap handling | accepted | R2 (campaign) |
| [ADR-008](ADR-008-campaign-target-trait.md) | `coag.campaign.Target` is a static-dispatch trait, not a `fn` pointer field | accepted | R2 (campaign) |
| [ADR-009](ADR-009-differential-engine-tuple.md) | Engine identifier tuple and the differential verdict contract | accepted | R8 (cov) |
| [ADR-010](ADR-010-dpor-exploration.md) | DPOR exploration over owned primitives (`Mode.Dpor`) | accepted | R3b (sched) |
| [ADR-011](ADR-011-campaign-integration.md) | `coag.campaign` integration: fitness schedule, deterministic rounds, ledger output | accepted | R9 (campaign) |
| [ADR-012](ADR-012-campaign-simhost-wiring.md) | `coag.campaign` per-trial `std.sim.SimHost` wiring | accepted | R14 (campaign) |
| [ADR-013](ADR-013-race-campaign.md) | race campaigns: seeded exploration with oracle-confirmed, deduplicated witnesses | accepted | R15 (sched) |
| [ADR-014](ADR-014-grammar-campaign-adapter.md) | grammar campaign adapter: a `Check` trait and a shrinking wrapper | accepted | R16 (gram) |
| [ADR-015](ADR-015-security-hardening.md) | security hardening for untrusted inputs: grammar `Limit` variant and bounded parsers | accepted | R29 (security) |
| [ADR-016](ADR-016-put-many.md) | batched corpus store append (`Store.put_many`) | accepted | R36 (corpus/report) |
| [ADR-017](ADR-017-coordinator-overhead-fast-paths.md) | coordinator-overhead fast paths (`EdgeMap.commit_bucket`, `mutate_draws`, `Store.bytes`) | accepted | R42 (campaign) |
| [ADR-018](ADR-018-overhead2-fast-paths.md) | second coordinator-overhead pass (`Fit.record_hits`, `Fit.next_at`, `EdgeMap.commit_uniform_slots`) | accepted | R43 (campaign) |
| [ADR-019](ADR-019-overhead3-fast-paths.md) | third coordinator-overhead pass (`EdgeMap.commit_edges`, store index/fingerprint, `Fit.plan_round`) | accepted | R44 (campaign) |
| [ADR-021](ADR-021-pooled-target-execution.md) | pooled `Target` execution: caller-owned edge and scratch buffers | accepted | R48 (campaign) |
| [ADR-022](ADR-022-fast-tape.md) | coag-owned fast tape behind an additive `Target` opt-in (experiment) | experiment | R49 (campaign) |
| [ADR-023](ADR-023-pooled-failure-slot.md) | pooled failure slot: `ExecPool.failure`, bulk edge append, direct arena `used_append` | accepted | R68 (campaign) |
| [ADR-024](ADR-024-encode-fails-closed.md) | COG1 encoders fail closed on an out-of-width record (`fits_widths`, `encode`/`encode_into`/`record_id` gain `fails { Error }`) | accepted | R76 (corpus) |
| [ADR-025](ADR-025-sorted-novelty.md) | `EdgeMap.finish` leaves the novelty set sorted (`novel_slots` ascending) | accepted | R96 (cov) |
| [ADR-026](ADR-026-encode-into-fails-full.md) | `encode_into` fails `Error.Full` on a short buffer and carries `@budget(max_heap_allocs: 0)` on its public body | accepted | R113 (corpus) |
| [ADR-027](ADR-027-cor-09-target-t2.md) | COR-09 target corrected from T0 to T2; bounded-count newtype recorded as planned R117 (superseded by ADR-029) | accepted | R115 (corpus) |
| [ADR-028](ADR-028-context-rename.md) | `coag.campaign.Ctx` renamed to `coag.campaign.Context` | accepted | R116 (campaign) |
| [ADR-029](ADR-029-width-witness.md) | COG1 count widths enforced by a `WidthOk` witness on the private writer | accepted | R117 (corpus) |
| [ADR-030](ADR-030-sched-client-cap.md) | scheduler witness-history client id bounded by a 65,535-fibre cap | accepted | R119 (sched) |
