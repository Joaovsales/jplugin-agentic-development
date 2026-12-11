---
status: draft
implementation_paths:
  - .agents/skills/build/scripts/cached-suite.sh
  - .agents/skills/build/SKILL.md
  - .agents/skills/wrap-up-session/SKILL.md
  - .agents/skills/yolo/SKILL.md
  - .agents/skills/auto-push/SKILL.md
  - .agents/skills/verify-evidence/SKILL.md
  - AGENTS.md
  - specs/fewer-full-suite-runs.md
  - tests/test-cached-suite.sh
  - tests/test-doc-conventions.sh
  - .claude-plugin/plugin.json
---

# Spec: Queue test runs across worktrees

## Behavior

Full, affected, and targeted test commands use the same clone-wide admission
queue through `.agents/skills/build/scripts/cached-suite.sh -- <command>`.
A live holder causes the wrapper to wait, and an eligible free slot releases
one waiting invocation. The working tree is hashed after admission, just before
the cache lookup and command. A green run on the same tree and with the same
command and environment is still reusable.

## Inputs and outputs

- `CACHED_SUITE_SLOTS` defaults to 2 on Linux and the effective limit is 1 on
  other systems. Use the same slot setting for worktrees of a clone. Slot 1
  uses the existing `cached-suite/lock` directory. Additional slots use
  `cached-suite/lock-2`, `cached-suite/lock-3`, and so on.
- `CACHED_SUITE_MAX_WAIT_SECONDS` defaults to 10800. Zero asks for an immediate
  try. `CACHED_SUITE_MARGIN_KIB` defaults to 2097152 (2 GiB).
- Linux uses `MemAvailable` from `/proc/meminfo`; tests can substitute the
  source with `CACHED_SUITE_MEMINFO`. An additional slot requires a usable
  peak RSS from a previous run of the same command and environment (its green
  records, and the highest completed run, red or green, in `peak-<command>`), and
  available memory at least as large as that peak, plus the margin, plus what
  every live slot may still grow into: its published peak minus its current
  process-tree RSS (#533). Every slot, slot 1 included, publishes its peak in
  its owner line; a live slot without one admits no extra slot. A just-published
  claim has allocated nothing yet, so simultaneous admissions cannot use the
  same headroom. Sample the combined Linux process
  tree, and use GNU time when present to also measure short external commands.
- The wrapper logs one waiting line with the holder's PID and start time, and
  one running line with the acquired slot when it starts the command. A
  cache hit names the reused green run. Timeout is exit 3 with the live
  refusal text. A wrapped command's own exit status still passes through.

## Edge cases

Claims are owned by exclusive creation of their owner line. Dead, unreadable,
malformed or unsafe claims in any slot still use the paused,
clone-wide manual recovery described in
[fewer-full-suite-runs.md](fewer-full-suite-runs.md#manual-recovery). A waiter
that encounters one stops at its next admission check. A disappearing live
claim is tried again, and an ownerless directory can be claimed. A run
releases only the owner it created. Missing memory evidence, a missing or
unreadable memory source, old green records without a peak, and a live slot
whose owner line carries no peak all disable additional admission. Waiters back off between checks, and
the queue makes no ordering guarantee.

## Decisions

| # | Decision | Status | Rationale |
|---|---|---|---|
| 1 | Preserve the first claim path and recovery | settled | Existing worktrees and refusal consumers retain their contract. |
| 2 | Sample aggregate Linux process-tree RSS and store it with green evidence | settled | The suite can run several test processes at once. |
| 3 | Use bounded backoff in the wrapper | settled | Skills can wait on their own background task across worktrees. |
| 4 | Reserve each live slot's remaining growth, not its whole peak, and slot 1's too | settled (#533) | `MemAvailable` already excludes what a slot holds; a suite that grew by 3 GiB after a second slot was admitted against slot 1's start-of-run footprint overcommitted memory. |
| 5 | Record every completed run's peak, red or green, and never lower it | settled (#533) | A heavier suite fails as often as it passes; budgeting only from green runs left a 2.39 GiB record against a 3.5 GiB suite. A red run that stopped early (an import error) would otherwise erase the heavy evidence. |

## Acceptance Criteria

1. With one slot and two queued wrappers, each waits and runs in turn. No two commands run together and the #415 exclusive-create regression remains covered.
2. On Linux, an additional slot is admitted only at or above the recorded command peak plus margin plus every live slot's remaining growth; a live slot with no published peak admits none. Missing evidence, low or absent memory, and non-Linux hosts wait for slot 1.
3. A timeout reports the live holder and exits 3. Abandoned and indeterminate claims stop the queue immediately with the existing recovery instructions. Special paths and replacement owners are left alone.
4. Green records retain cache reuse and include measurable RSS. Red runs and runs whose tree changed add no green evidence.
5. The skills and AGENTS.md wait on the background task for full and targeted runs, and distinguish refusal from test failure.

## Build Order

Sizing: 1 slice. Ceiling: per `slice/references/sizing.md`. Over: slice 1 updates the shared caller guidance together with the wrapper contract it describes.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|---|---|---|---|---|---|---|
| 1 | Admission queue | Clone-wide slots, bounded waiting, evidence and caller guidance | `.agents/skills/build/scripts/cached-suite.sh`, `.agents/skills/build/SKILL.md`, `.agents/skills/wrap-up-session/SKILL.md`, `.agents/skills/yolo/SKILL.md`, `.agents/skills/auto-push/SKILL.md`, `.agents/skills/verify-evidence/SKILL.md`, `AGENTS.md`, `specs/fewer-full-suite-runs.md`, `tests/test-cached-suite.sh`, `tests/test-doc-conventions.sh`, `.claude-plugin/plugin.json` | — | 1, 2, 3, 4, 5 | `bash tests/test-cached-suite.sh` | 11 paths · 3 systems · 5 ACs |

Build prompt:

```text
Invoke `/build` for `specs/suite-admission-queue.md`.
Plan: `## Plan: Queue test runs across worktrees` in `tasks/plans/suite-admission-queue.md`, 1 slice, ready set 1.
Files: the declared implementation_paths.
```
