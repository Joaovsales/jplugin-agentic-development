#!/usr/bin/env bash
# Run a full-suite command at most once per working tree.
#
# A build session used to pay for the full suite five times on one tree
# (specs/fewer-full-suite-runs.md). This wraps any command: when a green run of
# the same command on the same working tree is on record, it says so and exits
# 0 without running anything; otherwise it runs the command, passes its output
# and exit status through, and records the run only when it was green.
#
# Usage:
#   .agents/skills/build/scripts/cached-suite.sh -- <command> [args...]
#
# The key is the working tree — tracked and untracked files, not ignored ones —
# hashed through a temporary index, plus the command and the environment it ran
# in: `uname -s`, the `${TEST_PYTHON:-python3} --version` line (`none` when the
# interpreter is missing), whether `gh` is on PATH and TEST_IN_DOCKER. A green record from
# another platform or toolchain is not evidence for this one, so it is not
# reused. Records and the lock live under
# `$(git rev-parse --git-common-dir)/cached-suite/`, shared by every worktree
# of the repository and never committed.
#
# One wrapped command runs at a time per clone. A second one waits for the
# lock, up to CACHED_SUITE_MAX_WAIT_SECONDS (default 3 h), then exits 3 naming
# the holder. A lock whose holder is no longer running is taken over.
# Exit 3 means nothing ran; exit 2 means setup failed. Otherwise the wrapped
# command's own exit status passes through.
set -uo pipefail

die() { printf 'cached-suite: %s\n' "$1" >&2; exit 2; }

