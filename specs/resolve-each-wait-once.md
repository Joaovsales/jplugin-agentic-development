---
implementation_paths:
  - .agents/references/waiting.md
  - .agents/skills/build/SKILL.md
  - .agents/skills/debug/SKILL.md
  - .agents/skills/verify-evidence/SKILL.md
  - .agents/skills/wrap-up-session/SKILL.md
  - .agents/skills/wrap-up-session/references/closure-actions.md
  - AGENTS.md
  - tests/test-doc-conventions.sh
---

# Spec: Resolve each wait once

> Origin: #587 (part of epic #586)
> Review: run 1 · 15 findings — 14 applied, 1 declined, 0 open · spec a7092fe945f3 · resolve-each-wait-once.review.md

## Summary

Every skill that waits on a test run, a CI watch or a deployment build uses the
host's own wait mechanism, and the rule says so once, in
`.agents/references/waiting.md`. The harness adds no wait machinery of its own:
Claude Code, Codex and Pi already report or block on their background work, so
the skills stop restating that rule five times and stop prescribing a fixed poll
schedule.

## Behavior

- **The host's notification first.** Where completion wakes the session
  (Claude Code's `run_in_background`), a skill launches the command as a
  background task and waits for its completion notification, doing only work
  that leaves the working tree alone meanwhile.
- **Otherwise the host's blocking wait**: a foreground command within the
  tool's time limit, or one that blocks on its own, such as
  `gh_pr.py checks <n> --watch`.
- **No poll loop of the skill's own**: no foreground `sleep`, no agent-side poll
  loop, no fixed poll schedule. A status that cannot block (a deployment CLI) is
  checked at growing intervals and stops at its timeout.
- **A refusal is not a test result.** `cached-suite.sh`'s exit 3 means nothing
  ran; it is never a failure to fix or a fix attempt. Only the command's own
  success satisfies a gate.
- **A worker never ends its turn on a running job.** It waits in-turn, or leaves
  long verification to its orchestrator (`subagent-resilience.md`
  § *The detached-job park*).

`/build`, `/debug`, `/verify-evidence`, `/wrap-up-session`, `closure-actions.md`
and the `AGENTS.md` workflow step cite `waiting.md` instead of carrying their
own copy.

## Decisions

| # | Question | Decision | Source | Why |
|---|---|---|---|---|
| 1 | Where does the wait rule live? | One reference, `.agents/references/waiting.md`, cited by every place that waits. | assumed | Six near-identical copies had drifted; one home removes text. |
| 2 | Does the harness ship its own job runner or wait protocol? | No. An earlier draft added `job.py` and a `[WAITING] job <id>` transfer line; both were dropped because every supported host already notifies or blocks, and the resilience reference already keeps long jobs with the orchestrator. | user | Joao, 2026-12-21: the hosts have their own wait mechanisms; building another one hobbles the harness. |
| 3 | Delegation and stall detection | Out of scope: #470 owns delegation batches, #588 stalled attempts. | user | The issue keeps #587 to waits. |

## Acceptance Criteria

- AC1: `waiting.md` states the host-notification-first order, the no-poll-loop rule, the refusal rule and the worker rule; `/build`, `/debug`, `/verify-evidence`, `/wrap-up-session`, `closure-actions.md` and the `AGENTS.md` workflow step cite it and keep no copy of the rule; `/verify-evidence` carries no fixed poll interval (`tests/test-doc-conventions.sh`).

## Implementation Paths

- `.agents/references/waiting.md` — the one wait rule.
- `.agents/skills/build/SKILL.md`, `.agents/skills/debug/SKILL.md`, `.agents/skills/verify-evidence/SKILL.md`, `.agents/skills/wrap-up-session/SKILL.md`, `.agents/skills/wrap-up-session/references/closure-actions.md`, `AGENTS.md` — cite it.
- `tests/test-doc-conventions.sh` — pins the rule and its citations.

## Build Order

Sizing: 1 slice. Ceiling: per `slice/references/sizing.md`. Over: slice 1: 8 files, 6 systems — one rule replacing its copies needs one citation edit in each place that waits.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | one-wait-rule | `waiting.md` states the rule once and every waiting skill cites it | `.agents/references/waiting.md`, `.agents/skills/build/SKILL.md`, `.agents/skills/debug/SKILL.md`, `.agents/skills/verify-evidence/SKILL.md`, `.agents/skills/wrap-up-session/SKILL.md`, `.agents/skills/wrap-up-session/references/closure-actions.md`, `AGENTS.md`, `tests/test-doc-conventions.sh` | — | 1 | `bash tests/test-doc-conventions.sh` | 8 files · 6 systems · 1 AC |
