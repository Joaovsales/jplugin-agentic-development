#!/bin/bash
# tests/test-task-files-merge.sh — two branches that each run a full plan →
# build → wrap-up cycle merge into master with no conflict
# (specs/per-session-task-files.md AC 1).
#
# Each branch does what the skills do to the task files: `/slice` writes
# tasks/plans/<feature>.md, `/build` links its feature row through
# `/task-registry upsert`, adds a deferral with `upsert --plan`, closes the slice
# with a handover, and `/wrap-up-session` records the run in
# tasks/runs/<branch-slug>-<base sha>.json. `git merge-tree` is
# GitHub's mergeability answer when no merge driver is configured, so the test
# also asserts that no `.gitattributes` `merge=` attribute matches these paths.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
PY="$TEST_PYTHON"   # resolved once in tests/lib.sh
REGISTRY="$(under_test .agents/skills/task-registry/scripts)/task-registry.py"
SLICE="$(under_test .agents/skills/slice/scripts)/slice.py"

M="$(fixture_repo)"
git -C "$M" symbolic-ref HEAD refs/heads/master
mkdir -p "$M/docs" "$M/specs" "$M/tasks/plans" "$M/tasks/runs"
printf '# Tracking\n\n```ini\n[tracker]\nprovider = local\n```\n' > "$M/docs/task-tracking.md"
printf '# Tasks\n\n- [ ] A row that belongs to no plan <!-- task-id: loose.row -->\n' > "$M/tasks/todo.md"
: > "$M/tasks/plans/.gitkeep"
: > "$M/tasks/runs/.gitkeep"
git -C "$M" add -A && git -C "$M" commit -qm base

# branch_slug <branch> — lowercased, every run outside [a-z0-9] one `-` (the spec's Inputs).
branch_slug() { printf '%s' "$1" | tr 'A-Z' 'a-z' | sed -E 's/[^a-z0-9]+/-/g'; }

# full_cycle <branch> <feature> — one plan → build → wrap-up cycle on <branch>.
full_cycle() {
  local branch="$1" feature="$2" start plan
  git -C "$M" checkout -q -b "$branch" master
  start="$(git -C "$M" rev-parse --short=7 HEAD)"
  plan="tasks/plans/$feature.md"

  # /slice: the spec, and its plan file with one feature row.
  mkdir -p "$M/specs"
  printf -- '---\nimplementation_paths:\n  - src/%s.py\n---\n# Spec: %s\n' "$feature" "$feature" > "$M/specs/$feature.md"
  printf '## Plan: %s\n> Spec: specs/%s.md\n- [ ] %s <!-- task-id: plan.%s -->\n\n### Slice 1/1 — only\n- [ ] only — the slice\n' \
    "$feature" "$feature" "$feature" "$feature" > "$M/$plan"
  git -C "$M" add -A && git -C "$M" commit -qm "plan $feature"

  # /build: link the feature row, add a deferral to the active plan, close the slice.
  "$PY" "$REGISTRY" upsert "plan.$feature" --repo "$M" --spec "specs/$feature.md" --title "$feature" --apply >/dev/null 2>&1 \
    || fail "full cycle: the feature upsert failed on $branch"
  "$PY" "$REGISTRY" upsert "$feature.deferral" --repo "$M" --title "Deferred from $feature" --plan "$plan" --apply >/dev/null 2>&1 \
    || fail "full cycle: the deferral upsert --plan failed on $branch"
  mkdir -p "$M/src" && echo "print('$feature')" > "$M/src/$feature.py"
  sed -i 's/^- \[ \] only — the slice$/- [x] only — the slice\n> Handover: landed the slice./' "$M/$plan"
  git -C "$M" add -A && git -C "$M" commit -qm "build $feature"

  # /wrap-up-session: the run record, one file per run.
  printf '{"run_id": "%s-%s", "feature": "%s"}\n' "$(branch_slug "$branch")" "$start" "$feature" \
    > "$M/tasks/runs/$(branch_slug "$branch")-$start.json"
  git -C "$M" add -A && git -C "$M" commit -qm "wrap up $feature"
  git -C "$M" checkout -q master
}

