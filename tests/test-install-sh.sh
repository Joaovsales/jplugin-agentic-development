# tests/test-install-sh.sh — install.sh registers the checkout as the jplugin
# plugin, never destroys user skills, and never writes invalid keys into
# ~/.claude/settings.json (specs/claude-plugin-manifest.md § install.sh).
#
# The functional cases run install.sh for real against a throwaway $HOME and a
# throwaway CWD, so nothing touches the developer's own ~/.claude.
. "$(dirname "$0")/lib.sh"

# Installer fixtures override HOME; never inherit the agent's real Codex home or Pi
# data dir. install.sh reads ${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}/agents, so a
# runner with that variable set (a Pi session on this machine) made the retired-agent
# notice read the real ~/.pi/agent/agents and three assertions fail on a checkout that
# was fine — the same isolation trap as
# tasks/solutions/bugs/code-graph-installer-fixtures-must-isolate-codex-home.md.
unset CODEX_HOME PI_CODING_AGENT_DIR

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

INSTALL="$(under_test install.sh)"
USER_SKILL="my-personal-skill"

# ── Static checks ────────────────────────────────────────────────────────────
src="$(cat "$INSTALL")"

# Match live commands only — prose mentioning the old bug must not trip these.
count_matching() { grep -c -E "$1" "$INSTALL" 2>/dev/null || true; }

assert_eq "0" "$(count_matching '^[[:space:]]*rm -rf "\$CLAUDE_HOME/skills"[[:space:]]*$')" \
  "install.sh: no live 'rm -rf ~/.claude/skills' command"
assert_eq "0" "$(count_matching 'cp -r "\$REPO_DIR/.claude/skills')" \
  "install.sh: no longer copies skills into ~/.claude/skills/ — the plugin serves them"
# specs/single-instruction-file.md D17: the shared rules live in each project's
# AGENTS.md managed block, written by /sync. A global copy would be stale on
# arrival, and after slice 2 the template's CLAUDE.md is the one-line pointer —
# copying it would point every session at a file that is not there.
assert_eq "0" "$(count_matching 'cp "\$REPO_DIR/CLAUDE\.md"')" \
  "install.sh: no longer copies CLAUDE.md into ~/.claude/ — the rules live in each project's AGENTS.md block"
assert_not_contains "$src" 'Installing global CLAUDE.md' \
  "install.sh: the global CLAUDE.md step is gone, not just silenced"
# Slice 5 of the same spec: the plugin's hooks/hooks.json runs the session hook,
# so no copy of it is written into ~/.claude/hooks/ and nothing is registered in
# ~/.claude/settings.json — a copy there would fire a second banner per session.
assert_eq "0" "$(count_matching 'cp "\$REPO_DIR/.agents/hooks/session-start.sh"')" \
  "install.sh: no longer copies session-start.sh into ~/.claude/hooks/"
assert_not_contains "$src" 'Installing global SessionStart hook' \
  "install.sh: the global SessionStart hook step is gone, not just silenced"
assert_eq "0" "$(count_matching '"SessionStart": \[')" \
  "install.sh: writes no SessionStart entry"
assert_not_contains "$src" "--prune-skills" \
  "install.sh: the --prune-skills flag is gone (removal is the default, behind one y/N)"
assert_contains "$src" 'plugin marketplace add' \
  "install.sh: registers the checkout as a directory marketplace"
assert_contains "$src" 'plugin install "$PLUGIN_ID" --scope user' \
  "install.sh: installs the plugin at user scope"

# The invalid key is a Claude Code concern only. Pi has its own schema where a
# `skills` array IS valid, so that write must survive.
assert_eq "0" "$(count_matching 'jq .*\.skills.*\$SETTINGS_FILE')" \
  "install.sh: never writes a 'skills' key into ~/.claude/settings.json"
assert_eq "0" "$(count_matching 'jq .*\.skills.*> /tmp/settings_tmp.json')" \
  "install.sh: no leftover Claude-side skills-path jq write"
assert_contains "$src" '$PI_SETTINGS' \
  "install.sh: Pi skill-path configuration retained"

# Git has no post-init hook (see `git help githooks`): a file under
# ~/.git-templates/hooks/post-init is copied into every new repo and never run.
# Bootstrap must be an explicit, supported entry point — a global `git scaffold`
# alias backed by a template copy that lives next to the script (#99–#102).
assert_eq "0" "$(count_matching 'hooks/post-init" <<')" \
  "install.sh: writes no post-init hook — git never dispatches one"
assert_eq "0" "$(count_matching 'runs on every git init')" \
  "install.sh: no longer claims anything runs on git init"
assert_contains "$src" 'scripts/scaffold-project.sh' \
  "install.sh: installs the checked-in scaffold script"
assert_contains "$src" 'alias.scaffold' \
  "install.sh: registers the git scaffold alias"
assert_not_contains "$src" 'jplugin-agentic-development/project-template' \
  "install.sh: no hardcoded clone path for the template"
assert_contains "$src" 'git scaffold' \
  "install.sh: newproject and existing-repo guidance call git scaffold"
assert_true "scripts/scaffold-project.sh: exists and is executable" \
  -- test -x scripts/scaffold-project.sh
assert_file_not_matches scripts/scaffold-project.sh '\$HOME/jplugin-agentic-development' \
  "scaffold-project.sh: resolves the template relative to itself, not a clone path"
assert_file_not_matches README.md 'post-init.? hook (fires|runs|triggers)' \
  "README: no longer advertises a post-init hook firing on git init"
assert_file_contains README.md 'git scaffold' \
  "README: advertises git scaffold for new and existing repos"
assert_eq "0" "$(sed -n '/^## Adding to an Existing Project/,/^---/p' README.md | grep -c '^cp ' || true)" \
  "README: existing-project instructions use no overwriting cp commands"

# M3/M4: the typed store and glossary are seeded through the template inventory.
for seed in tasks/solutions/README.md tasks/history.md tasks/concepts.md tasks/todo.md \
            CLAUDE.md AGENTS.md .ignore .gitignore .gitattributes; do
  assert_file_exists "project-template/$seed" \
    "project-template: carries $seed"
done
assert_file_absent "project-template/tasks/lessons.md" \
  "project-template: lessons.md seed retired"
assert_file_absent "project-template/tasks/bugs.md" \
  "project-template: bugs.md seed retired"

# ── Functional harness ───────────────────────────────────────────────────────
# Run install.sh with an isolated HOME and a PATH that cannot reach the real
# `claude` binary: every functional case either supplies a stub or proves the
# no-CLI path, so nothing here ever registers a marketplace on the developer's
# machine. Plants a user-owned skill first so we can prove it survives.
GIT_BIN_DIR="$(dirname "$(command -v git)")"
# install.sh's optional Playwright step runs a real global `npm install -g` when
# npm is reachable, and /usr/bin (or the git dir) may carry one. SAFE_PATH is
# therefore a directory of symlinks to everything those dirs hold EXCEPT npm, npx,
# node and playwright-cli, so no case can reach a real npm; cases that exercise the
# step put a stub npm in the sandbox bin/ instead.
case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*)
    # Git Bash's ln -s copies the file, and a copied exe no longer finds the
    # msys DLL beside it (every command exits 127). Git for Windows' own dirs
    # carry none of the excluded tools, so they serve as they are.
    SAFE_PATH="$GIT_BIN_DIR:/usr/bin:/bin"
    for name in npm npx node playwright-cli graphify pipx; do
      for src_dir in "$GIT_BIN_DIR" /usr/bin /bin; do
        for exe in "$src_dir/$name" "$src_dir/$name.exe" "$src_dir/$name.cmd"; do
          [ ! -e "$exe" ] || _abort "SAFE_PATH would reach $exe"
        done
      done
    done
    ;;
  *)
    SAFE_PATH="$(fixture_dir)"
    for src_dir in "$GIT_BIN_DIR" /bin /usr/bin; do
      for exe in "$src_dir"/*; do
        name="${exe##*/}"
        case "$name" in npm|npx|node|playwright-cli|graphify|pipx) continue ;; esac
        if [ -x "$exe" ] && [ ! -e "$SAFE_PATH/$name" ]; then ln -s "$exe" "$SAFE_PATH/$name"; fi
      done
    done
    ;;
esac

