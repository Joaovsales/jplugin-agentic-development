#!/usr/bin/env bash
# prune-superseded.sh — remove installed copies of files the template stopped
# shipping, so a move or a deletion reaches every installed machine (#475).
#
# Usage: prune-superseded.sh [--list] <repo> <installed-root> <source-prefix> [--keep <path>]...
#   <source-prefix> is the repository directory that <installed-root> mirrors,
#   e.g. `.agents` for ~/.agents or `.agents/skills` for ~/.agents/skills.
#   --keep <path>  never remove anything under <path> (a repository path, such
#                  as `.agents/agents`): its files are handled elsewhere.
#   --list         print the plan and remove nothing (an installer's preview).
#
# The installers copy with `cp -r`, which adds and overwrites but never deletes.
# A plain `--delete` mirror would need an exclusion list for every user file
# under the same root. This needs none: a file is removed only when the
# template once shipped it at that path, ships nothing there now, and the
# installed copy is byte-identical to one of the versions it shipped. The
# installer wrote that file and nobody has changed it since. Everything else is
# kept: the user's own files never match, and an edited copy of a superseded
# file is named instead. The whole plan is printed before anything is removed.
#
# A checkout without full history (not git, or shallow) cannot tell which
# files it once shipped, so it removes nothing and says so.
set -euo pipefail

usage() { echo "usage: prune-superseded.sh [--list] <repo> <installed-root> <source-prefix> [--keep <path>]..." >&2; exit 2; }
list_only=0
[ "${1:-}" = --list ] && { list_only=1; shift; }
[ $# -ge 3 ] || usage
repo=$1 dest=${2%/} prefix=${3%/}; shift 3
keep=()
while [ $# -gt 0 ]; do
  [ "$1" = --keep ] && [ $# -ge 2 ] || usage
  keep+=("${2%/}"); shift 2
done
[ -d "$dest" ] || exit 0
. "$(dirname "${BASH_SOURCE[0]}")/template-history.sh"
if gap="$(template_history_missing "$repo")"; then
  echo "  NOTE: $repo has no full git history ($gap) — files under $dest that the template no longer ships were not checked"
  exit 0
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
template_shipped_versions "$repo" "$prefix" > "$work/shipped"

: > "$work/remove"; : > "$work/edited"
while IFS= read -r path; do
  [ -n "$path" ] || continue
  [ -e "$repo/$path" ] && continue                       # shipped again, at the same path
  for k in ${keep[@]+"${keep[@]}"}; do case "$path" in "$k"/*) continue 2 ;; esac; done
  installed="$dest/${path#"$prefix"/}"
  [ -f "$installed" ] && [ ! -L "$installed" ] || continue
  if grep -qxF "$(template_blob "$repo" "$installed" "$path") $path" "$work/shipped"; then
    printf '%s\n' "$installed" >> "$work/remove"
  else
    printf '%s\n' "$installed" >> "$work/edited"
  fi
done < <(template_deleted_paths "$repo" "$prefix")

if [ -s "$work/remove" ] && [ "$list_only" = 1 ]; then
  echo "  would remove $(wc -l < "$work/remove" | tr -d ' ') file(s) under $dest that the template no longer ships:"
  sed 's/^/    - /' "$work/remove"
elif [ -s "$work/remove" ]; then
  echo "  removing $(wc -l < "$work/remove" | tr -d ' ') file(s) under $dest that the template no longer ships:"
  sed 's/^/    - /' "$work/remove"
  while IFS= read -r installed; do
    rm -f -- "$installed"
    dir="$(dirname "$installed")"
    while [ "$dir" != "$dest" ] && rmdir -- "$dir" 2>/dev/null; do dir="$(dirname "$dir")"; done
  done < "$work/remove"
fi
if [ -s "$work/edited" ]; then
  echo "  NOTE: kept $(wc -l < "$work/edited" | tr -d ' ') file(s) the template no longer ships, because they were changed after install:"
  sed 's/^/    - /' "$work/edited"
fi
