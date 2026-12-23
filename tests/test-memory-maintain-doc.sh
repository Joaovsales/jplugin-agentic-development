# tests/test-memory-maintain-doc.sh — P4 Reflector-lite split,
# retargeted at the typed learning store (M3).
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

A=".agents/skills/memory-maintain/SKILL.md"

for f in "$A"; do
  assert_file_contains "$f" "Run it on demand" "on demand: $f runs when asked, not every wrap-up"
  assert_file_not_matches "$f" 'Light pass|Heavy pass|route-lane|--force' \
    "on demand: $f carries no session-count gate and no legacy lane migration"
  assert_file_contains "$f" "tasks/solutions" "M3: $f sweeps the typed store"
  assert_file_contains "$f" "needs_review" "M3: $f resolves needs_review documents"
  assert_file_contains "$f" "Contradicted" "M3: $f handles contradicted documents"
done
assert_file_not_contains .agents/skills/wrap-up-session/SKILL.md "/memory-maintain" \
  "on demand: /wrap-up-session no longer runs the sweep"

# --- Merge test: same lesson, same track, the rule /learn writes by ----------
# The heading Phase 2 cites is read from /learn itself, so renaming it fails
# here instead of leaving a dead pointer (#168).
step3=$(tr -d '\r' < .agents/skills/learn/SKILL.md | sed -n 's/^### \(3\. Update Before.*\)$/\1/p')
assert_eq "3. Update Before You Add" "$step3" \
  "merge test: /learn carries the heading Phase 2 cites"
phase2=$(awk '/^## Phase 2/{p=1} /^## Phase 3/{p=0} p' "$A" | tr -s '[:space:]' ' ')
assert_contains "$phase2" "\`/learn\` § *$step3* applies at write time" \
  "merge test: Phase 2 merges by /learn's write-time rule"
assert_contains "$phase2" "same lesson on the same track" \
  "merge test: Phase 2 merges only a same-track pair that teaches the same lesson"
assert_contains "$phase2" "on the other track is cross-linked, never merged" \
  "merge test: Phase 2 never merges across tracks"

# --- Cautions pass (docs/audits/2026-12-prompt-audit.md, Part 2 item 5) -------
# Cautions pile up in carried notes and the model follows them closely. The pass
# removes the ones whose reason is gone, makes absolute rules carry scope and
# reason, and never prunes a confirmation step for a risky or irreversible action.
MM=.agents/skills/memory-maintain/SKILL.md
assert_file_contains "$MM" "## Phase 3.5 — Cautions" "cautions: /memory-maintain has a cautions pass"
assert_file_contains "$MM" "Not a \`needs_review\` flag: Phase 1" "cautions: an unsure caution is surfaced in the output, not flagged with a field Phase 1 clears"
for token in "**Reason gone**" "**Reason holds**" "scope and its reason" "is never pruned" "irreversible action"; do
  assert_prose_contains "$MM" "$token" "cautions: the pass says '$token'"
done
assert_prose_contains "$MM" "Cautions: [N removed, N rewritten with scope and reason, N flagged]" \
  "cautions: the output reports the pass"
assert_prose_contains .agents/skills/learn/SKILL.md "is written with its scope and its reason" \
  "cautions: /learn writes a caution with its scope and reason"

# The confirmation invariant guards every phase, not just the cautions pass:
# Phase 1 and Phase 3 archive, Phase 2 merges, Phase 4 prunes
# the glossary, and each ran before Phase 3.5 could protect the step.
CONFIRM="$(section_body "$MM" "## Confirmation steps survive every phase" '^## ' | tr -s '[:space:]' ' ')"
_mm_heads="$(grep -nE '^## (Confirmation steps survive every phase|Phase 0 )' "$MM" | cut -d: -f1 | tr '\n' ' ')"
case "$_mm_heads" in
  *" "*[0-9]*) set -- $_mm_heads; [ "$1" -lt "$2" ] && pass "confirmations: the rule precedes every phase" || fail "confirmations: the rule precedes every phase" ;;
  *) fail "confirmations: the rule precedes every phase" ;;
esac
for needle in "outlives every phase below" "**Never archived or deleted.**" "Phase 1 finds it ungroundable, Phase 3 finds it stale" \
  "**Carried through every merge.** A merge copies the confirmation verbatim into the document it keeps before the sibling is deleted" \
  "never narrows the actions or situations that trigger the confirmation" "never adds an exception the original did not grant" \
  "When unsure whether a line is such a confirmation, treat it as one."; do
  assert_contains "$CONFIRM" "$needle" "confirmations: the every-phase rule says '$needle'"
done
assert_prose_contains "$MM" "never delete — unless it carries a confirmation step" "confirmations: Phase 1 keeps an ungroundable document that carries one"
assert_prose_contains "$MM" "every confirmation step included, is fully absorbed" "confirmations: Phase 2 deletes a sibling only after its confirmations move"
assert_prose_contains "$MM" "except one that carries a confirmation step, which stays" "confirmations: Phase 3 never archives one"

finish
