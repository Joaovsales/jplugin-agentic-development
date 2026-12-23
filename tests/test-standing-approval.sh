#!/bin/bash
# tests/test-standing-approval.sh — one approval across retries and handoffs
# (specs/standing-approval.md, issue #467).
#
# WHY THIS EXISTS
#
# Sessions kept asking the person again on every retry, fresh context and
# resume, because skill text asked: /debug waited for confirmation, /checkpoint
# asked y/n to commit, /refresh filed chat-only instructions as open questions.
# The fix is one stop list (.agents/references/asking-the-person.md) and the
# person's words carried as `> Owner:` lines in the plan. These pins keep the
# re-asks out and the citations in. Prose contracts: a green run means the
# files say it; evals/standing-approval/ shows a session behaves that way.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

REF="$(under_test .agents/references/asking-the-person.md)"
BUILD="$(under_test .agents/skills/build/SKILL.md)"
DEBUG="$(under_test .agents/skills/debug/SKILL.md)"
VERIFY="$(under_test .agents/skills/verify-evidence/SKILL.md)"
REFRESH="$(under_test .agents/skills/refresh/SKILL.md)"
CHECKPOINT="$(under_test .agents/skills/checkpoint/SKILL.md)"
PLANBLOCK="$(under_test .agents/skills/slice/references/plan-block.md)"
RECONCILE="$(under_test .agents/skills/wrap-up-session/references/spec-reconcile.md)"
SLICE_PY="$(under_test .agents/skills/slice/scripts/slice.py)"

flat() { tr -d '\r' < "$1" | tr '\n' ' ' | tr -s ' '; }

# The spec's word measure (test-lean-build-skill.sh): a token is a word when it
# holds a printable ASCII character.
count_words() {
  "$TEST_PYTHON" -c 'import re, sys
print(sum(1 for p in sys.argv[1:] for w in open(p, encoding="utf-8").read().split() if re.search("[!-~]", w)))' "$@"
}

# --- AC5: the reference: one rule, then its five examples ---------------------
assert_file_exists "$REF" "AC5: asking-the-person.md exists"
words="$(count_words "$REF")"
assert_true "AC5: asking-the-person.md is under 250 words ($words)" test "$words" -lt 250
R="$(flat "$REF")"
RULE='Ask before a step the run cannot undo, or one only the person can decide'
assert_contains "$R" "$RULE" "AC5: the reference states the reversibility rule"
rule_line="$(grep -n "$RULE" "$REF" | head -1 | cut -d: -f1)"
first_item="$(grep -nE '^1\. ' "$REF" | head -1 | cut -d: -f1)"
assert_true "AC5: the rule comes before the examples" test "${rule_line:-999}" -lt "${first_item:-0}"
assert_true "AC5: the reference lists exactly five examples" \
  test "$(grep -cE '^[1-9]\. ' "$REF")" -eq 5
for item in 'paid spend' 'credentials, private data or media' 'destructive or outward' 'scope: the evidence faults the spec' "person's limit"; do
  assert_contains "$R" "$item" "AC5: the stop list names: $item"
done
assert_contains "$R" 'Judge an unlisted step by the rule' "AC5: an unlisted step is judged by the rule"
assert_contains "$R" 'Harness approvals come first: an `> Owner:` line never answers or lifts one' \
  "D9: the harness's own approvals come first; an Owner line never lifts them"

# --- AC5: each skill cites the reference --------------------------------------
for f in "$BUILD" "$DEBUG" "$VERIFY" "$REFRESH" "$CHECKPOINT"; do
  assert_file_contains "$f" '../../references/asking-the-person.md' "AC5: $(basename "$(dirname "$f")") cites asking-the-person.md"
done

# --- AC5: the re-asks are gone ------------------------------------------------
assert_file_not_matches "$CHECKPOINT" '\(y/n\)' "AC5: /checkpoint asks no (y/n)"
assert_file_not_matches "$CHECKPOINT" 'Commit the checkpoint now' "AC5: /checkpoint does not ask to commit"
assert_file_contains "$CHECKPOINT" 'Commit it without asking' "AC5: /checkpoint commits without asking"
assert_file_not_matches "$DEBUG" '[Ww]ait for confirmation' "AC5: /debug Phase 0.5 does not wait for confirmation"
PRELUDE="$(section_body "$DEBUG" '## Phase 0.5 — Root-Cause Prelude (MANDATORY before any Edit)' | tr '\n' ' ' | tr -s ' ')"
assert_contains "$PRELUDE" 'pick a branch, name the disconfirming evidence and proceed' \
  "AC5: /debug Phase 0.5 picks, names the disconfirming evidence and proceeds"
