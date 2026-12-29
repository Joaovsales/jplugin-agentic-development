#!/bin/bash
# specs/wrap-up-pr-check.md — the CI check that a code PR ran /wrap-up-session.
. "$(dirname "$0")/lib.sh"

CHECK="$(under_test .agents/skills/wrap-up-session/scripts/pr_wrapup_check.py)"
BATCH="$(under_test .agents/skills/wrap-up-session/scripts/batch.py)"
WORKFLOW="$(under_test .github/workflows/wrap-up-check.yml)"
PY="$TEST_PYTHON"

# One fixture repository: master declares `Docs only: docs/** *.md`; each case
# is a branch off it, checked as a PR would be (base master, head the branch).
REPO="$(fixture_repo)"
BODY="$(fixture_dir)/body.md"
git -C "$REPO" checkout -q -B master
printf '# rules\n<!-- jplugin-agentic-development:end -->\nDocs only: docs/** *.md\n' > "$REPO/AGENTS.md"
mkdir -p "$REPO/docs" "$REPO/.agents/skills/x" "$REPO/tasks/runs"
printf 'a\n' > "$REPO/docs/guide.md"; printf 'x\n' > "$REPO/.agents/skills/x/SKILL.md"
git -C "$REPO" add -A && git -C "$REPO" commit -q -m base

branch() { git -C "$REPO" checkout -q -f master && git -C "$REPO" clean -qfd && git -C "$REPO" checkout -q -B "$1"; }
code_change() { printf '%s\n' "$1" >> "$REPO/.agents/skills/x/SKILL.md"; git -C "$REPO" commit -qam "code $1"; }
# The fixture record is usage-free, as every record is since #594
# (specs/run-ledger-private-usage.md AC3): the check reads only its branch.
record() { # record <file stem> <branch>
  mkdir -p "$REPO/tasks/runs"
  printf '{"schema": "run-ledger/1", "branch": "%s"}\n' "$2" > "$REPO/tasks/runs/$1.json"
  git -C "$REPO" add tasks/runs && git -C "$REPO" commit -qm "record $1"
}
body() { printf '%b' "$1" > "$BODY"; }
check() { # check [<branch>] — the CLI exactly as the workflow calls it
  run bash -c 'cd "$1" && "$2" "$3" --base master --head HEAD --branch "$4" --body-file "$5"' _ \
    "$REPO" "$PY" "$CHECK" "${1:-$(git -C "$REPO" branch --show-current)}" "$BODY"
}

if begin_case "shared matcher"; then
  # AC 8: batch.py keeps its docs-only answer through the extracted matcher.
  assert_true "matcher: a path under a glob is docs" -- \
    "$PY" -c 'import sys; sys.path.insert(0, sys.argv[1]); import batch; assert batch.docs_only_match(["docs/**", "!docs/tests/**"], "docs/a.md")' "${BATCH%/*}"
  assert_false "matcher: a path under a ! exception is not docs" -- \
    "$PY" -c 'import sys; sys.path.insert(0, sys.argv[1]); import batch; assert batch.docs_only_match(["docs/**", "!docs/tests/**"], "docs/tests/a.md")' "${BATCH%/*}"
  assert_false "matcher: a path no glob names is not docs" -- \
    "$PY" -c 'import sys; sys.path.insert(0, sys.argv[1]); import batch; assert batch.docs_only_match(["docs/**"], "src/a.py")' "${BATCH%/*}"
fi

