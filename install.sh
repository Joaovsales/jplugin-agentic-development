#!/usr/bin/env bash
# install.sh — One-time setup to enforce Claude workflow across all projects.
#
# What this does:
#   1. Registers this checkout as a Claude Code plugin marketplace and installs
#      the `jplugin` plugin at user scope; offers to delete the pre-plugin skill
#      copies from ~/.claude/skills/ (one y/N; nothing is deleted on N or EOF)
#   2. Copies .agents/ into ~/.agents/ (harness-neutral skills, read by Pi and Codex)
#   3. Copies agents into ~/.claude/agents/
#   4. Lists the copies an earlier install.sh wrote and nothing reads any more
#      (~/.claude/CLAUDE.md, ~/.claude/hooks/session-start.sh with its SessionStart
#      entry, the managed block in ~/.codex/AGENTS.md) and deletes them only after
#      a typed y — the plugin's hooks/hooks.json runs the session hook now
#   5. Configures Pi (~/.pi/agent/settings.json) if installed
#   6. Wires graphify into this project if the CLI is present (optional)
#   6b. Installs the pinned @playwright/cli + Chromium if npm is present (optional)
#   6c. Clones the pinned Archify diagram tool for /diagram if node >= 18 is present (optional)
#   7. Sets up a git template dir so new repos receive the pre-push hook
#   8. Installs project-template/ + a global `git scaffold` alias that copies it
#      into any repo (git has no post-init hook, so bootstrap is explicit)
#   9. Prints a `newproject` shell function to add to your .bashrc / .zshrc
#
#  The shared rules are not copied anywhere: every project reads them from the
#  managed block of its own AGENTS.md, which /sync writes (a ~/.claude/CLAUDE.md
#  is the user's own file and is never written here).
#
# Usage:
#   git clone <this-repo> ~/jplugin-agentic-development
#   cd ~/jplugin-agentic-development && bash install.sh
#
# Skill delivery is the plugin, not a copy: nothing is ever written into
# ~/.claude/skills/. The only deletions this script can perform are of entries
# there whose name the template ships now or once shipped, and of the copies an
# earlier version of it wrote (step 4) — each list shown first, each deleted only
# after you answer y. Anything else under ~/.claude/ is never touched. Under
# ~/.agents/ it removes, without asking, only unchanged copies of files the
# template no longer ships, listing them first (scripts/prune-superseded.sh);
# retired personas in ~/.agents/agents/ are only named.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_HOME="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
GIT_TEMPLATE_DIR="$HOME/.git-templates"

GREEN='\033[0;32m'
BOLD='\033[1m'
RESET='\033[0m'

step() { echo -e "\n${BOLD}▶ $1${RESET}"; }
ok()   { echo -e "  ${GREEN}✓${RESET} $2"; }

usage() {
  echo "Usage: bash install.sh"
  echo ""
  echo "  -h, --help      Show this message."
  echo ""
  echo "  Pre-plugin copies under ~/.claude/skills/, and the copies an earlier install.sh"
  echo "  wrote to ~/.claude/CLAUDE.md, ~/.claude/hooks/ and ~/.codex/AGENTS.md, are listed"
  echo "  during the run and deleted only after a typed y. There is no flag for it."
}

for arg in "$@"; do
  case "$arg" in
    -h|--help)      usage; exit 0 ;;
    *)              echo "Unknown option: $arg" >&2; usage >&2; exit 1 ;;
  esac
done

MARKETPLACE_NAME="jplugin-agentic-development"
PLUGIN_ID="jplugin@$MARKETPLACE_NAME"
PLUGIN_OUTCOME=""   # Installed | Already | Skipped
LEGACY_OUTCOME=""   # Clean | Kept(n) | Removed(n)

# install_claude_plugin REPO_DIR — sets PLUGIN_OUTCOME.
# Registers the checkout as a directory marketplace and installs the plugin at
# user scope. Both writes are idempotent, so a crash between them is recovered by
# the next run. A CLI exit code other than 0 aborts the script (set -e) with the
# CLI's own output — never silently continues.
# register_marketplace REPO_DIR — idempotent; PLUGIN_OUTCOME=Installed when it wrote.
register_marketplace() {
  local repo_dir="$1" listed
  # Capture before matching: under pipefail, `list | grep -q` fails whenever grep
  # exits at the match while the CLI is still writing (SIGPIPE), and re-adds it.
  listed="$(claude plugin marketplace list 2>/dev/null)" || listed=""
  if grep -qE "(^|[[:space:]])$MARKETPLACE_NAME([[:space:]]|\$)" <<< "$listed"; then
    ok "already" "marketplace $MARKETPLACE_NAME already registered"
    return 0
  fi
  claude plugin marketplace add "$repo_dir" \
    || { echo "  ERROR: 'claude plugin marketplace add' failed — see output above" >&2; exit 1; }
  ok "registered" "directory marketplace $MARKETPLACE_NAME → $repo_dir"
  PLUGIN_OUTCOME="Installed"
}

# install_plugin_user_scope — idempotent; PLUGIN_OUTCOME=Installed when it wrote.
install_plugin_user_scope() {
  if grep -qF "\"$PLUGIN_ID\"" "$CLAUDE_HOME/plugins/installed_plugins.json" 2>/dev/null; then
    ok "already" "$PLUGIN_ID already installed"
    return 0
  fi
  claude plugin install "$PLUGIN_ID" --scope user \
    || { echo "  ERROR: 'claude plugin install $PLUGIN_ID' failed — see output above" >&2; exit 1; }
  ok "installed" "$PLUGIN_ID (user scope)"
  PLUGIN_OUTCOME="Installed"
}

