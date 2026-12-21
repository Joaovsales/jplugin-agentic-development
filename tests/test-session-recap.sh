#!/bin/bash
# tests/test-session-recap.sh — specs/session-recap.md, AC1 to AC11.
#
# Every line, event page and transcript here is synthetic (D10). A data
# repository is a clone of a temporary bare remote; the GitHub API is a local
# stub. SESSION_RECAP_NOW pins the clock.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

SKILL_DIR="$(under_test .agents/skills/session-recap)"
SCRIPT="$SKILL_DIR/scripts/session_recap.py"
under_test .agents/skills/eval/scripts/read_transcript.py >/dev/null

TZ_NAME="America/Sao_Paulo"
# Monday 2026-12-14 00:00 in São Paulo is 03:00 UTC; the clock sits on the Tuesday after.
export SESSION_RECAP_NOW="2026-12-15T12:00:00Z"

sr() { "$TEST_PYTHON" "$SCRIPT" "$@"; }

# new_store — a bare remote and one clone of it; prints the clone's path.
new_store() {
  local root bare clone
  root="$(fixture_dir)" || exit 143
  bare="$root/remote.git"
  clone="$root/data"
  git init -q --bare "$bare"
  git clone -q "$bare" "$clone" 2>/dev/null
  printf '[user]\n\tname = test\n\temail = test@example.com\n[commit]\n\tgpgsign = false\n' >> "$clone/.git/config"
  printf '%s\n' "$clone"
}

# second_clone <clone> — another clone of the same remote.
second_clone() {
  local other
  other="$(dirname "$1")/other-$RANDOM"
  git clone -q "$(git -C "$1" remote get-url origin)" "$other" 2>/dev/null
  printf '[user]\n\tname = test\n\temail = test@example.com\n[commit]\n\tgpgsign = false\n' >> "$other/.git/config"
  printf '%s\n' "$other"
}

# seed_remote <clone> <path> <content> — commit one file straight to the remote.
seed_remote() {
  local clone="$1" path="$2" content="$3" other
  other="$(second_clone "$clone")"
  mkdir -p "$other/$(dirname "$path")"
  printf '%s\n' "$content" > "$other/$path"
  git -C "$other" add "$path"
  git -C "$other" commit -qm "seed $path"
  git -C "$other" push -q origin HEAD 2>/dev/null
}

# jget <file> <python expression over `d`> — read a value from a JSON document.
jget() { "$TEST_PYTHON" -c 'import json,sys; d=json.load(open(sys.argv[1])); print(eval(sys.argv[2]))' "$1" "$2"; }
# jline <json text> <expression over `d`> — read a value from a JSON summary line.
jline() { "$TEST_PYTHON" -c 'import json,sys; d=json.loads(sys.argv[1]); print(eval(sys.argv[2]))' "$1" "$2"; }
# lget <light.jsonl> <session> <expression over `d`>
lget() {
  "$TEST_PYTHON" -c 'import json,sys
for l in open(sys.argv[1]):
    d=json.loads(l)
    if d["session_id"]==sys.argv[2]: print(eval(sys.argv[3])); break
else: print("ABSENT")' "$1" "$2" "$3"
}

# light <id> [key=json ...] — one valid light line, fields overridden by key=json pairs.
light() {
  "$TEST_PYTHON" - "$@" <<'PY'
import json, sys
line = {"session_id": sys.argv[1], "thread_title": "Title " + sys.argv[1], "role": "session",
        "repo": "demo", "branch": "main", "model": "claude-haiku-5-5",
        "started_at": "2026-12-08T12:00:00Z", "last_activity_at": "2026-12-10T12:00:00Z",
        "cost_usd": 1.0, "tokens": {"input": 10, "output": 20, "cache_read": 30, "cache_write": 40},
        "request": "Fix the export button", "goal_category": "fix", "lane_inferred": "fix",
        "outcome": "done", "corrections": 0, "friction": ["slow-tests"]}
for pair in sys.argv[2:]:
    key, value = pair.split("=", 1)
    if value == "DELETE":
        line.pop(key, None)
    else:
        line[key] = json.loads(value)
print(json.dumps(line))
PY
}

