# Review record: specs/slice-close-checks.md
> Run: 1 · general-purpose · dispatch a2c2917e94560f05b · spec f1ae76a84745

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | readiness | MUST-FIX | 100 | manual | human | applied | — |
| 2 | readiness | SHOULD-FIX | 75 | manual | human | applied | — |
| 3 | readiness | SHOULD-FIX | 100 | manual | agent | applied | — |
| 4 | readiness | SHOULD-FIX | 100 | gated_auto | agent | applied | — |
| 5 | readiness | SHOULD-FIX | 75 | manual | agent | applied | — |
| 6 | readiness | SHOULD-FIX | 100 | manual | agent | applied | — |
| 7 | readiness | SHOULD-FIX | 75 | manual | human | applied | — |
| 8 | readiness | SHOULD-FIX | 75 | manual | agent | applied | — |
| 9 | design | MUST-FIX | 100 | gated_auto | agent | applied | — |
| 10 | design | SHOULD-FIX | 75 | manual | human | applied | — |
| 11 | zoom-out | SHOULD-FIX | 75 | manual | human | applied | — |
| 12 | zoom-out | SHOULD-FIX | 100 | manual | agent | applied | — |
| 13 | comprehension | NITPICK | 100 | gated_auto | agent | applied | — |

## Report

~~~
review-nonce: 9270f2eb743338fb4f60bcf712d8c3bc
What this proposes: A slice in `/build` closes on evidence instead of on the order of work: every acceptance criterion of the slice has a passing test, and the project's optional `Lint:` and `Typecheck:` commands, declared below the `AGENTS.md` end marker, exit 0. `/quality-gate` runs the same declared checks with the affected tests after it applies its fixes, and no skill discovers or guesses a linter, so "if configured" leaves `/build`. Test-first stops being universal: `/slice` marks the criteria that need it in a new `Test first` column of § Build Order, only those run through `/tdd`, and `/tdd` loses its all-production-code rule and its delete-the-code instruction. `/debug` keeps its failing test first, and `slice.py` gains no rule for the new column.
How the existing system works, per this spec: The spec describes today's behaviour mostly by what it removes. A project declares `Full suite:` and `Affected tests:` below the `AGENTS.md` end marker, and a slice closes on the affected-test run. `/build` and the delegated-slice brief send every criterion through `/tdd` (failing test, then code, then refactor), `/tdd` states a rule for all production code and tells the builder to delete code written before its test, and `/build` runs a linter or type checker "if configured". § Build Order has no `Test first` column, legacy plan blocks carry `TDD:` rows, and this repository has no linter in CI.
comprehension: 1 finding
zoom-out: 2 findings
readiness: 8 findings
design: 2 findings

1. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: human] specs/slice-close-checks.md:117 — AC3 does not say which `/quality-gate` phase runs the declared checks, or how a failing check reaches the receipt. (lens: readiness)
  evidence: "AC3: `/quality-gate` runs the declared checks together with the affected tests after applying fixes" and "`.agents/skills/quality-gate/SKILL.md` — the post-fix verification run" (spec:130). The gate has two such runs: Phase 2 "Apply each finding the **Apply Gate** clears, then run the affected tests; revert any fix that breaks them" (quality-gate/SKILL.md:199-200) and Phase 4 "A failure here is a red `tests` record that the receipt turns into STOP — never a silent fix" (SKILL.md:248-249). The receipt holds one record, `{"command": "<command>", "exit": <status>, "tree": "<tree>"}` (SKILL.md:245), and `receipt.py:360` derives STOP only from `outcome["tests"]["exit"] != 0`. `receipt.py` is in no Surface.
  failure: the builder picks a phase. In Phase 4 a failing lint has no field in the receipt, so the gate can write `GO` on a tree with lint errors and `/wrap-up-session` reuses it. In Phase 2 the checks never run on the final reviewed tree.

2. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/slice-close-checks.md:40 — The spec does not place the declared checks in the Slice Close sequence, say who runs them for a parallel batch, or say what the handover records. (lens: readiness)
  evidence: "`/build` runs every declared check when a slice's edits are done and closes the slice only when each exits 0. A failing check goes through the same fix loop as a failing test" (spec:40-43). Slice Close today is "run `slice_outcome.py` …; write the handover; on exit 0 only, mark the header `[x]`" (build/SKILL.md:354-356). The `> Outcome:` line comes only from the affected-test exit (SKILL.md:337), and decision 6 keeps the checks out of that command. The fix loop for a delegated slice is the `debug` work type: "Reproduce it with a regression test that fails on the reported symptom before you edit any source" (delegated-slice.md:19-20).
  failure: the builder invents the order and the record. A slice can carry `slice_result=True SUCCEEDED` in its handover while its header stays `[ ]` with no line saying a check failed. A lint failure sent to a `debug` dispatch is told to write a failing regression test for it first.

3. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/slice-close-checks.md:128 — The only "if configured" in `/build` is a Phase 2 step, and the spec does not say whether that step is deleted or becomes a third run of the declared checks. (lens: readiness)
  evidence: "`.agents/skills/build/SKILL.md` — Slice Close, Phase 2 and the per-slice rule" (spec:128), and AC2 "`/build` no longer contains \"if configured\"". The repository line is "2. Run linter / type checker if configured" (build/SKILL.md:409, Phase 2 — Affected-Test Validation). Decision 5 names only "At Slice Close in `/build`, and with the affected tests in `/quality-gate`".
  failure: one builder deletes step 2, another rewrites it to "run the declared checks". Both pass AC2's grep. The second adds a run that decision 5 does not list.

4. [SHOULD-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/slice-close-checks.md:145 — Slice 3 changes `/tdd`'s frontmatter description, but the README skills-table row rendered from it is outside the slice's Surface and Verify. (lens: readiness)
  evidence: AC6 "its description names when it is called", with slice 3 Surface "`.agents/skills/build/SKILL.md`, `.agents/skills/build/references/delegated-slice.md`, `.agents/skills/tdd/SKILL.md`, …" (no `README.md`). `tests/test-skills-table.sh:2-5`: "the README skills table is generated from the skill frontmatter by scripts/render-skills-table.py, and `--check` is the drift test". README.md:433 carries "Called by /build for each slice and by /debug for its fix step". `slice/references/sizing.md` counts "its `SKILL.md` and the `README.md` skills-table row rendered from its frontmatter" as one system.
  failure: the builder edits the description and closes slice 3 with a stale README row. `tests/test-skills-table.sh` then fails in the full suite at wrap-up, or the builder regenerates README.md outside its Surface. The same applies to slice 1 if it touches the `/build` or `/quality-gate` description.

5. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/slice-close-checks.md:125 — The managed block has 156 bytes of budget left, and the spec adds text to it without naming what to cut. (lens: readiness)
  evidence: "`AGENTS.md` — the managed block: the declared-check lines and workflow step 4" (spec:125) and AC1. `tests/test-instruction-budget.sh:75`: `assert_true "Budget: AGENTS.md is at most 16 KiB" -- test "$file_bytes" -le 16384`. `wc -c AGENTS.md` prints 16228. Slice 1's Verify runs only `tests/test-slice-close-checks.sh` and `tests/test-doc-conventions.sh`.
  failure: documenting two optional lines and what runs them is likely to pass 16384 bytes. The builder then finds a red budget test at Slice Close and chooses which managed-block text to delete, a choice the spec does not make.

6. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/slice-close-checks.md:115 — AC1 asks `project-template/AGENTS.md` to document lines "below the end marker", but that file has no end marker and no declared-command lines. (lens: readiness)
  evidence: "AC1: The `AGENTS.md` managed block and `project-template/AGENTS.md` document `Lint: <command>` and `Typecheck: <command>` as optional lines below the end marker" and "`project-template/AGENTS.md` — the Test Commands section a new project fills in" (spec:127). The template's section is a bash fence, "# Fill in the project's actual test commands: / # npm test / pytest / make test / etc." (project-template/AGENTS.md:26-29), with no `Full suite:` or `Affected tests:`. `tests/test-instruction-budget.sh:170-171` asserts the template "ships no managed block". The template says `/sync` "appends the shared workflow rules as a marker-delimited block below this text" (project-template/AGENTS.md:4-5).
  failure: the builder invents the form (commented placeholders, prose, or real lines). Lines a new project fills in inside that section end up above the block `/sync` appends, not below the end marker where `/build` will be told to read them.

7. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/slice-close-checks.md:120 — AC6 removes the delete instruction from `/tdd` but does not say what the Red flags section and the "failed first" return contract become. (lens: readiness)
  evidence: "AC6: `/tdd` has no rule covering all production code and no instruction to delete code written before its test; it keeps the loop and Prove-It". `/tdd` also carries "## Red flags — stop and start over with a failing test … Code written before test … Tests added later … All of these mean: delete the code, start over with a failing test." (tdd/SKILL.md:58-65). `tests/test-tdd-retirement.sh:27-28` pins `"Test written after implementation"` as "Home: /tdd carries the red-flags list", and the build prompt says a test "is rewritten to pin the new behaviour, never loosened" (spec:163).
  failure: the builder decides whether the red-flags list survives and what its remedy is. Deleting it fails the retirement test, which may not be loosened. Keeping it leaves a list with no stated action.

8. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/slice-close-checks.md:126 — "The workflow summary that repeats step 4" does not name the README lines to change, and other statements of the universal rule sit outside every Surface. (lens: readiness)
  evidence: "`README.md` — the workflow summary that repeats step 4" (spec:126). README.md:323 says "/build ──► pre-flight files the slices → ready set → TDD (sub-agents for parallel slices)" and README.md:453 quotes the rule AC6 deletes: `- TDD: "No production code without a failing test first"`. Outside `implementation_paths`: "`/build` — TDD against the acceptance criteria — **non-skippable**" (task-registry/lanes/improve.md:14, and lanes/build.md:13).
  failure: the builder guesses which README lines AC7 covers. A lane run still reads "TDD against the acceptance criteria — non-skippable" after decision 1 made the order the builder's choice.

9. [MUST-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/slice-close-checks.md:133 — Implementation Paths put AC4's assertions in a file slice 2 may not edit. (lens: design)
  evidence: "`tests/test-slice-close-checks.sh` — the new assertions for AC1 to AC7" (spec:133) against slice 2, which owns AC4: Surface "`.agents/skills/slice/SKILL.md`, `tests/test-slice.sh`, `tests/fixtures/slice/**`", Verify "`bash tests/test-slice.sh`" (spec:144). The build prompt's ready set is "1, 2" (spec:152), and slice 1 creates `tests/test-slice-close-checks.sh`.
  failure: a builder following line 133 writes AC4's assertions outside slice 2's Surface, in a file slice 1 is creating in a parallel worktree, and the two collide at merge. A builder following line 144 contradicts line 133.

10. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/slice-close-checks.md:56 — The affected-test run proves that the tests that exist pass, not that every criterion has one, and no criterion names the check that does. (lens: design)
  evidence: "Every acceptance criterion of a slice has a test that passes when the slice closes. The affected-test run at Slice Close is the proof." (spec:55-56), and AC5 "require a passing test for every acceptance criterion at slice close". Today `/tdd` supplies the per-criterion guarantee: it "**Returns** when every criterion has a test that failed first and now passes" (tdd/SKILL.md:15-16). Slice Close's verification is only "the exit status of the script's own run" (build/SKILL.md:321-322).
  failure: with `/tdd` gone for unmarked criteria, a slice with an untested criterion and a green affected run closes exactly like a fully tested one. The builder does not know whether Step 2's inline check or the implementer's report must name a test for each criterion.

11. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/slice-close-checks.md:47 — The repository already declares and discovers lint and type-check commands in the pre-push hook, and the spec adds a second home without relating the two. (lens: zoom-out)
  evidence: "A project that declares neither line gets no static check. No skill searches for a linter or guesses a command" (spec:47-48). `.agents/git-hooks/pre-push:163-168`: `"config": { "prepush": ["type-check", "lint", "test:fast"] }` and "Undeclared, the defaults apply: `type-check` (else `typecheck`) then `lint`". `/wrap-up-session` § Full suite says "For `full`, run lint/typecheck, unit, integration and e2e through … `<full-suite command>`" (wrap-up-session/SKILL.md:174), and the managed block still requires "No linting or type errors" (AGENTS.md:61).
  failure: a Node project declares the same commands in `package.json` and in `AGENTS.md`, and they can drift: a check passes at slice close and blocks at push, or the reverse. The spec's claim that an undeclared project gets no static check is false for any project with a `lint` script.

12. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/slice-close-checks.md:88 — The spec treats protection of the linter configuration as opt-in, but gate integrity already protects most of it by default. (lens: zoom-out)
  evidence: "it never edits the linter configuration to pass. A project that wants that enforced lists the configuration under `Protected paths:`" (spec:88-89). `quality-gate/scripts/gate-integrity.py:58-63`: `DEFAULT_PROTECTED = (… ".eslintrc*", "eslint.config.*", ".prettierrc*", "pyproject.toml", "setup.cfg", … "ruff.toml", ".ruff.toml", "mypy.ini", …)`. Slice Close stops on it: "Exit 1 (`GATE_TAMPERED`) stops the slice" (build/SKILL.md:328).
  failure: a builder copies the opt-in sentence into `/build`, and projects add redundant `Protected paths:` entries. The real gap goes unstated: `tsconfig.json` is not in the default list.

13. [NITPICK | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/slice-close-checks.md:88 — "The blocked exit" is a project term the spec uses without defining or linking it, and `tasks/concepts.md` has no entry for it. (lens: comprehension)
  evidence: "The builder fixes it or uses the blocked exit" (spec:87-88). `tasks/concepts.md` defines neither "blocked exit" nor "Prove-It" (spec:66). The definition is in `.agents/skills/build/references/harness-dispatch.md:6` § *Blocked exit*.
  failure: a fresh reader cannot tell that the alternative to fixing an out-of-slice lint failure is a `[BLOCKED] <reason> | tried: … | needs: …` line that leaves the header `[ ]`, so the edge case reads as "fix it or give up".

## Not verified

- I ran no test and no script. The exit-0 claim for `slice.py validate` and `ready` on a table with an extra column rests on reading `slice.py:197-212`, which looks columns up by header name, and `plan_sections.py:216-225`, which does the same.
- I did not check whether `tests/affected.sh` would select `tests/test-skills-table.sh` or `tests/test-instruction-budget.sh` for slices 1 and 3, so findings 4 and 5 may surface at Slice Close or only at the wrap-up full suite.
- I did not read `sync-managed-block.py` end to end. Finding 6's claim that template content ends up above the block rests on the template's own header text.
- I read only the frontmatter of `specs/standards-single-home.md` and `specs/lean-build-skill.md`. Their paths include `/yolo` and `/auto-push` but not the lane files, so the lane wording in finding 8 may or may not be picked up later.
- I did not check whether `mods/session-viz/hooks/plan.tsx` parses the § Build Order table and would tolerate a `Test first` column.
- Finding 5's overflow is an estimate: headroom is 156 bytes today, and the builder's wording decides whether it is exceeded.
~~~
