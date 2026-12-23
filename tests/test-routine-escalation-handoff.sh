#!/bin/bash
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

for tree in .agents; do
  debug="$tree/skills/debug/SKILL.md"
  verify="$tree/skills/verify-evidence/SKILL.md"
  wrap="$tree/skills/wrap-up-session/SKILL.md"
  prompt="$tree/skills/task-registry/routine-prompts/fix.md"

  assert_file_matches "$debug" '^### Canonical unattended escalation owner' \
    "AC2: $tree/debug defines one escalation owner"
  assert_eq "1" "$(grep -c 'task-registry.py escalate' "$debug" || true)" \
    "AC2: $tree/debug states the escalation command once"
  # Each stop routes to the owner: no reproduction (prelude, Phase 1), no
  # automated test (Phase 2), a verification that cannot start (Phase 3).
  for phase in '## Phase 0.5' '## Phase 1' '## Phase 2' '## Phase 3'; do
    assert_contains "$(section_body "$debug" "$phase")" 'Canonical unattended escalation owner' \
      "AC2: $tree/debug's $phase names the escalation owner"
  done
  assert_prose_contains "$debug" "Reproduction confirmed" \
    "AC1: $tree/debug retains the reproduced path"
  assert_prose_contains "$debug" "continue to Phase 2" \
    "AC1: $tree/debug continues when work is progressable"

  phase3="$(section_body "$debug" '## Phase 3')"
  assert_contains "$phase3" "practical obstacle" \
    "AC2: $tree/debug's Phase 3 distinguishes an execution blocker from a regression"
  assert_contains "$phase3" 'verification-blocked` with `reproduction-state=reproduced' \
    "AC2: $tree/debug's Phase 3 preserves confirmed reproduction in a valid escalation pair"
  assert_contains "$phase3" "fails its assertion stays a regression" \
    "AC2: $tree/debug's Phase 3 keeps a failing assertion in the repair loop"
  assert_prose_contains "$verify" "structured blocked outcome" \
    "AC2: $tree/verify returns blocked evidence to its caller"
  assert_prose_contains "$verify" "must not invoke" \
    "AC9: $tree/verify does not create a second escalation"
  routines="$tree/skills/wrap-up-session/references/routines.md"
  assert_prose_contains "$wrap" "Fix-escalation terminal" \
    "AC9: $tree/wrap-up points at the fix-escalation terminal"
  assert_prose_contains "$routines" "investigation escalation" \
    "AC9: $tree/wrap-up recognizes the no-PR escalation terminal"
  assert_prose_contains "$routines" "Do not run the terminal PR assertion" \
    "AC9: $tree/wrap-up does not replace the escalation result with a PR assertion"
  assert_prose_contains "$routines" "structured blocked outcome" \
    "AC9: $tree/wrap-up routes its own blocked E2E result to the canonical owner"
  assert_prose_contains "$routines" "do not offer acknowledgement" \
    "AC9: $tree/wrap-up cannot acknowledge past a fix-routine verification blocker"

  assert_contains "$(cat "$prompt")" "task-registry escalate" \
    "AC2: $tree/fix prompt names the canonical escalation command"
  lines="$(wc -l < "$prompt" | tr -d ' ')"
  [ "$lines" -lt 25 ]; assert_eq "0" "$?" \
    "AC13: $tree/fix prompt remains under 25 lines"
done

contract=.agents/skills/wrap-up-session/references/routines.md
assert_prose_contains "$contract" "investigation escalation" \
  "AC9: routine contract records the fix-only no-PR terminal"
assert_prose_contains "$contract" "exactly once" \
  "AC9: routine contract assigns one escalation owner"
assert_prose_contains .agents/skills/sweep/SKILL.md "human re-triage clears the hold" \
  "AC13: producers retain held tasks instead of replacing them"

for spec in specs/sweep-routines.md specs/category-routines.md specs/workflow-routing.md; do
  assert_prose_contains "$spec" "needs-investigation" \
    "AC13: $spec reflects the rollout hold"
done

finish
