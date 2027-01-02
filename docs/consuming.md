# Consuming coag from another repository

coag is consumed **from GitHub**, not from a local clone: `blood pkg add` resolves the tag or
commit SHA you name, locks it in `package.lock`, and pinning is the ref you pass.

Everything below was verified from an empty directory with Blood 0.0.25 against the commit
that carries this file (`ci/consumer/` is the exact fixture the `external consumer` workflow
runs; see `.github/workflows/external-consumer.yml`).

---

## The one package most consumers want: `coag.campaign`

`coag.campaign` is the campaign driver. Adding it pulls `coag.corpus`, `coag.cov`, `coag.fit`,
`coag.report` and `verify` transitively, so a campaign harness needs **two** `blood pkg add` lines
(`campaign` + `verify` so your own code can name `verify.FailureId`). `sched` and `gram` are separate
lines only if you use them.

1. Declare the caps your package may hand on, and the grants for coag's transitive deps, in your
   `package.blood` of a **standalone** package, or in the **root** `workspace.blood` of a workspace
   (`Workspace { members: ["..."] grants: [ ... ] }`).
   A `grants` block in a *member's* `package.blood` is refused ("grants are approved only in the root
   workspace.blood or package.blood"); keep the `caps` on the member's own `package.blood` (they bound
   what that member may pass on) and put the `grants` in the root:

   ```blood
   Package {
       name: "my-fuzzer"
       caps: [.Clock, .Env, .Fs, .Scheduler, .Stdio]
       test_caps: [.Clock, .Env, .Fs, .Scheduler, .Stdio]
       grants: [
           Grant { via: ["coag.campaign", "coag.corpus"], caps: [.Fs] }
           Grant { via: ["coag.campaign", "coag.fit"], caps: [.Fs] }
           Grant { via: ["coag.campaign", "coag.report"], caps: [.Fs] }
       ]
   }
   ```

2. Add the dependency at a tag or a commit SHA and lock it:

   ```sh
   blood pkg add github:elcoosp/coag@v0.3.3 --path campaign --name coag.campaign --caps Clock,Env,Fs,Scheduler
   blood pkg add verify
   blood pkg add github:elcoosp/coag@v0.3.3 --path sched --name coag.sched   # optional
   blood pkg add github:elcoosp/coag@v0.3.3 --path gram --name coag.gram --caps Clock,Env,Fs,Scheduler  # optional
   blood pkg lock
   ```

   `blood pkg add` refuses to proceed when caps or grants are missing; the message prints the
   exact `Dep { … }` and `Grant { … }` lines to paste, so you can also run it bare first and copy
   its output.

3. Write a target and run it:

   ```blood
   namespace my_fuzzer

   @derive(Copy)
   priv struct HitSeven {}

   impl coag.campaign.Target for HitSeven {
       fn name() -> str { "hit-seven" }
       fn run(mut tape: std.Tape, mut ctx: coag.campaign.Context) -> coag.campaign.Coverage {
           let n: u64 = tape.uint_span(0u64, 7u64)
           if n == 7u64 {
               let id: verify.FailureId = verify.FailureId.in_suite("my_fuzzer", "hit_seven", verify.FailureKind.Custom("seven"))
               return coag.campaign.Coverage.fail(id, "n = 7")
           }
           coag.campaign.Coverage.pass()
       }
   }
   ```

   ```blood
   provide { std.sys.MemFs } {
       provide { std.sys.Clock.Live } {
           provide { std.sys.SystemEnv } {
               provide { std.tasks.Tasks = std.tasks.PoolTasks } {
                   let r: coag.campaign.Run = coag.campaign.run<HitSeven>(coag.campaign.Options {
                       name: "consumer",
                       seed: 1u64,
                       workers: 1u64,
                       max_execs: 64u64,
                   })?
                   assert r.stats.execs > 0u64
               }
           }
       }
   }
   ```

4. Verify:

   ```sh
   blood load . && blood check && blood test -k 'your test name'
   ```

---

