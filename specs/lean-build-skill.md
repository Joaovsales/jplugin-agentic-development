---
implementation_paths:
  - AGENTS.md
  - .agents/skills/build/SKILL.md
  - .agents/skills/build/references/**
  - .agents/skills/yolo/SKILL.md
  - .agents/skills/auto-push/SKILL.md
  - .agents/skills/verify-evidence/SKILL.md
  - .agents/skills/system-design-planning/SKILL.md
  - .agents/skills/wrap-up-session/references/routines.md
  - .agents/skills/wrap-up-session/references/closure-actions.md
  - .agents/skills/slice/references/plan-block.md
  - tests/test-lean-build-skill.sh
  - tests/test-lean-build-fixtures.sh
  - tests/test-doc-conventions.sh
  - tests/test-routines-contract.sh
  - tests/test-skill-references.sh
  - tests/test-slice-outcome.sh
  - tests/test-routine-escalation-handoff.sh
  - tests/test-skill-invocation-chain.sh
  - tests/test-design-stack-workflow.sh
  - tests/test-design-stack-3d.sh
  - tests/test-design-stack-video.sh
  - tests/test-model-tiers.sh
  - tests/test-tdd-retirement.sh
  - tests/fixtures/build-eval/**
  - tasks/eval-results/lean-build/**
---

# Spec: Lean build skill

> Review: run 1 · 14 findings — 14 applied, 0 declined, 0 open · spec 2c8d9ab44e69 · lean-build-skill.review.md

## Summary

`/build` reads as the common run: one session building its slices in order. It
says what must be true when a slice closes and when the build ends, and why.
Three cases a typical build never meets move to reference files that are read
only when they occur. The skill drops from about 5,000 words to at most 2,200.
A two-arm comparison on two fixture features produces a keep or revert
recommendation, and Joao makes the call. This change builds after
`specs/standards-single-home.md` merges.

## Behavior

### How `/build` is laid out today

`.agents/skills/build/SKILL.md` is one file of about 5,040 words; with its six
reference files (`candidates.md`, `delegated-slice.md`, `design-stack-gates.md`,
`gate-integrity.md`, `harness-dispatch.md`, `run-ledger.md`) the skill is 9,301
words. It runs in this order: Step 0.5 decides whether to enter a worktree from
four conditions (an unattended run, another session in the clone, a plan that
regenerates fixtures, more than six open tasks); Pre-Flight checks the plan and
spec, links the feature issue, takes a green baseline and classifies the
acceptance criteria; Phase 1 builds the slices; Phases 1.5 to 5 verify, review
and validate the finished work; Phase 6 prints a fixed report template and a
"Forbidden completion patterns" list.

### What stays, what moves, what goes

No behaviour is removed except the rows marked *deleted*. Every other row is
kept, in fewer words.

| Today, in `SKILL.md` | After this change |
|---|---|
| Step 0.5: four conditions, and three paragraphs on what a worktree does and does not buy | rewritten as the worktree default below |
| Pre-Flight 1–2: the plan and spec exist, else stop | kept |
| Pre-Flight: UI brief and concept approval | kept as one line pointing at `references/design-stack-gates.md` |
| Pre-Flight 3 and § *Link the Feature Issue* | kept in `SKILL.md`, shortened: the `slice.py link` command, one upsert on `unlinked <id>`, `--approve` only when a person started the build, and the build continues when the upsert fails |
| Pre-Flight 4: grep `tasks/solutions/` | deleted; `AGENTS.md` § *Session Start Checklist* states it |
| Pre-Flight 5–7: project context, test runner, base SHA, baseline through `cached-suite.sh`, the batch-worker skip | kept |
| Pre-Flight 8 and Phase 4's table: classify each criterion and the evidence each class needs | kept, merged into one table |
| Waiting for a background test task; exit 3 is a refusal, not a result | kept |
| The `CACHED_SUITE_*` tuning variables | deleted; `cached-suite.sh` documents them |
| The implicit slice of a plan with no slice headings | moved to `slice/references/plan-block.md` |
| Phase 1: the slice header row, `slice.py ready`, blocked and waiting slices | kept |
| § *Parallel Dispatch Assessment* steps 1–4, the delegation prompt's contents, role-based context injection, the one-message dispatch sentence, the Pi and Codex pointer, and Error Handling's sub-agent failure paragraph | moved to `references/parallel-dispatch.md` |
| § *Who implements a slice* | kept under that name; it points at `references/parallel-dispatch.md` and `references/candidates.md` |
| The gate base snapshot and the `> Dispatched:` line | kept |
| § *Resuming a crashed slice* | moved to `references/resume.md` |
| Step 1: read the blockers' handovers; copy `[AMBIGUITY]` lines to the plan file; a `[BLOCKED]` exit ends the slice | kept |
| Step 2 compliance check and Step 3 fix loop | kept |
| § *Slice Close*: `slice.py check`, the declared checks, `slice_outcome.py`, `gate-integrity.py`, the handover's lines, the unfinished slice, the checkpoint flush, slice status through `/task-registry` | kept under that name |
| § *Legacy block* | deleted from `SKILL.md`; `slice/references/plan-block.md` § *Legacy block* is its one home, and `SKILL.md` names it in one line |
| Phase 1.5 changed verification map | kept |
| Phase 2: one affected-test run over the whole build; the 3D and video gates pointer | kept |
| Every `routine/fix/` paragraph (Phases 1.5, 2 and 4) | moved to `references/routine-branches.md` |
| Phase 3 quality gate, with the affected tests and declared checks re-run | kept |
| Phase 4: up to three validation rounds, and halting when a round repeats the last one's failures | kept |
| Phase 4.5: grep the plan file for `[AMBIGUITY]` lines and show them as one batch without blocking | kept; its output template is deleted |
| Phase 5 backlog update | kept |
| Phase 6 report template, persistence proofs 1–3 and "Forbidden completion patterns" | replaced by the report contents below |
| Error Handling: a spec gap found late adds tasks; a missing build tool is asked about | kept as two lines |

The phase headings keep their numbers and names, and so do § *Who implements a
slice* and § *Slice Close*, because other skills and tests cite them. A citation
of text that moves is repointed to its new file in the same slice.

### Reference files, and when each is read

`SKILL.md` names each file in one line with its condition and holds none of
that case's steps:

| File | New? | Read when |
|---|---|---|
| `references/parallel-dispatch.md` | new | `slice.py ready` names two or more disjoint slices, or building a slice here would crowd out the context the rest of the build needs |
| `references/resume.md` | new | an open slice header's last `> Dispatched:` line has no `returned` |
| `references/routine-branches.md` | new | the build runs on a `routine/fix/` branch |
| `references/design-stack-gates.md` | existing | the plan has UI work |
| `references/candidates.md` | existing | a slice heading carries a `> Candidates: <N>` line, which asks for N competing builds of that slice |

`references/delegated-slice.md` stays the brief a dispatched sub-agent reads; it
is not merged into `parallel-dispatch.md`, because `/debug` and
`/verify-deployment` dispatch with it too. `gate-integrity.md`,
`harness-dispatch.md` and `run-ledger.md` are unchanged in role.

### Rules with reasons

A rule in `SKILL.md` says when it applies and why. Six rules are stated without
a condition, because a script enforces each or breaking it loses work, and these
six are the whole list:

1. A slice header is marked `[x]` only after `slice_outcome.py` exits 0 and the
   handover is written.
2. A test is not deleted, skipped or weakened to pass; `GATE_TAMPERED` stops the
   slice.
3. A slice edits only its Surface, and reports a file outside it as a
   `[SURFACE]` line.
4. Exit 3 from `cached-suite.sh` means no test ran.
5. Tracker writes go through `/task-registry`.
6. `/build` does not push.

### The report

The build ends with a report for a reader who did not watch it. `SKILL.md` lists
six things it contains and gives no fixed layout: what is unfinished or blocked,
first; each slice's `> Outcome:` line; test totals from real command output; the
evidence for each acceptance criterion; the git state, including that nothing
was pushed; the next step. Two proofs stay because scripts and
`/wrap-up-session` depend on them: the `run_ledger.py record` call, and the
check that every `[x]` slice header has its `> Handover:` and an `> Outcome:`
with `slice_result=True`.

### Size

`SKILL.md` is at most 2,200 words. `SKILL.md` and `references/*.md` together are
at most 8,000 words, down from 9,301.

### The comparison

`tests/fixtures/build-eval/` holds two small seed projects, `retrykit` and
`confkit`, with a spec each, and an operator runbook (`README.md`) for running a
candidate `/build` on a copy of a seed and grading it against `answer-key.md`.
The candidate is never told it is being measured. The fixtures were written for
an earlier two-arm comparison and stage a plan format that no longer exists.

They are brought up to date:

- Each feature has one plan file, `plans/current.md`, in the current plan-block
  grammar. `plans/legacy.md` and `plans/design.md` are deleted.
- The runbook stages that plan at `tasks/plans/<spec name>.md` and tells the
  candidate so in the prompt.
- The two arms differ only in the plugin checkout: arm A is master, arm B is
  this branch after slice 3. Both get the same seed, spec, plan, prompt and
  model.
- The staging check is `slice.py ready --plan plans/current.md --spec
  specs/<spec name>.md`, run inside each feature directory. It exits 0 and
  prints a ready slice.
- The measures are AC coverage from the answer key's probe tests, whether the
  run ends on a green suite, and cost. The judge rubric score is reported
  beside them. The test-freeze and design-finding measures of the earlier
  comparison are removed.

The comparison is two runs per arm per feature, eight runs, with the arms
interleaved. The rule is fixed before the first run and written into the
runbook: the recommendation is **keep** when arm B's total AC coverage is at
least arm A's, its number of runs ending on a green suite is at least arm A's,
and its mean cost is at most 1.25 times arm A's. Otherwise it is **revert
slices 2 and 3**. Eight runs cannot resolve a small cost difference, so the
margin is wide and the report gives every run's numbers.

Joao makes the call. On a revert recommendation nothing is reverted by the
build: the PR stays a draft and its description opens with the result.

### Worktree by default

`/build` runs in a git worktree, so that one session's checkout cannot rewrite
files under another session in the same clone. It enters one before the
baseline, through the harness's own worktree tool or
`scripts/bootstrap-worktree.sh`, unless one of these holds:

- The checkout is already a linked worktree (`git rev-parse --git-dir` and
  `--git-common-dir` differ).
- The session runs in a container provisioned for it alone. On Claude Code that
  is `CLAUDE_CODE_REMOTE` being set.

The spec, the plan file, the plan page and the review record travel with the
build. When they are uncommitted in the main checkout, `/build` carries them
into the worktree and leaves the main checkout without them; a `git stash` of
those paths, popped in the worktree, does it. The four conditions and the three
explanatory paragraphs are gone.

This slice is built after the comparison, so the two arms differ only in the
rewrite. The runbook gains one sentence for later use: a candidate on a plugin
with the worktree default builds in the second entry of `git worktree list`,
and is graded there.

## Inputs

- The plan file, the spec and its § Build Order, as today.

## Outputs

- A `SKILL.md` of at most 2,200 words, three new reference files and the six
  existing ones.
- `tasks/eval-results/lean-build/<date>/results.md` with both arms' numbers, the
  rule and the recommendation.

## Edge Cases

- **A test that pins removed wording.** It is rewritten to pin the behaviour in
  its new home, or deleted when the table marks the behaviour *deleted*. It is
  not loosened to pass. Twenty test files name `build/SKILL.md`, and several build the
  path in a way `tests/affected.sh` does not follow, so the Verify command of a
  slice that edits the skill names the eleven that pin its wording.
- **A build with one slice.** It reads `SKILL.md` and no reference file, unless
  the plan has UI work.
- **A run fails for a reason outside the skill**, such as a timeout or a
  refused upsert. That run is repeated once. A second failure is recorded as a
  failed run and counted against its arm.
- **The comparison cannot run in the build session** (no `claude` binary, no
  budget for eight runs). Slice 4 ends on the blocked exit, a `[BLOCKED] <reason>
  | tried: <…> | needs: <…>` line that leaves its header `[ ]`. Slice 5 then
  waits, the other slices stay built, and the PR stays a draft that says the
  comparison is outstanding.
- **A harness other than Claude Code in a per-session container.** It has no
  stated signal, so it enters a worktree. That costs one `git worktree add` and
  breaks nothing.

## Decisions

| # | Question | Decision | Source | Why |
|---|---|---|---|---|
| 1 | Does `/build` always run in a worktree? | Yes, stated as the default in the skill | user | Joao already works this way; a decision table on every build is cost without benefit |
| 2 | Is the worktree default enforced by a hook? | Not now | user | Add a hook only if builds still land in the main checkout |
| 3 | What about a checkout that is already a worktree, or a cloud container? | The session stays where it is, on the two signals in § Worktree by default | assumed | A second worktree buys nothing when no other session shares the checkout |
| 4 | Is the report template kept? | No. A list of contents replaces it, and the two proofs scripts depend on stay | user | — |
| 5 | Is "Forbidden completion patterns" kept? | No, except the `[x]` header check | user | — |
| 6 | How small is the skill? | `SKILL.md` at most 2,200 words; skill plus references at most 8,000 | assumed | The table above keeps every behaviour but five, so the saving comes from moves and shorter wording; these limits are what that yields with a margin |
| 7 | How is the rewrite judged? | The build-eval runbook, two arms, eight runs, rule fixed in advance, recommendation to Joao | assumed | The repository's own practice for a costly change (`tasks/solutions/process/a-pre-registered-keep-or-revert-rule-settles-a-costly-feature.md`); `/eval` Mode B needs three arms and four prompts, which these fixtures do not have |
| 8 | Who acts on a revert recommendation? | Joao. The build reverts nothing | assumed | The earlier comparison left the call to the user, and an automatic revert would undo slices the spec's own criteria require |
| 9 | Does the feature-issue link move to a reference file? | No | assumed | Nearly every build links once, so it is part of the common run |
| 10 | Is the worktree default inside the comparison? | No. It is built after the comparison | assumed | The arms then differ only in the rewrite |

## Acceptance Criteria

- AC1: Each build-eval feature has one plan, `plans/current.md`, and no `legacy.md` or `design.md`; the runbook stages it at `tasks/plans/<spec name>.md`, describes two arms that differ only in the plugin checkout, and carries this spec's measures and rule; and the staging check exits 0 with a ready slice in both feature directories.
- AC2: `references/parallel-dispatch.md`, `references/resume.md` and `references/routine-branches.md` exist, `SKILL.md` names each of the five files in the reference table with its condition and holds none of that case's steps, and `tests/test-citations.sh` passes.
- AC3: Every row of the disposition table holds: a kept behaviour is in `SKILL.md`, a moved one is in the file the table names and not in `SKILL.md`, and a deleted one is in neither.
- AC4: `SKILL.md` has no report template and no "Forbidden completion patterns" section; it lists the six report contents, keeps the run-ledger record and the `[x]` header check, and states the six unconditional rules.
- AC5: `SKILL.md` is at most 2,200 words, and `SKILL.md` plus `references/*.md` total at most 8,000 words.
- AC6: `tasks/eval-results/lean-build/<date>/results.md` records the rule, each run's AC coverage, suite result and cost for both arms, and a keep or revert recommendation that follows from the rule.
- AC7: `/build` enters a worktree by default, stays put on either of the two signals, carries uncommitted planning files into the worktree, and no longer lists the four conditions.

## Implementation Paths

- `AGENTS.md` — workflow step 4, which summarises `/build`.
- `.agents/skills/build/SKILL.md` — the skill.
- `.agents/skills/build/references/**` — the three new files and the six existing ones.
- `.agents/skills/yolo/SKILL.md`, `.agents/skills/auto-push/SKILL.md` — their citations of the isolation step and other `/build` sections.
- `.agents/skills/verify-evidence/SKILL.md`, `.agents/skills/system-design-planning/SKILL.md`, `.agents/skills/wrap-up-session/references/routines.md`, `.agents/skills/wrap-up-session/references/closure-actions.md` — citations of `/build` sections.
- `.agents/skills/slice/references/plan-block.md` — gains the implicit-slice sentence.
- `tests/test-lean-build-skill.sh` — the new assertions for AC2 to AC5 and AC7.
- `tests/test-lean-build-fixtures.sh` — AC1: the staging check in both feature directories and the runbook's arms, measures and rule.
- `tests/test-doc-conventions.sh`, `tests/test-routines-contract.sh`, `tests/test-skill-references.sh`, `tests/test-slice-outcome.sh`, `tests/test-routine-escalation-handoff.sh`, `tests/test-skill-invocation-chain.sh`, `tests/test-design-stack-workflow.sh`, `tests/test-design-stack-3d.sh`, `tests/test-design-stack-video.sh`, `tests/test-model-tiers.sh`, `tests/test-tdd-retirement.sh` — existing assertions that pin `/build` wording.
- `tests/fixtures/build-eval/**` — the comparison fixtures and runbook.
- `tasks/eval-results/lean-build/**` — the comparison's result.

## Build Order

Sizing: 5 slices. Ceiling: per `slice/references/sizing.md`. Over: slices 2 and 3: each edits the build skill together with the tests that pin it, about 20 files across more than two systems, because a section and its pins cannot change in separate slices; slice 3 carries the three criteria that all describe the same rewrite of one file.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Comparison fixtures | the build-eval fixtures stage one current-format plan per feature and the runbook carries the two arms, the measures and the rule | `tests/fixtures/build-eval/**`, `tests/test-lean-build-fixtures.sh` | — | 1 | `bash tests/test-lean-build-fixtures.sh` | about 9 files · 2 systems · 1 AC |
| 2 | Rare cases in references | three new reference files hold parallel dispatch, crash resume and routine branches, `SKILL.md` names each reference with its condition, and every citation follows its text | `.agents/skills/build/SKILL.md`, `.agents/skills/build/references/**`, `.agents/skills/yolo/SKILL.md`, `.agents/skills/auto-push/SKILL.md`, `.agents/skills/verify-evidence/SKILL.md`, `.agents/skills/system-design-planning/SKILL.md`, `.agents/skills/wrap-up-session/references/routines.md`, `.agents/skills/wrap-up-session/references/closure-actions.md`, `.agents/skills/slice/references/plan-block.md`, `AGENTS.md`, `tests/test-lean-build-skill.sh`, `tests/test-doc-conventions.sh`, `tests/test-routines-contract.sh`, `tests/test-skill-references.sh`, `tests/test-slice-outcome.sh`, `tests/test-routine-escalation-handoff.sh`, `tests/test-skill-invocation-chain.sh`, `tests/test-design-stack-workflow.sh`, `tests/test-design-stack-3d.sh`, `tests/test-design-stack-video.sh`, `tests/test-model-tiers.sh`, `tests/test-tdd-retirement.sh` | — | 2 | `bash tests/test-lean-build-skill.sh && bash tests/test-citations.sh && bash tests/test-doc-conventions.sh && bash tests/test-routines-contract.sh && bash tests/test-skill-references.sh && bash tests/test-slice-outcome.sh && bash tests/test-routine-escalation-handoff.sh && bash tests/test-skill-invocation-chain.sh && bash tests/test-design-stack-workflow.sh && bash tests/test-design-stack-3d.sh && bash tests/test-design-stack-video.sh && bash tests/test-model-tiers.sh && bash tests/test-tdd-retirement.sh` | about 28 files · 12 systems · 1 AC |
| 3 | Goals, reasons and the report | `SKILL.md` matches the disposition table, states outcomes with reasons and the six unconditional rules, lists the report's contents, and meets the word limits | `.agents/skills/build/SKILL.md`, `.agents/skills/build/references/**`, `tests/test-lean-build-skill.sh`, `tests/test-doc-conventions.sh`, `tests/test-routines-contract.sh`, `tests/test-skill-references.sh`, `tests/test-slice-outcome.sh`, `tests/test-routine-escalation-handoff.sh`, `tests/test-skill-invocation-chain.sh`, `tests/test-design-stack-workflow.sh`, `tests/test-design-stack-3d.sh`, `tests/test-design-stack-video.sh`, `tests/test-model-tiers.sh`, `tests/test-tdd-retirement.sh` | 2 | 3, 4, 5 | `bash tests/test-lean-build-skill.sh && bash tests/test-citations.sh && bash tests/test-doc-conventions.sh && bash tests/test-routines-contract.sh && bash tests/test-skill-references.sh && bash tests/test-slice-outcome.sh && bash tests/test-routine-escalation-handoff.sh && bash tests/test-skill-invocation-chain.sh && bash tests/test-design-stack-workflow.sh && bash tests/test-design-stack-3d.sh && bash tests/test-design-stack-video.sh && bash tests/test-model-tiers.sh && bash tests/test-tdd-retirement.sh` | about 21 files · 3 systems · 3 ACs |
| 4 | Comparison run | eight runs compare master with the rewritten skill and the result records a keep or revert recommendation | `tasks/eval-results/lean-build/**` | 1, 3 | 6 | `ls tasks/eval-results/lean-build/*/results.md` | 1 file · 1 system · 1 AC |
| 5 | Worktree default | `/build` enters a worktree by default, stays put on the two signals and carries uncommitted planning files with it | `.agents/skills/build/SKILL.md`, `.agents/skills/yolo/SKILL.md`, `.agents/skills/auto-push/SKILL.md`, `tests/fixtures/build-eval/**`, `tests/test-lean-build-skill.sh`, `tests/test-skill-references.sh`, `tests/test-doc-conventions.sh` | 4 | 7 | `bash tests/test-lean-build-skill.sh && bash tests/test-skill-references.sh && bash tests/test-doc-conventions.sh && bash tests/test-bootstrap-worktree.sh` | 7 files · 7 systems · 1 AC |

Build prompt:

```
Invoke `/build` for `specs/lean-build-skill.md`.
Plan: `## Plan: lean-build-skill` in `tasks/plans/lean-build-skill.md`, 5 slices, ready set 1, 2.
Files: AGENTS.md, .agents/skills/build/SKILL.md, .agents/skills/build/references/**, .agents/skills/yolo/SKILL.md, .agents/skills/auto-push/SKILL.md, .agents/skills/verify-evidence/SKILL.md, .agents/skills/system-design-planning/SKILL.md, .agents/skills/wrap-up-session/references/routines.md, .agents/skills/wrap-up-session/references/closure-actions.md, .agents/skills/slice/references/plan-block.md, tests/test-lean-build-skill.sh, tests/test-lean-build-fixtures.sh, tests/test-doc-conventions.sh, tests/test-routines-contract.sh, tests/test-skill-references.sh, tests/test-slice-outcome.sh, tests/test-routine-escalation-handoff.sh, tests/test-skill-invocation-chain.sh, tests/test-design-stack-workflow.sh, tests/test-design-stack-3d.sh, tests/test-design-stack-video.sh, tests/test-model-tiers.sh, tests/test-tdd-retirement.sh, tests/fixtures/build-eval/**, tasks/eval-results/lean-build/**.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: 
- The disposition table is the contract: no behaviour leaves `/build` unless its row says *deleted*.
- The comparison's rule and the 1.25 cost margin are fixed; they are not adjusted after the first run starts.
- A revert recommendation reverts nothing; the PR stays a draft and opens with the result (decision 8).
- Phase headings, *Who implements a slice* and *Slice Close* keep their names.
- No hook enforces the worktree default (decision 2).
- A test that pins removed wording is rewritten or deleted with the behaviour, never loosened.
```
