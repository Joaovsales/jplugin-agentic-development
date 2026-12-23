#!/bin/bash
# tests/test-task-index-retire.sh — `task-registry retire-index` turns a declared
# GitHub project's tasks/todo.md into issues and pending records without losing an
# open row (specs/tracker-owned-index.md AC6).
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
CLI="$(under_test .agents/skills/task-registry/scripts)/task-registry.py"
PY="$TEST_PYTHON"   # resolved once in tests/lib.sh

R="$(fixture_repo)"
mkdir -p "$R/docs" "$R/tasks/details" "$R/bin" "$R/ghdata"
printf '# Tracking\n\n```ini\n[tracker]\nprovider = github\nrepository = fixture-owner/fixture-repo\n```\n' > "$R/docs/task-tracking.md"
cp "$REPO/tests/fixtures/task-registry/gh" "$R/bin/gh" && chmod +x "$R/bin/gh"
cp "$REPO/tests/fixtures/task-registry/labels.json" "$REPO/tests/fixtures/task-registry/issues.json" "$R/ghdata/"
git -C "$R" remote add origin https://github.com/fixture-owner/fixture-repo.git
printf 'bin/\nghdata/\ngh.log\n' > "$R/.gitignore"
cat > "$R/tasks/todo.md" <<'TODO'
# Tasks

- [ ] Morph live grid recipe <!-- task-id: recipe.morph-live-grid --> — ship it ([#42](https://github.com/fixture-owner/fixture-repo/issues/42))
- [ ] Colour LUT loader <!-- task-id: recipe.color-lut --> — the crash ([#43](https://github.com/fixture-owner/fixture-repo/issues/43))
- [ ] A local task <!-- task-id: local.one --> — kept locally ([local.one](tasks/details/local.one.md))
- [ ] A plain row nobody filed
- [ ] Reopened work <!-- task-id: drift.one --> — open row, done record ([drift.one](tasks/details/drift.one.md))
- [x] A finished task <!-- task-id: done.one --> — shipped ([done.one](tasks/details/done.one.md))

## Lane: fix — an old goal
<!-- go lane=fix chain=debug date=2026-12-01 -->
1. step
TODO
printf '# A local task\n\n<!-- task-registry:begin -->\ntask-id: local.one\nkind: task\n<!-- task-registry:end -->\n\n- status: open\n' \
  > "$R/tasks/details/local.one.md"
printf '# A finished task\n\n<!-- task-registry:begin -->\ntask-id: done.one\nkind: task\n<!-- task-registry:end -->\n\n- status: done\n' \
  > "$R/tasks/details/done.one.md"
printf '# Reopened work\n\n<!-- task-registry:begin -->\ntask-id: drift.one\nkind: task\n<!-- task-registry:end -->\n\n- status: done\n' \
  > "$R/tasks/details/drift.one.md"
git -C "$R" add -A && git -C "$R" commit -qm base
SHA="$(git -C "$R" rev-parse --short HEAD)"
cp "$R/tasks/details/done.one.md" "$R/history.before"

retire() { run sh -c 'cd "$1" && shift && PATH="$PWD/bin:$PATH" GH_MOCK_DIR="$PWD/ghdata" GH_MOCK_LOG="$PWD/gh.log" exec "$@"' sh "$R" "$PY" "$CLI" retire-index --repo "$R" "$@"; }

printf '\n--- dry run: the report, and nothing written ---\n'
retire
assert_exit 0 "retire-index: the dry run exits 0"
assert_contains "$output" "issue: recipe.morph-live-grid is open as github:42; row dropped" "retire-index (AC6): an open linked row is reported"
assert_contains "$output" "drift: recipe.color-lut row open, github:43 closed" "retire-index (AC6): a row whose issue is closed is reported as drift"
assert_contains "$output" "kept: local.one pending record tasks/details/local.one.md" "retire-index (AC6): a local row keeps its pending record"
assert_contains "$output" "would write: task.a-plain-row-nobody-filed pending record" "retire-index (AC6): a plain row gets a pending record"
assert_contains "$output" "would reopen: drift.one record status done -> open" "retire-index (AC6): an open row whose record says done reopens the record"
assert_contains "$output" "git show $SHA:tasks/todo.md" "retire-index (AC6): the pre-retirement sha is printed"
assert_file_exists "$R/tasks/todo.md" "retire-index: the dry run deletes nothing"
assert_file_absent "$R/tasks/details/task.a-plain-row-nobody-filed.md" "retire-index: the dry run writes nothing"

printf '\n--- --apply: the file goes, every open row survives ---\n'
retire --apply
assert_exit 0 "retire-index --apply exits 0"
assert_file_absent "$R/tasks/todo.md" "retire-index (AC6): --apply deletes tasks/todo.md"
assert_file_exists "$R/tasks/details/local.one.md" "retire-index (AC6): the local row's pending record stays"
assert_file_exists "$R/tasks/details/task.a-plain-row-nobody-filed.md" "retire-index (AC6): the plain row's pending record is written"
assert_eq "$(cat "$R/history.before")" "$(cat "$R/tasks/details/done.one.md")" "retire-index (AC6): a history record is untouched"
# The tracker doc's § Reading work command for unpublished tasks.
assert_eq "3" "$(grep -lE '^- status: (open|in_progress|blocked)$' "$R"/tasks/details/*.md | wc -l | tr -d ' ')" \
  "retire-index (AC6): the local, plain and reopened rows are the pending records"
assert_file_contains "$R/tasks/details/drift.one.md" "status: open" "retire-index (AC6): the open row's record is reopened, so its work survives"

printf '\n--- a second run, and the preconditions ---\n'
retire --apply
assert_exit 0 "retire-index: a second run exits 0"
assert_contains "$output" "nothing to do" "retire-index: a second run has nothing to do"

L="$(fixture_repo)"
mkdir -p "$L/docs" "$L/tasks"
printf '# Tracking\n\n```ini\n[tracker]\nprovider = local\n```\n' > "$L/docs/task-tracking.md"
printf '# Tasks\n\n- [ ] row <!-- task-id: a.b -->\n' > "$L/tasks/todo.md"
git -C "$L" add -A && git -C "$L" commit -qm base
run "$PY" "$CLI" retire-index --repo "$L" --apply
assert_exit 2 "retire-index: a project without a declared GitHub provider is refused"
assert_file_exists "$L/tasks/todo.md" "retire-index: a refused run keeps the file"

D="$(fixture_repo)"
mkdir -p "$D/docs" "$D/tasks"
cp "$R/docs/task-tracking.md" "$D/docs/"
printf '# Tasks\n' > "$D/tasks/todo.md"
git -C "$D" add -A && git -C "$D" commit -qm base
printf -- '- [ ] uncommitted <!-- task-id: c.d -->\n' >> "$D/tasks/todo.md"
run "$PY" "$CLI" retire-index --repo "$D" --apply
assert_exit 2 "retire-index: an uncommitted tasks/todo.md is refused"
assert_contains "$output" "uncommitted changes" "retire-index: the refusal names the uncommitted change"

printf '\n--- this repository retired its own index (AC10) ---\n'
assert_file_absent "$REPO/tasks/todo.md" "retire-index (AC10): this repository declares GitHub and keeps no tasks/todo.md"

finish
