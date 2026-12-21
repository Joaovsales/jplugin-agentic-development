## Plan: Check every PR for wrap-up in CI
> Spec: specs/wrap-up-pr-check.md
- [ ] Check every PR for wrap-up in CI <!-- task-id: plan.specs-wrap-up-pr-check-md -->

### Slice 1/1 — Wrap-up PR check
- [x] Wrap-up PR check — CI job that fails a code PR with no run record or receipt line; docs-only, record-only and skip-line PRs pass
  [x] TDD: tests/test-wrap-up-pr-check.sh § shared matcher — extract the docs-only glob rule from batch.py into one function; batch.py's existing docs-only tests stay green (AC 8)
  [x] TDD: tests/test-wrap-up-pr-check.sh § check — fixture repos for wrapped-up, missing record, missing receipt, base-only Docs only globs, tasks-only, docs plus tasks, base moved after branching, skip line with and without a reason, stale record outside the diff (AC 1–6)
  [x] TDD: tests/test-wrap-up-pr-check.sh § workflow — triggers, read-only permissions, body passed by env or file (AC 7)
  [x] Docs: one sentence in /wrap-up-session § The Pull Request; `Docs only:` line below the AGENTS.md end marker (AC 9, D4)
> Surface: .github/workflows/wrap-up-check.yml, wrap-up-session scripts and SKILL.md, AGENTS.md project block, tests/test-wrap-up-pr-check.sh.

> Dispatched: attempt 1 · gate base 33eeb06a1e7e2eeb94ae51360462dc318bcd4fb8 · 2026-12-21T13:30Z · returned 2026-12-21T13:50Z

> Handover: landed dff8255..a1bd897 — pr_wrapup_check.py with `check(base, head, branch, body) -> (missing, case)`, the wrap-up-check workflow, batch.py's shared `docs_only_match` and `base_docs_only`, the AGENTS.md `Docs only:` line and the SKILL.md sentence
> Do not re-derive: the recap's merged-PR check (#569) imports `check()` from pr_wrapup_check.py; the `Docs only:` globs are read from the merge base, so the PR that adds this line still needs wrap-up
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none (gate integrity: GATE_CHANGED .github/workflows/wrap-up-check.yml, declared in the surface)
