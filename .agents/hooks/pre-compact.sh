#!/bin/bash
# Claude Code PreCompact hook — flush live working state to tasks/checkpoint.md
# before context is compacted (auto at ~75% utilisation, or manual /compact), so
# nothing critical is lost to a lossy summary. On the next turn the SessionStart
# hook (source=compact) re-orients the agent from this file.
#
# Observability discipline: silent on success, never blocks or delays compaction
# (always exits 0). The same flush is reused by /build task-boundary checkpoints
# (P2) and /refresh (P3).
#
# Kill switch: SKIP_PRE_COMPACT=1

set -uo pipefail
[ "${SKIP_PRE_COMPACT:-0}" = "1" ] && exit 0

# Claude Code passes hook input as JSON on stdin. Extract the compaction trigger
# (auto|manual) when jq is available; fall back to "unknown" otherwise.
INPUT=$(cat 2>/dev/null || true)
TRIGGER="unknown"
if command -v jq >/dev/null 2>&1; then
  TRIGGER=$(printf '%s' "$INPUT" | jq -r '.trigger // "unknown"' 2>/dev/null || echo unknown)
fi

# write_checkpoint <trigger> — snapshot git + todo state to tasks/checkpoint.md.
# All failures are swallowed: this must never break compaction.
write_checkpoint() {
  local trigger="$1"
  mkdir -p tasks 2>/dev/null || return 0

  local timestamp branch status spec
  timestamp=$(date -u +%FT%TZ 2>/dev/null || echo "unknown")
  branch=$(git branch --show-current 2>/dev/null || echo "unknown")
  status=$(git status --short 2>/dev/null || echo "")
  local plan="" plan_error="" py SLICE_PY
  # slice.py ships beside this hook, in the template checkout or the plugin install.
  SLICE_PY="$(dirname "${BASH_SOURCE[0]}")/../skills/slice/scripts/slice.py"
  # The active plan is `slice.py active`'s one rule (specs/per-session-task-files.md).
  py=$(command -v python3 || command -v python || true)
  if [ -n "$py" ] && [ -d tasks/plans ] && [ -f "$SLICE_PY" ]; then
    # A refusal is written into the checkpoint, never swallowed into no plan.
    if ! plan=$("$py" "$SLICE_PY" active 2>&1); then
      plan_error=$(printf '%s' "$plan" | head -1)
      plan=""
    fi
  fi
  # Where the task index lives, offline (specs/tracker-owned-index.md D6).
  local registry_py index_list="" tracker=0
  registry_py="$(dirname "${BASH_SOURCE[0]}")/../skills/task-registry/scripts/task-registry.py"
  if [ -n "$py" ] && [ -f "$registry_py" ]; then
    index_list=$("$py" "$registry_py" list --offline --repo . 2>/dev/null || true)
    case "$index_list" in "index: tracker"*) tracker=1 ;; esac
  fi
  spec=""
  [ -n "$plan" ] && spec=$(grep -oE '^> *Spec: *specs/[A-Za-z0-9._/-]+\.md' "$plan" 2>/dev/null | head -1 | grep -oE 'specs/.*' || true)

  {
    echo "# Checkpoint — $timestamp"
    echo ""
    echo "> Auto-written by PreCompact hook (trigger: $trigger). Re-read on resume."
    echo ""
    echo "## Git"
    echo "- Branch: $branch"
    echo ""
    echo '```'
    if [ -n "$status" ]; then echo "$status"; else echo "(working tree clean)"; fi
    echo '```'
    echo ""
    if [ "$tracker" = 1 ]; then
      echo "## Open Work (GitHub issues — task-registry list)"
      printf '%s\n' "$index_list" | sed -n '/^pending:$/,$p' | head -31
      printf '%s\n' "$index_list" | grep -qE '^pending:$' || printf '%s\n' "$index_list" | tail -1
    else
      echo "## In-Progress & Pending Tasks (tasks/todo.md)"
      if [ -f tasks/todo.md ]; then
        grep -E '^[[:space:]]*(- )?\[([ ~])\]' tasks/todo.md 2>/dev/null | head -30 || echo "(none)"
      else
        echo "(no tasks/todo.md)"
      fi
    fi
    echo ""
    echo "## Active Plan"
    if [ -n "$plan" ]; then
      echo "- $plan"
      grep -E '^[[:space:]]*(- )?\[([ ~])\]' "$plan" 2>/dev/null | head -30 || true
    elif [ -n "$plan_error" ]; then
      echo "(unknown: $plan_error)"
    else
      echo "(none)"
    fi
    echo ""
    echo "## Active Spec"
    if [ -n "$spec" ]; then echo "- $spec"; else echo "(none discovered)"; fi
    echo ""
    echo "## How to Resume"
    if [ "$tracker" = 1 ]; then
      echo "1. Read this file and the active plan file"
      echo "2. Grep \`tasks/solutions/\` frontmatter (problem_type, module, tags) for relevant learnings"
      echo "3. Continue from the active plan's first open slice, then \`task-registry list\`"
    else
      echo "1. Read this file, \`tasks/todo.md\` and the active plan file"
      echo "2. Grep \`tasks/solutions/\` frontmatter (problem_type, module, tags) for relevant learnings"
      echo "3. Continue from the first \`[~]\` (or \`[ ]\`) item in \`tasks/todo.md\`, then in the active plan"
    fi
  } > tasks/checkpoint.md 2>/dev/null || return 0
}

write_checkpoint "$TRIGGER"
exit 0
