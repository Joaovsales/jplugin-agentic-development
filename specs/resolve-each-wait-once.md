---
implementation_paths:
  - .agents/references/waiting.md
  - .agents/references/subagent-resilience.md
  - .agents/skills/build/scripts/job.py
  - .agents/skills/build/SKILL.md
  - .agents/skills/debug/SKILL.md
  - .agents/skills/verify-evidence/SKILL.md
  - .agents/skills/wrap-up-session/SKILL.md
  - .agents/skills/wrap-up-session/references/closure-actions.md
  - AGENTS.md
  - tests/test-job.sh
  - tests/test-doc-conventions.sh
---

# Spec: Resolve each wait once

> Origin: #587 (part of epic #586)
> Review: run 1 · 15 findings — 14 applied, 1 declined, 0 open · spec a7092fe945f3 · resolve-each-wait-once.review.md

## Summary

Every wait in build, debug, verify and wrap-up follows one rule, stated once in
`.agents/references/waiting.md`: take the host's completion notification when
it resumes the owner, otherwise block in one tool call, otherwise back off with
a bound. A job started without a notification gets a record, `job.py`, that
resolves it to exactly one outcome however many times and from wherever it is
read, so a worker that cannot wake itself can wait in its turn or hand the job
to its coordinator, and `/build` knows how to take it. Build, debug,
verify-evidence, wrap-up (its SKILL.md and `closure-actions.md`) and the
`AGENTS.md` workflow step drop their own copies of the wait rule, and
`/verify-evidence` drops its fixed poll schedule.

## Behavior

**One rule, three paths, in order.** The owner of a pending job — a test run,
a CI watch, a deployment build — takes the first path its host offers:

