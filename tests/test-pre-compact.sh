# tests/test-pre-compact.sh — P1 PreCompact flush hook.
. "$(dirname "$0")/lib.sh"

HOOK="$(under_test .agents/hooks/pre-compact.sh)"

# precompact <repo> <trigger> — run the hook with <repo> as cwd, the way Claude
# Code does: hook input as JSON on stdin.
precompact() {
  run bash -c 'cd "$1" && printf "{\"trigger\":\"%s\"}" "$2" | bash "$3"' _ "$1" "$2" "$HOOK"
}

# --- Case 1: seeded todo.md, dirty tree, custom branch ---
tmp1="$(fixture_repo)"
git -C "$tmp1" checkout -q -b feature-x
mkdir -p "$tmp1/tasks"
printf '[~] TDD: in-progress thing -> do it\n[ ] TDD: pending thing -> later\n' > "$tmp1/tasks/todo.md"
mkdir -p "$tmp1/tasks/plans"
printf '## Plan: demo\n> Spec: specs/demo.md\n\n### Slice 1/1 — only\n- [ ] only — the plan slice\n' > "$tmp1/tasks/plans/demo.md"
printf '## Plan: old\n> Spec: specs/old.md\n\n### Slice 1/1 — only\n- [x] only — closed\n' > "$tmp1/tasks/plans/old.md"
echo scratch > "$tmp1/scratch.txt"
precompact "$tmp1" auto
cp1="$tmp1/tasks/checkpoint.md"
assert_exit 0 "P1: pre-compact exits 0 on success"
assert_file_exists "$cp1" "P1: checkpoint.md created"
assert_file_contains "$cp1" "feature-x" "P1: checkpoint records git branch"
assert_file_contains "$cp1" "Checkpoint —" "P1: checkpoint has timestamp header"
assert_file_contains "$cp1" "in-progress thing" "P1: checkpoint records [~] item"
assert_file_contains "$cp1" "pending thing" "P1: checkpoint records [ ] item"
assert_file_contains "$cp1" "specs/demo.md" "P1: checkpoint records the active plan's spec"
assert_file_not_matches "$cp1" 'specs/old\.md' "P1: a closed plan's spec is never the active spec"
assert_file_contains "$cp1" "tasks/plans/demo.md" "P1: checkpoint names the active plan file"
assert_file_contains "$cp1" "only — the plan slice" "P1: checkpoint records the active plan's open rows"
assert_file_contains "$cp1" "tasks/solutions" "M3: resume steps point at the typed store"
assert_file_not_matches "$cp1" 'tasks/memory\.md' "M3: checkpoint no longer references tasks/memory.md"

# --- Case 2: no todo.md -> git-only state, no crash ---
tmp2="$(fixture_repo)"
precompact "$tmp2" manual
cp2="$tmp2/tasks/checkpoint.md"
assert_exit 0 "P1: pre-compact exits 0 when tasks/todo.md absent"
assert_file_contains "$cp2" "no tasks/todo.md" "P1: git-only checkpoint notes missing todo"

# --- Case 3: slice.py refuses -> the checkpoint says so, never "(none)" ---
tmp3="$(fixture_dir)/not-a-repo"
mkdir -p "$tmp3/tasks/plans"
printf '## Plan: demo\n> Spec: specs/demo.md\n\n### Slice 1/1 — only\n- [ ] only — open\n' > "$tmp3/tasks/plans/demo.md"
printf '## Plan: other\n\n### Slice 1/1 — only\n- [ ] only — open\n' > "$tmp3/tasks/plans/other.md"
precompact "$tmp3" auto
assert_exit 0 "P1: pre-compact exits 0 when the active plan cannot be decided"
assert_file_contains "$tmp3/tasks/checkpoint.md" "(unknown: slice:" "P1: a refusal is written into the checkpoint, not swallowed into no plan"

# --- Case 4: the flush keeps the person's `> Owner:` lines of the checkpoint it replaces ---
tmp4="$(fixture_repo)"
mkdir -p "$tmp4/tasks"
printf '# Checkpoint — old\n\n## Owner\n> Owner: "no paid calls" | 2026-12-20 | supersedes none\n> Owner: "you can run the browser checks" | 2026-12-21 | supersedes none\n' > "$tmp4/tasks/checkpoint.md"
precompact "$tmp4" auto
cp4="$tmp4/tasks/checkpoint.md"
assert_exit 0 "AC4: pre-compact exits 0 when the checkpoint holds Owner lines"
assert_file_contains "$cp4" '> Owner: "no paid calls" | 2026-12-20 | supersedes none' "AC4: the first Owner line survives the flush"
assert_file_contains "$cp4" '> Owner: "you can run the browser checks" | 2026-12-21' "AC4: the second Owner line survives the flush"
assert_file_contains "$cp4" "## Owner" "AC4: the kept lines sit under ## Owner"
assert_file_not_matches "$cp4" 'Checkpoint — old' "AC4: the rest of the old checkpoint is replaced"
# A second flush keeps them again rather than losing them on the next overwrite.
precompact "$tmp4" auto
assert_true "AC4: a second flush keeps exactly one copy of each Owner line" \
  test "$(grep -c '^> Owner:' "$cp4")" -eq 2
assert_file_not_matches "$cp1" '^## Owner' "AC4: a checkpoint with no Owner lines gets no Owner section"
# Another branch's flush drops them: they were given for other work.
git -C "$tmp4" checkout -q -b other-work
precompact "$tmp4" auto
assert_file_not_matches "$cp4" '^> Owner:' "AC4: a flush on another branch drops the Owner lines"

# --- no file index: the snapshot points at the tracker doc and calls nothing (tracker-owned-index AC5) ---
tmp5="$(fixture_repo)"
mkdir -p "$tmp5/nogh"
printf '#!/bin/sh\necho called >> "%s/nogh/called"\nexit 1\n' "$tmp5" > "$tmp5/nogh/gh" && chmod +x "$tmp5/nogh/gh"
run bash -c 'cd "$1" && PATH="$1/nogh:$PATH" bash "$2" </dev/null' _ "$tmp5" "$HOOK"
assert_exit 0 "no file index (AC5): pre-compact exits 0"
assert_file_contains "$tmp5/tasks/checkpoint.md" "(no tasks/todo.md — read open work as docs/task-tracking.md § Reading work says)" \
  "no file index (AC5): the snapshot points at the tracker doc"
assert_file_absent "$tmp5/nogh/called" "no file index (AC5): the flush makes no gh call"

finish
