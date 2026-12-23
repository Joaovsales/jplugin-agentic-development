#!/bin/bash
# tests/test-run-ledger.sh — .agents/skills/build/scripts/run_ledger.py
# (specs/run-ledger.md AC1–AC4): one JSON record per run under tasks/runs/,
# totals derived from the records only, idempotent by run id, a final human
# decision never overwritten, and missing usage shown as unknown.
# #594 (specs/run-ledger-private-usage.md): `--session` stores the session id
# only; usage comes from the session recap's private snapshot lines through
# `stats --usage`, and a record that carries usage is refused.
. "$(dirname "$0")/lib.sh"

PY="$TEST_PYTHON"   # resolved once in tests/lib.sh
SCRIPT="$(under_test .agents/skills/build/scripts/run_ledger.py)"
BOX="$(fixture_dir)"
OK="agent_result=True verification_result=True slice_result=True SUCCEEDED"
ledger() { run "$PY" "$SCRIPT" "$@"; }

# Synthetic recap snapshot lines: `usage FILE <session>:<cost|null>:<basis>:<input>,<output>,<cache_read>,<cache_write> ...`.
# A run line (no session_id) is added to every file, as the recap writes one.
usage() {
  "$PY" - "$@" <<'PY'
import json, os, sys
path = sys.argv[1]
os.makedirs(os.path.dirname(path), exist_ok=True)
with open(path, "w") as fh:
    fh.write(json.dumps({"schema": 1, "source": "x", "run_session_id": "R", "run_cost_usd": 9.0}) + "\n")
    for spec in sys.argv[2:]:
        sid, cost, basis, counts = spec.split(":")
        tokens = dict(zip(("input", "output", "cache_read", "cache_write"), map(int, counts.split(","))))
        fh.write(json.dumps({"session_id": sid, "cost_usd": None if cost == "null" else float(cost),
                             "cost_basis": basis, "tokens": tokens, "thread_title": "t"}) + "\n")
PY
}

begin_case "record"
L="$BOX/record"
ledger record --ledger "$L" --branch feat/x --base 0123456789abcdef --spec specs/x.md --pr 7 \
  --model builder=sonnet --model reviewer=sonnet --slice "1 attempts=2 $OK" --session S1
assert_exit 0 "a run records"
assert_contains "$output" "record: recorded feat-x-0123456789ab" "the default run id is the branch slug and 12 base chars"
F="$L/feat-x-0123456789ab.json"
assert_file_exists "$F" "the record lands at <ledger>/<run-id>.json"
fields="$("$PY" -c 'import json,sys; r=json.load(open(sys.argv[1])); s=r["slices"][0]
print(r["schema"], r["run_id"], r["base_sha"], r["spec"], r["pr"], r["models"]["builder"], r["human_result"], s["id"], s["attempts"], s["agent_result"], s["slice_result"], s["label"], "tokens" in r, "cost_usd" in r)' "$F")"
assert_eq "run-ledger/1 feat-x-0123456789ab 0123456789abcdef specs/x.md 7 sonnet None 1 2 True True SUCCEEDED False False" \
  "$fields" "the record carries spec, base, pr, models, slice attempts and the three outcomes, and no single tokens or cost value"
sess="$("$PY" -c 'import json,sys; r=json.load(open(sys.argv[1])); print(json.dumps(r["sessions"], sort_keys=True))' "$F")"
assert_eq '[{"id": "S1"}]' "$sess" "--session stores the session id and nothing it cost"
assert_not_contains "$(cat "$F")" "tokens" "no token count is written anywhere in the record"
assert_not_contains "$(cat "$F")" "cost" "and no cost"
ledger record --ledger "$L" --branch feat/x --base 0123456789abcdef --session S1
assert_eq '[{"id": "S1"}]' "$("$PY" -c 'import json,sys; print(json.dumps(json.load(open(sys.argv[1]))["sessions"]))' "$F")" \
  "recording the same session again keeps one entry"
assert_eq "$F" "$(grep -l '"S1"' "$L"/*.json)" "grep for the session id finds the run it recorded"

assert_refused 2 "does not follow from" "a slice label inconsistent with slice_outcome.derive is refused" -- \
  "$PY" "$SCRIPT" record --ledger "$L" --branch feat/x --base 0123456789abcdef \
  --slice "1 attempts=1 agent_result=True verification_result=True slice_result=True AGENT_FAILED"
