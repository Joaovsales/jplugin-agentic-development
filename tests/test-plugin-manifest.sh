#!/bin/bash
# tests/test-plugin-manifest.sh — the Claude Code plugin manifest over the
# canonical skill tree (specs/claude-plugin-manifest.md).
#
# WHY THIS EXISTS
#
# Claude Code users of this workflow load skills through the `jplugin` plugin,
# whose manifest points at `.agents/skills/`. A broken manifest stops every
# skill for every Claude Code user and nothing else notices: Pi and Codex never
# read it, and the suite otherwise only ever looks at the skill bodies. This
# file is the pre-commit guard for the contract in the spec's § Component
# contracts — one plugin, its marketplace entry at the root (the mods follow), one skills path, and the
# invariants that keep the skill bodies harness-neutral.
. "$(dirname "$0")/lib.sh"

# The manifests are the artefact under test; every other read below resolves
# from the repository root they sit in.
cd "$(under_test .claude-plugin)/.." || exit 1

PLUGIN=".claude-plugin/plugin.json"
MARKETPLACE=".claude-plugin/marketplace.json"

# Reads one JSON value by dotted path; prints `<missing>` for an absent key so
# a missing field fails the assertion instead of matching an empty expected.
json_get() {
  "$TEST_PYTHON" - "$1" "$2" <<'PY'
import json, sys
try:
    document = json.load(open(sys.argv[1], encoding="utf-8"))
except (OSError, ValueError) as exc:
    print(f"<unreadable: {exc}>")
    sys.exit(0)
node = document
for part in sys.argv[2].split("."):
    if isinstance(node, list) and part.isdigit():
        node = node[int(part)] if int(part) < len(node) else None
    elif isinstance(node, dict):
        node = node.get(part)
    else:
        node = None
    if node is None:
        print("<missing>")
        sys.exit(0)
print(node if isinstance(node, str) else json.dumps(node, sort_keys=True))
PY
}

json_keys() {
  "$TEST_PYTHON" - "$1" <<'PY'
import json, sys
try:
    print(" ".join(sorted(json.load(open(sys.argv[1], encoding="utf-8")))))
except (OSError, ValueError) as exc:
    print(f"<unreadable: {exc}>")
PY
}

# --- 1. both manifests parse ------------------------------------------------
assert_not_contains "$(json_keys "$PLUGIN")" "<unreadable" \
  "plugin.json parses as JSON"
assert_not_contains "$(json_keys "$MARKETPLACE")" "<unreadable" \
  "marketplace.json parses as JSON"

# --- 2. the skills path is the canonical tree, written ./-relative ----------
assert_eq "./.agents/skills" "$(json_get "$PLUGIN" skills)" \
  "plugin.json: skills points at ./.agents/skills (never '.', which needed 2.1.221)"
assert_true "plugin.json: the skills directory exists" -- test -d .agents/skills

# --- 3. one plugin name, shared by both manifests ---------------------------
assert_eq "jplugin" "$(json_get "$PLUGIN" name)" \
  "plugin.json: name is jplugin (the typed prefix)"
assert_eq "jplugin" "$(json_get "$MARKETPLACE" plugins.0.name)" \
  "marketplace.json: plugins[0].name equals the plugin name"
assert_eq "./" "$(json_get "$MARKETPLACE" plugins.0.source)" \
  "marketplace.json: the plugin is the marketplace root (source ./)"
assert_eq "session-viz" "$(json_get "$MARKETPLACE" plugins.1.name)" \
  "marketplace.json: plugins[1] is the session-viz mod, so the install id is session-viz@jplugin-agentic-development"
assert_eq "./mods/session-viz" "$(json_get "$MARKETPLACE" plugins.1.source)" \
  "marketplace.json: the session-viz mod is read from its folder under mods/"
assert_eq "session-viz" "$(json_get mods/session-viz/.claude-plugin/plugin.json name)" \
  "marketplace.json: the session-viz entry names the mod's own manifest name"
assert_eq "jplugin-agentic-development" "$(json_get "$MARKETPLACE" name)" \
  "marketplace.json: name is the GitHub slug, so the install id is jplugin@jplugin-agentic-development"

# --- 3b. the payload carries no dead weight (issue #661) ----------------------
# source ./ copies the whole repository into every install's cache, so an
# uninstallable mod, an empty gitlink or a finished design study costs every user.
assert_eq "" "$(git ls-files -s | awk '$1 == "160000" {print $4}')" \
  "payload: no gitlink (a submodule without .gitmodules is an empty directory in every clone)"
