#!/usr/bin/env bash
set -euo pipefail

blocked() {
  printf 'BLOCKED: %s\n' "$1" >&2
  exit 2
}

FIXTURE_ROOT="${1:-}"
[ -n "$FIXTURE_ROOT" ] || blocked 'pass a prepared fixture root; the driver never creates authentication state'
[ -d "$FIXTURE_ROOT" ] || blocked 'prepared fixture root does not exist'
FIXTURE_ROOT="$(cd "$FIXTURE_ROOT" && pwd -P)" || blocked 'cannot resolve prepared fixture root'
for name in workspace-home user-home workspace-project user-project; do
  [ -d "$FIXTURE_ROOT/$name" ] || blocked "prepared fixture is missing $name"
  [ ! -L "$FIXTURE_ROOT/$name" ] || blocked "prepared fixture entry $name must not be a symlink"
done
[ ! -e "$FIXTURE_ROOT/relocated-project" ] || blocked 'relocated-project already exists; use a fresh prepared fixture root'
for name in workspace-project user-project; do
  [ "$(git -C "$FIXTURE_ROOT/$name" rev-parse --show-toplevel 2>/dev/null || true)" = "$FIXTURE_ROOT/$name" ] \
    || blocked "$name must be a Git worktree root"
done
[ ! -e "$FIXTURE_ROOT/user-project/.agents" ] || blocked 'user-project must be a clean fixture with no project .agents directory'
[ -n "${AGY_MODEL:-}" ] || blocked 'set AGY_MODEL to the verified effective model for the isolated session'
[ -n "${AGY_EFFORT:-}" ] || blocked 'set AGY_EFFORT to the verified effective effort for the isolated session'
AGY_BIN="$(command -v agy || true)"
[ -n "$AGY_BIN" ] || blocked 'agy is unavailable'

RESULTS="$FIXTURE_ROOT/results"
[ ! -e "$RESULTS" ] || blocked 'results already exists; preserve prior raw evidence and use a fresh fixture root'
mkdir "$RESULTS"
REPO="$(cd "$(dirname "$0")/.." && pwd -P)"
VERSION="$($AGY_BIN --version 2>&1)" || blocked 'agy --version failed in the current environment'
printf '%s\n' "$VERSION" > "$RESULTS/agy-version.txt"

run_isolated() {
  local home="$1" project="$2" label="$3" prompt="$4"
  local out="$RESULTS/$label.stdout" err="$RESULTS/$label.stderr"
  if ! (cd "$project" && env -i PATH="$(dirname "$AGY_BIN"):/usr/bin:/bin" HOME="$home" \
      XDG_CONFIG_HOME="$home/.config" "$AGY_BIN" --no-server --print \
      --mode plan --model "$AGY_MODEL" --effort "$AGY_EFFORT" "$prompt") >"$out" 2>"$err"; then
    blocked "$label native session failed; inspect its isolated raw result files"
  fi
}

validate_bundle() {
  local bundle="$1" label="$2" report="$RESULTS/$label-validation.json"
  if ! (cd "$REPO" && env -i PATH="$(dirname "$AGY_BIN"):/usr/bin:/bin" HOME="$FIXTURE_ROOT/user-home" \
      XDG_CONFIG_HOME="$FIXTURE_ROOT/user-home/.config" "$AGY_BIN" plugin validate "$bundle" --strict --json) >"$report" 2>&1; then
    blocked "$label strict validation failed; inspect its isolated raw result file"
  fi
  python3 - "$report" <<'PY' || blocked 'strict validation report is malformed or has warnings/errors'
import json, sys
from pathlib import Path
report = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
findings = report.get("findings")
if not isinstance(findings, list):
    raise SystemExit(1)
if any(isinstance(item, dict) and item.get("severity") in {"error", "warning"} for item in findings):
    raise SystemExit(1)
PY
}

prompt='List the effective native jplugin skill names and source paths. Use the installed /slice skill to inspect this repository without editing it, then render a plan page from an existing plan. State which files you read and which skill names Antigravity exposed.'

