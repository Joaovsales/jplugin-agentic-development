#!/usr/bin/env bash
# tests/test-pi-models.sh — the Pi model map has one home, the operator's layers win
# in the documented order, and every id PI_SETUP.md prints is what the map resolves to.
#
# WHY THIS EXISTS
#
# The model IDs a Pi operator pastes into three files — settings.json's `subagents`
# block and `defaultModel`, presets.json's per-preset model — used to live only as
# text in PI_SETUP.md, so changing a model meant editing the plugin and opening a
# PR. They now live in config/pi-models.toml with an operator override layer, and
# four properties have to hold for that to be true:
#
#   - the plugin default is the flash build the plugin ships, and the roles that must
#     stay pinned stay pinned: oracle (a floor `inherit` cannot express) to the planner
#     model, reviewer to the Ceiling directive `inherit`;
#   - precedence is env > local file > plugin default, a missing local file is the
#     ordinary case, and a *named* path that is not there is an error rather than a
#     silent fallback to the plugin's value;
#   - a local file is merged into the default key by key, so an entry naming only
#     `thinking` does not drop the `inherit` that makes reviewer a Ceiling role;
#   - every id in PI_SETUP.md — the subagents block, the session default, the presets
#     and the AGENTS.md example — is what the map resolves to, so the page an operator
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
# that dir and with *every* model variable the caller's environment carries cleared:
# the list is read from the environment rather than hardcoded, because a variable this
# file never names (`JPLUGIN_PI_MODEL_DELEGATE`, `_RESEARCHER`) still changes a verdict.
# A case that wants one writes `<VAR>=<value>` after `${CLEAN[@]}`.
XDG_EMPTY="$BOX/xdg-empty"
mkdir -p "$XDG_EMPTY"
CLEAN=(env)
for var in $(compgen -e | grep '^JPLUGIN_PI_' || true); do CLEAN+=(-u "$var"); done
CLEAN+=(XDG_CONFIG_HOME="$XDG_EMPTY")

# json_path <path> — <path> as it appears inside the JSON a native program prints: the
# argv form it received (Git Bash rewrites a path argument to `C:\...` form) with the
# backslashes a JSON string literal doubles. Comparing against the bash form passes on
# Linux and fails on Windows, where the two forms differ.
json_path() {
  "$TEST_PYTHON" -c 'import json, sys; print(json.dumps(sys.argv[1])[1:-1])' "$(arg_path "$1")"
}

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

# The order is the page's order, so `render`'s output can be pasted verbatim.
for first_second in 'reviewer.*oracle.*delegate' 'worker.*scout.*context-builder' \
                     'researcher.*advisor'; do
  # `tr -d ' \n\r'`: the native Python on Windows ends every line with CRLF, and a
  # stray CR between `"worker":{` and `"disabled":true` breaks an exact match. Every
  # squashed comparison in this file strips CR for that reason.
  if printf '%s' "$rendered" | tr -d ' \n\r' | grep -qE "\"($first_second)\":\{"; then
    pass "default: agents render in the order PI_SETUP.md prints ($first_second)"
  else
    fail "default: agents render in the order PI_SETUP.md prints ($first_second)"
  fi
done

# --- 2. Precedence: env > local file > plugin default ------------------------
cat > "$BOX/local.toml" <<'TOML'
schema_version = 1

[subagents]
default = "openrouter/vendor/from-local-file"

[subagents.limits]
globalConcurrencyLimit = 3

[subagents.agents.worker]
model = "openrouter/vendor/local-worker"
TOML

assert_exit 0 "show with a local file: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$CLI" show --local "$BOX/local.toml" --defaults "$MODELS_CONFIG"
assert_contains "$output" '"default": "openrouter/vendor/from-local-file"' \
  "precedence: the local file's default wins over the plugin default"
assert_contains "$output" "\"file:$(json_path "$BOX/local.toml")\"" \
  "precedence: the local file is named as the source"