assert_refused 2 "attempts" "attempts below 1 is refused" -- \
  "$PY" "$SCRIPT" record --ledger "$L" --branch feat/x --base 0123456789abcdef --slice "1 attempts=0 $OK"
assert_refused 2 "is not a session id" "a session id that is not a plain name is refused" -- \
  "$PY" "$SCRIPT" record --ledger "$L" --branch feat/x --base 0123456789abcdef --session ../S1
for gone in --tokens --cost; do
  ledger record --ledger "$L" --branch feat/x --base 0123456789abcdef "$gone" 5
  assert_exit 2 "$gone is no longer an option: a record holds no usage"
done
assert_refused 2 "run id" "a run id that is not a safe file name is refused" -- \
  "$PY" "$SCRIPT" record --ledger "$L" --branch feat/x --base 0123456789abcdef --run-id ../escape
assert_refused 2 "its own parent" "a run cannot be its own parent" -- \
  "$PY" "$SCRIPT" record --ledger "$L" --branch feat/x --base 0123456789abcdef --parent feat-x-0123456789ab
end_case

begin_case "idempotent"
L="$BOX/idem"
rec() { ledger record --ledger "$L" --branch b --base aaaaaaaaaaaa1 --pr 1 --slice "1 attempts=1 $OK" --session S2; }
rec; ledger decide --ledger "$L" --run-id b-aaaaaaaaaaaa --result merged
cp "$L/b-aaaaaaaaaaaa.json" "$BOX/first.json"
ledger stats --ledger "$L"; first_stats="$output"
rec
assert_exit 0 "recording the same run again succeeds"
assert_files_identical "$BOX/first.json" "$L/b-aaaaaaaaaaaa.json" "the second record leaves the file byte-identical"
ledger stats --ledger "$L"
assert_eq "$first_stats" "$output" "recording the same run twice changes no count"
assert_contains "$output" "runs=1 prs=1 merged=1" "one run, one PR"
ledger decide --ledger "$L" --run-id b-aaaaaaaaaaaa --result merged
assert_exit 0 "deciding the same result again is accepted"
assert_contains "$output" "decide: unchanged b-aaaaaaaaaaaa merged" "and reported unchanged"
assert_files_identical "$BOX/first.json" "$L/b-aaaaaaaaaaaa.json" "a repeated decision appends nothing"
end_case

begin_case "human decision"
L="$BOX/human"
ledger record --ledger "$L" --branch h --base bbbbbbbbbbbb --spec specs/a.md
ledger decide --ledger "$L" --run-id h-bbbbbbbbbbbb --result changes_requested
assert_exit 0 "changes_requested is recorded"
ledger decide --ledger "$L" --run-id h-bbbbbbbbbbbb --result merged
assert_exit 0 "changes_requested can still become merged"
assert_refused 1 "a final human decision is never overwritten" "merged is final: closed is refused" -- \
  "$PY" "$SCRIPT" decide --ledger "$L" --run-id h-bbbbbbbbbbbb --result closed
assert_refused 1 "already merged" "merged is final: changes_requested is refused" -- \
  "$PY" "$SCRIPT" decide --ledger "$L" --run-id h-bbbbbbbbbbbb --result changes_requested
ledger record --ledger "$L" --branch h --base bbbbbbbbbbbb --spec specs/b.md
assert_exit 0 "a later record of the same run succeeds"
kept="$("$PY" -c 'import json,sys; r=json.load(open(sys.argv[1])); print(r["human_result"], ",".join(r["decisions"]), r["spec"])' "$L/h-bbbbbbbbbbbb.json")"
assert_eq "merged changes_requested,merged specs/b.md" "$kept" "a later record updates its facts and keeps the human decision"
for flag in --human-result --result --decision --merged; do
  ledger record --ledger "$L" --branch h --base bbbbbbbbbbbb "$flag" closed
  assert_exit 2 "record accepts no human-result option: $flag is refused"
done
assert_refused 1 "no run" "deciding a run with no record is refused" -- \
  "$PY" "$SCRIPT" decide --ledger "$L" --run-id nope --result merged
ledger decide --ledger "$L" --run-id h-bbbbbbbbbbbb --result approved
assert_exit 2 "a result outside merged, changes_requested and closed is a usage error"
end_case

begin_case "last"
L="$BOX/last"
ledger record --ledger "$L" --branch r --base 111111111111 --run-id r-first
ledger record --ledger "$L" --branch r --base 222222222222 --run-id r-second --parent r-first
ledger record --ledger "$L" --branch other --base 333333333333
ledger last --ledger "$L" --branch r
assert_exit 0 "last finds the branch's newest run"
assert_eq "r-second" "$output" "last prints the newest run id on the branch"
ledger last --ledger "$L" --branch absent
assert_exit 1 "a branch with no run exits 1"
end_case

