## Plan: wrap-up-phases
> Spec: specs/wrap-up-phases.md

### Slice 1/7 — Extract spec reconciliation
- [x] Extract spec reconciliation <!-- task-id: plan.specs-wrap-up-phases-md.extract-spec-reconciliation --> — Slice 1/7 of specs/wrap-up-phases.md: the Step 3.2 detail moves to references/spec-reconcile.md and its prose tests are… ([#195](https://github.com/Joaovsales/jplugin-agentic-development/issues/195))
  [x] TDD: test-living-spec-reconciliation prose tokens read references/spec-reconcile.md and SKILL.md links it (AC 3) -> move outcome table, semantic rule, legacy migration, derive-id upsert, write-policy table and report format out of SKILL.md

> Handover: landed 6d370d1 — the reconciliation procedure (outcomes, semantic rule, migration, deferred tasks, write policy, report) lives in `references/spec-reconcile.md`, headings promoted to `##`; SKILL.md keeps the discover command, the one-outcome rule, the `task-registry.py upsert --derive-id` line and the STOP
> Do not re-derive: test-living-spec-reconciliation reads prose from `$SR`; only the heading-order (placement) loop still reads `$WU` and is keyed to `## Step N` — slice 4 re-keys it. The reference's STOP line names the terminal PR assertion in plain text; slice 4 turns it into a § citation once the heading exists
> Surface: none

### Slice 2/7 — Extract routine-only wrap-up rules
- [x] Extract routine-only wrap-up rules <!-- task-id: plan.specs-wrap-up-phases-md.extract-routine-only-wrap-up-rules --> — Slice 2/7 of specs/wrap-up-phases.md: routines.md gains ## Wrap-up on a routine branch and its tests are repointed ([#196](https://github.com/Joaovsales/jplugin-agentic-development/issues/196)) (blocked-by: plan.specs-wrap-up-phases-md.extract-spec-reconciliation)
  [x] TDD: routine-wrapup, step-ledger, escalation-handoff and sweep-routines tokens read routines.md § Wrap-up on a routine branch (AC 2) -> move fix-escalation terminal, ledger rows, draft/linkage table, routine/fix e2e handoff, unattended detection

> Handover: landed 5dc3647 — `references/routines.md` § *Wrap-up on a routine branch* (before § *Edge cases*) holds the fix-escalation terminal, step-ledger rows, branch parsing, the draft/linkage table, the `routine/fix` e2e handoff and unattended detection; SKILL.md keeps one-line pointers citing each `###` by name
> Do not re-derive: the section's intro must not name `/wrap-up-session` — test-routines-contract cuts the `tidy` steps section up to the next `###`, which now runs into this intro. The moved text still says "Step 8.5" (fix terminal, unattended detection); slice 4 renames it. The multi-issue `Closes #A, closes #B` paragraph stayed in SKILL.md for slice 3
> Surface: none

### Slice 3/7 — Extract closure actions
- [x] Extract closure actions <!-- task-id: plan.specs-wrap-up-phases-md.extract-closure-actions --> — Slice 3/7 of specs/wrap-up-phases.md: references/closure-actions.md holds one section per action after pr-sync; negativ… ([#197](https://github.com/Joaovsales/jplugin-agentic-development/issues/197)) (blocked-by: plan.specs-wrap-up-phases-md.extract-routine-only-wrap-up-rules)
  [x] TDD: doc-conventions CI/mergeability/conflict/deploy/record/mark-draft cuts read references/closure-actions.md (AC 2, 3) -> move those sections plus PR re-sync, linkage, handovers, push-failure table
  [x] TDD: review-context and model-tiers negative checks also scan the new reference files (AC 2) -> extend the file lists; add closure-actions.md to instruction-budget's .claude/project.md allowlist

> Handover: landed 723b1f1 — `references/closure-actions.md` holds `##` Handovers, Issue linkage, PR re-sync, Push failures, Mergeability, CI watch and repair, Conflict repair, Deployment verification, Recording the closure, Marking a partial PR draft; SKILL.md's closure-loop table cites each by `§ *Name*`, and § The Pull Request keeps the only `gh pr create`
> Do not re-derive: test-doc-conventions reads these through `ca_section` (cut at the next `## `) and `flat_ca`; test-routine-wrapup's `$ca` must count zero `gh pr create`. The moved text still says "Step 4", "Step 6", "Step 8.5", "§ Done" and the CI/deploy tests still pin "re-enters Step 4" / "Step 6" — slice 4 renames both sides together. `.claude/project.md` is named in § Deployment verification, so closure-actions.md joined the instruction-budget allowlist
> Surface: `undeclared: tasks/todo.md` (the slice-2 close commit); `untouched: tests/test-skill-invocation-chain.sh` — nothing it pins moved in this slice

### Slice 4/7 — Rewrite SKILL.md into five phases
- [x] Rewrite SKILL.md into five phases <!-- task-id: plan.specs-wrap-up-phases-md.rewrite-skill-md-into-five-phases --> — Slice 4/7 of specs/wrap-up-phases.md: five named phases, E2E coverage in Reconcile, one exits table, SKILL.md at most 3… ([#198](https://github.com/Joaovsales/jplugin-agentic-development/issues/198)) (blocked-by: plan.specs-wrap-up-phases-md.extract-closure-actions)
  [x] TDD: instruction-budget asserts SKILL.md ≤300 lines and exactly the five ## phases, no ## Step heading (AC 1) -> rewrite SKILL.md under Bookkeeping/Reconcile/Gate/Ship/Done
  [x] TDD: skill-invocation-chain and living-spec heading-order checks require maintain-verification < e2e < Quality receipt < Full suite (AC 4) -> move E2E coverage into Reconcile
  [x] TDD: routine-wrapup exits loop asserts exactly 6 exits, each section naming § Terminal PR assertion (AC 5) -> single exits table keyed by section name

> Handover: landed 22c381e — SKILL.md is exactly 300 lines under `## Bookkeeping`/`## Reconcile`/`## Gate`/`## Ship`/`## Done`; `### E2E coverage` sits in Reconcile; the exits table keys six rows by `§ *Section*`; the closure-loop action table moved to `closure-actions.md` § *Action map* and the local merge to § *Local worktree merge*. Section names callers cite: No-change exit, Learnings, Task register, Bug documents and project context, Shortcut ledger, Spec reconciliation, Changed verification map, E2E coverage, The closure loop, Quality receipt, Full suite, Commit and push, The Pull Request, Worktree integration, Terminal PR assertion, Report
> Do not re-derive: the budget is spent to the line — anything added to SKILL.md must be paid for elsewhere. Base-branch detection folded into § *No-change exit*. Callers (yolo, auto-push) must now name a **Terminal PR assertion — unattended** row: routines.md § *Unattended detection* already says so. `grep -i` aborts (exit 134) on this Windows host, so the two `maintains before e2e` failures in test-skill-invocation-chain are environmental; the new ordered check uses `grep -F`
> Surface: [SURFACE] +references/closure-actions.md, +references/routines.md, +references/spec-reconcile.md | reason: their "Step N" pointers had to become § names in the same commit as the headings they named

### Slice 5/7 — Repoint caller override tables
- [x] Repoint caller override tables <!-- task-id: plan.specs-wrap-up-phases-md.repoint-caller-override-tables --> — Slice 5/7 of specs/wrap-up-phases.md: the yolo and auto-push override tables cite wrap-up sections by name and drop dea… ([#199](https://github.com/Joaovsales/jplugin-agentic-development/issues/199)) (blocked-by: plan.specs-wrap-up-phases-md.rewrite-skill-md-into-five-phases)
  [x] TDD: routine-wrapup requires yolo and auto-push to name § Terminal PR assertion and carry no "Step 5.1" / "MUST-FIX" row (AC 7) -> rewrite both override tables and the "4 parallel passes" line

> Handover: landed 0f28a9e — yolo and auto-push override tables are keyed by wrap-up section (E2E coverage, Quality receipt, Commit and push, closure-actions.md Deployment verification, Terminal PR assertion — unattended); the Apply Gate and MUST-FIX commit-gate rows are gone, their `gated_auto` rule lives in the Quality receipt row; auto-push no longer claims "4 parallel passes"; both cite § *Worktree integration* instead of Step 7.5
> Do not re-derive: test-doc-conventions M2 still needs `gated_auto` in both callers — keep it in the Quality receipt row. The caller loop in test-routine-wrapup resolves every cited § against wrap-up's headings, so a renamed wrap-up section fails there first
> Surface: none

### Slice 6/7 — Repoint remaining step citations
- [x] Repoint remaining step citations <!-- task-id: plan.specs-wrap-up-phases-md.repoint-remaining-step-citations --> — Slice 6/7 of specs/wrap-up-phases.md: every other wrap-up step-number reference becomes a § citation ([#200](https://github.com/Joaovsales/jplugin-agentic-development/issues/200)) (blocked-by: plan.specs-wrap-up-phases-md.rewrite-skill-md-into-five-phases)
  [x] TDD: doc-conventions greps .agents, .claude, README, AGENTS.md for `wrap-up… Step N` / `§ 5.1` and finds nothing; test-citations resolves each new § (AC 6) -> rewrite build, quality-gate, tidy, memory-maintain, verify-evidence, sync, system-design-planning, closure.py docstring, pre-push comment, test-closure label

> Handover: landed d186ef1 — build, quality-gate, tidy, memory-maintain, verify-evidence, system-design-planning, the closure.py docstring, the pre-push comment, the test-closure label and AGENTS.md now cite `/wrap-up-session` § *Name*; system-design-planning's Apply Gate cite points at `.agents/skills/quality-gate/SKILL.md` § *Apply Gate*, where the gate now lives
> Do not re-derive: test-doc-conventions' last block flattens every tracked file under .agents, .claude/agents, README.md and AGENTS.md, fails on `wrap-up… (Step N` / `§ 5.1` across line breaks, and resolves each `/wrap-up-session` § citation against the SKILL.md and references headings (non-vacuous at ≥8). sync/SKILL.md needed no edit
> Surface: [SURFACE] +AGENTS.md | reason: its § Workflow cited `/wrap-up-session` Step 6 and the AC grep covers it; [SURFACE] +.agents/skills/verify-deployment/SKILL.md | reason: its push-failure citation pointed at Step 7 — slice 7 rewrites the table itself

### Slice 7/7 — Fix behavioral drift in callers
- [x] Fix behavioral drift in callers <!-- task-id: plan.specs-wrap-up-phases-md.fix-behavioral-drift-in-callers --> — Slice 7/7 of specs/wrap-up-phases.md: verify-deployment merges, persona and lane wording corrected, spec diagram updated ([#201](https://github.com/Joaovsales/jplugin-agentic-development/issues/201)) (blocked-by: plan.specs-wrap-up-phases-md.repoint-remaining-step-citations)
  [x] TDD: doc-conventions forbids `pull --rebase` in verify-deployment (AC 8) -> its push-failure table merges per § Conflict repair
  [x] TDD: agents test forbids "dispatched by /wrap-up-session" in both code-reviewer copies (AC 9) -> edit both descriptions
  [x] TDD: doc-conventions extends the "review passes" ban from routines.md to task-registry/lanes/*.md and README (AC 10) -> reword lanes, README flow line, quality-receipt-closure step diagram

> Handover: landed 498f26a — verify-deployment's non-fast-forward row merges `origin/<branch>` (never rebase, never force) citing closure-actions.md § *Conflict repair*; both code-reviewer copies name only /quality-gate; the seven lane files and README say wrap-up checks the quality receipt; the quality-receipt-closure spec's interaction diagram, contract rows and implementation paths name wrap-up sections
> Do not re-derive: the wrap-up description changed too (it claimed code review), so README's rendered skills table was re-run with scripts/render-skills-table.py. The README flow still lists /security-scan as a step before wrap-up although the gate's phase 3 owns it now — outside this spec, left alone
> Surface: [SURFACE] +.agents/skills/wrap-up-session/SKILL.md | reason: its frontmatter description is the source README's table renders from