assert_contains "$output" '"globalConcurrencyLimit": 3' \
  "precedence: a local cap wins over the plugin's"
assert_contains "$output" '"maxSubagentDepth": 2' \
  "precedence: a cap the local file does not name stays the plugin's"

assert_exit 0 "show with env and local file: exit status" \
  -- "${CLEAN[@]}" JPLUGIN_PI_MODEL=openrouter/vendor/from-env \
     "$TEST_PYTHON" "$CLI" show --local "$BOX/local.toml" --defaults "$MODELS_CONFIG"
assert_contains "$output" '"default": "openrouter/vendor/from-env"' \
  "precedence: the environment wins over the local file's defaultModel"
assert_contains "$output" '"env:JPLUGIN_PI_MODEL"' "precedence: the env var is named as the source"

# The per-agent variable wins over the local file too — the case a build that only
# checked "env beats plugin" would score green while the layer order was wrong.
assert_exit 0 "show with a per-agent env var and a local file: exit status" \
  -- "${CLEAN[@]}" JPLUGIN_PI_MODEL_WORKER=openrouter/vendor/env-worker \
     "$TEST_PYTHON" "$CLI" show --local "$BOX/local.toml" --defaults "$MODELS_CONFIG"
assert_contains "$output" '"model": "openrouter/vendor/env-worker"' \
  "precedence: a per-agent env var wins over the local file's entry"
assert_contains "$output" '"env:JPLUGIN_PI_MODEL_WORKER"' \
  "precedence: the per-agent env var is named as the source"
assert_contains "$output" '"default": "openrouter/vendor/from-local-file"' \
  "precedence: the per-agent env var leaves the default to the local file"

# ...and beats the plugin default with no local file at all.
assert_exit 0 "show with a per-agent env var: exit status" \
  -- "${CLEAN[@]}" JPLUGIN_PI_MODEL_WORKER=openrouter/vendor/env-worker \
     "$TEST_PYTHON" "$CLI" show --defaults "$MODELS_CONFIG"
assert_contains "$output" '"openrouter/vendor/env-worker"' \
  "precedence: JPLUGIN_PI_MODEL_<AGENT> overrides that agent only"
assert_contains "$output" '"model": "openrouter/deepseek/deepseek-v4-pro"' \
  "precedence: an env override of one agent leaves the others alone"

# The env var keeps the entry's other keys: scout's `off` survives its model changing.
assert_exit 0 "show with an env override of an agent that has a thinking level: exit status" \
  -- "${CLEAN[@]}" JPLUGIN_PI_MODEL_SCOUT=openrouter/vendor/env-scout \
     "$TEST_PYTHON" "$CLI" show --defaults "$MODELS_CONFIG"
assert_contains "$output" '"openrouter/vendor/env-scout"' "precedence: scout's model comes from the env"
assert_contains "$output" '"thinking": "off"' "precedence: an env model override keeps the entry's thinking level"

# `JPLUGIN_PI_MODELS_FILE` replaces the local file, and is read when it exists.
cat > "$BOX/alt-file.toml" <<'TOML'
schema_version = 1

[subagents]
default = "openrouter/vendor/from-models-file"
TOML
assert_exit 0 "show with JPLUGIN_PI_MODELS_FILE: exit status" \
  -- "${CLEAN[@]}" JPLUGIN_PI_MODELS_FILE="$BOX/alt-file.toml" \
     "$TEST_PYTHON" "$CLI" show --defaults "$MODELS_CONFIG"
assert_contains "$output" '"default": "openrouter/vendor/from-models-file"' \
  "precedence: JPLUGIN_PI_MODELS_FILE is the file that is read"
assert_contains "$output" "\"file:$(json_path "$BOX/alt-file.toml")\"" \
  "precedence: the file the variable names is reported as the source"

# --- 3. A local file is merged into the default, key by key ------------------
cat > "$BOX/partial.toml" <<'TOML'
schema_version = 1

