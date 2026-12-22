# tests/test-codex-install.sh — isolated Codex adapter contract.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
INSTALL="$(under_test scripts/install-codex.sh)"
RENDERER="$(under_test scripts/render-codex.py)"

# specs/single-instruction-file.md slice 5: the shared rules reach Codex through
# the managed block /sync writes into each project's AGENTS.md, so the renderer
# no longer writes a global file and the markers live with the script that does.
assert_file_not_matches "$RENDERER" 'render_global' \
  "renderer: render_global is gone"
assert_file_not_matches "$RENDERER" '\-\-global' \
  "renderer: the --global operation is gone"
assert_file_contains "$REPO/.agents/skills/sync/scripts/sync-managed-block.py" "{SLUG}:begin -->" \
  "sync-managed-block.py: the managed block markers live with the script that writes them"
assert_file_contains "$INSTALL" "CODEX_HOME" \
  "installer: supports CODEX_HOME override"
assert_file_contains "$INSTALL" ".agents/skills/." \
  "installer: installs canonical skills additively"
assert_file_contains "$RENDERER" "this installer approves nothing" \
  "installer: tells users to review hook registrations"
assert_file_contains "$REPO/project-template/AGENTS.md" "Project-Specific Rules" \
  "project template: carries a neutral rules section"
assert_file_contains "$REPO/README.md" "bash scripts/install-codex.sh" \
  "README: documents the Codex adapter command"
assert_file_contains "$REPO/README.md" "project-template/AGENTS.md" \
  "README: documents the neutral project seed"
assert_file_contains "$REPO/README.md" "scripts/scaffold-project.sh" \
  "README: Codex users scaffold through the checkout script, not an alias the adapter never installs"

BOX="$(fixture_dir)"
HOME_DIR="$BOX/home"
CODEX_HOME="$HOME_DIR/.codex"
PROJECT="$BOX/project"
mkdir -p "$HOME_DIR/.agents/skills/personal" "$CODEX_HOME/agents" "$PROJECT" "$HOME_DIR/.pi/agent"
printf 'personal skill\n' > "$HOME_DIR/.agents/skills/personal/SKILL.md"
printf 'name = "personal-agent"\ndescription = "Keep me"\ndeveloper_instructions = "Do not remove me"\n' \
  > "$CODEX_HOME/agents/personal-agent.toml"
# The fixture carries the three hook registrations a machine installed before the
# repository rename holds, under the old slug. The slug is assembled at runtime so
# tests/test-repo-identity.sh's sweep does not read this file as a live reference.
LEGACY_SLUG="coding-agent"; LEGACY_SLUG="$LEGACY_SLUG-workflow"
cat > "$CODEX_HOME/hooks.json" <<JSON
{
  "hooks": {
    "SessionStart": [
      {"hooks": [{"type": "command", "command": "echo existing"}]},
      {"hooks": [{"type": "command", "command": "python3 $CODEX_HOME/hooks/$LEGACY_SLUG-session-start.py"}]},
      {"hooks": [{"type": "command", "command": "bash $HOME_DIR/$LEGACY_SLUG-notes/hook.sh"}]}
    ],
    "PreCompact": [
      {"hooks": [{"type": "command", "command": "bash $CODEX_HOME/hooks/$LEGACY_SLUG-pre-compact.sh"}]}
    ],
    "SessionEnd": [
      {"hooks": [{"type": "command", "command": "bash $CODEX_HOME/hooks/$LEGACY_SLUG-session-end.sh"}]}
    ]
  },
  "userSetting": true
}
JSON

( cd "$PROJECT" && HOME="$HOME_DIR" CODEX_HOME="$CODEX_HOME" bash "$INSTALL" ) \
  > "$BOX/install.log" 2>&1

assert_file_exists "$HOME_DIR/.agents/skills/build/SKILL.md" \
  "install: canonical skills are available to Codex"
assert_file_absent "$CODEX_HOME/AGENTS.md" \
  "install: no global AGENTS.md is created — the rules live in each project's AGENTS.md block (slice 5)"
assert_not_contains "$(cat "$BOX/install.log")" "rendered shared workflow rules" \
  "install: the adapter no longer reports rendering a global file"
assert_file_exists "$CODEX_HOME/agents/planner.toml" \
  "install: canonical agents become Codex TOML"
assert_file_contains "$CODEX_HOME/config.toml" 'max_concurrent_threads_per_session = 3' \
  "install: native three-child default lands in Codex config"
assert_file_exists "$CODEX_HOME/agents/personal-agent.toml" \
  "install: unrelated personal agent is preserved"
assert_file_exists "$CODEX_HOME/hooks/jplugin-agentic-development-session-start.py" \
  "install: SessionStart adapter is installed"
assert_files_identical "$REPO/.agents/graphify.pin" "$CODEX_HOME/hooks/graphify.pin" \
  "install: copied SessionStart banner receives the canonical graphify pin"
assert_contains "$(cat "$BOX/install.log")" "until you trust it in /hooks; this installer approves nothing" \
  "install: hook trust remains an explicit user action"

# specs/plugin-resolved-payload.md AC6: the install is a whole jplugin root, so a
# skill reaches its siblings and the shared references with no project copy.
R="$HOME_DIR/.agents"
assert_files_identical "$REPO/.agents/references/finding-model.md" "$R/references/finding-model.md" \
  "install: shared references sit beside skills/"
assert_files_identical "$REPO/.agents/hooks/session-start.sh" "$R/hooks/session-start.sh" \
  "install: lifecycle hooks sit beside skills/"
