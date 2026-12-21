## Plan: run-ledger-private-usage
> Spec: specs/run-ledger-private-usage.md
> Issue: #594

### Slice 1/2 — Usage-free records
- [x] Usage-free records — record stores session ids only, load_record refuses usage, stats --usage joins the recap's session lines

> Handover: landed 2c18126..003973a — `run_ledger.py record --session` stores `{"id"}` only and no longer imports read_transcript or token_cost; `load_record` refuses `tokens`/`cost_usd` anywhere; `stats --usage PATH` (repeatable, dir or file) joins recap session lines by id with `cse_`/`session_` stripped, greatest cumulative cost per session, cost labelled `(usage store, <e> of <s> sessions estimated[; over k of n merged PRs])`. tests/test-run-ledger.sh, tests/run-ledger-regressions.py and tests/test-wrap-up-pr-check.sh pin AC1–AC3.
> Do not re-derive: PR 596's averaging rule (mean over merged PRs with known usage, `over k of n` suffix, unknown only when none is known) is kept; the token classes are the recap's four.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: `slice.py check --slice 1 --base 2c18126` lists slice 2's later commit as undeclared (it diffs to HEAD); slice 1's own commit touches only its Surface.

### Slice 2/2 — Records migrated
- [x] Records migrated — the 25 records lose their usage, the archive holds it, the callers pass the recap's session id, the eval baseline shows cost ratios

> Handover: landed 003973a..b531f85 — all 27 records under tasks/runs/ (two more merged since planning) are usage-free; 16 known sessions archived to /mnt/project-files/run-ledger/usage-archive.jsonl; `stats --github --usage <archive>` over tasks/runs prints a cost over 10 of 22 merged PRs. Wrap-up and the reference pass `${CLAUDE_CODE_REMOTE_SESSION_ID:-$CLAUDE_CODE_SESSION_ID}`; evals/core/README.md shows with ÷ without cost ratios. tests/test-doc-conventions.sh pins AC5; tests/test-run-ledger.sh § committed records pins AC4.
> Do not re-derive: the archive file is outside the repository; the operator copies it into the data repository's archive/ (outside snapshots/, so the recap ignores it).
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: tests/test-run-ledger.sh § committed records (AC4) landed in slice 1's commit, so `slice.py check --slice 2` reports it untouched.
