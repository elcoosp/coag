# ADR-030 — the scheduler's witness-history client id is bounded by a fibre cap

- Status: accepted (R119)
- Date: 2027-01-02
- Invariant: SCH-07 (tier T2)
- Consumers: `coag.sched` (`Sched.fork`, `Sched.begin`, `HistCall`, `client_id`), gates G104, G119

## Context

`Sched.begin` records the witness-history call's `client` field as `tid.to_u16()` while the
scheduler hands out fibre ids as `u64`. Past 65,535 client fibres the narrowing truncates and two
fibres alias in the linearizability history — the same class of silent narrowing COR-10 closed on
the COG1 side.

## Decision

1. `coag.sched.MAX_CLIENTS = 65535` is the largest client-fibre count; `Core.new_fork` refuses a
   fork at the cap (it returns 0, and `Sched.fork`'s existing `child != 0` guard means the body
   does not run).
2. `coag.sched.client_id(tid: u64) -> Option<u16>` is the total mapping: `Some(tid.to_u16())` for
   `1..=MAX_CLIENTS`, `None` for 0 and past the cap. `Sched.begin` records
   `client_id(tid)` (0 when `None`, which the cap makes unreachable).

## Consequences

- No u16 client id aliases: `client_id` is injective over the whole u16 domain (gate G119
  enumerates tid 0..=65,536).
- A schedule with more than 65,535 client fibres now refuses the extra fork rather than
  corrupting its history; the cap is pinned in source by gate G119.
- The 65,536-fibre schedule itself is not constructed in a test (it is beyond a bounded model);
  the cap's behaviour beyond the boundary is a structural pin only.