assert_files_identical "$REPO/.agents/git-hooks/pre-push" "$R/git-hooks/pre-push" \
  "install: the git hook sits beside skills/"
assert_file_absent "$R/agents" "install: no persona directory is installed beside skills/"
assert_file_exists "$R/skills/quality-gate/../../references/review-dispatch-contract.md" \
  "install: <this skill>/../../references resolves from an installed skill"
assert_file_absent "$PROJECT/.agents" "install: the project vendors nothing"
run bash -c 'cd "$1" && python3 "$2/skills/slice/scripts/slice.py" --help' _ "$PROJECT" "$R"
assert_exit 0 "install: an installed script runs from a project with no .agents/"
# #283: the shared page theme travels with the install, so visual plans and
# recaps render the jplugin design from ~/.agents, not only from the plugin.
assert_files_identical "$REPO/.agents/references/jplugin-theme.css" "$R/references/jplugin-theme.css" \
  "install: the shared page theme sits beside skills/"
printf '{"title": "Installed recap", "sections": [{"id": "keychange-1", "title": "One", "body_md": "x"}]}' > "$BOX/recap.json"
run "$TEST_PYTHON" "$R/skills/visual-recap/scripts/visual-render.py" --input "$BOX/recap.json" -o "$BOX/recap.html"
assert_exit 0 "install: the installed visual-recap renders"
assert_file_contains "$BOX/recap.html" '/* jplugin plan theme' "install: the installed recap inlines the shared theme"
cp "$REPO/tests/fixtures/plan-render/full.md" "$BOX/full.md"
run bash -c 'cd "$1" && "$2" "$3/skills/visual-plan/scripts/plan_render.py" full.md -o full.plan.html' _ "$BOX" "$TEST_PYTHON" "$R"
assert_exit 0 "install: the installed visual-plan renders"
assert_file_absent "$HOME_DIR/.pi/agent/agents" "install: nothing is written into Pi's agents directory"
assert_file_contains "$CODEX_HOME/agents/ceiling.toml" "names a skill or a brief file" \
  "install: a Codex tier agent follows the brief its prompt names"
assert_file_not_matches "$CODEX_HOME/agents/ceiling.toml" '<jplugin root>' \
  "install: no Codex agent is left with the placeholder"

# The Codex adapter registers no git alias, so the README sends Codex users to the
# checkout script itself. Prove that path delivers the neutral seed.
git init -q "$PROJECT"
( cd "$PROJECT" && HOME="$HOME_DIR" bash "$REPO/scripts/scaffold-project.sh" ) > "$BOX/scaffold.log" 2>&1
assert_eq "0" "$?" "scaffold from checkout: exits 0 without install.sh having run"
assert_files_identical "$REPO/project-template/AGENTS.md" "$PROJECT/AGENTS.md" \
  "scaffold from checkout: neutral AGENTS.md seed lands in the project"

if "$TEST_PYTHON" - "$CODEX_HOME" "$REPO" "$LEGACY_SLUG" <<'PY'
import json
import sys
import tomllib
from pathlib import Path

codex_home = Path(sys.argv[1])
repo = Path(sys.argv[2])
agents = sorted((codex_home / "agents").glob("*.toml"))
policy = tomllib.loads((repo / "config" / "agent-policy.toml").read_text())
expected = sorted([role["name"] for role in policy["roles"]] + ["debug-escalation"])
assert sorted(p.stem for p in agents if p.stem != "personal-agent") == expected
for path in agents:
    data = tomllib.loads(path.read_text())
    if path.stem != "personal-agent":
        assert {"name", "description", "developer_instructions"} <= data.keys(), path
    if path.stem in {"explorer", "scout"}:
        assert data["model"] == "gpt-6-luna", path
        assert data["model_reasoning_effort"] == "low", path
    if path.stem == "explorer":
        assert data["sandbox_mode"] == "read-only"
    if path.stem == "scout":
        assert "sandbox_mode" not in data
hooks = json.loads((codex_home / "hooks.json").read_text())
assert hooks["userSetting"] is True
assert any("echo existing" in h.get("command", "") for g in hooks["hooks"]["SessionStart"] for h in g["hooks"])
legacy_slug = sys.argv[3]
for event in ("SessionStart", "PreCompact", "SessionEnd"):
    commands = [h["command"] for g in hooks["hooks"][event] for h in g["hooks"]]
    adapter_commands = [command for command in commands if "jplugin-agentic-development" in command]
    assert len(adapter_commands) == 1, (event, commands)
    # A re-run on a machine installed before the rename replaces the old-slug
    # registration for the same event instead of leaving two adapters firing.
    legacy_files = (f"{legacy_slug}-session-start.py", f"{legacy_slug}-pre-compact.sh", f"{legacy_slug}-session-end.sh")
    assert not [command for command in commands if any(command.endswith(name) for name in legacy_files)], (event, commands)
# A user hook whose path merely contains the old slug is not this adapter's and survives.
assert any(f"{legacy_slug}-notes/hook.sh" in h.get("command", "") for g in hooks["hooks"]["SessionStart"] for h in g["hooks"])
PY
then
  :
else
  fail "install: generated Codex configuration validates"
fi

cp "$CODEX_HOME/hooks.json" "$BOX/hooks.before"
printf 'stale-pin\n' > "$CODEX_HOME/hooks/graphify.pin"
( cd "$PROJECT" && HOME="$HOME_DIR" CODEX_HOME="$CODEX_HOME" bash "$INSTALL" ) \
  > "$BOX/install-again.log" 2>&1
