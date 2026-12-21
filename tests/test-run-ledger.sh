#!/bin/bash
# tests/test-run-ledger.sh — .agents/skills/build/scripts/run_ledger.py
# (specs/run-ledger.md AC1–AC4): one JSON record per run under tasks/runs/,
# totals derived from the records only, idempotent by run id, a final human
# decision never overwritten, and missing tokens or cost shown as unknown.
# #566/#535: `--session` stores the session id with the tokens its transcript
# billed per model and class; stats prices them.
. "$(dirname "$0")/lib.sh"

PY="$TEST_PYTHON"   # resolved once in tests/lib.sh
SCRIPT="$(under_test .agents/skills/build/scripts/run_ledger.py)"
BOX="$(fixture_dir)"
OK="agent_result=True verification_result=True slice_result=True SUCCEEDED"
ledger() { run "$PY" "$SCRIPT" "$@"; }

# A Claude Code config dir with synthetic session transcripts, one per argument
# `<session>:<model>[:fast]`. Each session's main loop bills one message twice
# logged (counted once) plus a `<synthetic>` turn; S1 also has a sub-agent file.
#   <model> message: input 10000, cache writes 100000 (60000 one-hour), cache reads 1000000, output 50000
#   S1's sub-agent:  claude-haiku-5-5, input 5000, output 5000
export CLAUDE_CONFIG_DIR="$BOX/claude"
transcripts() {
  "$PY" - "$CLAUDE_CONFIG_DIR/projects/-work" "$@" <<'PY'
import json, os, sys
root = sys.argv[1]
def line(mid, model, usage, **extra):
    return json.dumps({"type": "assistant", "message": {"id": mid, "model": model, "usage": usage,
                       "content": [{"type": "text", "text": "x"}]}, **extra}) + "\n"
for spec in sys.argv[2:]:
    sid, model, *fast = spec.split(":")
    usage = {"input_tokens": 10000, "cache_creation_input_tokens": 100000,
             "cache_creation": {"ephemeral_5m_input_tokens": 40000, "ephemeral_1h_input_tokens": 60000},
             "cache_read_input_tokens": 1000000, "output_tokens": 50000}
    if fast:
        usage["speed"] = "fast"
    os.makedirs(root, exist_ok=True)
    with open(os.path.join(root, sid + ".jsonl"), "w") as fh:
        fh.write(line("m1", model, usage) + line("m1", model, usage))
        fh.write(line("m2", "<synthetic>", {"input_tokens": 0, "output_tokens": 0}))
    if sid == "S1":
        os.makedirs(os.path.join(root, sid, "subagents"), exist_ok=True)
        with open(os.path.join(root, sid, "subagents", "agent-a.jsonl"), "w") as fh:
            fh.write(line("a1", "claude-haiku-5-5", {"input_tokens": 5000, "output_tokens": 5000}, isSidechain=True))
PY
}
transcripts S1:claude-sonnet-5-5 S2:claude-opus-5-5 S3:claude-opus-5-5:fast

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
assert_eq '[{"id": "S1", "tokens": {"claude-haiku-5-5": {"cache_read": 0, "cache_write_1h": 0, "cache_write_5m": 0, "input": 5000, "output": 5000}, "claude-sonnet-5-5": {"cache_read": 1000000, "cache_write_1h": 60000, "cache_write_5m": 40000, "input": 10000, "output": 50000}}}]' \
  "$sess" "--session stores the session id with its transcript's and sub-agents' tokens per model and billing class, each message once, no synthetic turn"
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
  assert_exit 2 "$gone is no longer an option: tokens come from the transcript"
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
L="$BOX/stats"
# Session costs at the table's prices: S1 (Sonnet 5.5 + Haiku 5.5 sub-agent)
#   10000*2 + 40000*2.5 + 60000*4 + 1000000*0.1 + 50000*10 = 960000 µ$, + 5000*0.1 + 5000*0.5 = 3000 µ$ -> $0.963
# S2 (Opus 5.5): 10000*4 + 40000*5 + 60000*8 + 1000000*0.2 + 50000*20 = 1920000 µ$ -> $1.920
# PR A: one run, merged first time (first pass), session S1.
ledger record --ledger "$L" --branch a --base aaaaaaaaaaaa --run-id A1 --session S1
ledger decide --ledger "$L" --run-id A1 --result merged
# PR B: changes requested, then a rework run that merged. B1 ran in S1 and S2,
# B2 in S2 again: each session counts once per PR, so PR B is S1 + S2 = $2.883.
ledger record --ledger "$L" --branch b --base bbbbbbbbbbbb --run-id B1 --session S1
ledger record --ledger "$L" --branch b --base bbbbbbbbbbbb --run-id B1 --session S2
ledger decide --ledger "$L" --run-id B1 --result changes_requested
ledger record --ledger "$L" --branch b --base cccccccccccc --run-id B2 --parent B1 --session S2
ledger decide --ledger "$L" --run-id B2 --result merged
# PR C: closed. PR D: open, undecided. Neither counts toward cost.
ledger record --ledger "$L" --branch c --base dddddddddddd --run-id C1 --session S2
ledger decide --ledger "$L" --run-id C1 --result closed
ledger record --ledger "$L" --branch d --base eeeeeeeeeeee --run-id D1 --session S3
ledger stats --ledger "$L"
assert_exit 0 "stats reports"
assert_contains "$output" "run-ledger: runs=5 prs=4 merged=2 closed=1 open=1" "runs are grouped into PRs by parent_run_id"
assert_contains "$output" "run-ledger: first_pass_rate=1/3 (33%)" "first pass: merged in one run with no changes requested, over merged plus closed"
assert_contains "$output" "run-ledger: attempts_per_merged_pr=1.50" "attempts: runs per merged PR"
assert_contains "$output" "run-ledger: cost_per_merged_pr=1.92 (estimate, prices of " "cost: (0.963 + 2.883) / 2 merged PRs, labelled an estimate"
assert_contains "$output" "run-ledger: tokens_per_merged_pr=input:20000 cache_write_5m:60000 cache_write_1h:90000 cache_read:1500000 output:80000" \
  "tokens: every billing class per merged PR, each session once per PR"
