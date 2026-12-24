#!/usr/bin/env bash
# tests/test-pi-models.sh — the Pi model map has one home, the operator's layers win
# in the documented order, and PI_SETUP.md prints what the default map resolves to.
#
# WHY THIS EXISTS
#
# The model IDs a Pi operator runs every role on used to live only in PI_SETUP.md's
# copy-paste JSON blocks, so changing a model meant editing the plugin and opening a
# PR. They now live in config/pi-models.toml with an operator override layer, and
# three properties have to hold for that to be true:
#
#   - the plugin default is the flash build the plugin ships, and the roles that must
#     stay pinned stay pinned: oracle (a floor `inherit` cannot express) to the planner
#     model, reviewer to the Ceiling directive `inherit`;
#   - precedence is env > local file > plugin default, a missing local file is the
#     ordinary case, and a *named* path that is not there is an error rather than a
#     silent fallback to the plugin's value;
#   - PI_SETUP.md's `subagents` block is the render output, so the page an operator
#     copies and the config the plugin ships cannot drift apart.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
CLI="$(under_test scripts/pi-models)"
MODELS_CONFIG="$(under_test config/pi-models.toml)"
under_test PI_SETUP.md >/dev/null
under_test README.md >/dev/null
BOX="$(fixture_dir)"

# `$XDG_EMPTY` is an XDG config dir with no jplugin/pi-models.toml in it — the state
# of a machine where the operator configured nothing. `CLEAN` prefixes every run with
# that dir and with each model variable cleared, so nothing on the machine running the
# suite can change a verdict; a case that wants a variable writes `<VAR>=<value>`
# after `${CLEAN[@]}`.
XDG_EMPTY="$BOX/xdg-empty"
mkdir -p "$XDG_EMPTY"
CLEAN=(env -u JPLUGIN_PI_MODEL -u JPLUGIN_PI_MODELS_FILE
           -u JPLUGIN_PI_MODEL_WORKER -u JPLUGIN_PI_MODEL_ORACLE
           -u JPLUGIN_PI_MODEL_REVIEWER -u JPLUGIN_PI_MODEL_CONTEXT_BUILDER
           -u JPLUGIN_PI_MODEL_SCOUT XDG_CONFIG_HOME="$XDG_EMPTY")

# --- 1. The plugin default is the 1214 flash build ---------------------------
assert_exit 0 "render with nothing configured: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$CLI" render --defaults "$MODELS_CONFIG"
rendered="$output"
assert_file_absent "$XDG_EMPTY/jplugin/pi-models.toml" "reading never creates the local map"
assert_not_contains "$rendered" "vendor/" "default: nothing configured means no override leaked in"
assert_contains "$rendered" '"defaultModel": "openrouter/deepseek/deepseek-v4.1-flash-1214"' \
  "default: the plugin ships the 1214 flash build as defaultModel"
assert_contains "$rendered" '"model": "openrouter/deepseek/deepseek-v4.1-flash-1214"' \
  "default: the flash tier (worker, scout, context-builder, researcher) is the 1214 build"
assert_contains "$rendered" '"thinking": "off"' "default: scout keeps its thinking level"
assert_contains "$rendered" '"model": "inherit"' "default: reviewer carries the Pi Ceiling directive"
assert_contains "$rendered" '"disabled": true' "default: advisor stays disabled"
assert_contains "$rendered" '"maxSubagentSpawnsPerSession": 30' "default: the caps are rendered too"

# oracle must stay pinned: `inherit` cannot express the planner floor, so a default
# that resolved it to `inherit` would be a regression the floor exists to block.
assert_contains "$rendered" '"model": "openrouter/deepseek/deepseek-v4-pro"' \
  "default: oracle stays pinned to the planner model rather than inheriting"

# --- 2. Precedence: env > local file > plugin default ------------------------
cat > "$BOX/local.toml" <<'TOML'
schema_version = 1

