# template-history.sh — what the template shipped, read from its git history.
# Sourced by install.sh and scripts/prune-superseded.sh, so the two installers'
# questions about superseded files share one answer (#553).
#
#   template_history_missing REPO        prints why REPO cannot answer ("not a git
#                                         checkout" or "shallow clone") and succeeds;
#                                         fails silently when the history is full.
#   template_deleted_paths REPO SPEC...  every path matching SPEC that history deleted.
#   template_shipped_versions REPO SPEC... every "<blob> <path>" the template ever
#                                         held at a path matching SPEC.
#   template_blob REPO FILE PATH         FILE's blob id as if checked out at PATH.
#   template_shipped_copy REPO FILE PATH whether FILE is byte-identical to a
#                                         version the template shipped at PATH.
#
# Ask template_history_missing first: the others assume full history.

template_history_missing() {
  if ! git -C "$1" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "not a git checkout"
  elif [ "$(git -C "$1" rev-parse --is-shallow-repository 2>/dev/null)" = true ]; then
    echo "shallow clone"
  else
    return 1
  fi
}

template_deleted_paths() {
  local repo="$1"; shift
  git -C "$repo" -c core.quotePath=false log --full-history --no-renames \
    --diff-filter=D --name-only --format= -- "$@" | sort -u
}

# -m reads merge commits too, so a version that only a merge carried counts.
template_shipped_versions() {
  local repo="$1"; shift
  git -C "$repo" -c core.quotePath=false log -m --format= --raw --no-abbrev --no-renames -- "$@" \
    | awk -F'\t' '{ split($1, m, " "); print m[3] " " $2; print m[4] " " $2 }' \
    | sort -u
}

# --path applies PATH's attributes (eol, filters), so a copy from a CRLF
# checkout hashes to the blob the repository stores.
template_blob() {
  git -C "$1" hash-object --path="$3" -- "$2"
}

template_shipped_copy() {
  local blob
  blob="$(template_blob "$1" "$2" "$3" 2>/dev/null)" && [ -n "$blob" ] || return 1
  # No -q: grep reads to the end, so pipefail never sees a SIGPIPE'd producer.
  template_shipped_versions "$1" "$3" | grep -xF "$blob $3" >/dev/null
}
