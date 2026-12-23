# Review record: specs/debug-owns-bug-fixes.md
> Run: 2 · general-purpose · dispatch a69ced82933aec0ce · spec 6f5d78d1ca30

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 2 | readiness | SHOULD-FIX | 100 | manual | agent | applied | — |
| 3 | design | SHOULD-FIX | 100 | manual | agent | applied | — |
| 4 | readiness | NITPICK | 75 | manual | agent | applied | — |
| 5 | readiness | NITPICK | 100 | gated_auto | agent | applied | — |

## Report

~~~
review-nonce: e980d6ea8183a1bccaabec5ed31aa1e6
What this proposes: `/debug` becomes the only skill that fixes a defect, from reproduction to verified fix, and `/build` only runs an approved spec and plan. The change deletes `/build`'s `routine-branches.md` and its two `routine/fix/` mentions, and moves the practical-obstacle rule (`verification-blocked` with `reproduction-state=reproduced`) into `/debug` § Phase 3. The perf lane's Debug mode hands the fix to `/debug`, with the `/perf` baseline as the reproduction. One rule, "/plan before /build", replaces the two lane-test loops, and lane steps stop describing `/quality-gate`. `/debug` gets a lean rewrite to at most 1,500 words with no Iron Law, Top-3 block, report template, Key Principles or Error Handling.
How the existing system works, per this spec: The `fix` lane already runs `/debug -> /quality-gate -> /wrap-up-session`. Two leftovers of an older `/debug -> /build` chain survive: `/build`'s reference for `routine/fix/` branches, which no lane reaches, and the perf lane's Debug mode, which runs `/build` with no plan file. They survived because two lane tests accept `/debug` as a valid gate before `/build`, and because five lanes copy an outdated description of `/quality-gate`. The quality receipt is already the shared hand-off to the gate. `/wrap-up-session` re-enters the gate when the receipt is missing.
comprehension: none
zoom-out: none
readiness: 4 findings
design: 1 finding

1. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/debug-owns-bug-fixes.md:126 — the slice 3 rule removes the `/tdd` clause from `fix.md`'s gate step, and two tests outside slice 3's Surface and Verify pin that clause (lens: readiness)
  evidence: spec:126-128 "A lane step keeps only what that lane needs from the skill, such as where the gate runs (inside `/build`'s Phase 3) and that the step is non-skippable". The repository line is `.agents/skills/task-registry/lanes/fix.md:14` "`/quality-gate` — structural, anti-pattern, and APOSD passes on the changed files; `/debug` has already run the fix through `/tdd`, so no fix ships without a failing test that now passes — **non-skippable**". `tests/test-slice-close-checks.sh:120` pins `assert_prose_contains .agents/skills/task-registry/lanes/fix.md "so no fix ships without a failing test"`, and `tests/test-routines-contract.sh:209` pins `assert_file_contains "$LANES/fix.md" "/tdd"`. Slice 3's Surface and Verify (spec:248) name neither test.
  failure: The builder applies the rule as written and cuts the step to "`/quality-gate` — **non-skippable**". Slice 3's Verify (`test-lane-catalogue.sh && test-go-lanes.sh`) passes, and two out-of-scope tests go red at the full suite. Otherwise the builder has to guess whether the `/tdd` clause is "what that lane needs". The spec should say whether it stays, and add both tests to slice 3's Surface and Verify if it goes.

2. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/debug-owns-bug-fixes.md:219 — the AC6 grep only matches the arrow form, so the old chain survives in comma-separated chain tables (lens: readiness)
  evidence: spec:219 "`grep -rn --exclude='debug-owns-bug-fixes*' '/debug -> /build\|/debug → /build' .agents specs` prints nothing", and spec:129-130 names only lane-catalogue's "`fix` example". In the repository, `specs/lane-catalogue.md:291` "| `fix` | consumer | … | `/debug`, `/build`, `/quality-gate`, `/wrap-up-session` |" and `specs/lane-catalogue.md:299` "| `perf` | … | `/perf`, `/debug`, `/build`, `/quality-gate`, `/wrap-up-session` |". `specs/go-front-door.md:139` "| `fix` | … | `/debug`, `/build`, `/quality-gate`, `/wrap-up-session` | PR |" sits in a spec that is not in implementation_paths. `specs/workflow-routing.md:134` "fix     = /debug, /build, /wrap-up-session" also slips past the grep.
  failure: The builder fixes lane-catalogue's step-list example and leaves the chain table two hundred lines below it, in the same file, still showing `/build` in the `fix` and `perf` chains. AC6 and AC7 both pass. This is the "duplicated wording that let the leftovers survive" the spec sets out to remove. The spec should list these lines (or say they are historical and stay), and widen the grep to match `/debug`, `/build`.

3. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/debug-owns-bug-fixes.md:104 — the Phase 2 sentence makes the baseline the failing proof with no condition, while line 101 prefers a failing test whenever one can show the slowness (lens: design)
  evidence: spec:101-102 "The red proof is a test that fails at the baseline when one can exhibit the slowness, otherwise the baseline measurement itself". Against it, spec:103-106 "`/debug` § Phase 2 says this in one sentence …: a `/perf` baseline handed in as the reproduction is the failing proof, and the bug document's `**Regression test**:` line names the baseline command". AC5 (spec:218) also pins only "a `/perf` baseline is the failing proof".
  failure: A builder who writes the sentence AC5 pins gives `/debug` permission to skip the regression test for every slow path, even one a test could exhibit. Line 101's preference for a test is then neither in the skill nor checked by any criterion. A builder who follows line 101 instead writes a conditional sentence that AC5's wording does not describe.

4. [NITPICK | confidence: 75 | autofix_class: manual | owner: agent] specs/debug-owns-bug-fixes.md:218 — AC5 requires a `/perf` baseline row in § *Issue intake*, but no section says what the row contains (lens: readiness)
  evidence: spec:218 "`/debug` § *Issue intake* has a row for a `/perf` baseline", and spec:228 mentions only "the `/perf` intake row". In the repository, `.agents/skills/debug/SKILL.md:46-49` scopes the table to "An issue filed by `/sweep` …" with columns "| Issue section | Becomes |". A baseline is not a section of an issue.
  failure: The builder has to invent the row's left cell (baseline file? command plus run count plus expected number?) and its right cell (the Phase 1 reproduction, the Phase 2 red proof, or both). The builder also has to decide whether to change the table's `/sweep`-only intro. The answer depends on a caller outside the spec: whether `/perf debug` hands over a file path or inline numbers.

5. [NITPICK | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/debug-owns-bug-fixes.md:87 — the fixture README update covers its list of reference files but not its sentence about conditions no fixture meets, which also names `routine/fix/` (lens: readiness)
  evidence: spec:87-88 "`tests/fixtures/build-eval/README.md` lists four conditional files". In the repository, `tests/fixtures/build-eval/README.md:154-155` "name the four conditions no fixture meets (a crashed slice to resume, a `routine/fix/` branch, UI work, a `> Candidates:` slice)".
  failure: The builder edits the file list at lines 149-151 and leaves the sentence saying "four conditions" and naming a `routine/fix/` branch. The runbook then still names a condition whose reference file is gone.

## Not verified
- Whether `tests/test-citations.sh` cites `routine-branches.md` anywhere beyond the files grep found. Grep turned up no cite outside the listed tests, specs and the dated eval result, but I did not run the test.
- Whether the lean rewrite can reach 1,500 words while keeping every `/debug` pin listed in `tests/test-doc-conventions.sh:2316-2494`. I did not draft it.
- Whether `specs/workflow-routing.md:134` and `:427` are historical config examples meant to stay as written.
~~~
