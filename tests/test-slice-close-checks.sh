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
STEP4="$(printf '%s' "$BLOCK" | grep -oE '3\. \*\*Build \(fresh session\)\*\*.*4\. \*\*Wrap up\*\*')"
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

# --- AC7: the self-review runs here, before Slice Close, and can stop the slice
SELF_REVIEW="$(under_test .agents/skills/build/references/self-review-and-diffstat.md)"
SLICE="$(under_test .agents/skills/slice/scripts/slice.py)"
step4="$(section_body "$BUILD" '### Step 4' '^### ' | sed 's/ > / /g')"
for token in 'Review your complete body of work. Identify missed opportunities for simplicity and apply them. Reuse code that makes sense to be shared. Remove code that is now dead. Find leftovers from previous attempts. Find shortcuts you took.' \
             'In this context (no dispatch)' \
             'python3 <this skill>/../quality-gate/scripts/gate-integrity.py --snapshot' \
             '<this skill>/references/self-review-and-diffstat.md' \
             'Phase 6 report'; do
  assert_contains "$step4" "$token" "AC7: Step 4 says '$token'"
done

# The documented line, placeholders filled, in a real plan: slice.py must hold
# back that slice and its dependents and still list the independent one.
BLK=tests/fixtures/slice/ready-blocked
FIX="$(fixture_repo)"
blocked_line="$(grep '^> Blocked: ' "$SELF_REVIEW" | tr -d '\r' | sed -E 's/<[^>]+>/7/g')"
awk -v line="$blocked_line" '/^> Blocked:/ && !done { print line; done = 1; next } { print }' \
  "$BLK/todo-slice1-blocked.md" > "$FIX/plan.md"
assert_file_contains "$FIX/plan.md" "> Blocked: self-review changed 7%" "AC7: the plan under test carries the documented line"
run "$TEST_PYTHON" "$SLICE" ready --plan "$FIX/plan.md" --spec "$BLK/spec.md"
assert_exit 0 "AC7: slice.py ready accepts the documented > Blocked: line"
assert_contains "$output" "blocked: 1 one" "AC7: the escalated slice is blocked"
assert_contains "$output" "waits: 2 two on blocked 1" "AC7: its dependent waits"
assert_contains "$output" "ready: 4 four" "AC7: an independent slice stays ready"

# --- AC9: diff_stat.py tells production from test, and says when it cannot ---
DIFF_STAT="$(under_test .agents/skills/build/scripts/diff_stat.py)"
stat_of() { printf "$1" | "$TEST_PYTHON" "$DIFF_STAT" 2>&1; }

assert_eq "diff-stat: +15 -1 | prod +15 -1 | test +0 -0" \
  "$(stat_of '10\t1\tsrc/main.ts\n5\t0\tsrc/utils.js\n')" "AC9: production only"
assert_eq "diff-stat: +11 -2 | prod +0 -0 | test +11 -2" \
  "$(stat_of '8\t2\ttests/test_main.py\n3\t0\ttests/data.json\n')" "AC9: tests only"
assert_eq "diff-stat: +30 -4 | prod +20 -3 | test +10 -1" \
  "$(stat_of '20\t3\tsrc/core.ts\n10\t1\ttests/test_core.py\n')" "AC9: production and tests apart"
assert_eq "diff-stat: +23 -1 | prod +0 -0 | test +23 -1" \
  "$(stat_of '10\t1\tfoo.test.ts\n5\t0\tfoo_test.go\n3\t0\t__tests__/helper.ts\n5\t0\tlib/FooTest.java\n')" \
  "AC9: every name is_test_file matches is test"
assert_eq "diff-stat: +7 -0 | prod +0 -0 | test +7 -0" \
  "$(stat_of '3\t0\tsrc/fixtures/user.json\n4\t0\tsrc/__snapshots__/core.snap\n')" \
  "AC9: fixtures/ and __snapshots__/ outside a test directory are test"
assert_eq "diff-stat: +4 -0 | prod +4 -0 | test +0 -0" \
  "$(stat_of '1\t0\tfoo-test.js\n3\t0\tsrc/fixtures.py\n-\t-\tlogo.png\n')" \
  "AC9: foo-test.js and a file named fixtures are production, a binary counts as 0"

warning="$(printf '10\t1\tsrc/main.ts\nbad\tline\nx\ty\tz\n' | "$TEST_PYTHON" "$DIFF_STAT" 2>&1 >/dev/null)"
assert_eq "diff-stat: 2 malformed line(s) skipped" "$warning" "AC9: malformed lines are named on stderr"

run "$TEST_PYTHON" "$DIFF_STAT"
assert_exit 1 "AC9: an empty pipe, which a failed git diff leaves, is an error"
assert_not_contains "$output" "+0 -0" "AC9: an empty pipe prints no zero"

