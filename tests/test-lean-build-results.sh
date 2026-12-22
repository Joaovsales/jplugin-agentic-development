#!/bin/bash
# tests/test-lean-build-results.sh — the newest lean /build comparison result
# holds every item specs/lean-build-skill.md AC6 lists.
#
# WHY THIS EXISTS
#
# The keep-or-revert call is the maintainer's, who reads it from results.md. A result
# that drops the rule, a run, the word counts or the reference reads would let
# a recommendation stand without the evidence behind it.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

RES="$(ls -d tasks/eval-results/lean-build/*/results.md 2>/dev/null | sort | tail -1)"
assert_true "AC6: a results.md exists under tasks/eval-results/lean-build/" test -n "$RES"
[ -n "$RES" ] || { finish; exit; }
DIR="$(dirname "$RES")"
FLAT="$(flatten "$RES")"

# --- the rule, word for word ---------------------------------------------------
assert_contains "$FLAT" "is at least arm A's, its share of runs ending on a green suite is at least arm A's, and its mean cost is at most 1.25 times arm A's. Otherwise it is **revert slices 2 and 3**." \
  "AC6: results.md records the rule"

# --- every run, with the five fields ------------------------------------------
rows="$(grep -cE '^\| run-[0-9]+ \| (retrykit|confkit|textkit) \| [AB] \| [0-9]+/[0-9]+ \| (green|red) \| ([0-9.]+|—) \| ([a-z_]+|—) \|$' "$RES")"
assert_eq "12" "$rows" "AC6: results.md lists twelve runs with feature, arm, coverage, suite, cost and flag"
for feat in retrykit confkit textkit; do
  for arm in A B; do
    n="$(grep -cE "^\| run-[0-9]+ \| $feat \| $arm \|" "$RES")"
    assert_eq "2" "$n" "AC6: two runs of $feat in arm $arm"
  done
done
assert_file_matches "$RES" '^Unfinished runs: ' "AC6: results.md names the unfinished runs, or says there were none"

# --- the recommendation follows from the rule ---------------------------------
# The rule is re-applied to the arm values the table prints, so a "yes" that
# the numbers contradict fails here (answer-key.md Part 2).
row() { grep -E "^\| $1 \|" "$RES" | head -1 | awk -F'|' '{gsub(/ /,"",$3); gsub(/ /,"",$4); print $3, $4}'; }
read -r cov_a cov_b <<<"$(row 'Mean AC coverage')"
read -r green_a green_b <<<"$(row 'Share of runs ending green')"
read -r cost_a cost_b <<<"$(row "Mean cost, as a multiple of arm A's mean")"
for v in cov_a cov_b green_a green_b cost_a cost_b; do
  assert_true "AC6: the comparison table prints $v as a number (${!v:-missing})" \
    "$TEST_PYTHON" -c 'import sys; float(sys.argv[1])' "${!v:-x}"
done
expected="$("$TEST_PYTHON" -c '
import sys
ca, cb, ga, gb, xa, xb = map(float, sys.argv[1:])
print("keep" if cb >= ca and gb >= ga and xb <= 1.25 * xa else "revert")
' "${cov_a:-0}" "${cov_b:-0}" "${green_a:-0}" "${green_b:-0}" "${cost_a:-1}" "${cost_b:-9}")"
holds="$(grep -cE '^\| (Mean AC coverage|Share of runs ending green|Mean cost, as a multiple of arm A.s mean) \|.*\| yes' "$RES")"
if [ "$expected" = keep ]; then
  assert_file_contains "$RES" '**Recommendation: keep.**' "AC6: the arm values meet the rule, so the recommendation is keep"
  assert_eq "3" "$holds" "AC6: a keep recommendation has all three comparisons holding"
else
  assert_file_contains "$RES" '**Recommendation: revert slices 2 and 3.**' "AC6: the arm values break the rule, so the recommendation is revert slices 2 and 3"
  assert_true "AC6: a revert recommendation has a comparison that fails ($holds of 3 hold)" test "$holds" -lt 3
fi

# --- size, both arms -----------------------------------------------------------
assert_file_matches "$RES" '^\| `SKILL.md` \| [0-9]+ \| [0-9]+ \|$' "AC6: SKILL.md word counts in both arms"
for ref in parallel-dispatch resume routine-branches design-stack-gates candidates delegated-slice gate-integrity harness-dispatch run-ledger; do
  assert_file_matches "$RES" "^\| \`references/$ref.md\` \| ([0-9]+|—) \| [0-9]+ \|$" "AC6: the word count of references/$ref.md"
done

# --- reference reads, unneeded reads, missed triggers, unmet conditions --------
b_rows="$(grep -cE '^\| run-[0-9]+ \| (retrykit|confkit|textkit) \| [^|]+ \| [^|]+ \| [^|]+ \| [^|]+ \|$' "$RES")"
assert_eq "6" "$b_rows" "AC6: a reference-reads row for each of the six arm B runs"
assert_file_matches "$RES" '^Unneeded reads: ' "AC6: results.md lists the unneeded reads or says there were none"
assert_file_matches "$RES" '^Missed triggers: ' "AC6: results.md lists the missed triggers or says there were none"
for cond in 'resume.md' 'routine-branches.md' 'design-stack-gates.md' 'candidates.md'; do
  assert_file_matches "$RES" "^- \`$cond\`: " "AC6: results.md names the unmet condition of $cond"
done

# --- no dollar figures in the public repository --------------------------------
assert_eq "" "$(grep -nE '\$[0-9]|USD|total_cost_usd' "$RES")" "AC6: results.md carries no dollar figure"
assert_true "AC6: the probes sit beside the result" test -f "$DIR/probes/probe.py"

finish