begin_case "stats"
L="$BOX/stats"; U="$BOX/usage"
# Recap lines: S1 $1.00 estimated; S2 cumulative, $0.50 last week and $2.00 now,
# stored by a cloud reader as session_S2 while the record names cse_S2.
usage "$U/snapshots/local/2026-12-14.jsonl" "S1:1.0:estimate:10,20,30,40"
# The greater line sorts first, so the join must keep the greatest, not the last read.
usage "$U/snapshots/cloud/2026-12-07.jsonl" "session_S2:2.0:list:100,200,300,400"
usage "$U/snapshots/cloud/2026-12-14.jsonl" "session_S2:0.5:list:1,1,1,1"
# PR A: one run, merged first time (first pass), session S1.
ledger record --ledger "$L" --branch a --base aaaaaaaaaaaa --run-id A1 --session S1
ledger decide --ledger "$L" --run-id A1 --result merged
# PR B: changes requested, then a rework run that merged. B1 ran in S1 and S2,
# B2 in S2 again: each session counts once per PR, so PR B is S1 + S2 = $3.00.
ledger record --ledger "$L" --branch b --base bbbbbbbbbbbb --run-id B1 --session S1
ledger record --ledger "$L" --branch b --base bbbbbbbbbbbb --run-id B1 --session cse_S2
ledger decide --ledger "$L" --run-id B1 --result changes_requested
ledger record --ledger "$L" --branch b --base cccccccccccc --run-id B2 --parent B1 --session cse_S2
ledger decide --ledger "$L" --run-id B2 --result merged
# PR C: closed. PR D: open, undecided. Neither counts toward cost.
ledger record --ledger "$L" --branch c --base dddddddddddd --run-id C1 --session cse_S2
ledger decide --ledger "$L" --run-id C1 --result closed
ledger record --ledger "$L" --branch d --base eeeeeeeeeeee --run-id D1 --session S3
ledger stats --ledger "$L" --usage "$U"
assert_exit 0 "stats reports"
assert_contains "$output" "run-ledger: runs=5 prs=4 merged=2 closed=1 open=1" "runs are grouped into PRs by parent_run_id"
assert_contains "$output" "run-ledger: first_pass_rate=1/3 (33%)" "first pass: merged in one run with no changes requested, over merged plus closed"
assert_contains "$output" "run-ledger: attempts_per_merged_pr=1.50" "attempts: runs per merged PR"
assert_contains "$output" "run-ledger: cost_per_merged_pr=2.00 (usage store, 2 of 3 sessions estimated)" \
  "cost: (1.00 + 3.00) / 2 from the greatest cumulative line, cse_ and session_ joined, estimates counted"
assert_contains "$output" "run-ledger: tokens_per_merged_pr=input:60 output:120 cache_read:180 cache_write:240" \
  "tokens: the recap's four classes per merged PR, each session once per PR"
ledger stats --ledger "$L" --usage "$U/snapshots/local/2026-12-14.jsonl" --usage "$U/snapshots/cloud"
assert_contains "$output" "cost_per_merged_pr=2.00 (usage store" "a file and a directory, repeated, join as one store"
ledger stats --ledger "$L" --usage "$U/snapshots/cloud/2026-12-07.jsonl" --usage "$U/snapshots/local" --usage "$U/snapshots/cloud/2026-12-14.jsonl"
assert_contains "$output" "cost_per_merged_pr=2.00 (usage store" "a session in two --usage paths takes the greatest cost across both"
ledger stats --ledger "$L"
assert_contains "$output" "cost_per_merged_pr=unknown — no usage store (pass --usage)" "without --usage the cost says why it is unknown"
assert_contains "$output" "tokens_per_merged_pr=unknown — no usage store (pass --usage)" "and so do the tokens"
assert_contains "$output" "first_pass_rate=1/3 (33%)" "while every count and rate still reports"
rm "$L/A1.json"
ledger stats --ledger "$L"
assert_contains "$output" "first_pass_rate=0/2 (0%)" "removing a record changes the report: nothing is a stored total"
assert_contains "$output" "attempts_per_merged_pr=2.00" "attempts follow the records"

