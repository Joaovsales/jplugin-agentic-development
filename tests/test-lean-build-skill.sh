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
PLANBLOCK="$(under_test .agents/skills/slice/references/plan-block.md)"

# --- AC2: two new reference files, each holding its moved text ----------------
for f in "$PD" "$RESUME"; do
  assert_true "AC2: $(basename "$f") exists" test -f "$f"
done
# routine-branches.md was deleted: no lane runs /build on a routine/fix/ branch
# (specs/debug-owns-bug-fixes.md AC1).
assert_false "AC1: routine-branches.md is gone" -- test -e "$REFS/routine-branches.md"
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
assert_file_not_matches "$SKILL" 'routine/fix/' "AC1: SKILL.md names no routine/fix/ branch"
assert_file_not_matches "$SKILL" '/debug' "AC1: SKILL.md names no /debug"
assert_contains "$(section_body "$SKILL" '## Phase 1.5')" 'STOPS the build and reports the maintainer'"'"'s evidence.' \
  "AC1: Phase 1.5 stops on a blocked map with no branch exception"
assert_contains "$FLAT" '**STOP** and run `/plan` first' "AC1: pre-flight still stops and names /plan"
assert_file_not_matches "$SKILL" '^#+ *Parallel Dispatch Assessment' "AC2: SKILL.md has no Parallel Dispatch Assessment section"

# --- AC2: SKILL.md names each conditional reference with its condition -------
assert_contains "$FLAT" 'references/parallel-dispatch.md` when `slice.py ready` names two or more disjoint slices' \
  "AC2: SKILL.md names parallel-dispatch.md with its condition"
assert_contains "$FLAT" "references/resume.md\` when an open slice header's last \`> Dispatched:\` line has no \`returned\`" \
  "AC2: SKILL.md names resume.md with its condition"
assert_contains "$FLAT" 'For UI work' "AC2: SKILL.md names the UI condition"
assert_contains "$FLAT" 'references/design-stack-gates.md' "AC2: SKILL.md names design-stack-gates.md"
assert_contains "$FLAT" '`> Candidates: <N>`' "AC2: SKILL.md names the candidates condition"
assert_contains "$FLAT" 'references/candidates.md' "AC2: SKILL.md names candidates.md"

# --- AC2: citations follow their text ----------------------------------------
assert_prose_contains "$(under_test .agents/references/review-dispatch-contract.md)" \
  "§ *Delegation prompt must include* in \`/build\`'s \`references/parallel-dispatch.md\`" \
  "AC2: review-dispatch-contract.md cites the delegation prompt in parallel-dispatch.md"

# --- AC3: every kept row is in SKILL.md ---------------------------------------
for token in 'STOP** and run `/plan` first' 'references/design-stack-gates.md' 'slice.py link --plan' \
             'Only `unlinked <id>` runs one upsert' 'Pass `--approve` only when a person started the build' \
             'the build continues on both' 'Load `tasks/project-context.md`' 'batch.py mode baseline' \
             '**base SHA**' '**green baseline**' 'Affected tests: <command with {base}>' \
             '| `logic` |' '| `integration` |' '| `user-facing` |' 'E2E walkthrough via `/verify-evidence --scope e2e`' \
             '**Wait once.**' '<this skill>/../../references/waiting.md' 'it is a wait, not an attempt' \
             '**slice header**' 'slice.py ready --plan' 'waits: <n> <name> on blocked <m>' \
             '**Who implements a slice.**' 'gate-integrity.py --snapshot' '> Dispatched: attempt <k>' \
             'blockquote (every `>` line) of each slice this one is blocked by' '`> [AMBIGUITY] …`' \
             '**A blocked exit ends the slice.**' 'names the test that exercises it' '`stalled:`' \
             '**An attempt** is one hypothesis' '> Tried: <hypothesis>' '**Each failure has an owner**' \
             'slice.py check --spec' 'slice_outcome.py --agent' 'gate-integrity.py --base <gate-base>' \
             '> Handover: landed' '`unfinished: <AC ids>`' '**Task-boundary checkpoint**' 'through `/task-registry`' \
             '/maintain-verification-skill --scope changed' '`Lint: <command>` and `Typecheck: <command>`' \
             'Phase 2: 3D and video gates' 'Run `/quality-gate` on every file this build changed' \
             'in at most three rounds' 'repeats the previous round' '`> [AMBIGUITY]`' '**do not block**' \
             'tasks/backlog.md' '**Spec gap found late**' '**Build tool missing**'; do
  assert_contains "$FLAT" "$token" "AC3: SKILL.md keeps '$token'"
done
for heading in '## Step 0.5 — Isolation' '## Pre-Flight Checks' '## Phase 1 — Slice Execution (TDD Loop)' \
               '### Step 1 — Implement the Slice' '### Step 2 — Per-Slice Spec Compliance Check (inline, no agent)' \
               '### Step 3 — Fix Failures' '### Slice Close' '## Phase 1.5 — Changed Verification Map' \
               '## Phase 2 — Affected-Test Validation' '## Phase 3 — Quality Gate' \
               '## Phase 4 — Spec Validation (Persistence Loop)' '## Phase 4.5 — Ambiguity Batch Review' \
               '## Phase 5 — Backlog Update' '## Phase 6 — Build Report' '## When the evidence stops changing'; do
  assert_file_matches "$SKILL" "^${heading//(/\\(}" "AC3: SKILL.md keeps the heading '$heading'"