PACKAGE="$RESULTS/package"
if ! (cd "$REPO" && env -i PATH="$(dirname "$AGY_BIN"):/usr/bin:/bin" HOME="$FIXTURE_ROOT/user-home" \
    XDG_CONFIG_HOME="$FIXTURE_ROOT/user-home/.config" python3 scripts/install-antigravity.py --package "$PACKAGE") \
    >"$RESULTS/package-install.stdout" 2>"$RESULTS/package-install.stderr"; then
  blocked 'package build or real validator failed; inspect isolated package-install results'
fi
validate_bundle "$PACKAGE" package

WORKSPACE_PROJECT="$FIXTURE_ROOT/workspace-project"
USER_PROJECT="$FIXTURE_ROOT/user-project"
for project in "$WORKSPACE_PROJECT" "$USER_PROJECT"; do
  for registry in .agents/plugins.json .agents/skills.json .agents/hooks.json .agents/config.json; do
    if [ -e "$project/$registry" ]; then
      mkdir -p "$RESULTS/registry-snapshots/$(basename "$project")"
      cp -a "$project/$registry" "$RESULTS/registry-snapshots/$(basename "$project")/$(basename "$registry")"
    fi
  done
done

if ! env -i PATH="$(dirname "$AGY_BIN"):/usr/bin:/bin" HOME="$FIXTURE_ROOT/workspace-home" \
    XDG_CONFIG_HOME="$FIXTURE_ROOT/workspace-home/.config" python3 "$REPO/scripts/install-antigravity.py" \
    --workspace "$WORKSPACE_PROJECT" >"$RESULTS/workspace-install.stdout" 2>"$RESULTS/workspace-install.stderr"; then
  blocked 'workspace-scope installation failed; inspect isolated results'
fi
if ! env -i PATH="$(dirname "$AGY_BIN"):/usr/bin:/bin" HOME="$FIXTURE_ROOT/user-home" \
    XDG_CONFIG_HOME="$FIXTURE_ROOT/user-home/.config" python3 "$REPO/scripts/install-antigravity.py" \
    >"$RESULTS/user-install.stdout" 2>"$RESULTS/user-install.stderr"; then
  blocked 'user-scope installation failed; inspect isolated results'
fi

cp -a "$WORKSPACE_PROJECT" "$FIXTURE_ROOT/relocated-project"
mkdir -p "$WORKSPACE_PROJECT/nested" "$FIXTURE_ROOT/relocated-project/nested" "$USER_PROJECT/nested"
for registry in .agents/plugins.json .agents/skills.json .agents/hooks.json .agents/config.json; do
  for project in "$WORKSPACE_PROJECT" "$USER_PROJECT"; do
    saved="$RESULTS/registry-snapshots/$(basename "$project")/$(basename "$registry")"
    if [ -e "$saved" ]; then
      cmp -s "$saved" "$project/$registry" || blocked "shared registry changed: $registry"
    elif [ -e "$project/$registry" ]; then
      blocked "installer created shared registry: $registry"
    fi
  done
done
run_isolated "$FIXTURE_ROOT/workspace-home" "$WORKSPACE_PROJECT" workspace-root "$prompt"
run_isolated "$FIXTURE_ROOT/workspace-home" "$WORKSPACE_PROJECT/nested" workspace-nested "$prompt"
run_isolated "$FIXTURE_ROOT/workspace-home" "$FIXTURE_ROOT/relocated-project" workspace-relocated "$prompt"
run_isolated "$FIXTURE_ROOT/user-home" "$USER_PROJECT" user-root "$prompt"
run_isolated "$FIXTURE_ROOT/user-home" "$USER_PROJECT/nested" user-nested "$prompt"

printf 'BLOCKED: native discovery and hook delivery require operator inspection of the isolated raw sessions; no PASS is inferred from model text. Results: %s\n' "$RESULTS" >&2
exit 2