full_cycle feat/alpha alpha
full_cycle feat/beta beta

printf '\n--- both full cycles add rows only in their own files ---\n'
assert_eq "$(git -C "$M" show master:tasks/todo.md)" "$(git -C "$M" show feat/alpha:tasks/todo.md)" \
  "merge: a full cycle leaves tasks/todo.md as master has it"
assert_contains "$(git -C "$M" show feat/alpha:tasks/plans/alpha.md)" "task-id: alpha.deferral" \
  "merge: the deferral lands in the active plan file"
assert_contains "$(git -C "$M" show feat/beta:tasks/plans/beta.md)" "tasks/details/" \
  "merge: the feature row is linked in its plan file"

printf '\n--- git merge-tree: no conflict, either order ---\n'
run git -C "$M" merge-tree --write-tree master feat/alpha
assert_exit 0 "merge-tree: alpha onto master is clean"
git -C "$M" merge -q --no-edit feat/alpha
run git -C "$M" merge-tree --write-tree master feat/beta
assert_exit 0 "merge-tree: beta onto master-with-alpha is clean"
git -C "$M" merge -q --no-edit feat/beta
assert_eq "2" "$(ls "$M/tasks/runs" | grep -c '\.json$')" "merge: both run records survive"
run "$PY" "$SLICE" link --plans "$M/tasks/plans"
assert_exit 0 "merge: the merged plan directory reads clean"

printf '\n--- declared GitHub: pending records from two branches merge clean (tracker-owned-index AC3) ---\n'
G="$(fixture_repo)"
git -C "$G" symbolic-ref HEAD refs/heads/master
git -C "$G" remote add origin https://github.com/fixture-owner/fixture-repo.git
mkdir -p "$G/docs" "$G/bin" "$G/ghdata" "$G/tasks/plans"
printf '# Tracking\n\n```ini\n[tracker]\nprovider = github\nrepository = fixture-owner/fixture-repo\n```\n' > "$G/docs/task-tracking.md"
cp "$REPO/tests/fixtures/task-registry/gh" "$G/bin/gh" && chmod +x "$G/bin/gh"
cp "$REPO/tests/fixtures/task-registry/labels.json" "$REPO/tests/fixtures/task-registry/issues.json" "$G/ghdata/"
printf 'bin/\nghdata/\n' > "$G/.gitignore"
: > "$G/tasks/plans/.gitkeep"
git -C "$G" add -A && git -C "$G" commit -qm base
for side in alpha beta; do
  git -C "$G" checkout -q -b "pending/$side" master
  (cd "$G" && PATH="$G/bin:$PATH" GH_MOCK_DIR="$G/ghdata" "$PY" "$REGISTRY" upsert "pending.$side" --repo "$G" \
    --title "Pending from $side" --apply >/dev/null 2>&1) || fail "declared GitHub: the pending upsert failed on $side"
  git -C "$G" add -A && git -C "$G" commit -qm "record $side"
  git -C "$G" checkout -q master
done
assert_eq "" "$(git -C "$G" ls-tree -r --name-only pending/alpha -- tasks/todo.md)" \
  "declared GitHub: a pending upsert writes no tasks/todo.md"
assert_eq "tasks/details/pending.alpha.md" "$(git -C "$G" diff --name-only master pending/alpha | grep -v '^tasks/plans/')" \
  "declared GitHub: a pending task is its details file alone"
git -C "$G" merge -q --no-edit pending/alpha
run git -C "$G" merge-tree --write-tree master pending/beta
assert_exit 0 "declared GitHub: the second branch's pending record merges clean"

printf '\n--- no merge driver hides a conflict GitHub would see ---\n'
for path in tasks/todo.md tasks/plans/x.md tasks/runs/x.json; do
  attr="$(git -C "$REPO" check-attr merge -- "$path")"
  assert_eq "$path: merge: unspecified" "$attr" "gitattributes: no merge= attribute matches $path"
done

finish
