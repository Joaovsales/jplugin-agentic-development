---
implementation_paths:
  - .agents/skills/build/SKILL.md
  - .agents/skills/build/references/**
  - .agents/references/review-dispatch-contract.md
  - .agents/skills/yolo/SKILL.md
  - .agents/skills/auto-push/SKILL.md
  - .agents/skills/verify-evidence/SKILL.md
  - .agents/skills/system-design-planning/SKILL.md
  - .agents/skills/wrap-up-session/references/routines.md
  - .agents/skills/wrap-up-session/references/closure-actions.md
  - .agents/skills/slice/references/plan-block.md
  - tests/test-lean-build-skill.sh
  - tests/test-lean-build-fixtures.sh
  - tests/test-lean-build-results.sh
  - tests/test-doc-conventions.sh
  - tests/test-routines-contract.sh
  - tests/test-skill-references.sh
  - tests/test-routine-escalation-handoff.sh
  - tests/test-skill-invocation-chain.sh
  - tests/test-design-stack-workflow.sh
  - tests/test-design-stack-3d.sh
  - tests/test-design-stack-video.sh
  - tests/test-model-tiers.sh
  - tests/test-tdd-retirement.sh
  - tests/test-suite-batch.sh
  - tests/test-slice-close-checks.sh
  - tests/test-standards-single-home.sh
  - tests/fixtures/build-eval/**
  - tasks/eval-results/lean-build/**
---

# Spec: Lean build skill

> Superseded in part by #671: rule 3 now holds only parallel-dispatched slices to their Surface; in-session slices follow AGENTS.md § *Changing Code* and report out-of-surface files.

> Origin: #471 (progressively disclose build policy without losing applicable safeguards) · § *Issue #471* maps its criteria
> Review: run 2 · 20 findings — 20 applied, 0 declined, 0 open · spec 01698a85e6af · lean-build-skill.review.md

## Summary

`/build` reads as the common run: one session building its slices in order. It
says what must be true when a slice closes and when the build ends, and why.
Three cases a typical build never meets move to reference files that are read
only when they occur. The skill drops from about 5,600 words to at most 3,500.
A two-arm comparison on three fixture features produces a keep or revert
recommendation, and Joao makes the call.

This change builds after `specs/slice-close-checks.md` and
`specs/standards-single-home.md` have both merged, in that order. It describes
`/build` as those two leave it.

## Behavior

### How `/build` is laid out when this spec builds

`.agents/skills/build/SKILL.md` is one file. After `specs/slice-close-checks.md`
it is about 5,750 words, and about 10,100 with its six reference files
(`candidates.md`, `delegated-slice.md`, `design-stack-gates.md`,
`gate-integrity.md`, `harness-dispatch.md`, `run-ledger.md`).
`specs/standards-single-home.md` then removes its `Model Routing` and
`Claude Code Enhancements` sections, which leaves about 5,600 words. The
declared checks are the `Lint:` and `Typecheck:` commands a project declares
below the `AGENTS.md` end marker. `/build` runs them once in Phase 2 and again
after the quality gate, and they do not gate a slice
(`specs/slice-close-checks.md`). The comparison measures the real counts at the
commit this branch starts from.

The skill runs in this order: Step 0.5 decides whether to enter a worktree from
four conditions (an unattended run, another session in the clone, a plan that
regenerates fixtures, more than six open tasks); Pre-Flight checks the plan and
spec, links the feature issue, takes a green baseline and classifies the
acceptance criteria; Phase 1 builds the slices; Phases 1.5 to 5 verify, review
and validate the finished work; Phase 6 prints a fixed report template and a
"Forbidden completion patterns" list.

### What stays, what moves, what goes

No behaviour is removed except the rows marked *deleted*. Every other row is
kept, in fewer words. A *moved* row is in the file the table names and not in
`SKILL.md`. A part of `SKILL.md` that the table does not name is kept: the file
changes between this spec and its build, and nothing is dropped because a row
is missing.

| In `SKILL.md` when this spec builds | After this change |
|---|---|
| Step 0.5: the four conditions and "otherwise stay in the clone"; how to enter a worktree, with the warning against a bare `git worktree add`; one paragraph on what a worktree does and does not buy | unchanged through slice 3. Slice 5 replaces the conditions with the worktree default below, keeps how to enter and the warning, and deletes the paragraph (AC7) |
| Pre-Flight 1–2: the plan and spec exist, else stop | kept |
| Pre-Flight: UI brief and concept approval | kept as one line pointing at `references/design-stack-gates.md` |
| Pre-Flight 3 and § *Link the Feature Issue* | kept in `SKILL.md`, shortened: the `slice.py link` command, one upsert on `unlinked <id>`, `--approve` only when a person started the build, and the build continues when the upsert fails |
| Pre-Flight 4: grep `tasks/solutions/` | deleted; `AGENTS.md` § *Session Start Checklist* states it |
| Pre-Flight 5–7: project context, test runner, base SHA, baseline through `cached-suite.sh`, the batch-worker skip | kept |
| Pre-Flight 8 and Phase 4's table: classify each criterion and the evidence each class needs | kept, merged into one table |
| **Wait once**: tests run through `cached-suite.sh` and are waited for as `references/waiting.md` says, and a refusal is a wait, not a test result | kept |
| The `CACHED_SUITE_MAX_WAIT_SECONDS` sentence | deleted; `cached-suite.sh` documents the variable |
| The implicit slice of a plan with no slice headings | moved to `slice/references/plan-block.md` |
| Phase 1: the slice header row, `slice.py ready`, blocked and waiting slices | kept |
| § *Parallel Dispatch Assessment* steps 1–4, § *Delegation prompt must include*, role-based context injection, the one-message dispatch sentence, the Pi and Codex pointer, and Error Handling's sub-agent failure paragraph | moved to `references/parallel-dispatch.md`, each under its present heading |
| § *Who implements a slice* | kept under that name; it points at `references/parallel-dispatch.md` and `references/candidates.md` |
| The gate base snapshot and the `> Dispatched:` line | kept |
| § *Resuming a crashed slice* | moved to `references/resume.md` |
| Step 1: read the blockers' handovers; copy `[AMBIGUITY]` lines to the plan file; a `[BLOCKED]` exit ends the slice | kept |
| Step 2 compliance check and Step 3 fix loop | kept |
| § *When the evidence stops changing*: attempts, progress and stalls, the `> Tried:` line, the one reset, the blocker line and the four owners | kept under that name |
| § *Slice Close*: every criterion has a passing test and each `Test first` criterion ran through `/tdd`; `slice.py check`, `slice_outcome.py`, `gate-integrity.py`, the handover's lines, the unfinished slice, the checkpoint flush, slice status through `/task-registry` | kept under that name |
| § *Legacy block*: four actions `/build` takes on a legacy block (each `TDD:` row is marked `[x]` as it passes; an unfinished slice writes `unfinished: <rows>`; an `[x]` header with a `[ ]` child row is a forbidden state; the report counts nested rows) | moved to the `/build` row of `slice/references/plan-block.md` § *Legacy block*; `SKILL.md` names that section in one line |
| Phase 1.5 changed verification map | kept |
| Phase 2: one affected-test run over the whole build; the declared checks, run once, where only an error in a file the build changed or a check that cannot run is a failure; the 3D and video gates pointer | kept |
| Every `routine/fix/` paragraph (Phases 1.5, 2 and 4) | deleted: no lane runs `/build` on a `routine/fix/` branch, and the one rule that still applies, a verification that cannot start, is in `/debug` § Phase 3 (`specs/debug-owns-bug-fixes.md`) |
| Phase 3 quality gate, with the affected tests and declared checks re-run | kept |
| Phase 4: up to three validation rounds, and halting when a round repeats the last one's failures | kept |
| Phase 4.5: grep the plan file for `[AMBIGUITY]` lines and show them as one batch without blocking | kept; its output template is deleted |
| Phase 5 backlog update | kept |
| Phase 6 report template, persistence proofs 1–3 and "Forbidden completion patterns" | replaced by the report contents below |
| Error Handling: a failing fix points at § *When the evidence stops changing*; a spec gap found late adds tasks; a missing build tool is asked about | kept as three lines |

The phase headings keep their numbers and names, and so do § *Who implements a
slice*, § *Slice Close* and § *When the evidence stops changing*, because other
skills, `model-routing.md`, `mods/session-viz` and tests cite them. A citation
of text that moves is repointed to its new file in the same slice. That
includes `.agents/references/review-dispatch-contract.md`, which cites
§ *Delegation prompt must include* in `/build`, and the assertion in
`tests/test-standards-single-home.sh` that pins the one-message dispatch
sentence and the Pi and Codex pointer under `/build`'s
§ *Parallel Dispatch Assessment*: it is rewritten to pin them in
`references/parallel-dispatch.md`.

### Reference files, and when each is read

Four reference files are conditional. `SKILL.md` names each in one line with
its condition and holds none of that case's steps:

| File | New? | Read when |
|---|---|---|
| `references/parallel-dispatch.md` | new | `slice.py ready` names two or more disjoint slices, or building a slice here would crowd out the context the rest of the build needs |
| `references/resume.md` | new | an open slice header's last `> Dispatched:` line has no `returned` |
| `references/design-stack-gates.md` | existing | the plan has UI work |
| `references/candidates.md` | existing | a slice heading carries a `> Candidates: <N>` line, which asks for N competing builds of that slice |

The other four are not conditional and do not change role. `run-ledger.md`,
`gate-integrity.md` and `harness-dispatch.md` each document a command or a
harness detail that a step of `SKILL.md` cites, and any build may open them.
`delegated-slice.md` stays the brief a dispatched sub-agent reads; it is not
merged into `parallel-dispatch.md`, because `/debug` and `/verify-deployment`
dispatch with it too.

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

`SKILL.md` is at most 3,500 words. `SKILL.md` and `references/*.md` together are
at most 9,600 words. A kept behaviour is never dropped to meet a limit: the
wording gets shorter, and the disposition table decides what stays. Words are
counted as GNU `wc -w` counts them in the C locale: a whitespace-separated token
is a word when it holds a printable ASCII character, so a standalone `§`, `—` or
`→` is not. A UTF-8 locale, and uutils `wc` on any locale, count those too.

### The comparison

`tests/fixtures/build-eval/` holds two small seed projects, `retrykit` and
`confkit`, with a spec each, an operator runbook (`README.md`) for running a
candidate `/build` on a copy of a seed, and `answer-key.md`, which lists each
feature's acceptance criteria and what a probe must show for each. The
candidate is never told it is being measured. The fixtures were written for an
earlier two-arm comparison and stage a plan format that no longer exists.

They are brought up to date:

- Each feature has one plan file, `plans/current.md`, in the current plan-block
  grammar. `plans/legacy.md` and `plans/design.md` are deleted.
- A third feature, `textkit`, is added: a seed project, a spec with two slices
  that have disjoint Surfaces and no blocker between them (two independent
  pure functions, each in its own module with its own test file), a plan, and
  its section in the answer key. It is the one case in which a reference
  file's condition holds: `slice.py ready` names two disjoint slices, so
  `references/parallel-dispatch.md` applies. `retrykit` (two slices, the second
  blocked by the first) and `confkit` (one slice) meet no condition.
- The runbook stages the plan at `tasks/plans/<spec name>.md` and tells the
  candidate so in the prompt.
- The two arms differ only in the plugin checkout: arm A is a worktree at the
  commit this branch forked from master (`git merge-base origin/master HEAD`),
  arm B is this branch after slice 3. Both get the same seed, spec, plan,
  prompt and model.
- The staging check is `slice.py ready --plan plans/current.md --spec
  specs/<spec name>.md`, run inside each feature directory. It exits 0 and
  prints one ready slice for `retrykit` and `confkit` and two for `textkit`.
- The measures are AC coverage, whether the run ends on a green suite, and
  cost. A run's AC coverage is the share of the feature's criteria its probe
  shows covered. The builder of slice 4 writes one probe script per feature
  from the answer key before the first run and keeps them in
  `tasks/eval-results/lean-build/<date>/probes/`.
- `answer-key.md` keeps its AC coverage part and gains `textkit`. Its judge
  rubric, its design-finding part and its test-freeze part are deleted, and its
  keep-or-revert part carries this spec's rule. No judge model scores the runs.
- Two things are reported beside the measures and do not enter the rule. The
  first is size: the word counts of `SKILL.md` and of each reference file in
  both arms. The second is reference reads: for each arm B run, which of the
  four conditional reference files the candidate opened, read from the
  transcript, beside the conditions that held in that run. A file opened
  without its condition is an unneeded read. A condition that held with its
  file unopened is a missed trigger. The result lists both, says so when there
  are none, and names the four conditions no fixture meets, which the
  comparison leaves unmeasured.

The comparison is two runs per arm per feature, twelve runs, with the arms
interleaved. The rule is fixed before the first run and written into the
runbook and the answer key: the recommendation is **keep** when, over the
graded runs, arm B's mean AC coverage is at least arm A's, its share of runs
ending on a green suite is at least arm A's, and its mean cost is at most 1.25
times arm A's. Otherwise it is **revert slices 2 and 3**. Twelve runs cannot
resolve a small cost difference, so the margin is wide and the report gives
every run's numbers. The result claims no saving from word counts: cost is what
the runs measured.

A run that does not finish is handled by its cause, and the runbook says so:

- The `claude` process exits with an error before the candidate's final
  message, such as an API or authentication error. The run is repeated once. A
  repeat that fails the same way is recorded as `no_result`, left out of the
  means and named in the result.
- The run hits the runbook's one-hour limit. It is graded on what exists and
  flagged `timed_out`.
- The candidate stops by itself. That is an arm result, graded on what exists.
  It includes a candidate that stops at the fixture's refused upsert, because
  `/build` continues when the upsert fails. The runbook's sentence that calls
  this a run failure is rewritten.

Joao makes the call. The build reverts nothing. On a revert recommendation
slice 5 is not built: it ends on the blocked exit, a `[BLOCKED] <reason> |
tried: <…> | needs: <…>` line that names the recommendation and leaves its
header `[ ]`, and the build's report and the PR description open with the
result.

### Issue #471

Issue #471 asks for build policy to be disclosed progressively without losing
the safeguards that apply. This spec is that change for `/build`. Its criteria
map as follows:

| #471 asks | Where this spec meets it |
|---|---|
| Every moved mandatory rule has one reachable source and a tested trigger | The disposition table gives each moved row one file (AC2, AC3). `SKILL.md` names each conditional reference with its condition, which `tests/test-lean-build-skill.sh` asserts, and `tests/test-citations.sh` proves each pointer resolves (AC2). The `textkit` runs exercise one trigger, parallel dispatch, in real builds (AC6) |
| Protected-test edits and visual-review requirements stay enforced | `gate-integrity.py` stays in § *Slice Close* and is the second unconditional rule. The UI gates stay in `references/design-stack-gates.md` behind the "plan has UI work" pointer, and the three `tests/test-design-stack-*.sh` files pin them (AC3) |
| New paid access stays enforced; an ordinary correction does not load retired ROOT/CPU qualification policy | Neither rule is in this repository's `/build`: both belong to the project the issue was filed from, so nothing moves. What holds here is that a build with no condition reads none of the four conditional reference files, and the comparison reports every unneeded read (AC6) |
| Publish the measured instruction size and the missed triggers, negative results included, and forecast no saving from bytes | `results.md` gives the word counts, the reference reads with every unneeded read and missed trigger, and cost from the runs (AC6) |

The issue's reproduction replays four prompts, one per safeguard. This spec
replays one condition, parallel dispatch. The two safeguards that exist here
are checked by the tests above, and the result names the four conditions it did
not exercise.

### Worktree by default

`/build` runs in a git worktree, so that one session's checkout cannot rewrite
files under another session in the same clone. It enters one before the
baseline, through the harness's own worktree tool or
`scripts/bootstrap-worktree.sh`, unless one of these holds:

- The checkout is already a linked worktree: `git rev-parse
  --path-format=absolute --git-dir` and the same command with
  `--git-common-dir` print different paths.
- The session runs in a container provisioned for it alone. On Claude Code that
  is `CLAUDE_CODE_REMOTE` being set.

The warning against a bare `git worktree add` stays, with its reason: a fresh
worktree has no dependencies and no environment files, so a suite that gates on
them skips tests and reports green.

The spec, the plan file, the plan page (`specs/<feature>.plan.html`) and the
review record travel with the build. When any of them is uncommitted in the
main checkout, tracked or not, `/build` carries it into the worktree and leaves
the main checkout without it: `git stash push --include-untracked --` followed
by those of the four paths that exist, then `git stash pop` in the worktree.
The four conditions and the paragraph on what a worktree does and does not buy
are gone.

This slice is built after the comparison, so the two arms differ only in the
rewrite. The runbook gains one sentence for later use: a candidate on a plugin
with the worktree default builds in the second entry of `git worktree list`,
and is graded there.

## Inputs

- The plan file, the spec and its § Build Order, as today.

## Outputs

- A `SKILL.md` of at most 3,500 words, two new reference files and the six
  existing ones.
- `tasks/eval-results/lean-build/<date>/results.md` with both arms' numbers, the
  rule, the recommendation, the word counts and the reference reads, and the
  probe scripts beside it.
- A PR description that carries `Closes #471`.

## Edge Cases

- **A test that pins removed wording.** It is rewritten to pin the behaviour in
  its new home, or deleted when the table marks the behaviour *deleted*. It is
  not loosened to pass. Several test files build the path of `build/SKILL.md`
  in a way `tests/affected.sh` does not follow, so the Verify command of a
  slice that edits the skill names the thirteen files that pin its wording.
- **A build that meets no condition.** It reads none of the four conditional
  reference files. It may open `run-ledger.md`, `gate-integrity.md` or
  `harness-dispatch.md` from the step that cites it.
- **The comparison cannot run in the build session** (no `claude` binary, no
  budget for twelve runs). Slice 4 ends on the blocked exit and its header
  stays `[ ]`. Slice 5 then waits, the other slices stay built, and the build's
  report and the PR description open by saying the comparison is outstanding.
- **A harness other than Claude Code in a per-session container.** It has no
  stated signal, so it enters a worktree. That costs one extra worktree and
  breaks nothing.
- **A planning file that does not exist**, such as a spec with no review
  record. It is left out of the stash command, which fails on a path that
  matches nothing.

## Decisions

| # | Question | Decision | Source | Why |
|---|---|---|---|---|
| 1 | Does `/build` always run in a worktree? | Yes, stated as the default in the skill | user | Joao already works this way; a decision table on every build is cost without benefit |
| 2 | Is the worktree default enforced by a hook? | Not now | user | Add a hook only if builds still land in the main checkout |
| 3 | What about a checkout that is already a worktree, or a cloud container? | The session stays where it is, on the two signals in § Worktree by default | assumed | A second worktree buys nothing when no other session shares the checkout |
| 4 | Is the report template kept? | No. A list of contents replaces it, and the two proofs scripts depend on stay | user | — |
| 5 | Is "Forbidden completion patterns" kept? | No, except the `[x]` header check | user | — |
| 6 | How small is the skill? | `SKILL.md` at most 3,500 words; skill plus references at most 9,600; a kept behaviour is never dropped to fit | assumed | The kept rows are about 4,300 words as written today, 720 of them the stall rule, so 3,500 asks for shorter wording without forcing a cut in behaviour |
| 7 | How is the rewrite judged? | The build-eval runbook, two arms, three features, twelve runs, rule fixed in advance, recommendation to Joao | assumed | The repository's own practice for a costly change (`tasks/solutions/process/a-pre-registered-keep-or-revert-rule-settles-a-costly-feature.md`); `/eval` Mode B needs three arms and four prompts, which these fixtures do not have |
| 8 | Who acts on a revert recommendation? | Joao. The build reverts nothing | assumed | The earlier comparison left the call to the user, and an automatic revert would undo slices the spec's own criteria require |
| 9 | Does the feature-issue link move to a reference file? | No | assumed | Nearly every build links once, so it is part of the common run |
| 10 | Is the worktree default inside the comparison? | No. It is built after the comparison | assumed | The arms then differ only in the rewrite |
| 11 | Is issue #471 part of this spec? | Yes. § *Issue #471* maps its criteria | user | Joao asked for #471 to be folded into this spec |
| 12 | Does the build PR close #471? | Yes, with `Closes #471` in its description | assumed | Merging is Joao's act, so he decides when the issue closes |
| 13 | Does the comparison exercise a moved rule? | Yes, one: a third fixture, `textkit`, with two disjoint ready slices | assumed | Without it no run can miss a trigger and the rule tests none of the moved text; parallel dispatch is the one condition a fixture meets by its plan alone |
| 14 | Are #471's other replay prompts built? | No | assumed | Two of its safeguards do not exist here, and resume, routine-branch, UI and candidates fixtures would each need their own staging |
| 15 | Does a judge model score the runs? | No. The answer key's judge rubric is deleted | assumed | The rule reads three objective measures; a judge adds a model, a prompt and a cost that decide nothing |
| 16 | Which unfinished runs are repeated? | Only a process error before the candidate's final message, once | assumed | A candidate that stops by itself, or runs out of time, is what the arm did |
| 17 | Is slice 5 built on a revert recommendation? | No. It ends on the blocked exit | assumed | A revert of slices 2 and 3 would conflict with a worktree change built on top of them |

## Acceptance Criteria

- AC1: Each of the three build-eval features has one plan, `plans/current.md`, and no `legacy.md` or `design.md`; the staging check exits 0 in each feature directory and prints one ready slice for `retrykit` and `confkit` and two for `textkit`; the runbook stages the plan at `tasks/plans/<spec name>.md`, describes two arms that differ only in the plugin checkout with arm A at the merge base, and carries this spec's measures, rule and unfinished-run handling; and `answer-key.md` covers the three features, carries the same rule, and has no judge rubric, design-finding part or test-freeze part.
- AC2: `references/parallel-dispatch.md` and `references/resume.md` exist and `references/routine-branches.md` does not (`specs/debug-owns-bug-fixes.md` deleted it); every row the disposition table marks *moved* is in the file the table names and not in `SKILL.md`; `SKILL.md` names each of the four conditional reference files with its condition and holds none of that case's steps; `review-dispatch-contract.md` cites the delegation prompt in `references/parallel-dispatch.md`; and `tests/test-citations.sh` passes.
- AC3: Every row of the disposition table that slice 5 does not own holds: a kept behaviour is in `SKILL.md`, a moved one is in the file the table names and not in `SKILL.md`, and a deleted one is in neither.
- AC4: `SKILL.md` has no report template and no "Forbidden completion patterns" section; it lists the six report contents, keeps the run-ledger record and the `[x]` header check, and states the six unconditional rules.
- AC5: `SKILL.md` is at most 3,500 words, and `SKILL.md` plus `references/*.md` total at most 9,600 words, both counted that way.
- AC6: `tasks/eval-results/lean-build/<date>/results.md` records the rule; each run's feature, arm, AC coverage, suite result, cost and any `timed_out` or `no_result` flag; a keep or revert recommendation that follows from the rule; the word counts of `SKILL.md` and each reference file in both arms; for each arm B run the conditional reference files it opened beside the conditions that held; every unneeded read and missed trigger, or the statement that there were none; and the four conditions no fixture met.
- AC7: `/build` enters a worktree by default, stays put on either of the two signals, keeps the warning against a bare `git worktree add`, carries uncommitted planning files into the worktree whether tracked or not, and no longer lists the four conditions.

## Implementation Paths

- `.agents/skills/build/SKILL.md` — the skill.
- `.agents/skills/build/references/**` — the two new files and the six existing ones.
- `.agents/references/review-dispatch-contract.md` — its citation of the delegation prompt.
- `.agents/skills/yolo/SKILL.md`, `.agents/skills/auto-push/SKILL.md` — their citations of the isolation step and other `/build` sections.
- `.agents/skills/verify-evidence/SKILL.md`, `.agents/skills/system-design-planning/SKILL.md`, `.agents/skills/wrap-up-session/references/routines.md`, `.agents/skills/wrap-up-session/references/closure-actions.md` — citations of `/build` sections.
- `.agents/skills/slice/references/plan-block.md` — gains the implicit-slice sentence and the four legacy-block actions.
- `tests/test-lean-build-skill.sh` — the new assertions for AC2 to AC5 and AC7.
- `tests/test-lean-build-fixtures.sh` — AC1: the staging check in the three feature directories, the runbook and the answer key.
- `tests/test-lean-build-results.sh` — AC6: the newest `results.md` under `tasks/eval-results/lean-build/` holds every item the criterion lists.
- `tests/test-doc-conventions.sh`, `tests/test-routines-contract.sh`, `tests/test-skill-references.sh`, `tests/test-routine-escalation-handoff.sh`, `tests/test-skill-invocation-chain.sh`, `tests/test-design-stack-workflow.sh`, `tests/test-design-stack-3d.sh`, `tests/test-design-stack-video.sh`, `tests/test-model-tiers.sh`, `tests/test-tdd-retirement.sh`, `tests/test-suite-batch.sh`, `tests/test-slice-close-checks.sh`, `tests/test-standards-single-home.sh` — existing assertions that pin `/build` wording. The last two are written by the two earlier specs.
- `tests/fixtures/build-eval/**` — the comparison fixtures, runbook and answer key.
- `tasks/eval-results/lean-build/**` — the comparison's result and probes.

## Build Order

Sizing: 5 slices. Ceiling: per `slice/references/sizing.md`. Over: slice 1: about 20 files, because a third fixture feature is a seed, a spec, a plan and tests that only mean something together; slices 2 and 3: each edits the build skill together with the tests that pin it, about 20 files across more than two systems, because a section and its pins cannot change in separate slices; slice 3 carries the three criteria that all describe the same rewrite of one file.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Comparison fixtures | the build-eval fixtures stage one current-format plan for each of three features, one of them with two disjoint ready slices, and the runbook and answer key carry the two arms, the measures, the rule and the unfinished-run handling | `tests/fixtures/build-eval/**`, `tests/test-lean-build-fixtures.sh` | — | 1 | `bash tests/test-lean-build-fixtures.sh` | about 20 files · 2 systems · 1 AC |
| 2 | Rare cases in references | every moved row is in its new file: three new reference files hold parallel dispatch, crash resume and routine branches, `plan-block.md` holds the implicit slice and the legacy-block actions, `SKILL.md` names each conditional reference with its condition, and every citation follows its text | `.agents/skills/build/SKILL.md`, `.agents/skills/build/references/**`, `.agents/references/review-dispatch-contract.md`, `.agents/skills/yolo/SKILL.md`, `.agents/skills/auto-push/SKILL.md`, `.agents/skills/verify-evidence/SKILL.md`, `.agents/skills/system-design-planning/SKILL.md`, `.agents/skills/wrap-up-session/references/routines.md`, `.agents/skills/wrap-up-session/references/closure-actions.md`, `.agents/skills/slice/references/plan-block.md`, `tests/test-lean-build-skill.sh`, `tests/test-doc-conventions.sh`, `tests/test-routines-contract.sh`, `tests/test-skill-references.sh`, `tests/test-routine-escalation-handoff.sh`, `tests/test-skill-invocation-chain.sh`, `tests/test-design-stack-workflow.sh`, `tests/test-design-stack-3d.sh`, `tests/test-design-stack-video.sh`, `tests/test-model-tiers.sh`, `tests/test-tdd-retirement.sh`, `tests/test-suite-batch.sh`, `tests/test-slice-close-checks.sh`, `tests/test-standards-single-home.sh` | — | 2 | `bash tests/test-lean-build-skill.sh && bash tests/test-citations.sh && bash tests/test-doc-conventions.sh && bash tests/test-routines-contract.sh && bash tests/test-skill-references.sh && bash tests/test-routine-escalation-handoff.sh && bash tests/test-skill-invocation-chain.sh && bash tests/test-design-stack-workflow.sh && bash tests/test-design-stack-3d.sh && bash tests/test-design-stack-video.sh && bash tests/test-model-tiers.sh && bash tests/test-tdd-retirement.sh && bash tests/test-suite-batch.sh && bash tests/test-slice-close-checks.sh && bash tests/test-standards-single-home.sh` | about 30 files · 12 systems · 1 AC |
| 3 | Goals, reasons and the report | `SKILL.md` matches the disposition table, states outcomes with reasons and the six unconditional rules, lists the report's contents, and meets the word limits | `.agents/skills/build/SKILL.md`, `.agents/skills/build/references/**`, `tests/test-lean-build-skill.sh`, `tests/test-doc-conventions.sh`, `tests/test-routines-contract.sh`, `tests/test-skill-references.sh`, `tests/test-routine-escalation-handoff.sh`, `tests/test-skill-invocation-chain.sh`, `tests/test-design-stack-workflow.sh`, `tests/test-design-stack-3d.sh`, `tests/test-design-stack-video.sh`, `tests/test-model-tiers.sh`, `tests/test-tdd-retirement.sh`, `tests/test-suite-batch.sh`, `tests/test-slice-close-checks.sh`, `tests/test-standards-single-home.sh` | 2 | 3, 4, 5 | `bash tests/test-lean-build-skill.sh && bash tests/test-citations.sh && bash tests/test-doc-conventions.sh && bash tests/test-routines-contract.sh && bash tests/test-skill-references.sh && bash tests/test-routine-escalation-handoff.sh && bash tests/test-skill-invocation-chain.sh && bash tests/test-design-stack-workflow.sh && bash tests/test-design-stack-3d.sh && bash tests/test-design-stack-video.sh && bash tests/test-model-tiers.sh && bash tests/test-tdd-retirement.sh && bash tests/test-suite-batch.sh && bash tests/test-slice-close-checks.sh && bash tests/test-standards-single-home.sh` | about 23 files · 3 systems · 3 ACs |
| 4 | Comparison run | twelve runs compare the merge base with the rewritten skill, and the result records a keep or revert recommendation, the word counts and the reference reads | `tasks/eval-results/lean-build/**`, `tests/test-lean-build-results.sh` | 1, 3 | 6 | `bash tests/test-lean-build-results.sh` | about 6 files · 2 systems · 1 AC |
| 5 | Worktree default | `/build` enters a worktree by default, stays put on the two signals and carries uncommitted planning files with it | `.agents/skills/build/SKILL.md`, `.agents/skills/yolo/SKILL.md`, `.agents/skills/auto-push/SKILL.md`, `tests/fixtures/build-eval/**`, `tests/test-lean-build-skill.sh`, `tests/test-skill-references.sh`, `tests/test-doc-conventions.sh` | 4 | 7 | `bash tests/test-lean-build-skill.sh && bash tests/test-skill-references.sh && bash tests/test-doc-conventions.sh && bash tests/test-bootstrap-worktree.sh` | 7 files · 7 systems · 1 AC |

Build prompt:

```
Invoke `/build` for `specs/lean-build-skill.md`.
Plan: `## Plan: lean-build-skill` in `tasks/plans/lean-build-skill.md`, 5 slices, ready set 1, 2.
Files: .agents/skills/build/SKILL.md, .agents/skills/build/references/**, .agents/references/review-dispatch-contract.md, .agents/skills/yolo/SKILL.md, .agents/skills/auto-push/SKILL.md, .agents/skills/verify-evidence/SKILL.md, .agents/skills/system-design-planning/SKILL.md, .agents/skills/wrap-up-session/references/routines.md, .agents/skills/wrap-up-session/references/closure-actions.md, .agents/skills/slice/references/plan-block.md, tests/test-lean-build-skill.sh, tests/test-lean-build-fixtures.sh, tests/test-lean-build-results.sh, tests/test-doc-conventions.sh, tests/test-routines-contract.sh, tests/test-skill-references.sh, tests/test-routine-escalation-handoff.sh, tests/test-skill-invocation-chain.sh, tests/test-design-stack-workflow.sh, tests/test-design-stack-3d.sh, tests/test-design-stack-video.sh, tests/test-model-tiers.sh, tests/test-tdd-retirement.sh, tests/test-suite-batch.sh, tests/test-slice-close-checks.sh, tests/test-standards-single-home.sh, tests/fixtures/build-eval/**, tasks/eval-results/lean-build/**.
Instructions:
1. Before anything else, check that `tests/test-slice-close-checks.sh` and `tests/test-standards-single-home.sh` exist. This spec builds after both earlier specs merge; when either file is missing, stop and say which.
2. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
3. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
4. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
5. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: 
- The disposition table is the contract: no behaviour leaves `/build` unless its row says *deleted*, a part of `SKILL.md` the table does not name is kept, and nothing is dropped to meet a word limit.
- The comparison's rule and the 1.25 cost margin are fixed; they are not adjusted after the first run starts.
- A revert recommendation reverts nothing. Slice 5 then ends on the blocked exit, and the report and the PR description open with the result (decisions 8, 17).
- Phase headings, *Who implements a slice*, *Slice Close* and *When the evidence stops changing* keep their names.
- No hook enforces the worktree default (decision 2).
- A test that pins removed wording is rewritten or deleted with the behaviour, never loosened.
- The PR description carries `Closes #471` (decision 12).
```