assert_files_identical "$BOX/hooks.before" "$CODEX_HOME/hooks.json" \
  "install: hook registration is idempotent"
assert_files_identical "$REPO/.agents/graphify.pin" "$CODEX_HOME/hooks/graphify.pin" \
  "install: re-run refreshes the copied banner pin from the canonical source"

# A ~/.codex/AGENTS.md an earlier adapter rendered into is the user's file: this
# script never writes it again; install.sh lists the stale block for removal
# (tests/test-install-sh.sh, Case 9) and the file itself is never deleted (D8).
printf '# Personal\n\n<!-- %s:begin -->\nOLD\n<!-- %s:end -->\n' "$LEGACY_SLUG" "$LEGACY_SLUG" > "$CODEX_HOME/AGENTS.md"
cp "$CODEX_HOME/AGENTS.md" "$BOX/agents.seeded"
( cd "$PROJECT" && HOME="$HOME_DIR" CODEX_HOME="$CODEX_HOME" bash "$INSTALL" ) \
  > "$BOX/install-seeded.log" 2>&1
assert_files_identical "$BOX/agents.seeded" "$CODEX_HOME/AGENTS.md" \
  "install: a pre-seeded ~/.codex/AGENTS.md is left byte-identical — the adapter neither renders nor strips it"

HOOK_RESULT="$(printf '%s\n' '{"source":"startup"}' | HOME="$HOME_DIR" CODEX_HOME="$CODEX_HOME" \
  "$TEST_PYTHON" "$CODEX_HOME/hooks/jplugin-agentic-development-session-start.py")"
# Run it a second time before asserting anything. The shell hook's
# double-invocation guard is a Claude Code workaround that the adapter disables,
# because it keys on $PPID — which is 1 for every bash spawned from a native
# Windows process, collapsing all invocations onto one sentinel. Left enabled,
# only the very first run in a 5-minute window carries a banner, so a
# single-shot assertion passes on a clean machine and fails on a busy one.
HOOK_RESULT_AGAIN="$(printf '%s\n' '{"source":"startup"}' | HOME="$HOME_DIR" CODEX_HOME="$CODEX_HOME" \
  "$TEST_PYTHON" "$CODEX_HOME/hooks/jplugin-agentic-development-session-start.py")"
if "$TEST_PYTHON" - "$HOOK_RESULT" <<'PY'
import json
import sys
data = json.loads(sys.argv[1])
assert data["hookSpecificOutput"]["hookEventName"] == "SessionStart"
context = data["hookSpecificOutput"]["additionalContext"]
assert "SESSION START" in context, context[:200]
# The banner is non-ASCII, which is why the adapter must not let Python encode
# stdout with the platform default (cp1252 on Windows raises UnicodeEncodeError
# there and emits nothing). Asserting only on shape would not catch that.
assert any(ord(character) > 127 for character in context)
PY
then
  :
else
  fail "hook: SessionStart output validates as Codex JSON"
fi
assert_contains "$HOOK_RESULT_AGAIN" '"hookEventName": "SessionStart"' \
  "hook: repeat invocation still emits context"

# specs/plugin-resolved-payload.md AC8 on Codex: the banner runs from
# ~/.codex/hooks, so it is told where the install is and checks a vendoring
# project against ~/.agents, not against ~/.codex.
assert_file_contains "$CODEX_HOME/hooks/jplugin-root" "$R" \
  "install: the hook directory records the jplugin root"
VPROJECT="$(fixture_repo)"
mkdir -p "$VPROJECT/.agents/references" "$VPROJECT/.agents/skills/mine"
printf 'an older release\n' > "$VPROJECT/.agents/references/finding-model.md"
printf 'own\n' > "$VPROJECT/.agents/skills/mine/SKILL.md"
git -C "$VPROJECT" add -A && git -C "$VPROJECT" commit -qm init
VHOOK="$(cd "$VPROJECT" && printf '%s\n' '{"source":"startup"}' | HOME="$HOME_DIR" CODEX_HOME="$CODEX_HOME" \
  "$TEST_PYTHON" "$CODEX_HOME/hooks/jplugin-agentic-development-session-start.py")"
assert_contains "$VHOOK" "VENDORED HARNESS FILES — 1 file(s)" \
  "hook: on Codex a vendored copy is checked against the install"
assert_contains "$VHOOK" "$R" "hook: the vendored line names the ~/.agents install"

