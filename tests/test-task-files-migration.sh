#!/bin/bash
# tests/test-task-files-migration.sh — migrate_task_files.py and the /sync check
# that points at it (specs/per-session-task-files.md AC 5, AC 6).
#
# The migration empties tasks/todo.md of plan blocks and session summaries: every
# open row survives (plan rows in their plan file, every other row in the index
# part of tasks/todo.md), the first line names the pre-migration sha, and a second
# run changes nothing. A branch cut before the migration resolves its conflict with
# `--from <its own todo.md>`.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
PY="$TEST_PYTHON"   # resolved once in tests/lib.sh
MIGRATE="$(under_test .agents/skills/slice/scripts)/migrate_task_files.py"
SYNC_SKILL="$REPO/.agents/skills/sync/SKILL.md"
SYNC_POST="$REPO/.agents/skills/sync/references/post-sync.md"
TIDY_SKILL="$REPO/.claude/skills/tidy/SKILL.md"
REGISTRY="$REPO/.agents/skills/task-registry/scripts"

migrate() {  # <repo> [args...]
  local repo="$1"; shift
  run "$PY" "$MIGRATE" --repo "$repo" "$@"
}

# The detection /sync Step 6.5.1 runs, read from its canonical reference so the
# test and the skill cannot drift apart.
SYNC_CHECK="$(awk '/^### Step 6.5.1/{f=1} f&&/^```bash$/{g=1;next} g&&/^```$/{exit} g' "$SYNC_POST")"
sync_check() { run bash -c "cd \"\$1\" && $SYNC_CHECK" _ "$1"; }

# open_rows_survive <repo> <old todo text file> — every open row of the old file is
# in tasks/todo.md or a plan file; prints the missing ones.
open_rows_survive() {
  "$PY" - "$1" "$2" "$REGISTRY" <<'PYEOF'
import glob, os, sys
repo, old, scripts = sys.argv[1:4]
sys.path.insert(0, scripts)
from registry.index import TaskIndex
index = TaskIndex(old, open(old, encoding="utf-8").read())
new = open(os.path.join(repo, "tasks/todo.md"), encoding="utf-8").read()
new += "".join(open(p, encoding="utf-8").read() for p in glob.glob(os.path.join(repo, "tasks/plans/*.md")))
for row in index.rows:
    if row.task.status not in ("done", "cancelled") and row.raw not in new:
        print(row.raw)
PYEOF
}

R="$(fixture_repo)"
git -C "$R" symbolic-ref HEAD refs/heads/master
mkdir -p "$R/tasks"
cat > "$R/tasks/todo.md" <<'TODO_EOF'
# Tasks

- [ ] Preamble row <!-- task-id: pre.row -->

## Plan: Alpha feature
> Spec: specs/alpha.md
- [ ] Alpha feature <!-- task-id: plan.alpha -->

### Slice 1/2 — First
- [x] First — done
> Handover: landed the first slice.

### Slice 2/2 — Second
- [ ] Second — still open

## Task 1 — a subsection the plan owns
- [ ] Alpha subtask row

## Session Summary — [2026-11-01] [abc1234..def5678]
- Completed: alpha slice 1
- [ ] Open row left under a summary <!-- task-id: summary.row -->

## Plan: a plan with no spec
- [x] Done thing

# Plan: an H1 plan
- [ ] H1 plan row

## Tidy: 2026-11-09
- [ ] Open tidy finding <!-- task-id: tidy.finding -->
- [x] Closed tidy finding

# Fix: a kept section
- [ ] Fix row stays in place

## Deferred — tracked externally
- [ ] Deferred open row
  continued on a second line
- [x] Deferred closed row

## Session Summary — [2026-11-02] [def5678..0a1b2c3]
- Completed: everything else
TODO_EOF
git -C "$R" add -A && git -C "$R" commit -qm "old layout"
OLD="$(fixture_dir)/old.md"; cp "$R/tasks/todo.md" "$OLD"

printf '\n--- /sync reports the old layout ---\n'
assert_contains "$SYNC_CHECK" "tasks/todo.md" "sync: Step 6.5.1 carries a detection command"
sync_check "$R"
assert_contains "$output" "old layout: tasks/todo.md" "sync: the old layout is reported"
assert_prose_contains "$SYNC_POST" 'python3 <this skill>/../slice/scripts/migrate_task_files.py' \
  "sync: the report prints the migration command"
