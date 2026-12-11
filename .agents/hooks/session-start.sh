#!/bin/bash
# Claude Code Session Start Hook
# Orients the agent at the beginning of every session by surfacing the learning
# store counts and active tasks without requiring manual reads.

set -eo pipefail

# Kill switch: skip hook if SKIP_SESSION_START=1
[ "${SKIP_SESSION_START:-0}" = "1" ] && exit 0

# ── Active-session sentinel ──────────────────────────────────────────────────
# Written here, removed by session-stop.sh. Cron jobs that source
# cron-quiet-hours.sh use its presence to suppress human-readable reporting
# during active sessions (failure-only path in observability discipline).
SENTINEL="${CLAUDE_SESSION_SENTINEL:-/tmp/claude-code-session-active}"
printf 'pid=%s\nstarted=%s\nrepo=%s\n' "$$" "$(date -u +%FT%TZ)" "$(pwd)" > "$SENTINEL" 2>/dev/null || true

DIVIDER="════════════════════════════════════════"

# ── Compaction-aware restore ─────────────────────────────────────────────────
# Claude Code passes a `source` field (startup|resume|compact|clear) as JSON on
# stdin. After a compaction we skip the heavy first-run banner and instead point
# the agent at the state flushed to disk by the PreCompact hook. Parsed with sed
# rather than jq: re-orientation matters most at exactly this moment, so the
# branch must not vanish on a machine that lacks an optional binary. Older CLIs
# omit the field — source stays startup, preserving the full banner, no
# regression. The tty guard keeps a manual run from blocking on empty stdin.
# Extracts one top-level JSON string field, or empty when absent. `|| true` on
# every stage: under `set -eo pipefail` a no-match sed plus an empty head would
# otherwise abort the hook, which is the silent-no-banner failure this file
# exists to avoid. The capture takes anything up to the closing quote — the
# caller's key is sanitised at GUARD_FILE below, so a narrower class would only
# reject legitimate ids without buying safety.
json_string_field() {  # json_string_field <field-name> <json>
  printf '%s' "$2" \
    | sed -n "s/.*\"$1\"[[:space:]]*:[[:space:]]*\"\\([^\"]*\\)\".*/\\1/p" \
    | head -1 || true
}

HOOK_SOURCE="startup"
if [ ! -t 0 ]; then
  HOOK_INPUT=$(cat 2>/dev/null || true)
  HOOK_SOURCE=$(json_string_field source "$HOOK_INPUT")
  HOOK_SOURCE="${HOOK_SOURCE:-startup}"
fi

# ── Double-invocation guard ──────────────────────────────────────────────────
# This hook is registered once, by the plugin's hooks/hooks.json. A machine that
# ran an older install.sh still registers it at user level, and a project synced
# before .claude/hooks/ was retired may still carry an entry in its own
# .claude/settings.json — until install.sh and /sync remove those, one session can
# fire it twice and the banner would print twice. The first invocation drops a
# session-scoped sentinel; the second exits silently.
# Escape hatch: CCW_SESSION_GUARD=0 (same convention as SKIP_SESSION_START).
# Reuses HOOK_INPUT above — stdin can only be consumed once.
#
# The key must be stable within one session and distinct across sessions. Both
# halves matter: too broad and a second session inherits the first's sentinel and
# gets no banner at all.
if [ "${CCW_SESSION_GUARD:-1}" != "0" ]; then
  # session_id is exactly that key, and Claude Code puts it in the payload.
  # Parsed with sed for the same reason `source` above is: jq is optional, and a
  # guard that reaches for its fallback whenever an optional binary is missing is
  # a guard that mostly runs on the fallback.
  GUARD_KEY=""
  if [ -n "${HOOK_INPUT:-}" ]; then
    GUARD_KEY=$(json_string_field session_id "$HOOK_INPUT")
  fi
  # No session_id (older CLI, manual run): key on the working directory, not
  # $PPID. Both registrations fire in the same repo, so cwd still collapses them
  # — and unlike $PPID it stays distinct across repos on Windows, where bash
  # spawned from a native Windows parent (node, python) reports PPID=1 for every
  # session. That collapsed the key to one constant, so starting a session in
  # repo B within the freshness window below silently ate B's whole banner.
  #
  # Residual limit, accepted: cwd cannot tell one session's second registration
  # from a genuinely new session in the same repo, so a second session started
  # here inside the freshness window is also suppressed. That is strictly
  # narrower than the every-repo collapse it replaces, it is bounded by the
  # window, and it is unreachable whenever the payload carries a session_id.
  #
  # `|| true` is load-bearing: under `set -eo pipefail` a missing cksum would
  # otherwise propagate 127 and kill the hook outright — a worse silent banner
  # loss than the one being fixed, and it would make the raw-path degradation
  # below unreachable. Hashed because a deep worktree path would crowd the
  # filename limit; the raw fallback is tail-trimmed for the same reason.
  if [ -z "$GUARD_KEY" ]; then
    GUARD_KEY=$(printf '%s' "$PWD" | cksum 2>/dev/null | cut -d' ' -f1 || true)
    if [ -z "$GUARD_KEY" ]; then
      GUARD_KEY=$(printf '%s' "$PWD" | tail -c 80 || true)
    fi
    GUARD_KEY="cwd-${GUARD_KEY}"
  fi
  # Key on source as well. One session emits startup and, later, compact/resume/
  # clear. Keying on session_id alone would let the startup sentinel swallow the
  # compaction banner — the one moment re-orientation matters most.
  GUARD_KEY="${GUARD_KEY}-${HOOK_SOURCE}"
  GUARD_FILE="${TMPDIR:-/tmp}/.ccw-session-start-$(printf '%s' "$GUARD_KEY" | tr -c 'A-Za-z0-9_.-' '_')"
  GUARD_MAX_AGE=300  # 5 minutes — a stale sentinel must never wedge the hook
  if [ -f "$GUARD_FILE" ]; then
    GUARD_MTIME=$(stat -c %Y "$GUARD_FILE" 2>/dev/null \
                  || stat -f %m "$GUARD_FILE" 2>/dev/null \
                  || echo 0)
    if [ $(( $(date +%s) - GUARD_MTIME )) -lt "$GUARD_MAX_AGE" ]; then
      exit 0
    fi
  fi
  touch "$GUARD_FILE" 2>/dev/null || true