# A user cap above the policy's is diagnosed and kept; the install leaves the
# config byte-identical and a repeat install leaves the rendered agents alone.
MIG="$BOX/migration"
mkdir -p "$MIG/home/.codex/agents" "$MIG/home/.agents"
printf 'theme = "personal"\n[agents]\nmax_concurrent_threads_per_session = 5\n' > "$MIG/home/.codex/config.toml"
cp "$MIG/home/.codex/config.toml" "$MIG/config.before"
MIG_HOME="$MIG/home/.codex"
MIG_AGENTS="$MIG/home/.agents"
HOME="$MIG/home" CODEX_HOME="$MIG_HOME" AGENTS_HOME="$MIG_AGENTS" bash "$INSTALL" --preview > "$MIG/preview.log" 2>&1
assert_contains "$(cat "$MIG/preview.log")" 'exceeds policy' "preview: excess user cap diagnosed"
( umask 022; HOME="$MIG/home" CODEX_HOME="$MIG_HOME" AGENTS_HOME="$MIG_AGENTS" bash "$INSTALL" ) > "$MIG/install.log" 2>&1
assert_eq "0" "$?" "install: succeeds beside a personal cap"
assert_file_contains "$MIG_HOME/agents/planner.toml" 'jplugin-agentic-development:managed' "install: managed shape installed"
assert_files_identical "$MIG/config.before" "$MIG_HOME/config.toml" "install: user cap and unrelated config survive byte-identical"
cp "$MIG_HOME/agents/planner.toml" "$MIG/installed.before"
HOME="$MIG/home" CODEX_HOME="$MIG_HOME" AGENTS_HOME="$MIG_AGENTS" bash "$INSTALL" > "$MIG/repeat.log" 2>&1
assert_files_identical "$MIG/installed.before" "$MIG_HOME/agents/planner.toml" "repeat: rendered file is byte-identical"
assert_exit 1 "install: --adopt-legacy is no longer an option" -- \
  env HOME="$MIG/home" CODEX_HOME="$MIG_HOME" AGENTS_HOME="$MIG_AGENTS" bash "$INSTALL" --adopt-legacy

CONFIG_CASE="$BOX/config-update"
mkdir -p "$CONFIG_CASE/home/.codex"
printf 'theme = "personal"\n[agents]\nmax_custom_setting = 9\n[notice]\nhide_full_access_warning = true\n' > "$CONFIG_CASE/home/.codex/config.toml"
cp "$CONFIG_CASE/home/.codex/config.toml" "$CONFIG_CASE/before"
HOME="$CONFIG_CASE/home" CODEX_HOME="$CONFIG_CASE/home/.codex" bash "$INSTALL" --preview > "$CONFIG_CASE/preview.log" 2>&1
assert_contains "$(cat "$CONFIG_CASE/preview.log")" 'native cap missing' "config preview: missing native cap diagnosed"
assert_files_identical "$CONFIG_CASE/before" "$CONFIG_CASE/home/.codex/config.toml" "config preview: existing bytes unchanged"
HOME="$CONFIG_CASE/home" CODEX_HOME="$CONFIG_CASE/home/.codex" bash "$INSTALL" > "$CONFIG_CASE/install.log" 2>&1
assert_files_identical "$CONFIG_CASE/before" "$CONFIG_CASE/home/.codex/config.toml.bak" "config apply: original bytes backed up"
if "$TEST_PYTHON" - "$CONFIG_CASE/home/.codex/config.toml" <<'PY'
import sys
import tomllib
from pathlib import Path
config = tomllib.loads(Path(sys.argv[1]).read_text())
assert config["theme"] == "personal"
assert config["agents"]["max_custom_setting"] == 9
assert config["agents"]["max_concurrent_threads_per_session"] == 3
assert config["notice"]["hide_full_access_warning"] is True
PY
then
  pass "config apply: native cap and unrelated keys survive"
else
  fail "config apply: native cap and unrelated keys survive"
fi
cp "$CONFIG_CASE/home/.codex/config.toml" "$CONFIG_CASE/applied.before"
HOME="$CONFIG_CASE/home" CODEX_HOME="$CONFIG_CASE/home/.codex" bash "$INSTALL" > "$CONFIG_CASE/repeat.log" 2>&1
assert_files_identical "$CONFIG_CASE/applied.before" "$CONFIG_CASE/home/.codex/config.toml" "config repeat: no rewrite"

ALIAS_CASE="$BOX/legacy-cap-alias"
mkdir -p "$ALIAS_CASE/home/.codex"
printf 'theme = "personal"\n[agents]\nmax_threads = 5\n' > "$ALIAS_CASE/home/.codex/config.toml"
cp "$ALIAS_CASE/home/.codex/config.toml" "$ALIAS_CASE/before"
HOME="$ALIAS_CASE/home" CODEX_HOME="$ALIAS_CASE/home/.codex" bash "$INSTALL" --preview > "$ALIAS_CASE/preview.log" 2>&1
assert_contains "$(cat "$ALIAS_CASE/preview.log")" 'exceeds policy' "legacy cap alias: excess override diagnosed"
HOME="$ALIAS_CASE/home" CODEX_HOME="$ALIAS_CASE/home/.codex" bash "$INSTALL" > "$ALIAS_CASE/install.log" 2>&1
assert_files_identical "$ALIAS_CASE/before" "$ALIAS_CASE/home/.codex/config.toml" \
  "legacy cap alias: user override stays byte-identical"

DEFAULT_CASE="$BOX/global-default"
mkdir -p "$DEFAULT_CASE/home/.codex"
printf '[agents]\ndefault_subagent_model = "gpt-6-luna"\n' > "$DEFAULT_CASE/home/.codex/config.toml"
cp "$DEFAULT_CASE/home/.codex/config.toml" "$DEFAULT_CASE/before"
HOME="$DEFAULT_CASE/home" CODEX_HOME="$DEFAULT_CASE/home/.codex" bash "$INSTALL" --preview > "$DEFAULT_CASE/preview.log" 2>&1
assert_contains "$(cat "$DEFAULT_CASE/preview.log")" 'agents.default_subagent_model' "default preview: Ceiling conflict named"
if HOME="$DEFAULT_CASE/home" CODEX_HOME="$DEFAULT_CASE/home/.codex" bash "$INSTALL" > "$DEFAULT_CASE/install.log" 2>&1; then
  fail "default apply: global model cap refused"