ledger stats --ledger "$BOX/empty-ledger" --usage "$U"
assert_exit 0 "an empty ledger reports"
assert_contains "$output" "first_pass_rate=unknown — no decided PRs" "no decided PR: the rate is unknown, never 0%"
assert_contains "$output" "cost_per_merged_pr=unknown — no merged PRs" "no merged PR: the cost is unknown"

printf '{"schema": "run-ledger/9", "run_id": "bad"}\n' > "$L/bad.json"
assert_refused 1 "bad.json" "a record with an unknown schema stops stats, naming the file" -- \
  "$PY" "$SCRIPT" stats --ledger "$L"
printf 'not json' > "$L/bad.json"
assert_refused 1 "bad.json" "an unreadable record stops stats, naming the file" -- \
  "$PY" "$SCRIPT" stats --ledger "$L"
rm "$L/bad.json"
sed 's/"run_id": "D1"/"run_id": "D9"/' "$L/D1.json" > "$L/D2.json"
assert_refused 1 "D2.json" "a record whose run id differs from its file name is refused" -- \
  "$PY" "$SCRIPT" stats --ledger "$L"
rm "$L/D2.json"
printf '{"sch' > "$L/.tmp-crashed.json"
ledger stats --ledger "$L"
assert_exit 0 "a temp file a crashed write left behind is not a record"
rm "$L/.tmp-crashed.json"

L="$BOX/cycle"
ledger record --ledger "$L" --branch x --base 111111111111 --run-id X1 --parent X2
ledger record --ledger "$L" --branch x --base 222222222222 --run-id X2 --parent X1
assert_refused 1 "parent cycle through" "a parent cycle is refused, naming the runs" -- "$PY" "$SCRIPT" stats --ledger "$L"
end_case

begin_case "unknown"
L="$BOX/unknown"; U="$BOX/usage-unknown"
usage "$U/s.jsonl" "S2:2.0:list:10,20,30,40" "S4:null:unpriced:1,1,1,1"
ledger record --ledger "$L" --branch u --base aaaaaaaaaaaa --run-id U1 --session NOLINE
ledger decide --ledger "$L" --run-id U1 --result merged
ledger record --ledger "$L" --branch v --base bbbbbbbbbbbb --run-id V1 --session S2
ledger decide --ledger "$L" --run-id V1 --result merged
ledger stats --ledger "$L" --usage "$U"
assert_contains "$output" "cost_per_merged_pr=2.00 (usage store, 0 of 1 sessions estimated; over 1 of 2 merged PRs)" \
  "a PR whose session has no line drops out of the cost, which names the PRs it covers"
assert_contains "$output" "tokens_per_merged_pr=input:10 output:20 cache_read:30 cache_write:40 (over 1 of 2 merged PRs)" \
  "the tokens average over the known PR only"
ledger record --ledger "$L" --branch w --base cccccccccccc --run-id W1 --session S4
ledger decide --ledger "$L" --run-id W1 --result merged
ledger record --ledger "$L" --branch n --base dddddddddddd --run-id N1
ledger decide --ledger "$L" --run-id N1 --result merged
ledger stats --ledger "$L" --usage "$U"
assert_contains "$output" "cost_per_merged_pr=2.00 (usage store, 0 of 1 sessions estimated; over 1 of 4 merged PRs)" \
  "an unpriced session and a run with no session are missing from the cost, never zero"
assert_contains "$output" "tokens_per_merged_pr=input:6 output:10 cache_read:16 cache_write:20 (over 2 of 4 merged PRs)" \
  "an unpriced session's tokens still count: a price is not needed to count them (#574)"
rm "$L/V1.json"
ledger stats --ledger "$L" --usage "$U"
assert_contains "$output" "cost_per_merged_pr=unknown — unpriced on 1 of 3 merged PRs" "with no priced PR the cost says the usage it has is unpriced"
assert_contains "$output" "tokens_per_merged_pr=input:1 output:1 cache_read:1 cache_write:1 (over 1 of 3 merged PRs)" \
  "the unpriced PR alone still gives the tokens"
rm "$L/W1.json"
ledger stats --ledger "$L" --usage "$U"
assert_contains "$output" "tokens_per_merged_pr=unknown — usage missing on 2 of 2 merged PRs" "with no PR that has lines the tokens are unknown too"
end_case

begin_case "usage store refusals"
L="$BOX/unknown"; U="$BOX/bad-usage"; mkdir -p "$U"
assert_refused 1 "$(arg_path "$BOX/absent"): no such file" "a --usage path that does not exist is refused, naming it" -- \
  "$PY" "$SCRIPT" stats --ledger "$L" --usage "$BOX/absent"