fi

# ── Active plan ──────────────────────────────────────────────────────────────
# One rule for every reader, owned by `slice.py active`: the open plan file whose
# last commit is newest (specs/per-session-task-files.md § Edge Cases). A refusal
# is printed, never swallowed into "no plan".
# slice.py ships beside this hook, in the template checkout or the plugin install.
SLICE_PY="$(dirname "${BASH_SOURCE[0]}")/../skills/slice/scripts/slice.py"
ACTIVE_PLAN=""
ACTIVE_PLAN_ERROR=""
if [ -d tasks/plans ] && [ -f "$SLICE_PY" ]; then
  PLAN_PY="$(command -v python3 || command -v python || true)"
  if [ -n "$PLAN_PY" ]; then
    # stdout is the path or nothing; on a refusal it carries the message instead.
    if ! ACTIVE_PLAN=$("$PLAN_PY" "$SLICE_PY" active 2>&1); then
      ACTIVE_PLAN_ERROR=$ACTIVE_PLAN
      ACTIVE_PLAN=""
    fi
  fi
fi

if [ "$HOOK_SOURCE" = "compact" ]; then
  echo ""
  echo "$DIVIDER"
  echo "  RESUMING AFTER COMPACTION"
  echo "$DIVIDER"
  echo ""
  echo "Context was just compacted. Re-orient from disk before continuing:"
  if [ -f "tasks/checkpoint.md" ]; then
    echo "  • tasks/checkpoint.md (state flushed by PreCompact hook):"
    head -1 tasks/checkpoint.md | sed 's/^/      /'
  fi
  # The first `[~]`, else the first `[ ]`, row across tasks/todo.md and the
  # active plan file, in that order (specs/per-session-task-files.md).
  TASK_FILES=""
  [ -f "tasks/todo.md" ] && TASK_FILES="tasks/todo.md"
  [ -n "$ACTIVE_PLAN" ] && TASK_FILES="$TASK_FILES $ACTIVE_PLAN"
  if [ -n "$TASK_FILES" ]; then
    # shellcheck disable=SC2086  # two known paths, neither holding a space
    ACTIVE=$(cat $TASK_FILES 2>/dev/null | grep -E '^[[:space:]]*(- )?\[~\]' | head -1 || true)
    # shellcheck disable=SC2086
    [ -z "$ACTIVE" ] && ACTIVE=$(cat $TASK_FILES 2>/dev/null | grep -E '^[[:space:]]*(- )?\[ \]' | head -1 || true)
    echo "  • Active task: ${ACTIVE:-<none pending>}"
  fi
  [ -n "$ACTIVE_PLAN" ] && echo "  • Active plan: $ACTIVE_PLAN"
  echo "  • tasks/solutions/ — grep frontmatter (problem_type, module, tags) for relevant learnings"
  echo ""
  echo "$DIVIDER"
  exit 0
fi

echo ""
echo "$DIVIDER"
echo "  SESSION START — jplugin for agentic development"
echo "$DIVIDER"

# ── Learning Store ───────────────────────────────────────────────────────────
# One line of counts, never document bodies — the store is grep-retrieved on
# demand (see tasks/solutions/README.md). An old-store project gets pointed at
# the migration script instead.
# Old-store detection constructs the retired paths rather than naming them
# literally, so the repo-wide retired-reference sweep stays strict. Checked
# unconditionally: old files alongside tasks/solutions/ mean a HALF-migrated
# repo (e.g. /learn bootstrapped the store before the migration ran), which
# must warn too — orphaned learnings are invisible to the grep-first checklist.
UNMIGRATED=0
for OLD_STORE in memory lessons bugs; do
  [ -f "tasks/${OLD_STORE}.md" ] && UNMIGRATED=1
