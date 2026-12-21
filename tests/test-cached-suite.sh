#!/bin/bash
# tests/test-cached-suite.sh — .agents/skills/build/scripts/cached-suite.sh
# (specs/fewer-full-suite-runs.md AC 1 and 2): a green run of a command on a
# working tree is recorded and reused; a red run, an edited or added file, or a
# different command runs again; one run holds the lock at a time, the others
# queue, and a lock whose holder died is taken over.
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
OUT="$( (cd "$FIX" && TEST_IN_DOCKER=1 TEST_PYTHON="$BOX/py-a" bash "$SCRIPT" -- bash "$BOX/count.sh" env) 2>&1)"
assert_contains "$OUT" "ran env" "environment: a run handed to Docker is not a reuse of a host run"

# --- lock (AC 2): one run at a time, a dead holder is taken over ------------
cat > "$BOX/slow.sh" <<'EOF'
printf 'started\n' >> "$BOX/starts-$1"
: > "$BOX/started-$1"
i=0
while [ ! -f "$BOX/release-$1" ] && [ "$i" -lt 600 ]; do sleep 0.1; i=$((i + 1)); done
EOF
export BOX
CLAIM="$COMMON/cached-suite/lock"
free_claim() { rm -rf "$CLAIM"; }
bounded() {  # bounded <path> — up to 30 s for a background run to reach a state
  local i=0
  while [ ! -e "$1" ] && [ "$i" -lt 300 ]; do sleep 0.1; i=$((i + 1)); done
  [ -e "$1" ]
}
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

# Two waiters behind one holder: each release admits exactly one of them.
export CACHED_SUITE_MAX_WAIT_SECONDS=25
free_claim
launch holder; HOLDER=$SUITE_PID
bounded "$BOX/started-holder" || fail "queue: holder did not start"
launch waiter-a; WAITER_A=$SUITE_PID
launch waiter-b; WAITER_B=$SUITE_PID
for tag in waiter-a waiter-b; do
  assert_true "queue: $tag names the running holder" -- \
    await_log "$tag" "cached-suite: waiting for the running suite ($HOLDER "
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
done
assert_file_absent "$CLAIM" "queue: the last run releases the lock"

# A holder that outlives the wait: exit 3, nothing ran, the lock is left alone.
free_claim
launch long; LONG=$SUITE_PID
bounded "$BOX/started-long" || fail "timeout: holder did not start"
OUT="$( (cd "$FIX" && CACHED_SUITE_MAX_WAIT_SECONDS=1 bash "$SCRIPT" -- bash "$BOX/count.sh" too-late) 2>&1)"; STATUS=$?
assert_eq "3" "$STATUS" "timeout: a run that waited out the limit exits 3"
assert_contains "$OUT" "cached-suite: a suite is already running ($LONG " "timeout: the refusal names the holder"
assert_not_contains "$OUT" "ran too-late" "timeout: nothing ran"
assert_file_exists "$CLAIM/owner" "timeout: the holder's lock is untouched"
: > "$BOX/release-long"
wait "$LONG"

# A holder that died without releasing: the next run takes the lock over.
free_claim
DEAD="$(bash -c 'printf %s $$')"
mkdir -p "$CLAIM"
printf '%s 2026-01-01T00:00:00Z\n' "$DEAD" > "$CLAIM/owner"
OUT="$(cached after-crash)"; STATUS=$?
assert_eq "0" "$STATUS" "dead holder: the run goes ahead"
assert_contains "$OUT" "cached-suite: took over the lock of pid $DEAD, which is no longer running" \
  "dead holder: the takeover is reported"
assert_contains "$OUT" "ran after-crash" "dead holder: the command ran"
assert_file_absent "$CLAIM" "dead holder: the lock is released afterwards"

# An owner record still being written reads as a live holder, never as dead.
free_claim
mkdir -p "$CLAIM"
OUT="$( (cd "$FIX" && CACHED_SUITE_MAX_WAIT_SECONDS=0 bash "$SCRIPT" -- bash "$BOX/count.sh" mid-write) 2>&1)"; STATUS=$?
assert_eq "3" "$STATUS" "unwritten owner: the run does not take the lock"
assert_not_contains "$OUT" "ran mid-write" "unwritten owner: nothing ran"
assert_file_exists "$CLAIM" "unwritten owner: the lock is left in place"
free_claim

# A mkdir that reports success on an existing lock (#415) does not make a
# second owner: ownership is the exclusive write of the owner record.
mkdir -p "$BOX/liebin" "$CLAIM"
printf '#!/bin/sh\n/bin/mkdir -p "$@"\n' > "$BOX/liebin/mkdir"
chmod +x "$BOX/liebin/mkdir"
printf '%s 2026-01-01T00:00:00Z\n' "$$" > "$CLAIM/owner"
OUT="$( (cd "$FIX" && PATH="$BOX/liebin:$PATH" CACHED_SUITE_MAX_WAIT_SECONDS=0 bash "$SCRIPT" -- bash "$BOX/count.sh" mkdir-lie) 2>&1)"; STATUS=$?
assert_eq "3" "$STATUS" "mkdir lie: the second contender does not take the lock"
assert_not_contains "$OUT" "ran mkdir-lie" "mkdir lie: nothing ran"
assert_file_contains "$CLAIM/owner" "$$ 2026-01-01" "mkdir lie: the holder's record is untouched"
free_claim

# Release removes only this run's own record.
OUT="$(cached owner-cleanup)"; STATUS=$?
assert_eq "0" "$STATUS" "owner cleanup: the command runs"
assert_file_absent "$CLAIM" "owner cleanup: the lock is gone after a green run"
OUT="$(cached fail)"; STATUS=$?
assert_eq "1" "$STATUS" "owner cleanup: a failing command's status passes through"
assert_file_absent "$CLAIM" "owner cleanup: the lock is gone after a failure too"
printf 'mkdir -p "%s" && printf "999999 2026-01-01T00:00:00Z\\n" > "%s/owner"\n' "$CLAIM" "$CLAIM" > "$BOX/steal.sh"
rm -rf "$CLAIM"
(cd "$FIX" && bash "$SCRIPT" -- bash -c 'rm -rf "$1" && bash "$2"' _ "$CLAIM" "$BOX/steal.sh" >/dev/null 2>&1)
assert_file_contains "$CLAIM/owner" "999999 " "owner cleanup: a lock another run took meanwhile is not removed"
free_claim

finish
