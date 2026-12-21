#!/bin/bash
# tests/test-context-efficiency.sh — the session-efficiency baseline (issue
# #589): context-efficiency.py over a hand-made kept eval home.
#
# The baseline is the "before" number later changes are judged against, so a
# reread miscounted as redundant (or the reverse) would credit a change with a
# saving it never made. Pinned here: a reread of an unchanged range is
# redundant; one after an Edit, a Bash command naming the file, a compaction or
# with another range is necessary; an unchanged stub is no reread; handoff
# bytes count the Agent prompt and result and the compaction summary; an API
# message without usage and a model with no price are unknown usage; a missing
# transcript is exit 2 naming the home.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

SCRIPT=".agents/skills/eval/scripts/context-efficiency.py"
TMP="$(fixture_dir)"

"$TEST_PYTHON" - "$TMP" <<'PY'
import json, os, sys
tmp = sys.argv[1]
home = os.path.join(tmp, "home")
proj = os.path.join(home, "config", "projects", "p")
os.makedirs(proj)
os.makedirs(os.path.join(home, "out"))
open(os.path.join(home, "out", "trace.jsonl"), "w").close()
usage = {"input_tokens": 1000, "output_tokens": 100}
recs, n = [], 0

def asst(block, model="claude-sonnet-5-5", use=usage):
    global n
    n += 1
    msg = {"id": f"m{n}", "model": model, "content": [block]}
    if use is not None:
        msg["usage"] = use
    recs.append({"type": "assistant", "message": msg})

def read(path, extra=None, unchanged=False):
    global n
    tid = f"t{n}"
    asst({"type": "tool_use", "id": tid, "name": "Read", "input": {"file_path": path, **(extra or {})}})
    if unchanged:
        tur = {"type": "file_unchanged", "file": {"filePath": path}}
        text = "File unchanged since last read."
    else:
        tur = {"type": "text", "file": {"filePath": path, "content": "x\n", "numLines": 1, "startLine": 1, "totalLines": 1}}
        text = "     1\tx\n"
    recs.append({"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": tid, "content": text}]},
                 "toolUseResult": tur})

def tool(name, inp, result="ok", tur=None):
    global n
    tid = f"t{n}"
    asst({"type": "tool_use", "id": tid, "name": name, "input": inp})
    rec = {"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": tid, "content": result}]}}
    if tur is not None:
        rec["toolUseResult"] = tur
    recs.append(rec)

read("/w/a.py")                                  # first read
read("/w/a.py")                                  # redundant
read("/w/a.py", unchanged=True)                  # stub: no reread
tool("Edit", {"file_path": "/w/a.py", "old_string": "x", "new_string": "y"})
read("/w/a.py")                                  # necessary: edited
tool("Bash", {"command": "sed -i s/y/z/ a.py"})
read("/w/a.py")                                  # necessary: shell named it
read("/w/a.py", {"offset": 1, "limit": 1})       # necessary: another range
read("/w/b.py")
recs.append({"type": "system", "subtype": "compact_boundary"})
recs.append({"type": "user", "isCompactSummary": True, "message": {"content": "S" * 50}})
read("/w/b.py")                                  # necessary: compacted
tool("Agent", {"prompt": "P" * 30}, "R" * 20,
     {"status": "completed", "content": [{"type": "text", "text": "R" * 20}], "totalTokens": 5, "totalToolUseCount": 1})
asst({"type": "text", "text": "no usage"}, use=None)
recs.append({"type": "assistant", "message": {"model": "claude-sonnet-5-5", "content": [{"type": "text", "text": "id-less"}]}})
recs.append({"type": "assistant", "message": {"model": "claude-sonnet-5-5", "content": [{"type": "text", "text": "id-less"}]}})
asst({"type": "text", "text": "mystery"}, model="claude-unpriced-9", use={"input_tokens": 7})
with open(os.path.join(proj, "s1.jsonl"), "w") as fh:
    fh.write("\n".join(json.dumps(r) for r in recs) + "\n")

run = {"score": 1, "costUsd": 1.0, "tracePath": os.path.join(home, "out", "trace.jsonl")}
json.dump({"cases": [{"name": "c", "arms": {"with": [run]}}]}, open(os.path.join(tmp, "result.json"), "w"))
missing = dict(run, tracePath=os.path.join(tmp, "gone", "out", "trace.jsonl"))
json.dump({"cases": [{"name": "c", "arms": {"with": [missing]}}]}, open(os.path.join(tmp, "missing.json"), "w"))
PY

printf '\n--- per-run metrics come from the transcript ---\n'
run "$TEST_PYTHON" "$SCRIPT" "$TMP/result.json" --json
assert_exit 0 "metrics: a kept home is measured"
m="$("$TEST_PYTHON" -c 'import json,sys; r=json.loads(sys.stdin.read())[0]; print(" ".join(f"{k}={round(r[k], 4) if isinstance(r[k], float) else r[k]}" for k in ("reads","stubs","rereads_necessary","rereads_redundant","compactions","handoff_bytes","agent_calls","no_usage_messages","unpriced_tokens","transcript_cost","cost_gap")) + " ")' <<<"$output")"
assert_contains "$m" "reads=7 " "reads: every Read that delivered file text counts; the unchanged stub does not"
assert_contains "$m" "stubs=1 " "stubs: an unchanged-file answer is counted apart"
assert_contains "$m" "rereads_necessary=4 " "rereads: after an Edit, a Bash command naming the file, another range or a compaction are necessary"
assert_contains "$m" "rereads_redundant=1 " "rereads: the same range of an unchanged file is redundant"
assert_contains "$m" "compactions=1 " "compactions: a compact_boundary counts"
assert_contains "$m" "handoff_bytes=101 " "handoff: the Agent prompt and result (newline-joined, 51 bytes) plus the compaction summary (50) are summed"
assert_contains "$m" "agent_calls=1 " "handoff: one Agent call"
assert_contains "$m" "no_usage_messages=3 " "unknown: an API message without usage counts, and each id-less one on its own"
assert_contains "$m" "unpriced_tokens=7 " "unknown: tokens on a model with no price count"
# 11 priced Sonnet turns of 1000 input + 100 output: 11 * (1000 * 2 + 100 * 10) / 1e6 = $0.033
assert_contains "$m" "transcript_cost=0.033 " "unknown: the priced transcript cost leaves the unpriced model out"
assert_contains "$m" "cost_gap=0.967 " "unknown: the gap is the runner's cost minus the priced transcript cost"

printf '\n--- table and refusal ---\n'
run "$TEST_PYTHON" "$SCRIPT" "$TMP/result.json"
assert_contains "$output" "| c | with | 1 |" "table: one row per case and arm"
assert_contains "$output" "| all | - | 1 |" "table: a totals row"
assert_refused 2 "expected one session transcript" "a run whose home is gone is refused, naming it" \
  -- "$TEST_PYTHON" "$SCRIPT" "$TMP/missing.json"

finish
