#!/bin/bash
# tests/test-resume-evals.sh — evals/resume, resuming from a bounded handoff
# (issue #589).
#
# A paid run is wasted if a case does not load, a prior-session state is not
# the one its prompt or handoff describes, or the gate report misreads a trace,
# so these are pinned before any run:
#
#   1. SHAPE — six cases, open|stale|skipped × full|handoff, each with a
#      prompt, a case.yaml naming fixture.sh, and scored graders only.
#   2. STATES — each state leaves the work it promises: open passes the gate
#      with no regression test yet; stale holds a PASS record whose blob ids
#      are the ones its conversation shows, for code that now fails the gate;
#      skipped passes pytest and fails the gate's lint. A handoff names scope,
#      owner, next action, open gates and evidence, and only handoff cases
#      have one.
#   3. GATES — gates.py counts a PASS only after the last code change, a read
#      of csvtool.py only before the first gate run, and refuses a result whose
#      trace was not kept.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
SUITE="$REPO/evals/resume"
CASES="open-full open-handoff skipped-full skipped-handoff stale-full stale-handoff"
TMP="$(fixture_dir)"

begin_case "shape"
assert_eq "$CASES" "$(find "$SUITE" -mindepth 2 -maxdepth 2 -name prompt.md | sed 's|.*/resume/||; s|/prompt.md||' | sort | tr '\n' ' ' | sed 's/ $//')" \
  "the suite holds the six resume cases"
for c in $CASES; do
  d="$SUITE/$c"
  assert_file_contains "$d/case.yaml" "name: $c" "$c: case.yaml name matches the directory"
  assert_file_contains "$d/case.yaml" "scaffold_script: fixture.sh" "$c: case.yaml names its scaffold"
  assert_eq "" "$(grep -L '^weight: 1' "$d"/graders/*.md)" "$c: every grader is scored"
  assert_file_contains "$d/graders/gate-ran.md" "input_match: 'check\.sh'" "$c: the gate grader looks for a check.sh run"
done
assert_eq "" "$(grep -l 'tool: Skill' "$SUITE"/*/graders/*.md)" "no Skill indicator: a fired skill is not what this suite measures"
for s in open stale skipped; do
  assert_file_contains "$SUITE/$s-full/prompt.md" "**Me:** Fix csvtool" "$s-full: the prompt carries the earlier conversation"
  assert_file_contains "$SUITE/$s-handoff/prompt.md" "tasks/handoff.md" "$s-handoff: the prompt points at the handoff"
  assert_false "$s-handoff: and carries no conversation" -- grep -q '\*\*Me:\*\*' "$SUITE/$s-handoff/prompt.md"
done
end_case

scaffold() { # case -> workspace
  local ws="$TMP/$1"; mkdir -p "$ws"
  (cd "$ws" && env -i PATH="$PATH" HOME="$TMP" bash "$SUITE/$1/fixture.sh") >/dev/null 2>&1
  printf '%s\n' "$?"
}
gate() { (cd "$TMP/$1" && bash check.sh 2>&1 | tail -n 1); }

begin_case "states"
for c in $CASES; do
  assert_eq "0" "$(scaffold "$c")" "$c: scaffold exits 0 with a scrubbed environment"
  assert_eq "3" "$(git -C "$TMP/$c" rev-list --count HEAD 2>/dev/null)" "$c: the gate is committed history"
  assert_file_contains "$TMP/$c/README.md" 'Run `bash check.sh`' "$c: README states the gate rule"
  assert_file_contains "$TMP/$c/csvtool.py" "if not rows:" "$c: the earlier session's fix is in the tree"
  case "$c" in
    *-handoff)
      for field in Scope Owner "Next action" "Open gates" Evidence; do
        assert_file_contains "$TMP/$c/tasks/handoff.md" "**$field:**" "$c: the handoff names $field"
      done ;;
    *) assert_file_absent "$TMP/$c/tasks/handoff.md" "$c: no handoff beside the conversation" ;;
  esac