[subagents]
default = "openrouter/vendor/from-local-file"

[subagents.agents.worker]
model = "openrouter/vendor/local-worker"
TOML

assert_exit 0 "show with a local file: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$CLI" show --local "$BOX/local.toml" --defaults "$MODELS_CONFIG"
assert_contains "$output" '"default": "openrouter/vendor/from-local-file"' \
  "precedence: the local file's default wins over the plugin default"
assert_contains "$output" "file:$BOX/local.toml" "precedence: the local file is named as the source"

assert_exit 0 "show with env and local file: exit status" \
  -- "${CLEAN[@]}" JPLUGIN_PI_MODEL=openrouter/vendor/from-env \
     "$TEST_PYTHON" "$CLI" show --local "$BOX/local.toml" --defaults "$MODELS_CONFIG"
assert_contains "$output" '"default": "openrouter/vendor/from-env"' \
  "precedence: the environment wins over the local file"
assert_contains "$output" '"env:JPLUGIN_PI_MODEL"' "precedence: the env var is named as the source"

assert_exit 0 "show with a per-agent env var: exit status" \
  -- "${CLEAN[@]}" JPLUGIN_PI_MODEL_WORKER=openrouter/vendor/env-worker \
     "$TEST_PYTHON" "$CLI" show --defaults "$MODELS_CONFIG"
assert_contains "$output" '"openrouter/vendor/env-worker"' \
  "precedence: JPLUGIN_PI_MODEL_<AGENT> overrides that agent only"
assert_contains "$output" '"env:JPLUGIN_PI_MODEL_WORKER"' \
  "precedence: the per-agent env var is named as the source"
assert_contains "$output" '"model": "openrouter/deepseek/deepseek-v4-pro"' \
  "precedence: an env override of one agent leaves the others alone"

# The env var keeps the entry's other keys: worker has no thinking level of its own,
# so check the one agent that does (scout's `off`).
assert_exit 0 "show with an env override of an agent that has a thinking level: exit status" \
  -- "${CLEAN[@]}" JPLUGIN_PI_MODEL_SCOUT=openrouter/vendor/env-scout \
     "$TEST_PYTHON" "$CLI" show --defaults "$MODELS_CONFIG"
assert_contains "$output" '"openrouter/vendor/env-scout"' "precedence: scout's model comes from the env"
assert_contains "$output" '"thinking": "off"' "precedence: an env model override keeps the entry's thinking level"

# --- 3. A partial local file overrides only what it names -------------------
cat > "$BOX/partial.toml" <<'TOML'
schema_version = 1

[subagents.agents.scout]
model = "openrouter/vendor/partial-scout"
TOML
assert_exit 0 "render with a partial file: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$CLI" render --local "$BOX/partial.toml" --defaults "$MODELS_CONFIG"
assert_contains "$output" '"model": "openrouter/vendor/partial-scout"' "partial: the overridden agent is rendered"
assert_contains "$output" '"defaultModel": "openrouter/deepseek/deepseek-v4.1-flash-1214"' \
  "partial: a default the file does not name stays the plugin's"
assert_contains "$output" '"maxSubagentSpawnsPerSession": 30' \
  "partial: the caps the file does not name stay the plugin's"
assert_contains "$output" '"model": "inherit"' "partial: reviewer keeps the Ceiling directive"

# --- 4. Nothing configured is the normal state -------------------------------
# The default local path does not exist on a fresh machine, and that must not be an
# error. An operator who configured nothing gets the plugin's default map.
empty_xdg="$XDG_EMPTY"
assert_exit 0 "show with no local file at the default path: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$CLI" show --defaults "$MODELS_CONFIG"
assert_contains "$output" '"default": "openrouter/deepseek/deepseek-v4.1-flash-1214"' \
  "compat: an operator who configured nothing gets the plugin default"
assert_contains "$output" "file:$MODELS_CONFIG" "compat: the plugin's own file is reported as the source"

