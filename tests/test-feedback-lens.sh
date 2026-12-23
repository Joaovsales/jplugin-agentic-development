#!/bin/bash
# tests/test-feedback-lens.sh — /quality-gate's feedback lens (specs/feedback-lens.md).
#
# The lens asks what a touched tool, command or hook returns to the agent. Its
# probe is what makes a finding reproducible, so the proof is behavioural: on
# each of the four paths the probe fires on the uninformative fixture, stays
# quiet on its informative twin, and refuses to judge a path it never reached.
. "$(dirname "$0")/lib.sh"

GATE="$(under_test .agents/skills/quality-gate)"
PROBE="$GATE/scripts/feedback-probe.py"
SEED="$(under_test tests/fixtures/feedback-lens)"
PY="$TEST_PYTHON"
BOX="$(fixture_dir)"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$BOX" || exit 1

begin_case success
for tool in uninformative informative; do printf 'name: demo\nretries: 3\n' > "$tool.txt"; done
run "$PY" "$PROBE" success --changes uninformative.txt -- "$PY" "$SEED/uninformative.py" edit uninformative.txt 3 5
assert_exit 1 "success: a bare 'success' fires"
assert_contains "$output" "FIRES success" "success: the verdict line says so"
assert_contains "$output" "retries: 5" "success: the finding quotes the changed line the return left out"
run "$PY" "$PROBE" success --changes informative.txt -- "$PY" "$SEED/informative.py" edit informative.txt 3 5
assert_exit 0 "success: a return carrying the diff is quiet"
run "$PY" "$PROBE" success --changes informative.txt -- "$PY" "$SEED/informative.py" edit informative.txt absent x
assert_exit 2 "success: a command that changed nothing is not judged"
assert_contains "$output" "NOT JUDGED success" "success: an unreached path is never reported quiet"
run "$PY" "$PROBE" success --changes informative.txt -- "$PY" -c 'open("informative.txt", "w").write("5\n"); print("wrote 15 bytes in 25 ms, 15")'
assert_exit 1 "success: a changed line found only inside a longer word does not count as shown"
# A hook answers in JSON, where a newline is the two characters \\n.
HOOK='import json, sys; open("hook.txt", "a").write("added: %s\n" % sys.argv[1]); print(json.dumps({"hookSpecificOutput": {"additionalContext": sys.argv[2]}}))'
run "$PY" "$PROBE" success --changes hook.txt -- "$PY" -c "$HOOK" one "$(printf '+added: one\nready')"
assert_exit 0 "success: a diff inside a hook's JSON reply is read"
run "$PY" "$PROBE" success --changes hook.txt -- "$PY" -c "$HOOK" two "saved"
assert_exit 1 "success: a hook's JSON reply without the diff fires"
run "$PY" "$PROBE" success --changes hook.txt -- "$PY" -c "import sys; print('note', file=sys.stderr, flush=True); $HOOK" three "$(printf '+added: three\nready')"
assert_exit 0 "success: a log line beside a hook's JSON reply does not hide the diff in it"
run env PYTHONIOENCODING=cp1252 "$PY" "$PROBE" success --changes mark.txt -- "$PY" -c 'import sys; open("mark.txt", "w").write("done"); sys.stdout.buffer.write(b"\xe2\x9c\x93 done\n")'
assert_exit 0 "success: a return the console code page cannot encode keeps its verdict"

begin_case truncation
for i in $(seq 1 40); do echo "step $i ok"; done > full.log
echo "ERROR: missing key 'region'" >> full.log
run "$PY" "$PROBE" truncation --full full.log -- "$PY" "$SEED/uninformative.py" log full.log
assert_exit 1 "truncation: a return that kept the head and lost the end fires"
assert_contains "$output" "ERROR: missing key 'region'" "truncation: the finding quotes the lost last line"
run "$PY" "$PROBE" truncation --full full.log -- "$PY" "$SEED/informative.py" log full.log
assert_exit 0 "truncation: a return that cut the head and kept the end is quiet"
run "$PY" "$PROBE" truncation --full full.log -- "$PY" -c 'print(open("full.log").read())'
assert_exit 2 "truncation: an output that was never cut is not judged"
run "$PY" "$PROBE" truncation --full full.log -- "$PY" -c 'print(open("full.log").read().splitlines()[-1])'
assert_exit 0 "truncation: the last line alone is enough when it occurs only once"
{ seq 1 40; for i in $(seq 1 30); do echo 'retry: connection refused'; done; } > repeat.log
run "$PY" "$PROBE" truncation --full repeat.log -- "$PY" -c 'print("\n".join(open("repeat.log").read().splitlines()[-20:]))'
assert_exit 2 "truncation: an output whose last lines repeat has no end to look for, so it is not judged"
assert_contains "$output" "repeat" "truncation: the refusal says what to change"
{ echo '{'; for i in $(seq 1 12); do printf '{\n"step": %s\n}\n' "$i"; done; echo '"error": "missing region"'; echo '}'; } > braces.log
run "$PY" "$PROBE" truncation --full braces.log -- "$PY" "$SEED/uninformative.py" log braces.log
assert_exit 1 "truncation: a last line that also occurs near the start does not hide a lost end"
run "$PY" "$PROBE" truncation --full braces.log -- "$PY" "$SEED/informative.py" log braces.log
assert_exit 0 "truncation: the same output with its end kept is quiet"