MARKET_SOURCES=" $("$TEST_PYTHON" -c 'import json, sys; print(" ".join(p["source"] for p in json.load(open(sys.argv[1]))["plugins"]))' "$MARKETPLACE") "
for d in mods/*/; do
  mod="./${d%/}"
  assert_contains "$MARKET_SOURCES" " $mod " \
    "payload: $mod is listed in marketplace.json, so it can be installed"
done
assert_eq "" "$(git ls-files design/prototypes design/screenshots)" \
  "payload: the finished visual plan design study is out of the plugin"

# --- 4. the plugin ships no agents; hooks come from hooks/hooks.json ---------
# Skills dispatch general agents by tier and name the brief (#548), so the
# manifest declares no agent files.
PLUGIN_KEYS="$(json_keys "$PLUGIN")"
for forbidden in commands hooks agents; do
  assert_not_contains " $PLUGIN_KEYS " " $forbidden " \
    "plugin.json: no '$forbidden' key (spec § Decisions)"
done

# --- 4b. a version bump changes what a project runs, with no commit in it ----
# specs/plugin-resolved-payload.md AC4. Two installed versions of the plugin, a
# project with no .agents/: the harness reports the skill's directory, the model
# writes `<this skill>` as that directory, so the skill text and the script it
# calls come from one version, and moving the install moves both.
INSTALLS="$(fixture_dir)"; PROJECT="$(fixture_repo)"
for v in 1.0.0 1.0.1; do
  mkdir -p "$INSTALLS/$v/.agents/skills"
  cp -r .agents/skills/slice "$INSTALLS/$v/.agents/skills/"
  cp -r .agents/skills/task-registry "$INSTALLS/$v/.agents/skills/"
done
printf 'print("slice from 1.0.1")\n' > "$INSTALLS/1.0.1/.agents/skills/slice/scripts/slice.py"
git -C "$PROJECT" commit -q --allow-empty -m init
run_installed() {
  _skill="$INSTALLS/$1/.agents/skills/slice"
  _cmd="$(grep -m1 -o 'python3 <this skill>/scripts/slice.py validate' "$_skill/SKILL.md")"
  ( cd "$PROJECT" && eval "${_cmd//<this skill>/$_skill} --help" )
}
assert_contains "$(run_installed 1.0.0)" "usage" "version bump: 1.0.0's /slice runs 1.0.0's slice.py"
assert_eq "slice from 1.0.1" "$(run_installed 1.0.1)" "version bump: after the update the same text runs 1.0.1's script"
assert_eq "" "$(git -C "$PROJECT" status --porcelain)" "version bump: the project needed no commit"
assert_file_absent "$PROJECT/.agents" "version bump: the project vendors nothing"

# --- 5. version is semver ---------------------------------------------------
VERSION="$(json_get "$PLUGIN" version)"
assert_true "plugin.json: version is semver ($VERSION)" -- \
  bash -c '[[ $1 =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]' _ "$VERSION"

# --- 6. the template's own settings.json declares the marketplace and plugin --
# Synced to every project by /sync and the CI mirror, so a fresh clone installs
# the plugin when its folder is trusted (Spike S4). No `ref` anywhere: a
# marketplace ref must be a branch or tag, a sha does not clone, and the
# plugin's `version` is what pins a project's copy.
SETTINGS=".claude/settings.json"
MARKET="extraKnownMarketplaces.jplugin-agentic-development.source"
assert_eq "github" "$(json_get "$SETTINGS" "$MARKET.source")" \
  "settings.json: the marketplace is declared as a github source"
assert_eq "Joaovsales/jplugin-agentic-development" "$(json_get "$SETTINGS" "$MARKET.repo")" \
  "settings.json: ... of this repository"
assert_eq "<missing>" "$(json_get "$SETTINGS" "$MARKET.ref")" \
  "settings.json: no ref (the source floats; plugin.json version pins)"
assert_eq "true" "$(json_get "$SETTINGS" "enabledPlugins.jplugin@jplugin-agentic-development")" \
  "settings.json: the plugin is enabled under its install id"
# Claude Code env overrides (compaction window, thinking mode) are a per-user
# choice in ~/.claude/settings.json; the template ships none to every project.
assert_eq "<missing>" "$(json_get "$SETTINGS" "env")" \
  "settings.json: the template ships no env block"

# --- 7. pinning is by version, never by ref (spec § Decisions, S4) ----------
# `git clone --branch <sha>` fails, so a /sync that wrote the checked-out sha as
# `ref` left every downstream project with a marketplace that never registers.
# Claude Code pins a plugin by its manifest version and refreshes only when it
# changes; the runbook has to say so, or a release that skips the bump looks fine.
SYNC_SKILL=".agents/skills/sync/SKILL.md"
assert_not_contains "$(cat "$SYNC_SKILL")" '["ref"]' \
  "sync Step 5: writes no ref into the project's marketplace source"
assert_file_contains "$SYNC_SKILL" '`version` pins' \
  "sync Step 5: names plugin.json version as the pin"
assert_file_contains README.md 'has to reach master with a higher version' \
  "README § Keeping It Up to Date: says every skill change ships with a higher version"

# --- 8. the verify skill is verify-evidence (spec § Decisions, S2) -----------
# Claude Code ships a bundled skill named `verify`; once no un-namespaced copy
# shadows it, a bare `/verify` routes to Anthropic's skill, whose contract
# ("don't run tests") contradicts this one. The name is retired and every
# reference outside the historical logs follows it. This file holds the pattern
# and is excluded; `verify-deployment`, `verify-e2e` and `verify-<app>`
# are a different family and stay.
assert_file_absent .agents/skills/verify \
  "rename: .agents/skills/verify/ no longer exists"
assert_file_contains .agents/skills/verify-evidence/SKILL.md "name: verify-evidence" \
  "rename: verify-evidence/SKILL.md carries its own name in the frontmatter"
BARE_VERIFY='(^|[^A-Za-z0-9_/-])/verify([^A-Za-z0-9_-]|$)'
SWEEP="$(fixture_dir)"
printf 'a bare /verify reference\n' > "$SWEEP/bare-verify.md"
mapfile -t TRACKED_ROOTS < <(git ls-files | cut -d/ -f1 | sort -u | grep -vxE 'tasks|specs')
assert_sweep_empty "rename: no bare /verify reference survives in any tracked file outside tasks/ and specs/" \
  "$SWEEP/bare-verify.md" -- \
  grep -rIE --exclude-dir=worktrees --exclude=test-plugin-manifest.sh -e "$BARE_VERIFY" -- "${TRACKED_ROOTS[@]}"

# --- 9. one tree, one namespace sentence (spec § Decisions, AC 1, AC 9) -----
# The byte-identical `.claude/skills/` copy is gone: Claude Code loads
# `.agents/skills/` through the plugin. `.claude/skills/` now holds only the
# skills this repository runs for itself (#565), never a copy of a plugin skill. Skill bodies stay harness-neutral (no
# `jplugin:` literal — Pi and Codex have no namespace), and the AGENTS.md managed
# block states the mapping exactly once so a reader of `/name` knows what to type.
for dir in .claude/skills/*/; do
  [ -d "$dir" ] || continue
  assert_file_absent ".agents/skills/$(basename "$dir")" \
    "one tree: .claude/skills/$(basename "$dir") is this repository's own skill, not a copy of a plugin skill"
