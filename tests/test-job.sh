#!/bin/bash
# tests/test-job.sh — .agents/skills/build/scripts/job.py
# (specs/resolve-each-wait-once.md AC1-AC3): three synthetic hosts wait on a
# job by the path each offers; a job resolves to one outcome however often and
# whenever it is read; cancel and a deadline record one outcome a late
# completion does not change; only `passed` exits 0.
. "$(dirname "$0")/lib.sh"

PY="$TEST_PYTHON"   # resolved once in tests/lib.sh
SCRIPT="$(under_test .agents/skills/build/scripts/job.py)"
BOX="$(fixture_dir)"
FIX="$(fixture_repo)"
git -C "$FIX" -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q --allow-empty -m init

# A stand-in job: sleeps for its first argument, then exits with its second.
cat > "$BOX/work.sh" <<'EOF'
sleep "$1"
printf 'work done\n'
exit "${2:-0}"
EOF
WAITS="$BOX/waits"
job() { (cd "$FIX" && "$PY" "$SCRIPT" "$@"); }
# A host's wait call is counted, so a path's turn cost is observable.
host_wait() { printf 'x\n' >> "$WAITS"; run job wait "$@"; }
waits() { [ -f "$WAITS" ] && wc -l < "$WAITS" | tr -d ' ' || printf '0'; }
start() { job start "$@"; }
# running <pid>: the process exists and is not a zombie nobody reaped (a
# container whose PID 1 is no init keeps those).
running() {
  kill -0 "$1" 2>/dev/null || return 1
  [ -r "/proc/$1/stat" ] || return 0
  [ "$(sed 's/.*) //' "/proc/$1/stat" | cut -d' ' -f1)" != "Z" ]
}

begin_case "path 1: a notifying host makes no record"
# The host's notification is the background task's own exit: it launches the
# command itself (spec D2), so no record is made and nothing is waited on.
STORE="$(git -C "$FIX" rev-parse --path-format=absolute --git-common-dir)/jplugin-jobs"
(cd "$FIX" && bash "$BOX/work.sh" 0.2 0) > "$BOX/notified.out" 2>&1 &
wait $!; NOTIFIED=$?
assert_eq "0" "$NOTIFIED" "path 1: the notification carries the command's exit status"
assert_false "path 1: the store holds no record" -- test -e "$STORE"
end_case

begin_case "path 2: a blocking host makes one wait call"
: > "$WAITS"
ID="$(start -- bash "$BOX/work.sh" 0.5 0)"
host_wait "$ID" --for 30
assert_exit 0 "path 2: the one wait returns passed"
assert_contains "$output" "job: $ID passed exit=0" "path 2: the outcome line names the id"
assert_eq "1" "$(waits)" "path 2: exactly one wait call"
end_case

begin_case "path 3: a backoff host's short waits end on the outcome"
: > "$WAITS"
ID="$(start --deadline 30 -- bash "$BOX/work.sh" 1.5 1)"
for _ in 1 2 3 4 5 6 7 8 9 10; do
  host_wait "$ID" --for 0.5
  [ "$status" -ne 5 ] && break
  assert_eq "job: $ID pending exit=- log=$STORE/$ID/log" "$output" "path 3: a short wait prints the pending line"
done
assert_exit 1 "path 3: the waits end on failed"
assert_contains "$output" "work done" "path 3: a non-passing outcome prints the log tail"
CALLS="$(waits)"
assert_true "path 3: more than one short wait, bounded ($CALLS)" -- test "$CALLS" -ge 2 -a "$CALLS" -le 10
ID="$(start --deadline 1 -- bash "$BOX/work.sh" 30 0)"
for _ in 1 2 3 4 5 6 7 8 9 10; do
  host_wait "$ID" --for 0.5
  [ "$status" -ne 5 ] && break
done
assert_exit 4 "path 3: the deadline ends the short waits"
assert_contains "$output" "job: $ID timeout" "path 3: on timeout"
end_case

begin_case "one outcome per id"
DONE="$(start -- bash "$BOX/work.sh" 0 0)"
OTHER="$(start -- bash "$BOX/work.sh" 0 7)"
sleep 1   # both complete before anyone waits
run job wait "$DONE" --for 0
assert_exit 0 "completed before the first wait: the outcome is returned at once"
FIRST="$output"
run job wait "$DONE" --for 0
assert_eq "$FIRST" "$output" "a second wait of the same id prints the same outcome"
run job wait "$OTHER" --for 5
assert_exit 1 "another job's id gives its own outcome, not the first job's"
assert_contains "$output" "job: $OTHER failed exit=7" "the other id's outcome names its own exit"
assert_refused 2 "unknown id" -- job wait 20990101T000000Z-1-abcdef --for 0
assert_refused 2 "invalid id" -- job wait ../cached-suite --for 0
assert_refused 2 "invalid id" -- job cancel "$DONE/../x"