STEP2="$(section_body "$REFRESH" '### 2. Confirm durable state' | tr '\n' ' ' | tr -s ' ')"
assert_contains "$STEP2" 'write it now as an `> Owner:` line' "AC5: /refresh writes chat-only instructions as Owner lines"
assert_not_contains "$STEP2" 'append it to `tasks/checkpoint.md` now (Open Questions' \
  "AC5: /refresh no longer files instructions under Open Questions"
build_words="$(count_words "$BUILD")"
assert_true "AC5: /build stays within 3,500 words ($build_words)" test "$build_words" -le 3500

# --- AC3: every continuation reads Owner lines; the newest wins ----------------
assert_contains "$(flat "$BUILD")" 'reads the plan'"'"'s `> Owner:` lines first' "AC3: /build reads Owner lines first"
RESUME="$(section_body "$REFRESH" '### 3. Hand off to a fresh context')"
assert_contains "$RESUME" '`> Owner:` lines; do not ask them again' "AC3: /refresh's resume obeys Owner lines"
assert_contains "$(flat "$CHECKPOINT")" '`> Owner:` lines and the `## Owner` section; do not ask them again' \
  "AC3: /checkpoint's resume obeys Owner lines"
assert_contains "$R" 'the newest wins, even over a Decisions row' "AC3: the newest Owner line wins, over a Decisions row too"
assert_contains "$R" 'Only an `> Owner:` line naming a listed step approves it; the plan, the spec or a broad grant never does' \
  "AC2: a listed step the plan names still waits for the person"
PB="$(flat "$PLANBLOCK")"
assert_contains "$PB" '`> Owner: "<the person'"'"'s words>" | <YYYY-MM-DD> | supersedes <…>`' "AC3: plan-block.md defines the Owner line"
assert_contains "$PB" '`/slice` keeps every `> Owner:` line when it replaces a block in place' "AC3: /slice keeps Owner lines on replacement"
RC="$(flat "$RECONCILE")"
assert_contains "$RC" 'An `> Owner:` line in the completed plan whose `supersedes` names a § Decisions row' \
  "AC3: spec reconciliation reads superseding Owner lines"
assert_contains "$RC" 'source `user`' "AC3: the copied row's source is user"
assert_contains "$RC" 'the newest line in its chain' "AC3: a retraction of a superseding line wins at reconciliation too"

# --- AC4: failed evidence is append-only --------------------------------------
assert_contains "$R" 'never edit or remove `> Tried:` or `> Handover:` lines or e2e-log entries' \
  "AC4: the reference makes Tried, Handover and e2e-log entries append-only"
assert_contains "$R" 'Delete a `> Blocked:` line only when an `> Owner:` line grants its `needs:`' \
  "AC4: a Blocked line is deleted only on an Owner grant"
assert_contains "$PB" 'an `> Owner:` line granting what `needs:` names' "AC4: plan-block.md lets an Owner grant unblock a slice"
# No skill or reference tells a session to edit, replace or remove an earlier
# Tried or Handover line (a line that says never to is the rule, not a breach).
rewrites="$(grep -rniE '(edit|remove|delete|replace|rewrite|prune|drop)[^.]{0,60}`> (Tried|Handover):' \
  .agents/skills .agents/references | grep -viE 'never|not |no ' || true)"
assert_eq "" "$rewrites" "AC4: no skill text edits or removes a Tried or Handover line"

# --- An Owner line is not a state: slice.py reads a plan that carries one -------
d="$(fixture_dir)"
mkdir -p "$d/specs" "$d/tasks/plans"
cat > "$d/specs/demo.md" <<'EOF'
---
implementation_paths:
  - src/**
---
# Spec: demo

## Build Order

| # | Slice | Delivers | Surface | Blocked by | ACs | Test first | Verify | Size |
|---|-------|----------|---------|------------|-----|------------|--------|------|
| 1 | only | it | `src/a.py` | — | 1 | — | `true` | 1 file |
EOF
cat > "$d/tasks/plans/demo.md" <<'EOF'
## Plan: demo
> Spec: specs/demo.md
> Issue: #1
> Owner: "you can run the browser checks" | 2026-12-23 | supersedes none

### Slice 1/1 — only
- [ ] only — it
EOF
run bash -c 'cd "$1" && "$2" "$3" ready --plan tasks/plans/demo.md --spec specs/demo.md' _ "$d" "$TEST_PYTHON" "$SLICE_PY"
assert_exit 0 "AC3: slice.py ready accepts a plan with an Owner line"
assert_contains "$output" 'ready: 1 only' "AC3: an Owner line does not block or hide the slice"

finish
