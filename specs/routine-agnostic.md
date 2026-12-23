---
implementation_paths:
  - .agents/skills/task-registry/scripts/task-registry.py
  - .agents/skills/task-registry/scripts/registry/routines.py
  - .agents/skills/task-registry/scripts/registry/lease.py
  - .agents/skills/task-registry/scripts/registry/escalation.py
  - .agents/skills/task-registry/scripts/registry/config.py
  - .agents/skills/task-registry/scripts/registry/lanes.py
  - .agents/skills/task-registry/scripts/registry/upsert.py
  - .agents/skills/task-registry/scripts/registry/providers/base.py
  - .agents/skills/task-registry/scripts/registry/providers/github.py
  - .agents/skills/task-registry/SKILL.md
  - .agents/skills/task-registry/references/configuration.md
  - .agents/skills/task-registry/templates/task-tracking.md
  - .agents/skills/task-registry/lanes/**
  - .agents/skills/task-registry/routine-prompts/**
  - .agents/skills/wrap-up-session/SKILL.md
  - .agents/skills/wrap-up-session/references/routines.md
  - .agents/skills/wrap-up-session/references/unattended.md
  - .agents/skills/wrap-up-session/scripts/routine_branch.py
  - .agents/skills/wrap-up-session/scripts/pr_linkage.py
  - .agents/skills/wrap-up-session/scripts/unattended_scan.py
  - .agents/skills/wrap-up-session/scripts/unattended-scan-rules.json
  - .agents/git-hooks/pre-push
  - .agents/skills/go/SKILL.md
  - .agents/skills/debug/SKILL.md
  - .agents/skills/sweep/SKILL.md
  - .agents/skills/sweep/references/**
  - .agents/skills/make-it-simpler/SKILL.md
  - .agents/skills/maintain-verification-skill/SKILL.md
  - .agents/skills/verify-evidence/SKILL.md
  - .agents/skills/yolo/SKILL.md
  - .agents/skills/auto-push/SKILL.md
  - .agents/skills/build/SKILL.md
  - .agents/skills/build/references/run-ledger.md
  - .agents/skills/sync/SKILL.md
  - .agents/skills/session-recap/scripts/session_recap.py
  - .agents/skills/session-recap/SKILL.md
  - .claude/skills/tidy/SKILL.md
  - .claude/skills/verify-task-registry/**
  - AGENTS.md
  - README.md
  - docs/task-tracking.md
  - specs/category-routines.md
  - specs/github-claim-status.md
  - specs/lane-catalogue.md
  - specs/sweep-routines.md
  - specs/workflow-routing.md
  - specs/unattended-scan.md
  - specs/weekly-simplify.md
  - tasks/concepts.md
  - tests/**
---

# Spec: Jplugin is routine agnostic

> Origin: "prompt" (Joao, project thread "Explore when verification skills run", 2026-12-23) · Designed 2026-12-23 · Review status: **draft**
> Visual: specs/routine-agnostic.plan.html
> Review: run 2 · 16 findings — 15 applied, 1 declined, 0 open · spec 55da597ba378 · routine-agnostic.review.md

## Summary

Jplugin stops deciding when work runs, which issue it picks up, and how a run
executes. A routine is a skill a person schedules in their harness: the
scheduled task's prompt is the skill call, such as `/make-it-simpler --weekly`
or `/sweep --routine janitor`, the way `/session-recap` already runs. The
harness owns the schedule, the trigger, the branch name, the model, the
permission mode and whether anyone is watching. Everything that existed only
for Jplugin's own scheduling is deleted: issue selection, claim leases,
`escalate`, the `[routines]` configuration, the `routine-prompts/` directory,
`routine_branch.py` and the `routine/` branch namespace. The decision not to
miss: **Codex and Pi lose unattended issue pickup**, because only Claude Code
has a GitHub issue trigger; Joao accepted that on 2026-12-23.

## Problem

Jplugin carries about 8,500 lines of routine machinery, tests included, and
only the weekly simplify task is scheduled anywhere. The machinery
re-implements what harnesses already give: schedules, issue-event triggers,
one session per event, branch naming and permission modes. Out of scope: what
`/sweep`, `/make-it-simpler --weekly`, `/maintain-verification-skill` and
`/session-recap` do once they run; the unattended scan's rules; and the
`build` lane and `deferred:` key, which PR 655 already removed.

## Constraints

| Constraint | Value | Source | Detected by |
|------------|-------|--------|-------------|
| No scheduling or run-mode code | Jplugin ships no scheduler binding, prompt file, branch-naming convention, model choice or setup page for scheduled runs | user | `tests/test-routines-contract.sh` (rewritten) asserts `routine-prompts/` and `routine_branch.py` do not exist and that no skill names `routine/` as a branch prefix |
| No issue selection or claiming | `task-registry` has no `select`, `selectors`, `claim`, `workflow` or `escalate` command | user | `tests/test-task-registry-cli.sh` asserts each exits 2 |
| Weekly simplify keeps working | `/make-it-simpler --weekly` runs to a ready PR or a silent exit 0 on any branch the harness names, carrying an earlier open weekly PR forward | user | `tests/test-sweep-routines.sh` pins `/make-it-simpler --weekly` and its carry-forward rule by PR title |
| Old configuration still loads | a `docs/task-tracking.md` that still has `[routines]`, `[routines.selectors]` or `[routines.skills]` loads; `doctor` prints one `obsolete:` line naming exactly those present | inferred | `tests/test-task-registry-config.sh` |
| Lanes stay | every lane keeps working under `/go` | inferred | `tests/test-go-lanes.sh`, `tests/test-lane-catalogue.sh` |
| Unattended push scan where Jplugin turns it on | a push with `UNATTENDED_SCAN=1` (set by `/yolo`, `/auto-push` and an unattended `/wrap-up-session`) is still scanned; no branch name triggers it | user | `tests/test-unattended-scan.sh`, `tests/test-pre-push-gate.sh` |

## System design

### Ownership

| Component | Owns (source of truth for) | Reads |
|-----------|----------------------------|-------|
| Harness (Claude Code scheduled task or issue trigger, Codex scheduled task, cron) | when a run starts, its prompt, repository, branch name, model, permission mode, and whether anyone is watching | — |
| The skill the prompt calls (`/make-it-simpler --weekly`, `/sweep --routine <lens>`, `/go #N`, `/session-recap`) | the work, its PR title and body, and its stop rule | the repository, `task-registry show` |
| `/wrap-up-session` + `references/unattended.md` (new) | what changes when a run is unattended, and the PR shape a sweep or weekly simplify asks for | the prompt's or caller's declaration |
| `/go` | the lane for a goal or an issue reference, matched on cues | `task-registry show` |

### Interaction

```flow
caption: A scheduled run after this change
harness scheduler -> session : (1) start; prompt is the skill call, e.g. /sweep --routine janitor
session -> skill : (2) run it on the branch the harness gave
skill -> wrap-up : (3) /wrap-up-session
wrap-up --> tracker : (4) PR titled by the skill; Refs per issue the sweep filed, Closes per simplify issue fixed
```

```flow
caption: An issue event on Claude Code, which replaces the fix, improve and plan routines
GitHub issue labeled (harness trigger) -> session : (1) new session; prompt /go #N, saying nobody is watching
session -> go (changed) : (2) /go #N
go (changed) -> task-registry show : (3) read the issue
go (changed) -> lane : (4) match title, body and labels against lane cues
```

| Arrow | Mode | On timeout | On duplicate |
|-------|------|------------|--------------|
| scheduler (1) | async, harness-owned | the harness's concern | a second sweep the same day finds today's open `chore(sweep): <lens> <date>` PR and stops non-zero; a second simplify run adds to the open weekly PR |
| issue event (1) | async, harness-owned | the harness's concern | two events start two sessions on one issue; the second PR is a duplicate a human closes (D4) |
| `task-registry show` (3) | sync | exit 1; an unattended `/go` stops non-zero naming the issue; attended, it matches the goal text alone and says so | idempotent read |

### Failure unit

A run fails alone: no claim, lease or branch convention ties two runs together.

## Component contracts

### `task-registry` CLI

```text
COMMANDS = show | doctor | upsert | lanes | closes | retire-index
```

| Aspect | Contract |
|--------|----------|
| Removed | `select`, `selectors`, `claim`, `workflow`, `escalate`: argparse refuses each with exit 2 and its usage line |
| Removed flags | `--routine`, `--claimant`, `--reason`, `--reproduction-state`, `--run-at`, `--repro-command`, `--observed`, `--evidence-unavailable`, `--blocker-file` |
| `doctor` | drops the selector-label and claim-label checks and its `routines:` line (the precedence and the `MISCONFIGURED` fault); prints `obsolete: <the sections present, in file order> — no longer read; delete them` (for example `obsolete: [routines] — no longer read; delete them`) when any is present, and exits 0 for that line alone |
| `lanes` | prints cues, ends and chain; no `routine:`, `selects:` or `note: [routines.skills] replaced …` line |
| Versioning | none: the plugin version bump is the version; the obsolete line is the compatibility path |

### What "unattended" means

A run is unattended when its prompt says nobody is watching (for example the
weekly simplify task's "Nobody is watching this run: never ask a question"),
or when a calling skill's override table declares it (`/yolo`, `/auto-push`).
Jplugin reads no branch name and no environment to decide it. An unattended
run asks nothing: a step `asking-the-person.md` lists becomes a `> Blocked:`
line, and every other choice takes the recommended option and records it.
`/wrap-up-session`'s HOLD approval and terminal PR assertion keep their
unattended rules, now cited from `references/unattended.md`.

### PR shapes the skills ask for

| Run | Title | Body | Draft |
|-----|-------|------|-------|
| `/sweep --routine <lens>` | `chore(sweep): <lens> <YYYY-MM-DD>`, with `— clean` when nothing was filed | step ledger, the record `tasks/sweeps/<YYYY-MM-DD>-<lens>.md`, `Refs #N` per filed issue | no |
| `/make-it-simpler --weekly` | `refactor(simplify): week of <YYYY-MM-DD>` | `/make-it-simpler` § *PR body*, `Closes #N` per fixed `simplify` issue | no |
| `/go #N`, `plan` lane | conventional | `Refs #N` | yes |
| `/go #N`, any other lane | conventional | `Closes #N` | no |

The step ledger is the PR body's list of the run's mandatory steps, each
executed or kept with `skip: <reason>`; it is written for every unattended run.
A sweep that finds today's PR already open stops non-zero; weekly simplify that
finds an earlier open `refactor(simplify): week of` PR cherry-picks its commits
and closes it, as today, matched by title instead of branch.

## Data models

### Lane frontmatter

| Field | Type | Invariant | Enforced by |
|-------|------|-----------|-------------|
| `cues` | string | required on every lane | `lanes.py` refuses a lane without it |
| `ends` | string | required | `lanes.py` |
| `routine`, `selects` | — | removed; a lane carrying one is refused with the key named | `lanes.py` `FRONTMATTER_KEYS = ("cues", "ends")` |

### Configuration

| Section | After this change |
|---------|-------------------|
| `[routines]` (`claim_label`, `mirror_claim_status`, `escalation_label`, `exclude_labels`, `kind_precedence`) | not read; reported `obsolete:` by `doctor` |
| `[routines.selectors]`, `[routines.skills]` | not read; reported `obsolete:` by `doctor` |
| `[labels]`, `provider`, write switches | unchanged |

### Illegal states

| Illegal combination | Made unrepresentable by |
|---------------------|-------------------------|
| a lane reachable by nothing | `cues` is required on every lane |
| a branch name that changes how wrap-up behaves | wrap-up reads no branch name |
| a project chain override that disagrees with the lane file | `[routines.skills]` is no longer read |

### Transitions

No status field is added or changed. The claim label and the escalation hold
label (`needs-investigation` by default) stop having meaning to Jplugin;
issues that carry them keep them, and no code reads them.

### Migration and compatibility

Downstream projects update the plugin. Old `[routines]` sections load and
`doctor` names them. A scheduled task whose prompt points at a file under
`routine-prompts/` fails loudly on the missing file on its next run, which is
the signal to change its prompt to the skill call. This project's "Weekly
simplify (Jplugin)" task is changed to `/make-it-simpler --weekly` by the build
session once the build is done (D17).

## Risks

| ID | Risk | Likelihood | Impact | Mitigation | Slice |
|----|------|------------|--------|------------|-------|
| R1 | The weekly simplify run breaks on a removed command or file | H | M | `/make-it-simpler --weekly` reads `simplify` issues through § *Reading work* and finds the earlier PR by title; the build session updates the live task's prompt (D17) | 2, 3 |
| R2 | Two issue events start two runs on one issue | M | L | Accepted (D4) | — |
| R3 | A scheduled run that nobody declared unattended asks a question nobody answers | M | M | The harness's own run view shows the waiting question; the skills that ship scheduled runs say in their descriptions to put "nobody is watching" in the prompt | 3 |
| R4 | A scheduled push is no longer scanned by branch name | M | M | Accepted (D16): the harness's permission mode and sandbox guard scheduled runs; Jplugin's scan stays on for the runs its own skills declare | 3 |

## Decisions

| # | Question | Decision | Source | Why |
|---|---|---|---|---|
| 1 | Who decides when a routine runs? | The harness. | user | Joao, 2026-12-23: "routine agnostic and assume the harness has it". |
| 2 | A setup page per harness? | No. | user | Joao, 2026-12-23: "we don't need this". |
| 3 | Keep issue polling and claiming? | Delete it, knowing Codex and Pi lose issue pickup. | user | Joao, 2026-12-23: "yes, let's clean up". |
| 4 | Replace claims with anything? | No. One harness event starts one session; a rare duplicate PR is closed by hand. | assumed | A lease exists only because a poller can race; event triggers do not poll. |
| 5 | A weekly full verification audit? | Yes, and it is `/sweep --routine janitor`, which runs `/maintain-verification-skill`'s full pass and files each regression as a `bug`. No separate entry point. Whether to schedule it is the project owner's call. | user | Joao, 2026-12-23: "yeah makes sense". |
| 6 | Keep weekly simplify, the `/sweep` lenses and session recap? | Yes, unchanged in what they do. | user | Joao saw the list and did not object. |
| 7 | Keep the lanes `janitor`, `architect`, `workflow`? | Keep them and give each `cues:` (`sweep for bugs, verify every feature`, `audit the design, find design debt`, `audit how the agents worked`). | assumed | A lane needs cues to be reachable once `routine:` goes, and session recap routes `/sweep` sessions through these lanes. |
| 8 | What happens to `escalate` and `/debug`'s unattended escalation owner? | Delete them. An unattended `/debug` that cannot reproduce opens no PR, does not run `/wrap-up-session`, and exits non-zero with a final message stating what it tried and the question it needs answered. No tracker write. | assumed | The hold label existed to keep an issue out of selection; the harness already shows a run's last message. |
| 9 | When does this build? | Now, against master after PR 655. | user | The coordinator relayed that Joao was told one spec, after that PR. |
| 10 | What becomes of `wrap-up-session/references/routines.md`? | It is deleted. The `/sweep` lens steps move into `/sweep`; § *Crossing the plan handover* moves into `/go`; what "unattended" means, the PR shapes, the step ledger and the unattended scan move into a new `wrap-up-session/references/unattended.md`. Selection, claims, branches, consumer steps and escalation go. | assumed | Each kept rule sits beside the one skill that reads it. |
| 11 | Keep `routine-prompts/`? | No. A scheduled task's prompt is the skill call; each skill that can run on a schedule says so in its description, and what the run needs (an app that launches for `janitor`, the operator's transcripts for `workflow`, `require_write_approval = false` and `TASK_REGISTRY_TRUSTED_CONFIG=1` to publish issues) moves into that skill. | user | Joao, 2026-12-23: "the harness decides when to run and HOW it runs as well". |
| 12 | How does `/go #N` route without `workflow`? | It reads the issue with `task-registry show` and matches title, body and labels against lane cues, naming the labels in `reason:`. A closed, unknown or unreadable issue (exit 1) or a misconfigured tracker (exit 2) stops an unattended run non-zero. | assumed | The cues already carry what a label implies; a label-only router is the machinery being removed. |
| 13 | Old `[routines]` configuration downstream? | Load it, ignore it, and have `doctor` print one `obsolete:` line. | assumed | Refusing breaks every downstream project on upgrade; silent ignoring hides dead config. |
| 14 | Living specs that describe the removed machinery? | `category-routines.md` and `github-claim-status.md` get a `> Superseded by specs/routine-agnostic.md` line and keep their text as history; `lane-catalogue`, `sweep-routines`, `workflow-routing`, `unattended-scan` and `weekly-simplify` are edited to describe the tree after this change. | assumed | Wrap-up's spec reconciliation needs every living spec to match the code. |
| 15 | Delete `routine_branch.py` and the `routine/` namespace? | Yes. The harness names the branch; sweep and weekly simplify find earlier runs by PR title. | user | Joao, 2026-12-23: the harness decides how a run executes. |
| 16 | How does Jplugin know a run is unattended? | Only from the prompt's words or a calling skill's declaration (§ *What "unattended" means*). The pre-push scan runs on `UNATTENDED_SCAN=1` alone. | user | Same message: run mode is the harness's. |
| 17 | Who changes the "Weekly simplify (Jplugin)" scheduled task's prompt? | The build session, after the last slice and `/wrap-up-session`: the prompt becomes `/make-it-simpler --weekly`, keeping its repository, unshallow, push-authorization and no-footer lines and dropping the `routine-prompts/simplify.md` and `routine_branch.py` references. | user | Joao, 2026-12-23: "you can edit after it's built, add it to the build prompt i guess". |

## Acceptance Criteria

- AC1: `task-registry.py` accepts only `show`, `doctor`, `upsert`, `lanes`, `closes` and `retire-index`; each of `select`, `selectors`, `claim`, `workflow` and `escalate` exits 2, and so does each of the flags `--routine`, `--claimant`, `--reason`, `--reproduction-state`, `--run-at`, `--repro-command`, `--observed`, `--evidence-unavailable` and `--blocker-file`; `registry/routines.py` and `registry/lease.py` do not exist; and the GitHub provider has no claim, lease, claim-status or linked-PR-exclusion method.
- AC2: `config.py` reads no `[routines]`, `[routines.selectors]` or `[routines.skills]` key; a fixture carrying all three loads, and `doctor` prints one `obsolete:` line naming exactly the sections present (a fixture with only `[routines]` names only it) and exits 0 when nothing else is wrong; `doctor` has no `routines:` line; and `docs/task-tracking.md`, `task-registry/templates/task-tracking.md` and `task-registry/references/configuration.md` carry no `[routines]` section or key.
- AC3: `lanes.py` accepts only `cues` and `ends`, refuses a lane missing either, and refuses `routine` or `selects` by name; `janitor.md`, `architect.md` and `workflow.md` carry the cues D7 names and keep their chains; `task-registry lanes` prints no `routine:` or `selects:` line; and `session_recap.runnable_lanes()` returns every lane but `none`.
- AC4: `wrap-up-session/scripts/routine_branch.py` and `tests/test-routine-branch.sh` do not exist; no file under `.agents` names `routine_branch.py` or a `routine/` branch; `.agents/git-hooks/pre-push` scans a push only when `UNATTENDED_SCAN=1`; and `tests/test-unattended-scan.sh` and `tests/test-pre-push-gate.sh` pass with their branch-name cases removed.
- AC5: `wrap-up-session/references/routines.md` does not exist; `wrap-up-session/references/unattended.md` holds § *What "unattended" means*, the PR-shape table, the step ledger and § *Unattended scan*; `/sweep` holds its lens steps; `/go` holds § *Crossing the plan handover*; and `grep -rn --include='*.md' --include='*.py' 'references/routines.md' .agents .claude AGENTS.md README.md docs` prints nothing.
- AC6: `task-registry/routine-prompts/` does not exist; `/make-it-simpler`, `/sweep` and `/session-recap` each say in their `SKILL.md` that a scheduled task's prompt is the skill call and that it should say nobody is watching, and `/sweep` names what each lens's run needs (an app that launches for `janitor`, the operator's own transcripts for `workflow`, `require_write_approval = false` and `TASK_REGISTRY_TRUSTED_CONFIG=1` to publish issues); no skill names a model tier, a branch name or inline versus sub-agent dispatch for a scheduled run.
- AC7: `/sweep` stops non-zero when today's `chore(sweep): <lens> <YYYY-MM-DD>` PR is already open, and `janitor` is named in `/sweep` as the weekly verification audit.
- AC8: `/make-it-simpler --weekly` names no `task-registry select` and no `routine_branch.py`; it finds the oldest open `simplify` issue by reading open issues the way `docs/task-tracking.md` § *Reading work* says for the project's own repository with `labels=simplify&sort=created&direction=asc` (under the local provider there is no issue candidate); it works on the branch it was started on, finds an earlier open PR by the title prefix `refactor(simplify): week of`, carries its commits forward and closes it.
- AC9: `/go` given `#N` reads the issue with `task-registry show` and matches it against lane cues, naming the labels in `reason:`; unattended, it stops non-zero on a `show` exit 1 or 2; its `SKILL.md` names no `task-registry workflow` and no `[routines.skills]`.
- AC10: `task-registry escalate` and `registry/escalation.py` do not exist; `upsert` has no `preserve_existing` path or `EXISTING_HELD` disposition and no code reads `escalation_label`; the tests that called `upsert_task_result` call `upsert_task`; `/debug` has no § *Canonical unattended escalation owner*; unattended and unable to reproduce, it opens no PR, does not run `/wrap-up-session`, and exits non-zero with a final message stating what it tried and the question it needs answered; `/verify-evidence`, `/wrap-up-session` and `build/references/run-ledger.md` name no `routine/fix`.
- AC11: `AGENTS.md`'s managed block names no `references/routines.md` and no `routine with no owning skill`; `tasks/concepts.md` has no **claim label**, **consumer routine**, **contract routine**, **deferred routine**, **run stamp** or **selector** entry, and its **lane**, **lane catalogue**, **producer routine** and **skill chain** entries name no `routine:`, `selects:`, `select`, `claim` or `[routines.skills]`; `.claude/skills/tidy/SKILL.md`, `.claude/skills/verify-task-registry/**` and `.agents/skills/sync/SKILL.md` describe no selector, claim or routine branch; and `specs/category-routines.md` and `specs/github-claim-status.md` open with a `> Superseded by specs/routine-agnostic.md` line.
- AC12: the tests that only pinned removed behaviour (`test-routine-selectors.sh`, `test-routine-claim-lease.sh`, `test-routine-skills.sh`, `test-task-escalation.sh`, `test-routine-escalation-handoff.sh`, `test-routine-reproduction-e2e.sh`, `test-workflow-lane.sh`, `test-routine-branch.sh`) are deleted with their rows in `tests/expected-failures.txt`; the escalation cases in `test-task-registry-structure.sh` and `test-task-registry-regressions-github.sh` are removed; `bash tests/run.sh` is green against `tests/expected-failures.txt`.

## Implementation Paths

- `.agents/skills/task-registry/scripts/task-registry.py` — command list, flags, the selection, claim, workflow and escalation code, and `doctor`'s obsolete line.
- `.agents/skills/task-registry/scripts/registry/routines.py`, `lease.py`, `escalation.py` — deleted.
- `.agents/skills/task-registry/scripts/registry/config.py`, `lanes.py`, `upsert.py`, `providers/base.py`, `providers/github.py` — the `[routines]` fields, lane keys, escalation hold path and claim methods.
- `.agents/skills/task-registry/SKILL.md`, `references/configuration.md`, `templates/task-tracking.md`, `docs/task-tracking.md` — the command table and configuration docs.
- `.agents/skills/task-registry/lanes/**` — cues on the three sweep lanes; no `routine:`/`selects:` anywhere.
- `.agents/skills/task-registry/routine-prompts/**` — deleted.
- `.agents/skills/wrap-up-session/references/routines.md` — deleted; `references/unattended.md` — new; `SKILL.md`, `scripts/pr_linkage.py`, `scripts/unattended_scan.py`, `scripts/unattended-scan-rules.json`, `.agents/git-hooks/pre-push` — no branch-name logic.
- `.agents/skills/wrap-up-session/scripts/routine_branch.py` — deleted.
- `.agents/skills/go/SKILL.md`, `debug/SKILL.md`, `sweep/SKILL.md`, `sweep/references/**`, `make-it-simpler/SKILL.md`, `maintain-verification-skill/SKILL.md`, `verify-evidence/SKILL.md`, `yolo/SKILL.md`, `auto-push/SKILL.md`, `build/SKILL.md`, `build/references/run-ledger.md`, `sync/SKILL.md` — the moved sections and removed calls.
- `.agents/skills/session-recap/scripts/session_recap.py` — reads lanes with no `routine:`.
- `.claude/skills/tidy/SKILL.md`, `.claude/skills/verify-task-registry/**` — their descriptions of selection and routines.
- `AGENTS.md`, `README.md` — the managed block's plan-handover pointer and any routine row.
- `specs/category-routines.md`, `github-claim-status.md`, `lane-catalogue.md`, `sweep-routines.md`, `workflow-routing.md`, `unattended-scan.md`, `weekly-simplify.md`, `tasks/concepts.md` — living contracts and vocabulary.
- `tests/**` — the deletions in AC12 and the tests that grep a moved path.

## Build Order

Sizing: 4 slices. Ceiling: per `slice/references/sizing.md`. Over: every slice crosses more than two systems, because a removed command or file and every skill, doc and test that names it change in one commit for the suite to stay green; slices 3 and 4 carry four or more criteria for the same reason.

| # | Slice | Delivers | Surface | Blocked by | ACs | Test first | Verify | Size |
|---|-------|----------|---------|------------|-----|------------|--------|------|
| 1 | Remove escalation | `escalate`, `escalation.py`, the hold path in `upsert` and `/debug`'s escalation owner are gone | `.agents/skills/task-registry/scripts/task-registry.py`, `.agents/skills/task-registry/scripts/registry/escalation.py`, `.agents/skills/task-registry/scripts/registry/upsert.py`, `.agents/skills/task-registry/scripts/registry/routines.py`, `.agents/skills/task-registry/scripts/registry/config.py`, `.agents/skills/task-registry/lanes/**`, `.agents/skills/task-registry/SKILL.md`, `.agents/skills/task-registry/routine-prompts/**`, `.agents/skills/debug/SKILL.md`, `.agents/skills/verify-evidence/SKILL.md`, `.agents/skills/wrap-up-session/SKILL.md`, `.agents/skills/wrap-up-session/references/routines.md`, `.agents/skills/build/references/run-ledger.md`, `.claude/skills/verify-task-registry/**`, `tests/**` | — | 10 | — | `bash tests/affected.sh --run origin/master` | 16 files · 6 systems · 1 AC |
| 2 | Remove issue selection and claiming | `select`, `selectors`, `claim`, `workflow`, `routines.py`, `lease.py`, the provider claim methods and the `[routines]` configuration are gone; `/go #N` matches cues; weekly simplify reads `simplify` issues through § *Reading work* | `.agents/skills/task-registry/scripts/task-registry.py`, `.agents/skills/task-registry/scripts/registry/routines.py`, `.agents/skills/task-registry/scripts/registry/lease.py`, `.agents/skills/task-registry/scripts/registry/config.py`, `.agents/skills/task-registry/scripts/registry/providers/base.py`, `.agents/skills/task-registry/scripts/registry/providers/github.py`, `.agents/skills/task-registry/SKILL.md`, `.agents/skills/task-registry/references/configuration.md`, `.agents/skills/task-registry/templates/task-tracking.md`, `docs/task-tracking.md`, `.agents/skills/go/SKILL.md`, `.agents/skills/make-it-simpler/SKILL.md`, `.agents/skills/task-registry/routine-prompts/**`, `.agents/skills/wrap-up-session/references/routines.md`, `specs/github-claim-status.md`, `specs/workflow-routing.md`, `.claude/skills/verify-task-registry/**`, `tests/**` | 1 | 1, 2, 9 | 2 | `bash tests/affected.sh --run origin/master` | 24 files · 6 systems · 3 ACs |
| 3 | No routine branches or prompts | `routine_branch.py`, the `routine/` namespace and `routine-prompts/` are gone; lanes carry only `cues` and `ends`; sweep and weekly simplify find earlier runs by PR title; the pre-push scan keys on `UNATTENDED_SCAN=1` alone | `.agents/skills/task-registry/scripts/task-registry.py`, `.agents/skills/task-registry/scripts/registry/lanes.py`, `.agents/skills/task-registry/scripts/registry/config.py`, `.agents/skills/task-registry/lanes/**`, `.agents/skills/task-registry/routine-prompts/**`, `.agents/skills/session-recap/scripts/session_recap.py`, `.agents/skills/wrap-up-session/scripts/routine_branch.py`, `.agents/skills/wrap-up-session/scripts/pr_linkage.py`, `.agents/skills/wrap-up-session/scripts/unattended_scan.py`, `.agents/skills/wrap-up-session/scripts/unattended-scan-rules.json`, `.agents/git-hooks/pre-push`, `.agents/skills/wrap-up-session/SKILL.md`, `.agents/skills/wrap-up-session/references/routines.md`, `.agents/skills/sweep/SKILL.md`, `.agents/skills/sweep/references/**`, `.agents/skills/make-it-simpler/SKILL.md`, `.agents/skills/maintain-verification-skill/SKILL.md`, `.agents/skills/session-recap/SKILL.md`, `specs/lane-catalogue.md`, `specs/unattended-scan.md`, `specs/weekly-simplify.md`, `tests/**` | 2 | 3, 4, 6, 7, 8 | 8 | `bash tests/affected.sh --run origin/master` | 30 files · 7 systems · 5 ACs |
| 4 | Retire routines.md | `routines.md` is split into `/sweep`, `/go` and `references/unattended.md`; living specs, `AGENTS.md`, the glossary and the `.claude` skills match; the suite is green | `.agents/skills/wrap-up-session/references/routines.md`, `.agents/skills/wrap-up-session/references/unattended.md`, `.agents/skills/wrap-up-session/SKILL.md`, `.agents/skills/go/SKILL.md`, `.agents/skills/sweep/SKILL.md`, `.agents/skills/yolo/SKILL.md`, `.agents/skills/auto-push/SKILL.md`, `.agents/skills/build/SKILL.md`, `.agents/skills/sync/SKILL.md`, `.agents/skills/task-registry/lanes/**`, `.agents/skills/task-registry/scripts/registry/config.py`, `.agents/skills/task-registry/references/configuration.md`, `.agents/skills/task-registry/templates/task-tracking.md`, `.claude/skills/tidy/SKILL.md`, `.claude/skills/verify-task-registry/**`, `AGENTS.md`, `README.md`, `specs/category-routines.md`, `specs/sweep-routines.md`, `tasks/concepts.md`, `tests/**` | 3 | 5, 11, 12 | — | `bash tests/run.sh` | 30 files · 11 systems · 3 ACs |

Build prompt:

```
Invoke `/build` for `specs/routine-agnostic.md`.
Plan: `## Plan: routine-agnostic` in `tasks/plans/routine-agnostic.md`, 4 slices, ready set 1.
Files: .agents/skills/task-registry/scripts/task-registry.py, .agents/skills/task-registry/scripts/registry/routines.py, .agents/skills/task-registry/scripts/registry/lease.py, .agents/skills/task-registry/scripts/registry/escalation.py, .agents/skills/task-registry/scripts/registry/config.py, .agents/skills/task-registry/scripts/registry/lanes.py, .agents/skills/task-registry/scripts/registry/upsert.py, .agents/skills/task-registry/scripts/registry/providers/base.py, .agents/skills/task-registry/scripts/registry/providers/github.py, .agents/skills/task-registry/SKILL.md, .agents/skills/task-registry/references/configuration.md, .agents/skills/task-registry/templates/task-tracking.md, .agents/skills/task-registry/lanes/**, .agents/skills/task-registry/routine-prompts/**, .agents/skills/wrap-up-session/SKILL.md, .agents/skills/wrap-up-session/references/routines.md, .agents/skills/wrap-up-session/references/unattended.md, .agents/skills/wrap-up-session/scripts/routine_branch.py, .agents/skills/wrap-up-session/scripts/pr_linkage.py, .agents/skills/wrap-up-session/scripts/unattended_scan.py, .agents/skills/wrap-up-session/scripts/unattended-scan-rules.json, .agents/git-hooks/pre-push, .agents/skills/go/SKILL.md, .agents/skills/debug/SKILL.md, .agents/skills/sweep/SKILL.md, .agents/skills/sweep/references/**, .agents/skills/make-it-simpler/SKILL.md, .agents/skills/maintain-verification-skill/SKILL.md, .agents/skills/verify-evidence/SKILL.md, .agents/skills/yolo/SKILL.md, .agents/skills/auto-push/SKILL.md, .agents/skills/build/SKILL.md, .agents/skills/build/references/run-ledger.md, .agents/skills/sync/SKILL.md, .agents/skills/session-recap/scripts/session_recap.py, .agents/skills/session-recap/SKILL.md, .claude/skills/tidy/SKILL.md, .claude/skills/verify-task-registry/**, AGENTS.md, README.md, docs/task-tracking.md, specs/category-routines.md, specs/github-claim-status.md, specs/lane-catalogue.md, specs/sweep-routines.md, specs/workflow-routing.md, specs/unattended-scan.md, specs/weekly-simplify.md, tasks/concepts.md, tests/**.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: Jplugin adds no scheduler, prompt file or branch-naming code: the harness decides when and how a run executes (D1, D11, D15).
Unattended is known only from the prompt's words or a calling skill's declaration; the pre-push scan runs on `UNATTENDED_SCAN=1` alone (D16).
Old `[routines]` configuration loads; `doctor` prints one `obsolete:` line naming the sections present (D13).
The janitor, architect and workflow lanes stay with cues; janitor is the weekly verification audit (D5, D7).
After `/wrap-up-session`, update scheduled task `trig_01BHC4eZXKRieg2fbCood7bZ` ("Weekly simplify (Jplugin)") so its prompt calls `/make-it-simpler --weekly`, keeping its repository, unshallow, push-authorization and no-footer lines and dropping the `routine-prompts/simplify.md` and `routine_branch.py` references; Joao authorized this on 2026-12-23 (D17).
```