# ===========================================================================
begin_case "AC1 window"
D="$(new_store)"
assert_refused 2 "pass --tz on the first run" "a first run without --tz exits 2" -- \
  sr window --data "$D" --source proj-a --kind project
assert_file_absent "$D/.pending/proj-a/run.json" "a refused first run writes nothing"
run sr window --data "$D" --source proj-a --kind project --tz "$TZ_NAME"
assert_exit 0 "window with --tz on a fresh store"
assert_eq "2026-12-14T00:00:00-03:00" "$(jline "$output" 'd["to"]')" "to is the most recent settled local Monday"
assert_eq "2026-12-07T00:00:00-03:00" "$(jline "$output" 'd["from"]')" "from is one week before to with no snapshot"
assert_eq "False" "$(jline "$output" 'd["empty"]')" "the first window is not empty"

SESSION_RECAP_NOW="2026-12-14T03:30:00Z" run sr window --data "$D" --source proj-a --kind project --tz "$TZ_NAME"
assert_eq "2026-12-07T00:00:00-03:00" "$(jline "$output" 'd["to"]')" \
  "30 minutes after a Monday 00:00, to is the Monday before it"

seed_remote "$D" config.json '{"tz": "America/Sao_Paulo"}'
seed_remote "$D" snapshots/proj-a/2026-11-23.jsonl \
  '{"schema": 1, "kind": "run", "source": "proj-a", "source_kind": "project", "from": "2026-11-16T00:00:00-03:00", "to": "2026-11-23T00:00:00-03:00", "tz": "America/Sao_Paulo", "refused": 0, "invalid_labels": 0, "run_session_id": null, "run_cost_usd": null, "run_cost_basis": null}'
FRESH="$(second_clone "$D")"
run sr window --data "$FRESH" --source proj-a --kind project
assert_exit 0 "a fresh clone reads config.json from the remote without --tz"
assert_eq "2026-11-23T00:00:00-03:00" "$(jline "$output" 'd["from"]')" "from is the newest snapshot's to, across a gap of weeks"
assert_eq "2026-12-14T00:00:00-03:00" "$(jline "$output" 'd["to"]')" "to stays the settled Monday after a gap"

mkdir -p "$FRESH/snapshots/proj-a"
cp "$FRESH/snapshots/proj-a/2026-11-23.jsonl" "$FRESH/snapshots/proj-a/2026-12-07.jsonl"
sed -i 's/2026-11-23T00/2026-12-07T00/; s/2026-11-16T00/2026-11-30T00/' "$FRESH/snapshots/proj-a/2026-12-07.jsonl"
git -C "$FRESH" add snapshots && git -C "$FRESH" commit -qm "local only"
run sr window --data "$FRESH" --source proj-a --kind project
assert_eq "2026-11-23T00:00:00-03:00" "$(jline "$output" 'd["from"]')" "a snapshot committed but never pushed does not move from"

SESSION_RECAP_NOW="2026-11-23T05:00:00Z" run sr window --data "$FRESH" --source proj-a --kind project
assert_eq "True" "$(jline "$output" 'd["empty"]')" "empty is true when from >= to"

assert_refused 2 "differs from config.json" "a --tz that differs from config.json exits 2" -- \
  sr window --data "$FRESH" --source proj-a --kind project --tz Europe/Lisbon
assert_refused 2 "differs from source proj-a" "a --kind other than the newest run line's exits 2" -- \
  sr window --data "$FRESH" --source proj-a --kind local
for bad in "a/b" ".." "Proj" "$(printf 'p%.0s' $(seq 41))"; do
  assert_refused 2 "is not a slug" "--source ${bad:0:12} exits 2" -- \
    sr window --data "$FRESH" --source "$bad" --kind project
done
NOTGIT="$(fixture_dir)"
assert_refused 2 "not a git checkout" "a --data that is not a git checkout exits 2" -- \
  sr window --data "$NOTGIT" --source proj-a --kind project --tz "$TZ_NAME"
end_case