for bad in 'not json' '{"session_id":"S","cost_usd":-1,"cost_basis":"list","tokens":{"input":0,"output":0,"cache_read":0,"cache_write":0}}' \
    '{"session_id":"S","cost_usd":1,"cost_basis":"list","tokens":{"input":0,"output":0,"cache_read":0}}' \
    '{"session_id":"S","cost_usd":1,"cost_basis":"list","tokens":{"input":-1,"output":0,"cache_read":0,"cache_write":0}}' \
    '{"session_id":"S","cost_usd":1,"cost_basis":"list","tokens":{"input":1.5,"output":0,"cache_read":0,"cache_write":0}}' \
    '{"session_id":"S","cost_usd":NaN,"cost_basis":"list","tokens":{"input":0,"output":0,"cache_read":0,"cache_write":0}}' \
    '{"session_id":"S","cost_usd":Infinity,"cost_basis":"list","tokens":{"input":0,"output":0,"cache_read":0,"cache_write":0}}' \
    '{"schema":2,"session_id":"S","cost_usd":1,"cost_basis":"list","tokens":{"input":0,"output":0,"cache_read":0,"cache_write":0}}'; do
  printf '{"run_session_id":"R"}\n%s\n' "$bad" > "$U/x.jsonl"
  assert_refused 1 "$(arg_path "$U/x.jsonl"):2" "a malformed session line is refused, naming its file and line: $bad" -- \
    "$PY" "$SCRIPT" stats --ledger "$L" --usage "$U"
done
end_case

begin_case "a Codex session"
# #574: a Codex rollout (tests/fixtures/codex/, captured from Codex CLI 0.179.0)
# reaches the ledger as every session does: the recap's local reader writes its
# line under the id the rollout names, which is `$CODEX_THREAD_ID` inside Codex,
# and `stats --usage` joins it. Codex models have no price, so the tokens are
# known and the cost stays unknown.
RECAP="$(under_test .agents/skills/session-recap/scripts/session_recap.py)"
CODEX_ID="0199f0c1-7a3e-7d20-9b6c-5c0de5f00001"
DATA="$(fixture_repo)"    # the recap fetches its data repository first, so it needs a remote
git clone -q --bare "$DATA" "$BOX/codex-remote.git" 2>/dev/null && git -C "$DATA" remote add origin "$BOX/codex-remote.git"
SESSION_RECAP_NOW="2026-12-15T12:00:00Z" "$PY" "$RECAP" window --data "$DATA" --source laptop-codex --kind local --tz America/Sao_Paulo >/dev/null
run env SESSION_RECAP_NOW="2026-12-15T12:00:00Z" "$PY" "$RECAP" local --data "$DATA" --source laptop-codex --root "$(under_test tests/fixtures/codex/sessions)"
assert_exit 0 "the recap's local reader reads a Codex sessions root"
L="$BOX/codex-ledger"
ledger record --ledger "$L" --branch cx --base aaaaaaaaaaaa --run-id CX1 --session "$CODEX_ID"
assert_exit 0 "record takes the Codex session id"
ledger decide --ledger "$L" --run-id CX1 --result merged
ledger stats --ledger "$L" --usage "$DATA/.pending/laptop-codex/light.jsonl"
assert_contains "$output" "tokens_per_merged_pr=input:2200 output:100 cache_read:800 cache_write:0" \
  "a Codex session's tokens are known: input less cached, cached as cache_read"
assert_contains "$output" "cost_per_merged_pr=unknown — unpriced on 1 of 1 merged PRs" \
  "a Codex model the price table lacks leaves the cost unknown, as unpriced"
end_case

begin_case "the join reads the recap's line shape"
RECAP="$(under_test .agents/skills/session-recap/scripts/session_recap.py)"
same="$("$PY" - "$SCRIPT" "$RECAP" <<'PY'
import importlib.util, sys
def load(name, path):
    spec = importlib.util.spec_from_file_location(name, path); mod = importlib.util.module_from_spec(spec)
    sys.modules[name] = mod; spec.loader.exec_module(mod); return mod
ledger, recap = load("run_ledger", sys.argv[1]), load("session_recap", sys.argv[2])
print(ledger.TOKEN_CLASSES == recap.TOKEN_KEYS, ledger.RECAP_SCHEMA == recap.SCHEMA)
PY
)"
assert_eq "True True" "$same" "run_ledger.py's token classes and snapshot schema match session_recap.py's"
end_case