assert_prose_contains "$SYNC_POST" 'never run it' "sync: the migration is never run for the user"

printf '\n--- uncommitted changes refuse ---\n'
printf -- '- [ ] an uncommitted row\n' >> "$R/tasks/todo.md"
migrate "$R"
assert_exit 1 "migrate: uncommitted changes to tasks/todo.md exit 1"
assert_contains "$output" "uncommitted changes" "migrate: the refusal says why"
assert_file_absent "$R/tasks/plans" "migrate: a refusal writes no plan file"
git -C "$R" checkout -q -- tasks/todo.md

printf '\n--- the migration ---\n'
SHA="$(git -C "$R" rev-parse HEAD)"
migrate "$R"
assert_exit 0 "migrate: exits 0"
assert_contains "$output" "$SHA" "migrate: prints the pre-migration sha"
assert_eq "<!-- task files migrated from $SHA -->" "$(head -1 "$R/tasks/todo.md")" \
  "migrate: the first line names the pre-migration sha"
assert_file_not_matches "$R/tasks/todo.md" '^#{1,2} +Plan:' "migrate: tasks/todo.md holds no plan heading"
assert_file_not_matches "$R/tasks/todo.md" '^## Session Summary' "migrate: tasks/todo.md holds no session summary"
assert_file_not_matches "$R/tasks/todo.md" '^## (Tidy|Deferred)' "migrate: the emptied Tidy and Deferred sections are deleted"
assert_eq "" "$(open_rows_survive "$R" "$OLD")" "migrate: every open row of the old file survives"
assert_file_contains "$R/tasks/todo.md" "Open row left under a summary" "migrate: an open row under a summary is lifted"
assert_file_contains "$R/tasks/todo.md" "  continued on a second line" "migrate: a lifted row keeps its continuation line"
assert_file_not_matches "$R/tasks/todo.md" 'Closed tidy finding|Deferred closed row' "migrate: closed rows of a deleted section go with it"
assert_file_contains "$R/tasks/todo.md" "# Fix: a kept section" "migrate: any other section stays in tasks/todo.md"
PRE="$(grep -n 'Preamble row' "$R/tasks/todo.md" | cut -d: -f1)"
LIFT="$(grep -n 'Open row left under a summary' "$R/tasks/todo.md" | cut -d: -f1)"
TIDY="$(grep -n 'Open tidy finding' "$R/tasks/todo.md" | cut -d: -f1)"
FIX="$(grep -n '# Fix: a kept section' "$R/tasks/todo.md" | cut -d: -f1)"
assert_true "migrate: lifted rows land in the index part, after its own rows, in their old order" \
  test "$PRE" -lt "$LIFT" -a "$LIFT" -lt "$TIDY" -a "$TIDY" -lt "$FIX"
assert_file_contains "$R/tasks/plans/alpha.md" "> Handover: landed the first slice." "migrate: a plan keeps its handovers"
assert_file_contains "$R/tasks/plans/alpha.md" "## Task 1 — a subsection the plan owns" "migrate: a plan keeps its own ## subsections"
assert_eq "## Plan: Alpha feature" "$(head -1 "$R/tasks/plans/alpha.md")" "migrate: the plan file starts with its heading"
assert_file_exists "$R/tasks/plans/a-plan-with-no-spec-${SHA:0:7}.md" "migrate: a closed no-spec plan is kept, named by title and sha"
assert_eq "## Plan: an H1 plan" "$(head -1 "$R/tasks/plans/an-h1-plan-${SHA:0:7}.md")" \
  "migrate: an H1 plan block gets the ## Plan: heading"
git -C "$R" add -A && git -C "$R" commit -qm "migrate task files"
run "$PY" "$REPO/.agents/skills/slice/scripts/slice.py" link --plans "$R/tasks/plans"
assert_exit 0 "migrate: the plan directory reads clean through slice.py link --plans"

printf '\n--- a second run changes nothing; /sync and /tidy go quiet ---\n'
migrate "$R"
assert_exit 0 "migrate again: exits 0"
assert_contains "$output" "nothing to migrate" "migrate again: says so"
assert_eq "" "$(git -C "$R" status --porcelain)" "migrate again: the tree is unchanged"
sync_check "$R"
assert_eq "" "$output" "sync: a migrated project is reported nothing"
assert_prose_contains "$TIDY_SKILL" 'A closed plan file in `tasks/plans/` is kept by design and never a finding' \
  "tidy: registers no longer looks for closed plan blocks"