# ===========================================================================
begin_case "AC2 ingest"
D="$(new_store)"
sr window --data "$D" --source proj-a --kind project --tz "$TZ_NAME" >/dev/null
P="$D/.pending/proj-a/light.jsonl"
IN="$(fixture_dir)/lines.jsonl"
{
  light s-ok skills='["debug"]'
  light s-sunday last_activity_at='"2026-12-14T01:30:00Z"'
  light s-late last_activity_at='"2026-12-15T09:00:00Z"'
  light s-coord role='"coordinator"' thread_title='"Project chat"' started_at='"2026-11-01T00:00:00Z"' last_activity_at='"2026-11-02T00:00:00Z"'
  light s-coord2 role='"coordinator"'
  light s-noid session_id=DELETE
  light s-badts last_activity_at='"yesterday"'
  light s-order started_at='"2026-12-11T00:00:00Z"'
  light s-old started_at='"2026-11-01T00:00:00Z"' last_activity_at='"2026-12-01T00:00:00Z"'
  light s-future started_at='"2026-12-14T04:00:00Z"' last_activity_at='"2026-12-14T05:00:00Z"'
  light s-negcost cost_usd='-1'
  light s-negtok tokens='{"input": -1, "output": 0, "cache_read": 0, "cache_write": 0}'
  light s-nullcost cost_usd='null'
  light s-notitle thread_title=DELETE
  light s-nullrepo repo='null'
  light s-estimate cost_basis='"estimate"'
  light s-labels goal_category='"mystery"' lane_inferred='"none"' outcome='"great"' friction='["a","b","c","d","e","f"]'
  light s-lane lane_inferred='"nolane"' friction='["slow-tests","slow-tests"]'
  light s-repl cost_usd='1'
  light s-repl cost_usd='2'
  echo 'not json'
} > "$IN"
run sr ingest --data "$D" --source proj-a --in "$IN"
assert_exit 0 "ingest stores valid lines and refuses the rest"
SUMMARY="$output"
assert_eq "proj-a" "$(lget "$P" s-ok 'd["source"]')" "a stored line is stamped with --source"
assert_eq "2026-12-07" "$(lget "$P" s-ok 'd["week"]')" "a stored line carries its local week"
assert_eq "ABSENT" "$(lget "$P" s-ok 'd.get("skills","ABSENT")')" "a key outside the light fields (skills) is dropped"
assert_eq "2026-12-07" "$(lget "$P" s-sunday 'd["week"]')" \
  "Sunday 22:30 in São Paulo (Monday 01:30 UTC) is in the week that Sunday ends"
assert_eq "2026-12-07" "$(lget "$P" s-late 'd["week"]')" "a thread last active after to takes the window's last week"
assert_eq "2026-12-07" "$(lget "$P" s-coord 'd["week"]')" "the coordinator line takes the window's last week"
assert_eq "unknown" "$(lget "$P" s-ok 'd["route_source"]')" "a light line's route is unknown"
REFUSED="$(jline "$SUMMARY" '"\n".join(d["refused"])')"
for want in "s-coord2: a second coordinator" "line 6: missing session_id" "s-badts: started_at or last_activity_at" \
    "s-order: started_at is after" "s-old: last active before" "s-future: started at or after" \
    "s-negcost: cost_usd" "s-negtok: tokens" "s-nullcost: cost_usd" "s-notitle: missing thread_title" "line 21: not a JSON object"; do
  assert_contains "$REFUSED" "$want" "ingest refuses and names: $want"
done
assert_eq "ABSENT" "$(lget "$P" s-coord2 '1')" "a refused line is not stored"
assert_eq "None" "$(lget "$P" s-nullrepo 'd["repo"]')" "a null repo does not refuse the line"
assert_eq "list" "$(lget "$P" s-estimate 'd["cost_basis"]')" "a project line claiming estimate is stored as list"
assert_eq "None None None None" "$(lget "$P" s-labels '" ".join(str(d[k]) for k in ("goal_category","lane_inferred","outcome","friction"))')" \
  "out-of-range labels are stored as null"
assert_eq "None None" "$(lget "$P" s-lane '" ".join(str(d[k]) for k in ("lane_inferred","friction"))')" \
  "an unknown lane and repeated friction are stored as null"