else
  assert_files_identical "$DEFAULT_CASE/before" "$DEFAULT_CASE/home/.codex/config.toml" "default apply: personal config unchanged"
fi

EFFORT_CASE="$BOX/global-effort-default"
mkdir -p "$EFFORT_CASE/home/.codex"
printf '[agents]\ndefault_subagent_reasoning_effort = "low"\n' > "$EFFORT_CASE/home/.codex/config.toml"
cp "$EFFORT_CASE/home/.codex/config.toml" "$EFFORT_CASE/before"
HOME="$EFFORT_CASE/home" CODEX_HOME="$EFFORT_CASE/home/.codex" bash "$INSTALL" --preview > "$EFFORT_CASE/preview.log" 2>&1
assert_contains "$(cat "$EFFORT_CASE/preview.log")" 'agents.default_subagent_reasoning_effort' "effort preview: Ceiling conflict named"
if HOME="$EFFORT_CASE/home" CODEX_HOME="$EFFORT_CASE/home/.codex" bash "$INSTALL" > "$EFFORT_CASE/install.log" 2>&1; then
  fail "effort apply: global reasoning cap refused"
else
  assert_files_identical "$EFFORT_CASE/before" "$EFFORT_CASE/home/.codex/config.toml" "effort apply: personal config unchanged"
fi

CONFLICT="$BOX/conflict"
mkdir -p "$CONFLICT/home/.codex/agents"
printf 'name = "planner"\ndescription = "mine"\ndeveloper_instructions = "personal"\n' > "$CONFLICT/home/.codex/agents/planner.toml"
cp "$CONFLICT/home/.codex/agents/planner.toml" "$CONFLICT/personal.before"
if HOME="$CONFLICT/home" CODEX_HOME="$CONFLICT/home/.codex" bash "$INSTALL" > "$CONFLICT/result.log" 2>&1; then
  fail "install: personal role conflict is refused"
else
  assert_files_identical "$CONFLICT/personal.before" "$CONFLICT/home/.codex/agents/planner.toml" "install: personal conflict stays byte-identical"
fi

INVALID="$BOX/invalid"
mkdir -p "$INVALID/home/.codex/agents"
printf 'this is not toml = [\n' > "$INVALID/home/.codex/agents/planner.toml"
cp "$INVALID/home/.codex/agents/planner.toml" "$INVALID/before"
if HOME="$INVALID/home" CODEX_HOME="$INVALID/home/.codex" bash "$INSTALL" > "$INVALID/result.log" 2>&1; then
  fail "install: invalid TOML is refused"
else
  assert_files_identical "$INVALID/before" "$INVALID/home/.codex/agents/planner.toml" "install: invalid TOML stays byte-identical"
fi

LINK_CASE="$BOX/dangling-link"
mkdir -p "$LINK_CASE/home/.codex/agents"
ln -s "$LINK_CASE/missing-personal-target" "$LINK_CASE/home/.codex/agents/planner.toml"
if [ -L "$LINK_CASE/home/.codex/agents/planner.toml" ]; then
  if HOME="$LINK_CASE/home" CODEX_HOME="$LINK_CASE/home/.codex" bash "$INSTALL" > "$LINK_CASE/result.log" 2>&1; then
    fail "install: dangling personal link is refused"
  else
    assert_true "install: dangling personal link remains" \
      -- test -L "$LINK_CASE/home/.codex/agents/planner.toml"
  fi
fi

WRONG="$BOX/wrong-managed"
mkdir -p "$WRONG/home/.codex/agents"
printf '# jplugin-agentic-development:managed\nname = "another-agent"\ndescription = "mine"\ndeveloper_instructions = "keep"\n' > "$WRONG/home/.codex/agents/planner.toml"
cp "$WRONG/home/.codex/agents/planner.toml" "$WRONG/before"
if HOME="$WRONG/home" CODEX_HOME="$WRONG/home/.codex" bash "$INSTALL" > "$WRONG/result.log" 2>&1; then
  fail "install: marked wrong-identity file is refused"
else
  assert_files_identical "$WRONG/before" "$WRONG/home/.codex/agents/planner.toml" \
    "install: marked wrong-identity file stays byte-identical"
fi

OLD_PY="$BOX/old-python"
mkdir -p "$OLD_PY/bin"
printf '#!/bin/sh\nexit 1\n' > "$OLD_PY/bin/python3"
chmod +x "$OLD_PY/bin/python3"
if PATH="$OLD_PY/bin:$PATH" HOME="$OLD_PY/home" CODEX_HOME="$OLD_PY/home/.codex" bash "$INSTALL" > "$OLD_PY/result.log" 2>&1; then
  fail "installer: unsupported Python refused"
else
  assert_contains "$(cat "$OLD_PY/result.log")" 'Python 3.11 or newer' "installer: minimum runtime diagnosed"
  assert_file_absent "$OLD_PY/home/.codex" \
    "installer: runtime preflight wrote no files"
fi

# Issue #510: launcher changes must reconcile the exact installed adapter only.
if "$TEST_PYTHON" - "$RENDERER" "$BOX" <<'PY510'
import json
import shlex
import subprocess
import sys
from pathlib import Path

