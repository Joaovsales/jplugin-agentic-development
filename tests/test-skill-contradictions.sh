#!/bin/bash
# tests/test-skill-contradictions.sh — instructions that once contradicted each
# other in ways that changed behaviour (#564) say one thing now.
#
# /tdd's loop said a test that passes at once means investigate, while its
# red-flag list said delete the code. /receive-review and html-presentation
# stopped to ask in unattended runs, where nobody answers.
. "$(dirname "$0")/lib.sh"

TDD="$(under_test .agents/skills/tdd/SKILL.md)"
REVIEW="$(under_test .agents/skills/receive-review/SKILL.md)"
HTML="$(under_test .agents/skills/html-presentation/SKILL.md)"

# --- /tdd: one instruction for a test that passes immediately ---------------
assert_prose_contains "$TDD" "It passes at once: the test is wrong or the behaviour exists; investigate before going on." \
  "tdd: a test that passes at once means investigate"
assert_file_not_matches "$TDD" 'passes immediately' \
  "tdd: the red-flag list no longer sends a passing test to delete-and-restart"

# --- /build reads plan rows from tasks/plans/, never tasks/todo.md ----------
GO="$(under_test .agents/skills/go/SKILL.md)"
CANDIDATES="$(under_test .agents/skills/build/references/candidates.md)"
QG="$(under_test .agents/skills/quality-gate/SKILL.md)"
SLICE="$(under_test .agents/skills/slice/scripts/slice.py)"
assert_file_not_matches "$GO" '`/build` executes every' \
  "go: the no-checkbox rule is not justified by /build reading tasks/todo.md"
assert_file_not_matches "$CANDIDATES" 'under its heading in `tasks/todo.md`' \
  "build candidates: a slice opts in inside its plan file"
assert_file_not_matches "$QG" 'tasks in tasks/todo.md are done' \
  "quality-gate: the description names the plan file"
assert_file_not_matches "$SLICE" 'default="tasks/todo.md"|`## Plan:` block in `tasks/todo.md`' \
  "slice.py: neither the docstring nor --index points at tasks/todo.md"

# --- unattended runs never wait on an answer --------------------------------
assert_prose_contains "$REVIEW" "In an unattended run (the \`babysit\` lane, a routine, \`/yolo\`) nobody will answer." \
  "receive-review: names the unattended case"
assert_file_contains "$REVIEW" "[AMBIGUITY]" \
  "receive-review: an unclear item yields an [AMBIGUITY] line"
assert_file_not_matches "$REVIEW" 'STOP — do not implement|Should I investigate or proceed\?' \
  "receive-review: no unconditional stop-and-ask"
assert_prose_contains "$HTML" "In an unattended run nobody will answer: pick the most likely takeaway" \
  "html-presentation: picks a takeaway when unattended"
assert_file_contains "$HTML" "[AMBIGUITY]" \
  "html-presentation: emits an [AMBIGUITY] line when unattended"
assert_file_not_matches "$HTML" 'the input is incomplete — ask for it\.$' \
  "html-presentation: the Constraints list carries the unattended branch too"

finish
