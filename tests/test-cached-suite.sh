#!/bin/bash
# tests/test-cached-suite.sh — .agents/skills/build/scripts/cached-suite.sh
# (specs/fewer-full-suite-runs.md AC 1 and 2): a green run of a command on a
# working tree is recorded and reused; a red run, an edited or added file, or a
# different command runs again; the claim is a `mkdir` directory whose owner record is
# created exclusively. Live claims queue, while unsafe claims fail closed.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$REPO/.agents/skills/build/scripts/cached-suite.sh"
BOX="$(fixture_dir)"

# A fixture repository with one committed file and one ignored path. The
# command under test lives outside it, so running it never changes the tree.
FIX="$(fixture_repo)"
printf 'one\n' > "$FIX/file.txt"
printf 'ignored.txt\n' > "$FIX/.gitignore"
git -C "$FIX" add -A
git -C "$FIX" -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q -m init

RUNS="$BOX/runs"
: > "$RUNS"
cat > "$BOX/count.sh" <<'EOF'
printf 'x\n' >> "$RUNS"
printf 'ran %s\n' "${1:-}"
printf 'to stderr\n' >&2
case "${1:-}" in fail) exit 1 ;; seven) exit 7 ;; esac
exit 0
EOF
export RUNS
runs() { wc -l < "$RUNS" | tr -d ' '; }
cached() { (cd "$FIX" && bash "$SCRIPT" -- bash "$BOX/count.sh" "$@") 2>&1; }

# --- reuse (AC 1) ---------------------------------------------------------
OUT="$(cached)"; STATUS=$?
assert_eq "0" "$STATUS" "first run: exit status of the command passes through"
assert_contains "$OUT" "ran " "first run: the command's stdout passes through"
assert_contains "$OUT" "to stderr" "first run: the command's stderr passes through"
assert_eq "1" "$(runs)" "first run: the command ran once"

OUT="$(cached)"; STATUS=$?
assert_eq "0" "$STATUS" "second run: exits 0"
assert_contains "$OUT" "cached-suite: reused green run of bash $BOX/count.sh on tree " \
  "second run: names the reused green run"
assert_contains "$OUT" " UTC" "second run: names when the green run happened"
assert_not_contains "$OUT" "ran " "second run: the command did not run"
assert_eq "1" "$(runs)" "second run: the counter did not move"

OUT="$(cached seven)"; STATUS=$?
assert_eq "7" "$STATUS" "red run: a non-zero exit status passes through unchanged"
OUT="$(cached fail)"; STATUS=$?
assert_eq "1" "$STATUS" "red run: exit 1 passes through"
OUT="$(cached fail)"; STATUS=$?
assert_eq "4" "$(runs)" "red run: not recorded, so the same command runs again"

OUT="$(cached other)"
assert_contains "$OUT" "ran other" "different command on the same tree: runs"

printf 'two\n' >> "$FIX/file.txt"
OUT="$(cached)"
assert_contains "$OUT" "ran " "edited tracked file: runs again"
OUT="$(cached)"
assert_contains "$OUT" "cached-suite: reused green run" "edited tree, second time: reused"

printf 'new\n' > "$FIX/untracked.txt"
OUT="$(cached)"
assert_contains "$OUT" "ran " "added untracked file: runs again"

printf 'noise\n' > "$FIX/ignored.txt"
OUT="$(cached)"
assert_contains "$OUT" "cached-suite: reused green run" "ignored file only: the green record is reused"

assert_eq "" "$(git -C "$FIX" status --porcelain -- file.txt | grep -v '^ M' || true)" \
  "the real index is untouched (file.txt still unstaged)"
assert_eq "?? untracked.txt" "$(git -C "$FIX" status --porcelain -- untracked.txt)" \
  "the real index is untouched (untracked.txt still untracked)"
