---
implementation_paths:
  - .github/workflows/wrap-up-check.yml
  - .agents/skills/wrap-up-session/scripts/pr_wrapup_check.py
  - .agents/skills/wrap-up-session/scripts/batch.py
  - .agents/skills/wrap-up-session/SKILL.md
  - AGENTS.md
  - tests/test-wrap-up-pr-check.sh
---
# Spec — check every PR for wrap-up in CI

> Review: run 1 · 5 findings — 5 applied, 0 declined, 0 open · spec 9e02fe5925e6 · wrap-up-pr-check.review.md

## Behavior

A CI job runs on every pull request and fails when the PR changes code but
carries no sign that `/wrap-up-session` ran. It is the check the weekly
session recap is planned to run over merged PRs (PR #569's
`specs/session-recap.md`, not yet on master), done at the moment the PR exists
instead of on Monday. Nothing runs inside a session: a session
that never opens a PR built nothing to check, and a session that opens one is
checked whatever surface it ran on (local, cloud, project thread).

A PR body with a `Quality receipt: STOP` verdict fails even when the PR meets
one of the pass conditions. For other verdicts, including HOLD, the job passes
when any one of these holds:

1. **Wrapped up**: the PR's diff adds or changes a `tasks/runs/*.json` record
   whose `branch` is the PR's head branch, and the PR body has a line that
   starts with `Quality receipt:`.
2. **Docs or records only**: every path the PR changes either matches the
   `Docs only:` globs declared in the merge base's `AGENTS.md` (the same rule
   wrap-up's suite skip uses, `batch.py`, #525) or is under `tasks/`. A
   docs-only session that also commits its run record or a todo row still
   passes. The PR cannot widen the globs for itself: they are read from the
   merge base.
3. **Skipped on purpose**: the PR body has a line
   `Wrap-up: skipped — <reason>` with a non-empty reason, for a change too
   small to need the gate. The job passes and writes the reason to the job
   summary, so a reviewer sees it and the recap can count it.

Otherwise it fails with one line per missing item (`no run record for
<branch> in the diff`, `no Quality receipt: line in the PR body`) and the
three ways to pass (wrapped up, docs or records only, skip line). Success is silent (AGENTS.md § *Observability
Discipline*).

## Inputs

The `pull_request` event: base and head SHAs, head branch name and body. A
full-history checkout of the head commit. "The PR's diff" is always
`git diff --no-renames --name-only $(git merge-base <base> <head>) <head>`, and
the `Docs only:` globs are read from `<merge-base>:AGENTS.md`, as `batch.py`
does: commits that landed on the base branch after the PR branched never count
as the PR's changes, and a record that reached master that way is not in the
diff. No GitHub API call and no token
beyond `contents: read`.

## Outputs

Exit 0 (silent, or one summary line for a skip) or exit 1 with the missing
items or STOP diagnostic. The script prints the same lines locally, so a
session can run it before pushing: `python3 pr_wrapup_check.py --base <sha> --head <sha>
--branch <name> --body-file <file>`.

## Edge Cases

- **Record pushed after the PR opens.** Wrap-up opens the PR, then commits and
  pushes the run record (#584, `specs/wrap-up-check-in-recap.md` D6), so the first run on `opened` fails and the
  record's push (`synchronize`) turns it green. Accepted: the red lasts one
  push, and a PR that stays red is exactly the signal.
- **Body edited later.** The workflow also runs on `edited`, so adding the
  receipt or skip line re-runs the check without a push. Its own workflow
  file keeps that trigger from re-running the full test suite.
- **Draft PRs** are checked too. A batch worker's draft PR is wrapped up by
  its worker, so it passes like any other.
- **Renames** count at both paths (`--no-renames`), as in `batch.py`: code
  moved under a docs glob is not docs.
- **No `Docs only:` line** in the base `AGENTS.md` (this repo since #684):
  case 2 passes only `tasks/`-only PRs until one is declared (D4), so a
  docs-only PR carries a run record, a `Quality receipt:` line, or a
  `Wrap-up: skipped — <reason>` line.
- **A malformed `Docs only:` glob** in the base fails the job with the glob
  named, instead of silently treating nothing as docs.
- **A stale record**: a record for the same branch from an earlier PR that is
  not in this PR's diff does not count. Only records the diff touches count.
- **Fork PRs** run with the same read-only token; nothing in the job needs a
  secret.

## Decisions

| ID | Decision | Options | Recommended | Wrong when | Status |
|----|----------|---------|-------------|------------|--------|
| D1 | Where wrap-up is checked | A) a CI job on every PR; B) the weekly recap only; C) a conditional Stop hook | A | B is right if a week's delay cost nothing; C was rejected (per-session Stop hook). Owner chose A, 2026-12-20 | settled |
| D2 | Docs-only PRs | A) pass with no record or receipt, via the base's `Docs only:` globs; B) always require wrap-up | A | B is right if docs changed behaviour; owner asked for A, 2026-12-20 | settled |
| D3 | How a simple non-docs change opts out | A) a `Wrap-up: skipped — <reason>` line in the PR body; B) a diff-size threshold; C) both | A | B is right if size tracked risk, but a two-line SKILL.md edit can change behaviour a lot. Owner chose A, 2026-12-20 | settled |
| D4 | This repo's `Docs only:` globs | A) `README.md docs/** specs/**` below the AGENTS.md end marker; B) declare none | A, superseded 2026-12-24 by #684: the line is deleted. README.md and specs/spec-review.md are asserted on directly; every tracked file outside tasks/ and specs/ is grepped by the whole-tree sweeps, so all of `docs/**` is read; `specs/` is grepped by `test-doc-conventions.sh` for a retired `/slice` option. Too little is left to declare, so B now stands | B is right if spec-only PRs needed the gate; `.agents/**` is the product and stays code either way. The same line also turns on wrap-up's suite skip | settled |
| D5 | Where the job lives | A) its own `.github/workflows/wrap-up-check.yml`; B) a job in `tests.yml` | A | B is right if the `edited` trigger did not re-run the full suite on every body edit | settled |
| D6 | The docs-only rule | A) one function in `batch.py` that the check imports; B) a copy in the check | A | B is right if the two rules were meant to differ | settled |
| D7 | Blocking | A) advisory until the owner marks it required; B) make it required in this change | A | B needs a repo setting, not code; `master` has no branch protection today | settled |
| D8 | The recap's planned merged-PR check (PR #569, not on master) | A) calls this script's `check(base, head, branch, body)`, which returns the missing items (empty when it passes) and the pass case; B) keeps its own rule | A | B is right if "wrapped up" meant something different after merge. Until #569 is built nothing calls `check()` but the CLI | settled |

