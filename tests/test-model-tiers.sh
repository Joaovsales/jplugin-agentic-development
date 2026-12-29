#!/bin/bash
# tests/test-model-tiers.sh — the `ceiling` tier must stay un-pinned.
#
# `ceiling` means "omit the model override so the sub-agent inherits the session
# model". The highest-stakes reviews resolve to it, and the whole point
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

# --- 1. Ceiling dispatches pass no model on Claude Code -----------------------
# There are no persona files to carry a pin: a dispatch is a general agent at a
# tier, so the pin, when it regresses, lands in the per-harness agent table. The
# Ceiling rows must say "no model" for Claude Code and inherit on Pi.
ceiling_row="$(grep -E '^\| Ceiling \| `general-purpose`' "$ROUTING")"
assert_contains "$ceiling_row" 'no `model`' \
  "ModelTier: model-routing.md dispatches Ceiling with no model on Claude Code"
assert_contains "$ceiling_row" '"model": "inherit"' \
  "ModelTier: model-routing.md dispatches Ceiling with inherit on Pi"
for alias in sonnet opus haiku; do
  assert_not_contains "$ceiling_row" "\`$alias\`" \
    "ModelTier: the Ceiling row pins no $alias"
done
# Guards the opposite mistake: stripping every alias, which would silently
# promote cheap tiers to the session model and inflate cost.
for entry in Planner:opus Builder:sonnet Reviewer:sonnet Scout:haiku; do
  tier="${entry%%:*}"; want="${entry##*:}"
  row="$(grep -E "^\| $tier \| \`(general-purpose|Explore)\`" "$ROUTING")"
  assert_contains "$row" "\`$want\`" "ModelTier: $tier dispatches at \`$want\` on Claude Code"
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
# The ceiling dispatch rule lives in model-routing.md alone (specs/standards-single-home.md).
assert_prose_contains "$ROUTING" 'Pass **nothing** for Ceiling' \
  "ModelTier: model-routing.md states the ceiling dispatch rule"
assert_file_not_matches .agents/skills/build/SKILL.md 'Ceiling-tier dispatches take no' \
  "ModelTier: /build no longer restates the ceiling dispatch rule"
for f in .agents/skills/plan/SKILL.md; do
  assert_file_contains "$f" "ceiling" \
    "ModelTier: $f defers to the ceiling tier"
done

# --- 5b. One routing table ------------------------------------------------------
# A second copy of the tier table drifts (build once routed a Reviewer-tier agent
# to `haiku`). The skills that delegate point at model-routing.md § Tiers instead.
for f in .agents/skills/build/SKILL.md .agents/skills/yolo/SKILL.md .agents/skills/auto-push/SKILL.md; do
  assert_file_not_matches "$f" '^\|.*\| `(sonnet|haiku|opus)` \|' \
    "ModelTier: $f holds no tier rows of its own"
done
for f in .agents/skills/build/references/parallel-dispatch.md .agents/skills/yolo/SKILL.md .agents/skills/auto-push/SKILL.md; do
  assert_file_contains "$f" 'model-routing.md` § *Tiers*' \
    "ModelTier: $f points at model-routing.md § Tiers"
done

# --- 6. The adversarial review never resolves below planner tier ---------------
# Plain ceiling downgrades it on a sub-planner session, and it is the
# gate of last resort. The floor is a dispatch rule, not a pin:
# a fixed `opus` would cap the review at Opus rather than floor it, which is
# the defect the ceiling tier exists to remove. So the rule text is what gets
# pinned here, alongside the no-pin assertion above.
#
# The needles are prose unique to the *rule*, not the phrase "planner floor" --
# that phrase also appears in the Agents table cell, so a looser needle stayed
# green even with the whole explanation deleted (verified: 0 failures before this
# was tightened). assert_prose_contains rather than assert_file_contains because
# model-routing.md hard-wraps, and one of these phrases straddles a line break.
assert_prose_contains "$ROUTING" "dispatch rule, not a pin" \
  "ModelTier: model-routing.md explains the planner floor as a dispatch rule"
