## Plan: lean-build-skill
> Spec: specs/lean-build-skill.md
- [x] lean-build-skill <!-- task-id: plan.specs-lean-build-skill-md -->

### Slice 1/5 — Comparison fixtures
- [x] Comparison fixtures — the build-eval fixtures stage one current-format plan for each of three features, one of them with two disjoint ready slices, and the runbook and answer key carry the two arms, the measures, the rule and the unfinished-run handling

> Dispatched: attempt 1 · gate base 0492078 tree · 2026-12-22T20:14Z · returned 2026-12-22T20:16Z

> Handover: landed 0492078..222c709 — three build-eval features each stage one `plans/current.md` (current grammar); `textkit` added (two disjoint slices: `wrap`, `slugify`); runbook and answer key rewritten with the two arms, the measures, the 1.25 rule and unfinished-run handling
> Do not re-derive: the runbook stages the plan with `mv plans/current.md tasks/plans/$SPEC.md`; children need `--append-system-prompt "$(cat AGENTS.md)"` because a cloud child does not load CLAUDE.md; the answer key's Part 1 is the probe source (retrykit 9, confkit 10, textkit 6 ACs)
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none undeclared for this slice's own files

### Slice 2/5 — Rare cases in references
- [x] Rare cases in references — every moved row is in its new file: three new reference files hold parallel dispatch, crash resume and routine branches, `plan-block.md` holds the implicit slice and the legacy-block actions, `SKILL.md` names each conditional reference with its condition, and every citation follows its text

> Dispatched: attempt 1 · gate base 222c709 tree · 2026-12-22T20:16Z · returned 2026-12-22T20:20Z

> Handover: landed 222c709..8d1dd14 — `references/parallel-dispatch.md`, `resume.md`, `routine-branches.md` hold the moved text verbatim under their old headings; `plan-block.md` holds the implicit slice and the four legacy-block actions; review-dispatch-contract cites the new file
> Do not re-derive: tests that pinned moved text now pin it in its new file (doc-conventions, model-tiers, tdd-retirement, slice-close-checks, standards-single-home, routine-escalation-handoff); gate-integrity reports those repoints as ASSERTION_DELETED findings, exit 0
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: untouched: yolo, auto-push, verify-evidence, system-design-planning, routines.md, closure-actions.md (their citations needed no change)

### Slice 3/5 — Goals, reasons and the report
- [x] Goals, reasons and the report — `SKILL.md` matches the disposition table, states outcomes with reasons and the six unconditional rules, lists the report's contents, and meets the word limits

> Dispatched: attempt 1 · gate base 8d1dd14 tree · 2026-12-22T20:20Z · returned 2026-12-22T20:27Z

> Handover: landed 8d1dd14..a706027 — SKILL.md rewritten to 3,486 words (references total 9,042); six unconditional rules up front; report is six contents plus the two proofs; AC classification and evidence merged into one table
> Do not re-derive: arm B for slice 4 is a706027; arm A is the merge base 0492078; Step 0.5's four conditions are still in place for slice 5 to replace
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: untouched: build/references/** and most pinning tests (no change needed)
> [AMBIGUITY] Step 0.5 is "unchanged through slice 3" in the table, but the word limit applies at slice 3 | options: A) keep its wording verbatim and cut elsewhere B) keep its four conditions, the warning and the paragraph, in fewer words | picked: B | reason: the behaviour is unchanged and slice 5 replaces the section anyway

### Slice 4/5 — Comparison run
- [x] Comparison run — twelve runs compare the merge base with the rewritten skill, and the result records a keep or revert recommendation, the word counts and the reference reads

> Dispatched: attempt 1 · gate base a706027 tree · 2026-12-22T20:28Z · returned 2026-12-22T20:40Z

> Handover: landed a706027..HEAD — twelve `claude -p` builds (Builder-tier model, six at a time, interleaved), all finished; `tasks/eval-results/lean-build/2026-12-22/results.md` recommends **keep**: coverage 1.000 vs 1.000, green 1.000 vs 1.000, cost 1.093× arm A (limit 1.25); both textkit B runs opened parallel-dispatch.md, no unneeded reads, no missed triggers
> Do not re-derive: raw transcripts, probe output and dollar costs are in /mnt/project-files/lean-build/comparison-2026-12-22/ and comparison-costs-2026-12-22.json, never in the repo; word counts use `LC_ALL=C wc -w` (a UTF-8 locale counts SKILL.md 47 words higher); the first launch was stopped after a minute because the plugin path named the arm, and all twelve were rerun from neutral paths
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: tests/test-lean-build-skill.sh edited (LC_ALL=C on the word count) outside this slice's Surface
> [AMBIGUITY] AC6 asks for each run's cost, but project policy keeps dollar figures out of the public repository | options: A) dollars in results.md B) cost as a multiple of arm A's mean in results.md, dollars in the private project folder | picked: B | reason: the rule only reads the ratio, and the maintainer has not cleared public cost figures
> [AMBIGUITY] The spec names no model for the twelve runs | options: A) the session's model B) the Builder-tier model | picked: B | reason: same model in both arms is what the rule needs, and the Builder tier is what a build normally runs on
> [AMBIGUITY] Word counts differ by locale (SKILL.md 3,486 in C, 3,533 in C.UTF-8) | options: A) UTF-8 count B) C-locale count, as the spec's 5,586 figure was measured | picked: B | reason: the spec's limits and its measured baseline use the C count; the test now pins LC_ALL=C

### Slice 5/5 — Worktree default
- [x] Worktree default — `/build` enters a worktree by default, stays put on the two signals and carries uncommitted planning files with it

> Dispatched: attempt 1 · gate base a098af6 tree · 2026-12-22T20:40Z · returned 2026-12-22T20:42Z

> Handover: landed a098af6..e1933ac — Step 0.5 enters a worktree by default and stays put on a linked worktree (git-dir differs from git-common-dir) or `CLAUDE_CODE_REMOTE`; uncommitted planning files travel by `git stash push --include-untracked`; yolo and auto-push reworded; the runbook names the second `git worktree list` entry
> Do not re-derive: SKILL.md is 3,489 words (`LC_ALL=C wc -w`), references total 9,052; no hook was added (decision 2)
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: untouched: tests/test-skill-references.sh, tests/test-doc-conventions.sh