done
# A deleted row is in neither SKILL.md nor a reference file.
ALL="$(cat "$SKILL" "$REFS"/*.md | tr -d '\r' | tr '\n' ' ' | tr -s ' ')"
for token in 'CACHED_SUITE_MAX_WAIT_SECONDS' '⚠ Ambiguities resolved during build' 'Grep `tasks/solutions/` frontmatter'; do
  assert_not_contains "$ALL" "$token" "AC3: the deleted '$token' is in neither SKILL.md nor a reference"
done

# --- AC4: the report lists its contents; the two proofs stay -----------------
for token in 'BUILD COMPLETE' 'Forbidden completion patterns' 'Required persistence proofs' 'Files on disk (persistence proof)'; do
  assert_not_contains "$FLAT" "$token" "AC4: SKILL.md has no '$token'"
done
REPORT="$(section_body "$SKILL" '## Phase 6 — Build Report')"
for token in '1. What is unfinished or blocked, first' "2. Each slice's \`> Outcome:\` line" '3. Test totals from the last real run' \
             '4. The evidence for each acceptance criterion' '5. The git state, including that nothing was pushed' \
             '6. The next step' 'run_ledger.py record' 'confirm every `[x]` slice header has its `> Handover:` and an `> Outcome:` with `slice_result=True`'; do
  assert_contains "$REPORT" "$token" "AC4: the report section holds '$token'"
done
RULES="$(section_body "$SKILL" '## Rules without a condition')"
for token in '1. A slice header is marked `[x]` only after `slice_outcome.py` exits 0 and the handover is written.' \
             '2. A test is not deleted, skipped or weakened to pass; `GATE_TAMPERED` stops the slice.' \
             '3. A slice edits only its Surface, and reports a file outside it as a `[SURFACE]` line.' \
             '4. Exit 3 from `cached-suite.sh` means no test ran.' \
             '5. Tracker writes go through `/task-registry`.' '6. `/build` does not push.'; do
  assert_contains "$RULES" "$token" "AC4: the unconditional rules state '$token'"
done
assert_false "AC4: there are exactly six unconditional rules" -- bash -c "printf '%s' \"\$1\" | grep -q '7\\. '" _ "$RULES"

# --- AC5: the word limits ------------------------------------------------------
# The spec's measure is GNU `wc -w` in the C locale: a whitespace-separated token
# is a word when it holds a printable ASCII character, so a standalone `§` or `—`
# is not. Counted here in Python, because uutils `wc` (Ubuntu 26.04 runners)
# counts every token and would move the limit with the host.
count_words() {
  "$TEST_PYTHON" -c 'import re, sys
print(sum(1 for p in sys.argv[1:] for w in open(p, encoding="utf-8").read().split() if re.search("[!-~]", w)))' "$@"
}
words="$(count_words "$SKILL")"
assert_true "AC5: SKILL.md is at most 3,500 words ($words)" test "$words" -le 3500
total="$(count_words "$SKILL" "$REFS"/*.md)"
assert_true "AC5: SKILL.md plus references is at most 9,600 words ($total)" test "$total" -le 9600

# --- AC7: a worktree by default, two signals to stay put ----------------------
ISO="$(section_body "$SKILL" '## Step 0.5 — Isolation')"
for token in '`/build` runs in a git worktree' 'git rev-parse --path-format=absolute --git-dir' '--git-common-dir' \
             'print different paths' '`CLAUDE_CODE_REMOTE` is set' 'Do not use a bare `git worktree add`' \
             '**skips** those tests and reports green' 'git stash push --include-untracked --' '`git stash pop`' \
             'tracked or not' '`specs/<feature>.plan.html`' 'bootstrap-worktree.sh'; do
  assert_contains "$ISO" "$token" "AC7: Step 0.5 says '$token'"
done
for token in 'Enter a worktree if ANY of these hold' 'Otherwise stay in the clone' 'more than 6 open tasks' \
             'regenerates committed fixtures' 'What a worktree does and does not buy you'; do
  assert_not_contains "$FLAT" "$token" "AC7: SKILL.md no longer lists '$token'"
done
for f in .agents/skills/yolo/SKILL.md .agents/skills/auto-push/SKILL.md; do
  assert_file_not_matches "$f" 'Step 0.5 treats this as a decision' "AC7: $f no longer calls /build's isolation a decision"
done
assert_prose_contains tests/fixtures/build-eval/README.md 'builds in the second entry of `git worktree list`' \
  "AC7: the runbook says where a worktree-default candidate builds"
assert_false "AC7: no hook enforces the worktree default (decision 2)" -- grep -rlq 'EnterWorktree\|bootstrap-worktree' .agents/hooks

finish