done
if [ -d "tasks/solutions" ]; then
  # `|| true`: find exits non-zero on traversal errors (unreadable subdir) and
  # pipefail would turn that into a dead banner, same hazard as REVIEW_COUNT.
  DOC_COUNT=$(find tasks/solutions -mindepth 2 -name '*.md' 2>/dev/null | wc -l | tr -d ' ' || true)
  # Category docs only (the store README mentions the flag as documentation),
  # and `|| true` because grep exits 1 on zero matches — under `set -eo
  # pipefail` that would kill the whole banner.
  # Anchored: the flag is a frontmatter field, so it only counts at column 0.
  # Scoping to category dirs excluded the store README but not a *document* that
  # quotes the flag in its prose -- and one does, the bug doc about this very
  # count. Matching the structure instead of the location is what makes it right.
  REVIEW_COUNT=$(grep -rlE '^needs_review: true' tasks/solutions/*/ 2>/dev/null | wc -l | tr -d ' ' || true)
  echo ""
  echo "📚  LEARNING STORE  tasks/solutions — ${DOC_COUNT:-0} documents, ${REVIEW_COUNT:-0} needs_review (grep frontmatter to retrieve)"
  if [ "$UNMIGRATED" = "1" ]; then
    echo "⚠️   Partially migrated — old store files remain in tasks/; run the template repo's scripts/migrate-learning-store.py (dry-run first) to fold them in."
  fi
else
  echo ""
  if [ "$UNMIGRATED" = "1" ]; then
    echo "📚  Unmigrated learning store — run the template repo's scripts/migrate-learning-store.py (dry-run first) to convert to tasks/solutions/."
  else
    echo "📚  No learning store yet — /learn creates tasks/solutions/ on first write."
  fi
fi

# ── Memory Maintenance Check ─────────────────────────────────────────────────
# Count session history entries. Nudge when maintenance is due (every 5 sessions).
# The /memory-maintain skill is also called every session start via the
# AGENTS.md Session Start Checklist — the skill self-gates, so this nudge is a
# belt-and-suspenders signal.
if [ -f "tasks/history.md" ]; then
  SESSION_COUNT=$(grep -Ec '^(### \[[0-9]{4}-[0-9]{2}-[0-9]{2}\]|## [0-9]{4}-[0-9]{2}-[0-9]{2})([[:space:]]|$)' tasks/history.md 2>/dev/null || true)
  if [ "${SESSION_COUNT:-0}" -gt 0 ] && [ $(( SESSION_COUNT % 5 )) -eq 0 ]; then
    echo ""
    echo "🔧  MEMORY MAINTENANCE DUE ($SESSION_COUNT sessions) — /memory-maintain will run at session start."
  fi
fi

# ── Active Tasks ─────────────────────────────────────────────────────────────
TODO_FILE="tasks/todo.md"
if [ -f "$TODO_FILE" ]; then
  # Rows inside a legacy `route-lane` block (the old router's checkbox lane
  # record) are not tasks: they are left out of the counts and the list, and
  # /memory-maintain rewrites the block to numbered lane lines. Only paired
  # markers are skipped — each begin closed by an end before the next begin,
  # no end without an open begin. Equal counts are not enough: a begin with no
  # end, or an end above its begin, would otherwise hide every real task below.
  LANE_BEGIN='<!-- route-lane:begin -->'
  LANE_END='<!-- route-lane:end -->'
  LANE_BLOCKS=$(grep -cF "$LANE_BEGIN" "$TODO_FILE" || true)
  LANE_ENDS=$(grep -cF "$LANE_END" "$TODO_FILE" || true)
  LANE_PAIRED=$(awk -v b="$LANE_BEGIN" -v e="$LANE_END" '
    index($0, b) { if (open) bad = 1; open = 1 }
    index($0, e) { if (!open) bad = 1; open = 0 }
    END { print (bad || open) ? 0 : 1 }' "$TODO_FILE")
  TASK_ROWS=$(awk -v b="$LANE_BEGIN" -v e="$LANE_END" -v paired="$LANE_PAIRED" '
    paired && index($0, b) { lane = 1 }
    !lane && /^[[:space:]]*\[[ ~]\]/ { print }
    paired && index($0, e) { lane = 0 }' "$TODO_FILE")
  PENDING=$(printf '%s\n' "$TASK_ROWS" | grep -c '^\s*\[ \]' || true)
  IN_PROGRESS=$(printf '%s\n' "$TASK_ROWS" | grep -c '^\s*\[~\]' || true)
  echo ""
  echo "📋  ACTIVE TASKS  (tasks/todo.md) — $PENDING pending, $IN_PROGRESS in-progress"
  echo "────────────────────────────────"
  printf '%s\n' "$TASK_ROWS" | grep -E . | head -10 || echo "  None."
  if [ "$LANE_BLOCKS" -gt 0 ] && [ "$LANE_PAIRED" = 1 ]; then
    echo "⚠  legacy route-lane block in tasks/todo.md — not counted as tasks; /memory-maintain rewrites it to numbered lane lines"
  elif [ "$LANE_BLOCKS" -gt 0 ] || [ "$LANE_ENDS" -gt 0 ]; then
    echo "⚠  malformed legacy route-lane block in tasks/todo.md (unpaired markers) — its rows are counted as tasks; /memory-maintain rewrites it to numbered lane lines"
  fi
else
  echo ""
  echo "📋  No tasks/todo.md found."
fi
if [ -n "$ACTIVE_PLAN" ]; then
  echo "📐  ACTIVE PLAN  $ACTIVE_PLAN"
elif [ -n "$ACTIVE_PLAN_ERROR" ]; then
  echo "⚠  active plan unknown: $ACTIVE_PLAN_ERROR"
fi

# ── Wrap-Up Debt ─────────────────────────────────────────────────────────────
# Written by the pre-push wrap-up gate, which warns rather than blocks and has
# no way to file an issue itself: external task creation carries an approval
# floor that a git hook cannot satisfy, and a hook must not do network I/O.
# This is where the debt reaches a human who can authorize filing it.
DEBT_FILE="tasks/wrap-up-debt.md"
if [ -f "$DEBT_FILE" ]; then
  DEBT_COUNT=$(grep -c '^## ' "$DEBT_FILE" 2>/dev/null || true)
  if [ "${DEBT_COUNT:-0}" -gt 0 ]; then
    echo ""
    echo "⚠  WRAP-UP DEBT  ($DEBT_FILE) — $DEBT_COUNT push(es) with no /wrap-up-session"
    echo "────────────────────────────────"
    # Print the id rather than asking for one. `upsert` is idempotent only if two
    # runs mint the same id, and a hand-typed one is exactly how they stop doing
    # that -- silently, and only on the second run. The heading is already stable
    # (`<branch> <first-sha>..<last-sha>`), so slugifying it derives the id.
    grep '^## ' "$DEBT_FILE" | head -5 | while IFS= read -r entry; do
      heading="${entry#\#\# }"
      # Must agree with registry.model.slugify_id: lowercase, collapse every run
      # of non-alphanumerics to one dash, strip *all* leading/trailing dashes,
      # fall back to "task" when nothing survives. Two normalizers that disagree
      # mint two ids for one entry, which is the idempotence this block exists to
      # protect. Reimplemented rather than called because a session-start hook
      # must not depend on the skill's scripts being installed; the agreement is
      # pinned by tests/test-pre-push-gate.sh.
      # `tr -cs` and BRE `*` are POSIX -- `\+` would be a GNU-only extension and
      # would silently leave the slug unchanged on BSD sed.
      slug=$(printf '%s' "$heading" | tr '[:upper:]' '[:lower:]' \
        | tr -cs 'a-z0-9' '-' | sed 's/^-*//; s/-*$//')
      [ -n "$slug" ] || slug=task
      # The heading is repo-controlled text going into a single-quoted argument,
      # and git permits `'` in a branch name.
      heading_q=$(printf '%s' "$heading" | sed "s/'/'\\\\''/g")
      echo "  $heading"
      echo "    /task-registry upsert 'wrap-up-debt.$slug' --title '$heading_q' --apply --approve"
    done
  fi
fi

# ── Git Status ───────────────────────────────────────────────────────────────
if git rev-parse --is-inside-work-tree &>/dev/null; then
  BRANCH=$(git branch --show-current 2>/dev/null || echo "unknown")
  UNCOMMITTED=$(git status --short 2>/dev/null | wc -l | tr -d ' ')
  echo ""
  echo "🌿  GIT  branch: $BRANCH | uncommitted changes: $UNCOMMITTED"

  # Upstream staleness. A clone that is behind shows an incomplete picture of the
  # repo, so every read the agent makes is silently wrong -- a session once
  # re-specified a capability that had already merged, because nothing said the
  # tree was 9 commits stale.
  #
  # Reports only what the LAST FETCH already recorded: no network call, so an
  # offline session pays nothing and no timeout lands in the startup path. The
  # /sync template-drift check below owns the (capped, cached) fetch.
  #
  # Silent when current, per Observability Discipline.
  if UPSTREAM_REF=$(git rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' 2>/dev/null); then
    BEHIND=$(git rev-list --count "HEAD..@{upstream}" 2>/dev/null || echo 0)
    if [ "${BEHIND:-0}" -gt 0 ]; then
      if [ "$BEHIND" -eq 1 ]; then COMMIT_WORD="commit"; else COMMIT_WORD="commits"; fi
      echo ""
      echo "⚠  BEHIND UPSTREAM — $BEHIND $COMMIT_WORD behind $UPSTREAM_REF."
      echo "    Your view of this repo is incomplete. Run 'git pull' before planning,"
      echo "    or you may re-specify work that has already merged."
    fi
  fi
fi

# ── Deployment Signal Nudge ──────────────────────────────────────────────────
# If AGENTS.md has no "## Deployment Targets" section AND any known deployment
# signal file exists at the project root, print a one-line nudge. Non-blocking.
# Suppressed by creating .claude/deploy-nudge-dismissed. A section still in
# .claude/project.md (where it lived before the single instruction file) counts,
# with a one-line notice, until /sync moves it. CLAUDE.md is the @AGENTS.md
# pointer and is never read for the section.
if [ ! -f ".claude/deploy-nudge-dismissed" ]; then
  # Match ONLY a literal "## Deployment Targets" heading line — not headings with
  # extra text like "## Deployment Targets (placeholder — run /setup-deployment)".
  # This lets the template repo document the schema without activating verification.
  TARGETS_REGEX='^## Deployment Targets[[:space:]]*$'

  TARGETS_IN_PROJECT=0
  [ -f "AGENTS.md" ] && grep -qE "$TARGETS_REGEX" AGENTS.md 2>/dev/null && TARGETS_IN_PROJECT=1
  if [ "$TARGETS_IN_PROJECT" = "0" ] && [ -f ".claude/project.md" ] \
     && grep -qE "$TARGETS_REGEX" .claude/project.md 2>/dev/null; then
    TARGETS_IN_PROJECT=1
    echo "ℹ  Deployment Targets found in .claude/project.md — /sync will move them to AGENTS.md."
  fi

  # Nudge: signal files present but the section is absent
  if [ "$TARGETS_IN_PROJECT" = "0" ]; then
    DEPLOY_SIGNAL=""
    for signal in railway.json railway.toml .railway vercel.json .vercel .vercelignore netlify.toml fly.toml render.yaml; do
      if [ -e "$signal" ]; then
        DEPLOY_SIGNAL="$signal"
        break
      fi
    done
    if [ -n "$DEPLOY_SIGNAL" ]; then
      echo ""
      echo "⚠  Deploy signals detected ($DEPLOY_SIGNAL) but no Deployment Targets in AGENTS.md."
      echo "   Run /setup-deployment to enable automatic build verification."
    fi
  fi
fi

# ── Managed Block Check ──────────────────────────────────────────────────────
# The shared rules reach a project only through the managed block /sync writes
# into AGENTS.md; without it every harness runs on the project's own rules and
# nothing else says so. Printed only in a repository that has adopted the
# workflow — .agents/skills/ exists, or .claude/settings.json enables the plugin —
# because the plugin is installed at user scope and this hook runs in every
# repository the user opens (specs/single-instruction-file.md, D18).
# JPLUGIN_ROOT is the install this script belongs to: the plugin's .agents on
# Claude Code, ~/.agents on Codex and Pi, the repository's own .agents here
# (specs/plugin-resolved-payload.md). Harness files are read from it, never
# from the project. A harness that runs a copy of this script from elsewhere
# (Codex, from ~/.codex/hooks) names the install in JPLUGIN_ROOT.
JPLUGIN_ROOT="${JPLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." 2>/dev/null && pwd)}"
# In this plugin's own checkout the working tree is the install being
# developed: a plain session runs this script from the cached release, which
# would otherwise call every edited file a vendored copy and reinstall the
# release's pre-push hook over the working tree's.
if [ -f .agents/git-hooks/pre-push ] \
   && [ "$(json_string_field name "$(cat .claude-plugin/plugin.json 2>/dev/null)")" = "jplugin" ]; then
  JPLUGIN_ROOT="$PWD/.agents"
