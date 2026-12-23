# Review record: specs/routine-agnostic.md
> Run: 3 · general-purpose · dispatch a714f59048c4ec4ce · spec e129da1f8f29

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | readiness | MUST-FIX | 85 | manual | human | applied | — |
| 2 | readiness | MUST-FIX | 90 | manual | human | applied | — |
| 3 | zoom-out | SHOULD-FIX | 80 | manual | human | applied | — |
| 4 | readiness | SHOULD-FIX | 85 | manual | human | applied | — |
| 5 | readiness | SHOULD-FIX | 80 | manual | human | applied | — |
| 6 | readiness | SHOULD-FIX | 75 | manual | human | applied | — |
| 7 | readiness | SHOULD-FIX | 70 | manual | human | applied | — |
| 8 | readiness | NITPICK | 70 | manual | human | applied | — |
| 9 | readiness | NITPICK | 75 | gated_auto | agent | applied | — |
| 10 | zoom-out | NITPICK | 80 | gated_auto | agent | applied | — |
| 11 | design | SHOULD-FIX | 75 | manual | human | applied | — |
| 12 | design | SHOULD-FIX | 70 | manual | human | applied | — |
| 13 | design | SHOULD-FIX | 70 | manual | human | applied | — |
| 14 | comprehension | NITPICK | 65 | manual | human | applied | — |
| 15 | comprehension | NITPICK | 60 | manual | human | applied | — |

## Report

~~~
review-nonce: aa605b479ac616cd2e97a7a2c7c19a9e
What this proposes: Jplugin stops scheduling its own work. Each "routine" becomes an ordinary skill call that the person schedules in their harness, for example `/make-it-simpler --weekly` or `/sweep --routine janitor`. The machinery that existed only for self-scheduling is deleted: issue selection, claim leases, `escalate`, the `[routines]` configuration, `routine-prompts/`, `routine_branch.py` and the `routine/` branch namespace. A run counts as unattended only when its prompt or a calling skill says so, and the pre-push scan keys on `UNATTENDED_SCAN=1` alone. Codex and Pi lose unattended issue pickup on purpose.
How the existing system works, per this spec: A routine host runs a prompt file from `routine-prompts/`. That prompt picks an issue by selector label (`select`), takes a claim label with a lease (`claim`), and makes a `routine/<name>/<n>-<slug>` branch. It then runs the lane's steps and ends in `/wrap-up-session`, which reads the branch name to decide the PR's draft flag, its `Closes`/`Refs` linkage, whether the run is unattended, and whether the push is scanned. `/go #N` routes through `task-registry workflow`, which maps labels to a routine. A fix run that cannot reproduce calls `escalate`, which puts a hold label on the issue. Weekly simplify is the only routine actually scheduled anywhere.
comprehension: 2 findings
zoom-out: 2 findings
readiness: 8 findings
design: 3 findings

1. [MUST-FIX | confidence: 85 | autofix_class: manual | owner: human] specs/routine-agnostic.md:113 — A scheduled `/sweep --routine <lens>` never reaches `/wrap-up-session`, so it opens no PR. The spec never says whether `/sweep` now calls wrap-up itself. (lens: readiness)
  evidence: spec: "harness scheduler -> session : (1) start; prompt is the skill call, e.g. /sweep --routine janitor" and "skill -> wrap-up : (3) /wrap-up-session" (lines 111–113); repo: `.agents/skills/sweep/SKILL.md` § 7 "Stop. This skill commits nothing but the record and opens nothing. The producer spine's step 4 runs `/wrap-up-session`". `lanes/janitor.md` step 2 is `/wrap-up-session`, and the spine (`routines.md` § *Producer spine*) is what `routine-prompts/janitor.md` runs today, and the spec deletes both.
  failure: The builder has to pick. If `/sweep` is left alone, every scheduled sweep ends with the record committed on the harness branch and no PR, which breaks the `chore(sweep)` PR shape and AC7's duplicate check. If `/sweep` is made to call wrap-up, `/go` on the janitor/architect/workflow lanes (whose chain D7 keeps) runs `/wrap-up-session` twice. The producer-spine precondition (`doctor` plus the `verify-<app>` check before any work) also has no stated new home.

