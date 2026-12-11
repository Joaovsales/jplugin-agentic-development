#!/bin/bash
# tests/test-how-why-skills.sh — contract for the vendored pstack /how and /why.
#
# Both skills are adapted from pstack (cursor/plugins) with the smallest change
# that makes them run in this harness. Upstream slimmed both to a SKILL.md alone
# (#495): /how is one explainer sub-agent, /why one paragraph answered inline.
# Four things are pinned:
#
#   1. FIDELITY — each skill is a SKILL.md alone; no reference file survives.
#   2. HARNESS — no Cursor-only mechanism survives in SKILL.md (the models rule
#      file, the Task tool's subagent types and readonly flag, the mcps/
#      directory); /how's one dispatch names this harness's Ceiling tier.
#   3. ROUTING — the investigate lane reaches both as optional steps, so /go can
#      pick one while the lane's chain stays empty; that needs the Skill tool to
#      accept them, hence `disable-model-invocation: false`.
#   4. PROVENANCE — the MIT notice travels with each skill, and the import is
#      registered for upstream-drift checks.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

REVISION=8b41f6814e682e6c9614ab8537724a0dc72bdc3a
MIT_LICENSE_BLOB=6b5400237fdf6545be0b8fae370d6f2fcff8fb25
HOW=.agents/skills/how
WHY=.agents/skills/why
LANE=.agents/skills/task-registry/lanes/investigate.md

frontmatter() {
  awk 'NR == 1 && /^---$/ { fm = 1; next } fm && /^---$/ { exit } fm { print }' "$1" 2>/dev/null
}

# --- 1. fidelity: a SKILL.md alone ------------------------------------------
for skill in "$HOW" "$WHY"; do
  assert_file_absent "$skill/references" "HowWhy: $skill carries no references/ (upstream dropped them)"
done
assert_file_contains "$WHY/SKILL.md" 'Answer from the record, not the code' \
  "HowWhy: why keeps upstream's one-paragraph body"

# --- 2. harness: frontmatter and dispatch ------------------------------------
for skill in how why; do
  f=".agents/skills/$skill/SKILL.md"
  fm="$(frontmatter "$f")"
  assert_contains "$fm" "name: $skill" "HowWhy: $skill frontmatter names the skill"
  assert_contains "$fm" "disable-model-invocation: false" \
    "HowWhy: $skill is model-invocable, so /go's investigate lane can run it"
  assert_contains "$fm" "harness: universal" "HowWhy: $skill registers for every harness"
  for cursorism in 'pstack-models.mdc' 'generalPurpose' 'readonly' 'grok-' 'Task tool' 'mcps/'; do
    assert_file_not_matches "$f" "$cursorism" \
      "HowWhy: $skill carries no Cursor-only '$cursorism'"
  done
  assert_file_contains "$f" "## Provenance" "HowWhy: $skill states its provenance"
  assert_file_contains "$f" "$REVISION" "HowWhy: $skill pins the adapted revision"
done

# The one explainer is the strongest model available (Ceiling: no model passed).
assert_file_contains "$HOW/SKILL.md" "<this skill>/../../references/model-routing.md" \
  "HowWhy: how routes its dispatch through the model-routing tiers"
assert_prose_contains "$HOW/SKILL.md" 'the `general-purpose` agent on Claude Code, and pass no `model`' \
  "HowWhy: how explainer runs at Ceiling tier"
assert_prose_contains "$HOW/SKILL.md" 'On Codex, spawn the managed `code-reviewer` role as the Ceiling explainer' \
  "HowWhy: how uses a Ceiling Codex explainer"
assert_file_not_matches "$WHY/SKILL.md" 'model:' "HowWhy: why spawns nothing, so it names no model"
for skill in "$HOW" "$WHY"; do
  assert_file_not_matches "$skill/SKILL.md" 'gpt-[0-9]' \
    "HowWhy: $skill keeps Codex model IDs out of skill prose"
done

# --- 3. routing: the investigate lane offers both -----------------------------
assert_file_matches "$LANE" '^[0-9]+\. `/how <ref>` .* — optional$' \
  "HowWhy: investigate offers /how as an optional step"
assert_file_matches "$LANE" '^[0-9]+\. `/why <ref>` .* — optional$' \
  "HowWhy: investigate offers /why as an optional step"
assert_prose_contains ".agents/skills/go/SKILL.md" '`/how`, `/why`' \
  "HowWhy: /go lists /how and /why among the skills it calls"

# --- 4. provenance -----------------------------------------------------------
for skill in how why; do
  lic=".agents/skills/$skill/LICENSE.pstack"
  assert_eq "$MIT_LICENSE_BLOB" "$(git hash-object "$lic" 2>/dev/null)" \
    "HowWhy: $lic is the reviewed MIT text exactly"
  assert_file_contains THIRD_PARTY_NOTICES.md "pstack/skills/$skill/SKILL.md" \
    "HowWhy: notices name upstream $skill"
  assert_file_contains .github/upstreams.json "pstack/skills/$skill" \
    "HowWhy: registry watches upstream $skill for drift"
done
assert_file_contains .github/upstreams.json '"id": "pstack-how-why"' \
  "HowWhy: the import has its own drift-registry entry"
assert_file_contains .github/upstreams.json "$REVISION" \
  "HowWhy: the registry pins the adapted revision"

finish
