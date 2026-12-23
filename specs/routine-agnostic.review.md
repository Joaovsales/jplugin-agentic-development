# Review record: specs/routine-agnostic.md
> Run: 2 · general-purpose · dispatch a1c68f8c747f08c62 · spec 55da597ba378

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 2 | design | MUST-FIX | 100 | manual | human | applied | — |
| 3 | design | MUST-FIX | 75 | gated_auto | agent | applied | — |
| 4 | zoom-out | SHOULD-FIX | 100 | gated_auto | agent | applied | — |
| 5 | readiness | SHOULD-FIX | 75 | manual | human | applied | — |
| 6 | readiness | SHOULD-FIX | 75 | manual | human | applied | — |
| 7 | readiness | SHOULD-FIX | 75 | manual | human | applied | — |
| 8 | readiness | SHOULD-FIX | 75 | manual | human | applied | — |
| 9 | design | SHOULD-FIX | 75 | manual | human | applied | — |
| 10 | design | SHOULD-FIX | 75 | manual | human | applied | — |
| 11 | readiness | NITPICK | 75 | gated_auto | agent | applied | — |
| 12 | readiness | NITPICK | 75 | gated_auto | agent | applied | — |
| 13 | zoom-out | NITPICK | 50 | advisory | agent | declined | Keeping the third argument leaves every caller and the live weekly simplify task's prompt text unchanged; format now refuses any value but sweep, so the argument carries no ambiguity. |
| 14 | design | NITPICK | 75 | gated_auto | agent | applied | — |
| 15 | comprehension | NITPICK | 75 | gated_auto | agent | applied | — |
| 16 | readiness | NITPICK | 75 | gated_auto | agent | applied | — |

## Report

~~~
review-nonce: 77dfde65fbf9022dc709ce8d28a4b466
What this proposes: Jplugin stops deciding when a routine runs and which issue it works on. A routine becomes one prompt file under `task-registry/routine-prompts/` that names one skill, and the harness's scheduler or issue trigger fires it. The change deletes issue selection, claiming, leases, escalation, the `[routines]` configuration, the routine/selector lane frontmatter, the issue form of `routine/` branches and `wrap-up-session/references/routines.md`. It adds an `issue.md` prompt that runs `/go #N` unattended for a Claude Code issue event, and possibly a weekly `verify-app.md` audit. The reason is about 8,500 lines of machinery that only the weekly simplify routine uses, plus the owner's choice to stay agnostic about routines and accept that Codex and Pi lose unattended issue pickup.
How the existing system works, per this spec: `task-registry` has `select`, `selectors`, `claim`, `workflow` and `escalate` commands. Consumer routines (`fix`, `improve`, `plan`) poll open issues by selector label in kind-precedence order, claim one with a label and a lease, and branch as `routine/<name>/<issue>-<slug>`, which wrap-up parses to add `Closes`/`Refs #N` and decide draft or ready. Producer routines (`janitor`, `architect`, `workflow`) and weekly simplify use run-stamp branches `routine/<name>/<YYYYMMDD>-sweep`. Lane files carry `routine:`/`selects:`/`deferred:` next to `cues:`, `/go #N` routes through `task-registry workflow`, and an unattended `/debug` that cannot reproduce escalates through `task-registry escalate`. `routines.md` holds the whole contract: selection, the step ledger, the plan-handover override, draft and linkage, the unattended scan and unattended detection.
comprehension: 1 finding(s)
zoom-out: 2 finding(s)
readiness: 8 finding(s)
design: 5 finding(s)

1. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/routine-agnostic.md:182 — `verify-app.md` depends on a `/maintain-verification-skill` step-7 deferral that only exists for `/sweep`, and that skill is outside every Surface (lens: readiness)
  evidence: spec L182 "`/maintain-verification-skill` full pass on `routine/verify-app/<YYYYMMDD>-sweep`, with its step 7 deferred to the caller as under `/sweep`"; AC7 L271 "with the skill's PR step deferred to `/wrap-up-session`". Repository: `.agents/skills/maintain-verification-skill/SKILL.md:114-119` "**When invoked from `/sweep`**, defer this step to the caller…". No `maintain-verification-skill` path appears in the frontmatter `implementation_paths`, § Implementation Paths, or slice 4's Surface.
  failure: when the skill runs directly from `verify-app.md` it is not "invoked from `/sweep`", so step 7 opens its own PR. Either the builder edits a file outside the Surface (a `[SURFACE]` report and a design choice about the deferral wording), or AC7's single wrap-up-owned PR titled `chore(verify): app audit` cannot be met.

2. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: human] specs/routine-agnostic.md:157 — `verify-app` is conditional on open Q2 in the contract but unconditional in AC4, and Q2 claims to block only slice 4 (lens: design)
  evidence: L157 "`janitor`, `architect`, `workflow`, `simplify`, `verify-app` (the last only if Q2 keeps the prompt)"; AC4 L268 "for `janitor`, `architect`, `workflow`, `simplify` and `verify-app`" (no condition); Q2 L260 "Blocks | 4". AC4 is delivered by slice 3 (L307).
  failure: slice 3 has to decide whether `routine_branch.py` accepts `verify-app` before Q2 is answered. Whichever it picks, either L157 or AC4 is violated, and dropping the prompt later means reopening slice 3's code and test.

3. [MUST-FIX | confidence: 75 | autofix_class: gated_auto | owner: agent] specs/routine-agnostic.md:144 — the `doctor` obsolete line is a fixed string naming all three sections in the contract, but AC2 says it names only the sections present (lens: design)
  evidence: L144 "prints `obsolete: [routines] [routines.selectors] [routines.skills] — no longer read; delete them` when any is present"; AC2 L266 "prints one `obsolete:` line naming the sections present".
  failure: a project that carries only `[routines]` gets a line telling it to delete two sections it does not have (contract), or a line that differs from the contract string (AC2). The test pins whichever reading the builder picks.

