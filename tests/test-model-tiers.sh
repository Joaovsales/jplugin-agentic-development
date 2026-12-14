#!/bin/bash
# tests/test-model-tiers.sh — the `ceiling` tier must stay un-pinned.
#
# `ceiling` means "omit the model override so the sub-agent inherits the session
# model". The three highest-stakes review roles resolve to it, and the whole point
# is that they run at whatever capability the user is paying for: pin one to a
# concrete model and an Opus session silently gets a Sonnet reviewer.
#
# That regression is invisible at runtime — the review still runs and still
# reports findings, just from a weaker model — so it needs a mechanical guard
# rather than a convention. A single re-added `model: sonnet` line is enough to
# reintroduce it, which is exactly the smallest falsifiable unit to pin.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"
ROUTING=.agents/references/model-routing.md
under_test .agents/references/model-routing.md >/dev/null

CEILING_AGENTS="code-reviewer security-reviewer software-design-expert-review critic"

# Reviewer-tier personas that MUST keep their Claude-side pin. This is the mirror
# of the ceiling assertion and it guards a real, already-observed regression: the
# `.agents/` -> `.claude/` parity copy is a plain `cp`, and the canonical tree is
# model-agnostic by contract, so copying over a Claude-only `model:` line drops it
# silently. Parity tests cannot catch it -- the `cp` is what made the two files
# identical. Pin the line itself.
PINNED_AGENTS="context-document-optimizer:sonnet"

# --- 1. Ceiling agents carry no model pin in the Claude Code tree -------------
# assert_file_not_matches covers both failure modes this used to hand-roll: a
# missing file and a present pin. It also treats a missing file as a failure
# rather than a skip, which is what the hand-rolled version did.
for agent in $CEILING_AGENTS; do
  assert_file_not_matches ".claude/agents/$agent.md" '^model:' \
    "ModelTier: $agent inherits the session model (no pin)"
done

# --- 1b. Reviewer-tier agents keep their Claude-side model pin ----------------
for entry in $PINNED_AGENTS; do
  agent="${entry%%:*}"; want="${entry##*:}"
  f=".claude/agents/$agent.md"
  assert_file_contains "$f" "model: $want" \
    "ModelTier: $agent keeps its Claude-side 'model: $want' pin (not a ceiling role)"
done