# make_claude_stub <dir>: a `claude` that logs argv and mimics the two calls
# install.sh makes. `marketplace add` records the name; `marketplace list`
# prints it back in the CLI's shape once recorded; `plugin install` writes the
# installed_plugins.json entry the real CLI writes.
make_claude_stub() {
  cat > "$1/claude" <<'STUB'
#!/usr/bin/env bash
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
printf '%s\n' "$*" >> "$here/claude.log"
# CLAUDE_STUB_FAIL=install makes `plugin install` fail the way a real CLI error would.
if [ "${CLAUDE_STUB_FAIL:-}" = "install" ] && [ "${1:-} ${2:-}" = "plugin install" ]; then echo "stub: install failed" >&2; exit 7; fi
case "$*" in
  "plugin marketplace add "*)
    touch "$here/marketplace-known"; echo "Successfully added marketplace: jplugin-agentic-development" ;;
  "plugin marketplace list"*)
    if [ -e "$here/marketplace-known" ]; then
      printf '  %s jplugin-agentic-development\n    Source: Directory (%s)\n' "$(printf '\342\235\257')" "$here"
      # Keep writing after the match, as a CLI listing other marketplaces does: a
      # `| grep -q` under pipefail then sees this writer die of SIGPIPE.
      for i in $(seq 1 20000); do printf '  other-marketplace-%s\n    Source: GitHub (o/r)\n' "$i"; done
    fi ;;
  "plugin install "*)
    mkdir -p "$HOME/.claude/plugins"
    printf '{"version": 2, "plugins": {"jplugin@jplugin-agentic-development": [{"scope": "user"}]}}\n' \
      > "$HOME/.claude/plugins/installed_plugins.json"
    echo "Successfully installed plugin: jplugin@jplugin-agentic-development" ;;
esac
STUB
  chmod +x "$1/claude"
}

# run_install <confirm> [--with-claude] [install.sh args...]
# Echoes the sandbox path; caller inspects $sandbox/home and $sandbox/out.log.
run_install() {
  local confirm="$1"; shift
  local with_claude=0
  if [ "${1:-}" = "--with-claude" ]; then with_claude=1; shift; fi
  local sandbox home
  sandbox="$(fixture_dir)"
  home="$sandbox/home"
  mkdir -p "$home/.claude/skills/$USER_SKILL" "$sandbox/bin"
  printf 'name: %s\n' "$USER_SKILL" > "$home/.claude/skills/$USER_SKILL/SKILL.md"
  # SAFE_PATH carries no Python; the stale-copy step (Case 9) edits
  # ~/.claude/settings.json through python3, so the sandbox gets the suite's.
  # Resolved to an absolute path first: on Linux TEST_PYTHON is the bare name
  # `python3`, and a shim that exec'd it by name would find itself on the
  # sandbox PATH and re-exec forever — CI hung on that until its 15-minute cap.
  printf '#!/usr/bin/env bash\nexec "%s" "$@"\n' "$(command -v "$TEST_PYTHON")" > "$sandbox/bin/python3"
  chmod +x "$sandbox/bin/python3"
  [ "$with_claude" = "1" ] && make_claude_stub "$sandbox/bin"
  # Empty confirm means a closed stdin (true EOF), not a blank line.
  local stdin=/dev/null
  if [ -n "$confirm" ]; then
    stdin="$sandbox/stdin.txt"
    printf '%s\n' "$confirm" > "$stdin"
  fi
  # Run from inside the sandbox: install.sh's optional graphify step writes to CWD.
  ( cd "$sandbox" && HOME="$home" CLAUDE_CONFIG_DIR="$home/.claude" PATH="$sandbox/bin:$SAFE_PATH" bash "$INSTALL" "$@" ) \
    > "$sandbox/out.log" 2>&1 < "$stdin"
  echo "exit=$?" >> "$sandbox/out.log"
  printf '%s\n' "$sandbox"
}

# rerun_install <sandbox> <confirm> <logname>: a second run in the same sandbox.
rerun_install() {
  local stdin=/dev/null
  if [ -n "$2" ]; then stdin="$1/stdin2.txt"; printf '%s\n' "$2" > "$stdin"; fi
  ( cd "$1" && HOME="$1/home" CLAUDE_CONFIG_DIR="$1/home/.claude" PATH="$1/bin:$SAFE_PATH" bash "$INSTALL" ) \
    > "$1/$3" 2>&1 < "$stdin"
  echo "exit=$?" >> "$1/$3"
}


# ── Case 1: no `claude` on PATH — the plugin step is skipped, nothing touched ─
box="$(run_install "")"
h="$box/home"
assert_contains "$(cat "$box/out.log")" "exit=0" \
  "no claude: install.sh still exits 0"
assert_contains "$(cat "$box/out.log")" "claude CLI not found" \
  "no claude: the skipped plugin step prints a NOTE naming the missing CLI"
assert_file_exists "$h/.claude/skills/$USER_SKILL/SKILL.md" \
  "no claude: user's own skill survives installation"
assert_file_absent "$h/.claude/skills/build/SKILL.md" \
  "no claude: template skills are no longer copied into ~/.claude/skills/"
assert_file_absent "$h/.claude/plugins" \
  "no claude: no plugin state is written without the CLI"
assert_file_absent "$h/.claude/settings.json" \
  "no claude: install.sh writes no ~/.claude/settings.json — the plugin's hooks/hooks.json registers the session hook"
assert_file_absent "$h/.claude/hooks" \
  "no claude: no copy of session-start.sh lands in ~/.claude/hooks/"
assert_file_exists "$h/.agents/skills/build/SKILL.md" \
  "no claude: step 2 still delivers ~/.agents/skills/ for Pi and Codex"
assert_file_exists "$h/.agents/references/jplugin-theme.css" \
  "no claude: step 2 delivers the shared page theme beside ~/.agents/skills/ (#283)"
assert_file_absent "$h/.claude/CLAUDE.md" \
  "no claude: install.sh writes no ~/.claude/CLAUDE.md (D17 — a personal one there is the user's own)"

# ── Case 2: with `claude` — one marketplace add, one install, then `already` ─
box="$(run_install "" --with-claude)"
h="$box/home"
log="$(cat "$box/bin/claude.log")"
assert_eq "1" "$(grep -c "^plugin marketplace add " <<< "$log")" \
  "first run: exactly one 'plugin marketplace add'"
assert_contains "$log" "plugin marketplace add $REPO" \
  "first run: the marketplace source is the checkout directory"
assert_eq "1" "$(grep -c "^plugin install jplugin@jplugin-agentic-development --scope user$" <<< "$log")" \
  "first run: exactly one user-scope plugin install"
assert_file_absent "$h/.claude/skills/build/SKILL.md" \
  "first run: no skill copy lands in ~/.claude/skills/"
assert_file_exists "$h/.claude/skills/$USER_SKILL/SKILL.md" \
  "first run: user's own skill survives"
assert_contains "$(cat "$box/out.log")" "skills source: plugin" \
  "first run: reports the derived machine state"

: > "$box/bin/claude.log"
rerun_install "$box" "" out2.log
log="$(cat "$box/bin/claude.log")"
assert_eq "0" "$(grep -c "^plugin marketplace add " <<< "$log")" \
  "second run: no second marketplace add"
assert_eq "0" "$(grep -c "^plugin install " <<< "$log")" \
  "second run: no second plugin install"
assert_contains "$(cat "$box/out2.log")" "already" \
  "second run: reports the marketplace and plugin as already present"

# ── Case 1b: no `claude`, copies present — kept, not even listed, state reported ─
box="$(run_install "")"; h="$box/home"
mkdir -p "$h/.claude/skills/plan" "$h/.claude/skills/deslop"; touch "$h/.claude/skills/plan/SKILL.md" "$h/.claude/skills/deslop/SKILL.md"
rerun_install "$box" "" nocli.log
assert_contains "$(cat "$box/nocli.log")" "skills source: legacy-copy" \
  "no claude, copies present: the derived state is legacy-copy"
assert_not_contains "$(cat "$box/nocli.log")" "Delete them?" \
  "no claude, copies present: the removal prompt is not offered — the copies are all this machine has"
assert_file_exists "$h/.claude/skills/plan" "no claude, copies present: current template name kept"
assert_file_exists "$h/.claude/skills/deslop" "no claude, copies present: retired template name kept"

# ── Case 2b: the CLI failing aborts the run loudly and touches no skill copy ──
box="$(CLAUDE_STUB_FAIL=install run_install "" --with-claude)"; h="$box/home"
assert_contains "$(cat "$box/out.log")" "exit=1" "cli failure: install.sh exits 1"
assert_contains "$(cat "$box/out.log")" "ERROR: 'claude plugin install" "cli failure: the ERROR line names the failed command"
assert_file_exists "$h/.claude/skills/$USER_SKILL/SKILL.md" "cli failure: user's own skill untouched"