renderer, box = map(Path, sys.argv[1:])
path = box / "hook reconciliation" / "hooks.json"
path.parent.mkdir()
adapter = str(path.parent / "jplugin-agentic-development-session-start.py")
unrelated = {"type": "command", "command": "echo unrelated"}
other_adapter = {"type": "command", "command": "python3 /other/jplugin-agentic-development-session-start.py"}
personal_script = {"type": "command", "command": f"python3 /personal/check-config.py {shlex.quote(adapter)}"}
compound = {"type": "command", "command": f"python3 /personal/check-config.py && python3 {shlex.quote(adapter)}"}
group = {"matcher": "startup", "hooks": [unrelated, {"type": "command", "command": f"'/old environment/bin/python' {shlex.quote(adapter)}"}, personal_script, compound, other_adapter]}
duplicates = {"hooks": [
    {"type": "command", "command": f'/usr/bin/env python3 "{adapter}"'},
    {"type": "command", "command": shlex.quote(adapter)},
]}
path.write_text(json.dumps({"hooks": {"SessionStart": [group, duplicates]}, "personal": True}))
canonical = f"/usr/bin/python3 {shlex.quote(adapter)}"
args = [sys.executable, str(renderer), "--merge-hooks", str(path), canonical, "bash /compact", "bash /end"]
subprocess.run(args, check=True)
data = json.loads(path.read_text())
hooks = data["hooks"]["SessionStart"]
commands = [h["command"] for g in hooks for h in g["hooks"]]
assert commands.count(canonical) == 1, commands
assert len(commands) == 5, commands
assert not any("old environment" in c for c in commands), commands
assert hooks[0]["hooks"][0] == unrelated
assert hooks[0]["hooks"][-1] == other_adapter
assert hooks[0]["hooks"][2:4] == [personal_script, compound], hooks
assert hooks[0]["matcher"] == "startup"
assert data["personal"] is True
before = path.read_bytes()
subprocess.run(args, check=True)
assert path.read_bytes() == before
PY510
then
  pass "hooks: interpreter changes reconcile one exact adapter, preserve unrelated hooks and repeat identically"
else
  fail "hooks: interpreter changes reconcile one exact adapter, preserve unrelated hooks and repeat identically"
fi

# Issue #601: a mixed hooks.json — the pre-rename adapter on every event, the
# unverified "workflow_*" aliases seen beside it on a real machine, a compound
# command that names the pre-rename file (ambiguous), and unrelated hooks.
if "$TEST_PYTHON" - "$RENDERER" "$BOX" "$LEGACY_SLUG" <<'PY601'
import json
import shlex
import subprocess
import sys
from pathlib import Path

renderer, box, legacy = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
path = box / "mixed hooks" / "hooks.json"
path.parent.mkdir()
h = lambda command: {"type": "command", "command": command}
adapter = lambda name: shlex.quote(str(path.parent / f"jplugin-agentic-development-{name}"))
start = f"python3 {adapter('session-start.py')}"
compact = f"bash {adapter('pre-compact.sh')}"
end = f"bash {adapter('session-end.sh')}"
aliases = {
    "SessionStart": "python3 ~/.codex/hooks/workflow_session_start.py",
    "PreCompact": "bash ~/.codex/hooks/workflow-pre-compact.sh",
    "SessionEnd": "python3 ~/.codex/hooks/workflow_session_end.py",
}
ambiguous = f"bash /mine/wrap.sh && python3 /old/{legacy}-session-start.py"
original = {
    "hooks": {
        "SessionStart": [
            {"matcher": "startup", "hooks": [h("echo first"), h(f"python3 /old/{legacy}-session-start.py"), h("echo after")]},
            {"hooks": [h(aliases["SessionStart"]), h(ambiguous)]},
        ],
        "PreCompact": [{"hooks": [h(f"bash /old/{legacy}-pre-compact.sh"), h(aliases["PreCompact"])]}],
        "SessionEnd": [{"hooks": [h(aliases["SessionEnd"]), h("echo bye")]}],
        "Stop": [{"hooks": [h("echo stop")]}],
    },
    "personal": True,
}
path.write_text(json.dumps(original))
before = path.read_bytes()
args = [sys.executable, str(renderer), "--merge-hooks", str(path), start, compact, end]

preview = subprocess.run(args + ["--preview"], check=True, capture_output=True, text=True).stdout
assert path.read_bytes() == before, "preview wrote the file"
assert not (path.parent / "hooks.json.jplugin-backup").exists(), "preview wrote a backup"
assert "would merge lifecycle hooks" in preview, preview
for event, command in aliases.items():
    assert f"{event}: {command}" in preview, (event, preview)
assert f"SessionStart: {ambiguous}" in preview, preview
assert "user scope" in preview and "disable that exact entry in /hooks" in preview, preview

run = subprocess.run(args, check=True, capture_output=True, text=True).stdout
assert path.with_name("hooks.json.jplugin-backup").read_bytes() == before, "backup is the file as it was"
data = json.loads(path.read_text())
hooks = data["hooks"]
commands = lambda event: [x["command"] for g in hooks[event] for x in g["hooks"]]
# The pre-rename entry is replaced where it stood: the hooks around it keep
# their positions, so position-keyed hook state in Codex stays theirs.
assert hooks["SessionStart"][0] == {"matcher": "startup", "hooks": [h("echo first"), h(start), h("echo after")]}, hooks
assert hooks["SessionStart"][1]["hooks"] == [h(aliases["SessionStart"]), h(ambiguous)], hooks
assert hooks["PreCompact"] == [{"hooks": [h(compact), h(aliases["PreCompact"])]}], hooks
assert hooks["SessionEnd"] == [{"hooks": [h(aliases["SessionEnd"]), h("echo bye")]}, {"hooks": [h(end)]}], hooks
assert hooks["Stop"] == original["hooks"]["Stop"] and data["personal"] is True
for event, command in (("SessionStart", start), ("PreCompact", compact), ("SessionEnd", end)):
    assert commands(event).count(command) == 1, (event, commands(event))
    assert f"{event}: {command}" in run.split("Review")[1], run