if begin_case "check"; then
  # AC 1: a record for the head branch plus the receipt line passes silently.
  branch wrapped; code_change w; record wrapped-1 wrapped
  body 'Summary\nQuality receipt: GO · abcd1234 · policy 3\n'
  check
  assert_exit 0 "wrapped up: record and receipt pass"
  assert_eq "" "$output" "wrapped up: success is silent"

  body 'Quality receipt: HOLD · abcd1234 · policy 3\n'
  check
  assert_exit 0 "a HOLD receipt keeps the current behavior"

  body 'Quality receipt: STOP abcd1234 policy 3\n'
  check
  assert_exit 1 "a STOP receipt fails even with the run record"
  assert_contains "$output" "STOP" "a STOP failure names the verdict"

  body 'Quality receipt: GO · abcd1234 · policy 3\nQuality receipt: STOP · abcd1234 · policy 3\nWrap-up: skipped — tiny\n'
  check
  assert_exit 1 "a GO line or a skip reason does not override STOP"

  # AC 2: code with neither names both items and the three ways to pass.
  branch bare; code_change b; body 'Summary\n'
  check
  assert_exit 1 "code with neither fails"
  assert_contains "$output" "no run record for bare in the diff" "neither: names the missing record"
  assert_contains "$output" "no Quality receipt: line in the PR body" "neither: names the missing receipt"
  assert_contains "$output" "wrapped up" "neither: offers wrap-up"
  assert_contains "$output" "docs or records only" "neither: offers docs or records only"
  assert_contains "$output" "Wrap-up: skipped — <reason>" "neither: offers the skip line"

  branch record-only-item; code_change r; record r-1 record-only-item; body 'Summary\n'
  check
  assert_exit 1 "a record without the receipt fails"
  assert_contains "$output" "no Quality receipt: line in the PR body" "record only: names the receipt"
  assert_not_contains "$output" "no run record" "record only: the record is not reported missing"

  branch receipt-only; code_change q; body 'Quality receipt: GO · abcd1234 · policy 3\n'
  check
  assert_exit 1 "a receipt without the record fails"
  assert_contains "$output" "no run record for receipt-only in the diff" "receipt only: names the record"
  assert_not_contains "$output" "no Quality receipt" "receipt only: the receipt is not reported missing"

  branch other-branch; code_change o; record o-1 someone-else
  body 'Quality receipt: GO · abcd1234 · policy 3\n'
  check
  assert_exit 1 "a record for another branch does not count"

  # AC 3: docs-only by the base's globs passes; the PR's own globs do not.
  branch docs; printf 'b\n' >> "$REPO/docs/guide.md"; printf 'r\n' > "$REPO/README.md"
  git -C "$REPO" add -A && git -C "$REPO" commit -qm docs; body ''
  check
  assert_exit 0 "docs only by the base's globs passes"
  assert_eq "" "$output" "docs only: success is silent"
  body 'Quality receipt: STOP · abcd1234 · policy 3\r\n'
  check
  assert_exit 1 "a STOP receipt also fails for docs-only changes"

  branch widened
  sed -i 's|^Docs only: .*|Docs only: docs/** *.md .agents/**|' "$REPO/AGENTS.md"
  git -C "$REPO" commit -qam widen; code_change wd; body ''
  check
  assert_exit 1 "globs from the PR's own AGENTS.md edit do not count"

  branch moved; git -C "$REPO" mv .agents/skills/x/SKILL.md docs/skill.md && git -C "$REPO" commit -qm move
  check
  assert_exit 1 "code moved under a docs glob is not docs"

  # AC 4: tasks/** alone, and docs plus tasks/**, pass.
  branch tasks; printf 'row\n' > "$REPO/tasks/todo.md"; record t-1 tasks; body ''
  check
  assert_exit 0 "tasks only passes"
  branch docs-tasks; printf 'c\n' >> "$REPO/docs/guide.md"; git -C "$REPO" commit -qam docs; record dt-1 docs-tasks
  check
  assert_exit 0 "docs plus tasks passes"

  # AC 5: the skip line passes and prints its reason; an empty reason fails.
  branch skipped; code_change s; body 'Summary\nWrap-up: skipped — one-word typo in a skill\n'
  check
  assert_exit 0 "the skip line passes"
  assert_contains "$output" "one-word typo in a skill" "skip: the reason is printed"
  body 'Wrap-up: skipped —   \n'
  check
  assert_exit 1 "a skip line with no reason fails"
  assert_contains "$output" "no reason" "empty skip: says the reason is missing"

  # A body that carries shell syntax stays data.
  body 'Wrap-up: skipped — $(touch pwned) `touch pwned2` "; rm -rf x\n'
  check
  assert_exit 0 "a body with shell syntax is read as text"
  assert_file_absent "$REPO/pwned" "the body never runs"

  # AC 6: a record outside the diff does not count, even one that reached the
  # base after the PR branched.
  branch late; code_change l; git -C "$REPO" checkout -q master; record late-1 late
  git -C "$REPO" checkout -q late; body 'Quality receipt: GO · abcd1234 · policy 3\n'
  check late
  assert_exit 1 "a record that reached the base after branching does not count"
  assert_contains "$output" "no run record for late in the diff" "late record: reported missing"
  git -C "$REPO" merge -q --no-edit master
  check late
  assert_exit 1 "merging the base in does not bring its record into the diff"

  branch stale; record stale-old stale; git -C "$REPO" checkout -q master; git -C "$REPO" merge -q --ff-only stale
  git -C "$REPO" checkout -q stale; code_change st; body 'Quality receipt: GO · abcd1234 · policy 3\n'
  check
  assert_exit 1 "a stale record from an earlier PR does not count"

  # D8: the library entry the recap's merged-PR check calls.
  branch lib; code_change lb
  cat > "$REPO.lib.py" <<'EOF_PY'
