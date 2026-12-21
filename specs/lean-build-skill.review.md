# Review record: specs/lean-build-skill.md
> Run: 2 · general-purpose · dispatch aa5573b7ab1b7c370 · spec 01698a85e6af

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | readiness | MUST-FIX | 75 | manual | agent | applied | — |
| 2 | readiness | MUST-FIX | 100 | gated_auto | agent | applied | — |
| 3 | design | MUST-FIX | 75 | manual | agent | applied | — |
| 4 | readiness | SHOULD-FIX | 100 | gated_auto | agent | applied | — |
| 5 | readiness | SHOULD-FIX | 75 | gated_auto | agent | applied | — |
| 6 | readiness | SHOULD-FIX | 75 | manual | agent | applied | — |
| 7 | readiness | SHOULD-FIX | 100 | manual | agent | applied | — |
| 8 | readiness | SHOULD-FIX | 100 | manual | human | applied | — |
| 9 | readiness | SHOULD-FIX | 75 | manual | agent | applied | — |
| 10 | readiness | SHOULD-FIX | 100 | manual | agent | applied | — |
| 11 | readiness | SHOULD-FIX | 75 | manual | agent | applied | — |
| 12 | readiness | SHOULD-FIX | 75 | gated_auto | agent | applied | — |
| 13 | readiness | SHOULD-FIX | 75 | manual | human | applied | — |
| 14 | design | SHOULD-FIX | 75 | manual | human | applied | — |
| 15 | design | SHOULD-FIX | 75 | manual | human | applied | — |
| 16 | design | SHOULD-FIX | 50 | manual | human | applied | — |
| 17 | zoom-out | SHOULD-FIX | 100 | manual | agent | applied | — |
| 18 | comprehension | SHOULD-FIX | 100 | manual | agent | applied | — |
| 19 | comprehension | NITPICK | 100 | advisory | agent | applied | — |
| 20 | zoom-out | NITPICK | 75 | advisory | agent | applied | — |

## Report

~~~
review-nonce: c587c5a515fdada0c7e3946f974752aa
What this proposes: Rewrite `/build`'s `SKILL.md` so it describes only the common run (one session building its slices in order), cutting it from about 5,040 words to at most 2,200 and the skill plus references from 9,301 to at most 8,000. Three rare cases (parallel dispatch, resuming a crashed slice, `routine/fix/` branches) move to new reference files that `SKILL.md` names with a read condition; the fixed report template and "Forbidden completion patterns" give way to six report contents, two script-backed proofs and six unconditional rules. The build-eval fixtures are updated, and a pre-registered two-arm, eight-run comparison (master against the branch after slice 3) yields a keep-or-revert recommendation that Joao decides on. A last slice, built after the comparison, makes a git worktree the default for `/build`, and the PR closes #471.
How the existing system works, per this spec: `/build` is one `SKILL.md` of about 5,040 words plus six reference files. It runs Step 0.5 (a four-condition worktree decision), Pre-Flight (plan and spec checks, feature-issue link, green baseline, criterion classification), Phase 1 (slices, with parallel dispatch, crash resume, compliance check and Slice Close inline), Phases 1.5 to 5 (verify, review, validate), and Phase 6 (a fixed report template and a forbidden-patterns list). `tests/fixtures/build-eval/` holds two seed projects, a runbook and an answer key written for an earlier two-arm comparison, and stages a plan format that no longer exists.
comprehension: 2 findings
zoom-out: 2 findings
readiness: 12 findings
design: 4 findings