install_claude_plugin() {
  local repo_dir="$1"
  PLUGIN_OUTCOME="Already"
  if ! command -v claude >/dev/null 2>&1; then
    echo "  NOTE: claude CLI not found on PATH — plugin registration skipped."
    echo "  Install Claude Code, then re-run install.sh, or run by hand:"
    echo "    claude plugin marketplace add \"$repo_dir\""
    echo "    claude plugin install $PLUGIN_ID --scope user"
    PLUGIN_OUTCOME="Skipped"
    return 0
  fi
  register_marketplace "$repo_dir"
  install_plugin_user_scope
  # One marketplace per name (verified 2026-09-17): a project whose
  # .claude/settings.json declares the github source under this name replaces
  # this directory registration when opened. The installed record keeps its
  # installPath, so skills keep loading from this checkout until `plugin update`.
  echo "  (opening a project that declares the github marketplace replaces this directory"
  echo "   registration — re-running install.sh does not undo that; to point it back at the checkout run:"
  echo "     claude plugin marketplace remove $MARKETPLACE_NAME && claude plugin marketplace add \"$repo_dir\")"
}

# retired_template_skill_names REPO_DIR — skill names the template once shipped
# and later deleted, computed from history over both trees the way /tidy does.
# A shallow clone cannot answer, and says so rather than guessing.
retired_template_skill_names() {
  deleted_template_paths "$1" '.agents/skills/*/SKILL.md' '.claude/skills/*/SKILL.md' \
    | awk -F/ 'NF >= 3 { print $(NF-1) }' | sort -u
}

# retired_template_agent_names REPO_DIR — persona names the template once
# shipped under .agents/agents/ or .claude/agents/ and later deleted.
retired_template_agent_names() {
  deleted_template_paths "$1" '.agents/agents/*.md' '.claude/agents/*.md' \
    | awk -F/ '{ sub(/\.md$/, "", $NF); print $NF }' | sort -u
}

# shipped_template_copy REPO_DIR FILE NAME — whether FILE is byte-identical to a
# version of persona NAME the template once shipped (under .agents/agents/ or
# .claude/agents/). Anything else under that name may be the user's own.
shipped_template_copy() {
  local repo_dir="$1" file="$2" name="$3" blob
  blob="$(git -C "$repo_dir" hash-object -- "$file" 2>/dev/null)" || return 1
  [ -n "$blob" ] || return 1
  git -C "$repo_dir" log --format= --raw --no-abbrev --no-renames \
      -- ".agents/agents/$name.md" ".claude/agents/$name.md" 2>/dev/null \
    | awk '{ print $3; print $4 }' | grep -qx "$blob"
}

# deleted_template_paths REPO_DIR PATHSPEC... — every path matching PATHSPEC
# that history deleted. A shallow clone cannot answer, and says so.
deleted_template_paths() {
  local repo_dir="$1"; shift
  if ! git -C "$repo_dir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "  NOTE: not a git checkout — retired template names are unknown; only current names are candidates" >&2
    return 0
  fi
  if [ "$(git -C "$repo_dir" rev-parse --is-shallow-repository 2>/dev/null)" = "true" ]; then
    echo "  NOTE: shallow clone — retired template names are unknown; only current names are candidates" >&2
    return 0
  fi
  git -C "$repo_dir" log --no-renames --diff-filter=D --name-only --format= -- "$@" 2>/dev/null
}

# legacy_skill_candidates REPO_DIR — entries under ~/.claude/skills/ whose name
# the template ships now or once shipped. Everything else there is the user's
# own and is never a candidate (lesson #52: the old "not in the template"
# predicate is exactly the protected set).
legacy_skill_candidates() {
  local repo_dir="$1" known entry name
  known="$(ls "$repo_dir/.agents/skills" 2>/dev/null; retired_template_skill_names "$repo_dir")"
  for entry in "$CLAUDE_HOME/skills"/*/; do
    [ -d "$entry" ] || continue
    name="$(basename "$entry")"
    if printf '%s\n' "$known" | grep -qxF -- "$name"; then
      printf '%s\n' "$name"
    fi
  done
  return 0
}

# remove_legacy_skill_copies REPO_DIR — sets LEGACY_OUTCOME.
# Lists the candidates and asks once. y deletes them; N, EOF or a
# non-interactive run deletes nothing and prints the manual command.
remove_legacy_skill_copies() {
  local candidates count reply=""
  candidates="$(legacy_skill_candidates "$1")"
  if [ -z "$candidates" ]; then
    ok "clean" "~/.claude/skills/ holds no pre-plugin template copies"
    LEGACY_OUTCOME="Clean"
    return 0
  fi
  count="$(printf '%s\n' "$candidates" | wc -l | tr -d ' ')"
  echo ""
  echo "  ~/.claude/skills/ still holds $count pre-plugin copies of template skills:"
  printf '%s\n' "$candidates" | sed 's/^/    - /'
  echo "  While they exist, /<name> runs the stale copy instead of the plugin's skill."
  printf '  Delete them? [y/N] '
  read -r reply || reply=""
  if [ "$reply" != "y" ] && [ "$reply" != "Y" ]; then
    echo "  Kept. Remove them later with:"
    echo "    (cd \"$CLAUDE_HOME/skills\" && rm -rf $(printf '%s ' $candidates))"
    LEGACY_OUTCOME="Kept($count)"
    return 0
  fi
  printf '%s\n' "$candidates" | while IFS= read -r name; do
    [ -n "$name" ] && rm -rf "$CLAUDE_HOME/skills/$name"
  done
  ok "removed" "$count pre-plugin copies deleted"
  LEGACY_OUTCOME="Removed($count)"
}

# report_skills_source PLUGIN_OUTCOME LEGACY_OUTCOME — the derived machine state
# (spec § Data models). Every pair the two steps can produce is named; anything
# else is a bug in this script and is reported as one, never guessed at.
report_skills_source() {
  case "$1/$2" in
    Skipped/)            echo "  skills source: legacy-copy (plugin not registered)" ;;
    */Clean|*/Removed*)  echo "  skills source: plugin" ;;
    */Kept*)             echo "  skills source: both (plugin installed; pre-plugin copies kept)" ;;
    *)                   echo "  ERROR: unrecognised install outcome '$1/$2'" >&2; return 1 ;;
  esac
}