4. [SHOULD-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/routine-agnostic.md:265 — `upsert_task_result` "stays for its other callers", but `escalation.py` is its only production caller (lens: zoom-out)
  evidence: AC1 "and `upsert_task_result` stays for its other callers". Repository: the only non-test caller is `.agents/skills/task-registry/scripts/registry/escalation.py:254` `return upsert_task_result(registry, task, apply=True)`. The other references are tests (`tests/test-task-registry-providers.sh:354`, `test-task-registry-structure.sh:374`, `test-task-registry-regressions-github.sh:590`).
  failure: the builder keeps a function, plus its `preserve_existing` path and the `EXISTING_HELD` disposition from `_preserved_result` (`upsert.py:477`), that nothing ships to call once slice 1 deletes escalation. That breaks AGENTS.md "remove what your change left unused" and leaves tests pinning dead code.

5. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/routine-agnostic.md:115 — the `/go #N` unattended path has no rule for a closed issue, a misconfigured tracker, or a failed read (lens: readiness)
  evidence: L125 "`task-registry show` (3) | sync | the command's existing provider timeout, exit 1; `/go` matches the goal text alone and says so". Repository: `.agents/skills/go/SKILL.md:59-60` today refuses on exit 2 ("A misconfigured tracker is never routed around"), and `workflow` exits 1 for a closed issue.
  failure: in an `issue.md` run the goal text is just `#N`. A failed `show` therefore matches no cue and routes to `none`, which runs `/brainstorm` unattended. A closed issue is read successfully and routed into a lane that ships a PR. The builder has to choose between stopping non-zero and routing anyway for exit 1, exit 2 and a closed issue.

6. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/routine-agnostic.md:246 — the end state of an unattended `/debug` that cannot reproduce has no exit status, and its interaction with wrap-up's Terminal PR assertion is undefined (lens: readiness)
  evidence: D8 L246 "opens no PR and ends with a final message stating what it tried and the question it needs answered"; AC10 L274 says the same. D10 L248 deletes "the fix-escalation terminal". Repository: `routines.md:446-454`, the exception that today stops wrap-up's terminal assertion from running after an escalation.
  failure: with the exception gone, the builder must decide whether `/debug` exits 0 or non-zero and whether the `fix` lane still reaches `/wrap-up-session`, whose unattended Terminal PR assertion would then report `FAILED — no PR`. Different readings give different harness-visible outcomes for the same no-repro run.

7. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/routine-agnostic.md:272 — "filtering the local index by label" is impossible because index rows carry no labels (lens: readiness)
  evidence: AC8 "adding `labels=simplify&sort=created&direction=asc` on GitHub and filtering the local index by label otherwise". Repository: `task-registry/templates/task-tracking.md` § Reading work, the file index command `grep -nE '^[[:space:]]*(- )?\[[ ~]\]' tasks/todo.md tasks/plans/*.md`. Labels live only in detail files (`providers/local.py:39` `labels` field).
  failure: the builder has to invent the local lookup (scan `tasks/details/*.md` for `- labels:`, or something else) and decide what `Closes #N` means for a local record. The AC's test cannot be written as stated.

8. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/routine-agnostic.md:115 — no prompt or README text says which issue event should start `issue.md` (lens: readiness)
  evidence: L115 "GitHub issue labeled (harness trigger) -> session : (1) new session, prompt pasted from routine-prompts/issue.md"; L175-176 say the README lists "what the environment needs" but name no trigger filter; AC6 pins only the unattended declaration, `UNATTENDED_SCAN=1` and the plan/Refs rule.
  failure: the builder writes `issue.md` and the README without saying which label or event to filter on. An operator who wires "any issue labeled" then starts an unattended, PR-shipping run on every label change, including `now`, `next` and `in-progress`. The builder either invents a trigger label (a design choice) or ships none.

9. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/routine-agnostic.md:248 — issue-event runs lose the PR step ledger that existed for unattended runs, and the spec never says so (lens: design)
  evidence: D10 "The step ledger … survives there for run-stamp PRs"; L183 lists no ledger for `issue.md` runs. Repository: `routines.md:233-245` "Silent omission is the one thing that is never allowed. Pipeline #93 shipped green with `/quality-gate` … never having run". Consumer `routine/fix` and `routine/improve` PRs carry a ledger today.
  failure: `issue.md` replaces those consumer routines but runs on ordinary branches, so its unattended ready PRs carry no ledger and a skipped gate leaves no trace in the PR. Restoring this later means editing `unattended.md`, `issue.md` and `test-routine-step-ledger.sh`. Either decide it explicitly in § Decisions or extend the ledger to declared runs.

10. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/routine-agnostic.md:244 — deleting the three producer lanes (D7) changes session recap's routing, which contradicts D6's "unchanged in behaviour" (lens: design)
  evidence: D6 L244 "Keep simplify, `/sweep` producers, session recap and the unattended scan … unchanged in behaviour"; D7 L245 "Delete the three lane files". Repository: `.agents/skills/session-recap/scripts/session_recap.py:376-385`. `route()` infers a lane from the first skill, so a session starting `/sweep` is today `ambiguous` among `architect, janitor, workflow`; after the deletion it becomes `unrouted`.
  failure: the weekly recap analysis reclassifies every sweep session, and no AC or test (AC3 only pins `runnable_lanes()`) catches the change. The builder must also decide whether `route()` should special-case `/sweep`.

11. [NITPICK | confidence: 75 | autofix_class: gated_auto | owner: agent] specs/routine-agnostic.md:214 — the spec calls the hold label `escalated`, but the shipped label is `needs-investigation` (lens: readiness)
  evidence: L214 "the `escalated` label stop[s] having meaning"; L221 "Issues already carrying `in-progress` or `escalated` labels"; AC10 "`upsert` treats no `escalated` label specially". Repository: `registry/config.py:133` `DEFAULT_ESCALATION_LABEL = "needs-investigation"`.
  failure: the release note and the obsolete-line text the builder writes name a label no project carries, and a builder grepping for `escalated` misses the `escalation_label` paths.

12. [NITPICK | confidence: 75 | autofix_class: gated_auto | owner: agent] specs/routine-agnostic.md:152 — the parse contract says "exit 2 the script failed", but a crash exits 1 (lens: readiness)
  evidence: L152 "exit 3 not a run-stamp branch | exit 2 the script failed"; L158 "any other non-zero is a crash". Repository: `routine_branch.py:144-149`. Parse returns 3 or 0, an uncaught exception exits 1, and only argparse errors give 2.
  failure: a builder following L152 may add a catch-all that maps crashes to 2, or write a test that expects 2 from a crash.

13. [NITPICK | confidence: 50 | autofix_class: advisory | owner: agent] specs/routine-agnostic.md:151 — `format <name> <YYYYMMDD> sweep` keeps a positional argument whose only valid value is a constant (lens: zoom-out)
  evidence: L151 "routine_branch.py format <name> <YYYYMMDD> sweep -> routine/<name>/<YYYYMMDD>-sweep". Repository: `routine_branch.py:131-134`, where the third argument is a free slug.
  failure: once only the `-sweep` form exists, callers still pass a word that carries no information. The builder must decide what `format janitor 20261223 other` does (refuse it or ignore it), and the spec does not say.

14. [NITPICK | confidence: 75 | autofix_class: gated_auto | owner: agent] specs/routine-agnostic.md:143 — no AC pins the removal of the nine CLI flags (lens: design)
  evidence: L143 "Removed flags | `--routine`, `--claimant`, `--reason`, … `--blocker-file`"; AC1 L265 names only commands and modules. Repository: `task-registry.py:128-145` defines them.
  failure: the flags can survive as dead argparse options with no test failing. Adding a flag clause to AC1 makes the removal checkable.

15. [NITPICK | confidence: 75 | autofix_class: gated_auto | owner: agent] specs/routine-agnostic.md:176 — "the two write switches for publishing issues" is used without saying what they are (lens: comprehension)
  evidence: L176 "the two write switches for publishing issues". Neither the spec nor `tasks/concepts.md` defines them; they are `require_write_approval = false` and `TASK_REGISTRY_TRUSTED_CONFIG=1` in `routine-prompts/README.md`.
  failure: a reader cannot tell which configuration the trimmed README must keep, so the builder may drop or rename the switch text while trimming selector content.

16. [NITPICK | confidence: 75 | autofix_class: gated_auto | owner: agent] specs/routine-agnostic.md:269 — the AC5 grep also matches the stale `config.cpython-313.pyc` and misses `.claude/skills/verify-task-registry` (lens: readiness)
  evidence: AC5 "`grep -rn 'references/routines.md' .agents AGENTS.md README.md docs` prints nothing". Repository: `.agents/skills/task-registry/scripts/registry/__pycache__/config.cpython-313.pyc` and `.claude/skills/verify-task-registry/SKILL.md` and `features/README.md` all name `routines.md`. The `.claude` tree is outside the grep, and only `tidy` is covered by AC11.
  failure: the grep prints "Binary file … matches" unless the pycache is regenerated, and `verify-task-registry` keeps a dangling pointer that no AC requires fixing. Narrowing the AC to `--include='*.md' --include='*.py'` and adding `.claude` fixes both.

## Not verified
- Whether Claude Code's GitHub issue trigger exists as the spec describes, and whether Codex and Pi lack one (harness facts, not in the tree).
- Whether the build-lane deletion PR (D9) also removes `deferred` handling in `session_recap.py` and `lanes.py`; the tree still ships `lanes/build.md` with no `cues:`, which AC3's "refuses a lane missing either" would reject until that PR merges.
- The plan file (`tasks/plans/routine-agnostic.md`) holds only slice header rows, so slice Surfaces were checked against the spec's § Build Order table, not a fuller plan.
- I did not trace every test listed in AC12 for references to moved section names (`§ Unattended detection`, `§ Draft and linkage`) beyond confirming that the files exist.
~~~