# --- AC10: the commands as the docs print them, on a slice with every kind of edit
SKILL_DIR="$REPO/.agents/skills/build"
python3() { command "$TEST_PYTHON" "$@"; }
# doc_run <documented command> — fill in its placeholders and run it in $FIX.
doc_run() {
  local cmd="${1//<this skill>/\"\$SKILL_DIR\"}"
  cmd="${cmd//<gate-base>/$GATE_BASE}"
  (cd "$FIX" && eval "${cmd//<pre-tree>/$PRE_TREE}")
}
doc_line() { grep -F -- "$1" "$SELF_REVIEW" | grep '^[gp]' | head -1 | tr -d '\r'; }
SNAPSHOT="$(printf '%s' "$step4" | grep -oE 'python3 [^`]*gate-integrity\.py[^`]*')"
SLICE_STAT="$(printf '%s' "$close" | grep -oE 'python3 [^`]*diff_stat\.py[^`]*')"
numbered() { seq 1 "$1" | sed "s/^/$2 /"; }

FIX="$(fixture_repo)" GATE_BASE="" PRE_TREE=""
mkdir "$FIX/src" "$FIX/tests"
numbered 10 base > "$FIX/src/a.py"
git -C "$FIX" add -A && git -C "$FIX" commit -qm base
numbered 5 earlier > "$FIX/src/earlier.py"        # untracked before the slice starts
GATE_BASE="$(doc_run "$SNAPSHOT")"
numbered 40 committed >> "$FIX/src/a.py"
git -C "$FIX" commit -qam work
numbered 20 uncommitted >> "$FIX/src/a.py"
numbered 30 untracked > "$FIX/tests/test_new.py"
numbered 100 large > "$FIX/src/large.py"
PRE_TREE="$(doc_run "$SNAPSHOT")"

assert_eq "diff-stat: +190 -0 | prod +160 -0 | test +30 -0" "$(doc_run "$SLICE_STAT" 2>&1)" \
  "AC10: Slice Close counts committed, uncommitted and untracked lines, and nothing from before the slice"
assert_eq "diff-stat: +0 -0 | prod +0 -0 | test +0 -0" "$(doc_run "$(doc_line '--base <pre-tree>')" 2>&1)" \
  "AC10: a self-review that changed nothing is zero, with untracked files in the tree"

numbered 200 outside > "$FIX/outside.py"
rm "$FIX/src/large.py"
assert_eq "diff-stat: +190 -0 | prod +160 -0 | test +30 -0" "$(doc_run "$(doc_line '<gate-base> <pre-tree>')" 2>&1)" \
  "AC10: the slice's size is measured as it stood before the self-review"
assert_eq "diff-stat: +200 -100 | prod +200 -100 | test +0 -0" "$(doc_run "$(doc_line '--base <pre-tree>')" 2>&1)" \
  "AC10: the self-review's own edits include a new and a deleted untracked file"
assert_eq "outside.py src/large.py" "$(doc_run "$(doc_line '--name-only')" 2>&1 | tr '\n' ' ' | sed 's/ $//')" \
  "AC10: the touched files name the new one outside the Surface"

GATE_BASE=no-such-base
run doc_run "$SLICE_STAT"
assert_exit 1 "AC10: a bad base is an error"
assert_contains "$output" "diff-stat: not computed" "AC10: a bad base says so"
assert_not_contains "$output" "+0 -0" "AC10: a bad base prints no zero"

# --- AC11: diff-stat produces the same output from any working directory
DIFF_STAT="$REPO/.agents/skills/build/scripts/diff_stat.py"
FIX2="$(fixture_repo)"
mkdir -p "$FIX2/src" "$FIX2/tests" "$FIX2/subdir"
echo "def existing(): pass" > "$FIX2/src/main.py"
echo "def test_existing(): pass" > "$FIX2/tests/test_main.py"
git -C "$FIX2" add -A && git -C "$FIX2" commit -qm "initial"
# Uncommitted edit
echo "def new_feature(): return 42" >> "$FIX2/src/main.py"
# Untracked file
echo "untracked content" > "$FIX2/untracked.txt"
BASE="$(git -C "$FIX2" rev-parse HEAD)"
FROM_ROOT="$(cd "$FIX2" && "$TEST_PYTHON" "$DIFF_STAT" --base "$BASE" 2>&1 || true)"
FROM_SUBDIR="$(cd "$FIX2/subdir" && "$TEST_PYTHON" "$DIFF_STAT" --base "$BASE" 2>&1 || true)"
assert_eq "$FROM_ROOT" "$FROM_SUBDIR" \
  "AC11: diff-stat output is identical from root and subdirectory"
# Also verify the number is the one we expect: +1 added (uncommitted edit) +1 untracked = +2, 0 deleted
assert_eq "diff-stat: +2 -0 | prod +2 -0 | test +0 -0" "$FROM_ROOT" \
  "AC11: diff-stat counts the uncommitted edit and the untracked file"

finish
