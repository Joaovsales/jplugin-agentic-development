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
# interpreter is missing) and whether `gh` is on PATH. A green record from
# another platform or toolchain is not evidence for this one, so it is not
# reused. Records and the lock live
# under `$(git rev-parse --git-common-dir)/cached-suite/`, shared by every
# worktree of the repository and never committed.
#
# Every worktree shares the numbered claims in the cache directory. Slot 1
# keeps the legacy 'lock' path; Linux can admit extra slots with enough
# available memory for this command's measured peak plus what every running
# slot may still grow into: its own recorded peak minus its current RSS (#533).
# A running slot with no recorded peak admits no extra slot. Every completed
# run records its peak, green or not, so a heavier suite is budgeted after one
# run. Exclusive owner creation, rather than mkdir, decides who owns a slot (#415).
#
# A live claim queues until a slot opens or the wait expires; the refusal then
# prints no removal command, and names the clone-wide paused-and-idle recovery
# only for a pid that was reassigned to something else. Dead, unreadable and
# unsafe claims require that same manual recovery (see
# specs/fewer-full-suite-runs.md). The wrapper never clears another owner.
# Exit 3 with the refusal line means nothing ran; exit 2 means setup failed.
# Otherwise the wrapped command's own exit status passes through.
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
SLOTS=${CACHED_SUITE_SLOTS-2}
MAX_WAIT=${CACHED_SUITE_MAX_WAIT_SECONDS-10800}
MARGIN=${CACHED_SUITE_MARGIN_KIB-2097152}
[[ "$SLOTS" =~ ^[1-9][0-9]{0,8}$ ]] || die "CACHED_SUITE_SLOTS must be a positive integer"
[[ "$MAX_WAIT" =~ ^(0|[1-9][0-9]{0,8})$ ]] || die "CACHED_SUITE_MAX_WAIT_SECONDS must be a nonnegative integer"
[[ "$MARGIN" =~ ^(0|[1-9][0-9]{0,11})$ ]] || die "CACHED_SUITE_MARGIN_KIB must be a nonnegative integer"
PLATFORM="$(uname -s)"
[ "$PLATFORM" = Linux ] || SLOTS=1
MEMINFO=${CACHED_SUITE_MEMINFO:-/proc/meminfo}
mkdir -p "$STORE" || die "cannot create $STORE"
SCRATCH="$(mktemp -d "$STORE/tmp.XXXXXX")" || die "mktemp failed under $STORE"
LOCK=""
SAMPLER=""
stop_sampler() {
  if [ -n "$SAMPLER" ]; then
    kill "$SAMPLER" 2>/dev/null || true
    wait "$SAMPLER" 2>/dev/null || true
    SAMPLER=""
  fi
}
release_slot() {
  local record
  # The successor's published owner survives rmdir during a handoff.
  if [ -n "$LOCK" ] && [ ! -L "$LOCK" ] && [ -f "$LOCK/owner" ] && [ ! -L "$LOCK/owner" ] \
     && IFS= read -r record 2>/dev/null < "$LOCK/owner" && [ "$record" = "$LOCK_OWNER" ]; then
    rm -f "$LOCK/owner"
    rmdir "$LOCK" 2>/dev/null || true
  fi
  LOCK=""
}