# ── Case 3: legacy ~/.claude/skills/ copies — listed, deleted only on y ──────
# Three entries: a name the template never carried, a current template skill and
# a skill retired in template history. Only the last two are candidates (#52).
# A shallow checkout of this repository cannot name retired template skills —
# Case 3b pins that install.sh says so — so the assertions that need `deslop` to
# come out of git history skip there instead of failing: a routine's cloud
# container clones with --depth 1.
REPO_SHALLOW="$(git -C "$REPO" rev-parse --is-shallow-repository 2>/dev/null)"
unless_shallow() {  # unless_shallow <assert> <args…> — the last arg is the label
  if [ "$REPO_SHALLOW" = "true" ]; then
    skip "${@: -1} (shallow checkout: retired template names are unknown)"
  else
    "$@"
  fi
}
plant_legacy() {
  mkdir -p "$1/.claude/skills/aws-saml2aws-auth" "$1/.claude/skills/plan" "$1/.claude/skills/deslop"
  touch "$1/.claude/skills/aws-saml2aws-auth/SKILL.md" "$1/.claude/skills/plan/SKILL.md" "$1/.claude/skills/deslop/SKILL.md"
}
for answer in "" "N"; do
  box="$(run_install "" --with-claude)"; h="$box/home"; plant_legacy "$h"
  rerun_install "$box" "$answer" legacy.log
  label="answered '${answer:-EOF}'"
  assert_contains "$(cat "$box/legacy.log")" "plan" \
    "legacy copies ($label): current template name is listed"
  unless_shallow assert_contains "$(cat "$box/legacy.log")" "deslop" \
    "legacy copies ($label): retired template name is listed"
  assert_file_exists "$h/.claude/skills/plan" \
    "legacy copies ($label): current template name kept"
  assert_file_exists "$h/.claude/skills/deslop" \
    "legacy copies ($label): retired template name kept"
  assert_file_exists "$h/.claude/skills/aws-saml2aws-auth" \
    "legacy copies ($label): never-carried name kept"
  assert_contains "$(cat "$box/legacy.log")" "rm -rf" \
    "legacy copies ($label): the manual removal command is printed"
done

box="$(run_install "" --with-claude)"; h="$box/home"; plant_legacy "$h"
# A retired template skill copied into ~/.agents/skills/ by an earlier install
# stays beside its replacement for Pi and Codex: named, never deleted.
mkdir -p "$h/.agents/skills/deslop"; touch "$h/.agents/skills/deslop/SKILL.md"
# A retired persona copied by an earlier install is named, never deleted —
# ~/.claude/agents/ may hold the user's own.
# Only an unchanged copy the template shipped gets a removal command; a same-name
# file with other content is left alone. Pi's copies came from .agents/agents/.
mkdir -p "$h/.claude/agents" "$h/.agents/agents" "$h/.pi/agent/agents"
shipped_persona() {  # shipped_persona TREE NAME — the last version the template shipped
  local gone; gone="$(git -C "$REPO" log --diff-filter=D -1 --format=%H -- "$1/agents/$2.md" 2>/dev/null)"
  [ -n "$gone" ] && git -C "$REPO" show "$gone^:$1/agents/$2.md" 2>/dev/null
}
shipped_persona .claude code-debugger > "$h/.claude/agents/code-debugger.md" || true
shipped_persona .agents code-debugger > "$h/.agents/agents/code-debugger.md" || true
shipped_persona .agents code-debugger > "$h/.pi/agent/agents/code-debugger.md" || true
printf 'my own debugger, customised\n' > "$h/.claude/agents/backend-developer.md"
touch "$h/.claude/agents/my-own-agent.md"
rerun_install "$box" "y" legacy.log
unless_shallow assert_contains "$(cat "$box/legacy.log")" "retired template agents still installed, unchanged: code-debugger" \
  "agents: an unchanged retired template persona left installed is named"
unless_shallow assert_contains "$(cat "$box/legacy.log")" "no skill of this release dispatches them" \
  "agents: the notice says no skill dispatches a retired persona"
unless_shallow assert_contains "$(cat "$box/legacy.log")" "$h/.agents/agents/code-debugger.md" \
  "agents: the ~/.agents/agents copy is named in the removal command too"
unless_shallow assert_contains "$(cat "$box/legacy.log")" "$h/.pi/agent/agents/code-debugger.md" \
  "agents: the ~/.pi/agent/agents copy is named in the removal command too"
unless_shallow assert_contains "$(cat "$box/legacy.log")" "not a copy the template shipped" \
  "agents: a customised file under a retired name is reported as unverified"
unless_shallow assert_not_contains "$(grep 'rm -f' "$box/legacy.log" || true)" "backend-developer" \
  "agents: a customised file under a retired name never gets a removal command"
assert_file_exists "$h/.claude/agents/backend-developer.md" "agents: ... and is never deleted"
assert_not_contains "$(cat "$box/legacy.log")" "my-own-agent" \
  "agents: a persona the template never carried is never named"
assert_file_exists "$h/.claude/agents/code-debugger.md" "agents: ... and never deleted from ~/.claude/agents/"
assert_file_exists "$h/.agents/agents/code-debugger.md" "agents: ... or from ~/.agents/agents/"
assert_file_exists "$h/.pi/agent/agents/code-debugger.md" "agents: ... or from ~/.pi/agent/agents/"
# #475: install.sh removes an unchanged copy of a file the template deleted,
# a top-level ~/.agents file included, and keeps the user's own files there.
gone="$(git -C "$REPO" log --full-history --diff-filter=D -1 --format=%H -- .agents/WORKFLOW.md 2>/dev/null)"
if [ -n "$gone" ]; then
  git -C "$REPO" show "$gone^:.agents/WORKFLOW.md" > "$h/.agents/WORKFLOW.md"
  printf 'mine\n' > "$h/.agents/my-notes.md"
  rerun_install "$box" "" prune.log
  unless_shallow assert_file_absent "$h/.agents/WORKFLOW.md" \
    "prune: install.sh removes an unchanged copy of a file the template deleted"
  unless_shallow assert_contains "$(cat "$box/prune.log")" "the template no longer ships" \
    "prune: install.sh prints the removal before it happens"
  assert_file_exists "$h/.agents/my-notes.md" "prune: the user's own file under ~/.agents survives"
  assert_file_exists "$h/.agents/agents/code-debugger.md" "prune: a retired persona is left to the notice"
else
  skip "prune: install.sh removes a deleted template file (no history for .agents/WORKFLOW.md)"
fi
# A config directory with a space: the printed command still names each path whole.
sbox="$(run_install "" --with-claude)"; spaced="$sbox/my home/.claude"
mkdir -p "$spaced/agents"; shipped_persona .claude code-debugger > "$spaced/agents/code-debugger.md" || true
( cd "$sbox" && HOME="$sbox/home" CLAUDE_CONFIG_DIR="$spaced" PATH="$sbox/bin:$SAFE_PATH" bash "$INSTALL" ) \
  > "$sbox/spaced.log" 2>&1 </dev/null
unless_shallow assert_contains "$(cat "$sbox/spaced.log")" "retired template agents still installed, unchanged: code-debugger " \
  "agents: a spaced config directory names the persona once, not split"
unless_shallow assert_contains "$(cat "$sbox/spaced.log")" "$(printf '%q' "$spaced/agents/code-debugger.md")" \
  "agents: a spaced config directory prints the removal path shell-quoted"
unless_shallow assert_contains "$(cat "$box/legacy.log")" "retired template skills: deslop" \
  "~/.agents/skills/: a retired template skill left there is named"
assert_file_exists "$h/.agents/skills/deslop" \
  "~/.agents/skills/: ... and never deleted"
assert_file_absent "$h/.claude/skills/plan" \
  "legacy copies (answered y): current template name deleted"
unless_shallow assert_file_absent "$h/.claude/skills/deslop" \
  "legacy copies (answered y): retired template name deleted"
assert_file_exists "$h/.claude/skills/aws-saml2aws-auth" \
  "legacy copies (answered y): never-carried name is never a candidate"
assert_file_exists "$h/.claude/skills/$USER_SKILL" \
  "legacy copies (answered y): user's own skill is never a candidate"
assert_contains "$(cat "$box/legacy.log")" "skills source: plugin" \
  "legacy copies (answered y): state reported as plugin"

# ── Case 3b: a shallow checkout cannot name retired skills, and says so ───────
box="$(run_install "" --with-claude)"; h="$box/home"; plant_legacy "$h"
git clone -q --depth 1 "file://$REPO" "$box/shallow" 2>/dev/null
( cd "$box" && HOME="$h" CLAUDE_CONFIG_DIR="$h/.claude" PATH="$box/bin:$SAFE_PATH" bash "$box/shallow/install.sh" ) \
  > "$box/shallow.log" 2>&1 < /dev/null
assert_contains "$(cat "$box/shallow.log")" "shallow clone" \
  "shallow checkout: the NOTE says retired names are unknown"
assert_contains "$(cat "$box/shallow.log")" "    - plan" \
  "shallow checkout: current template names are still candidates"
assert_not_contains "$(cat "$box/shallow.log")" "    - deslop" \
  "shallow checkout: a retired name is not guessed"