WT="$BOX/worktree"
git -C "$FIX" worktree add -q --detach "$WT"
run bash -c 'cd "$1" && "$2" "$3" wait "$4" --for 0' _ "$WT" "$PY" "$SCRIPT" "$DONE"
assert_eq "$FIRST" "$output" "another worktree of the repository reads the same outcome"

ID="$(start -- bash "$BOX/work.sh" 30 0)"
sleep 0.5
kill -9 "$(cat "$STORE/$ID/runner.pid")"
sleep 0.2
run job wait "$ID" --for 5
assert_exit 3 "a runner that died before recording resolves to not-run"
assert_contains "$output" "job: $ID not-run exit=-" "the dead runner's outcome line"
sleep 0.5
assert_false "resolving a dead runner stops its orphaned command" -- running "$(cat "$STORE/$ID/child.pid")"

PLAIN="$(fixture_dir)"
ID="$(cd "$PLAIN" && GIT_CEILING_DIRECTORIES="$PLAIN" "$PY" "$SCRIPT" start -- true)"
run bash -c 'cd "$1" && GIT_CEILING_DIRECTORIES="$1" "$2" "$3" wait "$4" --for 10' _ "$PLAIN" "$PY" "$SCRIPT" "$ID"
assert_exit 0 "outside a git repository the job still resolves"
TMP_STORE="$("$PY" -c 'import tempfile; print(tempfile.gettempdir())')/jplugin-jobs"
assert_true "outside a git repository the record is under the system temp directory" -- test -d "$TMP_STORE/$ID"
rm -rf "${TMP_STORE:?}/$ID"

OLD="$STORE/20200101T000000Z-1-000000"
mkdir -p "$OLD" && printf '{}' > "$OLD/job.json" && printf '{"outcome": "passed", "exit": 0}' > "$OLD/outcome"
touch -t 202001010000 "$OLD/outcome"
start -- true > /dev/null
assert_false "start removes a resolved record older than seven days" -- test -e "$OLD"
end_case

begin_case "cancel and deadline are final"
ID="$(start -- bash "$BOX/work.sh" 30 0)"
sleep 0.5
run job cancel "$ID"
assert_contains "$output" "job: $ID cancelled" "cancel records cancelled"
run job wait "$ID" --for 5
assert_exit 4 "a cancelled job exits 4, never 0"
sleep 0.5
assert_false "cancel stopped the command" -- running "$(cat "$STORE/$ID/child.pid")"
OUT="$(job wait "$ID" --for 0 2>"$BOX/err")"
assert_contains "$OUT" "job: $ID cancelled" "the late end of the killed command does not change the outcome"
assert_contains "$(cat "$BOX/err")" "late failed ignored" "the cancelled command's late end is noted on stderr"
run job cancel "$ID"
assert_contains "$output" "already cancelled" "a second cancel reports the recorded outcome"

ID="$(start --deadline 1 -- bash "$BOX/work.sh" 30 0)"
run job wait "$ID" --for 10
assert_exit 4 "a passed deadline exits 4"
assert_contains "$output" "job: $ID timeout" "the deadline records timeout"
sleep 0.5
assert_false "the deadline stopped the command" -- running "$(cat "$STORE/$ID/child.pid")"
sleep 0.5   # the killed command's own end lands after the outcome
OUT="$(job wait "$ID" --for 0 2>"$BOX/err")"
assert_contains "$OUT" "job: $ID timeout" "the outcome stays timeout on a later read"
assert_contains "$(cat "$BOX/err")" "late failed ignored" "the late completion's note goes to stderr"
assert_not_contains "$OUT" "late failed ignored" "the note is not on stdout"

ID="$(start -- bash "$BOX/work.sh" 0 3)"
run job wait "$ID" --for 10
assert_exit 3 "a command exit of 3 is not-run"
assert_contains "$output" "job: $ID not-run exit=3" "exit 3 records not-run, never failed"

ID="$(start -- "$BOX/no-such-command")"
run job wait "$ID" --for 10
assert_exit 3 "a command that cannot start is not-run"
end_case

finish