[ "${1:-}" = "--" ] || die "usage: cached-suite.sh -- <command> [args...]"
shift
[ $# -ge 1 ] || die "usage: cached-suite.sh -- <command> [args...]"

if ! git rev-parse --git-dir >/dev/null 2>&1; then
  printf 'cached-suite: not a git repository, running uncached\n' >&2
  "$@"
  exit $?
fi

STORE="$(git rev-parse --path-format=absolute --git-common-dir)/cached-suite"
MAX_WAIT=${CACHED_SUITE_MAX_WAIT_SECONDS-10800}
[[ "$MAX_WAIT" =~ ^(0|[1-9][0-9]{0,8})$ ]] || die "CACHED_SUITE_MAX_WAIT_SECONDS must be a nonnegative integer"
mkdir -p "$STORE" || die "cannot create $STORE"
SCRATCH="$(mktemp -d "$STORE/tmp.XXXXXX")" || die "mktemp failed under $STORE"
LOCK="$STORE/lock"
MINE=""

utc_now() { date -u +%Y-%m-%dT%H:%M:%SZ; }

release_lock() {
  local record
  # Only this run's own record is removed: a lock taken over meanwhile stays.
  if [ -n "$MINE" ] && IFS= read -r record 2>/dev/null < "$LOCK/owner" && [ "$record" = "$MINE" ]; then
    rm -f "$LOCK/owner"
    rmdir "$LOCK" 2>/dev/null || true
  fi
  MINE=""
}
cleanup() {
  rm -rf "$SCRATCH"
  release_lock
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# take_lock: 0 when this run holds the lock. Otherwise 1, with the holder's
# record in $holder. Ownership is the exclusive (noclobber) write of
# $LOCK/owner, not mkdir alone: some mkdir builds report success to two
# contenders racing on one directory (#415).
take_lock() {
  local stale="$STORE/stale.$$" record="" attempt mine
  # A failed mkdir with no lock on disk is a release in between: try once more.
  for attempt in 1 2; do
    if mkdir "$LOCK" 2>"$SCRATCH/mkdir.err"; then
      mine="$$ $(utc_now)"
      if ( set -C; printf '%s\n' "$mine" > "$LOCK/owner" ) 2>"$SCRATCH/owner.err"; then
        MINE=$mine
        return 0
      fi
      # Another contender's record is already there: the lock is theirs.
      [ -e "$LOCK/owner" ] || die "cannot write $LOCK/owner: $(cat "$SCRATCH/owner.err")"
      break
    fi
    [ -e "$LOCK" ] && break
  done
  if [ ! -e "$LOCK" ]; then
    printf 'cached-suite: a suite is already running (the lock was gone before it could be inspected) — nothing was started\n' >&2
    printf 'cached-suite: mkdir said: %s\n' "$(cat "$SCRATCH/mkdir.err")" >&2
    exit 3
  fi
  holder=""
  IFS= read -r holder 2>/dev/null < "$LOCK/owner" || return 1  # still being written
  local pid=${holder%% *}
  [[ "$pid" =~ ^[1-9][0-9]*$ ]] || return 1
  kill -0 "$pid" 2>/dev/null && return 1
  # The holder died without releasing. Move the lock aside, and delete it only
  # if it is still the dead holder's; a contender's fresh lock goes back.
  mv "$LOCK" "$stale" 2>/dev/null || return 1
  IFS= read -r record 2>/dev/null < "$stale/owner" || true
  if [ "$record" = "$holder" ]; then
    printf 'cached-suite: took over the lock of pid %s, which is no longer running\n' "$pid" >&2
    rm -rf "$stale"
  else
    # Put it back only where no newer lock stands, or mv would nest inside it.
    if [ -e "$LOCK" ] || ! mv "$stale" "$LOCK" 2>/dev/null; then rm -rf "$stale"; fi
  fi
  return 1
}

wait_for_lock() {
  local holder="" delay=1 waiting=0 remaining deadline=$((SECONDS + MAX_WAIT))
  while ! take_lock; do
    if (( SECONDS >= deadline )); then
      printf 'cached-suite: a suite is already running (%s) — nothing was started\n' "${holder:-owner record not written yet}" >&2
      printf 'cached-suite: wait for it to finish and run again; the lock is %q\n' "$LOCK" >&2
      exit 3
    fi
    if (( waiting == 0 )); then
      printf 'cached-suite: waiting for the running suite (%s)\n' "${holder:-starting}" >&2
      waiting=1
    fi
    remaining=$((deadline - SECONDS))
    (( delay <= remaining )) || delay=$remaining
    sleep "$delay"
    if (( delay < 4 )); then delay=$((delay * 2)); fi
  done
}

# working_tree_hash: the tree object `git add -A` would commit right now,
# written through a copy of the index so the real one is never touched.
working_tree_hash() {
  index="$(git rev-parse --path-format=absolute --git-path index)"
  # -p keeps the index's mtime, so git's racy-entry check still re-hashes
  # files modified in the same second the index was written.
  [ -f "$index" ] && cp -p "$index" "$SCRATCH/index"
  top="$(git rev-parse --show-toplevel)"
  # safecrlf off: a mixed-line-ending file must not make the tree unhashable.
  GIT_INDEX_FILE="$SCRATCH/index" git -c core.safecrlf=false -C "$top" add -A 2>"$SCRATCH/add.err" \
    || { cat "$SCRATCH/add.err" >&2; return 1; }
  GIT_INDEX_FILE="$SCRATCH/index" git -C "$top" write-tree
}

# environment_key: the facts about this machine a green run depends on.
environment_key() {
  uname -s
  "${TEST_PYTHON:-python3}" --version 2>/dev/null || printf 'none\n'
  if command -v gh >/dev/null 2>&1; then printf 'gh present\n'; else printf 'gh absent\n'; fi
  # tests/run.sh may hand the run to a Linux container; that is another platform.
  printf 'docker %s\n' "${TEST_IN_DOCKER-}"
}
COMMAND_HASH="$( { environment_key; printf '%s\0' "$@"; } | git hash-object --stdin)"
wait_for_lock
TREE="$(working_tree_hash)" || die "could not hash the working tree"
RECORD="$STORE/$TREE-$COMMAND_HASH"

if [ -f "$RECORD" ]; then
  IFS= read -r recorded_at < "$RECORD"
  printf 'cached-suite: reused green run of %s on tree %s from %s\n' "$*" "$TREE" "$recorded_at"
  exit 0
fi

printf 'cached-suite: running %s\n' "$*" >&2
"$@"
status=$?
if [ "$status" -eq 0 ]; then
  # A tree edited during the run was not the tree that was tested.
  if [ "$(working_tree_hash)" = "$TREE" ]; then
    printf '%s UTC\n' "$(date -u '+%Y-%m-%d %H:%M:%S')" > "$SCRATCH/record" && mv "$SCRATCH/record" "$RECORD"
  else
    printf 'cached-suite: the working tree changed during the run, not recorded\n' >&2
  fi
fi
exit "$status"