begin_case "a record holds no usage"
L="$BOX/legacy"; mkdir -p "$L"
printf '{"schema":"run-ledger/1","run_id":"OLD","branch":"o","base_sha":"aaaaaaaaaaaa","spec":null,"pr":1,"parent_run_id":null,"models":{},"slices":[],"tokens":"unknown","cost_usd":"unknown","recorded_at":"2026-12-01T00:00:00Z","human_result":"merged","decisions":["merged"]}\n' > "$L/OLD.json"
assert_refused 1 "OLD.json: carries tokens and cost_usd" "a record with top-level usage is refused, naming the file" -- \
  "$PY" "$SCRIPT" stats --ledger "$L"
printf '{"schema":"run-ledger/1","run_id":"OLD","branch":"o","base_sha":"aaaaaaaaaaaa","spec":null,"pr":1,"parent_run_id":null,"models":{},"slices":[],"sessions":[{"id":"S1","tokens":"unknown"}],"recorded_at":"2026-12-01T00:00:00Z","human_result":"merged","decisions":["merged"]}\n' > "$L/OLD.json"
assert_refused 1 "OLD.json: carries tokens" "a session entry with tokens is refused too" -- \
  "$PY" "$SCRIPT" stats --ledger "$L"
end_case

begin_case "committed records"
# AC4: every record committed under tasks/runs/ is usage-free and loads.
RUNS="$(under_test tasks/runs)"
if [ -d "$RUNS" ]; then
  ledger stats --ledger "$RUNS"
  assert_exit 0 "stats reads every committed record"
  assert_eq "" "$(grep -l -E '"(tokens|cost_usd)"' "$RUNS"/*.json 2>/dev/null)" "no committed record carries tokens or cost_usd"
fi
end_case

begin_case "price table"
COST="$(under_test .agents/skills/eval/scripts/token_cost.py)"
priced="$("$PY" - "$COST" <<'PY'
import importlib.util, sys
spec = importlib.util.spec_from_file_location("token_cost", sys.argv[1]); tc = importlib.util.module_from_spec(spec); spec.loader.exec_module(tc)
print(tc.price("claude-haiku-4-5-20251001") == tc.price("claude-haiku-4-5"), tc.price("claude-opus-5-5")["cache_write_1h"],
      tc.estimate({"claude-opus-5-5": {"output": 1000000}}), tc.estimate({"x": {"output": 1}, "claude-opus-5-5": {"output": 1}}))
PY
)"
assert_eq "True 8.0 (20.0, []) (None, ['x'])" "$priced" \
  "a dated snapshot prices as its model, a one-hour write is 2x input, and one unpriced model makes the estimate None and is named"
end_case

begin_case "wrap-up records a run with no slices"
# #504: `fix`, the producer routines and every other lane that opens a pull
# request without a build record from /wrap-up-session instead. A run with an
# empty `slices` list is valid and counted; recording alone leaves the rates
# unknown, which is the fact the documentation states rather than hides.
L="$BOX/wrapup"
BASE=0123456789abcdef0123456789abcdef01234567
ledger record --ledger "$L" --branch fix/504 --base "$BASE" --spec specs/run-ledger.md
assert_exit 0 "a run with no --slice records"
assert_contains "$output" "record: recorded fix-504-0123456789ab" "the wrap-up record lands on the default run id"
R="$L/fix-504-0123456789ab.json"
assert_file_exists "$R" "a wrap-up-only run writes one record"
empty="$("$PY" -c 'import json,sys; r=json.load(open(sys.argv[1])); print(repr(r["slices"]), r["pr"])' "$R")"
assert_eq "[] None" "$empty" "a run recorded the wrap-up way stores an empty slices list"
ledger stats --ledger "$L"
assert_contains "$output" "runs=1 prs=1 merged=0 closed=0 open=1" "stats counts a no-slice run in runs and as one open PR"
assert_contains "$output" "first_pass_rate=unknown — no decided PRs" "an undecided run keeps the rate unknown"
assert_contains "$output" "attempts_per_merged_pr=unknown — no merged PRs" "and the per-merged-PR totals unknown"
end_case

begin_case "build then wrap-up is one run"
# #504 acceptance: Phase 6 records the build's facts, wrap-up re-runs the same
# call adding --pr. Both derive --base as the fork point
# (`git merge-base <base-branch> HEAD`), so the run id matches and the second
# call rewrites the file instead of minting a second run.
L="$BOX/both"
BASE=0123456789abcdef0123456789abcdef01234567
ledger record --ledger "$L" --branch feat/504 --base "$BASE" --spec specs/x.md \
  --model builder=v4-flash --slice "1 attempts=1 $OK"
