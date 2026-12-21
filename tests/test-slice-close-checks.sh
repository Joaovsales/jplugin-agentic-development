#!/bin/bash
# tests/test-slice-close-checks.sh — a slice closes on evidence, not on the
# order the work was done in (specs/slice-close-checks.md).
#
# WHY THIS EXISTS
#
# /build used to require a failing test first for every criterion and ran "a
# linter / type checker if configured", which left the builder to guess a
# command. Now a slice closes when every criterion has a passing test and the
# project's declared `Lint:` / `Typecheck:` commands exit 0; test-first is a
# per-criterion mark /slice makes. These are prose contracts: a green run means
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
assert_contains "$BLOCK" "may declare \`Lint: <command>\` and \`Typecheck: <command>\`, which every slice close runs" \
  "AC1: the managed block says the lines are optional and run at slice close"

# --- AC2: /build runs the declared checks at Slice Close and in Phase 3 -----
close="$(section_body "$BUILD" '### Slice Close' | tr -d '\r' | tr '\n' ' ' | tr -s ' ')"
for token in '**Declared checks.**' '`Lint: <command>` and `Typecheck: <command>`' \
             'directly rather than through `cached-suite.sh`' \
             '`slice_outcome.py` does not run until every check exits 0' \
             'never search for a linter or guess a command' \
             'run the declared checks, then `slice_outcome.py`'; do
  assert_contains "$close" "$token" "AC2: Slice Close says '$token'"
done
assert_precedes "$close" '**Declared checks.**' 'slice_outcome.py --agent' \
  "AC2: Slice Close runs the declared checks before slice_outcome.py"
phase3="$(section_body "$BUILD" '## Phase 3 — Quality Gate' | tr -d '\r' | tr '\n' ' ' | tr -s ' ')"
assert_contains "$phase3" "re-run the affected-test command and the declared checks" \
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
assert_prose_contains "$BUILD" "Every acceptance criterion needs a test that passes when you return; you choose whether the test or the code comes first." \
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
assert_contains "$STEP4" "Every slice closes with the affected-test command, the declared checks" \
  "AC6: AGENTS.md step 4 closes a slice on the declared checks"
README="$(under_test README.md)"
assert_file_not_matches "$README" 'No production code without a failing test first' \
  "AC6: README's Iron Laws list drops the universal TDD law"
assert_file_not_matches "$README" '→ TDD \(sub-agents' "AC6: README's workflow diagram drops TDD from /build"
assert_prose_contains "$README" "/build ──► pre-flight files the slices → ready set → each slice closes on passing tests + declared checks" \
  "AC6: README's workflow diagram closes a slice on passing tests and declared checks"
for f in .agents/skills/task-registry/lanes/improve.md .agents/skills/task-registry/lanes/build.md; do
  assert_file_not_matches "$f" 'TDD against' "AC6: $f drops 'TDD against'"
  assert_prose_contains "$f" "each slice closes on a passing test per acceptance criterion and the declared checks" \
    "AC6: $f closes a slice on passing tests and declared checks"
done
IMPROVE_PROMPT=.agents/skills/wrap-up-session/references/routine-prompts/improve.md
assert_file_not_matches "$IMPROVE_PROMPT" 'runs through `/tdd`' "AC6: the improve routine prompt drops 'runs through /tdd'"
assert_prose_contains "$IMPROVE_PROMPT" "slices \`/build\` closes on a passing test per criterion and the declared checks" \
  "AC6: the improve routine prompt closes a slice on passing tests and declared checks"
for f in .agents/skills/yolo/SKILL.md .agents/skills/auto-push/SKILL.md; do
  assert_file_not_matches "$f" '\bTDD\b' "AC6: $f no longer names TDD as a build phase"
  assert_prose_contains "$f" "slices close on passing tests and declared checks" \
    "AC6: $f closes a slice on passing tests and declared checks"
done
# Decision 7: the fix lane and the fix routine prompt keep their failing test first.
assert_prose_contains .agents/skills/task-registry/lanes/fix.md "so no fix ships without a failing test" \
  "AC6: the fix lane keeps its failing test first"
assert_file_contains .agents/skills/wrap-up-session/references/routine-prompts/fix.md "/tdd" \
  "AC6: the fix routine prompt still runs the fix through /tdd"

finish