COMMON="$(git -C "$FIX" rev-parse --git-common-dir)"
case "$COMMON" in /*|?:*) ;; *) COMMON="$FIX/$COMMON" ;; esac
assert_eq "yes" "$([ -d "$COMMON/cached-suite" ] && echo yes)" \
  "records live under the git common dir"

NOREPO="$BOX/plain"
mkdir -p "$NOREPO"
OUT="$( (cd "$NOREPO" && GIT_CEILING_DIRECTORIES="$BOX" bash "$SCRIPT" -- bash "$BOX/count.sh" plain) 2>&1)"; STATUS=$?
assert_contains "$OUT" "cached-suite: not a git repository, running uncached" "outside a repo: says so"
assert_contains "$OUT" "ran plain" "outside a repo: the command still runs"
assert_eq "0" "$STATUS" "outside a repo: the exit status passes through"

(cd "$FIX" && bash "$SCRIPT" </dev/null >"$BOX/usage.out" 2>&1)
assert_eq "2" "$?" "usage: no -- and no command exits 2"
(cd "$FIX" && bash "$SCRIPT" -- </dev/null >"$BOX/usage.out" 2>&1)
assert_eq "2" "$?" "usage: -- with no command exits 2"

# Two worktrees at the same commit share one record store.
git -C "$FIX" worktree add -q --detach "$BOX/wt1" 2>/dev/null
git -C "$FIX" worktree add -q --detach "$BOX/wt2" 2>/dev/null
OUT="$( (cd "$BOX/wt1" && bash "$SCRIPT" -- bash "$BOX/count.sh" shared) 2>&1)"
assert_contains "$OUT" "ran shared" "worktrees: the first worktree runs"
OUT="$( (cd "$BOX/wt2" && bash "$SCRIPT" -- bash "$BOX/count.sh" shared) 2>&1)"
assert_contains "$OUT" "cached-suite: reused green run" \
  "worktrees: a second worktree on the same tree reuses the first one's record"

# A green run whose tree changed while it ran is not recorded.
printf 'printf x > "%s/made-during-run.txt"\n' "$FIX" > "$BOX/mutate.sh"
OUT="$( (cd "$FIX" && bash "$SCRIPT" -- bash "$BOX/mutate.sh") 2>&1)"
assert_contains "$OUT" "cached-suite: the working tree changed during the run, not recorded" \
  "mid-run edit: the green run is not recorded"
rm -f "$FIX/made-during-run.txt"

# --- environment in the key (AC 7) ------------------------------------------
# A green record is evidence for the platform, interpreter and tooling it ran
# on; another platform's record must not stand in for this one's run.
mkdir -p "$BOX/envbin"
printf '#!/bin/sh\necho "Python 9.1.1"\n' > "$BOX/py-a"
printf '#!/bin/sh\necho "Python 9.2.2"\n' > "$BOX/py-b"
printf '#!/bin/sh\necho FakeOS-A\n' > "$BOX/envbin/uname"
chmod +x "$BOX/py-a" "$BOX/py-b" "$BOX/envbin/uname"
env_cached() { (cd "$FIX" && TEST_PYTHON="$BOX/py-a" bash "$SCRIPT" -- bash "$BOX/count.sh" env "$@") 2>&1; }
OUT="$(env_cached)"
assert_contains "$OUT" "ran env" "environment: the first run in an environment runs"
OUT="$(env_cached)"
assert_contains "$OUT" "cached-suite: reused green run" "environment: the same environment reuses its record"
OUT="$( (cd "$FIX" && TEST_PYTHON="$BOX/py-b" bash "$SCRIPT" -- bash "$BOX/count.sh" env) 2>&1)"
assert_contains "$OUT" "ran env" "environment: another interpreter version is not a reuse"
OUT="$( (cd "$FIX" && PATH="$BOX/envbin:$PATH" TEST_PYTHON="$BOX/py-a" bash "$SCRIPT" -- bash "$BOX/count.sh" env) 2>&1)"
assert_contains "$OUT" "ran env" "environment: another uname -s is not a reuse"
OUT="$( (cd "$FIX" && TEST_PYTHON="$BOX/no-such-python" bash "$SCRIPT" -- bash "$BOX/count.sh" env) 2>&1)"
assert_contains "$OUT" "ran env" "environment: a missing interpreter keys as none and still runs"
assert_file_contains "$SCRIPT" 'command -v gh' "environment: the key includes whether gh is present"

# --- lock (AC 2): atomic claim, manual recovery -----------------------------
cat > "$BOX/slow.sh" <<'EOF'
printf 'started\n' >> "$BOX/starts-$1"
case "$1" in memory-big*)  # holds about 300 MiB of resident memory until released
  exec python3 -c 'import os, sys, time
block = b"\x01" * (300 << 20)
open(sys.argv[1], "w").close()
while not os.path.exists(sys.argv[2]): time.sleep(0.1)' "$BOX/started-$1" "$BOX/release-$1" ;;
esac
: > "$BOX/started-$1"
i=0
while [ ! -f "$BOX/release-$1" ] && [ "$i" -lt 600 ]; do sleep 0.1; i=$((i + 1)); done
EOF
export BOX
CLAIM="$COMMON/cached-suite/lock"
free_claim() { rm -rf "$CLAIM"; }
bounded() {  # bounded <path> — up to 30 s for a background run to reach a state
  local i=0
  while [ ! -e "$1" ] && [ "$i" -lt 600 ]; do sleep 0.1; i=$((i + 1)); done
  [ -e "$1" ]
}

# One slot and two queued commands: releasing a holder admits only one at a time.
export CACHED_SUITE_SLOTS=1 CACHED_SUITE_MAX_WAIT_SECONDS=25
launch() {
  (cd "$FIX" && exec bash "$SCRIPT" -- bash "$BOX/slow.sh" "$1" >"$BOX/$1.log" 2>&1) &
  SUITE_PID=$!
}
await_log() {
  local elapsed=0
  until grep -Fq "$2" "$BOX/$1.log" 2>/dev/null; do
    [ "$elapsed" -lt 100 ] || return 1
    sleep 0.1
    elapsed=$((elapsed + 1))
  done
}
free_claim
launch holder; HOLDER=$SUITE_PID
bounded "$BOX/started-holder" || fail "queue: holder did not start"
launch waiter-a; WAITER_A=$SUITE_PID
launch waiter-b; WAITER_B=$SUITE_PID
for tag in waiter-a waiter-b; do
  assert_true "queue: $tag reports the live holder and its start time" -- \
    await_log "$tag" "waiting for a suite slot (pid $HOLDER, since "
  assert_file_absent "$BOX/started-$tag" "queue: $tag waits while the holder runs"
done
: > "$BOX/release-holder"
i=0
while [ ! -e "$BOX/started-waiter-a" ] && [ ! -e "$BOX/started-waiter-b" ] && [ "$i" -lt 150 ]; do
  sleep 0.1
  i=$((i + 1))
done
if [ -e "$BOX/started-waiter-a" ]; then FIRST=waiter-a; SECOND=waiter-b
else FIRST=waiter-b; SECOND=waiter-a
fi
assert_file_exists "$BOX/started-$FIRST" "queue: release admits a waiting command"
assert_file_absent "$BOX/started-$SECOND" "queue: only one command enters on release"
: > "$BOX/release-$FIRST"
assert_true "queue: the other starts after the next release" -- bounded "$BOX/started-$SECOND"
: > "$BOX/release-$SECOND"
wait "$HOLDER"; assert_eq 0 "$?" "queue: the holder completed"
wait "$WAITER_A"; assert_eq 0 "$?" "queue: waiter A completed"
wait "$WAITER_B"; assert_eq 0 "$?" "queue: waiter B completed"
for tag in waiter-a waiter-b; do
  assert_eq 1 "$(grep -c 'cached-suite: waiting' "$BOX/$tag.log")" "queue: $tag logs one waiting line"
  assert_eq 1 "$(grep -c 'cached-suite: running in slot 1' "$BOX/$tag.log")" "queue: $tag logs one running line"
done
assert_file_absent "$CLAIM" "queue: the last run releases the claim"

# Replace a dead observation with a live successor between the PID probe and
# the filesystem recheck. The old PID can no longer diagnose this owner's claim.
mkdir -p "$CLAIM"
HANDOFF_DEAD="$(bash -c 'printf %s $$')"
export HANDOFF_DEAD HANDOFF_CLAIM="$CLAIM" HANDOFF_LIVE=$$
printf '%s 2026-01-01T00:00:00Z\n' "$HANDOFF_DEAD" > "$CLAIM/owner"
kill() {
  if [ "$1" = -0 ] && [ "$2" = "$HANDOFF_DEAD" ]; then
    printf '%s 2026-01-01T01:00:00Z\n' "$HANDOFF_LIVE" > "$HANDOFF_CLAIM/owner"
    return 1
  fi
  builtin kill "$@"
}
export -f kill
OUT="$(CACHED_SUITE_MAX_WAIT_SECONDS=0 cached replacing-holder)"; STATUS=$?
unset -f kill
assert_eq 3 "$STATUS" "replaced owner: immediate attempt refused while the successor runs"
assert_contains "$OUT" "pid $$, since 2026-01-01T01:00:00Z" "replaced owner: the refusal names the live successor"
assert_not_contains "$OUT" "rm -rf" "replaced owner: never offers cleanup for the live successor"
free_claim

# A higher abandoned slot is a recovery blocker even when slot 1 is free.
if [ "$(uname -s)" = Linux ]; then
  mkdir -p "$CLAIM-2"
  GONE="$(bash -c 'printf %s $$')"
  printf '%s 2026-01-01T00:00:00Z 500\n' "$GONE" > "$CLAIM-2/owner"
  OUT="$(CACHED_SUITE_SLOTS=2 cached dead-higher-slot)"; STATUS=$?
  assert_eq 3 "$STATUS" "abandoned slot: a free slot 1 never bypasses recovery"
  assert_contains "$OUT" "and that process is not running" "abandoned slot: identifies the dead owner"
  assert_file_exists "$CLAIM-2/owner" "abandoned slot: the owner record is left untouched"
  rm -rf "$CLAIM-2"
fi

# Reuse a fake command-specific green peak across trees for the memory boundary.
if [ "$(uname -s)" = Linux ]; then
  export CACHED_SUITE_SLOTS=2 CACHED_SUITE_MARGIN_KIB=100 CACHED_SUITE_MEMINFO="$BOX/meminfo"
  printf 'MemAvailable: 999999 kB\n' > "$CACHED_SUITE_MEMINFO"
  cmd_hash() {  # cmd_hash <args...>: the wrapper's key for a command on this host
    { printf 'Linux\n'; "${TEST_PYTHON:-python3}" --version 2>/dev/null || printf 'none\n'
      if command -v gh >/dev/null 2>&1; then printf 'gh present\n'; else printf 'gh absent\n'; fi
      printf '%s\0' "$@"; } | git -C "$FIX" hash-object --stdin
  }
  seed_peak() {  # seed_peak <slow.sh tag> <KiB>: the measured peak a holder publishes in its claim
    printf 'fixture time UTC\npeak-rss-kib %s\n' "$2" > "$COMMON/cached-suite/peak-$(cmd_hash bash "$BOX/slow.sh" "$1")"
  }

  # The holder is measured, so only the command's own missing evidence refuses it.
  seed_peak memory-holder 1
  launch memory-holder; HOLDER=$SUITE_PID
  bounded "$BOX/started-memory-holder" || fail "memory: holder did not start"
  STARTS_BEFORE="$(runs)"
  OUT="$(CACHED_SUITE_MAX_WAIT_SECONDS=0 cached no-peak)"; STATUS=$?
  assert_eq 3 "$STATUS" "memory: an unmeasured command cannot take another slot"
  assert_eq "$STARTS_BEFORE" "$(runs)" "memory: an unmeasured command never starts"
  : > "$BOX/release-memory-holder"
  wait "$HOLDER"

  # Prime the actual sampler first, then replace the recorded peak to test the
  # exact KiB boundary independently of the host and fixture's own RSS.
  launch memory-known; PRIME=$SUITE_PID
  bounded "$BOX/started-memory-known" || fail "memory: primer did not start"
  sleep 2
  : > "$BOX/release-memory-known"
  wait "$PRIME"; assert_eq 0 "$?" "memory: the primer completed"
  COMMAND_HASH="$( { printf 'Linux\n'; "${TEST_PYTHON:-python3}" --version 2>/dev/null || printf 'none\n';
    if command -v gh >/dev/null 2>&1; then printf 'gh present\n'; else printf 'gh absent\n'; fi
    printf '%s\0' bash "$BOX/slow.sh" memory-known; } | git -C "$FIX" hash-object --stdin)"
  for record in "$COMMON/cached-suite/"*-"$COMMAND_HASH"; do
    assert_true "memory: the exact command's green record contains measured RSS" -- \
      grep -Eq '^peak-rss-kib [1-9][0-9]*$' "$record"
    printf 'fixture time UTC\npeak-rss-kib 500000\n' > "$record"
  done
  # A non-Linux platform gets only slot 1 even with matching green peak evidence.
  FAKE_HASH="$( { printf 'FakeOS-A\n'; "${TEST_PYTHON:-python3}" --version 2>/dev/null || printf 'none\n';
    if command -v gh >/dev/null 2>&1; then printf 'gh present\n'; else printf 'gh absent\n'; fi
    printf '%s\0' bash "$BOX/slow.sh" memory-known; } | git -C "$FIX" hash-object --stdin)"
  cp "$record" "${record%-$COMMAND_HASH}-$FAKE_HASH"
  if [ -x /usr/bin/time ] && /usr/bin/time --version 2>&1 | grep -qi 'gnu time'; then
    OUT="$(cached fast-rss)"
    assert_contains "$OUT" 'ran fast-rss' "memory: a short external command completed"
    FAST_HASH="$( { printf 'Linux\n'; "${TEST_PYTHON:-python3}" --version 2>/dev/null || printf 'none\n';
      if command -v gh >/dev/null 2>&1; then printf 'gh present\n'; else printf 'gh absent\n'; fi
      printf '%s\0' bash "$BOX/count.sh" fast-rss; } | git -C "$FIX" hash-object --stdin)"
    assert_true "memory: a short green run retains a peak with GNU time" -- \
      grep -Eq '^peak-rss-kib [1-9][0-9]*$' "$COMMON"/cached-suite/*-"$FAST_HASH"
  fi
  printf 'tree changed\n' >> "$FIX/file.txt"
  # #533: slot 1 with no recorded peak may still grow by any amount, so it
  # admits no extra slot however much memory looks free.
  rm -f "$BOX/started-memory-known" "$BOX/release-memory-known"
  printf 'MemAvailable: 999999999 kB\n' > "$CACHED_SUITE_MEMINFO"
  launch memory-unmeasured; HOLDER=$SUITE_PID
  bounded "$BOX/started-memory-unmeasured" || fail "growth: unmeasured holder did not start"
  (cd "$FIX" && CACHED_SUITE_MAX_WAIT_SECONDS=0 bash "$SCRIPT" -- bash "$BOX/slow.sh" memory-known \
    >"$BOX/unmeasured-holder.log" 2>&1)
  assert_eq 3 "$?" "growth: a running slot with no recorded peak admits no extra slot"
  assert_file_absent "$BOX/started-memory-known" "growth: nothing starts beside an unmeasured slot"
  : > "$BOX/release-memory-unmeasured"
  wait "$HOLDER"

  # #533: slot 1's remaining growth — its recorded peak minus what it holds now
  # — is reserved before a second slot starts.
  seed_peak memory-growth 2000000
  launch memory-growth; HOLDER=$SUITE_PID
  bounded "$BOX/started-memory-growth" || fail "growth: measured holder did not start"
  assert_file_contains "$CLAIM/owner" " 2000000" "growth: slot 1's owner record publishes its peak"
  printf 'MemAvailable: 2400000 kB\n' > "$CACHED_SUITE_MEMINFO"
  (cd "$FIX" && CACHED_SUITE_MAX_WAIT_SECONDS=0 bash "$SCRIPT" -- bash "$BOX/slow.sh" memory-known \
    >"$BOX/growth-refused.log" 2>&1)
  assert_eq 3 "$?" "growth: free memory that slot 1 will still grow into is not offered to slot 2"
  assert_file_absent "$BOX/started-memory-known" "growth: the refused command never starts"
  printf 'MemAvailable: 2600000 kB\n' > "$CACHED_SUITE_MEMINFO"
  launch memory-known; WAITER=$SUITE_PID
  assert_true "growth: room for slot 1's growth and this peak admits slot 2" -- bounded "$BOX/started-memory-known"
  : > "$BOX/release-memory-known"
  wait "$WAITER"; assert_eq 0 "$?" "growth: slot 2 completed"
  assert_file_contains "$BOX/memory-known.log" "running in slot 2" "growth: admission names slot 2"
  : > "$BOX/release-memory-growth"
  wait "$HOLDER"
  rm -f "$BOX/started-memory-known" "$BOX/release-memory-known"
  printf 'tree changed again\n' >> "$FIX/file.txt"   # the green slot-2 run above is not reused below

  # #533: what slot 1 already holds is not reserved twice. The holder keeps
  # about 300 MiB resident, so its remaining growth is its peak minus that.
  seed_peak memory-big 2000000
  launch memory-big; HOLDER=$SUITE_PID
  bounded "$BOX/started-memory-big" || fail "growth: resident holder did not start"
  printf 'MemAvailable: 2300000 kB\n' > "$CACHED_SUITE_MEMINFO"   # below 2000000 + 500000 + margin
  launch memory-known; WAITER=$SUITE_PID
  assert_true "growth: slot 1's resident memory is subtracted from its reservation" -- bounded "$BOX/started-memory-known"
  : > "$BOX/release-memory-known"; : > "$BOX/release-memory-big"
  wait "$WAITER"; wait "$HOLDER"
  rm -f "$BOX/started-memory-known" "$BOX/release-memory-known"
  printf 'tree changed a third time\n' >> "$FIX/file.txt"

  # A red run that stopped early never lowers the recorded peak.
  printf 'fixture time UTC\npeak-rss-kib 900000\n' > "$COMMON/cached-suite/peak-$(cmd_hash bash "$BOX/count.sh" fail)"
  (cd "$FIX" && bash "$SCRIPT" -- bash "$BOX/count.sh" fail >/dev/null 2>&1)
  assert_file_contains "$COMMON/cached-suite/peak-$(cmd_hash bash "$BOX/count.sh" fail)" "peak-rss-kib 900000" \
    "peak: a lighter run never lowers the recorded peak"

  seed_peak memory-holder-2 1
  launch memory-holder-2; HOLDER=$SUITE_PID
  bounded "$BOX/started-memory-holder-2" || fail "memory: second holder did not start"
  rm -f "$BOX/started-memory-known" "$BOX/release-memory-known"
  (cd "$FIX" && PATH="$BOX/envbin:$PATH" CACHED_SUITE_MAX_WAIT_SECONDS=0 bash "$SCRIPT" -- \
    bash "$BOX/slow.sh" memory-known >"$BOX/non-linux-admission.log" 2>&1)
  assert_eq 3 "$?" "memory: non-Linux never admits an extra slot even with green peak evidence"
  assert_file_absent "$BOX/started-memory-known" "memory: non-Linux starts nothing beside slot 1"
  rm "$CACHED_SUITE_MEMINFO"
  (cd "$FIX" && CACHED_SUITE_MAX_WAIT_SECONDS=0 bash "$SCRIPT" -- bash "$BOX/slow.sh" memory-known \
    >"$BOX/missing-meminfo.log" 2>&1)
  assert_eq 3 "$?" "memory: a missing memory source prevents additional admission"
  assert_file_absent "$BOX/started-memory-known" "memory: missing memory evidence starts nothing"
  printf 'MemAvailable: 500099 kB\n' > "$CACHED_SUITE_MEMINFO"
  launch memory-known; WAITER=$SUITE_PID
  assert_true "memory: below peak plus margin the command waits" -- await_log memory-known "waiting for a suite slot"
  assert_file_absent "$BOX/started-memory-known" "memory: below the threshold no command starts"
  printf 'MemAvailable: 500100 kB\n' > "$CACHED_SUITE_MEMINFO"
  assert_true "memory: at peak plus margin slot 2 starts" -- bounded "$BOX/started-memory-known"
  assert_file_exists "$CLAIM-2/owner" "memory: slot 2 has its own exclusive owner"
  assert_true "memory: slot 1's owner is still live" -- kill -0 "$HOLDER"
  (cd "$FIX" && CACHED_SUITE_MAX_WAIT_SECONDS=0 bash "$SCRIPT" -- bash "$BOX/slow.sh" memory-known \
    >"$BOX/slot-cap.log" 2>&1)
  assert_eq 3 "$?" "memory: spare memory cannot exceed the configured slot limit"
  assert_file_contains "$BOX/memory-known.log" "running in slot 2" "memory: admission names slot 2"
  # Slot 2 still grows into most of the 500000 KiB that fit above the margin.
  (cd "$FIX" && CACHED_SUITE_SLOTS=3 CACHED_SUITE_MAX_WAIT_SECONDS=0 timeout 4 bash "$SCRIPT" -- \
    bash "$BOX/slow.sh" memory-known >"$BOX/reserved-memory.log" 2>&1)
  assert_eq 3 "$?" "memory: concurrent extra slots cannot spend the same headroom"
  assert_file_absent "$CLAIM-3" "memory: an unfunded extra slot is never left claimed"
  : > "$BOX/release-memory-known"
  : > "$BOX/release-memory-holder-2"
  wait "$WAITER"; assert_eq 0 "$?" "memory: slot 2 completed"
  wait "$HOLDER"
  assert_file_absent "$CLAIM-2" "memory: slot 2's owner releases that slot"

  # #533: a red run's peak budgets the next admission too, and is never a green run.
  printf 'sleep 2\nexit 1\n' > "$BOX/red-peak.sh"
  (cd "$FIX" && bash "$SCRIPT" -- bash "$BOX/red-peak.sh" >"$BOX/red-peak.log" 2>&1)
  assert_eq 1 "$?" "peak: the red run's status passes through"
  assert_true "peak: a red run records its measured peak" -- \
    grep -Eq '^peak-rss-kib [1-9][0-9]*$' "$COMMON/cached-suite/peak-$(cmd_hash bash "$BOX/red-peak.sh")"
  assert_not_contains "$(cat "$BOX/red-peak.log")" "No such file" "peak: a missing peak record is read silently"
  (cd "$FIX" && bash "$SCRIPT" -- bash "$BOX/red-peak.sh" >"$BOX/red-peak-2.log" 2>&1)
  assert_eq 1 "$?" "peak: the recorded peak is not reused as a green run"
  unset CACHED_SUITE_MEMINFO CACHED_SUITE_MARGIN_KIB
fi

export CACHED_SUITE_SLOTS=1 CACHED_SUITE_MAX_WAIT_SECONDS=0
# A claim held by a live process that is not a suite at all: the refusal must be the
# live one, name that pid, and start nothing. The fixture holds the claim itself, so
# the case does not depend on winning a race with a background suite.
free_claim
mkdir -p "$CLAIM"
printf '%s %s\n' "$$" "2026-01-01T00:00:00Z" > "$CLAIM/owner"
cp -p "$CLAIM/owner" "$BOX/held-owner.before"
HELD_INODE="$(ls -i "$CLAIM/owner" | awk '{print $1}')"
STARTED_AT=$SECONDS
OUT="$(CACHED_SUITE_MAX_WAIT_SECONDS=1 cached held-by-test)"; STATUS=$?
assert_true "timeout: the live owner caused a bounded wait" -- [ "$((SECONDS - STARTED_AT))" -ge 1 ]
assert_contains "$OUT" "cached-suite: waiting for a suite slot" "timeout: reports waiting before refusing"
assert_eq "3" "$STATUS" "held claim: refused while its owner is alive"
assert_true "held claim: the refused run left the owner record byte-for-byte unchanged" -- \
  cmp -s "$BOX/held-owner.before" "$CLAIM/owner"
assert_eq "$HELD_INODE" "$(ls -i "$CLAIM/owner" | awk '{print $1}')" \
  "held claim: the refused run did not replace the record (same file)"
assert_contains "$OUT" "paused-and-idle recovery procedure in specs/fewer-full-suite-runs.md" \
  "held claim: a live refusal names the verified-idle recovery procedure"
assert_not_contains "$OUT" "rm -rf" \
  "held claim: a live refusal still prints no removal command"
assert_contains "$OUT" "cached-suite: a suite is already running (pid $$," \
  "held claim: names the live owner"
assert_not_contains "$OUT" "rm -rf" "held claim: a live refusal never offers a cleanup"
assert_not_contains "$OUT" "ran held-by-test" "held claim: the command did not run"
free_claim

# Two contenders, bounded: the winner's wrapped command blocks until this fixture
# releases it, so any arrival during that window must be refused. The assertions are
# on observable facts — one command entry, one refusal, both exit statuses, the claim
# gone afterwards — not on timing.
free_claim
TAG="contend"
rm -f "$BOX/started-$TAG" "$BOX/starts-$TAG" "$BOX/release-$TAG"
( cd "$FIX" && exec bash "$SCRIPT" -- bash "$BOX/slow.sh" "$TAG" >"$BOX/contend-a.log" 2>&1 ) & CONTEND_A=$!
( cd "$FIX" && exec bash "$SCRIPT" -- bash "$BOX/slow.sh" "$TAG" >"$BOX/contend-b.log" 2>&1 ) & CONTEND_B=$!
i=0
while [ ! -s "$BOX/starts-$TAG" ] && [ "$i" -lt 400 ]; do sleep 0.05; i=$((i + 1)); done
assert_true "contenders: the winner started its command" -- [ -s "$BOX/starts-$TAG" ]
i=0
while { kill -0 "$CONTEND_A" 2>/dev/null && kill -0 "$CONTEND_B" 2>/dev/null; } && [ "$i" -lt 400 ]; do
  sleep 0.05; i=$((i + 1))
done
: > "$BOX/release-$TAG"
wait "$CONTEND_A"; CONTEND_STATUS_A=$?
wait "$CONTEND_B"; CONTEND_STATUS_B=$?
assert_eq "1" "$(wc -l < "$BOX/starts-$TAG" | tr -d ' ')" \
  "contenders: exactly one wrapped command ran"
assert_eq "1" "$(cat "$BOX/contend-a.log" "$BOX/contend-b.log" | grep -c 'cached-suite: a suite is already running')" \
  "contenders: exactly one start was refused"
assert_eq "0 3" "$(printf '%s\n%s\n' "$CONTEND_STATUS_A" "$CONTEND_STATUS_B" | sort -n | tr '\n' ' ' | sed 's/ $//')" \
  "contenders: one run succeeded and the other exited 3"
assert_file_absent "$CLAIM" "contenders: the claim is gone once both have finished"

# A handoff during release: the wrapped command rewrites the owner record to another
# live process while it still holds the claim, and the finishing run must leave that
# record in place instead of deleting the directory. That is the release side of the
# claim contract, exercised deterministically rather than by racing two starts.
free_claim
cat > "$BOX/handoff.sh" <<'EOF'
CLAIM="$(git rev-parse --path-format=absolute --git-common-dir)/cached-suite/lock"
printf '%s %s\n' "$STEAL_PID" "2026-01-01T00:00:00Z" > "$CLAIM/owner"
EOF
export STEAL_PID=$$
( cd "$FIX" && bash "$SCRIPT" -- bash "$BOX/handoff.sh" >"$BOX/handoff.log" 2>&1 )
assert_eq "0" "$?" "handoff: the run itself succeeds"
assert_file_exists "$CLAIM/owner" "handoff: an owner record written during release survives"
assert_eq "$$" "$(cut -d' ' -f1 "$CLAIM/owner")" "handoff: the surviving record is the new owner's"
assert_file_not_matches "$BOX/handoff.log" 'cannot remove' \
  "handoff: the finishing run prints no error about the claim it no longer owns"
free_claim

# The release window the contract promises is safe: a successor creates its record
# **after** the finishing run unlinks its own and **before** the directory is removed.
# A `rm` stub on PATH rewrites the record at exactly that moment, so the window is
# exercised deterministically rather than by racing two starts.
free_claim
SUCCESSOR="$BOX/handoff-stub"
mkdir -p "$SUCCESSOR"
cat > "$SUCCESSOR/rm" <<EOF
#!/bin/bash
$(command -v rm) "\$@"; status=\$?
# After the old owner's record is gone, install a successor's record for this claim.
for arg in "\$@"; do
  if [ "\$arg" = "$CLAIM/owner" ]; then
    printf '%s %s\\n' "\$STEAL_PID" "2026-01-01T00:00:00Z" > "$CLAIM/owner"
  fi
done
exit \$status
EOF
chmod +x "$SUCCESSOR/rm"
export STEAL_PID=$$
( cd "$FIX" && PATH="$SUCCESSOR:$PATH" bash "$SCRIPT" -- true >"$BOX/release-window.log" 2>&1 )
assert_eq "0" "$?" "release window: the finishing run succeeds"
assert_file_exists "$CLAIM/owner" "release window: the successor's record survives the removal attempt"
assert_eq "$$" "$(cut -d' ' -f1 "$CLAIM/owner")" "release window: the surviving record is the successor's"
assert_file_not_matches "$BOX/release-window.log" 'cannot remove|Directory not empty' \
  "release window: the finishing run prints no error about the successor's claim"
free_claim

# Special paths at the claim: a symlink is never followed, and an owner record that is
# not a regular file is never opened — a FIFO would block the wrapper forever.
free_claim
mkdir -p "$CACHE"
mkdir -p "$BOX/symlink-target"
if ln -s "$BOX/symlink-target" "$CLAIM" 2>/dev/null && [ -L "$CLAIM" ]; then
  OUT="$(cached symlink-claim)"; STATUS=$?
  assert_eq "3" "$STATUS" "symlink claim: refused"
  assert_contains "$OUT" "it is a symlink, which this script never follows" "symlink claim: says why"
  assert_contains "$OUT" "rm -rf " "symlink claim: offers the manual recovery"
  assert_true "symlink claim: the link is left alone" -- [ -L "$CLAIM" ]
  assert_true "symlink claim: nothing was written through the link" -- [ -z "$(ls -A "$BOX/symlink-target")" ]
  rm -f "$CLAIM"
else
  # A host that cannot make a genuine symlink (the documented Git Bash host turns it
  # into a real file) is a capability gap of the fixture, not a wrapper failure.
  rm -rf "$CLAIM" "$BOX/symlink-target"
  skip "symlink claim: this host cannot create a genuine symlink, so the case cannot run"
fi

if mkfifo "$BOX/fifo-probe" 2>/dev/null && [ -p "$BOX/fifo-probe" ]; then
  rm -f "$BOX/fifo-probe"
  free_claim
  mkdir -p "$CLAIM"
  mkfifo "$CLAIM/owner"
  OUT="$( ( cd "$FIX" && timeout 20 bash "$SCRIPT" -- bash "$BOX/count.sh" fifo-claim ) 2>&1 )"; STATUS=$?
  assert_eq "3" "$STATUS" "FIFO owner record: refused without opening it, so it cannot block"
  assert_contains "$OUT" "its owner record is not a regular file" "FIFO owner record: says why"
  assert_not_contains "$OUT" "ran fifo-claim" "FIFO owner record: the command did not run"
  free_claim
else
  skip "FIFO owner record: this host cannot create a FIFO, so the case cannot run"
fi

# Ownership is decided by the claim's exclusive owner line, not by what `mkdir`
# reports: a `mkdir` that "succeeds" on a path whose owner line already exists must
# not win the claim. The stub reproduces exactly that — it creates the directory and
# plants an owner line naming a live process, then exits 0 — so a wrapper that
# trusted `mkdir`'s status would run its command here.
STUBDIR="$BOX/claim-stub"
mkdir -p "$STUBDIR"
cat > "$STUBDIR/mkdir" <<EOF
#!/bin/bash
$(command -v mkdir) "\$@" || exit \$?
if [ "\${1:-}" = "$CLAIM" ]; then
  printf '%s %s\n' "$$" "2026-01-01T00:00:00Z" > "$CLAIM/owner"
fi
exit 0
EOF
chmod +x "$STUBDIR/mkdir"
free_claim
BEFORE="$(runs)"
OUT="$( (cd "$FIX" && PATH="$STUBDIR:$PATH" bash "$SCRIPT" -- bash "$BOX/count.sh" mkdir-lied) 2>&1 )"; STATUS=$?
assert_eq "3" "$STATUS" \
  "mkdir that claimed success cannot take an owner line that already exists"
assert_contains "$OUT" "cached-suite: a suite is already running" "mkdir lie: refused with the refusal line"
assert_not_contains "$OUT" "ran mkdir-lied" "mkdir lie: the command did not run"
assert_eq "$BEFORE" "$(runs)" "mkdir lie: nothing ran"
assert_file_exists "$CLAIM/owner" "mkdir lie: the existing owner line is left in place"
free_claim

# A claim whose owner is gone is not reclaimed: the run stops and says what to do.
DEAD="$(bash -c 'printf %s $$')"   # a pid that has already exited, not a guessed one
free_claim
BEFORE="$(runs)"
mkdir -p "$CLAIM"
printf '%s 2026-01-01T00:00:00Z\n' "$DEAD" > "$CLAIM/owner"
cp -p "$CLAIM/owner" "$BOX/dead-owner.before"
OWNER_INODE_BEFORE="$(ls -i "$CLAIM/owner" | awk '{print $1}')"
OWNER_MODE_BEFORE="$(ls -ld "$CLAIM/owner" | cut -c1-10)"
OUT="$( (cd "$FIX" && CACHED_SUITE_MAX_WAIT_SECONDS=10800 timeout 10 bash "$SCRIPT" -- bash "$BOX/count.sh" dead-claim) 2>&1)"; STATUS=$?
assert_not_contains "$OUT" "cached-suite: waiting" "dead claim: recovery is immediate"
assert_eq "3" "$STATUS" "dead claim: refused, never reclaimed"
assert_true "dead claim: the refused run left the owner record byte-for-byte unchanged" -- \
  cmp -s "$BOX/dead-owner.before" "$CLAIM/owner"
assert_eq "$OWNER_INODE_BEFORE" "$(ls -i "$CLAIM/owner" | awk '{print $1}')" \
  "dead claim: the refused run did not replace the record (same file)"
assert_eq "$OWNER_MODE_BEFORE" "$(ls -ld "$CLAIM/owner" | cut -c1-10)" \
  "dead claim: the refused run did not replace the record (its mode is unchanged)"
assert_contains "$OUT" "cached-suite: a suite is already running" \
  "dead claim: keeps the line a caller recognises as nothing-ran"
assert_contains "$OUT" "a claim is in the way" "dead claim: headline does not claim a live suite"
assert_contains "$OUT" "and that process is not running" "dead claim: says its owner is gone"
assert_contains "$OUT" "pid $DEAD, since 2026-01-01T00:00:00Z" "dead claim: names the recorded owner"
assert_contains "$OUT" "and that process is not running" "dead claim: says the owner is gone"
assert_contains "$OUT" "pause new suite starts in EVERY worktree that shares this clone" \
  "dead claim: requires the starts to be paused across the clone"
assert_contains "$OUT" "confirm that every suite process AND every wrapper invocation has stopped" \
  "dead claim: requires confirming that nothing is running"
assert_contains "$OUT" "keep the starts paused until" \
  "dead claim: keeps them paused until the claim is gone"
# The reported path is checked on its own, so the diagnostic and the removal
# operand cannot drift apart: both must round-trip to the one claim path.
REPORTED="$(printf '%s\n' "$OUT" | sed -n 's/^cached-suite: the claim is //p')"
assert_eq "$CLAIM" "$(eval printf '%s' "$REPORTED")" \
  "dead claim: the reported claim path is the claim and nothing else"
# Exactly one removal command, and its operand is the claim path as a single word.
RM_LINE="$(printf '%s\n' "$OUT" | sed -n 's/^  rm -rf //p')"
assert_eq "1" "$(printf '%s\n' "$OUT" | grep -c '^  rm -rf ')" \
  "dead claim: prints exactly one removal command"
assert_eq "$CLAIM" "$(eval printf '%s' "$RM_LINE")" \
  "dead claim: the removal command's operand is the claim path and nothing else"
assert_file_exists "$CLAIM/owner" "dead claim: the claim is left intact"
assert_eq "$BEFORE" "$(runs)" "dead claim: nothing ran"

# A directory with no owner line is not yet a claim: the owner line is the decision,
# so the first invocation to create it owns the run — nothing is removed to get
# there, and nothing an owner line names can ever be taken over. Age is irrelevant.
free_claim
mkdir -p "$CLAIM"
touch -t 202001010000 "$CLAIM" 2>/dev/null
assert_true "ownerless claim: the fixture really aged the directory" \
  -- [ -n "$(find "$CLAIM" -maxdepth 1 -mmin +1 2>/dev/null)" ]
OUT="$(cached ownerless)"; STATUS=$?
assert_eq "0" "$STATUS" "ownerless claim: the next run takes it and runs"
assert_contains "$OUT" "ran ownerless" "ownerless claim: the command ran"
assert_file_absent "$CLAIM" "ownerless claim: it is released with the run"

# A blank owner record is indeterminate: the wrapper cannot tell whether a wrapper is
# starting, so it says so and does not decide the claim's fate.
free_claim
mkdir -p "$CLAIM"
printf '\n' > "$CLAIM/owner"
OUT="$(cached blank-owner)"; STATUS=$?
assert_eq "3" "$STATUS" "blank owner record: refused"
assert_contains "$OUT" "its owner record is empty or unreadable" \
  "blank owner record: reported as indeterminate, not as a dead owner"
assert_contains "$OUT" "every wrapper invocation has stopped" \
  "blank owner record: the recovery requires idle wrappers as well as idle commands"
assert_file_exists "$CLAIM/owner" "blank owner record: left intact"

# A record the process cannot read at all is the same indeterminate case. Making it
# unreadable needs a non-root user: the owner of a file can always chmod it back, but
# cannot read it while the mode denies it.
if [ "$(id -u)" != "0" ]; then
  free_claim
  mkdir -p "$CLAIM"
  printf '4242 2026-01-01T00:00:00Z\n' > "$CLAIM/owner"
  chmod 000 "$CLAIM/owner"
  OUT="$(cached unreadable-owner)"; STATUS=$?
  chmod 644 "$CLAIM/owner"
  assert_eq "3" "$STATUS" "unreadable owner record: refused"
  assert_contains "$OUT" "its owner record is empty or unreadable" \
    "unreadable owner record: reported as indeterminate"
  assert_not_contains "$OUT" "Permission denied" \
    "unreadable owner record: the wrapper's own stderr stays clean"
  assert_file_exists "$CLAIM/owner" "unreadable owner record: left intact"
else
  skip "unreadable owner record: this user can always read its own file, so the case cannot run"
fi
free_claim

# An owner record with pid 0 would probe this process's own group, so it is not an
# owner: the claim is abandoned, and the recovery is shown.
free_claim
mkdir -p "$CLAIM"
printf '0 2026-01-01T00:00:00Z\n' > "$CLAIM/owner"
OUT="$(cached zero-pid)"; STATUS=$?
assert_eq "3" "$STATUS" "pid 0 in the owner record: refused as abandoned"
assert_contains "$OUT" "its owner record is empty or unreadable" \
  "pid 0: never probed as a live owner"
assert_contains "$OUT" "rm -rf " "pid 0: the recovery instructions are shown"
assert_file_exists "$CLAIM/owner" "pid 0: the claim is left intact"

# A claim path that is a symlink nobody can follow is still a claim on disk: the
# wrapper describes it, offers the recovery, and leaves the link alone.
free_claim
if ln -s "$BOX/no-such-target" "$CLAIM" 2>/dev/null && [ -L "$CLAIM" ]; then
  OUT="$(cached dangling-claim)"; STATUS=$?
  assert_eq "3" "$STATUS" "dangling claim: refused"
  assert_contains "$OUT" "it is a symlink, which this script never follows" \
    "dangling claim: describes what it found"
  assert_contains "$OUT" "rm -rf " "dangling claim: the recovery instructions are shown"
  assert_true "dangling claim: the link is left intact" -- [ -L "$CLAIM" ]
else
  rm -rf "$CLAIM"
  skip "dangling claim: this host cannot create a genuinely dangling symlink"
fi
free_claim

# A failed acquisition whose claim is not on disk: the wrapper cannot tell a holder
# that released normally from a `mkdir` that failed for its own reason, so it is a
# refusal — nothing ran — and it prints no cleanup command, because there is no
# claim. The failure is a real one: a `mkdir` stub on PATH fails for this one path
# and delegates everything else, so the wrapper's own branch runs.
STUBDIR="$BOX/mkdir-stub"
mkdir -p "$STUBDIR"
cat > "$STUBDIR/mkdir" <<EOF
#!/bin/bash
if [ "\${1:-}" = "$CLAIM" ]; then
  printf 'mkdir: cannot create directory %s: Input/output error\n' "\$1" >&2
  exit 1
fi
exec $(command -v mkdir) "\$@"
EOF
chmod +x "$STUBDIR/mkdir"
free_claim
OUT="$( (cd "$FIX" && PATH="$STUBDIR:$PATH" bash "$SCRIPT" -- bash "$BOX/count.sh" absent-claim) 2>&1 )"; STATUS=$?
assert_eq "3" "$STATUS" "absent claim: a refusal, so the checkpoint records no verification"
assert_contains "$OUT" "cached-suite: a suite is already running" \
  "absent claim: keeps the line a caller recognises"
assert_contains "$OUT" "(the claim was gone before it could be inspected)" \
  "absent claim: says truthfully that it could not be inspected"
assert_contains "$OUT" "Input/output error" "absent claim: passes mkdir's own diagnostic through"
assert_not_contains "$OUT" "rm -rf" "absent claim: no cleanup command for a path that is not there"
assert_not_contains "$OUT" "ran absent-claim" "absent claim: the command did not run"
assert_file_absent "$CLAIM" "absent claim: the path is still absent afterwards"

# A file where the claim should be is not a claim this script made.
free_claim
printf 'not a lock\n' > "$CLAIM"
OUT="$(cached odd-claim)"; STATUS=$?
assert_eq "3" "$STATUS" "a non-directory claim: refused"
assert_contains "$OUT" "it is not a directory this script created" "a non-directory claim: says so"
assert_file_exists "$CLAIM" "a non-directory claim: left intact"

# A checkout whose path holds a space: the diagnostic still names exactly one claim
# path, and the printed command's operand is that one path — checked in a
# disposable fixture by reading the rendering back, never by running it.
SPACED="$BOX/with space'and quote/repo"
# A copy of the library's fixture repository, at a path holding a space and a quote:
# the invariant in tests/test-lib.sh keeps repository creation inside the library, so
# this case reuses the library's repository instead of making its own.
mkdir -p "${SPACED%/*}"
cp -r "$FIX/." "$SPACED/" || fail "spaced checkout: the fixture copy failed"
# The claim this case writes and clears is derived from the copy's own `.git`, never
# from Git discovery: if the copy left an empty directory, discovery would climb to the
# enclosing repository and a recursive delete would then remove *this clone's* claim.
# Git is asked to confirm the copied repository's directory instead of choosing it.
assert_eq "$SPACED/.git" \
  "$(git -C "$SPACED" rev-parse --path-format=absolute --git-common-dir)" \
  "space-and-quote checkout: git resolves the copy's own repository directory"
SPACED_CLAIM="$SPACED/.git/cached-suite/lock"
SPACED_DEAD="$(bash -c 'printf %s $$')"
rm -rf "$SPACED/.git/cached-suite"
mkdir -p "$SPACED_CLAIM"
printf '%s 2026-01-01T00:00:00Z\n' "$SPACED_DEAD" > "$SPACED_CLAIM/owner"
OUT="$( (cd "$SPACED" && bash "$SCRIPT" -- true) 2>&1 )"; STATUS=$?
assert_eq "3" "$STATUS" "spaced checkout: the abandoned claim is refused"
assert_eq "1" "$(printf '%s\n' "$OUT" | grep -c '^  rm -rf ')" \
  "space-and-quote checkout: exactly one removal command is printed"
SPACED_RM="$(printf '%s\n' "$OUT" | sed -n 's/^  rm -rf //p')"
assert_eq "$SPACED_CLAIM" "$(eval printf '%s' "$SPACED_RM")" \
  "space-and-quote checkout: the printed operand is the claim path and nothing else"
SPACED_REPORTED="$(printf '%s\n' "$OUT" | sed -n 's/^cached-suite: the claim is //p')"
assert_eq "$SPACED_CLAIM" "$(eval printf '%s' "$SPACED_REPORTED")" \
  "space-and-quote checkout: the reported claim path is the claim and nothing else"
assert_file_exists "$SPACED_CLAIM/owner" "space-and-quote checkout: the claim is left intact"

# Cleanup is the owner's alone: a claim written by this invocation goes, one that
# merely names this pid must not be touched by anything else.
free_claim
OUT="$(cached owner-cleanup)"; STATUS=$?
assert_eq "0" "$STATUS" "owner cleanup: the command runs"
assert_contains "$OUT" "ran owner-cleanup" "owner cleanup: the command ran"
assert_file_absent "$CLAIM" "owner cleanup: the claim is gone after a green run"
OUT="$(cached fail)"; STATUS=$?
assert_eq "1" "$STATUS" "owner cleanup: a failing command's status passes through"
assert_file_absent "$CLAIM" "owner cleanup: the claim is gone after a failure too"
(cd "$FIX" && bash "$SCRIPT" -- : >/dev/null 2>&1)
assert_file_absent "$CLAIM" "owner cleanup: a bare success leaves no claim"

finish