assert_prose_contains "$ROUTING" "never resolves below planner tier" \
  "ModelTier: model-routing.md states what the planner floor bounds"
assert_file_matches "$ROUTING" '^\| Adversarial review and the `/quality-gate` tie-break \| [^|]* \| Ceiling \(planner floor\)' \
  "ModelTier: model-routing.md briefs table marks the adversarial review Ceiling (planner floor)"

# --- 7. No concrete provider model IDs in the routing docs -------------------
# PI_SETUP.md owns them. Three copies of a release-sensitive fact is three
# chances to go stale, and the tables are the copies nobody updates.
for f in "$ROUTING" .agents/skills/build/SKILL.md; do
  for vendor in 'moonshotai/' 'qwen/' 'z-ai/' 'deepseek/' 'anthropic/claude'; do
    assert_file_not_matches "$f" "$vendor" "ModelTier: $f has no hardcoded $vendor ID"
  done
done
assert_file_contains "$ROUTING" 'PI_SETUP.md` § Sub-Agent Routing' \
  "ModelTier: $ROUTING points at PI_SETUP.md for concrete IDs"
assert_file_contains PI_SETUP.md "single source of the Pi model IDs" \
  "ModelTier: PI_SETUP.md claims ownership of the concrete IDs"
# ...and names the machine-readable file that ownership lives in. The page prints the
# default map; tests/test-pi-models.sh fails when the two drift apart, so the pointer is
# what makes the claim actionable rather than a restatement.
assert_file_contains PI_SETUP.md "config/pi-models.toml" \
  "ModelTier: PI_SETUP.md names the Pi model map the default IDs come from"
# The routing doc must name that file as Pi's owner too, or it points a reader at the
# page as the source of truth and the map stays one hop away from where it is read.
assert_file_contains "$ROUTING" 'config/pi-models.toml` owns Pi' \
  "ModelTier: model-routing.md names config/pi-models.toml as Pi's model map"

# --- 8. No skill pins a Ceiling role to any alias -----------------------------
# Any alias, not just sonnet. An alias-specific needle is trivially walked around
# by naming a different one, which is how `model: opus` and `model: haiku`
# mutations stayed green here.
for tree in .agents; do
  for skill in quality-gate software-design-expert-review wrap-up-session build plan sweep spec-review; do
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

# --- 10. The planner floor is stated where the adversarial review is dispatched -
# The floor lived only in CLAUDE.md while three skills instructed plain ceiling
# unconditionally — documented and simultaneously negated. Pin it at the sites
# that actually dispatch, or the rule is not shipped. `wrap-up-session` is not
# among them: since #188 it dispatches no reviewer at all, so it has no
# dispatch site left to carry the floor. `/build` is not either: it reaches the
# adversarial review only through `/quality-gate`, and its routing restatement
# moved to model-routing.md (specs/standards-single-home.md), which the
# ModelTier pins above hold to the floor.
assert_file_not_matches .agents/skills/build/SKILL.md 'adversarial-review\.md' \
  "ModelTier: /build dispatches no adversarial review of its own"
for tree in .agents; do
  for skill in plan quality-gate spec-review; do
    assert_prose_contains "$tree/skills/$skill/SKILL.md" "planner floor" \
      "ModelTier: $tree $skill states the planner floor at its dispatch"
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
assert_file_matches PI_SETUP.md '"reviewer":[^}]*"model": "inherit"' \
  "ModelTier: PI_SETUP.md gives the Ceiling agent (reviewer) the Pi Ceiling directive"

# A planner floor cannot be spelled as a directive and a pin would cap a stronger
# session, so it is a dispatch rule: `reviewer`, plus the planner model per run
# only below planner tier. § Rules names that and the escalated fix as the two
# per-call exceptions, and the planner id has one home.
assert_file_matches "$ROUTING" '^\| Ceiling \(planner floor\) \|.*\| `reviewer`, fresh context; the planner model per run only below planner tier \|$' \
  "ModelTier: model-routing.md dispatches the planner-floor review on reviewer"
assert_prose_contains "$ROUTING" "**An escalated fix**, which" \
  "ModelTier: model-routing.md names the escalated fix as an exception"