fi
JPLUGIN_ID="jplugin@jplugin-agentic-development"
BLOCK_BEGIN="<!-- jplugin-agentic-development:begin -->"
BLOCK_END="<!-- jplugin-agentic-development:end -->"
ADOPTING=0
[ -d .agents/skills ] && ADOPTING=1
# plugin_enabled_here — .claude/settings.json enables the plugin in this project.
# The one reading of enabledPlugins; the Plugin Declaration Check below uses it too.
plugin_enabled_here() {
  [ -f ".claude/settings.json" ] \
    && tr -d '[:space:]' < .claude/settings.json | grep -o '"enabledPlugins":{[^}]*}' | grep -q "\"$JPLUGIN_ID\":true"
}
if [ "$ADOPTING" = "0" ] && plugin_enabled_here; then
  ADOPTING=1
fi
if [ "$ADOPTING" = "1" ] && ! grep -qF -- "$BLOCK_BEGIN" AGENTS.md 2>/dev/null; then
  echo ""
  echo "⚠  AGENTS.md has no jplugin-agentic-development managed block — run /sync"
fi
# ── Installed Pre-Push Refresh ───────────────────────────────────────────────
# The pre-push hook reads its scanner from the copy beside it
# (`<hooks>/jplugin/`, specs/plugin-resolved-payload.md D4). A plugin update
# reaches the hook here, with no /sync: when this repository runs the workflow's
# hook and it differs from the install this script belongs to, it is
# reinstalled. A project's own pre-push (no unattended scan) is never touched,
# and a repository with no hook is left to /sync and install.sh. Silent when
# current or refreshed; one line when the copy cannot be written.
SCAN_DIR="$JPLUGIN_ROOT/skills/wrap-up-session/scripts"
if [ "$ADOPTING" = "1" ] && [ -f "$JPLUGIN_ROOT/git-hooks/pre-push" ] \
   && HOOKS_DIR="$(git rev-parse --path-format=absolute --git-path hooks 2>/dev/null)" \
   && grep -qF "unattended_scan" "$HOOKS_DIR/pre-push" 2>/dev/null; then
  if ! cmp -s "$JPLUGIN_ROOT/git-hooks/pre-push" "$HOOKS_DIR/pre-push" \
     || ! cmp -s "$SCAN_DIR/unattended_scan.py" "$HOOKS_DIR/jplugin/unattended_scan.py" \
     || ! cmp -s "$SCAN_DIR/unattended-scan-rules.json" "$HOOKS_DIR/jplugin/unattended-scan-rules.json"; then
    if ! bash "$JPLUGIN_ROOT/git-hooks/pre-push" --install "$HOOKS_DIR" >/dev/null 2>&1; then
      echo ""
      echo "⚠  pre-push hook in $HOOKS_DIR differs from the install and could not be refreshed — run $JPLUGIN_ROOT/git-hooks/pre-push --install \"$HOOKS_DIR\""
    fi
  fi