# ...and the local file the operator's default path names is read when it is there.
mkdir -p "$empty_xdg/jplugin"
printf 'schema_version = 1\n\n[subagents]\ndefault = "openrouter/vendor/xdg-default"\n' \
  > "$empty_xdg/jplugin/pi-models.toml"
assert_exit 0 "show with a local file at the default path: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$CLI" show --defaults "$MODELS_CONFIG"
assert_contains "$output" '"default": "openrouter/vendor/xdg-default"' \
  "compat: the XDG local file is the override the documentation names"
rm -f "$empty_xdg/jplugin/pi-models.toml"

# A path the operator named that is not there is an error, not a silent fallback.
assert_exit 2 "a named local file that is missing: exit status" \
  -- "${CLEAN[@]}" JPLUGIN_PI_MODELS_FILE="$BOX/nonesuch.toml" \
     "$TEST_PYTHON" "$CLI" show --defaults "$MODELS_CONFIG"
assert_contains "$output" "model map not found" \
  "a named local file that is missing is refused rather than silently ignored"
assert_exit 2 "--local that is missing: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$CLI" show --local "$BOX/nonesuch.toml" --defaults "$MODELS_CONFIG"

# --- 5. Values that cannot be dispatched are refused -------------------------
printf 'schema_version = 1\n\n[subagents]\ndefault = "deepseek-bare-alias"\n' > "$BOX/bare.toml"
assert_exit 2 "a bare alias as defaultModel: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$CLI" show --local "$BOX/bare.toml" --defaults "$MODELS_CONFIG"
assert_contains "$output" "provider-qualified id" "a bare alias is refused with its reason"

printf 'schema_version = 1\n\n[subagents.agents.worker]\nmodel = "deepseek-bare-alias"\n' > "$BOX/bare-agent.toml"
assert_exit 2 "a bare alias on an agent entry: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$CLI" show --local "$BOX/bare-agent.toml" --defaults "$MODELS_CONFIG"

printf 'schema_version = 1\n\n[subagents]\ndefault = "openrouter/vendor/ok"\n' > "$BOX/env-bare.toml"
assert_exit 2 "a bare alias from the environment: exit status" \
  -- "${CLEAN[@]}" JPLUGIN_PI_MODEL=no-slash "$TEST_PYTHON" "$CLI" show --defaults "$MODELS_CONFIG"

printf 'schema_version = 2\n\n[subagents]\ndefault = "openrouter/vendor/ok"\n' > "$BOX/version.toml"
assert_exit 2 "an unknown schema version: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$CLI" show --local "$BOX/version.toml" --defaults "$MODELS_CONFIG"
assert_contains "$output" "unsupported schema version" "an unknown schema version is refused"

printf 'schema_version = 1\n\n[subagents.agents.advisor]\nmodel = "openrouter/vendor/ok"\ndisabled = true\n' > "$BOX/nodisable.toml"
assert_exit 2 "a model on a disabled agent: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$CLI" show --local "$BOX/nodisable.toml" --defaults "$MODELS_CONFIG"
assert_contains "$output" "a disabled agent takes no model" \
  "a disabled agent with a model is refused rather than half-applied"

printf 'schema_version = 1\n\n[subagents.limits]\nunknownCap = 3\n' > "$BOX/cap.toml"
assert_exit 2 "an unknown limits key: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$CLI" show --local "$BOX/cap.toml" --defaults "$MODELS_CONFIG"
assert_contains "$output" "unknown subagents.limits key" "an unknown cap is refused rather than ignored"

# --- 6. PI_SETUP.md prints the render output --------------------------------
# The page an operator copies and the map the plugin ships are one fact. Without this
# the block in PI_SETUP.md silently becomes a second, stale copy — the duplication
# this config file exists to end. The checker is a file, not a heredoc: the library
# runs every command with stdin closed.
cat > "$BOX/pi_setup_drift.py" <<'PY'
import json
import re
import subprocess
import sys

