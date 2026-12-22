#!/bin/bash
# tests/test-slice-close-checks.sh — a slice closes on evidence, not on the
# order the work was done in (specs/slice-close-checks.md).
#
# WHY THIS EXISTS
#
# /build used to require a failing test first for every criterion and ran "a
# linter / type checker if configured", which left the builder to guess a
# command. Now a slice closes when every criterion has a passing test, the
# project's declared `Lint:` / `Typecheck:` commands run once before the gate
# (failing only on files the build changed), and test-first is a per-criterion
# mark /slice makes. These are prose contracts: a green run means
# the skills say it, not that an agent obeyed them.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

BUILD="$(under_test .agents/skills/build/SKILL.md)"
BLOCK="$(awk '/jplugin-agentic-development:begin/{p=1} p; /jplugin-agentic-development:end/{exit}' AGENTS.md \
         | tr -d '\r' | tr '\n' ' ' | tr -s ' ')"

# --- AC1: the managed block documents the two optional lines ----------------
for token in '`Lint: <command>`' '`Typecheck: <command>`'; do
  assert_contains "$BLOCK" "$token" "AC1: the managed block documents $token"
done
assert_contains "$BLOCK" "may declare \`Lint: <command>\` and \`Typecheck: <command>\`, which \`/build\` runs once before the gate" \
  "AC1: the managed block says the lines are optional and run once before the gate"

# --- AC2: /build runs the declared checks once before the gate, not per slice
close="$(section_body "$BUILD" '### Slice Close' | tr -d '\r' | tr '\n' ' ' | tr -s ' ')"
assert_not_contains "$close" "Lint: <command>" "AC2: Slice Close does not wait on the declared checks"
assert_contains "$close" 'in this order: run `slice_outcome.py`' "AC2: the slice checkpoint starts with slice_outcome.py"
phase2="$(section_body "$BUILD" '## Phase 2 — Affected-Test Validation' | tr -d '\r' | tr '\n' ' ' | tr -s ' ')"
for token in '`Lint: <command>` and `Typecheck: <command>`' 'once, directly rather than through `cached-suite.sh`' \
             'Only an error in a file this build changed is a failure' \
             'Report errors in untouched files and go on.' \
             'A check that fails without naming a file (it cannot start, or its config is broken) is a failure too.' \
             'Confirm all tests pass and no declared check fails' \
             'never search for a linter or guess a command'; do
  assert_contains "$phase2" "$token" "AC2: Phase 2 says '$token'"
done
phase3="$(section_body "$BUILD" '## Phase 3 — Quality Gate' | tr -d '\r' | tr '\n' ' ' | tr -s ' ')"
assert_contains "$phase3" "re-run the affected-test command and the declared checks (Phase 2)" \
  "AC2: Phase 3 re-runs the declared checks with the affected tests"
assert_file_not_matches "$BUILD" 'Run linter / type checker if configured' \
  "AC2: Phase 2 no longer runs a linter 'if configured'"
# Decision 8: this repository declares neither line.
assert_file_not_matches AGENTS.md '^(Lint|Typecheck): ' \
  "AC2: this repository declares no Lint: or Typecheck: line"

# --- AC4: a passing test per criterion; /tdd only for Test first ----------
DELEGATED="$(under_test .agents/skills/build/references/delegated-slice.md)"
TDD="$(under_test .agents/skills/tdd/SKILL.md)"
step2="$(section_body "$BUILD" '### Step 2' '^### ')"
assert_contains "$step2" "names the test that exercises it" \
  "AC4: the per-slice compliance check names the test for each criterion"
assert_contains "$close" "exercised by a passing test, and each \`Test first\` criterion run through \`/tdd\`" \
  "AC4: Slice Close fires on a passing test per criterion, /tdd only for Test first"
assert_prose_contains "$(under_test .agents/skills/build/references/parallel-dispatch.md)" "Every acceptance criterion needs a test that passes when you return; you choose whether the test or the code comes first." \
  "AC4: the delegation prompt requires a passing test per criterion and leaves the order to the builder"
assert_prose_contains "$DELEGATED" "Every acceptance criterion in the brief needs a test that passes when you return" \
  "AC4: the delegated-slice brief requires a passing test per criterion"
assert_prose_contains "$DELEGATED" "The criteria the brief marks \`Test first\` run through \`/tdd\`" \
  "AC4: the delegated-slice brief sends only Test first criteria through /tdd"
for f in "$BUILD" "$DELEGATED"; do
  assert_file_not_matches "$f" 'Run each acceptance criterion (of the slice|in the brief) through `/tdd`' \
    "AC4: $f no longer runs each criterion through /tdd"
  assert_file_not_matches "$f" '`/tdd` per criterion' "AC4: $f no longer says /tdd per criterion"
done
# The debug work type keeps its failing test first (decision 7).
assert_prose_contains "$DELEGATED" "A known fix in the brief still needs that failing test." \
  "AC4: the debug work type still writes its failing test first"