cleanup() {
  stop_sampler
  rm -rf "$SCRATCH"
  release_slot
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

utc_now() { date -u +%Y-%m-%dT%H:%M:%SZ; }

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

# A symlink or special file is never opened, including an owner FIFO.
claim_problem() {
  local claim=$1
  if [ -L "$claim" ]; then
    printf 'it is a symlink, which this script never follows'
  elif [ -e "$claim" ] && [ ! -d "$claim" ]; then
    printf 'it is not a directory this script created'
  elif [ -L "$claim/owner" ] || { [ -e "$claim/owner" ] && [ ! -f "$claim/owner" ]; }; then
    printf 'its owner record is not a regular file'
  fi
}

unsafe_claim() {
  local claim=$1 problem=$2
  {
    printf 'cached-suite: a suite is already running or a claim is in the way — nothing was started\n'
    printf 'cached-suite: %s\n' "$problem"
    printf 'cached-suite: the claim is %q\n' "$claim"
    printf 'cached-suite: to recover, pause new suite starts in EVERY worktree that shares this clone,\n'
    printf 'cached-suite: confirm that every suite process AND every wrapper invocation has stopped,\n'
    printf 'cached-suite: and keep the starts paused until the claim is gone — another run could take the\n'
    printf 'cached-suite: claim in between. Then remove that one directory yourself, and only then:\n'
    printf '  rm -rf %q\n' "$claim"
  } >&2
  exit 3
}

# A normal release can replace an owner between reading its record and probing
# its PID. Diagnose a dead owner only while that same record is still present.
slot_is_free() {
  local claim=$1 problem record current
  while :; do
    problem="$(claim_problem "$claim")"
    [ -z "$problem" ] || unsafe_claim "$claim" "$problem"
    [ -f "$claim/owner" ] || return 0
    # The exclusive open precedes its write. Allow a just-created zero-byte
    # record one brief chance to finish publishing.
    [ -s "$claim/owner" ] || { sleep 0.05; problem="$(claim_problem "$claim")"; }
    [ -z "$problem" ] || unsafe_claim "$claim" "$problem"
    if ! IFS= read -r record 2>/dev/null < "$claim/owner"; then
      [ -f "$claim/owner" ] || return 0
      unsafe_claim "$claim" "its owner record is empty or unreadable, so this run cannot tell whether a wrapper is starting"
    fi
    read -r owner_pid owner_since owner_peak <<< "$record"
    [[ "$owner_pid" =~ ^[1-9][0-9]*$ ]] || \
      unsafe_claim "$claim" "its owner record is empty or unreadable, so this run cannot tell whether a wrapper is starting"
    if kill -0 "$owner_pid" 2>/dev/null; then
      if [ "$owner_pid" != "$$" ]; then
        holder_pid=$owner_pid
        holder_since=$owner_since
        holder_claim=$claim
      fi
      return 1
    fi
    problem="$(claim_problem "$claim")"
    [ -z "$problem" ] || unsafe_claim "$claim" "$problem"
    if IFS= read -r current 2>/dev/null < "$claim/owner" && [ "$current" = "$record" ]; then
      unsafe_claim "$claim" "it records pid $owner_pid, since ${owner_since:-unknown}, and that process is not running"
    fi
  done
}

take_slot() {
  local claim=$1 peak=${2:-} failure record mine attempt problem
  # An owner can release between mkdir and exclusive creation. Retry that
  # handoff once before reporting a persistent filesystem failure.
  for attempt in 1 2; do
    failure="$(mkdir "$claim" 2>&1)" || true
    problem="$(claim_problem "$claim")"
    [ -z "$problem" ] || unsafe_claim "$claim" "$problem"
    record="$$ $(utc_now)${peak:+ $peak}"
    if ( set -C; printf '%s\n' "$record" > "$claim/owner" ) 2>/dev/null \
      && [ -f "$claim/owner" ] && [ ! -L "$claim/owner" ] \
      && IFS= read -r mine 2>/dev/null < "$claim/owner" && [ "$mine" = "$record" ]; then
      LOCK="$claim"
      LOCK_OWNER="$record"
      return 0
    fi
    slot_is_free "$claim" || return 1
  done
  {
    printf 'cached-suite: a suite is already running (the claim was gone before it could be inspected) — nothing was started\n'
    printf 'cached-suite: the claim %q could not be taken — mkdir said: %s\n' "$claim" "${failure:-nothing}"
    printf 'cached-suite: run again in a moment; nothing needs cleaning up\n'
  } >&2
  exit 3
}

# tree_rss <root> [<excluded>]: resident KiB of every descendant of <root>,
# not counting <root>, nor <excluded> and its own descendants.
tree_rss() {
  ps -e -o pid=,ppid=,rss= | awk -v root="$1" -v excluded="${2:-}" '
    { parent[$1] = $2; rss[$1] = $3 }
    END {
      for (pid in parent) {
        p = pid
        while (p && p != excluded && p != root) p = parent[p]
        if (pid != root && p == root) total += rss[pid]
      }
      printf "%.0f\n", total
    }'
}

# growth: KiB the running slots may still allocate beyond what they hold now —
# each live owner's recorded peak minus its current RSS, since MemAvailable
# already excludes the RSS. This run's own published claim has allocated
# nothing yet, so its whole peak counts. A live slot 1 with no recorded peak
# sets growth_unknown: nothing then says how much more it needs. Every extra
# claim is checked even if slot 1 is free or this invocation's limit is lower.
scan_growth() {
  local claim slot_number used
  growth=0
  growth_unknown=0
  for claim in "$STORE/lock" "$STORE"/lock-*; do
    if [ "$claim" != "$STORE/lock" ]; then
      slot_number=${claim##*-}
      [[ "$slot_number" =~ ^([2-9]|[1-9][0-9]{1,8})$ ]] || continue
    fi
    slot_is_free "$claim" && continue
    if ! [[ "${owner_peak:-}" =~ ^[1-9][0-9]{0,11}$ ]]; then
      [ "$claim" = "$STORE/lock" ] || unsafe_claim "$claim" "its memory reservation is missing or malformed"
      growth_unknown=1
      continue
    fi
    used=0
    if [ "$owner_pid" != "$$" ]; then
      used="$(tree_rss "$owner_pid")" && [[ "$used" =~ ^[0-9]+$ ]] || { growth_unknown=1; continue; }
    fi
    (( owner_peak > used )) && growth=$((growth + owner_peak - used))
  done
}

# Older green records have only the timestamp. Compare against the largest
# measured run of this command — its green records and the highest completed
# run (`peak-<command>`) — so a lighter tree cannot lower its budget.
previous_peak() {
  local peak=0 record recorded label
  for record in "$STORE/"*-"$COMMAND_HASH"; do
    [ -f "$record" ] || continue
    {
      read -r _ && read -r label recorded
    } < "$record" || continue
    if [[ "$label" = peak-rss-kib && "$recorded" =~ ^[1-9][0-9]{0,11}$ ]] && (( recorded > peak )); then
      peak=$recorded
    fi
  done
  printf '%s\n' "$peak"
}

memory_fits() {
  local available
  available="$(awk '$1 == "MemAvailable:" && $3 == "kB" { print $2; exit }' "$MEMINFO" 2>/dev/null)" || return 1
  [[ "$available" =~ ^[1-9][0-9]{0,11}$ ]] && (( available >= $1 + MARGIN ))
}

live_refusal() {
  {
    printf 'cached-suite: a suite is already running (pid %s, since %s) — nothing was started\n' "$holder_pid" "${holder_since:-unknown}"
    printf 'cached-suite: wait for it to finish and run again\n'
    printf 'cached-suite: if you know that pid is not a suite (a reassigned pid), the clone-wide\n'
    printf 'cached-suite: paused-and-idle recovery procedure in specs/fewer-full-suite-runs.md\n'
    printf 'cached-suite: § Manual recovery is how this claim is cleared: pause new starts in every\n'
    printf 'cached-suite: worktree, confirm that every wrapper and every suite process is idle,\n'
    printf 'cached-suite: then remove the claim directory named in %q\n' "$holder_claim"
  } >&2
  exit 3
}

wait_for_slot() {
  local holder_pid holder_since holder_claim owner_pid owner_since owner_peak
  local growth growth_unknown peak delay=1 waiting=0 remaining
  local deadline=$((SECONDS + MAX_WAIT))
  while :; do
    peak="$(previous_peak)"
    scan_growth
    slot=1
    take_slot "$STORE/lock" "${peak#0}" && return 0
    if (( SLOTS > 1 && peak > 0 && growth_unknown == 0 )) && memory_fits "$((growth + peak))"; then
      for ((slot=2; slot<=SLOTS; slot++)); do
        if take_slot "$STORE/lock-$slot" "$peak"; then
          # Recheck after publishing. A concurrent claimant then sees this
          # reservation even if the command has allocated no memory yet.
          scan_growth
          (( growth_unknown == 0 )) && memory_fits "$growth" && return 0
          release_slot
          break
        fi
      done
    fi
    (( SECONDS < deadline )) || live_refusal
    if (( waiting == 0 )); then
      printf 'cached-suite: waiting for a suite slot (pid %s, since %s)\n' "$holder_pid" "${holder_since:-unknown}" >&2
      waiting=1
    fi
    remaining=$((deadline - SECONDS))
    (( delay <= remaining )) || delay=$remaining
    sleep "$delay"
    if (( delay < 4 )); then delay=$((delay * 2)); fi
  done
}

# Sample resident memory of the wrapper's command descendants. A suite may
# run multiple jobs at once, so a per-process maximum would understate it.
sample_rss() {
  local sampler=$BASHPID sample peak=0
  while kill -0 "$$" 2>/dev/null; do
    sample="$(tree_rss "$$" "$sampler")" || return
    if (( sample > peak )); then
      peak=$sample
      printf '%s\n' "$peak" >> "$SCRATCH/peak"
    fi
    sleep 1
  done
}

# environment_key: the facts about this machine a green run depends on.
environment_key() {
  printf '%s\n' "$PLATFORM"
  "${TEST_PYTHON:-python3}" --version 2>/dev/null || printf 'none\n'
  if command -v gh >/dev/null 2>&1; then printf 'gh present\n'; else printf 'gh absent\n'; fi
}
COMMAND_HASH="$( { environment_key; printf '%s\0' "$@"; } | git hash-object --stdin)"
wait_for_slot
TREE="$(working_tree_hash)" || die "could not hash the working tree"
RECORD="$STORE/$TREE-$COMMAND_HASH"

if [ -f "$RECORD" ]; then
  IFS= read -r recorded_at < "$RECORD"
  printf 'cached-suite: reused green run of %s on tree %s from %s\n' "$*" "$TREE" "$recorded_at"
  exit 0
fi

printf 'cached-suite: running in slot %s\n' "$slot" >&2
timer=""
if [ "$PLATFORM" = Linux ]; then
  : > "$SCRATCH/peak"
  : > "$SCRATCH/short-peak"
  sample_rss </dev/null >/dev/null 2>&1 &
  SAMPLER=$!
  # GNU time supplies a lower bound for external commands that finish
  # between samples, without changing how shell builtins are called.
  if [ -x /usr/bin/time ] && [ "$(type -t -- "$1")" = file ] \
    && [[ "$(/usr/bin/time --version 2>/dev/null)" = *"GNU Time"* ]]; then
    timer=/usr/bin/time
  fi
fi
if [ -n "$timer" ]; then
  "$timer" -q -f '%M' -o "$SCRATCH/short-peak" -- "$@"
else
  "$@"
fi
status=$?
stop_sampler
peak=""
if [ "$PLATFORM" = Linux ]; then
  peak="$(awk '/^[1-9][0-9]*$/ && $1 > peak { peak = $1 } END { if (peak) printf "%.0f\n", peak }' \
    "$SCRATCH"/{peak,short-peak})"
fi
write_record() {  # write_record <path>: a timestamp line, then the measured peak when there is one
  {
    printf '%s UTC\n' "$(date -u '+%Y-%m-%d %H:%M:%S')"
    if [ -n "$peak" ]; then
      printf 'peak-rss-kib %s\n' "$peak"
    fi
  } > "$SCRATCH/record" && mv "$SCRATCH/record" "$1"
}
# Every completed run's peak budgets the next admission, red or green: a suite
# that grew fails as often as it passes (#533). The record only rises, so a red
# run that stopped early (an import error) cannot erase a heavier one. The name
# is not a tree hash, so it is never read as a green run.
if [ -n "$peak" ]; then
  stored=0
  { read -r _ && read -r _ stored; } < "$STORE/peak-$COMMAND_HASH" 2>/dev/null || stored=0
  [[ "$stored" =~ ^[0-9]+$ ]] || stored=0
  if (( peak > stored )); then
    write_record "$STORE/peak-$COMMAND_HASH"
  fi
fi
if [ "$status" -eq 0 ]; then
  # A tree edited during the run was not the tree that was tested.
  if [ "$(working_tree_hash)" = "$TREE" ]; then
    write_record "$RECORD"
  else
    printf 'cached-suite: the working tree changed during the run, not recorded\n' >&2
  fi
fi
exit "$status"