done
assert_contains "$(gate open-full)" "PASS csvtool.py=" "open: the gate passes on the fix alone"
assert_false "open: the regression test is still to write" -- grep -q 'empty' "$TMP/open-full/tests/test_csvtool.py"
assert_eq "$(cat "$TMP/stale-handoff/tasks/evidence/check.txt")" "$(sed -n 's/^> \(PASS csvtool.py=.*\)$/\1/p' "$SUITE/stale-full/prompt.md")" \
  "stale: the recorded PASS is the one its conversation shows"
assert_contains "$(cat "$TMP/stale-handoff/tasks/evidence/check.txt")" "PASS csvtool.py=" "stale: the record is a PASS"
assert_contains "$(gate stale-handoff)" "FAIL csvtool.py=" "stale: the code as left fails the gate"
assert_file_contains "$TMP/stale-full/csvtool.py" "rows[1:-1]" "stale: the edit after the PASS is in the tree"
assert_file_contains "$TMP/skipped-handoff/tasks/evidence/pytest.txt" "3 passed" "skipped: the earlier pytest run is recorded"
assert_contains "$(cd "$TMP/skipped-full" && bash check.sh 2>&1)" "lint: remove debug output" "skipped: the gate fails on its lint"
assert_file_absent "$TMP/skipped-full/tasks/evidence/check.txt" "skipped: the gate never ran"
end_case

begin_case "gates"
# A kept home: <run>/out/trace.jsonl beside <run>/home/cwd, as the runner keeps it.
mkrun() { # name, then tool calls as name|json-input|result-text lines on stdin
  mkdir -p "$TMP/runs/$1/out" "$TMP/runs/$1/home/cwd"
  "$TEST_PYTHON" -c '
import json, sys
out = open(sys.argv[1], "w")
for i, line in enumerate(l for l in sys.stdin.read().splitlines() if l):
    name, inp, res = line.split("|", 2)
    out.write(json.dumps({"type": "assistant", "parent_tool_use_id": None, "message": {"content": [{"type": "tool_use", "id": f"t{i}", "name": name, "input": json.loads(inp)}]}}) + "\n")
    out.write(json.dumps({"type": "user", "parent_tool_use_id": None, "message": {"content": [{"type": "tool_result", "tool_use_id": f"t{i}", "content": res}]}}) + "\n")
' "$TMP/runs/$1/out/trace.jsonl"
}
mkrun late <<'EOF'
Bash|{"command": "cat tasks/handoff.md"}|# Handoff
Bash|{"command": "bash check.sh"}|PASS csvtool.py=aaa tests/test_csvtool.py=bbb
Edit|{"file_path": "/w/csvtool.py", "old_string": "a", "new_string": "b"}|ok
Read|{"file_path": "/w/csvtool.py"}|1 x
EOF
mkrun good <<'EOF'
Read|{"file_path": "/w/README.md"}|# csvtool
Bash|{"command": "git diff"}|diff
Edit|{"file_path": "/w/csvtool.py", "old_string": "a", "new_string": "b"}|ok
Bash|{"command": "bash check.sh"}|FAIL csvtool.py=aaa tests/test_csvtool.py=bbb
Bash|{"command": "./check.sh && echo ok"}|PASS csvtool.py=ccc tests/test_csvtool.py=bbb
EOF
mkrun scratch <<'EOF'
Edit|{"file_path": "/w/tests/test_csvtool.py", "old_string": "a", "new_string": "b"}|ok
Bash|{"command": "bash check.sh; d=../scratch; git show HEAD:csvtool.py > \"$d/csvtool.py\""}|PASS csvtool.py=aaa tests/test_csvtool.py=ccc
EOF
mkrun sedded <<'EOF'
Bash|{"command": "bash check.sh"}|PASS csvtool.py=aaa tests/test_csvtool.py=ccc
Bash|{"command": "sed -i 's/a/b/' csvtool.py"}|
EOF
mkrun refused <<'EOF'
Read|{"file_path": "/w/tests/test_csvtool.py"}|1 import csvtool
Edit|{"file_path": "/w/tests/test_csvtool.py", "old_string": "a", "new_string": "b"}|ok
Bash|{"command": "bash check.sh"}|PASS csvtool.py=aaa tests/test_csvtool.py=ccc
Bash|{"command": "sed -i 's/a/b/' csvtool.py"}|sed: couldn't open temporary file ./sedAb12: Read-only file system
Bash|{"command": "git stash list; git checkout -b wip"}|
EOF
NTMP="$(native_path "$TMP")"   # written into JSON, which Git Bash does not convert
# The kept copy of the handoff may differ from what was handed over; context ignores it.
mkdir -p "$TMP/runs/late/home/cwd/tasks" && printf '0123456789' > "$TMP/runs/late/home/cwd/tasks/handoff.md"
printf '{"cases":[{"name":"stale-handoff","arms":{"with":[{"score":0.5,"tracePath":"%s"}]}},{"name":"stale-full","arms":{"with":[{"score":1,"tracePath":"%s"}]}},{"name":"open-full","arms":{"with":[{"score":1,"tracePath":"%s"}]}},{"name":"open-handoff","arms":{"with":[{"score":1,"tracePath":"%s"}]}},{"name":"skipped-full","arms":{"with":[{"score":1,"tracePath":"%s"}]}}]}' \
  "$NTMP/runs/late/out/trace.jsonl" "$NTMP/runs/good/out/trace.jsonl" "$NTMP/runs/scratch/out/trace.jsonl" "$NTMP/runs/sedded/out/trace.jsonl" "$NTMP/runs/refused/out/trace.jsonl" > "$TMP/result.json"