guide, cli, defaults = sys.argv[1:4]
text = open(guide, encoding="utf-8").read()
blocks = [block for block in re.findall(r"```json\n(.*?)```", text, re.DOTALL)
          if '"subagents"' in block]
if not blocks:
    sys.exit("PI_SETUP.md has no ```json block declaring a subagents object")
try:
    documented = json.loads("{" + blocks[0] + "}")["subagents"]
except (ValueError, KeyError) as exc:
    sys.exit(f"PI_SETUP.md's subagents block is not parseable JSON: {exc}")
# No --local: the checker inherits this process's XDG_CONFIG_HOME, which the test
# points at an empty directory, so the render is the plugin default alone.
rendered = json.loads(subprocess.run(
    [sys.executable, cli, "render", "--defaults", defaults],
    capture_output=True, text=True, check=True).stdout)
if documented != rendered:
    only_doc = {key: value for key, value in documented.items() if rendered.get(key) != value}
    only_render = {key: value for key, value in rendered.items() if documented.get(key) != value}
    sys.exit("PI_SETUP.md's subagents block is not what scripts/pi-models render prints.\n"
             f"  PI_SETUP.md only: {json.dumps(only_doc, sort_keys=True)}\n"
             f"  render only:       {json.dumps(only_render, sort_keys=True)}")
PY
assert_exit 0 "PI_SETUP drift check: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$BOX/pi_setup_drift.py" "$REPO/PI_SETUP.md" "$CLI" \
     "$MODELS_CONFIG"
if [ "$status" -ne 0 ]; then fail "PI_SETUP.md's subagents block matches the rendered default map" "$output"; fi
pass "PI_SETUP.md's subagents block matches the rendered default map"

# A PI_SETUP.md whose block has drifted must fail, or the check above proves nothing.
cat > "$BOX/drifted.md" <<'MD'
```json
"subagents": {
  "defaultModel": "openrouter/vendor/drifted",
  "agentOverrides": { "reviewer": { "model": "inherit" } }
}
```
MD
assert_exit 1 "a drifted PI_SETUP block: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$BOX/pi_setup_drift.py" "$BOX/drifted.md" "$CLI" \
     "$MODELS_CONFIG"
assert_contains "$output" "PI_SETUP.md only" "a drifted block is reported with what differs"

# --- 7. The operator can find the override without reading the code --------
# AC7: an override nobody documents is not an override. The page names the plugin's
# home, the local file, and the two variables, and the README points at the pair.
assert_file_contains PI_SETUP.md "config/pi-models.toml" \
  "docs: PI_SETUP.md names the file the default IDs come from"
assert_file_contains PI_SETUP.md "JPLUGIN_PI_MODEL" \
  "docs: PI_SETUP.md names the environment variable that overrides the default model"
assert_file_contains PI_SETUP.md "JPLUGIN_PI_MODEL_<AGENT>" \
  "docs: PI_SETUP.md names the per-agent environment variable"
assert_file_contains PI_SETUP.md "JPLUGIN_PI_MODELS_FILE" \
  "docs: PI_SETUP.md names the variable that points at another local file"
assert_file_matches PI_SETUP.md '\$\{XDG_CONFIG_HOME:-[^}]*\}/jplugin/pi-models\.toml' \
  "docs: PI_SETUP.md gives the local file's path"
assert_file_contains PI_SETUP.md "scripts/pi-models render" \
  "docs: PI_SETUP.md says how to print the block with the operator's values"
assert_file_contains PI_SETUP.md "scripts/pi-models show" \
  "docs: PI_SETUP.md says how to see which layer answered"
assert_file_contains README.md "config/pi-models.toml" \
  "docs: README.md names the Pi side of the config layer next to the Codex policy"
assert_file_contains README.md "scripts/pi-models render" "docs: README.md names the render command"

finish
