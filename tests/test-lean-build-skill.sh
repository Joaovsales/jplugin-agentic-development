#!/bin/bash
# tests/test-lean-build-skill.sh — /build reads as the common run, and the
# cases a typical build never meets live in reference files read only when
# they occur (specs/lean-build-skill.md).
#
# WHY THIS EXISTS
#
# The disposition table in the spec is the contract: a kept behaviour stays in
# SKILL.md, a moved one is in the file the table names and not in SKILL.md,
# a deleted one is in neither. These are prose contracts: a green run means the
# files say it, not that an agent obeyed them.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

SKILL="$(under_test .agents/skills/build/SKILL.md)"
REFS="$(dirname "$SKILL")/references"
FLAT="$(flatten "$SKILL")"
PD="$REFS/parallel-dispatch.md"
RESUME="$REFS/resume.md"
ROUTINE="$REFS/routine-branches.md"
PLANBLOCK="$(under_test .agents/skills/slice/references/plan-block.md)"

# --- AC2: three new reference files, each holding its moved text --------------
for f in "$PD" "$RESUME" "$ROUTINE"; do
  assert_true "AC2: $(basename "$f") exists" test -f "$f"
done
for heading in '## Parallel Dispatch Assessment' '## Delegation prompt must include' \
               '## Role-based context injection' '## Sub-Agent Failure'; do
  assert_file_contains "$PD" "$heading" "AC2: parallel-dispatch.md keeps the heading '$heading'"
done
for token in 'isolation: "worktree"' 'Run the affected-test command **centrally, once**' \
             'Disjoint slices dispatch in parallel: multiple Agent tool calls in one message' \
             '§ *Pi Dispatch* and § *Codex Dispatch*' '[SURFACE] +<path>' '`[ARCHITECTURE]` + `[PROTECTION]`'; do
  assert_prose_contains "$PD" "$token" "AC2: parallel-dispatch.md holds '$token'"
done
assert_prose_contains "$RESUME" "':(exclude)tasks/'" "AC2: resume.md holds the crash-resume diff"
for token in '`verification-blocked` with `reproduction-state=reproduced`' 'Canonical unattended escalation owner' \
             'practical obstacle'; do
  assert_prose_contains "$ROUTINE" "$token" "AC2: routine-branches.md holds '$token'"
done
assert_prose_contains "$PLANBLOCK" "is one **implicit slice** whose surface is the spec's \`implementation_paths\`" \
  "AC2: plan-block.md holds the implicit slice"
for token in 'each `TDD:` row is marked `[x]` as it passes' 'an unfinished slice writes `unfinished: <rows>`' \
             'a header `[x]` with a `[ ]` child row is the forbidden state' 'the build report counts nested rows'; do
  assert_prose_contains "$PLANBLOCK" "$token" "AC2: plan-block.md's /build legacy row holds '$token'"
done

# --- AC2: moved text is not in SKILL.md --------------------------------------
for token in 'isolation: "worktree"' '**Resuming a crashed slice.**' "':(exclude)tasks/'" \
             'Delegation prompt must include**' 'Role-based context injection from' \
             'reproduction-state=reproduced' 'Canonical unattended escalation owner' \
             'whose surface is the spec'"'"'s `implementation_paths`' 'Phase 6 counts nested'; do
  assert_not_contains "$FLAT" "$token" "AC2: SKILL.md no longer holds '$token'"
done
assert_file_not_matches "$SKILL" 'routine/fix/.*(verification-blocked|escalation owner)' \
  "AC2: SKILL.md holds no routine-branch step"
assert_file_not_matches "$SKILL" '^#+ *Parallel Dispatch Assessment' "AC2: SKILL.md has no Parallel Dispatch Assessment section"

# --- AC2: SKILL.md names each conditional reference with its condition -------
assert_contains "$FLAT" 'references/parallel-dispatch.md` when `slice.py ready` names two or more disjoint slices' \
  "AC2: SKILL.md names parallel-dispatch.md with its condition"
assert_contains "$FLAT" "references/resume.md\` when an open slice header's last \`> Dispatched:\` line has no \`returned\`" \
  "AC2: SKILL.md names resume.md with its condition"
assert_contains "$FLAT" 'On a `routine/fix/` branch, read `<this skill>/references/routine-branches.md`' \
  "AC2: SKILL.md names routine-branches.md with its condition"
assert_contains "$FLAT" 'For UI work' "AC2: SKILL.md names the UI condition"
assert_contains "$FLAT" 'references/design-stack-gates.md' "AC2: SKILL.md names design-stack-gates.md"
assert_contains "$FLAT" '`> Candidates: <N>`' "AC2: SKILL.md names the candidates condition"
assert_contains "$FLAT" 'references/candidates.md' "AC2: SKILL.md names candidates.md"

# --- AC2: citations follow their text ----------------------------------------
assert_prose_contains "$(under_test .agents/references/review-dispatch-contract.md)" \
  "§ *Delegation prompt must include* in \`/build\`'s \`references/parallel-dispatch.md\`" \
  "AC2: review-dispatch-contract.md cites the delegation prompt in parallel-dispatch.md"

finish