2. [MUST-FIX | confidence: 90 | autofix_class: manual | owner: human] specs/routine-agnostic.md:242 — D12 says `task-registry show` exits 1 for a closed issue. It does not: `show` prints the issue with its status and exits 0. Only the `workflow` command being deleted refuses closed issues. (lens: readiness)
  evidence: spec: "A closed, unknown or unreadable issue (exit 1) or a misconfigured tracker (exit 2) stops an unattended run non-zero"; AC9: "unattended, it stops non-zero on a `show` exit 1 or 2". repo: `registry/detail.py:144` returns `report.exit_code` after rendering `status: {task.status}`; the closed-issue refusal lives only in `task-registry.py:962-969` (`if task.is_terminal: ... no routine starts on a closed task ... , 1`), inside `workflow`. Line 129 also leaves attended behaviour on exit 2 unstated (today `/go` refuses the whole request).
  failure: An issue trigger fires on a closed issue (for example one relabelled after a fix). `/go #N` gets exit 0, matches a lane and builds a duplicate fix PR for finished work. AC9 passes, because it pins only exit codes `show` never returns for this case.

3. [SHOULD-FIX | confidence: 80 | autofix_class: manual | owner: human] specs/routine-agnostic.md:242 — Routing `/go #N` by matching labels against `cues:` drops the label-to-lane mapping. D12 says the cues already carry it, but the lane files show they don't. (lens: zoom-out)
  evidence: spec: "The cues already carry what a label implies; a label-only router is the machinery being removed." repo: `lanes/fix.md` has `selects: bug, tech-debt` but `cues: broken, fails, wrong output, regression, error text pasted`; `lanes/improve.md` has `selects: enhancement, documentation` but cues `add, change, support, new behaviour`; `lanes/plan.md` has `selects: design-decision` and no cue naming it.
  failure: A `bug`-labelled issue titled "Add a retry when X times out" matches improve's `add` cue and routes to `improve` (Closes, a ready PR, a planner) instead of `fix` (`/debug` first). Either keep the one-line `selects:` hint for `/go` or add the label names to each consumer lane's cues. The spec does neither, and no AC pins any label-to-lane outcome.

4. [SHOULD-FIX | confidence: 85 | autofix_class: manual | owner: human] specs/routine-agnostic.md:244 — D14 names 7 living specs. About 22 more have `implementation_paths` naming the deleted files, so wrap-up's spec reconciliation selects them with no direction. One of them is the escalation spec itself. (lens: readiness)
  evidence: spec: "`category-routines.md` and `github-claim-status.md` get a `> Superseded…` line …; `lane-catalogue`, `sweep-routines`, `workflow-routing`, `unattended-scan` and `weekly-simplify` are edited". repo: `specs/routine-reproduction-report.md` ("# Spec: Escalate blocked routine investigations", whose paths include `routines.md`, `routine-prompts/fix.md` and `tests/test-task-escalation.sh`). Others whose frontmatter names `routines.md`, `routine_branch.py` or `routine-prompts/`: `lane-plan-handover.md`, `make-it-simpler.md`, `spec-review-trigger.md`, `quality-receipt-closure.md`, `wrap-up-phases.md`, `debug-owns-bug-fixes.md`, `task-registry.md`, `tracker-owned-index.md` and others. `spec-reconcile.md` step 2 selects "specs whose `implementation_paths` frontmatter intersects the change set".
  failure: The build session's wrap-up gets 20+ unplanned reconciliation candidates outside every slice Surface. It either rewrites them ad hoc or defers each as a task. The escalation spec stays a live, unsuperseded contract for a deleted command.

5. [SHOULD-FIX | confidence: 80 | autofix_class: manual | owner: human] specs/routine-agnostic.md:247 — D17 asks the build session to edit the scheduled task "once the build PR has merged to master". A build session ends at wrap-up's PR, and a human merges it. No AC or slice step says how the session waits for the merge or who does the edit otherwise. (lens: readiness)
  evidence: spec: "The build session, once the build PR has merged to master (the scheduled run checks out master, so an earlier edit would pair the new prompt with the old files)"; build prompt line 307: "Once the build PR has merged to master, and not before, update scheduled task `trig_01BHC4eZXKRieg2fbCood7bZ`". No AC1–AC12 mentions the task, and no slice row owns it.
  failure: The builder either polls for a merge that may come days later, edits early (the mismatch D17 forbids), or ends without editing. In the last case the next weekly run reads the deleted `routine-prompts/simplify.md` and fails. This is R1, with no test and no owner.

6. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/routine-agnostic.md:168 — The PR-shape table is keyed on "Run", but wrap-up today learns the run kind, the issue number and the draft flag only from the branch. The spec doesn't say what wrap-up reads instead, or whether the `/go #N` rows apply to attended runs. (lens: readiness)
  evidence: spec: "| `/go #N`, `plan` lane | conventional | `Refs #N` | yes |" and line 104 "reads: the prompt's or caller's declaration"; repo: `wrap-up-session/SKILL.md:216` "On a `routine/` branch the flags, title and issue linkage come from `references/routines.md` § *Draft and linkage*", which `routine_branch.py parse` drives. The "issue missing or closed → report loudly and open the PR anyway" rule and the report's `Routine:` line (`SKILL.md:286`) have no stated fate.
  failure: The builder invents the declaration (an argument, the `## Lane:` block, conversation memory) and decides alone whether an attended `/go #N` now gets `Closes #N` and a draft for `plan`. Two builders would ship different wrap-up behaviour, and no AC pins either.

7. [SHOULD-FIX | confidence: 70 | autofix_class: manual | owner: human] specs/routine-agnostic.md:258 — Weekly simplify loses `select`'s "skip issues with an open linked PR" rule. The oldest open `simplify` issue, already fixed by last week's still-open PR, is picked again every week. (lens: readiness)
  evidence: spec AC8: "finds the oldest open `simplify` issue by reading open issues … `labels=simplify&sort=created&direction=asc`"; repo: `routines.md` spine step 1 "`task-registry select` … skips issues already carrying the claim label or any open linked PR"; `make-it-simpler/SKILL.md:83` carries the old PR's commits forward but says nothing about its `Closes #N` lines.
  failure: Each week reworks or re-reports the same issue. When the old PR is closed, its `Closes #N` linkage is dropped unless the builder copies it into the new body. The spec doesn't say to, so the carried fix merges without closing its issue.

8. [NITPICK | confidence: 70 | autofix_class: manual | owner: human] specs/routine-agnostic.md:240 — D10 moves § *Crossing the plan handover* into `/go` verbatim in effect, but that section is built on concepts the spec deletes. (lens: readiness)
  evidence: spec: "§ *Crossing the plan handover* moves into `/go`"; repo: `routines.md:276-280` "unattended is § *Unattended detection*. … The routine's claimed issue is the plan's feature issue: `/slice` writes it as the block's `> Issue:` line". AC11 also removes AGENTS.md's "routine with no owning skill" wording without giving the replacement exception text.
  failure: The builder must reword the `> Issue:` source (claimed issue becomes `#N`?) and the AGENTS.md step-3 exception on their own, and could leave a dangling "claimed issue" in the one rule that lets an unattended run build in place.

9. [NITPICK | confidence: 75 | autofix_class: gated_auto | owner: agent] specs/routine-agnostic.md:288 — Slice 2's Delivers includes AC8's behaviour ("weekly simplify reads `simplify` issues through § *Reading work*"), but its ACs column lists only 1, 2 and 9. AC8 sits in slice 3. (lens: readiness)
  evidence: spec line 288: "weekly simplify reads `simplify` issues through § *Reading work* | … | 1, 2, 9"; line 289: "| 3, 4, 6, 7, 8 |".
  failure: Slice 2 must rewrite `/make-it-simpler --weekly` (removing `select` breaks it), but its close checks no criterion for that edit. The test for it arrives a slice later.

10. [NITPICK | confidence: 80 | autofix_class: gated_auto | owner: agent] specs/routine-agnostic.md:253 — AC3's `session_recap.runnable_lanes()` clause, and the `session_recap.py` Implementation Paths entry, describe a change the code doesn't need. (lens: zoom-out)
  evidence: spec line 275: "`session_recap.py` — reads lanes with no `routine:`"; repo: `session-recap/scripts/session_recap.py:361-365` already returns `{name: … for name in lanes.names if name != "none"}`, and the file contains no `routine` string.
  failure: A builder hunts for a `routine:` dependency in `session_recap.py` that doesn't exist and adds the file to slice 3's surface check, which then reports it `untouched:`.

11. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/routine-agnostic.md:103 — The ownership table gives the PR's title and shape two owners: the skill, and `/wrap-up-session` + `unattended.md`. (lens: design)
  evidence: line 103: "The skill the prompt calls … | the work, its PR title and body, and its stop rule"; line 104: "`/wrap-up-session` + `references/unattended.md` (new) | … the PR shape a sweep or weekly simplify asks for".
  failure: Changing a sweep PR title means editing both `/sweep` and `unattended.md` (review card S1), and the two will drift. This is the "pinned mirror" pattern the change is meant to remove.

12. [SHOULD-FIX | confidence: 70 | autofix_class: manual | owner: human] specs/routine-agnostic.md:172 — Writing a step ledger "for every unattended run" extends it from routine branches to `/yolo` and `/auto-push` runs. The spec never says what those runs' "mandatory steps" are, and no AC pins it. (lens: design)
  evidence: "The step ledger is the PR body's list of the run's mandatory steps … it is written for every unattended run"; AC5 only requires `unattended.md` to "hold … the step ledger". Repo: `routines.md` § *Step-ledger rows* applies only "on a `routine/` branch".
  failure: A `/yolo` PR body either gains an invented ledger or quietly lacks one. Both pass every AC, so this change in an existing feature's behaviour ships untested.

13. [SHOULD-FIX | confidence: 70 | autofix_class: manual | owner: human] specs/routine-agnostic.md:256 — The issue-trigger prompt that replaces the fix, improve and plan routines ("`/go #N`, saying nobody is watching") is documented by no skill. AC6 requires the scheduled-prompt guidance only of `/make-it-simpler`, `/sweep` and `/session-recap`. (lens: design)
  evidence: AC6: "`/make-it-simpler`, `/sweep` and `/session-recap` each say in their `SKILL.md` that a scheduled task's prompt is the skill call and that it should say nobody is watching"; line 119: "prompt /go #N, saying nobody is watching"; R3 mitigation relies on "the skills that ship scheduled runs say in their descriptions to put 'nobody is watching' in the prompt".
  failure: An operator wiring a GitHub issue trigger finds no instructions in `/go`. They write `/go #N` alone, the run is treated as attended, and it waits on a question nobody answers. That is R3, for the one path the spec adds.

14. [NITPICK | confidence: 65 | autofix_class: manual | owner: human] specs/routine-agnostic.md:157 — § *What "unattended" means* uses three cross-references a newcomer can't resolve from the spec or `tasks/concepts.md`. (lens: comprehension)
  evidence: "a step `asking-the-person.md` lists becomes a `> Blocked:` line" (no path; the file is `<jplugin root>/references/asking-the-person.md`); "`/wrap-up-session`'s HOLD approval and terminal PR assertion keep their unattended rules"; line 240 "§ *Crossing the plan handover*". None of these is defined in the spec or the glossary.
  failure: A reader can't tell which rules survive the move into `unattended.md`, or what an unattended run does at a planner step, without opening `routines.md`, which the spec deletes.

15. [NITPICK | confidence: 60 | autofix_class: manual | owner: human] specs/routine-agnostic.md:77 — The Problem section lists what is deleted but never says how a routine run flows today (select → claim → branch → lane → wrap-up reading the branch). The "how it works today" paraphrase has to be rebuilt from glossary entries this spec deletes. (lens: comprehension)
  evidence: "Jplugin carries about 8,500 lines of routine machinery … The machinery re-implements what harnesses already give: schedules, issue-event triggers, one session per event, branch naming and permission modes."
  failure: A reviewer can't check that each piece of today's spine gets a new owner or an explicit deletion. That gap is how the wrap-up-after-sweep step (finding 1) and the closed-issue refusal (finding 2) slipped through.

## Not verified
- Whether `task-registry show` exits 2 on a misconfigured tracker (D12 assumes it does); I did not run it.
- R3's claim that the harness's run view shows a waiting question.
- Whether `tests/lib.sh` flags `tests/expected-failures.txt` rows left behind for assertions removed from kept test files (for example the 60 rows for `test-task-registry-regressions-github.sh`). AC12 only removes the rows of deleted files.
~~~