assert_prose_contains "$ROUTING" "**A planner-floor review** (the adversarial review" \
  "ModelTier: model-routing.md names the planner-floor review as an exception"
assert_prose_contains "$ROUTING" "on a session running the planner model or a stronger one, pass nothing" \
  "ModelTier: model-routing.md caps no stronger Pi session"
assert_prose_contains "$ROUTING" 'The planner model id has one home, `subagents.planner` in `config/pi-models.toml`' \
  "ModelTier: model-routing.md names the planner id's one home"
assert_prose_contains "$ROUTING" "ask the user rather than run below the floor" \
  "ModelTier: model-routing.md never drops the floor for want of an id"

assert_prose_contains PI_SETUP.md "Ceiling cannot be expressed by omission on Pi" \
  "ModelTier: PI_SETUP.md explains why Pi needs an entry rather than omission"
assert_prose_contains PI_SETUP.md '"model": "inherit"' \
  "ModelTier: PI_SETUP.md names the Pi Ceiling directive"
assert_prose_contains "$ROUTING" "falls through to \`subagents.defaultModel\`" \
  "ModelTier: model-routing.md states the Pi omission hazard"
assert_prose_contains "$ROUTING" '"model": "inherit"' \
  "ModelTier: model-routing.md names the Pi Ceiling directive"

# The directive must not leak into the harness-neutral tree. One grep per tree,
# reusing § 8b's shape.
printf 'model: inherit\n' > "$SWEEP_CTL/inherit-directive.md"
for tree in .agents; do
  assert_sweep_empty "ModelTier: no Pi-only inherit directive under $tree" "$SWEEP_CTL/inherit-directive.md" \
    -- grep -rlE '^[[:space:]]*model:.*inherit' -- "$tree"
done

# --- 12. An escalated fix runs on a stronger model ----------------------------
# Reviewer and Builder both resolve to `sonnet` on Claude Code, so an escalated
# fix written as plain reviewer tier re-runs the model that just stalled.
# That is invisible at runtime — the retry happens, it just cannot succeed for a
# new reason — so the routing row and its reason are pinned. The rule judges
# evidence, not a count (specs/stalled-attempts.md, #588): the escalated fix is
# one of the reset's options, and the user is asked when the design is at fault.
for f in .agents/skills/build/SKILL.md; do
  assert_prose_contains "$f" "\`ceiling (builder floor)\` on Claude Code" \
    "ModelTier: $f routes an escalated fix to ceiling (builder floor)"
  assert_prose_contains "$f" "Judge a failing fix by what its proof showed, never by how often it failed." \
    "ModelTier: $f states the one evidence rule"
  assert_prose_contains "$f" "a stronger builder: the escalated fix, \`ceiling (builder floor)\`" \
    "ModelTier: $f keeps escalation as one of the reset's options"
  assert_prose_contains "$f" "ask the user instead of resetting" \
    "ModelTier: $f asks the user when the evidence points at the spec or design"
  assert_file_not_matches "$f" 'Circuit breaker|circuit breaker|attempts 3' \
    "ModelTier: $f has no fixed four-attempt ladder"
done
assert_prose_contains "$ROUTING" "Reviewer and Builder both resolve to" \
  "ModelTier: model-routing.md names why a reviewer-tier retry would not escalate on Claude Code"
assert_prose_contains "$ROUTING" 'An escalated fix — `ceiling (builder floor)`' \
  "ModelTier: model-routing.md documents the escalated fix's builder floor"
assert_prose_contains "$ROUTING" "When a fix stalls and the reset moves the work to a stronger builder (\`/build\` § *When the evidence stops changing*)" \
  "ModelTier: model-routing.md routes the escalated fix from the evidence rule"
assert_prose_contains "$ROUTING" "the floor resolves to that same model, so \`/build\` resets in place or through \`/refresh\` instead" \
  "ModelTier: model-routing.md resets, not re-runs, when the floor is the stalled model"
assert_file_not_matches "$ROUTING" 'fails twice|failed twice' \
  "ModelTier: model-routing.md counts no failed attempts"
