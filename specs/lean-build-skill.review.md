# Review record: specs/lean-build-skill.md
> Run: 1 · general-purpose · dispatch a5a5079ba811586b8 · spec 2c8d9ab44e69

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | comprehension | SHOULD-FIX | 100 | manual | agent | applied | — |
| 2 | comprehension | SHOULD-FIX | 75 | manual | agent | applied | — |
| 3 | zoom-out | SHOULD-FIX | 50 | manual | human | applied | — |
| 4 | readiness | MUST-FIX | 75 | manual | agent | applied | — |
| 5 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 6 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 7 | readiness | MUST-FIX | 75 | manual | human | applied | — |
| 8 | readiness | SHOULD-FIX | 75 | manual | agent | applied | — |
| 9 | readiness | SHOULD-FIX | 75 | manual | agent | applied | — |
| 10 | readiness | SHOULD-FIX | 50 | manual | agent | applied | — |
| 11 | design | MUST-FIX | 100 | manual | agent | applied | — |
| 12 | design | MUST-FIX | 100 | manual | human | applied | — |
| 13 | design | MUST-FIX | 75 | manual | agent | applied | — |
| 14 | design | SHOULD-FIX | 100 | manual | agent | applied | — |

## Report

~~~
review-nonce: 3f25c4d1dea554add37eee4dd15e7339
What this proposes: Rewrite `.agents/skills/build/SKILL.md` so it describes only the common solo run (find plan and spec, enter a worktree, baseline, build each ready slice, close it, quality gate, validate, report), stating each step's outcome and reason. Six rare cases move to one reference file each, read only on a stated condition. Entering a worktree becomes the default, with two stay-put exceptions (already a linked worktree, or a single-use clone). The report template and "Forbidden completion patterns" are replaced by a contents list plus two script-backed proofs, under word caps of 2,000 for `SKILL.md` and 7,500 with references. An `/eval` comparison on two fixture features, with a keep-or-revert rule fixed in advance, decides whether the rewrite stays; the worktree default stays either way.
How the existing system works, per this spec: Today's `SKILL.md` is about 5,040 words (9,301 with its references) and mixes the common run with rare cases. Whether a build enters a worktree is decided by four conditions, which the spec does not list. The build ends with a fixed report template and a "Forbidden completion patterns" section; `run_ledger.py record` and the `[x]`-header check are relied on by scripts and `/wrap-up-session`. Other skills and tests cite `/build` sections by name and pin its wording, and the build-eval fixtures stage a plan in an older format. The spec describes the current skill mostly by what it removes, so I could not state today's phases or which five reference files it means.
comprehension: 2 findings
zoom-out: 1 finding
readiness: 7 findings
design: 4 findings

1. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/lean-build-skill.md:85 — the comparison rests on three terms the spec never defines: "`/eval` Mode B", "blinded" (line 29) and "the runbook's staging check" (AC1, line 136). None is in `tasks/concepts.md` or `AGENTS.md`. (lens: comprehension)
  evidence: `One `/eval` Mode B run compares master with the rewritten skill on both features` (specs/lean-build-skill.md:85); `the runbook's staging check passes on both features` (specs/lean-build-skill.md:136)
  failure: a reader cannot say what is blinded from whom, what Mode B requires, or what command AC1's "staging check" is, so AC1's pass condition is whatever the builder writes into the runbook in slice 1.

2. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/lean-build-skill.md:60 — the current system is described only by what is removed: "the four conditions", "the existing five" (line 132), the report template. `> Candidates:` (line 51) and "the blocked exit" (line 118) are also used without definition. (lens: comprehension)
  evidence: `The four conditions that used to decide this are gone.` (specs/lean-build-skill.md:60-61); `the existing five stay` (specs/lean-build-skill.md:132)
  failure: a fresh reader cannot state how `/build` works today or which behaviours the "common run" list leaves out, so they cannot judge what the rewrite deletes.

