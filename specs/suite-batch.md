---
status: draft
implementation_paths:
  - .agents/skills/build/SKILL.md
  - .agents/skills/build/references/harness-dispatch.md
  - .agents/skills/wrap-up-session/SKILL.md
  - .agents/skills/wrap-up-session/references/batch-close.md
  - .agents/skills/wrap-up-session/scripts/batch.py
  - .agents/skills/wrap-up-session/scripts/gh_pr.py
  - AGENTS.md
  - specs/fewer-full-suite-runs.md
  - tests/test-suite-batch.sh
  - tests/test-gh-pr.sh
  - .claude-plugin/plugin.json
---

# Spec: Run the full suite once for a worker batch

## Behavior

A coordinator gives every worker in an integration batch the same nonempty
`JPLUGIN_BATCH_ID`. A worker skips the full baseline, retains affected tests
and its quality receipt, then pushes its branch with a draft PR. The coordinator
tests the combined changes through the cache and publishes the integration
branch before marking the tested PR heads ready.

## Inputs and outputs

Workers use `batch.py mode baseline|wrap-up`. Without a batch ID both phases
select the full suite. In a batch they select `skip` and `affected`, respectively.
The coordinator gives `batch.py close` the base branch, a fresh integration
branch, an ordered list of same-repository worker PR numbers, and the project's verbatim
full-suite command after `--`. `--check-only` runs the same integration and
test steps for diagnosis, with no publication.

## Edge cases

The coordinator uses a clean worktree and holds worker heads through
publication. The worker redrafts all open PRs for its head before pushing.
The coordinator checks the fetch and push destinations against the PR
repository before running the suite. On conflict, red suite, refusal, or input drift detected before
publication, the integration branch stays local. GitHub's readiness mutation
has no head precondition. Close checks for drift around publication, restores
drafts it attempted to promote and withdraws its published ref by lease if
drift or a promotion error is detected. Any rollback errors are reported
before retrying on a fresh integration branch. A red combined run is narrowed by rebuilding subsets
from the same base with the same test command. The coordinator sends the
failing branch or minimal interacting set and the suite output to its worker.

## Decisions

| # | Decision | Status | Rationale |
|---|---|---|---|
| 1 | Opt in at worker launch through `JPLUGIN_BATCH_ID` | settled | Existing solo invocations keep their current suite cadence. |
| 2 | Run the coordinator command on a fresh local integration branch | settled | Preserve each worker branch and retain the failing tree for diagnosis. |
| 3 | Verify base and heads before publication | settled | Each ready flag refers to the tested batch revision. |

## Acceptance Criteria

1. Solo build and wrap-up select the full suite, except for a solo wrap-up whose every change sits inside one declared `Isolated areas:` area, which selects affected ([isolated-area-route.md](isolated-area-route.md)). Batch build omits its baseline, batch wrap-up uses affected tests whatever the declaration says, and PR publication keeps worker PRs draft.
2. The documented close command merges the supplied PR heads into a fresh branch, runs the full suite once through cached-suite.sh, pushes only the integration branch, and marks the tested PRs ready.
3. A red, refused, or stale integration never publishes unverified changes. Check-only runs the same tests without publication and supports branch-level diagnosis.
4. AGENTS.md and the worker-dispatch guidance document opt-in, coordinator closure, and routing evidence back to workers after a red integration.

## Build Order

Sizing: 1 slice. Ceiling: per `slice/references/sizing.md`. Over: the slice spans the two skills and the shared coordinator command to verify the complete lifecycle.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|---|---|---|---|---|---|---|
| 1 | Batch suite policy | Worker suite selection and tested coordinator close | `.agents/skills/build/SKILL.md`, `.agents/skills/build/references/harness-dispatch.md`, `.agents/skills/wrap-up-session/SKILL.md`, `.agents/skills/wrap-up-session/references/batch-close.md`, `.agents/skills/wrap-up-session/scripts/batch.py`, `.agents/skills/wrap-up-session/scripts/gh_pr.py`, `AGENTS.md`, `specs/fewer-full-suite-runs.md`, `tests/test-suite-batch.sh`, `tests/test-gh-pr.sh`, `.claude-plugin/plugin.json` | — | 1, 2, 3, 4 | `bash tests/run.sh tests/test-suite-batch.sh tests/test-gh-pr.sh` | 11 paths · 3 systems · 4 ACs |

Build prompt:

```text
Invoke `/build` for `specs/suite-batch.md`.
Plan: `## Plan: Run the full suite once for a worker batch` in `tasks/plans/suite-batch.md`, 1 slice, ready set 1.
Files: the declared implementation_paths.
```