assert "this installer approves nothing" in run and "to undo, copy back" in run, run

after = path.read_bytes()
again = subprocess.run(args, check=True, capture_output=True, text=True).stdout
assert path.read_bytes() == after, "re-run changed the file"
assert path.with_name("hooks.json.jplugin-backup").read_bytes() == before, "re-run replaced the backup"
assert "already current" in again and "Review" not in again, again

path.write_bytes(path.with_name("hooks.json.jplugin-backup").read_bytes())
assert path.read_bytes() == before, "copying the backup back restores the file"

# The current handler beside a pre-rename one is the one kept, where it stands,
# and a Windows path still identifies the pre-rename file.
both = path.with_name("both.json")
both.write_text(json.dumps({"hooks": {
    "SessionStart": [{"hooks": [h(f"python3 /old/{legacy}-session-start.py")]}, {"hooks": [h("echo mid")]},
                     {"hooks": [h(start), h("echo after")]}],
    "PreCompact": [{"hooks": [h(f"bash C:\\Users\\me\\.codex\\hooks\\{legacy}-pre-compact.sh")]}],
}}))
out = subprocess.run([sys.executable, str(renderer), "--merge-hooks", str(both), start, compact, end],
                     check=True, capture_output=True, text=True).stdout
hooks = json.loads(both.read_text())["hooks"]
assert hooks["SessionStart"] == [{"hooks": [h("echo mid")]}, {"hooks": [h(start), h("echo after")]}], hooks
assert hooks["PreCompact"] == [{"hooks": [h(compact)]}], hooks
# Emptying the first group moved every SessionStart hook after it: each is named.
review = out.split("Review")[1]
for moved in ("echo mid", start, "echo after"):
    assert f"SessionStart: {moved} (moved)" in review, out

# A group that was already empty moves nothing: the run reports the hooks current.
empty = path.with_name("empty.json")
empty.write_text(json.dumps({"hooks": {"SessionStart": [{"hooks": []}, {"hooks": [h("echo mine"), h(start)]}],
                                       "PreCompact": [{"hooks": [h(compact)]}], "SessionEnd": [{"hooks": [h(end)]}]}}))
out = subprocess.run([sys.executable, str(renderer), "--merge-hooks", str(empty), start, compact, end],
                     check=True, capture_output=True, text=True).stdout
assert "already current" in out and "(moved)" not in out, out

# The backup is the file's bytes, CRLF line endings included.
crlf = path.with_name("crlf.json")
crlf.write_bytes(json.dumps({"hooks": {"SessionStart": [{"hooks": [h("echo first")]}]}}, indent=1).replace("\n", "\r\n").encode())
crlf_before = crlf.read_bytes()
subprocess.run([sys.executable, str(renderer), "--merge-hooks", str(crlf), start, compact, end],
               check=True, capture_output=True)
assert crlf.with_name("crlf.json.jplugin-backup").read_bytes() == crlf_before, "CRLF backup differs"
PY601
then
  pass "hooks: mixed fixture — preview writes nothing; one adapter per event in place; aliases and ambiguous entries named, never edited; backup undoes; re-run changes nothing; a current handler is the one kept; Windows paths match"
else
  fail "hooks: mixed fixture — preview writes nothing; one adapter per event in place; aliases and ambiguous entries named, never edited; backup undoes; re-run changes nothing; a current handler is the one kept; Windows paths match"
fi

# An activated disposable venv must not become the installed hook's runtime.
if "$TEST_PYTHON" - "$INSTALL" "$BOX" <<'PY510'
import json
import os
import shutil
import shlex
import subprocess
import sys
import venv
from pathlib import Path

installer, box = map(Path, sys.argv[1:])
venv_path = box / "disposable environment"
venv.create(venv_path, with_pip=False)
bin_dir = venv_path / ("Scripts" if os.name == "nt" else "bin")
home = box / "runtime home"
codex = home / ".codex"
env = dict(os.environ, HOME=str(home), CODEX_HOME=str(codex), AGENTS_HOME=str(home / ".agents"), PATH=str(bin_dir) + os.pathsep + os.environ["PATH"])
subprocess.run(["bash", str(installer)], env=env, check=True, stdout=subprocess.DEVNULL)
path = codex / "hooks.json"
command = json.loads(path.read_text())["hooks"]["SessionStart"][0]["hooks"][0]["command"]
assert str(venv_path) not in shlex.split(command)[0], command
before = path.read_bytes()
shutil.rmtree(venv_path)
result = subprocess.run(["bash", "-c", command], input='{"source":"startup"}', text=True, capture_output=True, env=env, check=True)
assert json.loads(result.stdout)["hookSpecificOutput"]["hookEventName"] == "SessionStart"
subprocess.run(["bash", str(installer)], env=env, check=True, stdout=subprocess.DEVNULL)
assert path.read_bytes() == before
PY510
then
  pass "install: hook survives removal of the activating virtual environment and reinstalls identically"
else
  fail "install: hook survives removal of the activating virtual environment and reinstalls identically"
fi