import sys
sys.path.insert(0, sys.argv[1])
import pr_wrapup_check
missing, case = pr_wrapup_check.check("master", "HEAD", "lib", "")
assert case is None and len(missing) == 2, (missing, case)
missing, case = pr_wrapup_check.check("master", "HEAD", "lib", "Wrap-up: skipped — tiny")
assert missing == [] and case == "skipped — tiny", (missing, case)
EOF_PY
  assert_true "check() returns the missing items and the pass case" -- \
    bash -c 'cd "$1" && "$2" "$3" "$4"' _ "$REPO" "$PY" "$REPO.lib.py" "${CHECK%/*}"

  # No `Docs only:` in the base: only tasks/** passes without wrap-up.
  git -C "$REPO" checkout -q -f master && sed -i '/^Docs only:/d' "$REPO/AGENTS.md" && git -C "$REPO" commit -qam undeclare
  branch undeclared-docs; printf 'd\n' >> "$REPO/docs/guide.md"; git -C "$REPO" commit -qam docs; body ''
  check
  assert_exit 1 "with no declaration docs need wrap-up"
  branch undeclared-tasks; printf 'row2\n' >> "$REPO/tasks/todo.md"; git -C "$REPO" add -A; git -C "$REPO" commit -qm row
  check
  assert_exit 0 "with no declaration tasks only still passes"

  # A malformed glob in the base fails, naming it.
  git -C "$REPO" checkout -q -f master && printf 'Docs only: docs/{a,b}/**\n' >> "$REPO/AGENTS.md" && git -C "$REPO" commit -qam bad
  branch malformed; printf 'e\n' >> "$REPO/docs/guide.md"; git -C "$REPO" commit -qam docs
  check
  assert_true "a malformed base glob fails the job" -- test "$status" -ne 0
  assert_contains "$output" "docs/{a,b}/**" "malformed: the glob is named"

fi

if begin_case "workflow"; then
  # AC 7: triggers, read-only permissions, and the body kept out of the shell.
  for trigger in opened synchronize reopened edited ready_for_review; do
    assert_file_matches "$WORKFLOW" "types:.*\\b$trigger\\b" "workflow: runs on $trigger"
  done
  assert_file_matches "$WORKFLOW" '^permissions:$' "workflow: declares its permissions"
  assert_eq "contents: read" "$(sed -n '/^permissions:$/,/^[^ ]/{/^  [a-z-]*:/p}' "$WORKFLOW" | sed 's/^ *//')" \
    "workflow: contents: read is the only permission"
  assert_file_matches "$WORKFLOW" '^ +PR_BODY: \$\{\{ github\.event\.pull_request\.body \}\}$' \
    "workflow: the body arrives through the environment"
  assert_eq "" "$(awk '/^ +run: \|/ { inrun = 1; indent = match($0, /[^ ]/); next }
                       inrun && match($0, /[^ ]/) <= indent && NF { inrun = 0 }
                       inrun && /\$\{\{/' "$WORKFLOW")" \
    "workflow: no expression is interpolated into a run script"
  assert_file_matches "$WORKFLOW" 'pr_wrapup_check\.py' "workflow: runs the check script"
  assert_file_matches "$WORKFLOW" 'fetch-depth: 0' "workflow: full history for the merge base"
fi

if begin_case "docs"; then
  # AC 9: /wrap-up-session names the check and the skip line where it records the run.
  SKILL="$(under_test .agents/skills/wrap-up-session/SKILL.md)"
  section="$(section_body "$SKILL" '### The Pull Request')"
  assert_contains "$section" 'wrap-up-check' "skill: § The Pull Request names the check"
  assert_contains "$section" 'Wrap-up: skipped — <reason>' "skill: § The Pull Request names the skip line"
  section="$(section_body "$SKILL" '### Quality receipt')"
  assert_contains "$section" 'stale verdict STOP' "skill: maps a stored STOP to refusal before push"
  assert_contains "$section" 'Print both remedies' "skill: prints both STOP remedies"
  actions="$(under_test .agents/skills/wrap-up-session/references/closure-actions.md)"
  remedies="$(section_body "$actions" '## Resolving a STOP')"
  assert_contains "$remedies" 'Fix the finding and re-run `/quality-gate`' "skill: offers fixing the finding"
  assert_contains "$remedies" 'Reclassify the failing check as pre-existing' "skill: offers reclassifying with evidence"
  assert_contains "$remedies" 'green reviewed-tree test run' "skill: reclassification still requires green tests"
  assert_file_contains "$(under_test .agents/skills/quality-gate/SKILL.md)" \
    'Gate → resolve STOP → wrap-up → push' "quality gate: documents the order before pushing"
fi

begin_case "the check reads no usage"
assert_eq "" "$(grep -n -E 'tokens|cost_usd' "$CHECK")" "pr_wrapup_check.py reads no token or cost field (#594 AC3)"
end_case

finish