fi
# Once CLAUDE.md is the pointer nothing imports .claude/project.md any more. A sync
# through the CI mirror writes the pointer without migrating, so the file sits
# there loaded by nothing until a hand-run /sync (Step 6.6) moves it.
if [ -f ".claude/project.md" ] && [ "$(tr -d '\r' < CLAUDE.md 2>/dev/null)" = "@AGENTS.md" ]; then
  echo ""
  echo "⚠  .claude/project.md is loaded by nothing — run /sync to move it into AGENTS.md"
fi

# ── Workflow Template Drift Check ────────────────────────────────────────────
# Notifies if the jplugin-agentic-development template has new commits affecting
# what /sync still writes: .claude/settings.json, the CLAUDE.md pointer and the
# AGENTS.md managed block. Every directory root is RETIRED — its files run from
# the install — so none of them is drift; a vendored copy is the Vendored
# Harness Check's business, below.
# Silent when in sync (observability discipline: loud only on actionable state).
#
# Preconditions:
#   - A git remote named 'workflow' must exist (skipped otherwise)
#   - Not dismissed via .claude/sync-check-dismissed
#
# Behaviour:
#   - Fetches at most once per 24h (cached in .claude/.sync-check-cache)
#   - 5s network timeout — never hangs the session if offline
#   - Reports drift count; user runs /sync to review & apply
#   - AGENTS.md is MANAGED, not checked out: only its block is the template's,
#     so the block's text is compared, never the path — a template commit
#     touching its own rules below the end marker is not drift here (D6)
WORKFLOW_CHECK_CACHE=".claude/.sync-check-cache"
WORKFLOW_CHECK_MAX_AGE=86400  # 24 hours

if [ ! -f ".claude/sync-check-dismissed" ] \
   && git rev-parse --is-inside-work-tree &>/dev/null \
   && git remote get-url workflow &>/dev/null; then

  NEED_FETCH=1
  if [ -f "$WORKFLOW_CHECK_CACHE" ]; then
    CACHE_MTIME=$(stat -c %Y "$WORKFLOW_CHECK_CACHE" 2>/dev/null \
                  || stat -f %m "$WORKFLOW_CHECK_CACHE" 2>/dev/null \
                  || echo 0)
    CACHE_AGE=$(( $(date +%s) - CACHE_MTIME ))
    [ "$CACHE_AGE" -lt "$WORKFLOW_CHECK_MAX_AGE" ] && NEED_FETCH=0
  fi

  DRIFT_COUNT=0
  WORKFLOW_BRANCH=""

  if [ "$NEED_FETCH" = "1" ]; then
    WORKFLOW_BRANCH=$(git ls-remote --symref workflow HEAD 2>/dev/null \
      | awk '/^ref:/ {sub("refs/heads/","",$2); print $2; exit}')
    WORKFLOW_BRANCH=${WORKFLOW_BRANCH:-main}

    if timeout 5 git fetch workflow "$WORKFLOW_BRANCH" &>/dev/null; then
      DRIFT_FILES=$(git diff --name-only "workflow/$WORKFLOW_BRANCH" -- \
        .claude/settings.json CLAUDE.md 2>/dev/null)
      DRIFT_COUNT=$(printf '%s\n' "$DRIFT_FILES" | grep -c . || true)
      managed_block() { tr -d '\r' | awk -v b="$BLOCK_BEGIN" -v e="$BLOCK_END" '$0 == b { p = 1; next } $0 == e { p = 0 } p'; }
      TEMPLATE_BLOCK=$(git show "workflow/$WORKFLOW_BRANCH:AGENTS.md" 2>/dev/null | managed_block || true)
      LOCAL_BLOCK=$(managed_block < AGENTS.md 2>/dev/null || true)
      if [ -n "$TEMPLATE_BLOCK" ] && [ "$TEMPLATE_BLOCK" != "$LOCAL_BLOCK" ]; then
        DRIFT_COUNT=$(( DRIFT_COUNT + 1 ))
      fi
      # A project with a workflow remote and no .claude/ yet ended the banner here.
      mkdir -p "${WORKFLOW_CHECK_CACHE%/*}"
      printf '%s\n%s\n' "$DRIFT_COUNT" "$WORKFLOW_BRANCH" > "$WORKFLOW_CHECK_CACHE"
    fi
  else
    DRIFT_COUNT=$(sed -n '1p' "$WORKFLOW_CHECK_CACHE" 2>/dev/null || echo 0)
    WORKFLOW_BRANCH=$(sed -n '2p' "$WORKFLOW_CHECK_CACHE" 2>/dev/null)
    WORKFLOW_BRANCH=${WORKFLOW_BRANCH:-main}
  fi

  if [ "${DRIFT_COUNT:-0}" -gt 0 ]; then
    echo ""
    echo "🔄  TEMPLATE DRIFT — $DRIFT_COUNT item(s) differ from workflow/$WORKFLOW_BRANCH (CLAUDE.md, .claude/settings.json, or the AGENTS.md managed block)"
    echo "    Run /sync to review and apply updates (or 'touch .claude/sync-check-dismissed' to silence)."
  fi