begin_case timeout
free_port() { "$PY" -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])'; }
PORT="$(free_port)"
run "$PY" "$PROBE" timeout --port "$PORT" -- "$PY" "$SEED/uninformative.py" serve "$SEED/server.py" "$PORT" stop
assert_exit 1 "timeout: killing the server the agent started fires"
assert_contains "$output" "port $PORT" "timeout: the finding names the port that went dark"
PORT="$(free_port)"
run "$PY" "$PROBE" timeout --port "$PORT" -- "$PY" "$SEED/informative.py" serve "$SEED/server.py" "$PORT" stop
assert_exit 0 "timeout: a server that outlives the timeout is quiet, and its open stdout does not hang the probe"
run "$PY" "$PROBE" timeout --port "$PORT" -- "$PY" -c 'pass'
assert_exit 2 "timeout: a command that finished normally is not judged, though a server is up"
: > stop
run "$PY" "$PROBE" timeout --port "$(free_port)" -- "$PY" -c 'raise SystemExit(124)'
assert_exit 2 "timeout: a port that never answered is not judged"
run "$PY" "$PROBE" timeout --port "$(free_port)" --limit 1 -- "$PY" -c 'import time; time.sleep(30)'
assert_exit 2 "limit: a command that outlasts the probe's own limit is not judged"
assert_contains "$output" "--limit" "limit: the refusal names the option that raises it"

begin_case wrong-argument
run "$PY" "$PROBE" wrong-argument --argument mode --accepts fast safe -- "$PY" "$SEED/uninformative.py" mode turbo
assert_exit 1 "wrong argument: an error naming neither the argument nor its values fires"
assert_contains "$output" "mode, fast, safe" "wrong argument: the finding lists what the error left out"
run "$PY" "$PROBE" wrong-argument --argument mode --accepts fast safe -- "$PY" "$SEED/informative.py" mode turbo
assert_exit 0 "wrong argument: an error naming both is quiet"
run "$PY" "$PROBE" wrong-argument --argument mode --accepts fast safe -- "$PY" -c 'import json, sys; print(json.dumps({"error": "bad call\nmode must be one of:\nfast\nsafe"})); sys.exit(2)'
assert_exit 0 "wrong argument: a refusal inside a JSON reply is read"
run "$PY" "$PROBE" wrong-argument --argument mode --accepts fast safe -- "$PY" "$SEED/informative.py" mode fast
assert_exit 2 "wrong argument: a call the tool accepted in silence is not judged"

# The probe is held to its own lens.
begin_case own-returns
run "$PY" "$PROBE" wrong-argument --argument path --accepts success truncation timeout wrong-argument -- "$PY" "$PROBE" bogus
assert_exit 0 "own returns: the probe's error for an unknown path names the argument and the four paths"
run "$PY" "$PROBE" success --changes x
assert_exit 2 "own returns: a call with no command is refused"
assert_contains "$output" "-- <command>" "own returns: the refusal shows where the command goes"
run "$PY" "$PROBE" success --changes x -- no-such-command-here
assert_exit 2 "own returns: a command that cannot start is not judged"
assert_not_contains "$output" "Traceback" "own returns: it prints no traceback"

# Every place that states the lens list agrees with the one the receipt enforces.
begin_case wiring
LENSES="$("$PY" -c 'import sys; sys.path.insert(0, sys.argv[1]); import review_evidence as r; print(" ".join(r.LENSES))' "$GATE/scripts")"
assert_contains " $LENSES " " feedback " "wiring: the receipt requires a feedback line"
for lens in $LENSES; do
  assert_file_exists "$GATE/references/lens-$lens.md" "wiring: lens $lens has its file"
  assert_file_contains "$GATE/SKILL.md" "lens-$lens.md" "wiring: the dispatch names lens-$lens.md"
  assert_file_matches "$GATE/SKILL.md" "^$lens: " "wiring: SKILL.md's output contract has a $lens line"
  assert_file_contains "$GATE/SKILL.md" "$lens: [" "wiring: SKILL.md's report has a $lens slot"
  assert_file_matches "$GATE/references/reviewer.md" "^$lens: " "wiring: the reviewer's brief has a $lens line"
  assert_file_contains "$GATE/references/reviewer.md" "\`$lens\`" "wiring: the reviewer's brief lists $lens"
done
assert_eq "$(printf '%s\n' $LENSES | wc -l | tr -d ' ')" "$(ls "$GATE"/references/lens-*.md | wc -l | tr -d ' ')" \
  "wiring: no lens file is left out of the set"
stale="$(cd "$REPO" && git grep -nE 'five lens' -- AGENTS.md README.md .agents || true)"
assert_eq "" "$stale" "wiring: nothing that ships still counts five lenses"
end_case

finish
