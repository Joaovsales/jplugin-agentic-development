#!/usr/bin/env bash
. "$(dirname "$0")/lib.sh"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"
ROUTING=.agents/references/model-routing.md
DISPATCH=.agents/skills/build/references/harness-dispatch.md
LEDGER=.agents/skills/build/references/run-ledger.md
README=README.md
AGENTS=AGENTS.md
under_test "$ROUTING" >/dev/null

assert_file_matches "$ROUTING" '^### Antigravity dispatch$' "routing: native dispatch sits under Agents"
assert_precedes "$(cat "$ROUTING")" '### Codex dispatch' '### Antigravity dispatch' "routing: Antigravity follows Codex"
assert_precedes "$(cat "$ROUTING")" '### Antigravity dispatch' '## Rules' "routing: Antigravity precedes Rules"
expected="$(printf '%s\n' '## Tiers' '## Ceiling' '## Floors' '## Agents' '## Rules')"
actual="$(grep '^## ' "$ROUTING")"
assert_eq "$expected" "$actual" "routing: fixed H2 section set stays unchanged"
for row in \
  '| Tier | Claude Code | Codex role | Pi agent |' \
  '| Ceiling | `general-purpose`, no `model` | `ceiling` | `reviewer`, `"model": "inherit"` |' \
  '| Ceiling (planner floor) | `general-purpose`, the planner alias only when the session is below planner tier | `ceiling-planner-floor` | `reviewer`, fresh context; the planner model per run only below planner tier |' \
  '| Planner | `general-purpose`, `opus` | `planner` | none: no job in the briefs table runs at this tier, so planner-tier work runs in the session |' \
  '| Builder | `general-purpose`, `sonnet` | `builder` | `worker` |' \
  '| Reviewer | `general-purpose`, `sonnet` | `reviewer` | `worker` |' \
  '| Scout | `Explore` or `general-purpose`, `haiku` | `explorer`, or `scout` for MCP access | `scout` |'; do
  assert_file_contains "$ROUTING" "$row" "routing: existing tier row is preserved"
done
assert_file_matches "$DISPATCH" '^### Antigravity Dispatch$' "dispatch: native section exists"
assert_precedes "$(cat "$DISPATCH")" '### Codex Dispatch' '### Antigravity Dispatch' "dispatch: Antigravity follows Codex"
assert_precedes "$(cat "$DISPATCH")" '### Antigravity Dispatch' '## Coordinator-owned batches' "dispatch: Antigravity precedes coordinator batches"
for token in 'agy --no-server' '--mode plan' '--model' '--effort' 'fresh CLI process' 'BLOCKED' 'tier floor'; do
  assert_file_contains "$DISPATCH" "$token" "dispatch: harness guidance carries '$token'"
done
assert_file_matches "$LEDGER" '^## The session$' "ledger: session section remains anchored"
assert_file_matches "$LEDGER" '## The callers' "ledger: callers section remains anchored"
assert_precedes "$(cat "$LEDGER")" 'Antigravity' '## The callers' "ledger: native identity guidance belongs to session section"
assert_file_contains "$LEDGER" 'conversationId' "ledger: exposed native ID is recorded"
assert_file_contains "$LEDGER" 'UUID' "ledger: existing fallback is retained"
assert_file_contains "$LEDGER" 'reuse it' "ledger: fallback is reused across writes"
for token in '### Antigravity Setup' 'install-antigravity.py --preview' '--workspace "$PWD"' 'one enabled jplugin source' 'Antigravity' '/skills' 'built-in name' 'trust' 'jplugin.jplugin-backup' 'SessionStart' 'Stop' 'PreCompact' 'SessionEnd' 'verify-antigravity.sh'; do
  assert_file_contains "$README" "$token" "README: native setup covers '$token'"
done
assert_file_contains "$AGENTS" 'effective native skill names shown by `/skills`' "AGENTS: Antigravity uses native effective names"
assert_file_contains "$AGENTS" 'host-provided disambiguation for built-in collisions' "AGENTS: native collision names come from host"
assert_file_contains "$AGENTS" 'On Claude Code they are the `jplugin` plugin: `/name` here is typed `/jplugin:name`; Pi and Codex use `/name`.' "AGENTS: existing namespace mapping stays exact"
assert_eq "$(grep -c '^## ' "$AGENTS")" '14' "AGENTS: parsed H2 count stays unchanged"
assert_true "AGENTS: managed block stays within line budget" -- test "$(wc -l < "$AGENTS")" -le 200
assert_true "AGENTS: file stays within byte budget" -- test "$(wc -c < "$AGENTS")" -le 16384
finish