assert_not_contains "$(tr -s '[:space:]' ' ' < .agents/skills/build/SKILL.md)" "Never retry a failed fix on the model that failed" \
  "ModelTier: the same-model rule no longer reads as banning the second attempt"
# A dispatched reset never re-runs the model that stalled, on either path: the
# session's own attempts in place or a dispatched builder's (PR #529 review,
# delta H; #588 keeps it for the reset).
assert_prose_contains .agents/skills/build/SKILL.md "A reset that dispatches (the last two) never runs on the model that stalled" \
  "ModelTier: /build never runs a dispatched reset on the model that stalled"
assert_prose_contains .agents/skills/build/SKILL.md "When the floor resolves to the stalled model (a session that stalled above Builder tier), the reset is one of the first two." \
  "ModelTier: /build changes the approach or context, not the model, when the floor is the stalled model"
assert_prose_contains .agents/skills/build/SKILL.md 'its brief starts with the `stalled:` line it answers.' \
  "ModelTier: a dispatched reset's brief carries the line the session-viz mod recognises"
assert_prose_contains .agents/skills/build/SKILL.md 'a fresh-context diagnosis: one dispatch at the same `ceiling (builder floor)`' \
  "ModelTier: the fresh-context diagnosis runs at the escalated fix's floor"
assert_file_not_matches .agents/skills/build/SKILL.md 'fails twice|failed twice' \
  "ModelTier: /build counts no failed attempts"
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
# the rule names them ("two exceptions") or cites the reference's § *Rules*
# within 200 characters of the phrase, in flattened prose so a rewrap cannot
# move the pointer out of reach. A bare `model-routing.md` mention does not
# count: AGENTS.md cited the file on the very line that dropped the exception.
assert_prose_contains "$ROUTING" "never pass per-call model params for routine routing; \`subagents.agentOverrides\` resolves them. There are two exceptions, and both pass the planner model as a per-run \`model\`" \
  "ModelTier: model-routing.md § Rules states the Pi rule with its two exceptions"
per_call_files="$(git grep -l -I 'per-call model param' -- .agents AGENTS.md PI_SETUP.md ':!.agents/references/model-routing.md' || true)"
assert_contains "$per_call_files" "AGENTS.md" \
  "ModelTier: the per-call sweep sees AGENTS.md (non-vacuity)"
uncovered=""
for file in $per_call_files; do
  windows="$(flatten "$file" | grep -oE '.{0,200}per-call model params?.{0,200}' || true)"
  while IFS= read -r window; do
    [ -n "$window" ] || continue
    printf '%s' "$window" | grep -qE 'model-routing\.md` § \*Rules\*|two (sanctioned )?exceptions' \
      || uncovered="$uncovered $file"
  done <<< "$windows"
done
assert_eq "" "$uncovered" \
  "ModelTier: every Pi per-call model rule names the two exceptions or cites model-routing.md § Rules"

# --- 13. Codex dispatch uses named Scout and floor profiles ------------------
for skill in plan grilling system-design-planning; do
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
assert_prose_contains .agents/skills/build/references/harness-dispatch.md "the \`builder\` role's agent file pins Builder" \
  "ModelTier: Codex escalation does not reuse the Builder-pinned agent"
for skill in plan build grilling system-design-planning; do
  assert_file_not_matches ".agents/skills/$skill/SKILL.md" 'gpt-[0-9]' \
    "ModelTier: $skill keeps Codex model IDs in policy"
done

# --- 14. Codex renders one agent per tier role -------------------------------
# A Reviewer-tier review and the adversarial review's floor are roles in the
# policy, not persona files: the rendered agent carries the tier's model.
for role in reviewer ceiling ceiling-planner-floor; do
  assert_file_matches config/agent-policy.toml "name = \"$role\"" \
    "ModelTier: agent-policy.toml defines the $role role"
done
assert_file_matches PI_SETUP.md '"worker":[^}]*"model": "openrouter/' \
  "ModelTier: PI_SETUP.md pins the Builder and Reviewer tiers' worker on Pi"

finish