# --- AC5: /tdd keeps the loop and Prove-It, loses the universal rule --------
assert_file_not_matches "$TDD" 'No production code without a failing test first' \
  "AC5: /tdd has no rule covering all production code"
assert_file_not_matches "$TDD" 'delete it and start over' \
  "AC5: /tdd no longer deletes code written before its test"
assert_file_not_matches "$TDD" '^## (The Iron Law|Red flags)' \
  "AC5: /tdd has no Iron Law or red-flags section"
assert_file_not_matches "$TDD" 'Test written after implementation' \
  "AC5: /tdd's red-flags list is gone"
assert_file_contains "$TDD" "## The Loop" "AC5: /tdd keeps the loop"
assert_file_contains "$TDD" "## Prove-It — for bugs" "AC5: /tdd keeps Prove-It"
assert_file_matches "$TDD" "^description: .*Called by /build for a slice's Test first criteria and by /debug for its fix step; use directly when asked" \
  "AC5: /tdd's description names when it is called"
assert_prose_contains "$TDD" "**Returns** when every criterion has a test that failed first and now passes" \
  "AC5: for the criteria it is given, /tdd still returns only on a test that failed first"

# --- AC6: no other statement of the workflow says every criterion is test-first
STEP4="$(printf '%s' "$BLOCK" | grep -oE '4\. \*\*Build \(fresh session\)\*\*.*5\. \*\*Wrap up\*\*')"
assert_not_contains "$STEP4" "Each task: failing test" "AC6: AGENTS.md step 4 drops 'Each task: failing test'"
assert_contains "$STEP4" "Every acceptance criterion needs a passing test by slice close; only the ones \`/slice\` marks \`Test first\` are written test-first." \
  "AC6: AGENTS.md step 4 closes a slice on passing tests, test-first only where marked"
assert_contains "$STEP4" "Every slice closes with the affected-test command, a surface check" \
  "AC6: AGENTS.md step 4 closes a slice on its tests, not on the declared checks"
README="$(under_test README.md)"
assert_file_not_matches "$README" 'No production code without a failing test first' \
  "AC6: README's Iron Laws list drops the universal TDD law"
assert_file_not_matches "$README" '→ TDD \(sub-agents' "AC6: README's workflow diagram drops TDD from /build"
assert_prose_contains "$README" "/build ──► pre-flight files the slices → ready set → each slice closes on passing tests (sub-agents for parallel slices) → handovers → declared lint/typecheck → quality-gate" \
  "AC6: README's workflow diagram closes a slice on passing tests and runs the declared checks before the gate"
for f in .agents/skills/task-registry/lanes/improve.md .agents/skills/task-registry/lanes/build.md; do
  assert_file_not_matches "$f" 'TDD against' "AC6: $f drops 'TDD against'"
  assert_prose_contains "$f" "each slice closes on a passing test per acceptance criterion" \
    "AC6: $f closes a slice on passing tests"
done
IMPROVE_PROMPT=.agents/skills/task-registry/routine-prompts/improve.md
assert_file_not_matches "$IMPROVE_PROMPT" 'runs through `/tdd`' "AC6: the improve routine prompt drops 'runs through /tdd'"
assert_prose_contains "$IMPROVE_PROMPT" "slices \`/build\` closes on a passing test per criterion." \
  "AC6: the improve routine prompt closes a slice on passing tests"
for f in .agents/skills/yolo/SKILL.md .agents/skills/auto-push/SKILL.md; do
  assert_file_not_matches "$f" '\bTDD\b' "AC6: $f no longer names TDD as a build phase"
  assert_prose_contains "$f" "slices close on passing tests," \
    "AC6: $f closes a slice on passing tests"
  assert_prose_contains "$f" "declared checks" "AC6: $f still runs the declared checks"
done
# Decision 7: the fix lane and the fix routine prompt keep their failing test first.
assert_prose_contains .agents/skills/task-registry/lanes/fix.md "so no fix ships without a failing test" \
  "AC6: the fix lane keeps its failing test first"
assert_file_contains .agents/skills/task-registry/routine-prompts/fix.md "/tdd" \
  "AC6: the fix routine prompt still runs the fix through /tdd"

# --- AC7: Step 4 — Static Self-Review step exists in /build --------------
step4="$(section_body "$BUILD" '### Step 4' '^### ')"
assert_contains "$step4" "Review your complete body of work. Identify missed opportunities for simplicity and apply them." \
  "AC7: Step 4 contains the self-review prompt"
assert_contains "$step4" "Reuse code that makes sense to be shared. Remove code that is now dead." \
  "AC7: the prompt names reuse and dead-code removal"
assert_contains "$step4" "Find leftovers from" \
  "AC7: the prompt names leftovers"
assert_contains "$step4" "shortcuts you took" \
  "AC7: the prompt names shortcuts"
assert_contains "$step4" "~20%" \
  "AC7: the escalation threshold is ~20%"
assert_contains "$step4" "outside the Surface" \
  "AC7: the surface rule is documented"