assert_prose_contains "$TIDY_SKILL" 'older than the newest `tasks/history.md` entry' \
  "tidy: registers dates the checkpoint against the newest history entry"

printf '\n--- a branch cut before the migration: --from its own todo.md ---\n'
B="$(fixture_repo)"
git -C "$B" symbolic-ref HEAD refs/heads/master
mkdir -p "$B/tasks"
cp "$OLD" "$B/tasks/todo.md"
git -C "$B" add -A && git -C "$B" commit -qm "old layout"
git -C "$B" checkout -q -b feat/late
cat >> "$B/tasks/todo.md" <<'TODO_EOF'

## Plan: Late feature
> Spec: specs/late.md
- [ ] Late feature <!-- task-id: plan.late -->

### Slice 1/1 — Only
- [ ] Only — the slice

## Session Summary — [2026-12-01] [1234abc..5678def]
- Completed: late work
- [ ] A row the late branch carried forward <!-- task-id: late.row -->
TODO_EOF
git -C "$B" commit -qam "late branch work"
git -C "$B" checkout -q master
"$PY" "$MIGRATE" --repo "$B" >/dev/null
git -C "$B" add -A && git -C "$B" commit -qm "migrate task files"
# The branch brings master in, as a PR branch does before it merges.
git -C "$B" checkout -q feat/late
LATE="$(fixture_dir)/late-todo.md"; cp "$B/tasks/todo.md" "$LATE"
git -C "$B" merge -q --no-edit master >/dev/null 2>&1
assert_eq "tasks/todo.md" "$(git -C "$B" diff --name-only --diff-filter=U)" \
  "from: the pre-migration branch conflicts on tasks/todo.md alone"
git -C "$B" checkout -q --theirs -- tasks/todo.md
migrate "$B" --from "$LATE"
assert_exit 0 "from: exits 0"
assert_file_exists "$B/tasks/plans/late.md" "from: the branch's plan block moves to its plan file"
assert_eq "1" "$(ls "$B/tasks/sessions" | grep -c 'feat-late-1234abc\.md$')" \
  "from: the branch's summary moves to a session file named by date, branch slug and start sha"
assert_file_contains "$B/tasks/todo.md" "A row the late branch carried forward" "from: the branch's new open row is lifted"
assert_eq "1" "$(grep -c 'Preamble row' "$B/tasks/todo.md")" "from: a row master already has is not lifted twice"
assert_contains "$output" "tasks/plans/late.md" "from: names what it wrote"
assert_not_contains "$output" "tasks/plans/alpha.md" "from: a plan the branch did not change is left as master has it"
git -C "$B" add -A && git -C "$B" commit -qm "merge master" >/dev/null
migrate "$B"
assert_contains "$output" "nothing to migrate" "from: re-running the migration on the result changes nothing"
assert_eq "" "$(git -C "$B" status --porcelain)" "from: the merged tree is unchanged by the re-run"

printf '\n--- --from keeps what master changed after the branch was cut ---\n'
# The branch was cut, then master closed a row and a plan slice and migrated.
# The branch only moved the preamble row to [~]. Nothing master closed reopens.
C="$(fixture_repo)"
git -C "$C" symbolic-ref HEAD refs/heads/master
mkdir -p "$C/tasks"
cp "$OLD" "$C/tasks/todo.md"
git -C "$C" add -A && git -C "$C" commit -qm "old layout"
git -C "$C" checkout -q -b feat/flip
sed -i 's/^- \[ \] Preamble row/- [~] Preamble row/' "$C/tasks/todo.md"
printf '\n## Session Summary — [2026-12-02] [aaaa111..bbbb222]\n- Completed: flip\n' >> "$C/tasks/todo.md"
git -C "$C" commit -qam "branch starts the preamble row"
FLIP="$(fixture_dir)/flip-todo.md"; cp "$C/tasks/todo.md" "$FLIP"
git -C "$C" checkout -q master
sed -i -e 's/^- \[ \] Open tidy finding/- [x] Open tidy finding/' \
  -e 's/^- \[ \] Second — still open/- [x] Second — still open/' "$C/tasks/todo.md"