# ── Copies an earlier install.sh wrote, and nothing reads any more ───────────
# Before specs/single-instruction-file.md this script copied CLAUDE.md to
# ~/.claude/CLAUDE.md, copied session-start.sh to ~/.claude/hooks/ and registered
# it in ~/.claude/settings.json, and the Codex adapter rendered the shared rules
# into ~/.codex/AGENTS.md. Every project now reads the rules from the managed
# block of its own AGENTS.md, and the plugin's hooks/hooks.json runs the session
# hook, so those copies are stale: the old hook fires a second banner beside the
# plugin's, and the old CLAUDE.md carries rules /sync no longer updates. They are
# listed and deleted only after a typed y — never silently (D8, D9, D17).
CODEX_HOME="${CODEX_HOME:-$HOME/.codex}"
# The slug before the repository rename, assembled so the identity sweep
# (tests/test-repo-identity.sh) does not read this script as a live reference.
LEGACY_SLUG="coding-agent"; LEGACY_SLUG="$LEGACY_SLUG-workflow"
STALE_OUTCOME=""    # Clean | Kept(n) | Removed(n)
STALE_HOOK_KEPT=0   # 1 when the SessionStart copy stays — the summary names the double banner

# python_bin — the interpreter that edits ~/.claude/settings.json; empty when none.
python_bin() {
  if command -v python3 >/dev/null 2>&1; then command -v python3
  elif command -v python >/dev/null 2>&1; then command -v python
  fi
}

# template_managed_claude_md FILE — the copy step 1 used to write: the template
# header in its first five lines, or (between slices 2 and 5) the one-line
# pointer. A file with neither is the user's own and is never listed (D9, D17).
template_managed_claude_md() {
  [ -f "$1" ] || return 1
  if head -n 5 "$1" | grep -q 'Template-managed'; then return 0; fi
  [ "$(tr -d '\r' < "$1" | grep -v '^[[:space:]]*$')" = "@AGENTS.md" ]
}