## Build Order

Sizing: 1 slice. Ceiling: per `slice/references/sizing.md`. Over: none.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Wrap-up PR check | A CI job fails a code PR with no run record or receipt line; docs-only, record-only and skip-line PRs pass | `.github/workflows/wrap-up-check.yml`, `.agents/skills/wrap-up-session/scripts/pr_wrapup_check.py`, `.agents/skills/wrap-up-session/scripts/batch.py`, `.agents/skills/wrap-up-session/SKILL.md`, `AGENTS.md`, `tests/test-wrap-up-pr-check.sh` | — | 1, 2, 3, 4, 5, 6, 7, 8, 9 | `bash tests/run.sh tests/test-wrap-up-pr-check.sh tests/test-suite-batch.sh` | 6 files · 2 systems · 9 ACs |

Build prompt:

```
Invoke `/build` for `specs/wrap-up-pr-check.md`.
Plan: `## Plan: Check every PR for wrap-up in CI` in `tasks/plans/wrap-up-pr-check.md`, 1 slice, ready set <1>.
Files: .github/workflows/wrap-up-check.yml, .agents/skills/wrap-up-session/scripts/pr_wrapup_check.py, .agents/skills/wrap-up-session/scripts/batch.py, .agents/skills/wrap-up-session/SKILL.md, AGENTS.md, tests/test-wrap-up-pr-check.sh.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
3. Close the slice with a `> Handover:` line, then run `/quality-gate` and `/wrap-up-session`.
Constraints: no GitHub API call and `contents: read` only; the body never reaches the shell unquoted; `Docs only:` globs and the diff come from the merge base.
```

## Acceptance Criteria

1. A PR whose diff adds a run record for its head branch and whose body has a
   `Quality receipt:` line other than STOP passes, silently.
2. A PR that changes a file under `.agents/` with neither fails, naming both
   missing items and the three ways to pass; with only one, it names the other.
3. A PR whose every changed path matches the base's `Docs only:` globs passes
   with no record or receipt; the same PR fails when the globs come only from
   the PR's own `AGENTS.md` edit.
4. A PR that changes only `tasks/**` passes, and so does one that mixes
   `Docs only:` paths with `tasks/**` paths.
5. A PR body with `Wrap-up: skipped — <reason>` and no STOP receipt passes
   and prints the reason. `Wrap-up: skipped —` with an empty reason fails.
6. A record for the branch that is not in the PR's diff does not count,
   including one that reached the base branch after the PR branched.
7. The workflow runs on `opened`, `synchronize`, `reopened`, `edited` and
   `ready_for_review`, with `contents: read` only, and passes the body to the
   script through a file or environment variable, never interpolated into the
   shell.
8. `batch.py mode wrap-up --base` gives the same docs-only answer as before
   (its existing tests stay green).
9. `/wrap-up-session` names the check and the skip line in one sentence where
   it writes the receipt line and the run record.
10. A `Quality receipt: STOP` line fails the check even with a run record,
    a skip reason or docs-only changes (#681).

## Implementation Paths

- `.agents/skills/wrap-up-session/scripts/pr_wrapup_check.py` — the check.
- `.agents/skills/wrap-up-session/scripts/batch.py` — the shared docs-only matcher (D6).
- `.github/workflows/wrap-up-check.yml` — the job (D5).
- `.agents/skills/wrap-up-session/SKILL.md` — one sentence on the check (AC 9).
- `AGENTS.md` — the `Docs only:` line below the end marker (D4).
- `tests/test-wrap-up-pr-check.sh` — fixture repos for AC 1–8.
