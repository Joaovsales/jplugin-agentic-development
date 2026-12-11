#!/usr/bin/env bash
# release-plugin-version.sh — raise the plugin version when the payload changed
# since the version was last set.
#
# Claude Code pins an install to `version` in .claude-plugin/plugin.json and
# `claude plugin update` compares versions only (README § Releasing skills), so
# every payload change has to reach master with a higher version. Pull requests
# used to raise it by hand, and every open one contended for the same next
# number (#417). Now .github/workflows/release-plugin-version.yml runs this on
# each push to master, and no pull request touches the version.
#
# The rule is stateless: find the newest commit that changed the version, and
# if the payload changed since then, raise the patch number by one. A run that
# failed, or a push that carried several merges, is covered by the next run.
# A pull request that did raise the version is left alone.
#
# Prints the new version and rewrites plugin.json when it bumps; prints nothing
# and exits 0 when no bump is due. It never commits or pushes: the workflow does.
set -euo pipefail

PLUGIN=".claude-plugin/plugin.json"
#: Every directory a skill or hook reads through ${CLAUDE_PLUGIN_ROOT}.
#: tests/test-plugin-manifest.sh keeps this list from falling behind.
PAYLOAD_PATHS=(.agents/skills .agents/hooks .agents/references hooks)

fail() { printf 'release-plugin-version: %s\n' "$1" >&2; exit 1; }

cd "$(git rev-parse --show-toplevel)" || fail "not inside a git repository"
[ -f "$PLUGIN" ] || fail "$PLUGIN not found"

version_at() {  # version_at <commit> -> the plugin version recorded there, or ""
  git show "$1:$PLUGIN" 2>/dev/null \
    | "${PYTHON:-python3}" -c 'import json, sys; print(json.load(sys.stdin).get("version", ""))' 2>/dev/null || true
}

# The newest commit whose version differs from its first parent's. A commit
# that edits plugin.json without changing the version does not count.
set_at=""
while read -r commit; do
  if [ "$(version_at "$commit")" != "$(version_at "$commit^1")" ]; then
    set_at="$commit"
    break
  fi
done < <(git log --first-parent --format=%H -- "$PLUGIN")
[ -n "$set_at" ] || fail "no commit in history sets the version in $PLUGIN"

git diff --quiet "$set_at" HEAD -- "${PAYLOAD_PATHS[@]}" && exit 0

"${PYTHON:-python3}" - "$PLUGIN" <<'PY'
import json, re, sys

path = sys.argv[1]
source = open(path, encoding="utf-8", newline="").read()
current = json.loads(source).get("version", "")
if not re.fullmatch(r"\d+\.\d+\.\d+", current):
    sys.exit(f"release-plugin-version: version {current!r} is not MAJOR.MINOR.PATCH")
major, minor, patch = (int(part) for part in current.split("."))
target = f"{major}.{minor}.{patch + 1}"
updated, count = re.subn(r'("version"\s*:\s*")[^"]*(")', rf"\g<1>{target}\g<2>", source, count=1)
if count != 1:
    sys.exit(f"release-plugin-version: no version field to rewrite in {path}")
open(path, "w", encoding="utf-8", newline="").write(updated)
print(target)
PY