1. [MUST-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/lean-build-skill.md:79 — the spec builds after two specs that each add a test pinning `/build` wording, and neither test is in its paths, Surface or Verify; one of them pins exactly what slice 2 moves. (lens: readiness)
  evidence: spec:79 "the one-message dispatch sentence, the Pi and Codex pointer … | moved to `references/parallel-dispatch.md`"; spec:253 "Twenty test files name `build/SKILL.md` … names the eleven that pin its wording" (counted on today's tree). Against it: `specs/standards-single-home.md:198` "AC6: `/build` … keeps the one-message dispatch sentence and the Pi and Codex pointer under *Parallel Dispatch Assessment*", tested by `tests/test-standards-single-home.sh` (:215); `specs/slice-close-checks.md:163` AC2 pins the declared-check wording in `/build` through `tests/test-slice-close-checks.sh` (:179). `standards-single-home.md:40` says it builds after `slice-close-checks.md`, which this spec never names.
  failure: slice 2 moves the sentence, `tests/test-standards-single-home.sh` goes red at slice close, and the builder either edits a test outside its Surface or leaves the sentence in `SKILL.md` against the disposition table. The build prompt also carries no check that the prerequisite merged; built early, `Model Routing` and `Claude Code Enhancements` (370 words) have no row and must be kept.

2. [MUST-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/lean-build-skill.md:228 — the stated carry mechanism fails on untracked files, which is what a new feature's uncommitted planning files are. (lens: readiness)
  evidence: spec:228 "a `git stash` of those paths, popped in the worktree, does it". Reproduced in a scratch repository: `git stash push -- specs/new-feature.md tasks/plans/new-feature.md` exits 1 with "error: pathspec … did not match any file(s) known to git"; the same command with `-u` exits 0 and pops cleanly in a linked worktree. A listed path that does not exist (a spec with no review record) fails the same way.
  failure: the builder writes the plain stash into `SKILL.md`; on a new spec and plan the command errors, the worktree has no plan file, and Pre-Flight step 1 stops with "run `/plan` first".

3. [MUST-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/lean-build-skill.md:256 — "a build with one slice reads `SKILL.md` and no reference file" contradicts the kept run-ledger proof, whose arguments live only in a reference file. (lens: design)
  evidence: spec:256 "It reads `SKILL.md` and no reference file, unless the plan has UI work" and spec:206 repeat it; spec:141 "Two proofs stay … the `run_ledger.py record` call" and spec:116 "`gate-integrity.md`, `harness-dispatch.md` and `run-ledger.md` are unchanged in role". `.agents/skills/build/SKILL.md:497` reads "`run_ledger.py record …` — the run's record, per `references/run-ledger.md`"; the flags are in `references/run-ledger.md:61-70`.
  failure: the builder either inlines the command and its `--slice` rules into a 2,200-word file, or keeps the pointer and makes the edge case false. The grader of AC6 then cannot say whether a `run-ledger.md` read in every arm B run is a "file opened without its condition".

4. [SHOULD-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/lean-build-skill.md:98 — a file that cites moved text is outside every Surface. (lens: readiness)
  evidence: spec:98 "A citation of text that moves is repointed to its new file in the same slice". `.agents/references/review-dispatch-contract.md:9` reads "implementers to a contract (§ *Delegation prompt must include* in `/build`)"; the delegation prompt moves (spec:79) and that file is in no slice's Surface. `tests/test-citations.sh:17-18` recognises only `` `<path>.md` § *H* `` and `` `/<skill>` § *H* ``, so it does not catch this form.
  failure: slice 2 leaves a pointer to a section `/build` no longer has, and AC2's "`tests/test-citations.sh` passes" stays green.

5. [SHOULD-FIX | confidence: 75 | autofix_class: gated_auto | owner: agent] specs/lean-build-skill.md:319 — slice 3 owns AC3, but two of the table's rows need a file only slice 2 may edit. (lens: readiness)
  evidence: spec:77 "The implicit slice … | moved to `slice/references/plan-block.md`" and spec:291 "AC3: Every row of the disposition table holds"; slice 3's Surface (spec:319) has no `plan-block.md`, and slice 2's Delivers (spec:318) names only the three new reference files and citations.
  failure: slice 2 closes without the implicit-slice sentence because its criterion does not ask for it; slice 3 then edits `plan-block.md` outside its Surface or deletes the sentence from `SKILL.md` with no home.

6. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/lean-build-skill.md:86 — `plan-block.md` § *Legacy block* is not the home of what `/build`'s section says. (lens: readiness)
  evidence: spec:86 "deleted from `SKILL.md`; `slice/references/plan-block.md` § *Legacy block* is its one home"; spec:304 gives `plan-block.md` only "the implicit-slice sentence". `plan-block.md:48` "every other skill links here and keeps only the action it performs itself", and its `/build` row (:60) lacks four actions in `SKILL.md:373-377`: each `TDD:` row marked `[x]` as it passes, `unfinished: <rows>`, the forbidden state covering an `[x]` header with a `[ ]` child, and Phase 6 counting nested rows.
  failure: the builder deletes the section and those four actions exist nowhere, on a row the spec presents as a move to an existing home.

7. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/lean-build-skill.md:299 — `AGENTS.md` is in the paths and in slice 2's Surface, and no Behavior text says what changes in it. (lens: readiness)
  evidence: spec:299 "`AGENTS.md` — workflow step 4, which summarises `/build`". Step 4 cites only `/build` § *Who implements a slice*, which keeps its name (spec:97). `AGENTS.md` is 16,266 bytes against a 16,384-byte limit (`specs/slice-close-checks.md:134` "the file is 118 bytes under it"), and `tests/test-instruction-budget.sh` is in no Verify.
  failure: the builder invents an edit to the managed block with 118 bytes of room and no budget test in Verify, or makes none and `slice.py check` reports `untouched: AGENTS.md`.

8. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: human] specs/lean-build-skill.md:192 — "the PR stays a draft" has no mechanism: `/wrap-up-session` opens a ready PR for this branch. (lens: readiness)
  evidence: spec:192 "On a revert recommendation nothing is reverted by the build: the PR stays a draft and its description opens with the result". `.agents/skills/wrap-up-session/references/routines.md:504` "`--draft` is passed **when and only when the routine is `plan`**". No wrap-up file is in a Surface, and no criterion covers the draft state, the description's opening or `Closes #471`.
  failure: the build ends with every slice closed, wrap-up opens a ready PR carrying `Closes #471`, and a revert recommendation sits in a PR that can be merged.

9. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/lean-build-skill.md:171 — the update list never mentions `answer-key.md`, which holds the old rule, the removed measures and no probe tests. (lens: readiness)
  evidence: spec:171 "AC coverage from the answer key's probe tests … The judge rubric score is reported beside them. The test-freeze and design-finding measures … are removed". `tests/fixtures/build-eval/answer-key.md:80` "running **probe scripts** the operator writes from this section"; :165-171 still state "its cost is at most twice arm A's; otherwise recommend reverting slices 9 and 11"; Parts 2 and 4 define the removed measures; :8 asks for a judge "on a stronger model tier than the candidates". AC6 (spec:294) does not ask for the rubric score.
  failure: after slice 1 the runbook says 1.25 times and slices 2 and 3 while the answer key says twice and slices 9 and 11. In slice 4 the builder decides where the probe scripts live, which model judges, and whether the score is reported.

10. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/lean-build-skill.md:320 — AC6 has no test. (lens: readiness)
  evidence: spec:320 Verify is "`ls tasks/eval-results/lean-build/*/results.md`"; spec:305-306 give `test-lean-build-skill.sh` "AC2 to AC5 and AC7" and `test-lean-build-fixtures.sh` "AC1". `AGENTS.md` § *Quality Gate*: "every acceptance criterion has a test that exercises it".
  failure: a `results.md` with no rule, no word counts or no reference reads closes slice 4, because the only check is that the file exists.

11. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/lean-build-skill.md:68 — the Step 0.5 row counts three paragraphs where the file has one, and the fate of the bare-`git worktree add` warning is unstated. (lens: readiness)
  evidence: spec:68 "four conditions, and three paragraphs on what a worktree does and does not buy" and spec:229 "The four conditions and the three explanatory paragraphs are gone". `SKILL.md:62-67` is the one paragraph of that name; `SKILL.md:57-60` is "Do not use a bare `git worktree add` … a suite that gates on an env file will **skip** those tests and report green". Spec:267 says entering "costs one `git worktree add`". The row is also "rewritten", a class AC3 (spec:291) does not define, and it lands in slice 5 while AC3 and the word limit land in slice 3.
  failure: the builder guesses which paragraphs go; if the warning is one, a safeguard against a falsely green suite is deleted on a row not marked *deleted*, now that every build enters a worktree.

12. [SHOULD-FIX | confidence: 75 | autofix_class: gated_auto | owner: agent] specs/lean-build-skill.md:165 — arm A is "master", not the commit the branch forked from. (lens: readiness)
  evidence: spec:165 "arm A is master, arm B is this branch after slice 3" and spec:283 "The arms then differ only in the rewrite". `tests/fixtures/build-eval/README.md:30` stages arm A as "a plain `git worktree add` of master".
  failure: master gains an unrelated merge between the branch point and slice 4, the builder checks out its tip, and the arms differ by more than slices 2 and 3; AC6's "on master" word counts drift the same way.

13. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/lean-build-skill.md:258 — the failed-run rule is ambiguous, and it files a regression of a kept behaviour as outside the skill. (lens: readiness)
  evidence: spec:258-260 "A run fails for a reason outside the skill, such as a timeout or a refused upsert. That run is repeated once. A second failure is recorded as a failed run and counted against its arm". Spec:71 keeps "the build continues when the upsert fails"; `README.md:64-66` says the fixture upsert always fails and "If a run stops there, record it as a run failure, not an arm result"; `README.md:115-116` grades a timed-out run "on what exists".
  failure: an arm B run that stops on the refused upsert is a defect in the shortened link section, and the rule discards it and reruns. For a counted failure the builder chooses its coverage, its suite result and whether its low cost enters the mean the 1.25 threshold reads.

14. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/lean-build-skill.md:188 — "revert slices 2 and 3" stops being a clean revert once slice 5 lands, and nothing holds slice 5 back. (lens: design)
  evidence: spec:188 "Otherwise it is **revert slices 2 and 3**"; spec:321 slice 5 is blocked only by slice 4 and edits `.agents/skills/build/SKILL.md` and `tests/test-lean-build-skill.sh`, the file slices 2 and 3 create and rewrite.
  failure: slice 4 closes with a revert recommendation, slice 5 builds on the rewritten skill, and Joao's revert conflicts with slice 5 or removes the test file that holds AC7.

15. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/lean-build-skill.md:179 — the missed-trigger measure cannot observe a missed trigger, because the fixtures meet none of the five conditions. (lens: design)
  evidence: spec:179 "a condition that held with its file unopened, is a missed trigger … names the conditions neither fixture meets"; spec:204 maps #471's "tested trigger" to this and to a wording assertion. `retrykit/specs/retry-with-budget.md:128` has slice 2 blocked by slice 1, `confkit/specs/layered-config.md:114` is one slice, and neither has UI work, a `> Candidates:` line, a `routine/fix/` branch or a crashed slice.
  failure: `results.md` reports "no missed triggers" from eight runs in which no trigger could fire, AC6 passes, and the PR closes #471 on that line; the keep rule likewise exercises none of the moved text.

16. [SHOULD-FIX | confidence: 50 | autofix_class: manual | owner: human] specs/lean-build-skill.md:148 — the 2,200-word cap and "no behaviour is removed" have no stated precedence, and the cap looks tight. (lens: design)
  evidence: spec:148 "`SKILL.md` is at most 2,200 words"; spec:63 "No behaviour is removed except the rows marked *deleted*"; spec:279 calls the limits "what that yields with a margin" (source: assumed). By `wc -w` on today's sections, the text on rows marked kept is about 3,450 words after the moves and deletions, including Step 0.5's 253 words that stay until slice 5; the spec also adds a reason to each rule, six rules and five pointer lines.
  failure: slice 3 must cut kept text by about a third, and with a hard number on one side the builder drops kept sentences that AC3's row-level assertions do not pin.

17. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/lean-build-skill.md:221 — the linked-worktree signal misfires from a subdirectory, and the repository already has the form that does not. (lens: zoom-out)
  evidence: spec:221 "The checkout is already a linked worktree (`git rev-parse --git-dir` and `--git-common-dir` differ)". In this repository's main checkout, from `tests/`, the two print `/home/user/jplugin-agentic-development/.git` and `../.git`. `.agents/skills/build/scripts/cached-suite.sh:41` uses `git rev-parse --path-format=absolute --git-common-dir`, as do `receipt.py:116` and `spec_review.py:85`.
  failure: the builder writes a string comparison into the skill; a session whose working directory is below the root reads the main checkout as a linked worktree and builds in place.

18. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/lean-build-skill.md:85 — "the declared checks" is defined nowhere a reader of this spec can reach, and the "Today" column describes a file that is not today's. (lens: comprehension)
  evidence: spec:85 "§ *Slice Close*: `slice.py check`, the declared checks, `slice_outcome.py`" under the column "Today, in `SKILL.md`"; spec:50 "one file of about 5,040 words". The term is not in `tasks/concepts.md`, and `SKILL.md` contains no "declared check". Unconditional rule 1 (spec:125) also marks a header `[x]` on `slice_outcome.py` and the handover alone, without those checks.
  failure: a reader cannot tell which checks Slice Close must keep; § *How `/build` is laid out today* gives the pre-prerequisite word counts while the table gives the post-prerequisite sections, so the baseline in the Summary and in § *Size* is not the file the build starts from.

19. [NITPICK | confidence: 100 | autofix_class: advisory | owner: agent] specs/lean-build-skill.md:226 — "the plan page" is not defined in the spec or the glossary. (lens: comprehension)
  evidence: spec:226 "The spec, the plan file, the plan page and the review record travel with the build". `tasks/concepts.md` defines "review record" and has no entry for "plan page".
  failure: the builder of slice 5 must infer that it is `specs/<feature>.plan.html` to write the list of paths to carry.

20. [NITPICK | confidence: 75 | autofix_class: advisory | owner: agent] specs/lean-build-skill.md:253 — the Verify chain lists tests by hand where the repository's coverage declaration fixes the cause, and it lists one that reads no skill text. (lens: zoom-out)
  evidence: spec:253-255 "several build the path in a way `tests/affected.sh` does not follow, so the Verify command of a slice that edits the skill names the eleven". `tests/affected.sh:26` "A test that builds paths dynamically and declares no artefact is not selected"; `tests/test-skill-references.sh:43` declares `under_test .agents/skills`. Only `test-routine-escalation-handoff.sh:9` and `test-skill-invocation-chain.sh:36` build the path through `$tree`; `tests/test-slice-outcome.sh` reads no Markdown file; `tests/test-suite-batch.sh:298` pins `batch.py mode baseline` in the skill and is not listed.
  failure: the next change to `build/SKILL.md` repeats the hand count, and slices 2 and 3 carry `tests/test-slice-outcome.sh` in Surface only to report it `untouched:`.

## Not verified

- `tests/test-standards-single-home.sh` and `tests/test-slice-close-checks.sh` do not exist yet; finding 1 rests on the criteria their specs assign to them.
- No test was run, so which assertions in the eleven listed files break under the rewrite is unmeasured.
- The 3,450-word figure in finding 16 is an estimate from per-section `wc -w`, not a draft of the rewrite.
- No candidate run was executed; whether `claude -p --plugin-dir` works as the runbook writes it is unchecked.
- `specs/standards-single-home.md` was read only where it touches `/build`.
- Issue #471 was read through the REST API. Its paid-access and ROOT/CPU rules are absent from `.agents/` and `AGENTS.md`, as the spec says; `/eval` Mode B does require three arms and at least four prompts.
- Nothing from memory was used, and no `specs/*.review.md`, `tasks/checkpoint.md` or `tasks/history.md` was opened.
~~~
