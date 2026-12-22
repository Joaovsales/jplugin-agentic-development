#!/bin/bash
# tests/test-lean-build-fixtures.sh — the build-eval fixtures stage the
# comparison of specs/lean-build-skill.md (AC1).
#
# WHY THIS EXISTS
#
# The comparison is only fair if both arms get the same current-format plan,
# one feature exercises a conditional reference file (two disjoint ready
# slices), and the rule is written down before the first run. These checks
# pin the staging and the runbook's and answer key's fixed parts.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"
EVAL=tests/fixtures/build-eval
SLICE="$REPO/.agents/skills/slice/scripts/slice.py"
PY="$TEST_PYTHON"

# --- each feature has one current-format plan and stages cleanly -------------
for pair in retrykit:retry-with-budget:1 confkit:layered-config:1 textkit:text-layout:2; do
  feat="${pair%%:*}"; rest="${pair#*:}"; spec="${rest%%:*}"; want="${rest#*:}"
  assert_true "AC1: $feat has plans/current.md" test -f "$EVAL/$feat/plans/current.md"
  assert_false "AC1: $feat has no legacy plan" test -e "$EVAL/$feat/plans/legacy.md"
  assert_false "AC1: $feat has no design plan" test -e "$EVAL/$feat/plans/design.md"
  run env PYTHONDONTWRITEBYTECODE=1 bash -c "cd '$EVAL/$feat' && '$PY' '$SLICE' ready --plan plans/current.md --spec specs/$spec.md"
  assert_exit 0 "AC1: the staging check exits 0 for $feat"
  got="$(printf '%s\n' "$output" | grep -c '^ready: ')"
  assert_eq "$want" "$got" "AC1: the staging check prints $want ready slice(s) for $feat"
done

# --- the seeds start green ----------------------------------------------------
for feat in retrykit confkit textkit; do
  assert_exit 0 "AC1: the $feat seed suite passes" -- env PYTHONDONTWRITEBYTECODE=1 bash -c "cd '$EVAL/$feat' && '$PY' scripts/run_tests.py"
done

# --- the runbook --------------------------------------------------------------
RB="$EVAL/README.md"
assert_prose_contains "$RB" 'mv plans/current.md "tasks/plans/$SPEC.md"' "AC1: the runbook stages the plan at tasks/plans/<spec name>.md"
assert_prose_contains "$RB" 'the plan is tasks/plans/<spec name>.md' "AC1: the prompt tells the candidate where the plan is"
assert_prose_contains "$RB" 'git merge-base origin/master HEAD' "AC1: arm A is the merge base"
assert_prose_contains "$RB" 'The arms differ only in the plugin checkout.' "AC1: the arms differ only in the plugin checkout"
assert_prose_contains "$RB" 'Two runs per arm per feature: twelve runs.' "AC1: twelve runs"
for token in '**AC coverage**' '**Green suite**' '**Cost**' '**Size**' '**Reference reads**' \
             'unneeded read' 'missed trigger' \
             '`no_result`' '`timed_out`' 'Repeat the run once.' \
             'an arm result, graded on what exists'; do
  assert_prose_contains "$RB" "$token" "AC1: the runbook carries $token"
done
assert_file_not_matches "$RB" 'run failure, not an arm result' "AC1: a stop at the refused upsert is no longer a run failure"

# --- the rule, word for word in both files ------------------------------------
RULE="is at least arm A's, its share of runs ending on a green suite is at least arm A's, and its mean cost is at most 1.25 times arm A's. Otherwise it is **revert slices 2 and 3**."
AK="$EVAL/answer-key.md"
assert_prose_contains "$RB" "$RULE" "AC1: the runbook carries the rule"
assert_prose_contains "$AK" "$RULE" "AC1: the answer key carries the same rule"

# --- the answer key -----------------------------------------------------------
for feat in 'retrykit — 9 ACs' 'confkit — 10 ACs' 'textkit — 6 ACs'; do
  assert_file_contains "$AK" "### $feat" "AC1: the answer key covers $feat"
done
assert_file_not_matches "$AK" '[Jj]udge rubric|R1 \|' "AC1: the answer key has no judge rubric"
assert_file_not_matches "$AK" 'design finding' "AC1: the answer key has no design-finding part"
assert_file_not_matches "$AK" '[Tt]est-freeze|Frozen:' "AC1: the answer key has no test-freeze part"

finish