# A persona the template retired keeps its rendered TOML (the copy is additive):
# named with its path, never deleted and never given a removal command, because a
# marker does not prove the content is unchanged; the user's own TOML is never named.
RBOX="$(fixture_dir)"; RHOME="$RBOX/my home"; RCODEX="$RHOME/.codex"
mkdir -p "$RCODEX/agents" "$RBOX/project"
printf '# %s:managed\nname = "code-debugger"\n' "jplugin-agentic-development" > "$RCODEX/agents/code-debugger.toml"
printf '# %s:managed\nname = "old-agent"\n' "$LEGACY_SLUG" > "$RCODEX/agents/old-agent.toml"
printf '\xe9t\xe9\n' > "$RCODEX/agents/latin1-agent.toml"
mkdir -p "$RCODEX/agents/dir-agent.toml"   # a directory: reading it raises OSError
ln -s "$RCODEX/agents/missing-target" "$RCODEX/agents/dangling-agent.toml"
printf 'name = "my-agent"\n' > "$RCODEX/agents/my-agent.toml"
cp "$RCODEX/agents/code-debugger.toml" "$RBOX/code-debugger.before"
( cd "$RBOX/project" && HOME="$RHOME" CODEX_HOME="$RCODEX" bash "$INSTALL" --preview ) > "$RBOX/preview.log" 2>&1 </dev/null
assert_contains "$(cat "$RBOX/preview.log")" "retired jplugin agents still installed: code-debugger old-agent" \
  "preview: retired managed personas are named before anything is installed"
assert_files_identical "$RBOX/code-debugger.before" "$RCODEX/agents/code-debugger.toml" "preview: the retired TOML is left unchanged"
assert_contains "$(cat "$RBOX/preview.log")" "would merge lifecycle hooks in $RCODEX/hooks.json" \
  "preview: the hook merge is reported (issue #601)"
assert_file_absent "$RCODEX/hooks.json" "preview: ... and hooks.json is not written"
( cd "$RBOX/project" && HOME="$RHOME" CODEX_HOME="$RCODEX" bash "$INSTALL" ) > "$RBOX/install.log" 2>&1 </dev/null
assert_contains "$(cat "$RBOX/install.log")" "retired jplugin agents still installed: code-debugger old-agent" \
  "install: retired personas under the current and the pre-rename marker are named"
assert_contains "$(cat "$RBOX/install.log")" "no skill of this release dispatches them" \
  "install: the notice says no skill dispatches a retired persona"
assert_not_contains "$(cat "$RBOX/install.log")" "keep them until every project has synced" \
  "install: the notice no longer says to keep retired personas"
assert_contains "$(cat "$RBOX/install.log")" "the agent policy maps code-debugger to builder" \
  "install: the successor comes from the policy's [retired_roles] table"
assert_not_contains "$(cat "$RBOX/install.log")" "maps old-agent" \
  "install: a retired name with no [retired_roles] entry is given no successor"
assert_contains "$(cat "$RBOX/install.log")" "        $RCODEX/agents/code-debugger.toml" \
  "install: each retired file is named by its full path, under a spaced home too"
assert_contains "$(cat "$RBOX/install.log")" "a marker does not show whether you edited them, so no removal command is printed" \
  "install: the notice says why it prints no removal command"
assert_not_contains "$(cat "$RBOX/install.log")" "rm -f" \
  "install: a marker-only match never gets a destructive command"
assert_not_contains "$(cat "$RBOX/install.log")" "latin1-agent" "install: a non-UTF-8 personal TOML is neither named nor fatal"
assert_not_contains "$(cat "$RBOX/install.log")" "my-agent" "install: the user's own TOML is never named"
assert_file_exists "$RCODEX/agents/code-debugger.toml" "install: ... and never deleted"
assert_not_contains "$(cat "$RBOX/install.log")" "dir-agent" "install: an unreadable agents entry is skipped, not named"
assert_contains "$(cat "$RBOX/install.log")" "installed canonical skills" \
  "install: unreadable and non-UTF-8 entries never abort the install"

# #475: --preview lists what the real run would prune and removes nothing; the
# real run then removes the unchanged copy of a file the template moved.
PCASE="$BOX/prune-preview"
stale=.agents/skills/build/references/subagent-resilience.md
gone="$(git -C "$REPO" log --full-history --diff-filter=D -1 --format=%H -- "$stale" 2>/dev/null)"
if [ -n "$gone" ] && [ "$(git -C "$REPO" rev-parse --is-shallow-repository)" != true ]; then
  mkdir -p "$PCASE/home/.codex" "$PCASE/home/.agents/skills/build/references"
  git -C "$REPO" show "$gone^:$stale" > "$PCASE/home/.agents/skills/build/references/subagent-resilience.md"
  HOME="$PCASE/home" CODEX_HOME="$PCASE/home/.codex" AGENTS_HOME="$PCASE/home/.agents" bash "$INSTALL" --preview > "$PCASE/preview.log" 2>&1
  assert_contains "$(cat "$PCASE/preview.log")" "would remove 1 file(s)" "prune preview: the removal is listed"
  assert_file_exists "$PCASE/home/.agents/skills/build/references/subagent-resilience.md" "prune preview: nothing is removed"
  HOME="$PCASE/home" CODEX_HOME="$PCASE/home/.codex" AGENTS_HOME="$PCASE/home/.agents" bash "$INSTALL" > "$PCASE/install.log" 2>&1
  assert_file_absent "$PCASE/home/.agents/skills/build/references/subagent-resilience.md" "prune: the real run removes it"
else
  skip "prune preview: needs full history for $stale"
fi

finish