[subagents.agents.scout]
model = "openrouter/vendor/partial-scout"

[subagents.agents.reviewer]
thinking = "low"
TOML
assert_exit 0 "render with a partial file: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$CLI" render --local "$BOX/partial.toml" --defaults "$MODELS_CONFIG"
rendered="$output"
assert_contains "$rendered" '"model": "openrouter/vendor/partial-scout"' \
  "merge: the overridden agent's model is rendered"
assert_contains "$rendered" '"thinking": "off"' \
  "merge: scout keeps the plugin's thinking level when the file names only its model"
assert_contains "$rendered" '"model": "inherit"' \
  "merge: reviewer keeps the Ceiling directive when the file names only its thinking level"
assert_contains "$rendered" '"thinking": "low"' "merge: the file's thinking level is rendered"
assert_contains "$rendered" '"defaultModel": "openrouter/deepseek/deepseek-v4.1-flash-1214"' \
  "merge: a default the file does not name stays the plugin's"
assert_contains "$rendered" '"maxSubagentSpawnsPerSession": 30' \
  "merge: the caps the file does not name stay the plugin's"
assert_contains "$rendered" '"disabled": true' "merge: an agent the file does not name stays disabled"

# An entry the local file disables needs no model, and one it enables needs one.
printf 'schema_version = 1\n\n[subagents.agents.worker]\ndisabled = true\n' > "$BOX/disable-worker.toml"
assert_exit 0 "render with a locally disabled agent: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$CLI" render --local "$BOX/disable-worker.toml" \
     --defaults "$MODELS_CONFIG"
assert_contains "$output" '"worker": {' "merge: the locally disabled agent is rendered"
if printf '%s' "$output" | tr -d ' \n\r' | grep -q '"worker":{"disabled":true}'; then
  pass "merge: disabling an agent drops the model the plugin gave it"
else
  fail "merge: disabling an agent drops the model the plugin gave it"
fi

printf 'schema_version = 1\n\n[subagents.agents.advisor]\ndisabled = false\nmodel = "openrouter/vendor/advisor"\n' \
  > "$BOX/enable-advisor.toml"
assert_exit 0 "render with a locally enabled agent: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$CLI" render --local "$BOX/enable-advisor.toml" \
     --defaults "$MODELS_CONFIG"
assert_contains "$output" '"model": "openrouter/vendor/advisor"' \
  "merge: an agent the plugin disables can be enabled with a model"
assert_not_contains "$output" '"disabled": true' \
  "merge: enabling an agent stops rendering it disabled"

# --- 4. Nothing configured is the normal state -------------------------------
# The default local path does not exist on a fresh machine, and that must not be an
# error. An operator who configured nothing gets the plugin's default map.
assert_exit 0 "show with no local file at the default path: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$CLI" show --defaults "$MODELS_CONFIG"
assert_contains "$output" '"default": "openrouter/deepseek/deepseek-v4.1-flash-1214"' \
  "compat: an operator who configured nothing gets the plugin default"
assert_contains "$output" "\"file:$(json_path "$MODELS_CONFIG")\"" \
  "compat: the plugin's own file is reported as the source"

# ...and the local file the operator's default path names is read when it is there.
mkdir -p "$XDG_EMPTY/jplugin"
printf 'schema_version = 1\n\n[subagents]\ndefault = "openrouter/vendor/xdg-default"\n' \
  > "$XDG_EMPTY/jplugin/pi-models.toml"
assert_exit 0 "show with a local file at the default path: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$CLI" show --defaults "$MODELS_CONFIG"
assert_contains "$output" '"default": "openrouter/vendor/xdg-default"' \
  "compat: the XDG local file is the override the documentation names"
rm -f "$XDG_EMPTY/jplugin/pi-models.toml"