# ── Case 9: copies an earlier install.sh wrote are listed, deleted only on y ──
# (specs/single-instruction-file.md slice 5). Three kinds: the template-headed
# ~/.claude/CLAUDE.md step 1 copied, the ~/.claude/hooks/session-start.sh copy
# with its SessionStart entry, and the managed block the Codex adapter rendered
# into ~/.codex/AGENTS.md. A personal ~/.claude/CLAUDE.md is never a candidate.
LEGACY_SLUG="coding-agent"; LEGACY_SLUG="$LEGACY_SLUG-workflow"
plant_stale() {
  printf '# Project Rules\n\n> Template-managed — overwritten by /sync. **Do not edit this file.**\n\n## Rules\n' > "$1/.claude/CLAUDE.md"
  mkdir -p "$1/.claude/hooks" "$1/.codex"
  printf '#!/usr/bin/env bash\necho old banner\n' > "$1/.claude/hooks/session-start.sh"
  cat > "$1/.claude/settings.json" <<JSON
{
  "env": {"KEEP_ME": "1"},
  "hooks": {
    "SessionStart": [
      {"hooks": [{"type": "command", "command": "echo mine"}]},
      {"hooks": [{"type": "command", "command": "bash $1/dotfiles/hooks/session-start.sh"}]},
      {"hooks": [{"type": "command", "command": "bash $1/.claude/hooks/session-start.sh"}]}
    ]
  }
}
JSON
  printf '# Personal Codex instructions\n\n<!-- %s:begin -->\n# Shared rules\nOLD BLOCK\n<!-- %s:end -->\n\nBelow the block\n' \
    "$LEGACY_SLUG" "$LEGACY_SLUG" > "$1/.codex/AGENTS.md"
}
for answer in "" "N"; do
  box="$(run_install "" --with-claude)"; h="$box/home"; plant_stale "$h"
  rerun_install "$box" "$answer" stale.log
  label="answered '${answer:-EOF}'"
  assert_contains "$(cat "$box/stale.log")" "Delete them?" \
    "stale copies ($label): the prompt is offered"
  assert_contains "$(cat "$box/stale.log")" "~/.claude/CLAUDE.md" \
    "stale copies ($label): the template-headed CLAUDE.md is listed"
  assert_contains "$(cat "$box/stale.log")" "session-start.sh and its SessionStart entry" \
    "stale copies ($label): the hook copy and its entry are one item"
  assert_contains "$(cat "$box/stale.log")" "managed block in ~/.codex/AGENTS.md" \
    "stale copies ($label): the Codex block is listed"
  assert_contains "$(cat "$box/stale.log")" "Kept(3)" \
    "stale copies ($label): the summary reports Kept(3)"
  assert_contains "$(cat "$box/stale.log")" "the kept SessionStart entry still fires the old banner alongside the plugin's" \
    "stale copies ($label): the summary names the double banner"
  assert_file_exists "$h/.claude/CLAUDE.md" "stale copies ($label): CLAUDE.md kept"
  assert_file_exists "$h/.claude/hooks/session-start.sh" "stale copies ($label): hook copy kept"
  assert_file_contains "$h/.claude/settings.json" "hooks/session-start.sh" \
    "stale copies ($label): SessionStart entry kept with its script"
  assert_file_contains "$h/.codex/AGENTS.md" "OLD BLOCK" "stale copies ($label): Codex block kept"
done

box="$(run_install "" --with-claude)"; h="$box/home"; plant_stale "$h"
rerun_install "$box" "y" stale.log
assert_contains "$(cat "$box/stale.log")" "Removed(3)" \
  "stale copies (answered y): the summary reports Removed(3)"
assert_not_contains "$(cat "$box/stale.log")" "still fires the old banner" \
  "stale copies (answered y): no double-banner note once the entry is gone"
assert_file_absent "$h/.claude/CLAUDE.md" \
  "stale copies (answered y): template-headed CLAUDE.md no longer loaded"
assert_file_contains "$h/.claude/CLAUDE.md.pre-plugin.bak" "Template-managed" \
  "stale copies (answered y): the file is moved aside as CLAUDE.md.pre-plugin.bak, not deleted"
assert_contains "$(cat "$box/stale.log")" "moved aside as CLAUDE.md.pre-plugin.bak" \
  "stale copies (answered y): the listing says the file is moved aside"
assert_file_absent "$h/.claude/hooks/session-start.sh" \
  "stale copies (answered y): hook copy deleted"
assert_not_contains "$(cat "$h/.claude/settings.json")" ".claude/hooks/session-start.sh" \
  "stale copies (answered y): the SessionStart entry goes with its script"
assert_file_contains "$h/.claude/settings.json" "dotfiles/hooks/session-start.sh" \
  "stale copies (answered y): a user hook that merely ends in hooks/session-start.sh survives"
assert_file_contains "$h/.claude/settings.json" "echo mine" \
  "stale copies (answered y): the user's own SessionStart hook survives"
assert_file_contains "$h/.claude/settings.json" "KEEP_ME" \
  "stale copies (answered y): other settings keys survive"
assert_eq "$(printf '# Personal Codex instructions\n\nBelow the block\n')" "$(cat "$h/.codex/AGENTS.md")" \
  "stale copies (answered y): the Codex block is stripped and the personal text above and below is intact"
rerun_install "$box" "y" stale2.log
assert_not_contains "$(cat "$box/stale2.log")" "Delete them?" \
  "stale copies (second run): nothing left to list"
assert_contains "$(cat "$box/stale2.log")" "earlier install.sh: Clean" \
  "stale copies (second run): the summary reports Clean"

# The pointer step 1 wrote between slices 2 and 5 is stale too (D17); a personal
# file — no template header, not the pointer — is never listed (D9).
box="$(run_install "" --with-claude)"; h="$box/home"
printf '@AGENTS.md\n' > "$h/.claude/CLAUDE.md"
rerun_install "$box" "y" pointer.log
assert_contains "$(cat "$box/pointer.log")" "Removed(1)" \
  "pointer-only CLAUDE.md: listed and removed on y"
assert_file_absent "$h/.claude/CLAUDE.md" "pointer-only CLAUDE.md: deleted"
printf '# My own global rules\n\nAlways answer in Portuguese.\n' > "$h/.claude/CLAUDE.md"
rerun_install "$box" "y" personal.log
assert_not_contains "$(cat "$box/personal.log")" "Delete them?" \
  "personal CLAUDE.md: never listed"
assert_eq "$(printf '# My own global rules\n\nAlways answer in Portuguese.\n')" "$(cat "$h/.claude/CLAUDE.md")" \
  "personal CLAUDE.md: byte-identical after the run"
# A ~/.codex/AGENTS.md with a begin marker and no end marker is malformed: it is
# never listed, so the strip can never take the text below the marker with it.
mkdir -p "$h/.codex"
printf '# Personal\n\n<!-- %s:begin -->\nBLOCK WITHOUT END\nStill personal\n' "$LEGACY_SLUG" > "$h/.codex/AGENTS.md"
cp "$h/.codex/AGENTS.md" "$box/codex.before"
rerun_install "$box" "y" malformed.log
assert_not_contains "$(cat "$box/malformed.log")" "managed block in ~/.codex/AGENTS.md" \
  "malformed Codex file: a begin marker without an end marker is not listed"
assert_files_identical "$box/codex.before" "$h/.codex/AGENTS.md" \
  "malformed Codex file: byte-identical after the run"
assert_contains "$(cat "$box/malformed.log")" "has 1 begin / 0 end marker(s) — left untouched" \
  "malformed Codex file: the NOTE reports the marker counts instead of Clean"

# The exact path named outside a SessionStart entry (here under Stop): no
# SessionStart entry matches, so nothing is rewritten — settings.json stays
# byte-identical, the script stays with it, and the NOTE names the file.
box="$(run_install "" --with-claude)"; h="$box/home"
mkdir -p "$h/.claude/hooks"
printf '#!/usr/bin/env bash\necho old banner\n' > "$h/.claude/hooks/session-start.sh"
printf '{\n  "hooks": {\n    "Stop": [{"hooks": [{"type": "command", "command": "bash %s/.claude/hooks/session-start.sh"}]}]\n  }\n}\n' "$h" > "$h/.claude/settings.json"
cp "$h/.claude/settings.json" "$box/settings.before"
rerun_install "$box" "y" outside.log
assert_contains "$(cat "$box/outside.log")" "outside a SessionStart entry — nothing rewritten" \
  "hook entry outside SessionStart: the NOTE says nothing was rewritten"
assert_files_identical "$box/settings.before" "$h/.claude/settings.json" \
  "hook entry outside SessionStart: settings.json byte-identical"
assert_file_exists "$h/.claude/hooks/session-start.sh" \
  "hook entry outside SessionStart: the script stays with its reference"
assert_contains "$(cat "$box/outside.log")" "Kept(1)" \
  "hook entry outside SessionStart: counted as kept"

# Without the plugin the old copy is the only banner this machine has, so the
# hook item is not offered — the other two kinds still are.
box="$(run_install "")"; h="$box/home"; plant_stale "$h"
rerun_install "$box" "y" nocli-stale.log
assert_not_contains "$(cat "$box/nocli-stale.log")" "session-start.sh and its SessionStart entry" \
  "no claude, stale copies: the hook copy is not listed — it is the only banner without the plugin"
assert_file_exists "$h/.claude/hooks/session-start.sh" \
  "no claude, stale copies: hook copy kept"
assert_contains "$(cat "$box/nocli-stale.log")" "Removed(2)" \
  "no claude, stale copies: CLAUDE.md and the Codex block are still removed on y"

