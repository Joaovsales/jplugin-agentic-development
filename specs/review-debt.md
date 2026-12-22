---
implementation_paths:
  - .agents/skills/quality-gate/scripts/receipt.py
  - .agents/skills/quality-gate/SKILL.md
  - .agents/skills/wrap-up-session/SKILL.md
  - .agents/skills/wrap-up-session/references/closure-actions.md
  - tests/test-quality-receipt.sh
---
# Spec — record accepted, unfixed review findings as tasks (#506)

## Behavior

A quality receipt can be `GO` or an approved `HOLD` while it still lists
findings nobody fixed: up to three SHOULD-FIX before round 3, any SHOULD-FIX
from round 3 on, and every finding of a HOLD the owner approved. Today they live
only in the receipt, which sits under the git common dir and is gone with the
clone, and in loose PR-body text. After merge nobody sees them again.

`/wrap-up-session` now records each one as a task through `/task-registry`
once the receipt is valid. `receipt.py findings` prints the valid receipt's
open findings as JSON, each with the `source` file and a short `title`, and
wrap-up runs one `task-registry.py upsert --apply --derive-id review-finding
--source <source> --fold-title` per MUST-FIX and SHOULD-FIX. Where the task
lands is the registry's existing decision: a GitHub issue when the project's
write policy permits it, otherwise a local row reported as publication
pending, and the local Markdown store when no tracker is configured. The PR
body's `## Review debt` section lists each finding with the reference upsert
printed, and the report gains a `Review debt:` line.

## Decisions

| # | Decision | Why |
|---|----------|-----|
| D1 | The registry's write policy decides external vs local; wrap-up never passes `--approve`. | AGENTS.md: external task creation needs explicit authorization unless the configuration enables it. `upsert` already keeps the work locally and says publication is pending when it may not write. |
| D2 | The task id is derived (`--derive-id review-finding --source <file> --fold-title --title <title>`), never typed. | The same seam the sweep uses; re-running wrap-up on the same receipt prints the same source and title, so it updates the task instead of filing a second one. |
| D3 | NITPICKs are listed in `## Review debt` but not recorded. | One issue per nitpick is noise; the issue made them optional. |
| D4 | A delta receipt reports its own findings plus each ancestor's whose file no descendant delta re-reviewed. | A delta reviews only its paths, so an ancestor's finding elsewhere still stands; one on a re-reviewed path was either fixed or reported again. |
| D5 | `findings` refuses a tree whose receipt is not valid, with `check`'s stale line and exit 3. | Recording findings from a stale review would file work against a tree nobody reviewed. |
| D6 | Unattended runs record the same way. | Recording is not approval; an unattended run still never approves a HOLD. |

## Acceptance Criteria

1. A GO receipt with unresolved SHOULD-FIX findings yields one task per finding after the recording step.
2. An approved HOLD yields one task per unresolved MUST-FIX and SHOULD-FIX finding.
3. Recording the same receipt twice creates no duplicate task.
4. The PR body's `## Review debt` section lists each recorded finding with its task reference.
5. With no tracker configured, or no write permission, the findings go to the local Markdown store, as other task-registry writes do.
6. `receipt.py findings` on a tree with no valid receipt prints `receipt: stale <reason>` and exits 3.

## Implementation Paths

- `receipt.py` — new `findings` subcommand over the receipt chain.
- `wrap-up-session/SKILL.md` § *Quality receipt* — the valid row points at the recording step.
- `wrap-up-session/references/closure-actions.md` § *Review debt* — the upsert command, the PR section and the report line.
- `quality-gate/SKILL.md` § *Rounds* and § *Task Reporting* — say where unfixed findings end up.

## Build Order

| Slice | Scope | Acceptance criteria |
|-------|-------|---------------------|
| 1/2 | `receipt.py findings` and its tests | 6, D4 |
| 2/2 | Wrap-up recording step, PR section, report line; an end-to-end test through a local registry in `tests/test-quality-receipt.sh` | 1-5 |