# A path the operator named that is not there is an error, not a silent fallback.
assert_exit 2 "a named local file that is missing: exit status" \
  -- "${CLEAN[@]}" JPLUGIN_PI_MODELS_FILE="$BOX/nonesuch.toml" \
     "$TEST_PYTHON" "$CLI" show --defaults "$MODELS_CONFIG"
assert_contains "$output" "model map not found" \
  "a named local file that is missing is refused rather than silently ignored"
assert_exit 2 "--local that is missing: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$CLI" show --local "$BOX/nonesuch.toml" --defaults "$MODELS_CONFIG"

# --- 5. A value that cannot be dispatched is refused, never ignored ----------
refused() { # refused <exit> <reason-fragment> <message> <file body> [extra args...]
  local want="$1" reason="$2" message="$3" body="$4"; shift 4
  printf '%s\n' "$body" > "$BOX/refuse.toml"
  assert_exit "$want" "$message: exit status" \
    -- "${CLEAN[@]}" "$TEST_PYTHON" "$CLI" show --local "$BOX/refuse.toml" --defaults "$MODELS_CONFIG"
  if [ "$want" = 0 ]; then return; fi
  assert_contains "$output" "$reason" "$message: the refusal names $reason"
}

refused 2 "provider-qualified id" "a bare alias as defaultModel" \
  'schema_version = 1

[subagents]
default = "deepseek-bare-alias"'
refused 2 "provider-qualified id" "a bare alias on an agent entry" \
  'schema_version = 1

[subagents.agents.worker]
model = "deepseek-bare-alias"'
refused 2 "must be non-empty text" "an empty model" \
  'schema_version = 1

[subagents.agents.worker]
model = ""'
refused 2 "is not a model" "the string \"disabled\" as a model" \
  'schema_version = 1

[subagents.agents.worker]
model = "disabled"'
refused 2 "is not a model" "the string \"disabled\" as defaultModel" \
  'schema_version = 1

[subagents]
default = "disabled"'
refused 2 "provider-qualified id" "a slash with empty parts as defaultModel" \
  'schema_version = 1

[subagents]
default = "/"'
refused 2 "only valid as an agent" "inherit as defaultModel" \
  'schema_version = 1

[subagents]
default = "inherit"'
refused 2 "only valid as an agent" "inherit as a preset model" \
  'schema_version = 1

[presets.plan]
model = "inherit"'
refused 2 "unknown top-level key" "a misspelled top-level table" \
  'schema_version = 1

[subagent]
default = "openrouter/vendor/ok"'
refused 2 "unknown subagents key" "a misspelled subagents key" \
  'schema_version = 1

[subagents]
defalt = "openrouter/vendor/ok"'
refused 2 "unknown subagents.agents.worker key" "a misspelled agent key" \
  'schema_version = 1

[subagents.agents.worker]
thinkng = "high"'
refused 2 "unknown subagents.limits key" "an unknown cap" \
  'schema_version = 1

[subagents.limits]
unknownCap = 3'
refused 2 "must be a positive integer" "a non-positive cap" \
  'schema_version = 1

[subagents.limits]
maxSubagentDepth = 0'
refused 2 "names no model" "an agent entry that names only thinking" \
  'schema_version = 1

[subagents.agents.newcomer]
thinking = "high"'
refused 2 "must name a model" "a preset that names only a thinking level" \
  'schema_version = 1

[presets.plan]
thinking = "high"'
refused 2 "must be true or false" "a disabled that is not a boolean" \
  'schema_version = 1

[subagents.agents.advisor]
disabled = "yes"'
refused 2 "names nothing" "an empty session table" \
  'schema_version = 1

[session]'
refused 2 "unsupported schema version" "an unknown schema version" \
  'schema_version = 2

[subagents]
default = "openrouter/vendor/ok"'

# A model name is never a way to disable an entry, and an environment variable that
# names no agent is a typo rather than an override that quietly did nothing.
assert_exit 2 "a bare alias from the environment: exit status" \
  -- "${CLEAN[@]}" JPLUGIN_PI_MODEL=no-slash "$TEST_PYTHON" "$CLI" show --defaults "$MODELS_CONFIG"