done
assert_sweep_empty "one tree: no skill body or PI_SETUP.md hardcodes the jplugin: namespace" \
  AGENTS.md -- grep -rlF 'jplugin:' -- .agents/skills PI_SETUP.md
assert_eq "1" "$(grep -cF 'is typed `/jplugin:name`' AGENTS.md)" \
  "one tree: AGENTS.md states the namespace mapping exactly once"

# --- 10. a payload change reaches master with a higher version (#417) ---------
# `claude plugin update` compares versions only (measured, spec § Why a bump is
# required): a merge that changes the payload without a bump never reaches any
# install. scripts/release-plugin-version.sh raises the version after a push to
# master (.github/workflows/release-plugin-version.yml), so no pull request bumps
# it by hand and no two pull requests contend for the next number.
RELEASE="$PWD/scripts/release-plugin-version.sh"
RELEASE_WORKFLOW=".github/workflows/release-plugin-version.yml"
json_version() { "$TEST_PYTHON" -c 'import json, sys; print(json.load(sys.stdin).get("version", ""))' 2>/dev/null || true; }
read -r -a PAYLOAD_PATHS <<< "$(sed -n 's/^PAYLOAD_PATHS=(\(.*\))$/\1/p' "$RELEASE")"
assert_eq "4" "${#PAYLOAD_PATHS[@]}" "release: the payload list is read from the release script (non-vacuity)"

