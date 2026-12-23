#!/bin/bash
# tests/test-routine-step-ledger.sh — the gate ledger survives as a convention (AC9).
#
# specs/category-routines.md deletes 923 LOC of routing policy but deliberately
# KEEPS one thing the deleted design produced: materialized step rows.
#
# Pipeline #93 shipped green with /quality-gate and the pre-push reviewers never
# having run — "not by decision, by omission". Human PR review is a real backstop
# for bad code and no backstop at all for an ABSENT gate, because an absent gate
# leaves nothing in the diff a human reads. What fixed it was not the radius
# tripwire; it was a row on disk that had to carry `skip: <reason>`.
#
# So this test pins the sink: the PR body, where the reviewer sees the rows, and
# where the omission that caused #93 was invisible.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

CONTRACT=".agents/skills/wrap-up-session/references/unattended.md"

for tree in .agents; do
  skill="$tree/skills/wrap-up-session/SKILL.md"

  # --- the step list's one home: the PR body -------------------------------
  step2="$(awk '/^### Task register/{f=1;next} f&&/^##/{exit} f' "$skill")"
  # The rule itself lives in references/unattended.md; the skill points at it.
  rows="$(awk '/^## Step ledger/{f=1;next} f&&/^## /{exit} f' "$CONTRACT" | tr -s '[:space:]' ' ')"
  assert_contains "$step2" "Step ledger" \
    "AC9: $tree § Task register points at the contract's step-ledger rule"
  assert_contains "$rows" "step list into the PR body" \
    "AC9: $tree Step 2 writes the routine's step list into the PR body"
  assert_contains "$rows" "skip:" \
    "AC9: $tree Step 2 retains a skipped row carrying its reason"

  # --- sink 2: the PR body ---------------------------------------------------
  pr="$(awk '/^### The Pull Request/{f=1;next} f&&/^###? /{exit} f' "$skill")"
  assert_contains "$pr" "step list" \
    "AC9: $tree the PR body carries the executed step list"
  assert_contains "$rows" "skip: <reason>" \
    "AC9: $tree the PR body retains skipped rows with reasons"

  # --- the rule that makes the ledger worth anything -------------------------
  assert_prose_contains "$CONTRACT" "Silent omission" \
    "AC9: $tree names silent omission as the thing that is never allowed"
  assert_prose_contains "$CONTRACT" "retained" \
    "AC9: $tree states a skipped row is retained rather than deleted"

  # A row that is merely deleted when its step does not run is worse than no
  # ledger: it reads as a routine that never had that gate.
  assert_prose_contains "$CONTRACT" "never deleted" \
    "AC9: $tree forbids deleting a skipped row"

  # --- the ledger lives in the PR body; the report has no Routine line --------
  # specs/routine-agnostic.md D19: wrap-up reads no branch, so it has no routine to name.
  done_report="$(awk '/^## Done/{f=1} f&&/^## Claude Code Enhancements/{exit} f' "$skill")"
  assert_not_contains "$done_report" "- Routine:" \
    "routine-agnostic D19: $tree the Done report carries no Routine line"
done

# --- the contract is the other half of the convention ------------------------
assert_file_matches "$CONTRACT" '^## Step ledger' \
  "AC9: the contract has a Step ledger section the skill can cite"
assert_prose_contains "$CONTRACT" "keeps its row" \
  "AC9: the contract states a step that could not run keeps its row"
assert_prose_contains "$CONTRACT" 'one row per mandatory step, and nowhere else' \
  "AC9: the contract names the PR body as the step list's home"
# specs/wrap-up-check-in-recap.md AC2: wrap-up writes no session file any more.
for f in "$CONTRACT" ".agents/skills/wrap-up-session/SKILL.md"; do
  assert_file_not_matches "$f" 'tasks/sessions/' \
    "wrap-up-check-in-recap AC2: $f sends nothing to a session file"
done

# --- the two artifacts agree on the marker -----------------------------------
# One literal token, so a routine emits it and a reviewer greps it. Two spellings
# would make the ledger unsearchable, which is the same failure as not writing it.
for f in "$CONTRACT" ".agents/skills/wrap-up-session/SKILL.md"; do
  assert_file_contains "$f" 'skip: <reason>' \
    "AC9: $f uses the single literal marker skip: <reason>"
done


# --- sweep and tidy keep their ledger in the host checklist (tracker-owned-index AC8, D5) ---
for f in .agents/skills/sweep/SKILL.md .claude/skills/tidy/SKILL.md; do
  assert_prose_contains "$f" "host's own checklist" "AC8: $f keeps its step ledger in the host's own checklist"
  assert_file_not_matches "$f" '^- Write the \*\*step ledger\*\* rows into|## (Sweep|Tidy): <' \
    "AC8: $f writes no ledger block into a file"
done

finish