assert_exit 0 "Phase 6 records the build"
ledger record --ledger "$L" --branch feat/504 --base "$BASE" --pr 12
assert_exit 0 "wrap-up re-records the same branch and base"
assert_eq "1" "$(ls "$L"/*.json | wc -l | tr -d ' ')" "two calls leave one record file"
ledger stats --ledger "$L"
assert_contains "$output" "runs=1 prs=1 merged=0 closed=0 open=1" "and stats counts one run, not two"
both="$("$PY" -c 'import json,sys; r=json.load(open(sys.argv[1])); print(r["pr"], r["spec"], len(r["slices"]), r["models"]["builder"], r["human_result"])' "$L/feat-504-0123456789ab.json")"
assert_eq "12 specs/x.md 1 v4-flash None" "$both" \
  "the record carries Phase 6's slices, spec and models plus wrap-up's --pr, and still no human result"
end_case

begin_case "stats reads undecided PRs from GitHub"
# Nobody runs `decide` after a merge, so `stats --github` asks GitHub for the
# state of each PR nothing decided. A stub `gh` stands in for the API: PR 1 is
# merged, 2 closed unmerged, 3 still open; 9 makes it fail.
L="$BOX/github"; STUB="$BOX/gh-stub"; mkdir -p "$STUB"
cat > "$STUB/gh" <<'SH'
#!/bin/sh
case "$2" in
  */pulls/1) echo "true closed" ;;
  */pulls/2) echo "false closed" ;;
  */pulls/3) echo "false open" ;;
  *) echo "HTTP 404: Not Found" >&2; exit 1 ;;
esac
SH
chmod +x "$STUB/gh"; exe_shim "$STUB/gh"
B=0123456789abcdef0123456789abcdef01234567
ledger record --ledger "$L" --branch g1 --base "$B" --pr 1
ledger record --ledger "$L" --branch g2 --base "$B" --pr 2
ledger record --ledger "$L" --branch g3 --base "$B" --pr 3
ledger record --ledger "$L" --branch g4 --base "$B"
# A recorded result wins, and its PR is never asked about: the stub fails PR 9.
ledger record --ledger "$L" --branch g5 --base "$B" --pr 9
ledger decide --ledger "$L" --run-id g5-0123456789ab --result closed
run env PATH="$STUB:$PATH" "$PY" "$SCRIPT" stats --ledger "$L" --github
assert_exit 0 "stats --github reports, never querying the decided PR"
assert_contains "$output" "runs=5 prs=5 merged=1 closed=2 open=2" \
  "GitHub's merged and closed states count, a decided result stands, and an open PR or a run with no PR stays open"
assert_contains "$output" "first_pass_rate=1/3 (33%)" "a PR merged in one run with no changes requested is a first pass"
ledger stats --ledger "$L"
assert_contains "$output" "merged=0 closed=1 open=4" "without --github nothing reaches the network and undecided PRs stay open"
"$PY" - "$L/g4-0123456789ab.json" <<'PY'
import json, sys
p = sys.argv[1]; r = json.load(open(p)); r["pr"] = "1/files"; json.dump(r, open(p, "w"))
PY
assert_refused 1 "pr must be a positive integer" "a stored pr that is not a number never reaches the API path" -- \
  env PATH="$STUB:$PATH" "$PY" "$SCRIPT" stats --ledger "$L" --github
"$PY" - "$L/g4-0123456789ab.json" <<'PY'
import json, sys
p = sys.argv[1]; r = json.load(open(p)); r["pr"] = None; json.dump(r, open(p, "w"))
PY
ledger record --ledger "$L" --branch g9 --base "$B" --pr 9
assert_refused 1 "could not read PR #9" "a PR GitHub cannot report stops stats instead of counting it open" -- \
  env PATH="$STUB:$PATH" "$PY" "$SCRIPT" stats --ledger "$L" --github
end_case

