## Plan: Check every PR for wrap-up in CI
> Spec: specs/wrap-up-pr-check.md
> Depends on #584 (wrap-up commits the run record). Build after it merges.
- [ ] Check every PR for wrap-up in CI <!-- task-id: plan.specs-wrap-up-pr-check-md -->

### Slice 1/1 — Wrap-up PR check
- [ ] Wrap-up PR check — CI job that fails a code PR with no run record or receipt line; docs-only, record-only and skip-line PRs pass
  [ ] TDD: tests/test-wrap-up-pr-check.sh § shared matcher — extract the docs-only glob rule from batch.py into one function; batch.py's existing docs-only tests stay green (AC 8)
  [ ] TDD: tests/test-wrap-up-pr-check.sh § check — fixture repos for wrapped-up, missing record, missing receipt, base-only Docs only globs, tasks-only, skip line with and without a reason, stale record outside the diff (AC 1–6)
  [ ] TDD: tests/test-wrap-up-pr-check.sh § workflow — triggers, read-only permissions, body passed by env or file (AC 7)
  [ ] Docs: one sentence in /wrap-up-session § The Pull Request; `Docs only:` line below the AGENTS.md end marker (AC 9, D4)
> Surface: .github/workflows/wrap-up-check.yml, wrap-up-session scripts and SKILL.md, AGENTS.md project block, tests/test-wrap-up-pr-check.sh.