F="$(fixture_repo)"
mkdir -p "$F/.claude-plugin" "$F/.agents/skills/x"
fixture_commit() {  # fixture_commit <version> <skill-text> -> commits both in $F
  printf '{"name": "jplugin", "version": "%s"}\n' "$1" > "$F/$PLUGIN"
  printf '%s\n' "$2" > "$F/.agents/skills/x/SKILL.md"
  git -C "$F" add -A && git -C "$F" commit -qm "$2"
}
release_in_fixture() { ( cd "$F" && PYTHON="$TEST_PYTHON" bash "$RELEASE" 2>&1 ); }
fixture_commit 1.0.0 v1 >/dev/null
assert_eq "" "$(release_in_fixture)" "release: nothing changed since the version was set, so it stays silent"
printf 'docs\n' > "$F/NOTES.md"
git -C "$F" add NOTES.md && git -C "$F" commit -qm docs
assert_eq "" "$(release_in_fixture)" "release: a change outside the payload needs no bump"
printf 'v2\n' > "$F/.agents/skills/x/SKILL.md"
git -C "$F" commit -qam v2
assert_eq "1.0.1" "$(release_in_fixture)" "release: a payload change since the version was set bumps the patch"
assert_eq "1.0.1" "$(json_version < "$F/$PLUGIN")" "release: the bump is written to plugin.json"
git -C "$F" commit -qam "chore(release): plugin 1.0.1"
assert_eq "" "$(release_in_fixture)" "release: once the bump is committed the next run is silent"
printf '{"name": "jplugin", "description": "renamed", "version": "1.0.1"}\n' > "$F/$PLUGIN"
printf 'v3\n' > "$F/.agents/skills/x/SKILL.md"
git -C "$F" commit -qam "describe and change a skill"
assert_eq "1.0.2" "$(release_in_fixture)" \
  "release: a plugin.json edit that leaves the version alone does not count as setting it"
git -C "$F" checkout -q -- "$PLUGIN"
fixture_commit 2.0.0 v4 >/dev/null
assert_eq "" "$(release_in_fixture)" "release: a pull request that raised the version itself is left alone"
printf 'v5\n' > "$F/.agents/skills/x/SKILL.md"; git -C "$F" commit -qam v5
printf 'v6\n' > "$F/.agents/skills/x/SKILL.md"; git -C "$F" commit -qam v6
assert_eq "2.0.1" "$(release_in_fixture)" "release: several payload merges in one push get one bump"

assert_file_contains "$RELEASE_WORKFLOW" "branches: [master]" "release workflow: runs on pushes to master"
assert_file_contains "$RELEASE_WORKFLOW" "bash scripts/release-plugin-version.sh" "release workflow: the script decides"
assert_file_contains "$RELEASE_WORKFLOW" "cancel-in-progress: false" "release workflow: runs are serialized, never cancelled"
assert_file_matches "$RELEASE_WORKFLOW" 'uses: actions/checkout@[0-9a-f]{40}([[:space:]]|$)' \
  "release workflow: the checkout action is pinned to a commit"
assert_file_absent "scripts/bump-plugin-version.sh" "release: the hand-bump helper is gone"

RUNTIME_READS="$(git grep -hoE '\$\{?CLAUDE_PLUGIN_ROOT\}?/[A-Za-z0-9_.-]+(/[A-Za-z0-9_.-]+)?' -- "${PAYLOAD_PATHS[@]}" 2>/dev/null \
  | sed -E 's#^\$\{?CLAUDE_PLUGIN_ROOT\}?/##' | sort -u)"
assert_contains "$RUNTIME_READS" ".agents/hooks" "release: the runtime-read scan finds the plugin-root reads (non-vacuity)"
UNCOVERED=""
for read_path in $RUNTIME_READS; do
  covered=no
  for payload in "${PAYLOAD_PATHS[@]}"; do
    case "$read_path/" in "$payload"/*) covered=yes ;; esac
  done
  if [ "$covered" = no ]; then UNCOVERED="$UNCOVERED $read_path"; fi
done
assert_eq "" "$UNCOVERED" "release: every \${CLAUDE_PLUGIN_ROOT} read lies under PAYLOAD_PATHS"


# README § Releasing skills is named by the hook's stale-plugin note, so its lead
# is a contract; what the section says is pinned by the tokens a reader acts on —
# the command, the measured claim, the workflow that bumps — not by a
# reflow-sensitive sentence.
RELEASING="$(section_body README.md '**Releasing skills' '^$')"
assert_contains "$RELEASING" '`claude plugin update`' \
  "README § Releasing skills: names claude plugin update, the command that ignores an unbumped commit"
assert_contains "$RELEASING" 'measured on Claude Code' \
  "README § Releasing skills: ... as a measured behaviour, not a belief"
assert_contains "$RELEASING" '`.github/workflows/release-plugin-version.yml`' \
  "README § Releasing skills: names the workflow that raises the version on master"
assert_contains "$RELEASING" 'never bumps the version' \
  "README § Releasing skills: says a pull request leaves the version alone"
assert_not_contains "$RELEASING" 'bump-plugin-version' \
  "README § Releasing skills: no longer names the removed hand-bump helper"

finish
