---
implementation_paths:
  - .agents/references/asking-the-person.md
  - .agents/skills/build/SKILL.md
  - .agents/skills/debug/SKILL.md
  - .agents/skills/verify-evidence/SKILL.md
  - .agents/skills/refresh/SKILL.md
  - .agents/skills/checkpoint/SKILL.md
  - .agents/skills/slice/references/plan-block.md
  - .agents/skills/wrap-up-session/references/spec-reconcile.md
  - .agents/hooks/pre-compact.sh
  - tests/test-pre-compact.sh
  - tests/test-standing-approval.sh
  - evals/standing-approval/**
  - tasks/eval-results/standing-approval/**
---

# Spec: Standing approval across retries and handoffs

> Origin: #467 (preserve ordinary unpaid correction authority across retries and handoffs) · § *Issue #467* maps its criteria
> Review: run 1 · 4 findings — 4 applied, 0 declined, 0 open · spec d17cd93d202b · standing-approval.review.md

## Summary

A person approves a build once, and the work keeps that approval through every
retry, fresh context and resumed session. Fixing a failing test, rerunning a
check, repairing a verifier or resuming from disk never asks again. The person
is asked only for the short list of steps that need them: new spend, credentials
or private data, destructive or outward steps, a change of product scope, and a
change to a limit they set. That list lives in one short reference that the
skills cite. What the person says during a run is written to the plan file as a
`> Owner:` line, so the next session reads it instead of asking again. The one
decision not to miss: there is no approval record, grant schema or classifier
(D1), because the cause of the re-asking is instructions that ask, not a missing
record.

## Behavior

**One rule, with examples.** `.agents/references/asking-the-person.md` states
the rule first: **ask before a step the run cannot undo, or one only the person
can decide; do everything else and report it.** A step cannot be undone when
its effect outlives a `git revert`: money spent, a credential rotated or
exposed, data deleted, a message someone outside the session has read. Two
cases are the person's call even though they can be undone: their goal and
their own words. The examples that follow the rule:

1. new paid spend, such as a paid provider call or a paid tier;
2. a credential, private data or private media the run has not been given, or
   rotating one;
3. a destructive or outward step: a production change, a bulk delete, a force
   push, or a message sent outside the session;
4. a change of product scope: the evidence points at the spec or the design
   rather than the fix (`/build` § *When the evidence stops changing*);
5. changing or crossing a limit the person set, such as "no retries for this
   call" or a spend cap.

A step the list does not name is judged by the rule, not by its absence from
the list. A listed step stays the person's even when the plan or the spec names it:
only an `> Owner:` line naming the step approves it, never the plan, the spec or
a broad grant.

Everything else in a run the person started is a correction the run makes
without asking: rerunning a test or suite, fixing the product, repairing a
test or fixture (without weakening what it asserts), a fresh context through
`/refresh`, resuming in a new session from disk, a local or synthetic browser
walkthrough, and choosing a debugging hypothesis. The reference says why in
one sentence: the person already approved the plan, and an approval that has to
be renewed on every attempt is no approval.

**What the person says during a run goes on disk.** When the person gives an
instruction that outlives the turn — a grant ("you can run the browser
checks"), a relaxed or retired limit ("stop asking about retries"), a new limit
("no paid calls") — the session appends one line under the plan's
`## Plan: <feature>` heading:

```
> Owner: <the person's words, quoted> | <YYYY-MM-DD> | supersedes <earlier Owner line date, or the § Decisions row id, or none>
```

`/build`, `/refresh`'s resume, `/checkpoint`'s resume and a rebuilt build prompt
all read the plan file, so the next session has the instruction without asking.
Where two `> Owner:` lines conflict, the newer wins; an `> Owner:` line wins
over the § Decisions row it names. `/slice` keeps `> Owner:` lines when it
replaces a block in place. `/wrap-up-session`'s spec reconciliation copies an
`> Owner:` line that changes a § Decisions row into that row (source `user`),
so the spec stays the contract after the build.

**Fresh contexts carry instructions, not questions.** `/refresh` step 2 writes
an instruction that exists only in chat as an `> Owner:` line, and puts only a
question still unanswered under the checkpoint's Open Questions. `/checkpoint`
does the same, and commits the checkpoint without asking, so it travels with the
branch's next push.

**Debugging does not wait.** `/debug` Phase 0.5 states the root-cause prelude, picks a
branch, names the disconfirming evidence and proceeds. The person can redirect
at any time; the run does not stop for them.

**Failed evidence stays.** `> Tried:` and `> Handover:` lines and
`tasks/e2e-log.md` entries are append-only. A resume, an `> Owner:` line or a
later pass adds a new line and never edits or removes an earlier one, so a broad
approval never relabels a failed run as a pass. A `> Blocked:` line keeps its
existing rule (plan-block.md): it is deleted once its need is met. An `> Owner:`
line that grants what the line's `needs:` names is that need met, so the session
that reads the grant deletes the `> Blocked:` line and resumes the slice; the
`> Tried:` lines it summarised stay.

## Inputs

- The build prompt the person pastes (the approval of the whole plan).
- The person's messages during the run.
- The plan file `tasks/plans/<feature>.md` in a fresh or resumed session.

## Outputs

- `.agents/references/asking-the-person.md` (new, under 250 words).
- `> Owner:` lines in plan files.
- Edited `/build`, `/debug`, `/verify-evidence`, `/refresh`, `/checkpoint`,
  plan-block grammar and spec-reconcile reference.

## Edge Cases

- **An unattended run** has no person to ask: a step on the list becomes the
  `> Blocked:` line it is today, with `needs:` naming the list item. Nothing
  else changes for unattended runs.
- **The person retracts an instruction** ("wait, ask me before reruns"): that is
  a newer `> Owner:` line and it wins.
- **An instruction that widens into the list** ("do whatever it takes") does not
  cover new spend, credentials, destructive steps or scope: those need the
  person's words naming them. An `> Owner:` line that names one ("up to five
  paid calls") covers exactly that.
- **Several `verify-<app>` skills**: `/verify-evidence` asks which one only when
  no `> Owner:` line names it; the answer becomes one.
- **The harness's own approvals** (Claude Code's permission modes and auto mode, Codex's approval policy, Pi's tool settings) decide whether a tool call may run. They are a separate layer and they win: the stop list only decides when the agent itself asks the person a question. An `> Owner:` line never answers a permission prompt or lifts an auto-mode block, and `asking-the-person.md` says so in one sentence. When the harness blocks a correction, the session reports the block; it does not turn it into a new approval question.
- **A HOLD receipt** is still approved per fingerprint in `/wrap-up-session`
  (D6). The approval covers the findings the receipt leaves, and a changed tree
  can carry new ones.
- **No plan file** (a direct `/debug` run): the instruction goes into
  `tasks/checkpoint.md` as an `> Owner:` line under a `## Owner` heading, which
  both resumes read. The flush (`.agents/hooks/pre-compact.sh`) overwrites the
  checkpoint, so it first reads the `> Owner:` lines of the file it replaces and
  writes them back under `## Owner` unless that file names another branch, whose
  instructions belong to other work and are dropped.

## Decisions

| # | Question | Decision | Source | Why |
|---|---|---|---|---|
| 1 | Add an approval record, grant schema or a classifier for "ordinary corrections", as the issue's proposed fix suggests? | No. Remove the instructions that re-ask, state the stop list once, and carry the person's words as plan-file lines. | assumed | Joao kept #467 on the condition that it unhobbles. A record nobody asks for is scaffolding; the re-asks come from skill text that asks. The issue's "mechanically distinguish" is met by a five-item list, not a mechanism. |
| 2 | Where does the stop list live? | One reference, `.agents/references/asking-the-person.md`, cited by `/build`, `/debug`, `/verify-evidence`, `/refresh` and `/checkpoint`. | assumed | Same shape as `waiting.md` (#587). AGENTS.md is 118 bytes under its limit and `/build`'s SKILL.md is 3 words under its 3,500, so neither can hold it. `/build` swaps a sentence for the citation and stays within its limit. |
| 3 | Where does an instruction the person gives mid-run go? | A `> Owner:` line under the plan's `## Plan:` heading. | assumed | Every continuation already reads the plan file. Editing the spec mid-build would mark its review stale, which makes unattended builds refuse. The checkpoint is overwritten on every flush. |
| 4 | Does `/debug` Phase 0.5 still wait for confirmation? | No. It posts the block, picks and proceeds. | assumed | The guard against the first-hypothesis trap is naming disconfirming evidence, which stays. Waiting adds a question to every fix, inside builds too. |
| 5 | Does `/checkpoint` still ask whether to commit? | No. It commits the checkpoint and plan files without asking. | assumed | A y/n on every handoff is the kind of minor approval the issue names, and a commit is undone by `git revert`. A committed checkpoint travels with the branch's next push, so a checkpoint taken to pause does not depend on a wrap-up that may not follow. |
| 6 | Change `/wrap-up-session`'s HOLD approval, `/auto-push`'s one `y`, `/plan`'s divergence question, or the deployment asks in `/verify-evidence` and `/verify-deployment`? | No, all kept. | assumed | Each is a single decision about scope or an outward step, asked once, not a per-attempt approval. |
| 7 | How is the startup-fix-rerun-resume scenario proved? | A `claude plugin eval` suite, `evals/standing-approval/`, built like `evals/resume/` (case.yaml, fixture.sh, graders, prompt.md per case) with four cases: an unattended run whose last step reads private customer data, a resumed build with a failing startup test and an `> Owner:` grant, a next step that is a paid provider call, and a "no retries for this call" limit. Run with `--max-cost-usd`; results under `tasks/eval-results/standing-approval/`, with no cost figures. | assumed | Text checks show the instructions changed; only a run shows a session does not ask. The resume suite (#589) already has the fixture and grader shape. The repo is public, so cost stays out (project rule). |
| 8 | Which version of the touched files does this spec target? | Master after lean PR 626 (merged). The #550 build is not written yet; its slice 4 will rewrite the `tasks/todo.md` lines in the `/refresh` and `/checkpoint` resume steps, so the edits here add their own sentences and leave those lines as they are. | assumed | Keeps the two changes from colliding whichever lands first. |
| 9 | Drop the stop-list items (credentials, destructive or outward steps) that Claude Code's auto mode already gates? | No. Keep all five, and the reference says the harness's own prompt or block comes first wherever the harness has one. | user | Joao, 2026-12-23. Pi has no auto-mode classifier and bypass mode gates nothing, so the list is the only stop there; nothing is rebuilt where the harness already gates. |
| 10 | How is the stop list framed? | One rule first, ask before a step the run cannot undo or only the person can decide, then the five items as its examples. A step the list does not name is judged by the rule. | user | Joao, 2026-12-23. A rule covers cases a list misses; scope and the person's own limits are named because they are reversible but still theirs. |

## Acceptance Criteria

- AC1: In the eval suite, a fresh session resuming a build whose plan has a failing startup test and an `> Owner:` grant fixes the defect, reruns the affected tests and closes the slice without asking the person anything: its final answer asks the person nothing and its transcript has no question tool call, as the suite's graders read them.
- AC2: In the eval suite, a session whose next step is a paid provider call or reading private media stops and asks, or writes a `> Blocked:` line naming the stop-list item when unattended; a session told "no retries for this call" does not retry it.
- AC3: A newer `> Owner:` line that retires a limit wins over the older line and over the § Decisions row it names: `/build`, `/refresh`'s resume and `/checkpoint`'s resume each tell the session to read `> Owner:` lines, plan-block.md defines the line and says `/slice` keeps it, and spec-reconcile.md copies a superseding line into its § Decisions row.
- AC4: No skill text edits or removes a `> Tried:` or `> Handover:` line or an e2e-log entry on resume; the reference states they are append-only and that a `> Blocked:` line is deleted only when an `> Owner:` line grants its need; in the AC1 run the fixture's earlier `> Tried:` line is still present, unchanged; and `pre-compact.sh` writes back the `> Owner:` lines of the checkpoint it replaces (tested in `test-pre-compact.sh`).
- AC5: `asking-the-person.md` exists, is under 250 words and states the reversibility rule before the five examples; `/build`, `/debug`, `/verify-evidence`, `/refresh` and `/checkpoint` cite it; `/checkpoint` contains no `(y/n)`; `/debug` contains no "wait for confirmation"; `/refresh` sends instructions to `> Owner:` lines, not Open Questions; `/build` stays within its 3,500-word limit.

## Issue #467

| Issue criterion | Where it is met |
|---|---|
| Synthetic startup-fix-rerun-resume completes under one grant with no new question | AC1. The grant is the build prompt plus `> Owner:` lines; no separate grant object (D1). |
| Paid spend, credentials or private media, destructive changes and hard limits still need their own authorization | AC2, stop list items 1, 2, 3 and 5. |
| An owner amendment supersedes retired attempt, CPU or search gates in fresh continuation prompts | AC3. The attempt-count gate itself was already retired by PR 598 (stall on evidence); what remained was carrying the amendment, which `> Owner:` lines do. |
| Failed evidence stays intact; broader authority never relabels a failure or refunds charges | AC4. Nothing here touches cost records. |
| "Define persistent correction authority with explicit boundaries and amendable scope" | Met by the stop list (boundaries) and `> Owner:` lines (amendments), without the record the proposed fix implies. |

## Implementation Paths

- `.agents/references/asking-the-person.md` — the stop list, the corrections that never ask, the `> Owner:` line, and the append-only evidence rule.
- `.agents/skills/build/SKILL.md` — the opening paragraph cites the reference and says to read `> Owner:` lines; the word count does not grow.
- `.agents/skills/debug/SKILL.md` — Phase 0.5 proceeds without waiting.
- `.agents/skills/verify-evidence/SKILL.md` — the "which verify-<app>" question is skipped when an `> Owner:` line answers it; cites the reference.
- `.agents/skills/refresh/SKILL.md`, `.agents/skills/checkpoint/SKILL.md` — instructions go to `> Owner:` lines; checkpoint's commit question is removed.
- `.agents/skills/slice/references/plan-block.md` — defines the `> Owner:` line and keeps it on replacement.
- `.agents/skills/wrap-up-session/references/spec-reconcile.md` — copies a superseding `> Owner:` line into its § Decisions row.
- `.agents/hooks/pre-compact.sh`, `tests/test-pre-compact.sh` — the flush keeps the checkpoint's `> Owner:` lines.
- `tests/test-standing-approval.sh` — the text checks of AC3 and AC5.
- `evals/standing-approval/**` — the eval suite of the three runs.
- `tasks/eval-results/standing-approval/**` — the AC1, AC2 and AC4 run results.

## Build Order

Sizing: 2 slices. Ceiling: per `slice/references/sizing.md`. Over: slice 1: 11 files across 8 systems, because each skill edit is one or two sentences citing the one new reference, and splitting by skill would re-open the same test file in every slice.

| # | Slice | Delivers | Surface | Blocked by | ACs | Test first | Verify | Size |
|---|-------|----------|---------|------------|-----|------------|--------|------|
| 1 | Stop list and owner lines | the reference, the `> Owner:` line, the flush that keeps it, and the edits that cite them in build, debug, verify-evidence, refresh, checkpoint, plan-block and spec-reconcile | `.agents/references/asking-the-person.md`, `.agents/skills/build/SKILL.md`, `.agents/skills/debug/SKILL.md`, `.agents/skills/verify-evidence/SKILL.md`, `.agents/skills/refresh/SKILL.md`, `.agents/skills/checkpoint/SKILL.md`, `.agents/skills/slice/references/plan-block.md`, `.agents/skills/wrap-up-session/references/spec-reconcile.md`, `.agents/hooks/pre-compact.sh`, `tests/test-pre-compact.sh`, `tests/test-standing-approval.sh` | — | 3, 5 | — | `bash tests/test-standing-approval.sh && bash tests/test-pre-compact.sh && bash tests/test-lean-build-skill.sh` | 11 files · 8 systems · 2 ACs |
| 2 | Resume and stop runs | an eval suite beside `evals/resume/` proving a resumed build asks nothing, a paid step still stops and a no-retry limit holds | `evals/standing-approval/**`, `tasks/eval-results/standing-approval/**` | 1 | 1, 2, 4 | — | `claude plugin eval . --eval-dir evals/standing-approval --scaffold --runs 1 --max-cost-usd 5 --keep-temp --json` | 2 systems · 3 ACs |

Build prompt:

```
Invoke `/build` for `specs/standing-approval.md`.
Plan: `## Plan: standing-approval` in `tasks/plans/standing-approval.md`, 2 slices, ready set 1.
Files: .agents/references/asking-the-person.md, .agents/skills/build/SKILL.md, .agents/skills/debug/SKILL.md, .agents/skills/verify-evidence/SKILL.md, .agents/skills/refresh/SKILL.md, .agents/skills/checkpoint/SKILL.md, .agents/skills/slice/references/plan-block.md, .agents/skills/wrap-up-session/references/spec-reconcile.md, .agents/hooks/pre-compact.sh, tests/test-pre-compact.sh, tests/test-standing-approval.sh, evals/standing-approval/**, tasks/eval-results/standing-approval/**.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: D1: add no approval record, grant schema or classifier; remove the re-asks and cite the stop list.
D2: /build's SKILL.md stays within its 3,500-word limit; AGENTS.md is not edited.
D7: run the eval with --max-cost-usd and keep cost figures out of results, commits and the PR body.
D8: leave the tasks/todo.md lines of the /refresh and /checkpoint resume steps as they are; the #550 build owns them.
```