rm "$L/A1.json"
ledger stats --ledger "$L"
assert_contains "$output" "first_pass_rate=0/2 (0%)" "removing a record changes the report: nothing is a stored total"
assert_contains "$output" "attempts_per_merged_pr=2.00" "attempts follow the records"

ledger stats --ledger "$BOX/empty-ledger"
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
L="$BOX/unknown"
ledger record --ledger "$L" --branch u --base aaaaaaaaaaaa --run-id U1 --session NOTRANSCRIPT
assert_exit 0 "a session with no transcript still records"
assert_contains "$output" "tokens unknown for session NOTRANSCRIPT — no Claude Code transcript" "and says why its tokens are unknown"
unk="$("$PY" -c 'import json,sys; r=json.load(open(sys.argv[1])); print(json.dumps(r["sessions"]))' "$L/U1.json")"
assert_eq '[{"id": "NOTRANSCRIPT", "tokens": "unknown"}]' "$unk" "a session without a transcript stores tokens unknown, never 0"
ledger decide --ledger "$L" --run-id U1 --result merged
ledger record --ledger "$L" --branch v --base bbbbbbbbbbbb --run-id V1 --session S2
ledger decide --ledger "$L" --run-id V1 --result merged
ledger stats --ledger "$L"
assert_contains "$output" "cost_per_merged_pr=1.92 (estimate" "a PR with an unknown session drops out of the cost: the mean is over the known PR only"
assert_contains "$output" "; over 1 of 2 merged PRs)" "and the cost names the PRs it covers"
assert_contains "$output" "tokens_per_merged_pr=input:10000 " "the tokens average over the known PR only, not over every merged PR"
assert_contains "$output" "(over 1 of 2 merged PRs)" "and name the PRs they cover"
assert_not_contains "$output" "cost_per_merged_pr=0" "an unknown PR is never counted as zero"
ledger record --ledger "$L" --branch u --base aaaaaaaaaaaa --run-id U1 --session S1
"$PY" -c 'import json,sys; r=json.load(open(sys.argv[1])); r["sessions"]=[e for e in r["sessions"] if e["id"]!="NOTRANSCRIPT"]; json.dump(r,open(sys.argv[1],"w"))' "$L/U1.json"
ledger stats --ledger "$L"
assert_contains "$output" "cost_per_merged_pr=1.44 (estimate" "once every session is known the cost is the mean of the PRs"
assert_not_contains "$output" "over " "and names no partial coverage"