# display_path DIR — `~/…` when DIR is under $HOME, else the literal path: the
# prompt names exactly what a `y` removes, also under CLAUDE_CONFIG_DIR/CODEX_HOME.
display_path() {
  case "$1" in
    "$HOME"/*) printf '~/%s' "${1#"$HOME"/}" ;;
    *)         printf '%s' "$1" ;;
  esac
}

# hook_spellings — the ways an earlier install.sh could have named its copy in a
# SessionStart command: the resolved $CLAUDE_HOME it embedded, plus the `~/` and
# `$HOME/` spellings of the same file. One line each; both the grep below and the
# Python prune read this list, so they can never disagree. A hook of the user's
# own that merely ends in hooks/session-start.sh is not on it and is never matched.
hook_spellings() {
  printf '%s/hooks/session-start.sh\n' "$CLAUDE_HOME"
  case "$CLAUDE_HOME" in
    "$HOME"/*) printf '~/%s/hooks/session-start.sh\n$HOME/%s/hooks/session-start.sh\n' \
                 "${CLAUDE_HOME#"$HOME"/}" "${CLAUDE_HOME#"$HOME"/}" ;;
  esac
}

session_hook_registered() {
  [ -f "$CLAUDE_HOME/settings.json" ] || return 1
  hook_spellings | grep -qF -f - "$CLAUDE_HOME/settings.json"
}

# codex_block_present — exactly one begin and one end marker (either slug). A
# file with a begin marker and no end is malformed and is never touched: the
# strip would take every line below the marker with it.
codex_block_present() {
  [ -f "$CODEX_HOME/AGENTS.md" ] || return 1
  [ "$(grep -cE "^<!-- (jplugin-agentic-development|$LEGACY_SLUG):begin -->" "$CODEX_HOME/AGENTS.md")" = 1 ] \
    && [ "$(grep -cE "^<!-- (jplugin-agentic-development|$LEGACY_SLUG):end -->" "$CODEX_HOME/AGENTS.md")" = 1 ]
}

# stale_global_copies — one line per stale item: `<kind><TAB><what the user sees>`.
# The hook copy is offered only once the plugin is registered: without it, that
# copy is the only banner this machine has.
stale_global_copies() {
  local claude_dir codex_dir begins ends
  claude_dir="$(display_path "$CLAUDE_HOME")"; codex_dir="$(display_path "$CODEX_HOME")"
  if template_managed_claude_md "$CLAUDE_HOME/CLAUDE.md"; then
    printf 'claude-md\t%s/CLAUDE.md (the template rules an earlier install.sh copied; every project reads them from its own AGENTS.md now — moved aside as CLAUDE.md.pre-plugin.bak, not deleted)\n' "$claude_dir"
  fi
  if [ "$PLUGIN_OUTCOME" != "Skipped" ] \
     && { [ -f "$CLAUDE_HOME/hooks/session-start.sh" ] || session_hook_registered; }; then
    printf 'session-hook\t%s/hooks/session-start.sh and its SessionStart entry in %s/settings.json (the plugin runs the hook now; this copy fires a second banner)\n' "$claude_dir" "$claude_dir"
  fi
  if codex_block_present; then
    printf 'codex-block\tthe managed block in %s/AGENTS.md (the file stays; only the block between the markers goes)\n' "$codex_dir"
  elif [ -f "$CODEX_HOME/AGENTS.md" ]; then
    # Markers present but not one matched pair: never touched, and never silently
    # "clean" either — the user is told what to fix by hand.
    begins="$(grep -cE "^<!-- (jplugin-agentic-development|$LEGACY_SLUG):begin -->" "$CODEX_HOME/AGENTS.md" || true)"
    ends="$(grep -cE "^<!-- (jplugin-agentic-development|$LEGACY_SLUG):end -->" "$CODEX_HOME/AGENTS.md" || true)"
    if [ "$begins" != 0 ] || [ "$ends" != 0 ]; then
      echo "  NOTE: $codex_dir/AGENTS.md has $begins begin / $ends end marker(s) — left untouched; fix the pair by hand" >&2
    fi
  fi
}

# remove_session_hook — the script and its settings entry go together, or
# neither does: a dangling command would fail on every session start. Returns 1
# when the pair is kept. The Python matches only the spellings hook_spellings
# lists, writes through a temp file + os.replace so an interrupted run never
# leaves a truncated settings.json, and exits 3 without writing when no
# SessionStart entry matched — the file is then named in a NOTE and nothing is
# touched. The spellings travel in a file, not in argv or the environment: MSYS
# (Git Bash) rewrites POSIX-looking paths in both when it starts a native python,
# and the strings must match the JSON exactly as bash wrote them.
remove_session_hook() {
  local python rc=0 settings_shown spellings
  settings_shown="$(display_path "$CLAUDE_HOME")/settings.json"
  if session_hook_registered; then
    python="$(python_bin)"
    if [ -z "$python" ]; then
      echo "  NOTE: neither python3 nor python found — the SessionStart entry in $settings_shown stays, and so does its script"
      return 1
    fi
    spellings="$(mktemp)"
    hook_spellings > "$spellings"
    "$python" - "$CLAUDE_HOME/settings.json" "$spellings" <<'PY' || rc=$?
import json, os, sys
path, spellings_file = sys.argv[1], sys.argv[2]
with open(spellings_file, encoding="utf-8") as handle:
    spellings = {line.rstrip("\r\n").replace("\\", "/") for line in handle if line.strip()}


def is_ours(command):
    text = command.strip()
    for shell in ("bash ", "sh "):
        if text.startswith(shell):
            text = text[len(shell):].strip()
    return text.strip("\"'").replace("\\", "/") in spellings


try:
    with open(path, encoding="utf-8") as handle:
        settings = json.load(handle)
except (OSError, ValueError) as exc:
    print(f"  NOTE: {path}: {exc} — the SessionStart entry stays, and so does its script")
    sys.exit(1)
hooks = settings.get("hooks", {})
groups = hooks.get("SessionStart", [])
removed = 0
for group in groups:
    kept = [hook for hook in group.get("hooks", []) if not is_ours(hook.get("command", ""))]
    removed += len(group.get("hooks", [])) - len(kept)
    group["hooks"] = kept
if removed == 0:
    sys.exit(3)
hooks["SessionStart"] = [group for group in groups if group.get("hooks")]
if not hooks["SessionStart"]:
    hooks.pop("SessionStart")
if "hooks" in settings and not hooks:
    settings.pop("hooks")
temporary = path + ".tmp"
with open(temporary, "w", encoding="utf-8") as handle:
    json.dump(settings, handle, indent=2, ensure_ascii=False)
    handle.write("\n")
os.replace(temporary, path)
PY
    rm -f "$spellings"
    case "$rc" in
      0) ;;
      3) echo "  NOTE: $settings_shown names hooks/session-start.sh outside a SessionStart entry — nothing rewritten; the script stays with it"
         return 1 ;;
      *) return 1 ;;
    esac
  fi
  rm -f "$CLAUDE_HOME/hooks/session-start.sh"
  rmdir "$CLAUDE_HOME/hooks" 2>/dev/null || true
}

# strip_codex_block FILE — removes the block between the markers (either slug)
# and the blank line after it; every other line stays (D8). Returns 1 and
# leaves the file alone when the end marker never comes, or when awk itself
# could not run — the two are reported apart.
strip_codex_block() {
  local tmp="$1.tmp.$$"
  local rc=0
  awk -v legacy="$LEGACY_SLUG" '
    BEGIN { begin_re = "^<!-- (jplugin-agentic-development|" legacy "):begin -->"
            end_re   = "^<!-- (jplugin-agentic-development|" legacy "):end -->" }
    !skip && $0 ~ begin_re { skip = 1; next }
    skip && $0 ~ end_re    { skip = 0; drop_blank = 1; next }
    skip                   { next }
    drop_blank && $0 ~ /^[[:space:]]*$/ { drop_blank = 0; next }
    { drop_blank = 0; print }
    END { if (skip) exit 1 }
  ' "$1" > "$tmp" || rc=$?
  if [ "$rc" -eq 1 ]; then
    rm -f "$tmp"
    echo "  NOTE: $1 has a begin marker with no end marker — left untouched; remove the block by hand"
    return 1
  elif [ "$rc" -ne 0 ]; then
    # Not awk's own verdict: a redirect failure, a missing awk — say that, not "malformed".
    rm -f "$tmp"
    echo "  NOTE: could not rewrite $1 (awk exit $rc) — left untouched"
    return 1
  fi
  # cat, not mv: writes through a symlinked AGENTS.md and keeps the file's mode.
  cat "$tmp" > "$1" && rm -f "$tmp"
}

# remove_stale_global_copies — sets STALE_OUTCOME. Lists the stale copies and
# asks once, in the remove_legacy_skill_copies shape: y removes them; N, EOF or
# a non-interactive run keeps every one.
remove_stale_global_copies() {
  local items count reply="" kind kept=0 removed=0
  items="$(stale_global_copies)"
  if [ -z "$items" ]; then
    ok "clean" "no copies from an earlier install.sh to remove"
    STALE_OUTCOME="Clean"
    return 0
  fi
  count="$(printf '%s\n' "$items" | wc -l | tr -d ' ')"
  echo ""
  echo "  An earlier install.sh left $count item(s) nothing reads any more:"
  printf '%s\n' "$items" | cut -f2- | sed 's/^/    - /'
  printf '  Delete them? [y/N] '
  read -r reply || reply=""
  if [ "$reply" != "y" ] && [ "$reply" != "Y" ]; then
    echo "  Kept."
    if printf '%s\n' "$items" | cut -f1 | grep -qx 'session-hook'; then STALE_HOOK_KEPT=1; fi
    STALE_OUTCOME="Kept($count)"
    return 0
  fi
  while IFS=$'\t' read -r kind _; do
    case "$kind" in
      claude-md)    mv -f "$CLAUDE_HOME/CLAUDE.md" "$CLAUDE_HOME/CLAUDE.md.pre-plugin.bak"; removed=$((removed + 1)) ;;
      session-hook) if remove_session_hook; then removed=$((removed + 1)); else kept=$((kept + 1)); STALE_HOOK_KEPT=1; fi ;;
      codex-block)  if strip_codex_block "$CODEX_HOME/AGENTS.md"; then removed=$((removed + 1)); else kept=$((kept + 1)); fi ;;
    esac
  done <<< "$items"
  ok "removed" "$removed item(s) removed"
  if [ "$kept" -gt 0 ]; then STALE_OUTCOME="Kept($kept)"; else STALE_OUTCOME="Removed($removed)"; fi
}

# ── 1. Claude Code plugin ─────────────────────────────────────────────────────
mkdir -p "$CLAUDE_HOME"
# Skills reach Claude Code through the jplugin plugin, whose manifest points at
# .agents/skills/. Nothing is copied into ~/.claude/skills/ any more; the
# pre-plugin copies an earlier install left there are offered for removal, and
# only when the plugin actually got registered — a machine without the CLI keeps
# them, because they are all it has.
step "Registering the jplugin plugin"
install_claude_plugin "$REPO_DIR"
if [ "$PLUGIN_OUTCOME" != "Skipped" ]; then
  remove_legacy_skill_copies "$REPO_DIR"
fi
report_skills_source "$PLUGIN_OUTCOME" "$LEGACY_OUTCOME"

# ── 2. Shared workflow → ~/.agents/ ──────────────────────────────────────────
step "Installing shared workflow → ~/.agents/"
mkdir -p "$HOME/.agents"
cp -r "$REPO_DIR/.agents/"* "$HOME/.agents/"
ok "copied" "~/.agents/ ($(find "$HOME/.agents/skills" -name 'SKILL.md' | wc -l | tr -d ' ') skills)"
# The copy never deletes, so a file the template moved or removed would stay at
# its old path for good (#475). Only unchanged template copies are removed.
# Personas are left out: projects not yet synced still dispatch a retired one,
# so the notice below names them instead.
bash "$REPO_DIR/scripts/prune-superseded.sh" "$REPO_DIR" "$HOME/.agents" .agents --keep .agents/agents
# A retired skill whose files were all unchanged is gone after the prune. One
# with an edited file stays beside its replacement for Pi and Codex. Named, never
# deleted: ~/.agents/ may hold the user's own skills too.
stale_agents="$(retired_template_skill_names "$REPO_DIR" 2>/dev/null | while IFS= read -r name; do
  if [ -n "$name" ] && [ -d "$HOME/.agents/skills/$name" ] && [ ! -d "$REPO_DIR/.agents/skills/$name" ]; then echo "$name"; fi
done; true)"
if [ -n "$stale_agents" ]; then
  echo "  NOTE: ~/.agents/skills/ still holds retired template skills: $(printf '%s ' $stale_agents)"
  echo "        Pi and Codex list them beside their replacements; remove with: (cd \"$HOME/.agents/skills\" && rm -rf $(printf '%s ' $stale_agents))"
fi

# ── 3. Global agents ─────────────────────────────────────────────────────────
step "Installing global agents → ~/.claude/agents/"
mkdir -p "$CLAUDE_HOME/agents"
cp "$REPO_DIR/.claude/agents/"*.md "$CLAUDE_HOME/agents/"
ok "copied" "$(ls "$CLAUDE_HOME/agents/"*.md | wc -l | tr -d ' ') agents"
# The copies are additive, so a persona the template retired stays dispatchable
# beside its replacement, and projects not yet synced still dispatch it. Named,
# never deleted: both directories may hold the user's own agents, so only an
# unchanged template copy gets a removal command, and only for later.
stale_personas=""; unverified_personas=""
while IFS= read -r name; do
  [ -n "$name" ] && [ ! -f "$REPO_DIR/.claude/agents/$name.md" ] || continue
  for dir in "$CLAUDE_HOME/agents" "$HOME/.agents/agents"; do
    [ -f "$dir/$name.md" ] || continue
    if shipped_template_copy "$REPO_DIR" "$dir/$name.md" "$name"; then
      stale_personas="$stale_personas$dir/$name.md"$'\n'
    else
      unverified_personas="$unverified_personas$dir/$name.md"$'\n'
    fi
  done
done <<EOF_PERSONAS
$(retired_template_agent_names "$REPO_DIR" 2>/dev/null)
EOF_PERSONAS
# One path per line: a home directory may contain spaces, so never word-split.
if [ -n "$stale_personas" ]; then
  echo "  NOTE: retired template agents still installed, unchanged: $(printf '%s' "$stale_personas" | while IFS= read -r f; do basename "$f" .md; done | sort -u | tr '\n' ' ')"
  echo "        projects not yet synced past this release still dispatch them; keep them until every project"
  echo "        on this machine has synced, then remove with: rm -f $(printf '%s' "$stale_personas" | while IFS= read -r f; do printf '%q ' "$f"; done)"
fi
if [ -n "$unverified_personas" ]; then
  echo "  NOTE: left alone — named like a retired template agent but not a copy the template shipped (yours, or changed):"
  printf '%s' "$unverified_personas" | while IFS= read -r f; do echo "        $f"; done
fi

# ── 4. Copies an earlier install.sh wrote ────────────────────────────────────
# The plugin's hooks/hooks.json runs session-start.sh from the checkout and the
# shared rules live in each project's AGENTS.md; the helpers above list what an
# earlier version of this script wrote and nothing reads now.
step "Removing copies an earlier install.sh wrote"
remove_stale_global_copies

# NOTE: there is deliberately no step here writing a top-level `skills` key into
# ~/.claude/settings.json. Claude Code's settings schema is strict and has no such
# field (verified against the CLI's own schema: it exposes `skillOverrides` and
# `disableBundledSkills`, but no skill-path array), so writing one makes the CLI
# report `Unrecognized field: skills`. It is also unnecessary — Claude Code loads
# the skills through the plugin step 2 registers. Pi is a separate schema and
# is still configured below.

# ── 5. Configure Pi if installed ─────────────────────────────────────────────
# Only the skill path is written here. `subagents.agentOverrides` stays
# hand-maintained from PI_SETUP.md § Sub-Agent Routing: its values are concrete
# provider routes (openrouter/deepseek/...) that hold only for an account with
# that provider, and writing them here would give the mapping a second home to
# keep in step with PI_SETUP.md. tests/test-pi-overrides-drift.sh catches a
# live file that has fallen behind it.
PI_SETTINGS="$HOME/.pi/agent/settings.json"
if [ -f "$PI_SETTINGS" ]; then
  step "Configuring Pi skill paths"
  if command -v jq > /dev/null 2>&1; then
    if jq -e '.skills | index("~/.agents/skills")' "$PI_SETTINGS" > /dev/null 2>&1; then
      ok "already" "~/.agents/skills already in Pi settings"
    else
      jq '.skills = ((.skills // []) + ["~/.agents/skills"])' "$PI_SETTINGS" > /tmp/pi_settings_tmp.json && mv /tmp/pi_settings_tmp.json "$PI_SETTINGS"
      ok "updated" "added ~/.agents/skills to Pi settings"
    fi
  else
    echo "  NOTE: jq not found — Pi skill path not automatically added."
  fi
fi

# ── 6. Wire graphify into this project (optional) ────────────────────────────
# Only a person running this installer can accept a package install. Agents and
# non-interactive invocations receive the exact command instead.
step "Wiring graphify (optional)"
GRAPHIFY_PIN="$(cat "$REPO_DIR/.agents/graphify.pin" 2>/dev/null || true)"
GRAPHIFY_VERSION=""
if command -v graphify >/dev/null 2>&1; then
  GRAPHIFY_VERSION="$(timeout 5 graphify --version 2>/dev/null || true)"
  GRAPHIFY_VERSION="${GRAPHIFY_VERSION##* }"
fi
if [ -z "$GRAPHIFY_PIN" ]; then
  echo "  NOTE: graphify pin missing at $REPO_DIR/.agents/graphify.pin — optional wiring skipped."
else
  if [ "$GRAPHIFY_VERSION" != "$GRAPHIFY_PIN" ]; then
    if [ -t 0 ] && [ "${CI+x}" != x ] && command -v pipx >/dev/null 2>&1; then
      printf '  Install/upgrade graphify with pipx install --force graphifyy==%s? [y/N] ' "$GRAPHIFY_PIN"
      answer=""; read -r answer || true
      case "$answer" in
        y|Y) pipx install --force "graphifyy==$GRAPHIFY_PIN" || echo "  NOTE: graphify install failed — continuing without an upgrade." ;;
      esac
    else
      echo "  NOTE: graphify missing or version differs from $GRAPHIFY_PIN — run: pipx install --force graphifyy==$GRAPHIFY_PIN"
    fi
  fi
  if command -v graphify >/dev/null 2>&1; then
    graphify_python="$(python_bin)"
    if [ -z "$graphify_python" ]; then
      echo "  NOTE: graphify wiring needs Python to strip the stock report hook — skipped."
    else
      timeout 20 graphify claude install >/dev/null 2>&1 || echo "  NOTE: graphify rules wiring failed — continuing."
      timeout 20 graphify hook install >/dev/null 2>&1 || echo "  NOTE: graphify git-hook wiring failed — continuing."

      # Keep the rules outside the managed block, but never keep the stock
      # whole-report hook or its unbounded read instruction.
      if [ -f CLAUDE.md ] && grep -q '^## graphify$' CLAUDE.md; then
        [ -f AGENTS.md ] || printf '# Project Instructions\n' > AGENTS.md
        if ! grep -q '^## graphify$' AGENTS.md; then
          { printf '\n'; awk '/^## graphify$/{f=1} f' CLAUDE.md; } >> AGENTS.md
        fi
        awk '/^## graphify$/{exit} {print}' CLAUDE.md > CLAUDE.md.tmp && mv CLAUDE.md.tmp CLAUDE.md
        if [ "$(grep -c . CLAUDE.md)" = "1" ] && grep -qx '@AGENTS.md' CLAUDE.md; then
          printf '@AGENTS.md\n' > CLAUDE.md
        fi
      fi
      graphify_cleanup=0
      if ! "$graphify_python" - <<'PYGRAPH'
import json
import os
from pathlib import Path
import shlex
import tempfile

def stock_graphify_hook(hook):
    command = str(hook.get('command', ''))
    if 'GRAPH_REPORT.md' in command:
        return True
    try:
        argv = shlex.split(command)
    except ValueError:
        return False
    return (len(argv) > 1 and argv[0].replace('\\', '/').rsplit('/', 1)[-1] in {'graphify', 'graphify.exe'}
            and argv[1] == 'hook-guard')

settings = Path('.claude/settings.json')
if settings.exists():
    data = json.loads(settings.read_text(encoding='utf-8'))
    entries = data.get('hooks', {}).get('PreToolUse', [])
    retained = []
    for entry in entries:
        hooks = entry.get('hooks', [])
        safe = [hook for hook in hooks if not stock_graphify_hook(hook)]
        if safe or not hooks:
            retained.append(dict(entry, hooks=safe) if hooks else entry)
    if retained != entries:
        data['hooks']['PreToolUse'] = retained
        with tempfile.NamedTemporaryFile(mode='w', encoding='utf-8', dir=settings.parent, delete=False) as out:
            json.dump(data, out, indent=2)
            out.write('\n')
            temporary = out.name
        os.replace(temporary, settings)
rules = Path('AGENTS.md')
if rules.exists():
    lines = rules.read_text(encoding='utf-8').splitlines(keepends=True)
    query = '- Navigate with `timeout 20 graphify query "<question>" --budget 1500`; use Grep on failure.\n'
    retained = []
    in_graphify = False
    for line in lines:
        if line.startswith('## '):
            in_graphify = line.strip() == '## graphify'
            retained.append(line)
            if in_graphify:
                retained.append(query)
        elif not in_graphify or ('GRAPH_REPORT.md' not in line and line != query):
            retained.append(line)
    rules.write_text(''.join(retained), encoding='utf-8')
PYGRAPH
      then
        echo "  NOTE: graphify report-hook cleanup failed — inspect .claude/settings.json and AGENTS.md."
      else
        graphify_cleanup=1
      fi
      # The generated graph is machine-local and must not enter commits or
      # unscoped search results. Both exclusions are idempotent.
      if ! grep -qx "graphify-out/" .gitignore 2>/dev/null; then
        printf '\n# graphify knowledge graph — machine-local, rebuilt by post-commit hook\ngraphify-out/\n' >> .gitignore
      fi
      if ! grep -qx "graphify-out/" .ignore 2>/dev/null; then
        printf '# Search-tool exclusions (ripgrep, fd — plain `grep -r` does NOT honour this).\ngraphify-out/\nnode_modules/\n' >> .ignore
      fi
      if [ "$graphify_cleanup" -eq 1 ]; then
        ok "wired" "graphify: budgeted AGENTS.md rules + git hooks + .gitignore/.ignore (stock report hook removed)"
      fi
    fi
  fi
fi

# ── 6b. Pinned @playwright/cli + Chromium (optional) ─────────────────────────
# Visual e2e evidence drives a real browser through playwright-cli. The package is
# 0.x, so it is pinned (a minor bump can rename commands). The pin lives only in
# `pinned_version` in .agents/references/browsers/playwright-cli.md and is read from there. Optional
# like graphify: no npm, no readable pin, or a failed download prints a NOTE and never
# changes the exit code, and there is no prompt. The npm install is skipped when the pinned version is already
# present; `install-browser` still runs because it is idempotent upstream.
PLAYWRIGHT_RUNBOOK="$REPO_DIR/.agents/references/browsers/playwright-cli.md"
PLAYWRIGHT_CLI_VERSION="$(sed -n "s/^pinned_version: *[\"']\{0,1\}\([^\"' ]*\)[\"']\{0,1\}[[:space:]]*\$/\1/p" "$PLAYWRIGHT_RUNBOOK" 2> /dev/null | head -n 1 || true)"
step "Installing @playwright/cli ${PLAYWRIGHT_CLI_VERSION:-(unpinned)} + Chromium (optional)"
if [ -z "$PLAYWRIGHT_CLI_VERSION" ]; then
  echo "  NOTE: no pinned_version in $PLAYWRIGHT_RUNBOOK — optional @playwright/cli install skipped."
elif ! command -v npm > /dev/null 2>&1; then
  echo "  NOTE: npm not found — optional @playwright/cli install skipped."
  echo "  Install with: npm install -g @playwright/cli@$PLAYWRIGHT_CLI_VERSION && playwright-cli install-browser chromium"
else
  if playwright-cli --version 2> /dev/null | grep -qF "$PLAYWRIGHT_CLI_VERSION"; then
    ok "present" "@playwright/cli $PLAYWRIGHT_CLI_VERSION"
  elif npm install -g "@playwright/cli@$PLAYWRIGHT_CLI_VERSION" > /dev/null 2>&1; then
    ok "installed" "@playwright/cli $PLAYWRIGHT_CLI_VERSION"
  else
    echo "  NOTE: npm install -g @playwright/cli@$PLAYWRIGHT_CLI_VERSION failed — optional, skipped."
  fi
  if command -v playwright-cli > /dev/null 2>&1; then
    if playwright-cli install-browser chromium > /dev/null 2>&1; then
      ok "installed" "Chromium for playwright-cli"
    else
      echo "  NOTE: browser download failed — run: playwright-cli install-browser chromium"
    fi
  fi
fi

# ── 6c. Archify — pinned diagram tool for /diagram (optional) ────────────────
# /diagram renders architecture diagrams through Archify (tt-a1i/archify), cloned once
# at a pinned tag and verified against the pinned commit, since a tag can be moved. The
# sparse clone keeps only the `archify/` skill package and LICENSE (~25 MB, not ~140 MB).
# Optional like Playwright: no node, node < 18 or a failed clone prints a NOTE with the
# install command and never changes the exit code, and there is no prompt. An existing
# $ARCHIFY_HOME is never re-cloned or modified here — a mismatch only prints the remedy.
# ARCHIFY_URL overrides the clone source (the test seam).
ARCHIFY_REPO="https://github.com/tt-a1i/archify"
ARCHIFY_TAG="v3.2.0"
ARCHIFY_COMMIT="208acba8d412335185b2056fedf54b3405df43fb"
ARCHIFY_HOME="${ARCHIFY_HOME:-$HOME/.local/share/jplugin/archify}"
ARCHIFY_URL="${ARCHIFY_URL:-$ARCHIFY_REPO}"
ARCHIFY_INSTALL_CMD="git clone --depth 1 --branch $ARCHIFY_TAG --filter=blob:none --sparse $ARCHIFY_REPO \"$ARCHIFY_HOME\" && git -C \"$ARCHIFY_HOME\" sparse-checkout set --no-cone /archify/ /LICENSE"
ARCHIFY_TMP="$ARCHIFY_HOME.tmp.$$"
ARCHIFY_NODE_VERSION=""
if command -v node > /dev/null 2>&1; then ARCHIFY_NODE_VERSION="$(node --version 2> /dev/null || true)"; fi
ARCHIFY_NODE_MAJOR="$(printf %s "$ARCHIFY_NODE_VERSION" | sed -n 's/^v\{0,1\}\([0-9]\{1,\}\)\..*/\1/p')"
step "Installing Archify $ARCHIFY_TAG → $ARCHIFY_HOME (optional)"
if ! command -v node > /dev/null 2>&1; then
  echo "  NOTE: node not found — Archify (the /diagram tool) skipped. Install it later with:"
  echo "    $ARCHIFY_INSTALL_CMD"
elif [ "${ARCHIFY_NODE_MAJOR:-0}" -lt 18 ]; then
  echo "  NOTE: node ${ARCHIFY_NODE_VERSION:-(unknown version)} is older than 18 — Archify requires Node >= 18; skipped. Install it later with:"
  echo "    $ARCHIFY_INSTALL_CMD"
elif [ -e "$ARCHIFY_HOME" ]; then
  ARCHIFY_HEAD="$(git -C "$ARCHIFY_HOME" rev-parse HEAD 2> /dev/null || true)"
  if [ "$ARCHIFY_HEAD" = "$ARCHIFY_COMMIT" ]; then
    ok "present" "Archify $ARCHIFY_TAG present ($ARCHIFY_HOME)"
  else
    echo "  NOTE: $ARCHIFY_HOME holds ${ARCHIFY_HEAD:-not a git checkout}, not the pinned $ARCHIFY_COMMIT — left untouched. To re-install:"
    echo "    rm -rf \"$ARCHIFY_HOME\" && $ARCHIFY_INSTALL_CMD"
  fi
else
  rm -rf "$ARCHIFY_TMP"
  mkdir -p "$(dirname "$ARCHIFY_HOME")"
  if git clone --quiet --depth 1 --branch "$ARCHIFY_TAG" --filter=blob:none --sparse -- "$ARCHIFY_URL" "$ARCHIFY_TMP" > /dev/null 2>&1 \
    && git -C "$ARCHIFY_TMP" sparse-checkout set --no-cone /archify/ /LICENSE > /dev/null 2>&1; then
    ARCHIFY_HEAD="$(git -C "$ARCHIFY_TMP" rev-parse HEAD 2> /dev/null || true)"
    if [ "$ARCHIFY_HEAD" = "$ARCHIFY_COMMIT" ]; then
      mv "$ARCHIFY_TMP" "$ARCHIFY_HOME"
      ok "installed" "Archify $ARCHIFY_TAG installed → $ARCHIFY_HOME"
    else
      rm -rf "$ARCHIFY_TMP"
      echo "  NOTE: tag $ARCHIFY_TAG resolved to ${ARCHIFY_HEAD:-an unreadable commit}, pinned $ARCHIFY_COMMIT — not installed."
    fi
  else
    rm -rf "$ARCHIFY_TMP"
    echo "  NOTE: git clone $ARCHIFY_URL failed — optional, skipped. Install it later with:"
    echo "    $ARCHIFY_INSTALL_CMD"
  fi
fi

# ── 7. Git template directory ─────────────────────────────────────────────────
step "Setting up git template dir → $GIT_TEMPLATE_DIR"
mkdir -p "$GIT_TEMPLATE_DIR/hooks"

# pre-push hook: package.json gate scripts (config.prepush, default typecheck + lint)
# before every git push (harness-agnostic), with the unattended scanner and its
# rules in hooks/jplugin/ beside it, so a fresh clone is scanned too
bash "$REPO_DIR/.agents/git-hooks/pre-push" --install "$GIT_TEMPLATE_DIR/hooks" \
  || { echo "  ERROR: could not install the pre-push hook into $GIT_TEMPLATE_DIR/hooks" >&2; exit 1; }
ok "installed" "pre-push hook (package.json gates + wrap-up gate + unattended scanner)"

# A git template applies only to repositories created *after* installation, so
# every already-cloned repo — including this one — would never receive the hook.
# That is how the previous pre-push guard ended up dormant: present in the tree,
# wired nowhere. Install into the current repo too when there is one. --git-path
# hooks is the one resolver that works from a linked worktree (where .git is a
# file), honours core.hooksPath, and is shared by every worktree of the repo.
if CURRENT_HOOKS_DIR="$(git rev-parse --path-format=absolute --git-path hooks 2>/dev/null)"; then
  bash "$REPO_DIR/.agents/git-hooks/pre-push" --install "$CURRENT_HOOKS_DIR" \
    || { echo "  ERROR: could not install the pre-push hook into $CURRENT_HOOKS_DIR" >&2; exit 1; }
  ok "installed" "pre-push hook → $CURRENT_HOOKS_DIR (existing repo)"
fi

git config --global init.templateDir "$GIT_TEMPLATE_DIR"
ok "set" "git config --global init.templateDir $GIT_TEMPLATE_DIR"

# ── 8. Project scaffold → ~/.agents/project-template + `git scaffold` ────────
# Git has no post-init hook: a template dir only seeds .git/, it never runs
# anything on `git init`. The hooks/post-init this step used to write was copied
# into every new repo and executed nowhere. Bootstrap is now an explicit,
# supported entry point — a global git alias — backed by a template copy that
# lives next to the script, so it resolves whatever path this checkout sits at.
step "Installing project scaffold → ~/.agents/project-template + git scaffold"
[ -d "$REPO_DIR/project-template" ] \
  || { echo "install.sh: project-template/ missing from $REPO_DIR — refusing to remove the installed copy" >&2; exit 1; }
rm -f "$GIT_TEMPLATE_DIR/hooks/post-init"   # dead hook left by earlier installs
rm -rf "$HOME/.agents/project-template"     # installer-owned copy; replaced wholesale
cp -r "$REPO_DIR/project-template" "$HOME/.agents/project-template"
mkdir -p "$HOME/.agents/bin"
cp "$REPO_DIR/scripts/scaffold-project.sh" "$HOME/.agents/bin/scaffold-project.sh"
chmod +x "$HOME/.agents/bin/scaffold-project.sh"
git config --global alias.scaffold '!bash "$HOME/.agents/bin/scaffold-project.sh"'
ok "copied" "~/.agents/project-template ($(find "$REPO_DIR/project-template" -type f | wc -l | tr -d ' ') files)"
ok "set" "git alias: git scaffold → ~/.agents/bin/scaffold-project.sh"

# ── 9. Print newproject shell function ───────────────────────────────────────
step "Shell function — add this to your ~/.bashrc or ~/.zshrc"
cat <<'SHELLCONFIG'

# ── Claude Workflow: new project bootstrapper ─────────────────────────────────
newproject() {
  local name="${1:?Usage: newproject <project-name>}"
  mkdir -p "$name" && cd "$name" || return 1
  git init -q && git scaffold || return 1   # explicit bootstrap: git has no post-init hook
  echo "# $name" > README.md
  git add . && git commit -q -m "chore: init project with coding-agent scaffold" || return 1
  echo ""
  echo "Project '$name' ready. Open with: claude"
}
# ─────────────────────────────────────────────────────────────────────────────

SHELLCONFIG

echo ""
echo -e "${BOLD}Done.${RESET}"
echo ""
echo "  Reload your shell:  source ~/.bashrc  (or ~/.zshrc)"
echo "  Start a new project: newproject my-app"
echo "  Or in an existing repo: git scaffold   (adds missing files, never overwrites)"
echo "  Pasted newproject before this version? Replace it — the old one relied on a"
echo "  post-init hook git never runs, so it committed unscaffolded repos."
echo ""
echo "  copies from an earlier install.sh: $STALE_OUTCOME"
if [ "$STALE_HOOK_KEPT" = "1" ]; then
  echo "  (the kept SessionStart entry still fires the old banner alongside the plugin's)"
fi
echo ""
echo "  Claude orients itself at session start in every project (learning-store"
echo "  counts, active tasks, git branch) through the plugin's SessionStart hook."
echo ""