begin_case "lane (specs/go-lane-record.md)"
R="$(fixture_repo)"
GO="$(under_test .agents/skills/go/SKILL.md)"
# The example key line in /go § 2 is the format record reads: pin the two together.
KEY="$(grep -m1 '^<!-- go lane=' "$GO")"
assert_eq '<!-- go lane=investigate chain=how,why date=2026-12-22 -->' "$KEY" "/go's lane block example carries the key line"
mkdir -p "$R/tasks"
printf '## Lane: fix — old\n<!-- go lane=fix chain=debug,quality-gate,wrap-up-session date=2026-12-01 -->\n1. x\n' > "$R/tasks/todo.md"
git -C "$R" add tasks/todo.md && git -C "$R" commit -qm base
LB="$(git -C "$R" rev-parse HEAD)"
LF="$R/runs/lane-x-${LB:0:12}.json"
lrec() { run sh -c 'cd "$1" && shift && exec "$@"' sh "$R" "$PY" "$SCRIPT" record --ledger runs --branch lane/x --base "$LB" "$@"; }
lane_of() { "$PY" -c 'import json,sys; print(json.load(open(sys.argv[1])).get("lane"))' "$LF"; }
lrec --lane-from tasks/todo.md
assert_exit 0 "--lane-from records"
assert_eq "None" "$(lane_of)" "a key line already at the base is not this branch's lane"
printf '## Lane: plan — y\n%s\n1. y\n' "$KEY" >> "$R/tasks/todo.md"
lrec --lane-from tasks/todo.md
assert_eq "investigate" "$(lane_of)" "an uncommitted lane block added on the branch sets the lane"
git -C "$R" commit -qam second
printf '## Lane: fix — z\n<!-- go lane=fix chain=debug date=2026-12-22 -->\n' >> "$R/tasks/todo.md"
git -C "$R" commit -qam third
lrec --lane-from tasks/todo.md
assert_eq "fix" "$(lane_of)" "the newest key line the branch added wins"
git -C "$R" reset -q --hard "$LB"
lrec --lane-from tasks/todo.md --pr 3
assert_eq "fix" "$(lane_of)" "a later record with no key line added keeps the stored lane"
lrec --lane perf
assert_eq "perf" "$(lane_of)" "--lane sets the lane explicitly"
rm "$R/tasks/todo.md"
lrec --lane-from tasks/todo.md
assert_eq "perf" "$(lane_of)" "a missing file adds no lane"
printf '%s\n' "$KEY" > "$R/tasks/new.md"
lrec --lane-from tasks/new.md
assert_eq "investigate" "$(lane_of)" "every line of an untracked file is added"
assert_refused 1 "is not a commit" "a base that is not a commit is refused" -- \
  sh -c 'cd "$1" && shift && exec "$@"' sh "$R" "$PY" "$SCRIPT" record --ledger runs --branch lane/x \
  --base deadbeefdeadbeef --lane-from tasks/new.md
assert_refused 2 "is not a lane name" "a lane that is not a lane name is refused" -- \
  "$PY" "$SCRIPT" record --ledger "$R/runs" --branch lane/x --base "$LB" --lane Fix_it
assert_refused 2 "not allowed with" "--lane and --lane-from together are refused" -- \
  "$PY" "$SCRIPT" record --ledger "$R/runs" --branch lane/x --base "$LB" --lane fix --lane-from x
NOGIT="$BOX/nogit"; mkdir -p "$NOGIT"
assert_refused 1 "--lane-from" "--lane-from outside a git work tree is refused, never skipped" -- \
  env GIT_CEILING_DIRECTORIES="$BOX" sh -c 'cd "$1" && shift && exec "$@"' sh "$NOGIT" \
  "$PY" "$SCRIPT" record --ledger runs --branch lane/x --base "$LB" --lane-from todo.md
"$PY" -c 'import json,sys; p=sys.argv[1]; r=json.load(open(p)); r["lane"]="../x"; json.dump(r, open(p, "w"))' "$LF"
assert_refused 1 "invalid lane" "a stored lane that is not a lane name is refused on load" -- \
  "$PY" "$SCRIPT" stats --ledger "$R/runs"
for doc in .agents/skills/wrap-up-session/SKILL.md .agents/skills/build/references/run-ledger.md; do
  assert_file_contains "$(under_test "$doc")" "--lane-from tasks/lanes/<branch-slug>.md" "$doc records the run with the /go lane"
done
end_case

begin_case "review regressions"
assert_file_contains .gitignore 'tasks/runs/*.lock' "operational lock files are not committed with run records"
run "$PY" "$(under_test tests/run-ledger-regressions.py)" "$SCRIPT" \
  "$(under_test .agents/skills/receive-review/SKILL.md)"
assert_exit 0 "two-process finality, stored validation and the executable caller error contract"
end_case

finish