assert_eq "6" "$(jline "$SUMMARY" 'd["invalid_labels"]')" "every out-of-range label is counted in invalid_labels"
assert_eq "2.0" "$(lget "$P" s-repl 'float(d["cost_usd"])')" "a later line for the same session replaces the earlier one"
assert_eq "11" "$(jget "$D/.pending/proj-a/run.json" 'd["refused"]')" "refused lines are counted for the snapshot"
assert_eq "6" "$(jget "$D/.pending/proj-a/run.json" 'd["invalid_labels"]')" "invalid labels are counted for the snapshot"
assert_not_contains "$(jline "$SUMMARY" '" ".join(d["deep_candidates"])')" "s-coord" "the coordinator is never a deep candidate"

# deep_candidates: costliest window cost first, against the previous snapshot's cost.
D="$(new_store)"
seed_remote "$D" config.json '{"tz": "America/Sao_Paulo"}'
seed_remote "$D" snapshots/proj-a/2026-12-07.jsonl "$(printf '%s\n%s' \
  '{"schema": 1, "kind": "run", "source": "proj-a", "source_kind": "project", "from": "2026-11-30T00:00:00-03:00", "to": "2026-12-07T00:00:00-03:00", "tz": "America/Sao_Paulo", "refused": 0, "invalid_labels": 0, "run_session_id": null, "run_cost_usd": null, "run_cost_basis": null}' \
  '{"schema": 1, "kind": "session", "source": "proj-a", "session_id": "s-big", "cost_usd": 95.0, "cost_basis": "list", "role": "session", "week": "2026-11-30", "tokens": {"input": 0, "output": 0, "cache_read": 0, "cache_write": 0}}')"
sr window --data "$D" --source proj-a --kind project >/dev/null
IN="$(fixture_dir)/lines.jsonl"
{
  light s-big cost_usd='100.5'
  for i in $(seq 1 11); do light "s-$i" cost_usd="$i"; done
  light s-coord role='"coordinator"' cost_usd='500'
} > "$IN"
run sr ingest --data "$D" --source proj-a --in "$IN"
assert_eq "s-11 s-10 s-9 s-8 s-7 s-6 s-big s-5 s-4 s-3" "$(jline "$output" '" ".join(d["deep_candidates"])')" \
  "deep_candidates lists ten sessions by window cost, using the previous snapshot's cost, never the coordinator"
end_case

# ===========================================================================
begin_case "AC3 scrub"
D="$(new_store)"
sr window --data "$D" --source proj-a --kind project --tz "$TZ_NAME" >/dev/null
SECRETS=(
  "Bearer abcdefghijklmnop1234"
  "ghp_$(printf 'a%.0s' $(seq 30))"
  "gho_$(printf 'b%.0s' $(seq 30))"
  "github_pat_$(printf 'c%.0s' $(seq 30))"
  "sk-ant-api03-$(printf 'd%.0s' $(seq 30))"
  "AKIAABCDEFGHIJKLMNOP"
  "xoxb-1234-5678-abcdefgh"
  "OPENAI_API_KEY=supersecretvalue1"
  "SLACK_BOT_TOKEN=supersecretvalue2"
  "CLIENT_SECRET=supersecretvalue3"
  "/Users/alice/"
  "/home/bob/"
  "/root/"
)
NEEDLES=(abcdefghijklmnop1234 aaaaaaaaaaaaaaaaaaaa bbbbbbbbbbbbbbbbbbbb cccccccccccccccccccc dddddddddddddddddddd
  AKIAABCDEFGHIJKLMNOP 1234-5678-abcdefgh supersecretvalue1 supersecretvalue2 supersecretvalue3 /Users/alice /home/bob /root/)
TEXT="${SECRETS[*]}"
TEXT_JSON="$("$TEST_PYTHON" -c 'import json,sys; print(json.dumps(sys.argv[1]))' "see $TEXT done")"
LONG_JSON="$("$TEST_PYTHON" -c 'import json; print(json.dumps("x" * 190 + " ghp_" + "z" * 40 + " tail"))')"
IN="$(fixture_dir)/lines.jsonl"
{
  light s-secret request="$TEXT_JSON" thread_title="$TEXT_JSON"
  light s-long request="$LONG_JSON"
} > "$IN"
run sr ingest --data "$D" --source proj-a --in "$IN"
assert_exit 0 "ingest stores lines that carry secrets"
for needle in "${NEEDLES[@]}"; do
  assert_file_not_matches "$D/.pending/proj-a/light.jsonl" "$needle" "no pending file holds $needle"