# ── Case 4: the removed flag is a usage error, not a silent no-op ─────────────
box="$(run_install "" --prune-skills)"
assert_contains "$(cat "$box/out.log")" "exit=1" \
  "--prune-skills: exits 1 now that the flag is gone"
assert_contains "$(cat "$box/out.log")" "Usage:" \
  "--prune-skills: prints the usage text"

# ── Case 5: unknown flags are rejected, not ignored ──────────────────────────
box="$(fixture_dir)"
( cd "$box" && HOME="$box/home" CLAUDE_CONFIG_DIR="$box/home/.claude" PATH="$SAFE_PATH" bash "$INSTALL" --bogus ) > "$box/out.log" 2>&1 < /dev/null
assert_eq "1" "$?" "unknown flag: exits non-zero instead of installing"

# ── Case 6: scaffold works from a checkout path with spaces, anywhere on disk ─
# Install via a symlinked checkout whose path contains spaces, with an isolated
# HOME. Nothing may depend on the clone living at ~/jplugin-agentic-development.
box="$(fixture_dir)"
h="$box/home"
mkdir -p "$h"
ln -s "$REPO" "$box/src with spaces"
( cd "$box" && HOME="$h" CLAUDE_CONFIG_DIR="$h/.claude" PATH="$SAFE_PATH" bash "$box/src with spaces/install.sh" ) > "$box/out.log" 2>&1 < /dev/null
assert_eq "0" "$?" "spaced checkout: install.sh succeeds"
assert_file_exists "$h/.agents/project-template/.gitattributes" \
  "spaced checkout: template copied to ~/.agents/project-template (dotfiles included)"
assert_file_exists "$h/.agents/bin/scaffold-project.sh" \
  "spaced checkout: scaffold script installed to ~/.agents/bin"
assert_contains "$(HOME="$h" git config --global --get alias.scaffold)" "scaffold-project.sh" \
  "spaced checkout: git scaffold alias registered globally"
assert_not_contains "$(cat "$box/out.log")" "runs on every git init" \
  "spaced checkout: installer no longer claims a hook runs on git init"
assert_file_absent "$h/.git-templates/hooks/post-init" \
  "spaced checkout: no dead post-init hook is written into the template dir"
assert_file_exists "$h/.git-templates/hooks/jplugin/unattended_scan.py" \
  "spaced checkout: the template dir seeds the unattended scanner beside the hook"
assert_file_exists "$h/.git-templates/hooks/jplugin/unattended-scan-rules.json" \
  "spaced checkout: the template dir seeds the scanner's rules"
fresh="$box/fresh clone"
HOME="$h" git init -q "$fresh"
assert_file_exists "$fresh/.git/hooks/jplugin/unattended_scan.py" \
  "spaced checkout: a repository created afterwards has the installed scanner"

# Re-install over an earlier install: the installer-owned copy is replaced wholesale
# and a dead hook left by an earlier version is removed (the upgrade path).
touch "$h/.agents/project-template/STALE.md" "$h/.git-templates/hooks/post-init"
( cd "$box" && HOME="$h" PATH="$SAFE_PATH" bash "$box/src with spaces/install.sh" ) > "$box/out2.log" 2>&1 < /dev/null
assert_eq "0" "$?" "re-install: succeeds over an existing install"
assert_file_absent "$h/.agents/project-template/STALE.md" \
  "re-install: stale file in the installed template is gone"
assert_file_absent "$h/.git-templates/hooks/post-init" \
  "re-install: dead post-init hook from an earlier version is removed"

# A fresh repo whose path also contains spaces; bootstrap through the alias only.
repo="$box/new repo"
git init -q "$repo"
( cd "$repo" && HOME="$h" git scaffold ) > "$box/scaffold.log" 2>&1
assert_eq "0" "$?" "git scaffold: exits 0 in a fresh repo"
inventory="$(cd "$REPO/project-template" && find . -type f | sed 's|^\./||' | sort)"
count="$(printf '%s\n' "$inventory" | wc -l | tr -d ' ')"
while IFS= read -r rel; do
  assert_files_identical "$REPO/project-template/$rel" "$repo/$rel" \
    "git scaffold: $rel matches the checked-in template"
done <<< "$inventory"
assert_contains "$(cat "$box/scaffold.log")" "scaffold: $count created, 0 kept" \
  "git scaffold: summary line counts every template file as created"
assert_eq "$inventory" "$(cd "$repo" && find . -type f -not -path './.git/*' | sed 's|^\./||' | sort)" \
  "git scaffold: generated output equals the template inventory exactly"
assert_file_exists "$repo/specs" \
  "git scaffold: creates specs/"

# From a subdirectory the scaffold still lands at the repository root.
nested="$(fixture_repo)"
mkdir -p "$nested/deep/er"
( cd "$nested/deep/er" && HOME="$h" git scaffold ) > /dev/null 2>&1
assert_eq "0" "$?" "git scaffold from a subdirectory: exits 0"
assert_file_exists "$nested/CLAUDE.md" \
  "git scaffold from a subdirectory: files land at the repo root"
assert_file_absent "$nested/deep/er/CLAUDE.md" \
  "git scaffold from a subdirectory: nothing is written into the cwd"

# ── Case 7: existing files are preserved byte-for-byte; re-runs are no-ops ────
repo2="$(fixture_repo)"
printf '# mine, do not touch\n' > "$repo2/CLAUDE.md"
ln -s /nonexistent/target "$repo2/.ignore"     # dangling symlink: still the user's file
mkdir "$repo2/AGENTS.md"                        # a directory where the template has a file
( cd "$repo2" && HOME="$h" git scaffold ) > "$box/scaffold2.log" 2>&1
assert_eq "0" "$?" "git scaffold: exits 0 when files already exist"
assert_true "git scaffold: a dangling symlink at a template path is kept, not written through" \
  -- test -L "$repo2/.ignore"
assert_file_exists "$repo2/AGENTS.md" \
  "git scaffold: a directory at a template path is kept"
assert_eq "# mine, do not touch" "$(cat "$repo2/CLAUDE.md")" \
  "git scaffold: existing CLAUDE.md is byte-identical after bootstrap"
assert_file_exists "$repo2/tasks/todo.md" \
  "git scaffold: missing files are still added around the preserved ones"
assert_contains "$(cat "$box/scaffold2.log")" "kept" \
  "git scaffold: reports preserved files"
before="$(cd "$repo2" && find . -type f -not -path './.git/*' -exec md5sum {} + | sort)"
( cd "$repo2" && HOME="$h" git scaffold ) > "$box/scaffold3.log" 2>&1
after="$(cd "$repo2" && find . -type f -not -path './.git/*' -exec md5sum {} + | sort)"
assert_eq "$before" "$after" "git scaffold: second run changes nothing"
assert_contains "$(cat "$box/scaffold3.log")" "scaffold: 0 created, $count kept" \
  "git scaffold: second run reports every template file as kept"

# ── Case 8: failures are loud ─────────────────────────────────────────────────
plain="$box/not a repo"
mkdir -p "$plain"
( cd "$plain" && HOME="$h" bash "$h/.agents/bin/scaffold-project.sh" ) > "$box/norepo.log" 2>&1
assert_eq "1" "$?" "scaffold outside a git repo: exits non-zero"
assert_contains "$(cat "$box/norepo.log")" "git init" \
  "scaffold outside a git repo: tells the user what to do"

rm -rf "$h/.agents/project-template"
mkdir -p "$h/.agents/project-template"
empty="$box/empty template"
git init -q "$empty"
( cd "$empty" && HOME="$h" git scaffold ) > "$box/empty.log" 2>&1
assert_eq "1" "$?" "git scaffold with an empty template: exits non-zero"
assert_contains "$(cat "$box/empty.log")" "holds no files" \
  "git scaffold with an empty template: says the template is empty"
assert_file_absent "$empty/specs" \
  "git scaffold with an empty template: writes nothing"

rm -rf "$h/.agents/project-template"
repo3="$(fixture_repo)"
( cd "$repo3" && HOME="$h" git scaffold ) > "$box/missing.log" 2>&1
assert_eq "1" "$?" "git scaffold with the template missing: exits non-zero"
assert_contains "$(cat "$box/missing.log")" "$h/.agents/project-template" \
  "git scaffold with the template missing: names the expected path"
assert_contains "$(cat "$box/missing.log")" "install.sh" \
  "git scaffold with the template missing: names the fix"
assert_file_absent "$repo3/CLAUDE.md" \
  "git scaffold with the template missing: writes nothing"

