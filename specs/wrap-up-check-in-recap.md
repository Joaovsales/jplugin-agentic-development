---
implementation_paths:
  - .agents/git-hooks/pre-push
  - .agents/hooks/session-start.sh
  - .agents/skills/build/references/run-ledger.md
  - .agents/skills/build/scripts/run_ledger.py
  - .agents/skills/wrap-up-session/SKILL.md
  - .agents/skills/wrap-up-session/references/closure-actions.md
  - .agents/skills/wrap-up-session/references/routines.md
  - .agents/skills/sync/SKILL.md
  - .claude/skills/tidy/SKILL.md
  - tasks/wrap-up-debt.md
  - tests/**
---
# Spec — check wrap-up from the weekly recap, not from every push

## Behavior

`/wrap-up-session` stops writing a session file. The pre-push hook stops
checking whether a session file covers the pushed commits, so it no longer
writes `tasks/wrap-up-debt.md`. The session-start banner no longer prints that
ledger. A session that skipped wrap-up is found once a week instead: the
weekly session recap lists the PRs merged that week and flags any with no run
record in `tasks/runs/` or no `Quality receipt:` line in its body. Wrap-up
already leaves both on every PR it ships.

The run ledger no longer needs anyone to record a merge. `run_ledger.py stats
--github` reads the merged or closed state of every PR its runs carry no final
result for, through `gh`.

## Decisions

| # | Decision | Why |
|---|----------|-----|
| D1 | Drop session files, the pre-push wrap-up gate and `tasks/wrap-up-debt.md`. | No agent read the session files; their only reader was the gate, whose debt rows the banner printed every session and a later run then paid to clean. |
| D2 | The weekly recap flags merged PRs that lack a run record or a receipt line. | Both are written by wrap-up on every shipped PR, and a GitHub-side check covers local, cloud and project sessions alike. |
| D3 | `stats --github` reads merge state from GitHub; `decide` stays as a manual override. | Nobody ran `decide` after a merge, so most records had no result and the per-merged-PR totals stayed unknown. |
| D4 | A routine's step list lives in the PR body only. | It was written to both; the PR body is the copy a reviewer reads. |
| D5 | Existing `tasks/sessions/` files stay; `/sync`'s old-layout migration still writes there. | They are history, and the migration only moves legacy content. |
| D6 | Wrap-up commits and pushes the run record right after writing it. | It was written after the PR push and left uncommitted, so only about half of merged PRs carried one and "no record" could not serve as a flag. |

Owner decision 2026-12-18 ("Recap checks ledger and receipt").

## Acceptance Criteria

1. The pre-push hook writes no `tasks/wrap-up-debt.md` and prints nothing for an ordinary push of code commits.
2. `/wrap-up-session` names no session file, and the routine contract names the PR body as the step list's one home.
3. `run_ledger.py stats --github` counts a PR GitHub reports merged as merged and one closed unmerged as closed, keeps an open PR open, and refuses with the PR number when GitHub cannot report it; without `--github` it makes no network call.
4. The weekly recap's check is specified in `specs/session-recap.md` (owned by the recap work).
5. `/wrap-up-session` commits the run record it writes and pushes it, so the record merges with the PR.
