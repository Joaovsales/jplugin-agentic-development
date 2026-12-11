#!/bin/bash
# tests/test-active-plan.sh — `slice.py active`, the one active-plan rule every
# reader uses (specs/per-session-task-files.md § Edge Cases, *The active plan*;
# AC 3): the recorded spec's plan file; else the open plan whose last commit is
# newest, an uncommitted file counting as newest; else none. File mtimes are
# never read, so a fresh clone picks the plan the working tree that wrote it did.
. "$(dirname "$0")/lib.sh"

PY="$TEST_PYTHON"   # resolved once in tests/lib.sh
SLICE="$(under_test .agents/skills/slice/scripts)/slice.py"

active() {  # <repo> [args...] — `slice.py active` run inside <repo>
  local repo="$1"; shift
  run bash -c 'cd "$1" && shift && "$@"' _ "$repo" "$PY" "$SLICE" active "$@"
}

plan_file() {  # <path> <feature> <box> — one plan file, its one slice header in state <box>
  printf '## Plan: %s\n> Spec: specs/%s.md\n> Issue: #1\n\n### Slice 1/1 — only\n- [%s] only — the slice\n' \
    "$2" "$2" "$3" > "$1"
}

commit_at() {  # <repo> <epoch> <message> — commit everything with both dates pinned
  git -C "$1" add -A
  GIT_AUTHOR_DATE="@$2 +0000" GIT_COMMITTER_DATE="@$2 +0000" git -C "$1" commit -qm "$3"
}

R="$(fixture_repo)"
mkdir -p "$R/tasks/plans"

printf '\n--- no plan directory, or none open: no active plan ---\n'
rmdir "$R/tasks/plans"
active "$R"
assert_exit 0 "active: no tasks/plans exits 0"
assert_eq "" "$output" "active: no tasks/plans prints nothing"
mkdir -p "$R/tasks/plans"

plan_file "$R/tasks/plans/older.md" older " "
commit_at "$R" 1700000000 older
plan_file "$R/tasks/plans/newer.md" newer " "
commit_at "$R" 1700000100 newer
plan_file "$R/tasks/plans/closed.md" closed x
commit_at "$R" 1700000200 closed

printf '\n--- the open plan whose last commit is newest ---\n'
active "$R"
assert_exit 0 "active: exits 0"
assert_eq "tasks/plans/newer.md" "$output" "active: the newest-committed open plan, never the newer closed one"

printf '\n--- file mtimes are never read ---\n'
touch -d '2099-01-01' "$R/tasks/plans/older.md"
active "$R"
assert_eq "tasks/plans/newer.md" "$output" "active: a newer mtime on an older plan changes nothing"
CLONE="$(fixture_dir)/clone"
git clone -q "$R" "$CLONE"
touch -d '2099-01-01' "$CLONE/tasks/plans/older.md"
active "$CLONE"
assert_eq "tasks/plans/newer.md" "$output" "active: a fresh clone picks the plan the working tree that wrote it did"

printf '\n--- the recorded spec wins, whatever its plan'"'"'s state ---\n'
active "$R" --spec specs/closed.md
assert_eq "tasks/plans/closed.md" "$output" "active --spec: the recorded spec's plan file, closed or not"
active "$R" --spec ./specs/older.md
assert_eq "tasks/plans/older.md" "$output" "active --spec: the recorded spec is matched after normalizing"
active "$R" --spec specs/unplanned.md
assert_eq "tasks/plans/newer.md" "$output" "active --spec: a recorded spec with no plan file falls back to the newest open plan"

printf '\n--- an uncommitted plan file counts as newest ---\n'
printf '\n- [ ] a row the session added\n' >> "$R/tasks/plans/older.md"
active "$R"
assert_eq "tasks/plans/older.md" "$output" "active: an uncommitted change makes a plan the newest"
git -C "$R" checkout -q -- tasks/plans/older.md
plan_file "$R/tasks/plans/fresh.md" fresh " "
active "$R"
assert_eq "tasks/plans/fresh.md" "$output" "active: an untracked plan file counts as newest"
rm "$R/tasks/plans/fresh.md"

printf '\n--- a closed plan is never active without a recorded spec ---\n'
plan_file "$R/tasks/plans/older.md" older x
plan_file "$R/tasks/plans/newer.md" newer x
commit_at "$R" 1700000300 "close both"
active "$R"
assert_exit 0 "active: every plan closed exits 0"
assert_eq "" "$output" "active: every plan closed prints nothing"
active "$R" --display
assert_eq "tasks/plans/older.md" "$output" \
  "active --display: with no active plan, the plan whose last commit is newest (ties by path)"

printf '\n--- a plan with no spec still counts ---\n'
printf '## Plan: no spec\n\n### Slice 1/1 — only\n- [ ] only — the slice\n' > "$R/tasks/plans/no-spec-abc1234.md"
commit_at "$R" 1700000400 "no-spec plan"
active "$R"
assert_eq "tasks/plans/no-spec-abc1234.md" "$output" "active: a no-spec plan with an open slice is active"

printf '\n--- open plans tied on the newest commit are refused, never guessed ---\n'
plan_file "$R/tasks/plans/tie-a.md" tie-a " "
plan_file "$R/tasks/plans/tie-b.md" tie-b " "
commit_at "$R" 1700000500 "one commit writes two open plans, as a migration does"
active "$R"
assert_exit 2 "active: a tie exits 2"
assert_contains "$output" "2 open plans share the newest commit, so none is active: tie-a.md, tie-b.md" \
  "active: the refusal names the tied plans"
active "$R" --spec specs/tie-a.md
assert_eq "tasks/plans/tie-a.md" "$output" "active --spec: the recorded spec still names one of the tied plans"
active "$R" --display
assert_eq "tasks/plans/tie-b.md" "$output" "active --display: the pane still shows the newest plan, ties by path"
plan_file "$R/tasks/plans/tie-a.md" tie-a "~"
commit_at "$R" 1700000600 "work on one of them"
active "$R"
assert_eq "tasks/plans/tie-a.md" "$output" "active: the next commit to one tied plan makes it active"

printf '\n--- a staged rename is uncommitted under its new name ---\n'
git -C "$R" mv tasks/plans/tie-b.md tasks/plans/tie-renamed.md
active "$R"
assert_eq "tasks/plans/tie-renamed.md" "$output" "active: a plan renamed in the index counts as newest under its new path"
git -C "$R" mv tasks/plans/tie-renamed.md tasks/plans/tie-b.md

printf '\n--- a shallow clone refuses rather than guess ---\n'
SHALLOW="$(fixture_dir)/shallow"
git clone -q --depth 1 "file://$R" "$SHALLOW"
active "$SHALLOW"
assert_exit 2 "active: a shallow clone with several open plans exits 2"
assert_contains "$output" "git fetch --unshallow" "active: the refusal names the remedy"
active "$SHALLOW" --spec specs/tie-b.md
assert_eq "tasks/plans/tie-b.md" "$output" "active --spec: a recorded spec needs no history"

printf '\n--- a project in a subdirectory of its git repository ---\n'
MONO="$(fixture_repo)"
mkdir -p "$MONO/sub/tasks/plans"
plan_file "$MONO/sub/tasks/plans/a.md" a " "
commit_at "$MONO" 1700000000 a
plan_file "$MONO/sub/tasks/plans/b.md" b " "
commit_at "$MONO" 1700000100 b
active "$MONO/sub"
assert_eq "tasks/plans/b.md" "$output" "active: git's top-level paths match a project rooted in a subdirectory"

finish