# ── Case 9: the printed newproject function does what the docs say ───────────
# Eval the function exactly as install.sh printed it, so the documented path is
# the tested path. Only the global alias installed above is available to it.
box="$(run_install "")"
h="$box/home"
fn="$(sed -n '/^newproject() {/,/^}/p' "$box/out.log")"
assert_contains "$fn" "git scaffold" "newproject: printed function bootstraps via git scaffold"
(
  cd "$box" || exit 1
  export HOME="$h"
  export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
  eval "$fn"
  newproject "my app" > "$box/newproject.log" 2>&1
)
assert_eq "0" "$?" "newproject: succeeds"
assert_file_exists "$box/my app/AGENTS.md" "newproject: AGENTS.md scaffolded"
assert_file_exists "$box/my app/tasks/todo.md" "newproject: tasks/todo.md scaffolded"
assert_file_exists "$box/my app/.gitattributes" "newproject: .gitattributes scaffolded"
assert_contains "$(cd "$box/my app" && HOME="$h" git log --oneline -1)" "scaffold" \
  "newproject: initial commit made"
assert_contains "$(cd "$box/my app" && HOME="$h" git ls-files)" "CLAUDE.md" \
  "newproject: scaffold is part of the initial commit"

# When bootstrap fails, newproject stops before committing a bare README.
rm -rf "$h/.agents/project-template"
(
  cd "$box" || exit 1
  export HOME="$h"
  export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
  eval "$fn"
  newproject "broken app" > "$box/broken.log" 2>&1
)
assert_eq "1" "$?" "newproject: fails loudly when git scaffold fails"
assert_contains "$(cat "$box/broken.log")" "install.sh" \
  "newproject: failure names the fix"
assert_false "newproject: no commit is made when bootstrap fails" \
  -- bash -c 'HOME="$1" git -C "$2" rev-parse --verify -q HEAD >/dev/null 2>&1' _ "$h" "$box/broken app"

# ── § playwright: optional pinned @playwright/cli install (AC 11) ────────────
# Stubs append to one call log so the ORDER npm-install -> install-browser is
# assertable. The stub npm "installs" a playwright-cli stub into the sandbox bin.
make_playwright_stubs() { # <bin dir>
  cat > "$1/npm" <<'STUB'
#!/usr/bin/env bash
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
printf 'npm %s\n' "$*" >> "$here/calls.log"
[ "${NPM_STUB_FAIL:-}" = "1" ] && exit 9
cat > "$here/playwright-cli" <<'CLI'
#!/usr/bin/env bash
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
printf 'playwright-cli %s\n' "$*" >> "$here/calls.log"
[ "${1:-}" = "--version" ] && echo "0.1.22"
[ "${CLI_STUB_FAIL:-}" = "1" ] && [ "${1:-}" = "install-browser" ] && exit 8
exit 0
CLI
chmod +x "$here/playwright-cli"
STUB
  chmod +x "$1/npm"
}

# run_playwright_case <sandbox> [ENV=VAL...]: install.sh output lands in <sandbox>/out.log
run_playwright_case() {
  ( cd "$1" && env "${@:2}" HOME="$1/home" CLAUDE_CONFIG_DIR="$1/home/.claude" PATH="$1/bin:$SAFE_PATH" bash "$INSTALL" ) \
    > "$1/out.log" 2>&1 < /dev/null
  echo "exit=$?" >> "$1/out.log"
}
new_playwright_box() { local b; b="$(fixture_dir)"; mkdir -p "$b/home" "$b/bin"; echo "$b"; }

box="$(new_playwright_box)"; make_playwright_stubs "$box/bin"
run_playwright_case "$box"
# The real runbook: npm is asked for a semver, whatever the current pin is.
PINNED="$(sed -n 's/^npm install -g @playwright\/cli@//p' "$box/bin/calls.log" | head -n 1)"
assert_true "playwright: the real runbook's pin reaches npm as a semver" \
  -- grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' <<<"$PINNED"
assert_eq "npm install -g @playwright/cli@$PINNED
playwright-cli install-browser chromium" "$(cat "$box/bin/calls.log")" \
  "playwright: npm install -g <version from the runbook> runs, then install-browser chromium (in order)"
assert_contains "$(cat "$box/out.log")" "exit=0" "playwright: install.sh exits 0"

box="$(new_playwright_box)"; make_playwright_stubs "$box/bin"
run_playwright_case "$box" NPM_STUB_FAIL=1
assert_contains "$(cat "$box/out.log")" "exit=0" "playwright: npm failure still exits 0"
assert_contains "$(cat "$box/out.log")" "NOTE: npm install -g @playwright/cli" \
  "playwright: npm failure prints a NOTE"

box="$(new_playwright_box)"; make_playwright_stubs "$box/bin"
run_playwright_case "$box" CLI_STUB_FAIL=1
assert_contains "$(cat "$box/out.log")" "exit=0" "playwright: browser failure still exits 0"
assert_contains "$(cat "$box/out.log")" "run: playwright-cli install-browser chromium" \
  "playwright: browser failure NOTE names the command"

box="$(new_playwright_box)"
run_playwright_case "$box"
assert_contains "$(cat "$box/out.log")" "exit=0" "playwright: no npm still exits 0"
assert_contains "$(cat "$box/out.log")" "NOTE: npm not found — optional @playwright/cli" \
  "playwright: no npm prints a NOTE naming @playwright/cli"