3. [SHOULD-FIX | confidence: 50 | autofix_class: manual | owner: human] specs/lean-build-skill.md:87 — the keep-or-revert rule has no noise margin, against the eval skill's own sizing rule and the precedent rule for these fixtures. (lens: zoom-out)
  evidence: `its count of runs ending on a green suite are not lower than master's, and its median cost per run is not higher` (specs/lean-build-skill.md:88-90); `Run at least two trials per cell when variance could flip the verdict, and call a gap inside the noise inconclusive.` (.agents/skills/eval/SKILL.md:80-81); the precedent allowed `its cost is at most twice arm A's` (tests/fixtures/build-eval/README.md:154)
  failure: with four runs per arm, a rewrite that changes nothing fails "median cost not higher" about half the time on run-to-run variance, and the builder reverts slices 3 and 4 on noise; the inconclusive edge case (line 114) covers only failed runs.

4. [MUST-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/lean-build-skill.md:161 — slice 1's Verify cannot pass with a plan that also works when staged, and it checks one of the two features AC1 names. (lens: readiness)
  evidence: Verify is `slice.py ready --plan tests/fixtures/build-eval/retrykit/plans/current.md --spec tests/fixtures/build-eval/retrykit/specs/retry-with-budget.md` (specs/lean-build-skill.md:161). Run from the repo root against the existing slice-header plan `plans/design.md` (`> Spec: specs/retry-with-budget.md`), the same command prints `slice: ... has no `## Plan:` block naming 'tests/fixtures/build-eval/retrykit/specs/retry-with-budget.md'` and exits 2; run from inside `tests/fixtures/build-eval/retrykit` with relative paths it exits 0.
  failure: the builder either writes the repo-root path into the fixture plan's `> Spec:` line to turn Verify green, which then names a spec that does not exist in a staged run directory, or cannot close slice 1; confkit is never checked.

5. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/lean-build-skill.md:151 — the list of tests that pin `/build` wording is incomplete: at least three tests and one skill outside every slice's Surface pin text that slice 3 moves out of `SKILL.md`. (lens: readiness)
  evidence: `existing assertions that pin `/build` wording` names four tests (specs/lean-build-skill.md:151). Outside them: `assert_prose_contains "$build" "practical obstacle"` plus two more routine-fix phrases (tests/test-routine-escalation-handoff.sh:25-30); `assert_file_contains "$f" "task-registry.py upsert <id>"` on `build/SKILL.md` (tests/test-skill-invocation-chain.sh:227); `assert_file_contains ".../build/SKILL.md" 'references/delegated-slice.md'` (tests/test-design-stack-workflow.sh:23); `/build` Phase 4 cited in .agents/skills/verify-evidence/SKILL.md:201,355-356.
  failure: slice 3 moves the routine-branch and issue-linking steps to references (AC3 forbids them in `SKILL.md`), its Verify stays green, and the full suite goes red at wrap-up. The first two tests build their path as `$tree/skills/build/SKILL.md`, so `tests/affected.sh` does not select them at Slice Close. The alternative is leaving the steps in `SKILL.md` to keep those tests green, which breaks AC3.

6. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/lean-build-skill.md:132 — "the existing five" is wrong and the new reference files have no names. (lens: readiness)
  evidence: `One per rare case in the table above; the existing five stay` (specs/lean-build-skill.md:132); the tree has six: `candidates.md`, `delegated-slice.md`, `design-stack-gates.md`, `gate-integrity.md`, `harness-dispatch.md`, `run-ledger.md` (.agents/skills/build/references/). Three table cases already have a file (Candidates, UI gates, delegated slices).
  failure: the builder chooses the file names that `tests/test-lean-build-skill.sh` then pins, and decides whether "Parallel dispatch and delegated slices" is a new file or is merged into `delegated-slice.md`, which is the sub-agent's brief that `/debug` and `/verify-deployment` also dispatch with (debug/SKILL.md:137, verify-deployment/SKILL.md:162).

7. [MUST-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/lean-build-skill.md:81 — the spec requires deletion but never says which behaviours are deleted, kept or moved. (lens: readiness)
  evidence: `so text is removed and not only moved` (specs/lean-build-skill.md:81-82); `or deleted when the behaviour is gone` (specs/lean-build-skill.md:111). Today's skill carries behaviours that appear in neither the common-run list (lines 34-37) nor the rare-case table: Phase 1.5 changed verification map (.agents/skills/build/SKILL.md:379), Phase 2 (397), the three-round Phase 4 loop and AC classification (425, 101), Phase 4.5 ambiguity batch (449), Phase 5 backlog update (477), the gate base and `> Dispatched:` record (216), ambiguities copied to disk (274), the blocked exit (279), the checkpoint flush (357), the background-test wait and refusal rule (109-121).
  failure: to reach 2,000 words the builder picks which of these to drop; two builders ship different `/build` behaviours that both pass AC1 to AC5, and the choice is made by whichever pinning test is easiest to delete. Line 66-69's list of surviving "never" rules is also unclear as exhaustive or illustrative (GATE_TAMPERED and "does not push" are script- or report-backed but not listed).

8. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/lean-build-skill.md:85 — the run is called Mode B but cannot follow Mode B's steps, and slice 1 does not say what the runbook must become. (lens: readiness)
  evidence: `One `/eval` Mode B run ... on both features, two runs per arm per feature` (specs/lean-build-skill.md:85-86); Mode B requires `Three arms run — `unchanged`, `previous` and `candidate`` and `at least four distinct organic prompts` (.agents/skills/eval/SKILL.md:121, 129); `MIN_PROMPTS = 4` (.agents/skills/eval/scripts/variant-holdout.py:37). The runbook still stages into `tasks/todo.md`, checks with `--index tasks/todo.md`, and carries AC17's rule and measures (tests/fixtures/build-eval/README.md:43, 57, 148; answer-key.md:165).
  failure: a builder who invokes Mode B is refused at the split with two prompts, or improvises a procedure; slice 1's "the runbook matches" leaves open whether the arms table, the prompts ("the plan is in tasks/todo.md"), the test-freeze and design-finding measures, the old plan files and the rule text are rewritten or kept.

9. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/lean-build-skill.md:59 — "single-use clone" has no stated signal. (lens: readiness)
  evidence: `A session in a single-use clone, such as a cloud container, stays in the clone, because no other session can share it.` (specs/lean-build-skill.md:59-60)
  failure: the builder invents how `/build` recognises one (an environment variable, a guess, a question), and AC2's test can only pin the phrase; a staged eval run directory or a CI checkout is classified differently by different sessions.

10. [SHOULD-FIX | confidence: 50 | autofix_class: manual | owner: agent] specs/lean-build-skill.md:56 — the spec does not say how the spec and plan reach the new worktree. (lens: readiness)
  evidence: `It enters one before the baseline, through the harness's own worktree tool or `scripts/bootstrap-worktree.sh`` (specs/lean-build-skill.md:57-58); `/plan` and `/slice` contain no commit step (grep of plan/SKILL.md, slice/SKILL.md, build-prompt.md), `git worktree add` carries tracked files only (bootstrap-worktree.sh:4-5), and pre-flight says `If empty or missing: **STOP** — run `/plan` first` (.agents/skills/build/SKILL.md:72).
  failure: on a planning session that left its spec and plan uncommitted, the default build enters a worktree with neither file and stops at pre-flight; today that path is reached only under the four conditions.

11. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/lean-build-skill.md:49 — linking the feature issue is not a rare case, so the table contradicts the one-slice edge case. (lens: design)
  evidence: `Linking the feature issue | `slice.py link` prints anything other than `none` or `issue`` (specs/lean-build-skill.md:49) against `A build with one slice. It reads `SKILL.md` and no reference file.` (specs/lean-build-skill.md:113). `slice.py link` on this spec's own plan prints `link: unlinked plan.specs-lean-build-skill-md`; a feature row is what `/slice` writes unless an issue is given (.agents/skills/slice/references/plan-block.md:16-19).
  failure: the first session of nearly every build reads the linking reference, so line 113 is false; keeping the upsert in `SKILL.md` instead breaks AC3. The condition also sends `linked` and `legacy` builds to a file where `issue`, `linked`, `legacy` and `none` mean "nothing to do" (.agents/skills/build/SKILL.md:133).

12. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: human] specs/lean-build-skill.md:90 — a revert verdict makes AC3 to AC5 false, and slice 5 cannot perform the revert. (lens: design)
  evidence: `Otherwise the rewrite slices are reverted` (specs/lean-build-skill.md:90) and `a keep or revert verdict that the branch matches` (specs/lean-build-skill.md:141) against AC3 to AC5 (lines 138-140) and slice 5's Surface `tasks/eval-results/lean-build/**` (specs/lean-build-skill.md:165).
  failure: on "revert" the builder must edit about fifteen files outside slice 5's Surface, then spec validation marks AC3 to AC5 missing and loops back to rebuild them. "The rewrite slices" is never numbered (3 and 4, presumably), and the repository's precedent left the call to the user and did the revert by hand (tasks/solutions/process/a-pre-registered-keep-or-revert-rule-settles-a-costly-feature.md).

13. [MUST-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/lean-build-skill.md:91 — the worktree default is inside the arm the spec says excludes it. (lens: design)
  evidence: `compares master with the rewritten skill` (specs/lean-build-skill.md:85) against `The worktree default is not part of the comparison` (specs/lean-build-skill.md:91). Slice 2 lands on the same branch; master's arm follows `Otherwise stay in the clone` (.agents/skills/build/SKILL.md:47). The runbook grades `git diff base..HEAD` in `$RUN` (tests/fixtures/build-eval/README.md:120-124) and the script puts a worktree at `$MAIN/../$REPO-$slug` (bootstrap-worktree.sh:32), beside the transcripts the candidate must not find (README.md:104-109).
  failure: the rewritten arm builds in a sibling worktree that is never merged, so grading `$RUN` finds no commits and scores zero AC coverage, or the arm carries worktree setup cost into its median; the rule then says revert for a reason the spec declares out of scope.

14. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/lean-build-skill.md:65 — "Rules with reasons" and the common-run contract have no acceptance criterion. (lens: design)
  evidence: `tests are not deleted or weakened to pass, and tracker writes go through `/task-registry`` (specs/lean-build-skill.md:68-69); AC4 pins only `the run-ledger record and the `[x]` header check` (specs/lean-build-skill.md:139); slice 4 delivers "states outcomes and reasons" with ACs 4 and 5 only (line 164).
  failure: a rewrite that drops the no-weakened-tests rule or the tracker rule, or states steps without reasons, passes all six criteria; the six report contents (lines 73-75) are likewise unpinned beyond "it lists the report's contents".

## Not verified
- Git state: this checkout is not a git repository, so I could not check whether the spec and plan are committed (finding 10) or run `slice.py check`.
- No test file was run. I read the build-skill assertions in six tests outside the spec's paths, not the 87 references in `tests/test-doc-conventions.sh`.
- The two predecessor specs (`slice-close-checks`, `standards-single-home`) will change `build/SKILL.md` before this builds. The word counts 5,040 and 9,301 match today's tree; line numbers and `tests/test-tdd-retirement.sh:51`'s pin may differ by then.
- How a `claude -p` candidate would classify a staged run directory under the new worktree rule (finding 13) is inferred from the script and runbook, not observed.
- `slice.py validate --spec specs/lean-build-skill.md` exits 0 and `ready` prints slices 1 and 2, matching the build prompt; I did not check the Sizing line against `sizing.md` beyond that.
- No memory entries were used.
~~~