assert_exit 2 "a per-agent env var naming no agent: exit status" \
  -- "${CLEAN[@]}" JPLUGIN_PI_MODEL_WORKR=openrouter/vendor/ok \
     "$TEST_PYTHON" "$CLI" show --defaults "$MODELS_CONFIG"
assert_contains "$output" "overrides no agent" \
  "a misspelled per-agent variable is refused rather than ignored"
assert_contains "$output" "JPLUGIN_PI_MODEL_WORKER" \
  "the refusal names the variable the operator probably meant"
assert_exit 2 "a per-agent env var for a disabled agent: exit status" \
  -- "${CLEAN[@]}" JPLUGIN_PI_MODEL_ADVISOR=openrouter/vendor/ok \
     "$TEST_PYTHON" "$CLI" show --defaults "$MODELS_CONFIG"
assert_contains "$output" "overrides a disabled agent" \
  "an env override of a disabled agent is refused rather than applied"

# A file that is not valid UTF-8 is a refusal with the exit code the spec promises,
# not a traceback.
printf 'schema_version = 1\n\n[subagents]\ndefault = "openrouter/vendor/\xff\xfe"\n' > "$BOX/not-utf8.toml"
assert_exit 2 "a local file that is not valid UTF-8: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$CLI" show --local "$BOX/not-utf8.toml" --defaults "$MODELS_CONFIG"
assert_contains "$output" "cannot read model map" "an undecodable local file is refused, not a traceback"

# --- 6. PI_SETUP.md prints what the map resolves to ---------------------------
# The page an operator copies and the map the plugin ships are one fact: the subagents
# block, the session default, the presets and the AGENTS.md example. Without this the
# page silently becomes a second, stale copy — the duplication this file exists to end.
cat > "$BOX/pi_setup_drift.py" <<'PY'
import json
import re
import subprocess
import sys

guide, cli, defaults = sys.argv[1:4]
text = open(guide, encoding="utf-8").read()
map_json = json.loads(subprocess.run(
    [sys.executable, cli, "show", "--defaults", defaults],
    capture_output=True, text=True, check=True).stdout)


def fence(marker):
    blocks = [b for b in re.findall(r"```json\n(.*?)```", text, re.DOTALL) if marker in b]
    if len(blocks) != 1:
        sys.exit(f"PI_SETUP.md: expected one ```json block holding {marker}, found {len(blocks)}")
    return blocks[0]


def bare(model):
    """The bare id the session and preset files carry, with `defaultProvider` beside it."""
    return model.split("/", 1)[1] if model.startswith("openrouter/") else model


problems = []

# 1. the subagents block is the render output
documented = json.loads("{" + fence('"agentOverrides"') + "}")["subagents"]
rendered = json.loads(subprocess.run(
    [sys.executable, cli, "render", "--defaults", defaults],
    capture_output=True, text=True, check=True).stdout)
if documented != rendered:
    problems.append(
        "the subagents block differs\n"
        f"    PI_SETUP.md only: {json.dumps({k: v for k, v in documented.items() if rendered.get(k) != v}, sort_keys=True)}\n"
        f"    render only:      {json.dumps({k: v for k, v in rendered.items() if documented.get(k) != v}, sort_keys=True)}")

# 2. the session default is the [session] entry
session_block = json.loads(fence('"defaultProvider"'))
session = map_json.get("session", {})
if "default" not in session:
    sys.exit("the map has no [session] default")
for key, expected in (("defaultModel", session["default"]),
                      ("defaultThinkingLevel", session.get("thinking"))):
    if expected is not None and session_block.get(key) != expected:
        problems.append(f"the session block's {key} is {session_block.get(key)!r}, the map says {expected!r}")