done
assert_file_not_matches "$D/.pending/proj-a/light.jsonl" "zzzzzzzzzz" "a key crossing character 200 of a request is removed"
assert_eq "True" "$(lget "$D/.pending/proj-a/light.jsonl" s-long 'len(d["request"]) <= 200')" "a stored request is at most 200 characters"
end_case

# ===========================================================================
# page <file> <spec>... — one synthetic event page shaped like the event-log
# tool's result: {"ccr": {"data": [...], "has_more", "first_id", "last_id"}}.
# Each spec is <created_at>|<tool name>|<input json>; a spec of
# <created_at>|user|<text> is a user event.
page() {
  "$TEST_PYTHON" - "$@" <<'PY'
import json, sys
path, specs = sys.argv[1], sys.argv[2:]
data = []
for n, spec in enumerate(specs):
    at, name, payload = spec.split("|", 2)
    if name == "user":
        data.append({"created_at": at, "user": {"uuid": f"u{n}", "internal_anthropic_catchall": {
            "message": {"role": "user", "content": [{"type": "text", "text": payload}]}}}})
        continue
    data.append({"created_at": at, "assistant": {"uuid": f"a{n}", "internal_anthropic_catchall": {
        "message": {"role": "assistant", "model": "claude-haiku-5-5", "content": [
            {"type": "tool_use", "id": f"toolu_{path[-8:]}_{n}", "name": name, "input": json.loads(payload)}]},
        "parent_tool_use_id": None, "timestamp": at}}})
page = {"ccr": {"data": data, "has_more": False, "first_id": "a0", "last_id": f"a{len(specs) - 1}"}}
with open(path, "w") as fh:
    json.dump(page, fh)
PY
}

begin_case "AC4 deep"
D="$(new_store)"
sr window --data "$D" --source proj-a --kind project --tz "$TZ_NAME" >/dev/null
IN="$(fixture_dir)/lines.jsonl"
for s in s-debug s-plan s-build s-brain s-qg s-none s-repl s-secret; do light "$s"; done > "$IN"
sr ingest --data "$D" --source proj-a --in "$IN" >/dev/null
PG="$(fixture_dir)"
IN_W="2026-12-10T12:00:00Z"; BEFORE="2026-12-07T02:59:59Z"; AFTER="2026-12-14T03:00:00Z"
page "$PG/debug-1.json" \
  "$BEFORE|Skill|{\"skill\": \"plan\"}" \
  "$IN_W|Skill|{\"skill\": \"jplugin:debug\"}" \
  "2026-12-10T12:01:00Z|Bash|{\"command\": \"ls\"}" \
  "2026-12-10T12:02:00Z|Agent|{\"subagent_type\": \"Explore\", \"prompt\": \"x\"}" \
  "2026-12-10T12:03:00Z|Agent|{\"prompt\": \"y\"}" \
  "$AFTER|Bash|{\"command\": \"late\"}"
page "$PG/debug-2.json" \
  "2026-12-11T00:00:00Z|Skill|{\"skill\": \"quality-gate\"}" \
  "2026-12-11T00:01:00Z|Skill|{\"skill\": \"jplugin:debug\"}" \
  "2026-12-11T00:02:00Z|user|hello"
run sr deep --data "$D" --source proj-a --session s-debug "$PG/debug-1.json" "$PG/debug-2.json"
assert_exit 0 "deep counts a session's pages"
DF="$D/.pending/proj-a/deep-s-debug.json"
assert_eq "debug quality-gate" "$(jget "$DF" '" ".join(d["skills"])')" "skills lose their prefix, in first-use order, in the window only"
assert_eq "Explore=1 general-purpose=1" "$(jget "$DF" '" ".join(f"{k}={v}" for k,v in d["subagents_by_type"].items())')" \
  "sub-agent types are counted, an untyped Agent as general-purpose"
