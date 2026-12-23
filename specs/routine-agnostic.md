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
  - .agents/skills/go/SKILL.md
  - .agents/skills/debug/SKILL.md
  - .agents/skills/sweep/SKILL.md
  - .agents/skills/make-it-simpler/SKILL.md
  - .agents/skills/verify-evidence/SKILL.md
  - .agents/skills/yolo/SKILL.md
  - .agents/skills/auto-push/SKILL.md
  - .agents/skills/build/SKILL.md
  - .agents/skills/build/references/run-ledger.md
  - .agents/skills/sync/SKILL.md
  - .claude/skills/tidy/SKILL.md
  - .agents/skills/session-recap/scripts/session_recap.py
  - .claude/skills/verify-task-registry/**
  - AGENTS.md
  - docs/task-tracking.md
  - specs/category-routines.md
  - specs/github-claim-status.md
  - specs/lane-catalogue.md
  - specs/sweep-routines.md
  - specs/workflow-routing.md
  - tasks/concepts.md
  - tests/**
---

# Spec: Jplugin is routine agnostic

> Origin: "prompt" (Joao, project thread "Explore when verification skills run", 2026-12-23) · Designed 2026-12-23 · Review status: **draft**
> Visual: specs/routine-agnostic.plan.html
> Review: run 2 · 16 findings — 15 applied, 1 declined, 0 open · spec 55da597ba378 · routine-agnostic.review.md

## Summary

Jplugin stops deciding when work runs and which issue it picks up. A routine is
now one prompt file that names one skill, and the harness's own scheduler
(a Claude Code scheduled task, a Codex scheduled task, cron) decides when it
fires. Everything that existed only to let Jplugin poll for issues and claim
them is deleted: label selectors, kind precedence, claim leases, the `escalate`
command, the `[routines]` configuration and the issue form of `routine/`
branches. The decision not to miss: **Codex and Pi lose unattended issue
pickup**, because only Claude Code has a GitHub issue trigger; Joao accepted
that on 2026-12-23.

## Problem

Jplugin carries about 8,500 lines of routine machinery, tests included, and
only the weekly simplify routine is scheduled anywhere. The consumer routines
(`fix`, `improve`, `plan`) re-implement what a harness's event trigger already
gives: one session per issue event, so nothing needs a claim. Out of scope:
the `/sweep` engine and its lenses, the unattended scan, session recap, and the
`build` lane and the `deferred:` key, which PR 655 already removed.

## Constraints

| Constraint | Value | Source | Detected by |
|------------|-------|--------|-------------|
| No scheduling code | Jplugin ships no scheduler binding, launcher, cron file or per-harness setup page | user | `tests/test-routines-contract.sh` refuses a file under `routine-prompts/` other than the prompts and their README, and refuses the strings `crontab` and `/schedule` in them |
| No issue selection or claiming | `task-registry` has no `select`, `selectors`, `claim`, `workflow` or `escalate` command | user | `tests/test-task-registry-cli.sh` asserts each exits 2 as an unknown command |
| Weekly simplify keeps working | `routine-prompts/simplify.md` stays at its path and runs to a ready PR or a silent exit 0 | user | `tests/test-routines-contract.sh` checks the path and every command the prompt names exists |
| Old configuration still loads | a downstream `docs/task-tracking.md` that still has `[routines]`, `[routines.selectors]` or `[routines.skills]` loads; `task-registry doctor` prints one `obsolete:` line naming the sections | inferred | `tests/test-task-registry-config.sh` loads a fixture with all three sections |
| Lanes stay | every lane with `cues:` keeps working under `/go` | inferred | `tests/test-go-lanes.sh`, `tests/test-lane-catalogue.sh` |
| Producer runs keep their PR shape | a `routine/<name>/<YYYYMMDD>-sweep` branch still parses, still opens a ready PR with the same title and body | inferred | `tests/test-routine-branch.sh`, `tests/test-sweep-routines.sh` |
| Unattended scan still covers unattended runs | every push of a `routine/` branch is still scanned, and a run started from `routine-prompts/issue.md` pushes with `UNATTENDED_SCAN=1` | user | `tests/test-unattended-scan.sh`, `tests/test-pre-push-gate.sh` unchanged; `tests/test-routines-contract.sh` checks `issue.md` names `UNATTENDED_SCAN=1` |

## System design

### Ownership

| Component | Owns (source of truth for) | Reads |
|-----------|----------------------------|-------|
| Harness scheduler (Claude Code scheduled task, Codex scheduled task, cron) | when a routine runs, its repository, environment, permissions, and which issue event starts it | the prompt file text, pasted in |
| `routine-prompts/<name>.md` | what one routine does: the one skill it runs and its stop rule | — |
| `/sweep`, `/make-it-simpler --weekly`, `/maintain-verification-skill`, `/session-recap` | the work itself | the repository |
| `routine_branch.py` | the run-stamp branch name `routine/<name>/<YYYYMMDD>-sweep` and its parse | — |
| `/wrap-up-session` + `references/unattended.md` (new, from `routines.md`) | the PR shape of a run-stamp branch and what counts as unattended | `routine_branch.py parse` |
| `/go` | the lane for a goal or an issue reference, matched on cues | `task-registry show` for an issue reference |

Nothing in Jplugin owns "which issue a routine works on" any more. When the
harness starts a run from an issue event, the issue reference arrives in the
prompt, and the skill reads it with `task-registry show`.

### Interaction

```flow
caption: A routine run after this change
scheduler (harness) -> session : (1) start, prompt text pasted from routine-prompts/<name>.md
session -> skill : (2) run the one skill the prompt names
skill -> routine_branch.py : (3) format routine/<name>/<YYYYMMDD>-sweep
skill -> wrap-up : (4) /wrap-up-session
wrap-up -> routine_branch.py : (5) parse the branch
wrap-up --> tracker : (6) PR: `Refs #N` per issue the sweep record files, `Closes #N` per issue a simplify run fixed
```

```flow
caption: An issue event on Claude Code, which replaces the fix, improve and plan routines
GitHub issue labeled (harness trigger) -> session : (1) new session, prompt pasted from routine-prompts/issue.md (new), issue in the event payload
session -> go (changed) : (2) /go #N, declared unattended
go (changed) -> task-registry show : (3) read the issue
go (changed) -> lane : (4) match title, body and labels against lane cues
```

| Arrow | Mode | On timeout | On duplicate |
|-------|------|------------|--------------|
| scheduler (1) | async, harness-owned | the harness's concern; Jplugin sees no run | a second run the same day finds today's branch and stops non-zero (producers) or adds to it (simplify), as today |
| issue event (1) | async, harness-owned | the harness's concern | two events start two sessions; nothing claims, so two runs can work one issue. The second PR is a duplicate a human closes (D4) |
| `task-registry show` (3) | sync | the command's existing provider timeout, exit 1; `/go` matches the goal text alone and says so | idempotent read |

### Failure unit

A routine run fails alone: no shared claim state, no lease, nothing another run
reads. A broken prompt file breaks only the routines pasted from it.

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

### `routine_branch.py`

```text
routine_branch.py format <name> <YYYYMMDD> sweep   -> routine/<name>/<YYYYMMDD>-sweep
routine_branch.py parse <branch>                    -> "<name> <YYYYMMDD>" exit 0 | exit 3 not a run-stamp branch | any other non-zero: the script failed
```

| Aspect | Contract |
|--------|----------|
| Names | `janitor`, `architect`, `workflow`, `simplify` |
| Arguments | `format` keeps its third `sweep` argument and refuses any other value; the live simplify task's prompt names that call |
| Removed | the `<issue>-<slug>` form and every consumer name; `routine/fix/12-x` exits 3 like any branch that is not a run-stamp branch, so the rule "only 3 means not a routine branch; any other non-zero is a crash" stays as it is |
| Idempotency | pure functions of their arguments |

```sequence
caption: wrap-up on a branch the old issue form named
participant wrap-up
participant routine_branch.py
wrap-up -> routine_branch.py : parse routine/fix/12-crash
routine_branch.py -->> wrap-up : exit 3, not a run-stamp branch
wrap-up -> wrap-up : attended unless the caller declared unattended; open the PR as on any branch
```

### Routine prompts

Each `routine-prompts/<name>.md` is the whole text a person pastes into their
harness's scheduler or event trigger. It names one skill, says what ends the run, and names no
scheduler. The README lists each prompt, its skill and what the environment
needs (an app that launches for `janitor`, which is also the weekly verification audit; the operator's own
transcripts for `workflow`; the two write switches a producer needs to publish issues: `require_write_approval = false` in the task-tracking file and `TASK_REGISTRY_TRUSTED_CONFIG=1` in the run's environment; and, for `issue.md`, which event to start it on).

| Prompt | Skill | Ends |
|--------|-------|------|
| `simplify.md` | `/make-it-simpler --weekly` | ready PR, or silent exit 0 |
| `janitor.md`, `architect.md`, `workflow.md` | `/sweep --routine <name>` | ready docs-only PR carrying the session record |
| `issue.md` (new) | `/go <issue>` for the issue the harness's event names | the run declares itself unattended: wrap-up gets the *Terminal PR assertion — unattended* row as `/yolo` passes it, and every push carries `UNATTENDED_SCAN=1`; the PR body carries the step ledger and `Closes #N`, except a `plan` lane run, which opens a draft with `Refs #N`. An unreadable, closed or unknown issue (`task-registry show` exit 1) or a misconfigured tracker (exit 2) stops the run non-zero naming it, with no lane run. The README says to start it on one opt-in label the project chooses, never on every `issues.labeled` event |
| `fix.md`, `improve.md`, `plan.md` | — | deleted |

## Data models

### Lane frontmatter

| Field | Type | Invariant | Enforced by |
|-------|------|-----------|-------------|
| `cues` | string | required on every lane | `lanes.py` load refuses a lane without it |
| `ends` | string | required | `lanes.py` |
| `routine`, `selects` | — | removed (`deferred` went with PR 655); a lane carrying one is refused at load with the key named | `lanes.py` `FRONTMATTER_KEYS = ("cues", "ends")` |

### Configuration

| Section | After this change |
|---------|-------------------|
| `[routines]` (`claim_label`, `mirror_claim_status`, `escalation_label`, `exclude_labels`, `kind_precedence`) | not read; reported `obsolete:` by `doctor` |
| `[routines.selectors]`, `[routines.skills]` | not read; reported `obsolete:` by `doctor` |
| `[labels]`, `provider`, write switches | unchanged |

### Illegal states

| Illegal combination | Made unrepresentable by |
|---------------------|-------------------------|
| a lane that is a routine but has no cues | the `routine` key no longer exists; `cues` is required |
| a run-stamp branch whose number is read as an issue | the parser returns a date only; no code path looks a number up as an issue |
| a project chain override that disagrees with the lane file | `[routines.skills]` is no longer read |

### Transitions

No status field is added or changed. The claim label and the escalation hold label (`needs-investigation` by default, `escalation_label`)
stop having meaning to Jplugin; issues that carry them keep them, and no code
reads them.

### Migration and compatibility

Downstream projects update the plugin. Old `[routines]` sections load and
`doctor` names them. Issues already carrying `in-progress` or `needs-investigation`
labels are left alone. A project that scheduled the `fix`, `improve` or `plan`
prompt keeps a scheduled task pointing at a deleted file; its next run fails
loudly on the missing file, which is the signal to delete the task.

## Risks

| ID | Risk | Likelihood | Impact | Mitigation | Slice |
|----|------|------------|--------|------------|-------|
| R1 | The weekly simplify run breaks on a removed command (`task-registry select --routine simplify`) | H | M | `/make-it-simpler --weekly` reads open `simplify` issues the way the tracker doc's § *Reading work* says; the contract test runs every command a kept prompt names | 1 |
| R2 | Two issue events start two runs on one issue | M | L | Accepted (D4): the second PR is visible and a human closes it | — |
| R3 | A downstream project relies on `escalate` comments | L | L | The obsolete line and the release note name it | 2 |
| R4 | This change and the build-lane deletion edit the same files | L | M | PR 655 merged on 2026-12-23; this plan is written against that master (D9) | — |

## Decisions

| # | Question | Decision | Source | Why |
|---|---|---|---|---|
| 1 | Who decides when a routine runs? | The harness. Jplugin ships prompts, not schedules. | user | Joao, 2026-12-23: "routine agnostic and assume the harness has it". |
| 2 | A setup page per harness? | No. | user | Joao, 2026-12-23: "we don't need this". |
| 3 | Keep issue polling and claiming? | Delete it, knowing Codex and Pi lose issue pickup. | user | Joao, 2026-12-23: "yes, let's clean up". |
| 4 | Replace claims with anything? | No. One harness event starts one session; a rare duplicate PR is closed by hand. | assumed | A lease exists only because a poller can race; event triggers do not poll. |
| 5 | A weekly full verification audit? | Yes, and it is `janitor`, which already runs `/maintain-verification-skill` with no scope and files each regression as a `bug`. No separate prompt. Whether to schedule it is the project owner's call. | user | Joao, 2026-12-23: "yeah makes sense" to using janitor instead of a new prompt. |
| 6 | Keep simplify, `/sweep` producers, session recap and the unattended scan? | Keep all four unchanged in behaviour. | user | Joao saw the list and did not object. |
| 7 | Keep the producer lanes `janitor`, `architect`, `workflow`? | Keep them and give each `cues:` (`sweep for bugs, verify every feature`, `audit the design, find design debt`, `audit how the agents worked`), so `/go` can route a typed goal to them. | assumed | Without `routine:` a lane needs cues to be reachable, and session recap routes `/sweep` sessions through these lanes; deleting them would change the recap's routing. |
| 8 | What happens to `escalate`, `escalation.py` and `/debug`'s unattended escalation owner? | Delete them. An unattended `/debug` that cannot reproduce opens no PR, does not run `/wrap-up-session`, and exits non-zero with a final message stating what it tried and the question it needs answered; the harness shows that message where it shows every run. No tracker write. | assumed | The escalated label existed to keep an issue out of selection, and selection is gone; the harness already surfaces a run's last message, so a comment command would be a new mechanism. |
| 9 | When does this build? | Now: the build-lane deletion (PR 655) merged on 2026-12-23, and this plan is written against that master. | user | The coordinator relayed that Joao was told one spec, after that PR. |
| 10 | What becomes of `wrap-up-session/references/routines.md`? | It is deleted. What survives moves: the producer spine (doctor, branch, `/sweep`, `/wrap-up-session`, in that order) and the `janitor`, `architect`, `workflow` steps into `/sweep`; § *Crossing the plan handover* into `/go`; the run-stamp draft and linkage table, § *Unattended scan* and § *Unattended detection* into a new `wrap-up-session/references/unattended.md`. The step ledger (the PR body's list of the run's mandatory steps, each executed or kept with `skip: <reason>`) survives there for run-stamp PRs and for runs `issue.md` declared, and § *Unattended detection* gains the `issue.md` declaration. Selection, claims, the consumer steps, the fix-escalation terminal and the E2E handoff on `routine/fix` are deleted. | assumed | Each kept rule ends up beside the one skill that reads it. |
| 11 | Move `routine-prompts/` out of `task-registry`? | No. It stays at `task-registry/routine-prompts/`, and the live simplify task now names that path (Joao approved the fix on 2026-12-23; done the same day). | assumed | A move touches every test and doc that names the directory for no reader's gain. |
| 12 | How does `/go #N` route without `workflow`? | It reads the issue with `task-registry show` and matches title, body and labels against lane cues, quoting the issue's labels in `reason:`. | assumed | The cues already carry the words a bug label implies; a second, label-only router is the machinery being removed. |
| 13 | Old `[routines]` configuration downstream? | Load it, ignore it, and have `doctor` print one `obsolete:` line. | assumed | Refusing would break every downstream project on upgrade; silent ignoring would hide dead config. |
| 15 | How do issue-event runs stay unattended and linked? | One prompt, `routine-prompts/issue.md`, runs `/go` for the event's issue and declares the run unattended the way `/yolo` does; a `plan` lane run opens a draft with `Refs #N`, every other lane `Closes #N`. | assumed | Without it an issue-triggered run reads as attended: it asks a user who is not there, stops at a build prompt, and pushes unscanned code written from issue text. |
| 14 | Living specs that describe the removed machinery (`category-routines`, `github-claim-status`, parts of `lane-catalogue`, `sweep-routines`, `workflow-routing`)? | `category-routines.md` and `github-claim-status.md` get a `> Superseded by specs/routine-agnostic.md` line and keep their text as history; the others are edited to describe the tree after this change. | assumed | Wrap-up's spec reconciliation needs every living spec to match the code. |

## Acceptance Criteria

- AC1: `task-registry.py` accepts only `show`, `doctor`, `upsert`, `lanes`, `closes` and `retire-index`; each of `select`, `selectors`, `claim`, `workflow` and `escalate` exits 2, and so does each of the flags `--routine`, `--claimant`, `--reason`, `--reproduction-state`, `--run-at`, `--repro-command`, `--observed`, `--evidence-unavailable` and `--blocker-file`; `registry/routines.py`, `registry/lease.py` and `registry/escalation.py` do not exist; the GitHub provider has no claim, lease, claim-status or linked-PR-exclusion method; and the tests that called `upsert_task_result` call `upsert_task`.
- AC2: `config.py` reads no `[routines]`, `[routines.selectors]` or `[routines.skills]` key; a fixture configuration carrying all three loads, and `task-registry doctor` prints one `obsolete:` line naming exactly the sections present (a fixture with only `[routines]` names only it) and exits 0 when nothing else is wrong; and `docs/task-tracking.md`, `task-registry/templates/task-tracking.md` and `task-registry/references/configuration.md` carry no `[routines]` section or key.
- AC3: `lanes.py` accepts only `cues` and `ends` frontmatter, refuses a lane missing either, and refuses `routine` or `selects` by name; `janitor.md`, `architect.md` and `workflow.md` carry the cues D7 names and keep their chains; `fix`, `improve`, `plan` and `simplify` keep their cues and chains; `task-registry lanes` prints no `routine:` or `selects:` line; and `session_recap.runnable_lanes()` returns every lane but `none`.
- AC4: `routine_branch.py` formats and parses only `routine/<name>/<YYYYMMDD>-sweep` for `janitor`, `architect`, `workflow` and `simplify`, and `format` refuses a third argument other than `sweep`; `routine/fix/12-x` and a branch outside `routine/` exit 3; § *Unattended detection* still treats every other non-zero code as the script failing.
- AC5: `wrap-up-session/references/routines.md` does not exist; `wrap-up-session/references/unattended.md` holds the run-stamp draft and linkage table, the step ledger for run-stamp PRs and for runs `issue.md` declared, § *Unattended scan* and § *Unattended detection*; `/sweep` holds the producer spine; `/go` holds § *Crossing the plan handover*; and `grep -rn --include='*.md' --include='*.py' 'references/routines.md' .agents .claude AGENTS.md README.md docs` prints nothing.
- AC6: `routine-prompts/` holds `README.md`, `simplify.md`, `janitor.md`, `architect.md`, `workflow.md` and `issue.md`, and nothing else; no prompt contains `task-registry select`, `task-registry claim`, `task-registry escalate`, `crontab` or `/schedule`; every script and skill a prompt names exists; and `issue.md` declares the run unattended, names `UNATTENDED_SCAN=1`, states the `plan` draft and `Refs` rule, stops non-zero on a `task-registry show` exit 1 or 2, and the README names one opt-in label as the trigger filter.
- AC7: there is no `verify-app.md`; `routine-prompts/README.md` names `janitor.md` as the weekly verification audit, and says it runs `/maintain-verification-skill`'s full pass and files each regression as a `bug`.
- AC8: `/make-it-simpler --weekly` names no `task-registry select`; it finds the oldest open `simplify` issue by reading open issues the way `docs/task-tracking.md` § *Reading work* says for the project's own repository, adding `labels=simplify&sort=created&direction=asc`; under the local provider the weekly run has no issue candidate (the old open-linked-PR skip goes: a simplify PR carries earlier weeks forward); and `simplify.md` still produces a `routine/simplify/<YYYYMMDD>-sweep` branch and a ready PR titled `refactor(simplify): week of <YYYY-MM-DD>`.
- AC9: `/go` given `#N` reads the issue with `task-registry show` and matches it against lane cues, naming the issue's labels in `reason:`; `/go`'s `SKILL.md` names no `task-registry workflow` and no `[routines.skills]`.
- AC10: `task-registry escalate` and `registry/escalation.py` do not exist `upsert` has no `preserve_existing` path or `EXISTING_HELD` disposition, and no code reads `escalation_label`; `/debug` has no § *Canonical unattended escalation owner*; unattended (a `routine/` branch or a run that `issue.md` declared) and unable to reproduce, it opens no PR, does not run `/wrap-up-session`, and exits non-zero with a final message stating what it tried and the question it needs answered; `/verify-evidence` and `/wrap-up-session` name no `routine/fix`.
- AC11: `AGENTS.md`'s managed block names no `references/routines.md`; `tasks/concepts.md` has no **claim label**, **consumer routine**, **contract routine**, **deferred routine** or **selector** entry, and its **lane**, **lane catalogue**, **producer routine**, **run stamp** and **skill chain** entries name no `routine:`, `selects:`, `select`, `claim` or `[routines.skills]`; `.claude/skills/tidy/SKILL.md` and `.agents/skills/sync/SKILL.md` describe no selector or claim; and `specs/category-routines.md` and `specs/github-claim-status.md` open with a `> Superseded by specs/routine-agnostic.md` line.
- AC12: the tests that only pinned removed behaviour (`test-routine-selectors.sh`, `test-routine-claim-lease.sh`, `test-routine-skills.sh`, `test-task-escalation.sh`, `test-routine-escalation-handoff.sh`, `test-routine-reproduction-e2e.sh`, `test-workflow-lane.sh`) are deleted with their rows in `tests/expected-failures.txt`; the escalation cases in `test-task-registry-structure.sh` and `test-task-registry-regressions-github.sh` are removed; every other test passes, and `bash tests/run.sh` is green against `tests/expected-failures.txt`.

## Implementation Paths

- `.agents/skills/task-registry/scripts/task-registry.py` — the command list, flags, `_select`, `_claim`, `_workflow`, `_selectors`, escalation wiring and the `doctor` obsolete line.
- `.agents/skills/task-registry/scripts/registry/routines.py`, `lease.py`, `escalation.py` — deleted.
- `.agents/skills/task-registry/scripts/registry/config.py` — the `[routines]` fields, validators and the obsolete-section detection.
- `.agents/skills/task-registry/scripts/registry/lanes.py` — frontmatter keys, routine properties and `runnable_lanes`' filter input.
- `.agents/skills/task-registry/scripts/registry/upsert.py` — the `is_escalated` branch, `upsert_task_result`'s `preserve_existing` path and `EXISTING_HELD`.
- `.agents/skills/task-registry/scripts/registry/providers/base.py`, `providers/github.py` — claim, lease, claim-status, attribution and linked-PR-exclusion methods.
- `.agents/skills/task-registry/SKILL.md`, `references/configuration.md`, `templates/task-tracking.md`, `docs/task-tracking.md` — the command table and configuration docs.
- `.agents/skills/task-registry/lanes/**` — three producer lanes deleted; `routine:`/`selects:` lines dropped from the rest.
- `.agents/skills/task-registry/routine-prompts/**` — `fix.md`, `improve.md`, `plan.md` deleted (slice 2), `issue.md` added, README trimmed and naming `janitor` as the weekly verification audit.
- `.agents/skills/wrap-up-session/references/routines.md` — deleted; `references/unattended.md` — new; `SKILL.md` — its pointers and the fix-escalation exception.
- `.agents/skills/wrap-up-session/scripts/routine_branch.py` — run-stamp form only.
- `.agents/skills/auto-push/SKILL.md`, `build/SKILL.md`, `build/references/run-ledger.md`, `sync/SKILL.md`, `.claude/skills/tidy/SKILL.md` — pointers to `routines.md`, `routine/fix` and selection.
- `.agents/skills/go/SKILL.md`, `debug/SKILL.md`, `sweep/SKILL.md`, `make-it-simpler/SKILL.md`, `verify-evidence/SKILL.md`, `yolo/SKILL.md` — the moved sections and removed calls.
- `.agents/skills/session-recap/scripts/session_recap.py` — `runnable_lanes` and `route` read lanes that no longer carry `routine:`.
- `.claude/skills/verify-task-registry/**` — the `routines` and `escalate-investigation` feature files.
- `AGENTS.md` — the managed block's pointer to the plan-handover rule.
- `specs/category-routines.md`, `specs/github-claim-status.md`, `specs/lane-catalogue.md`, `specs/sweep-routines.md`, `specs/workflow-routing.md`, `tasks/concepts.md` — living contracts and vocabulary.
- `tests/**` — the deleted tests above; `test-routines-contract.sh`, `test-routine-branch.sh`, `test-routine-wrapup.sh`, `test-routine-step-ledger.sh`, `test-lane-catalogue.sh`, `test-go-lanes.sh`, `test-task-registry-cli.sh`, `test-task-registry-config.sh`, `test-sweep-routines.sh`, `test-doc-conventions.sh` and the others that grep a moved path, updated.

## Build Order

Sizing: 4 slices. Ceiling: per `slice/references/sizing.md`. Over: every slice crosses more than two systems, because a removed command and every skill, doc and test that names it must change in one commit for the suite to stay green; slice 2 carries four criteria and slice 4 five, because each set describes one removal that is only consistent as a whole.

| # | Slice | Delivers | Surface | Blocked by | ACs | Test first | Verify | Size |
|---|-------|----------|---------|------------|-----|------------|--------|------|
| 1 | Remove escalation | `escalate`, `escalation.py` and `/debug`'s unattended escalation owner are gone; an unattended `/debug` that cannot reproduce ends with no PR and a final message | `.agents/skills/task-registry/scripts/task-registry.py`, `.agents/skills/task-registry/scripts/registry/escalation.py`, `.agents/skills/task-registry/scripts/registry/upsert.py`, `.agents/skills/task-registry/scripts/registry/routines.py`, `.agents/skills/task-registry/lanes/**`, `.agents/skills/task-registry/SKILL.md`, `.agents/skills/debug/SKILL.md`, `.agents/skills/verify-evidence/SKILL.md`, `.agents/skills/wrap-up-session/SKILL.md`, `.agents/skills/wrap-up-session/references/routines.md`, `.agents/skills/task-registry/routine-prompts/**`, `.claude/skills/verify-task-registry/**`, `tests/**` | — | 10 | — | `bash tests/affected.sh --run origin/master` | 14 files · 5 systems · 1 AC |
| 2 | Remove issue selection and claiming | `select`, `selectors`, `claim` and `workflow` are gone with `routines.py`, `lease.py`, the provider claim methods and the `[routines]` configuration; `fix.md`, `improve.md` and `plan.md` prompts are deleted; `/go #N` matches cues and weekly simplify reads `simplify` issues through § *Reading work* | `.agents/skills/task-registry/scripts/task-registry.py`, `.agents/skills/task-registry/scripts/registry/routines.py`, `.agents/skills/task-registry/scripts/registry/lease.py`, `.agents/skills/task-registry/scripts/registry/config.py`, `.agents/skills/task-registry/scripts/registry/providers/base.py`, `.agents/skills/task-registry/scripts/registry/providers/github.py`, `.agents/skills/task-registry/SKILL.md`, `.agents/skills/task-registry/references/configuration.md`, `.agents/skills/task-registry/templates/task-tracking.md`, `docs/task-tracking.md`, `.agents/skills/go/SKILL.md`, `.agents/skills/make-it-simpler/SKILL.md`, `.agents/skills/task-registry/routine-prompts/**`, `.agents/skills/wrap-up-session/references/routines.md`, `specs/github-claim-status.md`, `specs/workflow-routing.md`, `.claude/skills/verify-task-registry/**`, `tests/**` | 1 | 1, 2, 8, 9 | 2 | `bash tests/affected.sh --run origin/master` | 25 files · 6 systems · 4 ACs |
| 3 | Lanes and branches without routines | lanes carry only `cues` and `ends`, the three producer lanes carry cues, and `routine_branch.py` knows only the run-stamp form | `.agents/skills/task-registry/scripts/task-registry.py`, `.agents/skills/task-registry/scripts/registry/lanes.py`, `.agents/skills/task-registry/lanes/**`, `.agents/skills/session-recap/scripts/session_recap.py`, `.agents/skills/wrap-up-session/scripts/routine_branch.py`, `.agents/skills/sweep/SKILL.md`, `specs/lane-catalogue.md`, `tests/**` | 2 | 3, 4 | 4 | `bash tests/affected.sh --run origin/master` | 20 files · 6 systems · 2 ACs |
| 4 | Retire routines.md and add the run prompts | `routines.md` is split into `/sweep`, `/go` and `references/unattended.md`; the prompts are the four kept ones plus `issue.md`, with `janitor` named as the weekly verification audit; living specs, `AGENTS.md` and the glossary match; the suite is green | `.agents/skills/wrap-up-session/references/routines.md`, `.agents/skills/wrap-up-session/references/unattended.md`, `.agents/skills/wrap-up-session/SKILL.md`, `.agents/skills/go/SKILL.md`, `.agents/skills/sweep/SKILL.md`, `.agents/skills/yolo/SKILL.md`, `.claude/skills/verify-task-registry/**`, `.agents/skills/auto-push/SKILL.md`, `.agents/skills/build/SKILL.md`, `.agents/skills/build/references/run-ledger.md`, `.agents/skills/sync/SKILL.md`, `.claude/skills/tidy/SKILL.md`, `.agents/skills/task-registry/lanes/**`, `.agents/skills/task-registry/scripts/registry/config.py`, `.agents/skills/task-registry/references/configuration.md`, `.agents/skills/task-registry/templates/task-tracking.md`, `.agents/skills/task-registry/routine-prompts/**`, `AGENTS.md`, `specs/category-routines.md`, `specs/sweep-routines.md`, `tasks/concepts.md`, `tests/**` | 3 | 5, 6, 7, 11, 12 | — | `bash tests/run.sh` | 33 files · 11 systems · 5 ACs |

Build prompt:

```
Invoke `/build` for `specs/routine-agnostic.md`.
Plan: `## Plan: routine-agnostic` in `tasks/plans/routine-agnostic.md`, 4 slices, ready set 1.
Files: .agents/skills/task-registry/scripts/task-registry.py, .agents/skills/task-registry/scripts/registry/routines.py, .agents/skills/task-registry/scripts/registry/lease.py, .agents/skills/task-registry/scripts/registry/escalation.py, .agents/skills/task-registry/scripts/registry/config.py, .agents/skills/task-registry/scripts/registry/lanes.py, .agents/skills/task-registry/scripts/registry/upsert.py, .agents/skills/task-registry/scripts/registry/providers/base.py, .agents/skills/task-registry/scripts/registry/providers/github.py, .agents/skills/task-registry/SKILL.md, .agents/skills/task-registry/references/configuration.md, .agents/skills/task-registry/templates/task-tracking.md, .agents/skills/task-registry/lanes/**, .agents/skills/task-registry/routine-prompts/**, .agents/skills/wrap-up-session/SKILL.md, .agents/skills/wrap-up-session/references/routines.md, .agents/skills/wrap-up-session/references/unattended.md, .agents/skills/wrap-up-session/scripts/routine_branch.py, .agents/skills/go/SKILL.md, .agents/skills/debug/SKILL.md, .agents/skills/sweep/SKILL.md, .agents/skills/make-it-simpler/SKILL.md, .agents/skills/verify-evidence/SKILL.md, .agents/skills/yolo/SKILL.md, .agents/skills/auto-push/SKILL.md, .agents/skills/build/SKILL.md, .agents/skills/build/references/run-ledger.md, .agents/skills/sync/SKILL.md, .claude/skills/tidy/SKILL.md, .agents/skills/session-recap/scripts/session_recap.py, .claude/skills/verify-task-registry/**, AGENTS.md, docs/task-tracking.md, specs/category-routines.md, specs/github-claim-status.md, specs/lane-catalogue.md, specs/sweep-routines.md, specs/workflow-routing.md, tasks/concepts.md, tests/**.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: Jplugin ships no scheduler binding, setup page, `crontab` or `/schedule` text (D1, D2).
Constraints: `routine-prompts/` stays at `task-registry/routine-prompts/`, and `simplify.md` keeps its path and its `routine_branch.py format simplify <YYYYMMDD> sweep` call: a live scheduled task runs it (D11).
Constraints: old `[routines]` configuration loads and `doctor` names it obsolete; never refuse it (D13).
Constraints: the producer lanes stay, with cues (D7); `janitor` is the weekly verification audit, with no `verify-app` prompt (D5).
```