1. **Notification.** The host reports completion to this owner and resumes it
   (Claude Code's `run_in_background` in the session that launched it). Launch
   the command itself as a background task and do only work that leaves the
   working tree alone until the notification arrives. Nothing is polled and no
   job record is made.
2. **Blocking wait.** No notification reaches this owner, but one tool call can
   block until the job ends: `job.py wait`, `gh_pr.py checks --watch` (which
   also serves `/verify-evidence`'s `github-checks` targets), or a foreground
   command within the tool's time limit. One call, one result.
3. **Bounded backoff.** Neither: each tool call must return quickly. On a job
   record that means repeated `job.py wait <id> --for <seconds>` calls, each
   ending `pending` until the outcome lands; the job's deadline ends them with
   `timeout`. On a status that cannot block at all (a deployment CLI), checks
   start 5 s apart, double each time to a 60 s cap, and stop at the target's
   timeout with `timeout`. A transient error from the check is retried inside
   the same backoff and never consumes a fix iteration.

A path is chosen once per job. The owner never mixes a notification with a
poll of the same job.

**One job, one outcome.** `job.py start` records a job under the repository's
common git directory, runs its command detached in its own process group, and
prints its id. `job.py wait <id>` returns the job's outcome as soon as one is
recorded — including one recorded before the wait began — and otherwise
checks again, internally, until one is recorded or `--for` seconds pass. The
outcome is one of `passed`, `failed`, `not-run`, `cancelled` and `timeout`,
and the first one recorded is final. `cancel` and the deadline each record
their outcome first and then stop the command's process group, so a cancelled
`cached-suite.sh` run releases its lock. The command's own end, arriving after
that, is noted as ignored and changes nothing. `wait` reads only the record of
the id it was given, so an earlier launch of the same command, or another job,
never answers it.

**Only a pass satisfies a gate.** `wait` exits 0 for `passed` alone. `failed`
exits 1; `not-run` (the command exited 3, the `cached-suite.sh` refusal, could
not start, or its runner died before recording) exits 3; `cancelled` and
`timeout` exit 4; a job still running when `--for` ends prints its `pending`
line and exits 5. `not-run`, `cancelled`, `timeout` and `pending` are never a
test result and never a fix attempt.

**A worker that cannot wake itself never parks.** It ends its turn only with
an explicit result. When it started a job, it waits inside its turn on path 2
or 3, or its result is the transfer line
`[WAITING] job <id> — <what it verifies>`. The job keeps running and its
record stays readable, so the transfer loses nothing: the coordinator that
dispatched the worker runs `job.py wait <id>` and owns the outcome. In
`/build`, a slice whose dispatch returns the transfer line has not returned:
Slice Close waits on the job and treats its outcome as the slice's
verification, and a non-pass outcome is handled like any failed verification.
Ending a turn with a pending job and neither result is the detached-job park.

## Inputs

- `job.py start [--deadline <seconds>] -- <command> [args...]`; the deadline
  defaults to 14400 s (4 h, above `cached-suite.sh`'s 3 h lock wait).
- `job.py wait <id> [--for <seconds>]`; `--for` defaults to 540 s, under the
  10-minute foreground limit of Claude Code's Bash tool; `--for 0` checks once.
- `job.py cancel <id>`
- Host capability, which the agent knows from its own tools.

Skill text cites the files in install form:
`<this skill>/../../references/waiting.md` and
`<jplugin root>/skills/build/scripts/job.py` (or `<this skill>/scripts/job.py`
inside `/build`).

## Outputs

- `start`: the job id on stdout, of the form
  `<UTC yyyymmddThhmmssZ>-<pid>-<6 hex>`. `wait` and `cancel` refuse any other
  form with exit 2 and `job: invalid id <id>`, so no id resolves outside the
  store.
- `wait`, on stdout: for a terminal outcome other than `passed`, the last 40
  lines of the command's log; then the last line
  `job: <id> <outcome> exit=<n|-> log=<path>`, byte-identical on every read. A
  `pending` wait prints `job: <id> pending exit=- log=<path>`. A late
  completion's note, `job: late <outcome> ignored: outcome already recorded`,
  goes to `wait`'s stderr.
- `cancel`: `job: <id> cancelled`, or `job: <id> already <outcome>` when one
  was recorded first.
- Records under `$(git rev-parse --git-common-dir)/jplugin-jobs/<id>/`, shared
  by every worktree, never committed; outside a git repository, under the
  system temp directory.

## Edge Cases

- **Completed before the wait.** `wait` finds the outcome and returns at once.
- **Waited twice, or from another worktree.** Both reads print the same last
  line; no read changes it.
- **Late completion.** After `cancel` or the deadline, the command's own end is
  noted as ignored; the recorded outcome stands.
- **Unknown id.** `wait` exits 2 naming the id; it never waits for a job that
  does not exist.
- **Runner killed with no outcome.** A record whose runner process is gone and
  holds no outcome resolves to `not-run` on the next read.
- **Old records.** `start` removes resolved records older than seven days, so
  the store does not only grow.
- **Exit 2 from the command.** It is `failed`: for most commands (pytest, grep)
  exit 2 is a real failure, and a `cached-suite.sh` setup failure is a defect
  to fix, not a phantom.

## Interfaces

### job.py

- **Path:** `.agents/skills/build/scripts/job.py`
- **Hides:** the detached runner, the record layout, first-write-wins, the
  internal re-check, process-group stopping and the exit-status mapping.
- **Interface:** `job.py start|wait|cancel` as in § Inputs.
- **Alternative considered:** a `--status-file` mode in `cached-suite.sh`; it
  would cover only suites, not CI or deployment waits, and mix two jobs in one
  script.
- **Depth:** one `wait` call answers "is it done, and did it pass" for any
  command, from any session that can read the git directory.

## Decisions

| # | Question | Decision | Source | Why |
|---|---|---|---|---|
| 1 | Where does the wait rule live? | One reference, `.agents/references/waiting.md`; the skills and the `AGENTS.md` workflow step cite it in a line and drop their copies. The suite-admission pins in `tests/test-doc-conventions.sh` move to `waiting.md`, and the "a refusal is not a test result" paragraph moves with them as the `not-run` outcome. | assumed | Six near-identical copies have drifted; one home removes scaffolding rather than adding it. |
| 2 | Does the notification path use `job.py`? | No. It launches the command itself as a background task; the host's task id is the job id. | assumed | The notification already reports once; a record adds nothing there. |
| 3 | Who owns a deadline? | The job: `start --deadline`. A `wait --for` bound only returns `pending`. | assumed | A waiter's patience is not the job's outcome; otherwise two waiters could disagree. |
| 4 | Delegation, worker lifecycle and stall detection | Out of scope: #470 owns delegation batches, #588 stalled attempts; the resilience reference keeps owning worker liveness and gains the transfer line as an explicit result. | user | The issue and the coordinator keep #587 to waits. |
| 5 | Does a worker still hand long verification to its orchestrator? | Yes, as today; the transfer line is how a worker that did start a job hands it over, and `/build` is the receiver. | assumed | The resilience reference's field incident still holds; the record makes the hand-over structural, not a promise. |

## Acceptance Criteria

- AC1: In `tests/test-job.sh` three synthetic hosts each wait on one job by their path: the notifying host's background launch leaves no record in the store; the blocking host makes exactly one `wait` call that returns the outcome; the backoff host's repeated `wait --for` calls print `pending` lines, then end on the outcome, and on a job past its deadline end on `timeout`.
- AC2: A job that completes before its first `wait`, a second `wait` of the same id, a `wait` from another worktree, and a `wait` on another job's id each print that id's one recorded last line; an unknown id and a malformed id exit 2; a record whose runner died resolves to `not-run`; outside a git repository records go under the system temp directory.
- AC3: `cancel` and a passed deadline each record one outcome, stop the command, and a later completion does not change it (its ignored note goes to stderr); `wait` exits 0 for `passed`, 1 for `failed`, 3 for `not-run` (including a command exit of 3), 4 for `cancelled` and `timeout`, and 5 for `pending`.
- AC4: `waiting.md` states the path order, the backoff numbers, the outcomes and the worker transfer line; build, debug, verify-evidence, wrap-up, `closure-actions.md` and the `AGENTS.md` workflow step cite it in place of their own wait paragraphs; `/verify-evidence` carries no fixed poll interval; `/build` treats a `[WAITING] job <id>` return as a pending slice verification; and the resilience reference's detached-job park names the transfer line as an explicit result.

## Implementation Paths

- `.agents/references/waiting.md` — the one wait rule.
- `.agents/references/subagent-resilience.md` — the detached-job park names the transfer.
- `.agents/skills/build/scripts/job.py` — the job record.
- `.agents/skills/build/SKILL.md` — cites the rule and receives the transfer line.
- `.agents/skills/debug/SKILL.md`, `.agents/skills/verify-evidence/SKILL.md`, `.agents/skills/wrap-up-session/SKILL.md`, `.agents/skills/wrap-up-session/references/closure-actions.md`, `AGENTS.md` — cite the rule.
- `tests/test-job.sh` — synthetic hosts and outcome cases.
- `tests/test-doc-conventions.sh` — pins the rule and its citations.

## Build Order

Sizing: 2 slices. Ceiling: per `slice/references/sizing.md`. Over: slice 2: 9 files, 7 systems — one rule replacing its copies needs one citation edit in each place that waits.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | job-record | `job.py` records a job, resolves it to one outcome and maps only `passed` to exit 0 | `.agents/skills/build/scripts/job.py`, `tests/test-job.sh` | — | 1, 2, 3 | `bash tests/test-job.sh` | 2 files · 2 systems · 3 ACs |
| 2 | one-wait-rule | `waiting.md` states the rule once and every waiting skill cites it | `.agents/references/waiting.md`, `.agents/references/subagent-resilience.md`, `.agents/skills/build/SKILL.md`, `.agents/skills/debug/SKILL.md`, `.agents/skills/verify-evidence/SKILL.md`, `.agents/skills/wrap-up-session/SKILL.md`, `.agents/skills/wrap-up-session/references/closure-actions.md`, `AGENTS.md`, `tests/test-doc-conventions.sh` | 1 | 4 | `bash tests/test-doc-conventions.sh` | 9 files · 7 systems · 1 AC |

Build prompt:

```
Invoke `/build` for `specs/resolve-each-wait-once.md`.
Plan: `## Plan: resolve-each-wait-once` in `tasks/plans/resolve-each-wait-once.md`, 2 slices, ready set 1.
Files: .agents/references/waiting.md, .agents/references/subagent-resilience.md, .agents/skills/build/scripts/job.py, .agents/skills/build/SKILL.md, .agents/skills/debug/SKILL.md, .agents/skills/verify-evidence/SKILL.md, .agents/skills/wrap-up-session/SKILL.md, .agents/skills/wrap-up-session/references/closure-actions.md, AGENTS.md, tests/test-job.sh, tests/test-doc-conventions.sh.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: skill text cites `<this skill>/../../references/waiting.md` and `<jplugin root>/skills/build/scripts/job.py`, never `.agents/…`; the notification path launches the command itself, with no job record (D2); a deadline belongs to the job, `wait --for` only returns pending (D3); no delegation or stall-detection change (D4).
```