# A checkout whose runbook is missing or has no pin: NOTE, exit 0, npm untouched.
# The checkout is a tree of symlinks so only the runbook differs.
fake_checkout() { # <dir> <runbook-body|--missing>
  local dir="$1" entry
  mkdir -p "$dir/.agents/references/browsers"
  for entry in "$REPO"/* "$REPO"/.[!.]*; do
    case "$(basename "$entry")" in .git|.agents) continue ;; esac
    ln -s "$entry" "$dir/$(basename "$entry")"
  done
  for entry in "$REPO"/.agents/* "$REPO"/.agents/.[!.]*; do
    [ -e "$entry" ] && [ "$(basename "$entry")" != references ] && ln -s "$entry" "$dir/.agents/$(basename "$entry")"
  done
  for entry in "$REPO"/.agents/references/*; do
    [ "$(basename "$entry")" != browsers ] && ln -s "$entry" "$dir/.agents/references/$(basename "$entry")"
  done
  for entry in "$REPO"/.agents/references/browsers/*; do
    [ "$(basename "$entry")" != playwright-cli.md ] && ln -s "$entry" "$dir/.agents/references/browsers/$(basename "$entry")"
  done
  [ "$2" = --missing ] || printf '%s\n' "$2" > "$dir/.agents/references/browsers/playwright-cli.md"
  return 0
}
# The pin parses however YAML spells it: "x", 'x' or bare x.
for spelling in '"0.1.23"' "'0.1.23'" '0.1.23'; do
  box="$(new_playwright_box)"; make_playwright_stubs "$box/bin"
  fake_checkout "$box/src" "$(printf -- '---\npinned_version: %s\n---' "$spelling")"
  ( cd "$box" && HOME="$box/home" CLAUDE_CONFIG_DIR="$box/home/.claude" PATH="$box/bin:$SAFE_PATH" bash "$box/src/install.sh" ) \
    > "$box/out.log" 2>&1 < /dev/null
  assert_eq "npm install -g @playwright/cli@0.1.23
playwright-cli install-browser chromium" "$(cat "$box/bin/calls.log")" "playwright: pinned_version: $spelling installs 0.1.23"
done
for variant in missing empty; do
  box="$(new_playwright_box)"; make_playwright_stubs "$box/bin"
  if [ "$variant" = missing ]; then fake_checkout "$box/src" --missing; else fake_checkout "$box/src" $'---\npinned_version: ""\n---'; fi
  ( cd "$box" && HOME="$box/home" CLAUDE_CONFIG_DIR="$box/home/.claude" PATH="$box/bin:$SAFE_PATH" bash "$box/src/install.sh" ) \
    > "$box/out.log" 2>&1 < /dev/null
  echo "exit=$?" >> "$box/out.log"
  assert_contains "$(cat "$box/out.log")" "exit=0" "playwright: a $variant runbook still exits 0"
  assert_contains "$(cat "$box/out.log")" "NOTE: no pinned_version" "playwright: a $variant runbook prints a NOTE"
  assert_file_absent "$box/bin/calls.log" "playwright: a $variant runbook never calls npm"
done

# ── § archify: optional pinned Archify tool (AC 6) ───────────────────────────
# Archify is cloned to $ARCHIFY_HOME only when node >= 18 exists. node is never on
# SAFE_PATH, so each case plants a stub that answers `--version`; ARCHIFY_URL is the
# clone-source seam, so only case (e) touches the real upstream.
# The registry is the oracle for the pin: a bump edits install.sh and the
# registry, never a test literal.
ARCHIFY_PIN_COMMIT="$("$TEST_PYTHON" -c 'import json; s=[x for x in json.load(open(".github/upstreams.json"))["sources"] if x["id"]=="archify"][0]; print(s["baseline"])')"
ARCHIFY_PIN_TAG="$("$TEST_PYTHON" -c 'import json; s=[x for x in json.load(open(".github/upstreams.json"))["sources"] if x["id"]=="archify"][0]; print(s["ref"].rsplit("/", 1)[-1])')"
assert_eq "40" "${#ARCHIFY_PIN_COMMIT}" "archify: the registry baseline is a full commit (oracle is not empty)"
ARCHIFY_INSTALL_CMD="git clone --depth 1 --branch $ARCHIFY_PIN_TAG --filter=blob:none --sparse https://github.com/tt-a1i/archify"
INSTALL_SH_TEXT="$(cat "$INSTALL")"
assert_contains "$INSTALL_SH_TEXT" "ARCHIFY_COMMIT=\"$ARCHIFY_PIN_COMMIT\"" "archify: install.sh pins the commit"
assert_contains "$INSTALL_SH_TEXT" "ARCHIFY_TAG=\"$ARCHIFY_PIN_TAG\"" "archify: install.sh pins the registry's tag"

make_node_stub() { # <bin dir> <version>
  printf '#!/usr/bin/env bash\n[ "${1:-}" = "--version" ] && echo "v%s"\nexit 0\n' "$2" > "$1/node"
  chmod +x "$1/node"
}

# (a) no node on PATH: a NOTE with the install command, exit 0, nothing cloned
box="$(new_playwright_box)"; ARCHIFY_HOME="$box/home/.local/share/jplugin/archify"
run_playwright_case "$box" ARCHIFY_HOME="$ARCHIFY_HOME"
assert_contains "$(cat "$box/out.log")" "exit=0" "archify: no node still exits 0"
assert_contains "$(cat "$box/out.log")" "NOTE: node not found" "archify: no node prints a NOTE"
assert_contains "$(cat "$box/out.log")" "$ARCHIFY_INSTALL_CMD" "archify: no node NOTE carries the install command"
assert_file_absent "$ARCHIFY_HOME" "archify: no node clones nothing"

# (b) node older than 18: a NOTE naming the requirement, exit 0, nothing cloned
box="$(new_playwright_box)"; make_node_stub "$box/bin" 16.20.0; ARCHIFY_HOME="$box/home/.local/share/jplugin/archify"
run_playwright_case "$box" ARCHIFY_HOME="$ARCHIFY_HOME"
assert_contains "$(cat "$box/out.log")" "exit=0" "archify: node 16 still exits 0"
assert_contains "$(cat "$box/out.log")" "Node >= 18" "archify: node 16 NOTE names Node >= 18"
assert_contains "$(cat "$box/out.log")" "$ARCHIFY_INSTALL_CMD" "archify: node 16 NOTE carries the install command"
assert_file_absent "$ARCHIFY_HOME" "archify: node 16 clones nothing"

# (c) the tag resolves to a commit other than the pin: removed, expected and actual named
box="$(new_playwright_box)"; make_node_stub "$box/bin" 20.11.0; ARCHIFY_HOME="$box/home/.local/share/jplugin/archify"
FIXTURE_REPO="$(fixture_repo)"
git -C "$FIXTURE_REPO" -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q --allow-empty -m fixture
git -C "$FIXTURE_REPO" -c user.name=t -c user.email=t@t -c tag.gpgsign=false tag "$ARCHIFY_PIN_TAG"
FIXTURE_SHA="$(git -C "$FIXTURE_REPO" rev-parse HEAD)"
run_playwright_case "$box" ARCHIFY_HOME="$ARCHIFY_HOME" ARCHIFY_URL="$FIXTURE_REPO"
assert_contains "$(cat "$box/out.log")" "exit=0" "archify: a mismatched tag still exits 0"
assert_contains "$(cat "$box/out.log")" "$FIXTURE_SHA" "archify: a mismatched tag NOTE names the actual commit"
assert_contains "$(cat "$box/out.log")" "$ARCHIFY_PIN_COMMIT" "archify: a mismatched tag NOTE names the pinned commit"
assert_file_absent "$ARCHIFY_HOME" "archify: a mismatched clone is not installed"
assert_false "archify: a mismatched clone leaves no temp directory" \
  -- compgen -G "$ARCHIFY_HOME.tmp.*"

# (d) an existing checkout at another commit is reported and left untouched
box="$(new_playwright_box)"; make_node_stub "$box/bin" 20.11.0; ARCHIFY_HOME="$(fixture_repo)"
git -C "$ARCHIFY_HOME" -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q --allow-empty -m other
OTHER_SHA="$(git -C "$ARCHIFY_HOME" rev-parse HEAD)"
run_playwright_case "$box" ARCHIFY_HOME="$ARCHIFY_HOME"
assert_contains "$(cat "$box/out.log")" "exit=0" "archify: a checkout at another commit still exits 0"
assert_contains "$(cat "$box/out.log")" "left untouched" "archify: a checkout at another commit is left untouched"
assert_contains "$(cat "$box/out.log")" "rm -rf" "archify: a checkout at another commit prints the re-install remedy"
assert_file_not_matches "$box/out.log" 'present' "archify: a checkout at another commit is not reported present"
assert_eq "$OTHER_SHA" "$(git -C "$ARCHIFY_HOME" rev-parse HEAD)" "archify: a checkout at another commit keeps its HEAD"

# (e) the real pin: installed, then present offline. Needs the upstream to be reachable.
if git ls-remote --exit-code https://github.com/tt-a1i/archify "refs/tags/$ARCHIFY_PIN_TAG" > /dev/null 2>&1; then
  box="$(new_playwright_box)"; make_node_stub "$box/bin" 20.11.0; ARCHIFY_HOME="$box/home/.local/share/jplugin/archify"
  run_playwright_case "$box" ARCHIFY_HOME="$ARCHIFY_HOME"
  assert_contains "$(cat "$box/out.log")" "exit=0" "archify: first run exits 0"
  assert_contains "$(cat "$box/out.log")" "Archify $ARCHIFY_PIN_TAG installed" "archify: first run reports installed"
  assert_eq "$ARCHIFY_PIN_COMMIT" "$(git -C "$ARCHIFY_HOME" rev-parse HEAD)" "archify: the checkout is at the pinned commit"
  assert_file_exists "$ARCHIFY_HOME/archify/bin/archify.mjs" "archify: the checkout holds the CLI"
  assert_file_exists "$ARCHIFY_HOME/archify/SKILL.md" "archify: the checkout holds SKILL.md"
  assert_file_exists "$ARCHIFY_HOME/LICENSE" "archify: the checkout holds LICENSE"
  # A bogus clone source proves the second run never reaches for the network.
  run_playwright_case "$box" ARCHIFY_HOME="$ARCHIFY_HOME" ARCHIFY_URL="$box/no-such-repo"
  assert_contains "$(cat "$box/out.log")" "exit=0" "archify: second run exits 0"
  assert_contains "$(cat "$box/out.log")" "Archify $ARCHIFY_PIN_TAG present" "archify: second run reports present without cloning"
else
  skip "archify: upstream unreachable from this machine; the installed/present cases did not run"
fi

# ── graphify: pinned, person-only installation and safe project wiring ──────
assert_file_exists ".agents/graphify.pin" "graphify: one version pin exists"
for path in README.md install.sh; do
  assert_file_contains "$path" '.agents/graphify.pin' "graphify: $path reads the pin"
  assert_file_contains "$path" 'graphifyy' "graphify: $path names the canonical package"
  assert_file_not_matches "$path" 'pip install graphify\b' "graphify: $path has no nonexistent package command"
done
assert_file_contains .agents/skills/sync/references/post-sync.md '.agents/graphify.pin' 'graphify: post-sync reference reads the pin'
assert_file_contains .agents/skills/sync/references/post-sync.md 'graphifyy' 'graphify: post-sync reference names the canonical package'
assert_file_not_matches .agents/skills/sync/references/post-sync.md 'pip install graphify\b' 'graphify: post-sync reference has no nonexistent package command'
sync_graphify="$(sed -n '/^### Step 7 — Optional: Re-wire graphify/,/^## Edge Cases/p' .agents/skills/sync/references/post-sync.md)"
assert_contains "$sync_graphify" 'git show "workflow/$WORKFLOW_BRANCH:.agents/graphify.pin"' "graphify: remote sync reads the template source pin"
assert_contains "$sync_graphify" 'cat "$WORKFLOW_CLONE/.agents/graphify.pin"' "graphify: manual sync reads the template source pin"
assert_not_contains "$sync_graphify" '.agents/references/code-navigation.md' "graphify: Phase A has no unshipped treatment reference"
GRAPHIFY_PIN="$(cat .agents/graphify.pin 2>/dev/null || printf missing)"

make_graphify_case() {
  local box
  box="$(fixture_dir)"
  mkdir -p "$box/bin" "$box/home"
  printf '#!/usr/bin/env bash\nexec "%s" "$@"\n' "$(command -v "$TEST_PYTHON")" > "$box/bin/python3"
  chmod +x "$box/bin/python3"
  cat > "$box/bin/pipx" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$HOME/pipx.log"
STUB
  chmod +x "$box/bin/pipx"
  printf '%s\n' "$box"
}
run_graphify_case() {
  local box="$1"; shift
  (cd "$box" && env "$@" HOME="$box/home" CODEX_HOME="$box/home/.codex" CLAUDE_CONFIG_DIR="$box/home/.claude" PATH="$box/bin:$SAFE_PATH" bash "$INSTALL") > "$box/out.log" 2>&1 </dev/null
}
box="$(make_graphify_case)"
run_graphify_case "$box" -u CI
assert_contains "$(cat "$box/out.log")" "NOTE: graphify" "graphify: non-TTY prints NOTE"
assert_contains "$(cat "$box/out.log")" "pipx install --force graphifyy==$GRAPHIFY_PIN" "graphify: non-TTY prints exact pinned command"
assert_file_absent "$box/home/pipx.log" "graphify: non-TTY installs nothing"
assert_eq 1 "$(grep -c 'NOTE: graphify.*pipx install' "$box/out.log")" "graphify: non-TTY prints exactly one command NOTE"
box="$(make_graphify_case)"
run_graphify_case "$box" CI=1
assert_contains "$(cat "$box/out.log")" "pipx install --force graphifyy==$GRAPHIFY_PIN" "graphify: CI prints exact pinned command"
assert_file_absent "$box/home/pipx.log" "graphify: CI installs nothing"
box="$(make_graphify_case)"
rm "$box/bin/pipx"
run_graphify_case "$box" -u CI
assert_contains "$(cat "$box/out.log")" "pipx install --force graphifyy==$GRAPHIFY_PIN" "graphify: missing pipx prints command"
assert_file_absent "$box/home/pipx.log" "graphify: missing pipx installs nothing"

# A real PTY exercises [ -t 0 ]; only the sandbox's pipx stub can run.
if "$TEST_PYTHON" -c 'import pty' >/dev/null 2>&1; then
  for answer in n y ci no-pipx; do
    box="$(make_graphify_case)"
    [ "$answer" != no-pipx ] || rm "$box/bin/pipx"
    "$TEST_PYTHON" - "$box" "$SAFE_PATH" "$INSTALL" "$answer" <<'PYTTY'
import errno, os, pty, select, sys, time
box, safe, installer, answer = sys.argv[1:]
pid, fd = pty.fork()
if pid == 0:
    os.chdir(box)
    os.environ.update(HOME=box+'/home', CODEX_HOME=box+'/home/.codex', CLAUDE_CONFIG_DIR=box+'/home/.claude', PATH=box+'/bin:'+safe)
    os.environ.pop('CI', None)
    if answer == 'ci': os.environ['CI'] = '1'
    os.execvp('bash', ['bash', installer])
data = bytearray(); sent = False; deadline = time.monotonic()+30
while time.monotonic() < deadline:
    if not select.select([fd], [], [], .2)[0]:
        continue
    try:
        chunk = os.read(fd, 65536)
    except OSError as exc:
        if exc.errno == errno.EIO: break
        raise
    if not chunk: break
    data.extend(chunk)
    if b'graphifyy==' in data and b'[y/N]' in data and not sent:
        os.write(fd, (answer+'\n').encode()); sent = True
else:
    os.kill(pid, 9)
_, status = os.waitpid(pid, 0)
open(box+'/out.log', 'wb').write(data)
open(box+'/exit', 'w').write(str(os.waitstatus_to_exitcode(status)))
PYTTY
    assert_eq 0 "$(cat "$box/exit")" "graphify: TTY $answer exits 0"
    if [ "$answer" = y ]; then
      assert_file_contains "$box/home/pipx.log" "install --force graphifyy==$GRAPHIFY_PIN" "graphify: TTY y runs exact stub command"
      assert_eq 1 "$(wc -l < "$box/home/pipx.log" 2>/dev/null || printf 0)" "graphify: TTY y installs once"
    else
      assert_file_absent "$box/home/pipx.log" "graphify: TTY $answer installs nothing"
      if [ "$answer" != n ]; then
        assert_contains "$(cat "$box/out.log")" "pipx install --force graphifyy==$GRAPHIFY_PIN" "graphify: TTY $answer prints the command"
        assert_not_contains "$(cat "$box/out.log")" '[y/N]' "graphify: TTY $answer never prompts"
      fi
    fi
  done
else
  skip "graphify: PTY unavailable on this platform"
fi

box="$(make_graphify_case)"
cat > "$box/bin/graphify" <<'STUB'
#!/usr/bin/env bash
case "$*" in
  --version) printf '%s\n' "$GRAPHIFY_STUB_VERSION" ;;
  'claude install')
    if [ "${GRAPHIFY_STUB_NO_REPORT:-}" = 1 ]; then
      printf '@AGENTS.md\n\n## graphify\nUse the code graph.\n' > CLAUDE.md
    else
      printf '@AGENTS.md\n\n## graphify\nRead graphify-out/GRAPH_REPORT.md before exploring.\n' > CLAUDE.md
    fi
    mkdir -p .claude
    printf '%s\n' '{"hooks":{"PreToolUse":[{"matcher":"Grep|Glob","hooks":[{"type":"command","command":"echo Read graphify-out/GRAPH_REPORT.md"},{"type":"command","command":"echo personal"},{"type":"command","command":"/opt/graphify/bin/graphify hook-guard search"},{"type":"command","command":"graphify hook-guard read"},{"type":"command","command":"echo graphify hook-guard personal"}]}]},"personal":true}' > .claude/settings.json ;;
esac
STUB
chmod +x "$box/bin/graphify"
run_graphify_case "$box" -u CI GRAPHIFY_STUB_VERSION="$GRAPHIFY_PIN"
assert_file_contains "$box/AGENTS.md" 'timeout 20 graphify query' "graphify: moved rules use bounded query"
assert_file_contains "$box/AGENTS.md" '--budget 1500' "graphify: moved rules bound output"
assert_file_not_matches "$box/AGENTS.md" 'GRAPH_REPORT\.md' "graphify: moved rules never request whole report"
assert_file_not_matches "$box/.claude/settings.json" 'GRAPH_REPORT\.md' "graphify: stock hook stripped"
assert_file_not_matches "$box/.claude/settings.json" '"command": "(/opt/graphify/bin/)?graphify hook-guard' "graphify: pinned stock hook guards stripped"
assert_file_contains "$box/.claude/settings.json" 'echo graphify hook-guard personal' "graphify: mentioning graphify in a personal hook is preserved"
assert_file_contains "$box/.claude/settings.json" 'echo personal' "graphify: unrelated hook survives"
assert_file_contains "$box/.claude/settings.json" 'personal' "graphify: unrelated settings survive"
assert_file_absent "$box/home/pipx.log" "graphify: matching version does not install"
assert_eq '@AGENTS.md' "$(cat "$box/CLAUDE.md")" "graphify: one-line CLAUDE pointer survives"

# Newer pinned rules may omit the report line; the budgeted rule still belongs.
rm "$box/AGENTS.md"
run_graphify_case "$box" -u CI GRAPHIFY_STUB_VERSION="$GRAPHIFY_PIN" GRAPHIFY_STUB_NO_REPORT=1
assert_file_contains "$box/AGENTS.md" 'timeout 20 graphify query' "graphify: current rules still gain bounded query"
assert_file_contains "$box/AGENTS.md" '--budget 1500' "graphify: current rules still gain output budget"

# ── Case 10: run from a linked worktree, where .git is a file ────────────────
# The hook lands in the hooks dir git resolves (shared with the main checkout),
# never under a `.git/hooks` path that does not exist in a worktree.
box="$(fixture_dir)"; mkdir -p "$box/home" "$box/bin"
printf '#!/usr/bin/env bash\nexec "%s" "$@"\n' "$(command -v "$TEST_PYTHON")" > "$box/bin/python3"; chmod +x "$box/bin/python3"
git init -q "$box/main"
git -C "$box/main" -c user.name=t -c user.email=t@example.com commit -q --allow-empty -m init
git -C "$box/main" worktree add -q "$box/wt" -b wt-branch
assert_file_exists "$box/wt/.git" "worktree install: .git is a file in the linked worktree"
( cd "$box/wt" && HOME="$box/home" CLAUDE_CONFIG_DIR="$box/home/.claude" PATH="$box/bin:$SAFE_PATH" bash "$INSTALL" ) \
  > "$box/wt.log" 2>&1 < /dev/null
assert_file_exists "$box/main/.git/hooks/pre-push" "worktree install: hook lands in the shared hooks dir"
assert_eq "1" "$([ -x "$box/main/.git/hooks/pre-push" ] && echo 1 || echo 0)" "worktree install: hook is executable"
assert_file_contains "$box/wt.log" "existing repo" "worktree install: reports the repo install"

# core.hooksPath is honoured
git -C "$box/main" config core.hooksPath "$box/custom-hooks"
( cd "$box/wt" && HOME="$box/home" CLAUDE_CONFIG_DIR="$box/home/.claude" PATH="$box/bin:$SAFE_PATH" bash "$INSTALL" ) \
  > "$box/wt2.log" 2>&1 < /dev/null
assert_file_exists "$box/custom-hooks/pre-push" "worktree install: core.hooksPath is honoured"

finish