fi

# ── Vendored Harness Check ───────────────────────────────────────────────────
# Skills, references, hooks and personas run from the install, so a copy an
# earlier /sync checked into the project runs nowhere — and Codex loads a
# vendored skill beside the installed one (specs/plugin-resolved-payload.md
# AC8). Named when a tracked copy differs from the install at the same path;
# a path the install does not ship (the project's own skill) and a
# .claude/sync-keep match are never named. Silent once the copies are gone; in
# the template repository JPLUGIN_ROOT is the checkout's own .agents (above), so
# every file compares equal to itself.
PY_BIN="$(command -v python3 || command -v python || true)"
if [ "$ADOPTING" = "1" ] && [ -n "$PY_BIN" ] && [ -d "$JPLUGIN_ROOT/skills" ]; then
  VENDORED=$("$PY_BIN" - "$JPLUGIN_ROOT" <<'PY' 2>/dev/null
import filecmp, os, subprocess, sys
root = sys.argv[1]
pairs = (("skills", ".agents/skills"), ("references", ".agents/references"),
         ("hooks", ".agents/hooks"), ("git-hooks", ".agents/git-hooks"),
         ("agents", ".agents/agents"), ("../.claude/agents", ".claude/agents"))
listed = subprocess.run(["git", "ls-files", "-z", "--", *(d for _, d in pairs)],
                        stdout=subprocess.PIPE, universal_newlines=True).stdout
for path in filter(None, listed.split("\0")):
    for src, dst in pairs:
        if path.startswith(dst + "/"):
            installed = os.path.join(root, src, path[len(dst) + 1:])
            if os.path.isfile(path) and os.path.isfile(installed) \
                    and not filecmp.cmp(path, installed, shallow=False):
                print(path)
PY
)
  KEEP_SCRIPT="$JPLUGIN_ROOT/skills/sync/scripts/sync-retire.py"
  if [ -n "$VENDORED" ] && [ -f ".claude/sync-keep" ] \
     && CLASSIFIED=$(printf '%s\n' "$VENDORED" | "$PY_BIN" "$KEEP_SCRIPT" --keep-filter 2>/dev/null); then
    VENDORED=$(printf '%s\n' "$CLASSIFIED" | sed -n 's/^sync	//p')
  fi
  VENDORED_COUNT=$(printf '%s\n' "$VENDORED" | grep -c . || true)
  if [ "$VENDORED_COUNT" -gt 0 ]; then
    echo ""
    echo "📦  VENDORED HARNESS FILES — $VENDORED_COUNT file(s) in this project differ from the install at $JPLUGIN_ROOT, which is what runs: $(printf '%s\n' "$VENDORED" | head -n 3 | tr '\n' ' ')"
    echo "    Run /sync to remove the copies; move a change you meant to keep into a project-owned skill or file first."
  fi
fi

# ── Plugin Declaration Check ─────────────────────────────────────────────────
# /sync writes the jplugin plugin declaration into the project's
# .claude/settings.json (enabledPlugins). Claude Code caches the plugin when the
# folder is trusted and records that only in the versioned cache directory;
# install.sh's user-scope install is recorded in installed_plugins.json instead
# (Spike S4, specs/claude-plugin-manifest.md). A user whose trust dialog ran
# before the declaration existed has no jplugin: skills in this project and
# nothing else says so. Silent when either record exists and when nothing is
# declared.
PLUGINS_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins"
INSTALLED_PLUGINS="$PLUGINS_DIR/installed_plugins.json"
PLUGIN_CACHE="$PLUGINS_DIR/cache/jplugin-agentic-development/jplugin"
if plugin_enabled_here \
   && ! grep -qF "\"$JPLUGIN_ID\"" "$INSTALLED_PLUGINS" 2>/dev/null \
   && [ -z "$(ls -A "$PLUGIN_CACHE" 2>/dev/null)" ]; then
  echo ""
  echo "🔌  PLUGIN NOT INSTALLED — .claude/settings.json enables $JPLUGIN_ID, but neither $INSTALLED_PLUGINS nor a version under $PLUGIN_CACHE/ records it"
  echo "    Run '/plugin' and install it for this project, or run 'bash install.sh' from the template checkout."
fi

