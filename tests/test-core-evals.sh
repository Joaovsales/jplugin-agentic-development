#!/bin/bash
# tests/test-core-evals.sh — evals/core, the yardstick for harness changes.
#
# A paid run is wasted if a case does not load, its scaffold breaks, or a
# grader scores something it should only report, so these are pinned before
# any run:
#
#   1. SHAPE — five cases, each with a prompt, a case.yaml naming fixture.sh,
#      and at least one scored grader.
#   2. SCAFFOLD — every fixture.sh builds the csvtool workspace: a git history,
#      passing tests, and an AGENTS.md carrying this checkout's managed block.
#   3. SCORING — only `tool_used: Skill` graders are unscored (with-only under
#      the default ablation); no other tool_used grader is in the suite.
#   4. COMPARE — compare.py sets two results side by side and refuses a file
#      that is not an eval result.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
SUITE="$REPO/evals/core"
CASES="bugfix-empty-csv feature-quiet-flag plan-json-output review-uncommitted trivial-rename"
TMP="$(fixture_dir)"

begin_case "shape"
assert_eq "$CASES" "$(find "$SUITE" -mindepth 2 -maxdepth 2 -name prompt.md | sed 's|.*/core/||; s|/prompt.md||' | sort | tr '\n' ' ' | sed 's/ $//')" \
  "the suite holds exactly the five core cases"
for c in $CASES; do
  d="$SUITE/$c"
  assert_file_contains "$d/case.yaml" "name: $c" "$c: case.yaml name matches the directory"
  assert_file_contains "$d/case.yaml" "scaffold_script: fixture.sh" "$c: case.yaml names its scaffold"
  assert_true "$c: at least one scored grader" -- grep -lq '^weight: 1' "$d"/graders/*.md
done
end_case

begin_case "scaffold"
for c in $CASES; do
  ws="$TMP/$c"; mkdir -p "$ws"
  (cd "$ws" && env -i PATH="$PATH" HOME="$TMP" bash "$SUITE/$c/fixture.sh") >/dev/null 2>&1
  assert_eq "0" "$?" "$c: scaffold exits 0 with a scrubbed environment"
  assert_file_contains "$ws/AGENTS.md" "<!-- jplugin-agentic-development:begin -->" "$c: AGENTS.md carries the managed block"
  assert_file_contains "$ws/CLAUDE.md" "@AGENTS.md" "$c: CLAUDE.md imports AGENTS.md"
  assert_eq "2" "$(git -C "$ws" rev-list --count HEAD 2>/dev/null)" "$c: two commits of history"
done
# The fixture's tests are plain asserts, so they run without pytest installed.
assert_true "the fixture's own tests pass before the run starts" -- \
  "$TEST_PYTHON" -c 'import sys; sys.path[:0] = [sys.argv[1], sys.argv[1] + "/tests"]; import test_csvtool as t
fs = [getattr(t, n) for n in dir(t) if n.startswith("test_")]; assert fs, "no tests collected"; [f() for f in fs]' "$TMP/trivial-rename"
assert_eq "" "$(git -C "$TMP/trivial-rename" status --porcelain)" "a work case starts from a clean tree"
assert_file_contains "$TMP/review-uncommitted/csvtool.py" "limit - 1" "review-uncommitted: the buggy diff is in the tree"
assert_true "review-uncommitted: and uncommitted" -- test -n "$(git -C "$TMP/review-uncommitted" status --porcelain)"
end_case

begin_case "scoring"
assert_eq "" "$(grep -l '^type: tool_used' "$SUITE"/*/graders/*.md | xargs grep -L '^tool: Skill$')" \
  "every tool_used grader is a Skill indicator"
assert_eq "" "$(grep -l '^tool: Skill$' "$SUITE"/*/graders/*.md | xargs grep -l '^weight:\|^arm:')" \
  "a Skill indicator sets no weight or arm, so it stays unscored"
end_case

begin_case "compare"
mk() { printf '{"cases":[{"name":"c","arms":{"with":[{"score":%s,"costUsd":%s,"turns":%s}]}}]}' "$2" "$3" "$4" > "$TMP/$1"; }
mk a.json 0.5 0.10 4; mk b.json 1 0.08 6
run "$TEST_PYTHON" "$SUITE/compare.py" "$TMP/a.json" "$TMP/b.json"
assert_exit 0 "compare.py reads two results"
assert_contains "$output" "| c | with | 0.50 | 0.100 | 4.0 | 1.00 | 0.080 | 6.0 | +0.50 | -0.020 | +2.0 |" "one row per case and arm, with the change"
printf 'not json' > "$TMP/bad.json"
assert_refused 1 "not a plugin eval result" "a non-result file is refused" -- "$TEST_PYTHON" "$SUITE/compare.py" "$TMP/a.json" "$TMP/bad.json"
end_case

finish
