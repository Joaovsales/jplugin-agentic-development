---
implementation_paths:
  - .agents/skills/quality-gate/scripts/receipt.py
  - .agents/skills/quality-gate/SKILL.md
  - .agents/skills/wrap-up-session/SKILL.md
  - .agents/skills/wrap-up-session/references/closure-actions.md
  - .agents/skills/wrap-up-session/scripts/review_debt.py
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
open findings as JSON, each with the `source` file and a short `title`.
`review_debt.py` reads that and runs one `task-registry.py upsert --apply
--derive-id review-finding --source <source> --fold-title` per MUST-FIX and
SHOULD-FIX, passing finding text as argv, never through a shell. Where the task
lands is the registry's existing decision: a GitHub issue when the project's
write policy permits it, otherwise a local row reported as publication
pending, and the local Markdown store when no tracker is configured. The
script prints the PR body's `## Review debt` section, each finding with the
reference `show` reports, and a `review-debt:` line for the report.

## Decisions

| # | Decision | Why |
|---|----------|-----|
| D1 | The registry's write policy decides external vs local; wrap-up never passes `--approve`. | AGENTS.md: external task creation needs explicit authorization unless the configuration enables it. `upsert` already keeps the work locally and says publication is pending when it may not write. |
| D2 | The task id is derived (`--derive-id review-finding --source <file> --fold-title --title <title>`), never typed. | The same seam the sweep uses; re-running wrap-up on the same receipt prints the same source and title, so it updates the task instead of filing a second one. |
| D7 | The recording loop is a script, not a command template in prose. | Finding text is reviewer output about an arbitrary diff; pasted into a quoted shell line, an apostrophe breaks it and crafted text runs. One script is also the one copy the test exercises. |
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
- `wrap-up-session/scripts/review_debt.py` — the recording loop, the PR section and the summary line.
- `wrap-up-session/references/closure-actions.md` § *Review debt* — when wrap-up runs it and where its output goes.
- `quality-gate/SKILL.md` § *Rounds* and § *Task Reporting* — say where unfixed findings end up.

## Build Order

Sizing: 2 slices. Ceiling: per `slice/references/sizing.md`. Over: none.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Receipt findings | `receipt.py findings` prints a valid receipt chain's unfixed findings | `.agents/skills/quality-gate/scripts/receipt.py`, `tests/test-quality-receipt.sh` | — | 6 | `bash tests/test-quality-receipt.sh` | 2 files · 1 system · 1 AC |
| 2 | Wrap-up recording | Wrap-up records each MUST-FIX and SHOULD-FIX as a task and lists them in the PR body | `.agents/skills/wrap-up-session/scripts/review_debt.py`, `.agents/skills/wrap-up-session/SKILL.md`, `.agents/skills/wrap-up-session/references/closure-actions.md`, `.agents/skills/quality-gate/SKILL.md`, `tests/test-quality-receipt.sh` | 1 | 1, 2, 3, 4, 5 | `bash tests/test-quality-receipt.sh` | 5 files · 2 systems · 5 ACs |