git -C "$C" commit -qam "master closes work"
"$PY" "$MIGRATE" --repo "$C" >/dev/null
git -C "$C" add -A && git -C "$C" commit -qm "migrate task files"
ALPHA_ON_MASTER="$(cat "$C/tasks/plans/alpha.md")"
git -C "$C" checkout -q feat/flip
git -C "$C" merge -q --no-edit master >/dev/null 2>&1
git -C "$C" checkout -q --theirs -- tasks/todo.md
migrate "$C" --from "$FLIP"
assert_exit 0 "from (fork point): exits 0"
assert_eq "$ALPHA_ON_MASTER" "$(cat "$C/tasks/plans/alpha.md")" \
  "from (fork point): a plan only master changed keeps master's version"
assert_eq "1" "$(grep -c 'task-id: pre.row' "$C/tasks/todo.md")" \
  "from (fork point): a row the branch re-boxed is not appended a second time"
assert_not_contains "$(cat "$C/tasks/todo.md")" "Open tidy finding" \
  "from (fork point): a row master closed is not reopened"

printf '\n--- --from refuses a plan both sides changed ---\n'
git -C "$C" merge --abort
git -C "$C" checkout -q -- .
sed -i 's/^- \[ \] Second — still open/- [~] Second — still open/' "$C/tasks/todo.md"
git -C "$C" commit -qam "branch starts the second slice"
cp "$C/tasks/todo.md" "$FLIP"
git -C "$C" merge -q --no-edit master >/dev/null 2>&1
git -C "$C" checkout -q --theirs -- tasks/todo.md
migrate "$C" --from "$FLIP"
assert_exit 1 "from (both sides): exits 1"
assert_contains "$output" "tasks/plans/alpha.md: changed on both sides" "from (both sides): names the plan"
assert_eq "$ALPHA_ON_MASTER" "$(cat "$C/tasks/plans/alpha.md")" "from (both sides): nothing is written"

printf '\n--- --from after the merge commit is refused ---\n'
git -C "$C" merge --abort
git -C "$C" merge -q --no-edit -X theirs master >/dev/null 2>&1
migrate "$C" --from "$FLIP"
assert_exit 1 "from (committed): exits 1"
assert_contains "$output" "run --from while the merge is in progress" "from (committed): says when to run it"

printf '\n--- --from refuses a new plan whose file master already wrote ---\n'
git -C "$C" checkout -q master
printf '## Plan: Beta on master\n> Spec: specs/beta.md\n- [ ] Beta <!-- task-id: plan.beta -->\n> Handover: master work\n' > "$C/tasks/plans/beta.md"
git -C "$C" add -A && git -C "$C" commit -qm "master slices beta"
git -C "$C" checkout -q -b feat/beta "$(git -C "$C" log --format=%H --grep='^old layout$' master)"
printf '\n## Plan: Beta on the branch\n> Spec: specs/beta.md\n- [ ] Beta again <!-- task-id: plan.beta2 -->\n' >> "$C/tasks/todo.md"
git -C "$C" commit -qam "branch slices beta too"
cp "$C/tasks/todo.md" "$FLIP"
git -C "$C" merge -q --no-edit master >/dev/null 2>&1
git -C "$C" checkout -q --theirs -- tasks/todo.md
migrate "$C" --from "$FLIP"
assert_exit 1 "from (new plan, taken name): exits 1"
assert_contains "$output" "tasks/plans/beta.md: changed on both sides" "from (new plan, taken name): names the plan"
assert_file_contains "$C/tasks/plans/beta.md" "master work" "from (new plan, taken name): master's plan file is kept"

printf '\n--- a plan at the top of the file, and a spec name that is not kebab-case ---\n'
T="$(fixture_repo)"; mkdir -p "$T/tasks"
printf '# Plan: Top\n> Spec: specs/API_v2.md\n\n- [ ] top row <!-- task-id: top.one -->\n' > "$T/tasks/todo.md"
git -C "$T" add -A && git -C "$T" commit -qm "old layout"
migrate "$T"
assert_exit 0 "migrate (top plan): exits 0"
assert_file_not_matches "$T/tasks/todo.md" '^#{1,2} +Plan:' "migrate (top plan): an H1 plan opening the file is moved, not kept as its title"
assert_file_contains "$T/tasks/plans/API_v2.md" "top row" "migrate (spec name): the plan file keeps the spec's file name, as /slice names it"

finish