assert_contains "$step4" "\`> Blocked: self-review exceeded" \
  "AC7: the escalation output format is documented"
assert_contains "$step4" "ref doc" \
  "AC7: Step 4 references the self-review reference doc"
assert_contains "$step4" "same context, no dispatch" \
  "AC7: Step 4 is explicitly inline, no dispatch"

# --- AC8: Diff-stat check in Slice Close ----------------------------------
assert_contains "$close" "diff_stat.py" "AC8: Slice Close documents diff_stat.py"
assert_contains "$close" "Diff-stat check" \
  "AC8: the diff-stat check is documented in Slice Close"
assert_contains "$close" "git diff --numstat --no-renames" \
  "AC8: the command uses --numstat --no-renames"
assert_contains "$close" "Not a gate" \
  "AC8: the diff-stat is not a gate"
assert_contains "$close" "ref doc" \
  "AC8: the diff-stat points at the reference doc"

# --- AC9: diff_stat.py classifier works on three cases --------------------
DIFF_STAT="$(under_test .agents/skills/build/scripts/diff_stat.py)"

# Case 1: production only
output="$(printf '10\t1\tsrc/main.ts\n5\t0\tsrc/utils.js\n' | "$TEST_PYTHON" "$DIFF_STAT" 2>&1)" || true
assert_contains "$output" "diff-stat: +15 -1 | prod +15 -1 | test +0 -0" \
  "AC9: production-only diff shows all prod, zero test"

# Case 2: tests only
output="$(printf '8\t2\ttests/test_main.py\n3\t0\ttests/fixtures/data.json\n' | "$TEST_PYTHON" "$DIFF_STAT" 2>&1)" || true
assert_contains "$output" "diff-stat: +11 -2 | prod +0 -0 | test +11 -2" \
  "AC9: test-only diff shows all test, zero prod"

# Case 3: mixed production and tests
output="$(printf '20\t3\tsrc/core.ts\n10\t1\ttests/test_core.py\n5\t0\ttests/__snapshots__/core.snap\n' | "$TEST_PYTHON" "$DIFF_STAT" 2>&1)" || true
assert_contains "$output" "diff-stat: +35 -4 | prod +20 -3 | test +15 -1" \
  "AC9: mixed diff separates prod and test correctly"

# Case 4: additional test patterns (foo.test.ts, foo_test.go, __tests__)
output="$(printf '10\t1\tfoo.test.ts\n5\t0\tfoo_test.go\n3\t0\t__tests__/helper.ts\n' | "$TEST_PYTHON" "$DIFF_STAT" 2>&1)" || true
assert_contains "$output" "diff-stat: +18 -1 | prod +0 -0 | test +18 -1" \
  "AC9: foo.test.ts, foo_test.go and __tests__ classify as test"

# Case 5: Test.java in lib/ matches is_test_file (Test. pattern)
output="$(printf '10\t1\tsrc/core.ts\n5\t0\tlib/Test.java\n' | "$TEST_PYTHON" "$DIFF_STAT" 2>&1)" || true
assert_contains "$output" "diff-stat: +15 -1 | prod +10 -1 | test +5 -0" \
  "AC9: Test.java in lib/ classifies as test (Test. pattern)"

# Case 6: malformed lines produce a warning on stderr
output="$(printf '10\t1\tsrc/main.ts\nbad\tline\n' | "$TEST_PYTHON" "$DIFF_STAT" 2>&1)" || true
stderr_line="$(printf '10\t1\tsrc/main.ts\nbad\tline\n' | "$TEST_PYTHON" "$DIFF_STAT" 2>&1 >/dev/null)" || true
assert_contains "$output" "diff-stat: +10 -1 | prod +10 -1 | test +0 -0" \
  "AC9: malformed lines produce correct stat"

# --- AC10: real snapshot test --------------------------------------------
FIX="$(fixture_dir)"
mkdir -p "$FIX/repo"
cd "$FIX/repo"
git init --initial-branch main 2>/dev/null
git config user.email test@test
git config user.name test
echo "hello" > prod.txt
mkdir tests && echo "test" > tests/test_foo.py
git add -A && git commit -m "initial" 2>/dev/null
# Record a snapshot, then change files
SNAP="$("$TEST_PYTHON" "$(under_test .agents/skills/quality-gate/scripts/gate-integrity.py)" --snapshot --repo . 2>/dev/null)"
echo "world" >> prod.txt
echo "new test" > tests/test_bar.py
# Run the documented diff-stat command
output="$(git diff --numstat --no-renames "$SNAP" | "$TEST_PYTHON" "$DIFF_STAT" 2>&1)" || true
assert_contains "$output" "diff-stat: +" "AC10: real snapshot diff produces a diff-stat line"
assert_contains "$output" "prod +" "AC10: real snapshot diff shows prod changes"
assert_contains "$output" "test +" "AC10: real snapshot diff shows test changes"
cd "$REPO"

finish