assert_eq "Agent=2 Bash=1 Skill=3" "$(jget "$DF" '" ".join(f"{k}={v}" for k,v in d["tool_calls"].items())')" \
  "tool calls are counted by name, only at or after from and before to"
assert_eq "direct-skill fix" "$(jget "$DF" 'd["route_source"]+" "+str(d["lane_actual"])')" "a first skill of debug routes direct-skill to fix"

page "$PG/plan.json" "$IN_W|Skill|{\"skill\": \"plan\"}"
sr deep --data "$D" --source proj-a --session s-plan "$PG/plan.json" >/dev/null
assert_eq "ambiguous improve,plan,refactor" "$(jget "$D/.pending/proj-a/deep-s-plan.json" 'd["route_source"]+" "+",".join(d["lane_candidates"])')" \
  "plan is ambiguous between the lanes whose chain starts with /plan"
page "$PG/build.json" "$IN_W|Skill|{\"skill\": \"build\"}"
sr deep --data "$D" --source proj-a --session s-build "$PG/build.json" >/dev/null
assert_eq "ambiguous babysit,improve,perf,refactor" "$(jget "$D/.pending/proj-a/deep-s-build.json" 'd["route_source"]+" "+",".join(d["lane_candidates"])')" \
  "build is ambiguous between the lanes whose chain holds /build"
page "$PG/brain.json" "$IN_W|Skill|{\"skill\": \"brainstorm\"}"
sr deep --data "$D" --source proj-a --session s-brain "$PG/brain.json" >/dev/null
assert_eq "unrouted" "$(jget "$D/.pending/proj-a/deep-s-brain.json" 'd["route_source"]')" "brainstorm is unrouted"
page "$PG/qg.json" "$IN_W|Skill|{\"skill\": \"quality-gate\"}"
sr deep --data "$D" --source proj-a --session s-qg "$PG/qg.json" >/dev/null
assert_eq "unrouted" "$(jget "$D/.pending/proj-a/deep-s-qg.json" 'd["route_source"]')" "quality-gate is unrouted"
page "$PG/none.json" "$BEFORE|Skill|{\"skill\": \"debug\"}" "$IN_W|Bash|{\"command\": \"ls\"}"
sr deep --data "$D" --source proj-a --session s-none "$PG/none.json" >/dev/null
assert_eq "none" "$(jget "$D/.pending/proj-a/deep-s-none.json" 'd["route_source"]')" "no skill in the window routes none"

page "$PG/repl-1.json" "$IN_W|Skill|{\"skill\": \"plan\"}"
page "$PG/repl-2.json" "$IN_W|Skill|{\"skill\": \"jplugin:debug\"}"
sr deep --data "$D" --source proj-a --session s-repl "$PG/repl-1.json" >/dev/null
sr deep --data "$D" --source proj-a --session s-repl "$PG/repl-2.json" >/dev/null
assert_eq "debug" "$(jget "$D/.pending/proj-a/deep-s-repl.json" '" ".join(d["skills"])')" "a second deep for a session replaces the first"

page "$PG/secret.json" "$IN_W|Skill|{\"skill\": \"ghp_$(printf 'q%.0s' $(seq 30))\"}"
sr deep --data "$D" --source proj-a --session s-secret "$PG/secret.json" >/dev/null
assert_file_not_matches "$D/.pending/proj-a/deep-s-secret.json" "qqqqqqqqqqqqqqqqqqqq" "a token in a skill name of an event page is scrubbed"

assert_refused 2 "has no light line" "deep for a session with no light line exits 2" -- \
  sr deep --data "$D" --source proj-a --session s-missing "$PG/plan.json"
printf 'not a page' > "$PG/broken.json"
assert_refused 2 "cannot parse event page" "deep over a page it cannot parse exits 2" -- \
  sr deep --data "$D" --source proj-a --session s-plan "$PG/broken.json"
"$TEST_PYTHON" -c 'import json,sys; json.dump([{"type": "text", "text": open(sys.argv[1]).read()}], open(sys.argv[2], "w"))' \
  "$PG/plan.json" "$PG/wrapped.json"
run sr deep --data "$D" --source proj-a --session s-plan "$PG/wrapped.json"
assert_exit 0 "a page the harness saved as content blocks is read"
end_case

finish