# Pre-plugin copies under ~/.claude/skills/ shadow the plugin's skills for bare
# /<name> calls in every project, and only install.sh (run from the template
# checkout) offers to delete them. Names are matched against the install's
# skills, so a user's own skills are never named.
LEGACY_SKILLS_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills"
if [ "$ADOPTING" = "1" ] && [ -d "$JPLUGIN_ROOT/skills" ] && [ -d "$LEGACY_SKILLS_DIR" ]; then
  STALE_COPIES=""
  for skill_dir in "$JPLUGIN_ROOT"/skills/*/; do
    skill_name="$(basename "$skill_dir")"
    if [ -d "$LEGACY_SKILLS_DIR/$skill_name" ]; then STALE_COPIES="$STALE_COPIES $skill_name"; fi
  done
  if [ -n "$STALE_COPIES" ]; then
    echo ""
    echo "🪞  STALE SKILL COPIES — $LEGACY_SKILLS_DIR holds pre-plugin copies of:$STALE_COPIES"
    echo "    Bare /<name> runs the copy, not the plugin's skill. Run 'bash install.sh' from the template checkout (it offers to delete them) or remove them by hand."
  fi
fi

# ── Stale Plugin Install Check ───────────────────────────────────────────────
# An installed plugin is a snapshot of the template at one sha, and nothing else
# says when the template has moved on (specs/plugin-staleness-check.md). The
# banner prints the commands and never runs them: `claude plugin update` needs a
# restart and would swap the skills out from under this session (D1).
# A record is stale when its gitCommitSha is behind a template sha this machine
# already knows: the marketplace clone Claude Code installs from, and any remote
# of this repository named like the template, as last fetched -- no network call
# here (D4); the drift check above owns the fetch. The clone alone missed the
# 2026-09-29 incident, because it had not been refreshed either (D4).
# /tidy installed reads the same records for presence and content, not age (D10).
# sed/tr rather than jq, for the reason json_string_field gives (D9). Adopting
# repositories only, like the Managed Block Check (D11). Silent when current.
MARKETPLACE_NAME="${JPLUGIN_ID#*@}"
MARKETPLACE_CLONE="$PLUGINS_DIR/marketplaces/$MARKETPLACE_NAME"

# relevant_records — "<scope> <sha> <version>" for every jplugin record that
# loads in this directory and carries a gitCommitSha: user scope, plus project
# and local records whose projectPath is this directory (D3). Paths compare with
# \ as /, no trailing /, lowercased. One awk pass for every record: the file
# holds one record per project, and a per-field sed costs a spawn each, which is
# seconds of banner on Windows. Nothing when the file is absent or malformed.
relevant_records() {
  tr -d '\r\n' < "$INSTALLED_PLUGINS" 2>/dev/null \
    | sed -n "s/.*\"$JPLUGIN_ID\"[[:space:]]*:[[:space:]]*\\[\\([^]]*\\)].*/\\1/p" \
    | STALE_HERE="$(pwd -W 2>/dev/null || pwd)" awk -v RS='}' '
        function field(name,   s) {
          if (!match($0, "\"" name "\"[ \t]*:[ \t]*\"[^\"]*\"")) return ""
          s = substr($0, RSTART, RLENGTH)
          sub(/^"[^"]*"[ \t]*:[ \t]*"/, "", s); sub(/"$/, "", s)
          return s
        }
        function norm(p) { gsub(/\\+/, "/", p); sub(/\/+$/, "", p); return tolower(p) }
        {
          # Hex only: the sha reaches git argv, where a leading - would be an option.
          sha = field("gitCommitSha"); if (sha !~ /^[0-9a-fA-F]+$/) next
          scope = field("scope"); if (scope == "") scope = "user"
          if (scope != "user" && norm(field("projectPath")) != norm(ENVIRON["STALE_HERE"])) next
          print scope, sha, field("version")
        }' || true
}

version_gt() {  # version_gt <a> <b> -> true when semver a is greater than b
  local IFS=. a b i
  read -r -a a <<< "$1"
  read -r -a b <<< "$2"
  for i in 0 1 2; do
    if [ "${a[i]:-0}" -gt "${b[i]:-0}" ] 2>/dev/null; then return 0; fi
    if [ "${a[i]:-0}" -lt "${b[i]:-0}" ] 2>/dev/null; then return 1; fi
  done
  return 1
}

template_ref() {  # template_ref <remote> -> its template branch ref, as recorded locally
  local branch
  branch=$(git symbolic-ref -q --short "refs/remotes/$1/HEAD" 2>/dev/null || true)
  branch=${branch#"$1"/}
  if [ -z "$branch" ] && [ "$1" = workflow ]; then
    branch=${WORKFLOW_BRANCH:-}  # set by the drift check above
  fi
  for branch in $branch master main; do
    if git rev-parse -q --verify "refs/remotes/$1/$branch^{commit}" >/dev/null 2>&1; then
      printf 'refs/remotes/%s/%s\n' "$1" "$branch"
      return 0
    fi
  done
  return 1
}

template_candidates() {  # lines of "<ref|clone> <sha> <version>"
  local remote ref sha
  for remote in $(git config --get-regexp '^remote\..*\.url$' 2>/dev/null \
      | awk -v name="$MARKETPLACE_NAME" '$2 ~ ("/" name "(\\.git)?$") { sub(/^remote\./, "", $1); sub(/\.url$/, "", $1); print $1 }'); do
    ref=$(template_ref "$remote") || continue
    # MSYS_NO_PATHCONV: Git Bash rewrites a `<ref>:<path>` argument as a path list.
    printf 'ref %s %s\n' "$(git rev-parse "$ref")" \
      "$(json_string_field version "$(MSYS_NO_PATHCONV=1 git show "$ref:.claude-plugin/plugin.json" 2>/dev/null)")"
  done
  if [ -d "$MARKETPLACE_CLONE" ] && sha=$(git -C "$MARKETPLACE_CLONE" rev-parse -q --verify HEAD 2>/dev/null); then
    printf 'clone %s %s\n' "$sha" \
      "$(json_string_field version "$(cat "$MARKETPLACE_CLONE/.claude-plugin/plugin.json" 2>/dev/null)")"
  fi
}

behind_template() {  # behind_template <ref|clone> <template-sha> <record-sha>
  [ "$2" != "$3" ] || return 1
  # The clone is shallow, so ancestry is not asked there: Claude Code installs
  # from it and it only moves forward, so a different sha means behind.
  [ "$1" = clone ] && return 0
  git cat-file -e "$3^{commit}" 2>/dev/null && git merge-base --is-ancestor "$3" "$2" 2>/dev/null
}

newest_behind() {  # newest_behind <record-sha> -> "<sha> <version>" of the highest-version template it is behind
  local kind sha version best_sha="" best_version=""
  while read -r kind sha version; do
    [ -n "$sha" ] && behind_template "$kind" "$sha" "$1" || continue
    if [ -z "$best_sha" ] || version_gt "$version" "$best_version"; then
      best_sha=$sha best_version=$version
    fi
  done <<< "$STALE_CANDIDATES"
  if [ -n "$best_sha" ]; then printf '%s %s\n' "$best_sha" "$best_version"; fi
}

note_stale_record() {  # note_stale_record <scope> <sha> <version> -> appends to the STALE_* lines
  local flag="" template line
  template=$(newest_behind "$2")
  [ -n "$template" ] || return 0
  if [ "$1" != user ]; then flag=" --scope $1"; fi
  STALE_HEADLINES="${STALE_HEADLINES}⬆  PLUGIN UPDATE AVAILABLE — $JPLUGIN_ID $1 install is at $3 (${2:0:7}); the template is at ${template#* } (${template:0:7})"$'\n'
  # An unreadable template version cannot prove the bump is missing: print the ordinary update.
  if [ -z "${template#* }" ] || version_gt "${template#* }" "$3"; then
    line="    claude plugin update $JPLUGIN_ID$flag"
    case "$STALE_COMMANDS" in *"$line"$'\n'*) ;; *) STALE_COMMANDS="$STALE_COMMANDS$line"$'\n' ;; esac
  else
    STALE_NOT_BUMPED="${template#* }"
    # Never a project-scope uninstall: it deletes the project's enabledPlugins entry (D8).
    if [ -z "$flag" ]; then STALE_USER_REINSTALL=1; fi
  fi
}