# 3. every preset's model and thinkingLevel is the [presets] entry
presets_block = json.loads(fence('presets.schema.json'))
for name, entry in map_json.get("presets", {}).items():
    documented_preset = presets_block.get(name)
    if documented_preset is None:
        problems.append(f"preset {name} is in the map and missing from § 3")
        continue
    if documented_preset.get("model") != entry["model"]:
        problems.append(f"preset {name}: model {documented_preset.get('model')!r} != {entry['model']!r}")
    if "thinking" in entry and documented_preset.get("thinkingLevel") != entry["thinking"]:
        problems.append(f"preset {name}: thinkingLevel {documented_preset.get('thinkingLevel')!r} != {entry['thinking']!r}")
for name in presets_block:
    if name.startswith("_") or name == "$schema":
        continue
    if name not in map_json.get("presets", {}):
        problems.append(f"preset {name} is in § 3 and not in the map")

# 4. the AGENTS.md example names the same four ids
expected_lines = {
    "Orchestrator (default)": map_json["session"]["default"],
    "Worker (sub-agents)": bare(map_json["agents"]["worker"]["model"]),
    "Explorer (search)": bare(map_json["agents"]["scout"]["model"]),
    "Deep-think (rare)": map_json["presets"]["deep-think"]["model"],
}
for label, expected in expected_lines.items():
    match = re.search(r"^" + re.escape(label) + r":\s+(\S+)", text, re.MULTILINE)
    if not match:
        problems.append(f"the AGENTS.md example has no `{label}:` line")
    elif match.group(1) != expected:
        problems.append(f"the AGENTS.md example's `{label}` is {match.group(1)!r}, the map says {expected!r}")

if problems:
    sys.exit("PI_SETUP.md and config/pi-models.toml disagree:\n  - " + "\n  - ".join(problems))
PY
assert_exit 0 "PI_SETUP drift check: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$BOX/pi_setup_drift.py" "$REPO/PI_SETUP.md" "$CLI" "$MODELS_CONFIG"
if [ "$status" -ne 0 ]; then
  fail "PI_SETUP.md prints what the map resolves to" "$output"
else
  pass "PI_SETUP.md prints what the map resolves to"
fi

# A PI_SETUP.md whose block has drifted must fail, or the check above proves nothing.
cat > "$BOX/drifted.md" <<'MD'
```json
"subagents": {
  "defaultModel": "openrouter/vendor/drifted",
  "agentOverrides": { "reviewer": { "model": "inherit" } }
}
```
```json
{ "defaultProvider": "openrouter", "defaultModel": "deepseek/vendor/drifted" }
```
```json
{ "$schema": "./presets.schema.json", "plan": { "model": "x" } }
```
MD
assert_exit 1 "a drifted PI_SETUP block: exit status" \
  -- "${CLEAN[@]}" "$TEST_PYTHON" "$BOX/pi_setup_drift.py" "$BOX/drifted.md" "$CLI" "$MODELS_CONFIG"
assert_contains "$output" "the subagents block differs" "a drifted block is reported with what differs"
assert_contains "$output" "the session block's defaultModel" "a drifted session default is reported"
assert_contains "$output" "preset code is in the map and missing from" \
  "a preset the page dropped is reported"

# --- 7. The operator can find the override without reading the code ----------
# AC7: an override nobody documents is not an override. The page names the plugin's
# home, the local file, and the variables, and the README points at the pair.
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
assert_file_contains PI_SETUP.md "merged into it key by key" \
  "docs: PI_SETUP.md states that a local file is merged, not swapped in"
assert_file_contains PI_SETUP.md 'disabled = true' \
  "docs: PI_SETUP.md says an agent is disabled with the boolean, not a model name"
assert_file_contains README.md "config/pi-models.toml" \
  "docs: README.md names the Pi side of the config layer next to the Codex policy"
assert_file_contains README.md "scripts/pi-models render" "docs: README.md names the render command"

finish
