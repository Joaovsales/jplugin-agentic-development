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
if ! git -C "$repo" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
   || [ "$(git -C "$repo" rev-parse --is-shallow-repository)" = true ]; then
  echo "  NOTE: $repo has no full git history — files under $dest that the template no longer ships were not checked"
  exit 0
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
gitq() { git -C "$repo" -c core.quotePath=false "$@"; }

# Every "<blob> <path>" the template ever held under the prefix; -m includes
# versions that exist only in a merge commit.
gitq log -m --format= --raw --no-abbrev --no-renames -- "$prefix" \
  | awk -F'\t' '{ split($1, m, " "); print m[3] " " $2; print m[4] " " $2 }' \
  | sort -u > "$work/shipped"

: > "$work/remove"; : > "$work/edited"
while IFS= read -r path; do
  [ -n "$path" ] || continue
  [ -e "$repo/$path" ] && continue                       # shipped again, at the same path
  for k in ${keep[@]+"${keep[@]}"}; do case "$path" in "$k"/*) continue 2 ;; esac; done
  installed="$dest/${path#"$prefix"/}"
  [ -f "$installed" ] && [ ! -L "$installed" ] || continue
  # --path hashes it as the checkout would store it, so a CRLF checkout still matches.
  if grep -qxF "$(git -C "$repo" hash-object --path="$path" -- "$installed") $path" "$work/shipped"; then
    printf '%s\n' "$installed" >> "$work/remove"
  else
    printf '%s\n' "$installed" >> "$work/edited"
  fi
done < <(gitq log --full-history --no-renames --diff-filter=D --name-only --format= -- "$prefix" | sort -u)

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