if [ "$ADOPTING" = "1" ] && [ -f "$INSTALLED_PLUGINS" ]; then
  STALE_RECORDS=$(relevant_records)
  STALE_HEADLINES="" STALE_COMMANDS="" STALE_NOT_BUMPED="" STALE_USER_REINSTALL=0
  if [ -n "$STALE_RECORDS" ]; then
    STALE_CANDIDATES=$(template_candidates)
    while read -r stale_scope stale_sha stale_version; do
      note_stale_record "$stale_scope" "$stale_sha" "$stale_version"
    done <<< "$STALE_RECORDS"
  fi
  if [ -n "$STALE_HEADLINES" ]; then
    echo ""
    printf '%s' "$STALE_HEADLINES"
    echo "    claude plugin marketplace update $MARKETPLACE_NAME"
    printf '%s' "$STALE_COMMANDS"
    if [ -n "$STALE_NOT_BUMPED" ]; then
      echo "    plugin.json version $STALE_NOT_BUMPED was not bumped — 'claude plugin update' is a no-op (README § Releasing skills)."
      if [ "$STALE_USER_REINSTALL" = 1 ]; then
        echo "    User scope: claude plugin uninstall $JPLUGIN_ID && claude plugin install $JPLUGIN_ID"
      fi
    fi
    echo "    Restart Claude Code afterwards — the banner never runs these (an update swaps skills mid-session)."
  fi
fi

# ── Code Graph Check ─────────────────────────────────────────────────────────
# Probe the optional CLI only under a deadline. The graph is current only when
# it parses and predates neither HEAD nor modified tracked code.
if command -v graphify >/dev/null 2>&1 && git rev-parse --is-inside-work-tree &>/dev/null; then
  GRAPH_FILE="graphify-out/graph.json"
  CODE_EXTENSIONS='\.(py|js|jsx|ts|tsx|go|rs|java|kt|c|h|cc|cpp|hpp|cs|rb|php|swift|scala)$'
  GRAPH_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." 2>/dev/null && pwd || true)"
  GRAPH_PIN="$(cat "$GRAPH_ROOT/.agents/graphify.pin" 2>/dev/null || true)"
  # Installed copies carry the pin beside this hook, outside the template tree.
  if [ -z "$GRAPH_PIN" ]; then
    GRAPH_PIN="$(cat "$(dirname "${BASH_SOURCE[0]}")/graphify.pin" 2>/dev/null || true)"
  fi
  GRAPH_BROKEN=0
  [ -n "$GRAPH_PIN" ] || GRAPH_BROKEN=1
  if ! timeout 5 graphify --help >/dev/null 2>&1; then
    GRAPH_BROKEN=1
  else
    GRAPH_VERSION="$(timeout 5 graphify --version 2>/dev/null | tr -d '\r\n' || true)"
    GRAPH_VERSION="${GRAPH_VERSION##* }"
    if [ -n "$GRAPH_PIN" ] && [ "${GRAPH_VERSION:-unknown}" != "$GRAPH_PIN" ]; then
      echo "code graph: version drift ${GRAPH_VERSION:-unknown} != $GRAPH_PIN"
      echo "    pipx install --force graphifyy==$GRAPH_PIN"
    fi
  fi
  if [ -f "$GRAPH_FILE" ]; then
    GRAPH_PYTHON="$(command -v python3 || command -v python || true)"
    GRAPH_STATE="broken"
    if [ "$GRAPH_BROKEN" = 0 ] && [ -n "$GRAPH_PYTHON" ]; then
      GRAPH_STATE="$(timeout 5 "$GRAPH_PYTHON" - "$GRAPH_FILE" "$CODE_EXTENSIONS" <<'PYGRAPH'
import json
import os
from pathlib import Path
import re
import subprocess
import sys

code_extensions = re.compile(sys.argv[2], re.IGNORECASE)
try:
    graph = Path(sys.argv[1])
    with graph.open(encoding='utf-8') as source:
        json.load(source)
    graph_time = graph.stat().st_mtime_ns
    head_time = int(subprocess.check_output(['git', 'log', '-1', '--format=%ct'], stderr=subprocess.DEVNULL))
    stale = graph_time < head_time * 1000000000
    changed = subprocess.check_output(['git', 'diff', '--name-only', '-z', 'HEAD'], stderr=subprocess.DEVNULL)
    for name in os.fsdecode(changed).split('\0'):
        path = Path(name)
        if name and code_extensions.search(name):
            if not path.exists() or path.stat().st_mtime_ns > graph_time:
                stale = True
    if stale:
        print('stale')
except (OSError, ValueError, subprocess.SubprocessError):
    print('broken')
PYGRAPH
      )" || GRAPH_STATE="broken"
    fi
    case "$GRAPH_STATE" in
      stale) echo "code graph: stale" ;;
      broken) GRAPH_BROKEN=1 ;;
    esac
  else
    CODE_FILES=$(git ls-files 2>/dev/null | grep -ciE "$CODE_EXTENSIONS" || true)
    if [ "${CODE_FILES:-0}" -gt 0 ]; then
      echo "⚠  graphify installed but no graph — run graphify"
    fi
  fi
  if [ "$GRAPH_BROKEN" = 1 ]; then
    echo "code graph: broken"
  fi
fi
exit 0