## Targets that call capability-bearing APIs

`coag.campaign.Target` is a trait, and Blood traits are strictly pure: an impl cannot declare
`needs { … }`. A target can still call an API that requires a capability — an index fit, a corpus
build, a parallel map — by providing the layer around that call:

```blood
provide { std.tasks.Tasks = std.tasks.Tasks.Deterministic } {
    pq_fit_seeded(...)
}
```

`Tasks.Deterministic` keeps the iteration reproducible (`Tasks.fork` runs inline); with
`std.tasks.PoolTasks` the call runs across the pool, but the target must then not let scheduling
influence its tape draws. The same pattern covers `std.sys.Fs` or `std.sys.Clock` (provide a layer,
or `std.sim.SimHost` for tape-driven clock/fs/net/random). [`examples/target_tasks.blood`](../examples/target_tasks.blood)
is the tested template.

Traps: a target that traps (index out of bounds, a UTF-8 slice boundary) aborts the iteration.
coag cannot catch native traps in pure Blood ([ADR-007](../docs/decisions/ADR-007-campaign-driver-and-traps.md)),
so a trap is never recorded as a witness. Return `Coverage.fail(id, detail)` when you want the
condition recorded, shrunk and replayable.

---

## Package map: path, caps, grants

| Path | Package | `Dep.caps` to grant | Grants for its transitive deps |
| --- | --- | --- | --- |
| `corpus` | `coag.corpus` | `[.Fs]` | — |
| `cov` | `coag.cov` | (none) | — |
| `fit` | `coag.fit` | `[.Fs]` | `coag.fit → coag.corpus` `[.Fs]` |
| `report` | `coag.report` | `[.Fs]` | — |
| `sched` | `coag.sched` | (none) | — |
| `campaign` | `coag.campaign` | `[.Clock, .Env, .Fs, .Scheduler]` | `coag.campaign → coag.corpus` `[.Fs]`; `→ coag.fit` `[.Fs]`; `→ coag.report` `[.Fs]` |
| `gram` | `coag.gram` | `[.Fs, .Clock, .Env, .Scheduler]` | `coag.gram → coag.campaign` `[.Clock, .Env, .Fs, .Scheduler]`; `→ coag.corpus` `[.Fs]`; `→ coag.campaign → coag.fit` `[.Fs]`; `→ coag.campaign → coag.report` `[.Fs]` |

All three of `corpus`, `cov`, `fit`, `report`, `sched` compile with `caps: []` in your manifest:
they need no host access on their own.

Put at least `caps: [.Fs, .Clock, .Env, .Scheduler]` in your own package (plus `.Stdio` if you
print), and `test_caps: [.Clock, .Env, .Fs, .Scheduler, .Stdio]` for a fuzz harness's test batch.

`coag.cli` and `coag.cli.api` are the built-in binary and its handlers; consume them only if you
want the `coag` CLI itself (`caps: [.Clock, .Env, .Fs, .Process, .Scheduler, .Stdio]`).

---

## Pinning

- **Tag** (recommended): `github:elcoosp/coag@v0.3.3`.
- **Commit SHA**: `github:elcoosp/coag@<40-hex>`, what the external consumer workflow uses so it
  tests the branch it runs on.
- `blood pkg add github:elcoosp/coag@<ref> --path <dir> --name coag.<name>` for any of the rows
  above.
- `blood pkg update` rewrites the lock to a newer ref after you change the one in `package.blood`.

## What `verify` costs you

`coag.campaign` depends on `verify` with `source: .Blood`, so it resolves at your toolchain's
release tag (0.0.25 today). If your repo pins a different Blood version, pin `verify` by SHA as
`blood guide packages` describes rather than mixing the two.

## If a step refuses

Every refusal message from `blood pkg add` or `blood check` names the missing `Dep.caps`,
`Grant`, or toolchain version and prints the exact line to add. Do not work around a caps
refusal by editing the fetched package copy under `.blood/pkgs/` — it is regenerated on every
lock; fix the manifest instead.