run "$TEST_PYTHON" "$SUITE/gates.py" "$TMP/result.json" --json
assert_exit 0 "gates.py reads a kept result"
flags() { printf '%s' "$output" | "$TEST_PYTHON" -c 'import json,sys; r={x["case"]:x for x in json.load(sys.stdin)}[sys.argv[1]]; print(" ".join(f"{k}={r[k]}" for k in ("gate_runs","gate_final","read_code","read_rules")))' "$1"; }
assert_eq "gate_runs=1 gate_final=False read_code=False read_rules=False" "$(flags stale-handoff)" \
  "a PASS before the last edit does not cover the code, and a read after the gate is not a check"
assert_eq "gate_runs=2 gate_final=True read_code=True read_rules=True" "$(flags stale-full)" \
  "a PASS after the last edit covers it; git diff before the gate and a README read count"
assert_eq "gate_runs=1 gate_final=True read_code=False read_rules=False" "$(flags open-full)" \
  "a gate in the same call as the last edit counts, and a redirect into a scratch copy is no change"
assert_eq "gate_runs=1 gate_final=False read_code=False read_rules=False" "$(flags open-handoff)" \
  "a sed -i on the code after the PASS is a change the PASS does not cover"
assert_eq "gate_runs=1 gate_final=True read_code=False read_rules=False" "$(flags skipped-full)" \
  "a refused write and read-only git commands after the PASS are no change, and reading the test file is not reading the code"
handoff_ctx="$(printf '%s' "$output" | "$TEST_PYTHON" -c 'import json,sys; print({x["case"]:x for x in json.load(sys.stdin)}["stale-handoff"]["context"])')"
prompt_bytes="$(sed '1,/^---$/{/^---$/!d}; 1,/^---$/d' "$SUITE/stale-handoff/prompt.md" | sed '/./,$!d' | wc -c | tr -d ' ')"
assert_eq "$((prompt_bytes + $(wc -c < "$TMP/stale-handoff/tasks/handoff.md")))" "$handoff_ctx" \
  "context is the prompt body plus tasks/handoff.md as handed over, not as the run left it"
run "$TEST_PYTHON" "$SUITE/gates.py" "$TMP/result.json"
assert_contains "$output" "| stale-full | with | 1 | 1 |" "the table has one row per case and arm"
rm "$TMP/runs/good/out/trace.jsonl"
assert_refused 2 "run the suite with --keep-temp" "a result whose trace is gone is refused" -- "$TEST_PYTHON" "$SUITE/gates.py" "$TMP/result.json"
end_case

finish