L="$BOX/legacy"
mkdir -p "$L"
printf '{"schema":"run-ledger/1","run_id":"OLD","branch":"o","base_sha":"aaaaaaaaaaaa","spec":null,"pr":1,"parent_run_id":null,"models":{},"slices":[],"tokens":"unknown","cost_usd":"unknown","recorded_at":"2026-12-01T00:00:00Z","human_result":"merged","decisions":["merged"]}\n' > "$L/OLD.json"
ledger stats --ledger "$L"
assert_exit 0 "a record written before sessions existed still reads"
assert_contains "$output" "cost_per_merged_pr=unknown — tokens missing on 1 of 1 merged PRs" "and counts as tokens missing"
assert_contains "$output" "tokens_per_merged_pr=unknown — tokens missing on 1 of 1 merged PRs" "with no known PR the tokens stay unknown too"

L="$BOX/unpriced"
ledger record --ledger "$L" --branch f --base aaaaaaaaaaaa --run-id F1 --session S3
ledger decide --ledger "$L" --run-id F1 --result merged
ledger stats --ledger "$L"
assert_contains "$output" "cost_per_merged_pr=unknown — no price for claude-opus-5-5/fast" "a model with no price makes the cost unknown and names it"
assert_contains "$output" "tokens_per_merged_pr=input:10000" "while the tokens still report"
end_case

begin_case "re-recording a session"
L="$BOX/rerecord"
ledger record --ledger "$L" --branch s --base aaaaaaaaaaaa --run-id R1 --session S2
transcripts S2:claude-sonnet-5-5
ledger record --ledger "$L" --branch s --base aaaaaaaaaaaa --run-id R1 --session S2
models="$("$PY" -c 'import json,sys; r=json.load(open(sys.argv[1])); print(len(r["sessions"]), sorted(r["sessions"][0]["tokens"]))' "$L/R1.json")"
assert_eq "1 ['claude-sonnet-5-5']" "$models" "re-recording a session replaces its entry with the newer count"
mv "$CLAUDE_CONFIG_DIR/projects/-work/S2.jsonl" "$BOX/S2.jsonl.away"
ledger record --ledger "$L" --branch s --base aaaaaaaaaaaa --run-id R1 --session S2
assert_contains "$output" "kept the stored tokens for session S2" "a lost transcript says the stored count stays"
kept="$("$PY" -c 'import json,sys; r=json.load(open(sys.argv[1])); print(sorted(r["sessions"][0]["tokens"]))' "$L/R1.json")"
assert_eq "['claude-sonnet-5-5']" "$kept" "and a later unknown read never overwrites a known count"
mv "$BOX/S2.jsonl.away" "$CLAUDE_CONFIG_DIR/projects/-work/S2.jsonl"
transcripts S2:claude-opus-5-5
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
chmod +x "$STUB/gh"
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

begin_case "review regressions"
assert_file_contains .gitignore 'tasks/runs/*.lock' "operational lock files are not committed with run records"
run "$PY" "$(under_test tests/run-ledger-regressions.py)" "$SCRIPT" \
  "$(under_test .agents/skills/receive-review/SKILL.md)"
assert_exit 0 "two-process finality, stored validation and the executable caller error contract"
end_case

finish
