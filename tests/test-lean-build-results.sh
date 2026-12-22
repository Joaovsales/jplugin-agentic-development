#!/bin/bash
# tests/test-lean-build-results.sh — the newest lean /build comparison result
# holds every item specs/lean-build-skill.md AC6 lists.
#
# WHY THIS EXISTS
#
# The keep-or-revert call is Joao's, and he reads it from results.md. A result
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
holds="$(grep -cE '^\| (Mean AC coverage|Share of runs ending green|Mean cost, as a multiple of arm A.s mean) \|.*\| yes' "$RES")"
if grep -qF '**Recommendation: keep.**' "$RES"; then
  assert_eq "3" "$holds" "AC6: a keep recommendation has all three comparisons holding"
else
  assert_file_contains "$RES" '**Recommendation: revert slices 2 and 3.**' "AC6: the recommendation is keep or revert slices 2 and 3"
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