# --- 2. Canonical agent tree stays model-agnostic ----------------------------
# Also covered by test-agents.sh; asserted here so this guard reads as a complete
# statement of the tier contract rather than depending on a sibling file.
for f in .agents/agents/*.md; do
  [ -f "$f" ] || continue
  case "$(basename "$f")" in README.md) continue ;; esac
  assert_file_not_matches "$f" '^model:' \
    "ModelTier: canonical $(basename "$f") is model-agnostic"
done

# --- 3. Non-ceiling agents still resolve to a tier ---------------------------
# Guards the opposite mistake: stripping every pin, which would silently promote
# cheap roles to the session model and inflate cost.
# The [ -f ] guard is kept deliberately: `scout-unused` names no real file, so
# this loop skips absent personas rather than failing on them — unlike section 1,
# where every named agent must exist.
for agent in builder scout-unused; do
  f=".claude/agents/$agent.md"
  [ -f "$f" ] || continue
  assert_file_matches "$f" '^model:' \
    "ModelTier: non-ceiling $agent still pins a tier model"
done

# --- 4. The tier contract is documented where agents are routed --------------
assert_file_contains "$ROUTING" "| Ceiling |" \
  "ModelTier: model-routing.md Model Routing has a Ceiling row"
assert_file_contains "$ROUTING" "omit the model override" \
  "ModelTier: model-routing.md defines ceiling as omitting the override"
assert_prose_contains "$ROUTING" 'config/agent-policy.toml' \
  "ModelTier: Codex provider model mapping lives in policy"
assert_prose_contains "$ROUTING" 'managed `explorer` role' \
  "ModelTier: Codex code reconnaissance names the explorer role"
assert_prose_contains "$ROUTING" 'managed `scout` role' \
  "ModelTier: Codex MCP investigation names the scout role"
assert_prose_contains "$ROUTING" 'global model default' \
  "ModelTier: routing warns against a default that caps Ceiling roles"
assert_file_not_matches "$ROUTING" 'gpt-[0-9]' \
  "ModelTier: routing reference keeps Codex model IDs in policy"
for f in .agents/skills/build/SKILL.md; do
  assert_file_contains "$f" "Ceiling-tier agents take no \`model\` at all" \
    "ModelTier: $f states the ceiling dispatch rule"
done
for f in .agents/skills/plan/SKILL.md; do
  assert_file_contains "$f" "ceiling" \
    "ModelTier: $f defers to the ceiling tier"
done

# --- 5. Ceiling roles are not pinned in any routing table -------------------
# A table row that gives a ceiling agent a concrete Claude Code model reintroduces
# the cap in documentation even when the agent file is clean.
for f in "$ROUTING"; do
  for agent in $CEILING_AGENTS; do
    pinned_rows="$(grep -E "^\|.*\`$agent\`" "$f" | grep -E '`(sonnet|haiku|opus)`' || true)"
    if [ -n "$pinned_rows" ]; then
      fail "ModelTier: $f routes $agent to a concrete model" "$pinned_rows"
    else
      pass "ModelTier: $f does not pin $agent in a table"
    fi
  done
done

# --- 5b. One routing table ------------------------------------------------------
# A second copy of the tier table drifts (build once routed a Reviewer-tier agent
# to `haiku`). The skills that delegate point at model-routing.md § Tiers instead.
for f in .agents/skills/build/SKILL.md .agents/skills/yolo/SKILL.md .agents/skills/auto-push/SKILL.md; do
  assert_file_not_matches "$f" '^\|.*\| `(sonnet|haiku|opus)` \|' \
    "ModelTier: $f holds no tier rows of its own"
  assert_file_contains "$f" 'model-routing.md` § *Tiers*' \
    "ModelTier: $f points at model-routing.md § Tiers"
done

# --- 6. critic never resolves below planner tier ------------------------------
# Plain ceiling downgrades critic on a sub-planner session, and critic is the
# adversarial gate of last resort. The floor is a dispatch rule, not frontmatter:
# a `model: opus` pin would cap the agent at Opus rather than floor it, which is
# the defect the ceiling tier exists to remove. So the rule text is what gets
# pinned here, alongside the no-pin assertion above.
#
# The needles are prose unique to the *rule*, not the phrase "planner floor" --
# that phrase also appears in the Agents table cell, so a looser needle stayed
# green even with the whole explanation deleted (verified: 0 failures before this
# was tightened). assert_prose_contains rather than assert_file_contains because
# model-routing.md hard-wraps, and one of these phrases straddles a line break.
assert_prose_contains "$ROUTING" "dispatch rule, not frontmatter" \
  "ModelTier: model-routing.md explains critic's floor as a dispatch rule"
assert_prose_contains "$ROUTING" "never resolves below planner tier" \
  "ModelTier: model-routing.md states what critic's floor bounds"
assert_file_matches "$ROUTING" '^\| .critic. \| .?ceiling \(planner floor\)' \
  "ModelTier: model-routing.md Agents table marks critic ceiling (planner floor)"

# --- 7. No concrete provider model IDs in the routing docs -------------------
# PI_SETUP.md owns them. Three copies of a release-sensitive fact is three
# chances to go stale, and the tables are the copies nobody updates.
for f in "$ROUTING"; do
  for vendor in 'moonshotai/' 'qwen/' 'z-ai/' 'deepseek/' 'anthropic/claude'; do
    assert_file_not_matches "$f" "$vendor" "ModelTier: $f has no hardcoded $vendor ID"
  done
  assert_file_contains "$f" 'PI_SETUP.md` § Sub-Agent Routing' \
    "ModelTier: $f points at PI_SETUP.md for concrete IDs"
done
assert_file_contains PI_SETUP.md "single source of concrete model IDs" \
  "ModelTier: PI_SETUP.md claims ownership of the concrete IDs"

# --- 8. No skill pins a Ceiling role to any alias -----------------------------
# Any alias, not just sonnet. An alias-specific needle is trivially walked around
# by naming a different one, which is how `model: opus` and `model: haiku`
# mutations stayed green here.
for tree in .agents; do
  for skill in quality-gate software-design-expert-review wrap-up-session build plan sweep; do
    assert_file_not_matches "$tree/skills/$skill/SKILL.md" 'model: .?(sonnet|opus|haiku)' \
      "ModelTier: $tree $skill pins no Ceiling role to an alias"
  done
  for ref in "$tree"/skills/wrap-up-session/references/*.md; do
    assert_file_not_matches "$ref" 'model: .?(sonnet|opus|haiku)' \
      "ModelTier: $ref pins no Ceiling role to an alias"
  done
done

# --- 8b. A table cell pins just as hard as frontmatter -----------------------
# `model: <alias>` was the whole needle above, so a routing table written as
# `| Design review | sonnet | ... |` walked past it untouched. That is exactly how the
# retired unattended runner kept the design reviewer pinned to `sonnet` through #61 --
# the guard existed, matched the wrong syntax, and reported green.
#
# Matches a table row whose FIRST cell names a review charter and whose later cells
# carry an alias. Deliberately loose on both sides, because the first draft of this
# guard was defeated three ways in review: `**sonnet**` (bold), `Sonnet` (capital),
# and `sonnet (floor)` (trailing token) all evaded a `.?alias.?` cell pattern, and a
# hardcoded charter list missed `Code review` and `Correctness review`. Matching any
# first-cell "review"/"critic"/"adversarial"/"audit" against any later alias catches
# all of those; validated against 8 evasion fixtures and the repo's 6 legitimate
# alias rows (Coding agents, Debugger, Scout, Test health, Performance, Reviewer).
#
# One grep per tree, reusing section 9's shape rather than looping files: the
# per-file loop this replaces spawned three processes per skill and cost ~35s of
# suite time on Windows, and a glob that matched nothing would have reported zero
# assertions as a pass.
#
# `SWEEP_CTL` is one temp directory shared by the three absence sweeps (§ 8b,
# § 9, § 11), so it is declared here, at the first of them, rather than inside
# § 8b where a later reader would take it for that section's private state.
SWEEP_CTL="$(fixture_dir)"
printf '| Design review | **Sonnet** (floor) | x |\n' > "$SWEEP_CTL/pinned-row.md"
for tree in .agents; do
  assert_sweep_empty "ModelTier: no review role pinned in a table cell under $tree/skills" "$SWEEP_CTL/pinned-row.md" \
    -- grep -rlE '^\|[^|]*([Rr]eview|[Aa]dversarial|[Cc]ritic|[Aa]udit)[^|]*\|.*([Ss]onnet|[Oo]pus|[Hh]aiku)' -- \
      "$tree/skills"
done

# --- 9. No concrete provider ID anywhere in the skill tree ------------------
# Section 7 names the two routing tables; this sweeps every skill, because a
# hardcoded ID goes stale in a prose paragraph exactly as fast as in a table.
printf 'model: anthropic/claude-sonnet\n' > "$SWEEP_CTL/provider-id.md"
for tree in .agents; do
  assert_sweep_empty "ModelTier: no concrete provider model ID under $tree/skills" "$SWEEP_CTL/provider-id.md" \
    -- grep -rlE 'moonshotai/|qwen/|z-ai/|deepseek/|anthropic/claude' -- "$tree/skills"
done

# --- 10. critic's floor is stated where critic is dispatched ------------------
# The floor lived only in CLAUDE.md while three skills instructed plain ceiling
# unconditionally — documented and simultaneously negated. Pin it at the sites
# that actually dispatch, or the rule is not shipped. `wrap-up-session` is not
# among them: since #188 it dispatches no reviewer at all, critic included, so
# it has no dispatch site left to carry the floor.
for tree in .agents; do
  for skill in build plan; do
    assert_prose_contains "$tree/skills/$skill/SKILL.md" "planner floor" \
      "ModelTier: $tree $skill states critic's planner floor at its dispatch"
  done
done

# --- 11. Pi: Ceiling is spelled "inherit", and no entry may be deleted -------
# On Pi, omitting an agent from agentOverrides falls through to
# subagents.defaultModel, a fixed builder-tier model — so omission *downgrades*
# rather than inherits, and deletion of a Ceiling entry is the regression. Since
# pi-subagents 0.82.1 the tier is expressible as the literal "inherit", which
# resolves the parent session model; that is the directive this section pins.
#
# The `[^}]*` body is deliberate: it forces `"model": "inherit"` to sit inside
# the same override object as the agent key, so a stray `"model": "inherit"`
# elsewhere in the file cannot satisfy the assertion for an agent that has been
# re-pinned to a concrete model or dropped altogether.
for agent in code-reviewer security-reviewer software-design-expert-review; do
  assert_file_matches PI_SETUP.md "\"$agent\":[^}]*\"model\": \"inherit\"" \
    "ModelTier: PI_SETUP.md gives $agent the Pi Ceiling directive"
done

# critic is the counter-assertion. "inherit" cannot express a floor, so a
# Ceiling directive here is a *regression*: it lets critic resolve below planner
# tier whenever the session is cheaper, which is the downgrade its planner floor
# exists to block. Pinned as a concrete model, matching § 6's rule text.
assert_file_matches PI_SETUP.md '\"critic\":[^}]*\"model\": \"openrouter/' \
  "ModelTier: PI_SETUP.md keeps critic pinned rather than inheriting"

assert_prose_contains PI_SETUP.md "Ceiling cannot be expressed by omission on Pi" \
  "ModelTier: PI_SETUP.md explains why Pi needs an entry rather than omission"
assert_prose_contains PI_SETUP.md '"model": "inherit"' \
  "ModelTier: PI_SETUP.md names the Pi Ceiling directive"
assert_prose_contains "$ROUTING" "falls through to \`subagents.defaultModel\`" \
  "ModelTier: model-routing.md states the Pi omission hazard"
assert_prose_contains "$ROUTING" '"model": "inherit"' \
  "ModelTier: model-routing.md names the Pi Ceiling directive"

# The directive must not leak into the harness-neutral trees. `.agents/agents/`
# is copied to `.claude/agents/` by a plain cp (§ 1 and § 2 guard the `model:`
# line), but an `inherit` written as an override would bypass both. One grep per
# tree, reusing § 8b's shape.
printf 'model: inherit\n' > "$SWEEP_CTL/inherit-directive.md"
for tree in .agents; do
  assert_sweep_empty "ModelTier: no Pi-only inherit directive under $tree" "$SWEEP_CTL/inherit-directive.md" \
    -- grep -rlE '^[[:space:]]*model:.*inherit' -- "$tree"
done

# --- 12. An escalated fix runs on a stronger model ----------------------------
# Reviewer and Builder both resolve to `sonnet` on Claude Code, so an escalated
# fix written as plain reviewer tier re-runs the model that just failed twice.
# That is invisible at runtime — the retry happens, it just cannot succeed for a
# new reason — so the routing row and its reason are pinned. The rule itself is
# one plain sentence (docs/audits/2026-12-prompt-audit.md): when a fix fails
# twice, stop, state what was tried, escalate one tier or ask.
for f in .agents/skills/build/SKILL.md; do
  assert_prose_contains "$f" "ceiling (builder floor)" \
    "ModelTier: $f routes an escalated fix to ceiling (builder floor)"
  assert_prose_contains "$f" "**When a fix fails twice**, stop repeating it" \
    "ModelTier: $f states the one escalation rule"
  assert_prose_contains "$f" "escalate one tier" \
    "ModelTier: $f escalates one tier"
  assert_prose_contains "$f" "ask the user with that summary" \
    "ModelTier: $f asks the user once escalation is spent"
  assert_file_not_matches "$f" 'Circuit breaker|circuit breaker|attempts 3' \
    "ModelTier: $f has no fixed four-attempt ladder"
done
assert_prose_contains "$ROUTING" "Reviewer and Builder both resolve to" \
  "ModelTier: model-routing.md names why a reviewer-tier retry would not escalate on Claude Code"
assert_prose_contains "$ROUTING" 'An escalated fix — `ceiling (builder floor)`' \
  "ModelTier: model-routing.md documents the escalated fix's builder floor"
# The second attempt on the same model is the ordinary retry; after two failed
# attempts the next one never runs on that model, on either path: the session's
# own attempts in place or a dispatched builder's (PR #529 review, delta H).
assert_prose_contains .agents/skills/build/SKILL.md "After two failed attempts, the next one never runs on the model that failed them, whether the session made them in place or a dispatch made them." \
  "ModelTier: after two failed attempts /build never runs a third on the same model, inline or dispatched"
assert_not_contains "$(tr -s '[:space:]' ' ' < .agents/skills/build/SKILL.md)" "Never retry a failed fix on the model that failed" \
  "ModelTier: the same-model rule no longer reads as banning the second attempt"
assert_prose_contains .agents/skills/build/SKILL.md "a fix this session made itself already ran on the session model, which the floor resolves to above Builder tier" \
  "ModelTier: /build asks instead of escalating an inline fix onto the model that made it"
assert_prose_contains .agents/skills/build/SKILL.md 'An escalated dispatch'"'"'s brief starts with the `fix failed twice:` line it answers.' \
  "ModelTier: an escalated brief carries the line the session-viz mod recognises"
assert_prose_contains "$ROUTING" "Never dispatch a Planner-tier agent for routine code writing" \
  "ModelTier: the Planner-tier rule covers dispatched routine code writing"
assert_prose_contains "$ROUTING" "Two exceptions write code at Planner tier on purpose: \`/build\` building a slice in the session" \
  "ModelTier: the rule names inline building as an exception"
assert_prose_contains "$ROUTING" "an escalated fix, whose \`ceiling (builder floor)\` resolves to the planner alias" \
  "ModelTier: the rule names the escalated fix as an exception"

# --- 12b. Pi's "no per-call model params" carries the ladder's exception ------
# On Pi the escalated fix exists only as a per-run `model` on the builder
# dispatch. A statement of the Pi rule with no exception, followed literally,
# retries the builder on its pinned Builder model, so the escalation never
# reaches a stronger model (#371). The reference states the exception once; every other statement of
# the rule names it ("one exception") or cites the reference's § *Rules*
# within 200 characters of the phrase, in flattened prose so a rewrap cannot
# move the pointer out of reach. A bare `model-routing.md` mention does not
# count: AGENTS.md cited the file on the very line that dropped the exception.
assert_prose_contains "$ROUTING" "never pass per-call model params for routine routing; \`subagents.agentOverrides\` resolves them. The one exception is the per-run \`model\`" \
  "ModelTier: model-routing.md § Rules states the Pi rule with the escalated-fix exception"
per_call_files="$(git grep -l -I 'per-call model param' -- .agents AGENTS.md PI_SETUP.md ':!.agents/references/model-routing.md' || true)"
assert_contains "$per_call_files" "AGENTS.md" \
  "ModelTier: the per-call sweep sees AGENTS.md (non-vacuity)"
uncovered=""
for file in $per_call_files; do
  windows="$(flatten "$file" | grep -oE '.{0,200}per-call model params?.{0,200}' || true)"
  while IFS= read -r window; do
    [ -n "$window" ] || continue
    printf '%s' "$window" | grep -qE 'model-routing\.md` § \*Rules\*|one (sanctioned )?exception' \
      || uncovered="$uncovered $file"
  done <<< "$windows"
done
assert_eq "" "$uncovered" \
  "ModelTier: every Pi per-call model rule names the one exception or cites model-routing.md § Rules"

# --- 13. Codex dispatch uses named Scout and floor profiles ------------------
for skill in plan prd grilling system-design-planning; do
  assert_prose_contains ".agents/skills/$skill/SKILL.md" 'managed `explorer` role' \
    "ModelTier: $skill names Codex's read-only explorer"
done
assert_prose_contains .agents/skills/build/references/harness-dispatch.md 'managed `explorer` role' \
  "ModelTier: build names Codex's read-only explorer"
assert_prose_contains .agents/skills/build/references/harness-dispatch.md 'managed `scout` role' \
  "ModelTier: build names Codex's MCP-capable Scout"
assert_prose_contains .agents/skills/build/references/harness-dispatch.md 'managed `debug-escalation` role' \
  "ModelTier: the escalated fix uses its separate Codex profile"
assert_prose_contains .agents/skills/build/references/harness-dispatch.md 'Resolve the parent tier before dispatch' \
  "ModelTier: Codex floor dispatch checks the parent tier"
assert_prose_contains .agents/skills/build/references/harness-dispatch.md "For a Builder-or-weaker parent, request the policy's Planner model and effort" \
  "ModelTier: the Codex escalated fix rises above a Builder parent"
assert_prose_contains .agents/skills/build/references/harness-dispatch.md 'Inherit only when the parent is above Builder' \
  "ModelTier: the Codex escalated fix inherits only from a stronger parent"
assert_prose_contains .agents/skills/build/references/harness-dispatch.md 'the `builder` agent file pins Builder' \
  "ModelTier: Codex escalation does not reuse the Builder-pinned agent"
for skill in plan build prd grilling system-design-planning; do
  assert_file_not_matches ".agents/skills/$skill/SKILL.md" 'gpt-[0-9]' \
    "ModelTier: $skill keeps Codex model IDs in policy"
done

# --- 13. test-engineer routes at Reviewer tier, never by a pinned alias (AC13) -
# The model is passed per dispatch, so neither tree pins one and the routing
# row names the Reviewer tier only.
for f in .agents/agents/test-engineer.md .claude/agents/test-engineer.md; do
  assert_file_not_matches "$f" '^model:' "ModelTier: $f pins no model"
done
te_row="$(grep -E '^\|.*`test-engineer`' "$ROUTING")"
assert_contains "$te_row" 'Reviewer' "ModelTier: model-routing.md routes the test-engineer Review job at Reviewer"
assert_not_contains "$te_row" 'Builder' "ModelTier: model-routing.md routes no test-engineer job at Builder"
assert_file_matches config/agent-policy.toml 'name = "test-engineer"'   "ModelTier: agent-policy.toml defines the test-engineer role"
assert_file_matches PI_SETUP.md '"test-engineer":'   "ModelTier: PI_SETUP.md pins test-engineer on Pi"

finish
