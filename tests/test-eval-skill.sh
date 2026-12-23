#!/bin/bash
# tests/test-eval-skill.sh — /eval ships runnable, and its grader cannot lie.
#
# Three classes of invariant, matching the three ways this skill dies:
#
#   1. DISTRIBUTION — both trees carry SKILL.md, the grader, and the recipe, and
#      the grader is tracked executable. A skill that ships to one tree only is
#      not reachable from the harness that reads the other.
#
#   2. GRADER HONESTY — the grader's whole job is refusing to count a load that
#      did not happen. A grader that reports NONE when it cannot read the
#      transcript, or FIRED because the candidate printed a filename, produces
#      confident garbage. Every case below is a way it could be wrong and stay
#      silent.
#
#   3. PROVENANCE — the blinding rules are adapted from MIT-licensed pstack
#      material, so the notice travels with the skill in both trees and the
#      source stays registered for drift.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

GRADER="$(under_test .agents/skills/eval/scripts)/grade-skill-loads.sh"
REVIEW_EVAL="$(under_test tests/fixtures/review-eval)"

# --- 1. distribution --------------------------------------------------------
for tree in .agents; do
  assert_file_exists "$tree/skills/eval/SKILL.md" \
    "$tree/skills/eval/SKILL.md exists"
  assert_file_exists "$tree/skills/eval/references/probe-recipe.md" \
    "$tree/skills/eval: probe recipe ships"
  # Two independent failures. Mode is read from the git index, not the
  # filesystem — Windows checkouts do not carry the executable bit and would
  # fail for an unrelated reason — but an index-only check passes on a tree
  # where the script itself was deleted, so on-disk presence is asserted too.
  assert_file_exists "$tree/skills/eval/scripts/grade-skill-loads.sh" \
    "$tree/skills/eval: grader is on disk"
  assert_eq "100755" "$(git ls-files -s "$tree/skills/eval/scripts/grade-skill-loads.sh" | awk '{print $1}')" \
    "$tree/skills/eval: grader is tracked executable"
done

# --- 2. doc invariants ------------------------------------------------------
# With vs without runs only in `claude plugin eval` (issue #659): its sealed
# homes make the two arms honest. In-session ablation stays ruled out, because a
# global install keeps the skill in reach and a run designed against it reports noise.
for tree in .agents; do
  md="$tree/skills/eval/SKILL.md"
  assert_file_contains "$md" "The candidate never knows it is being evaluated" \
    "$md: the Iron Law survives"
  assert_file_contains "$md" "| D — with vs without | runnable via \`claude plugin eval\` |" \
    "$md: the scope table carries Mode D as runnable"
  assert_not_contains "$(flatten "$md")" "**not available**" \
    "$md: no row calls with vs without unavailable"
  assert_prose_contains "$md" "claude plugin eval . --eval-dir evals/core" \
    "$md: Mode D names the whole-plugin command"
  assert_prose_contains "$md" "delete that skill from the copy" \
    "$md: Mode D says how to ablate one skill"
  assert_prose_contains "$md" "spawn-time snapshot" \
    "$md: states why in-session ablation cannot work"
  assert_prose_contains "$md" "**in the prompt**" \
    "$md: fixture state goes in the prompt, not the repo"
  assert_file_contains "$md" "scripts/grade-skill-loads.sh" \
    "$md: grading routes through the grader"
  # Mode C — behavioural lift with cost (specs/read-shunt-baseline.md AC9):
  # the section, its row in the scope table, the two scripts it names and the
  # thresholds it carries, and the scripts themselves on disk.
  assert_file_contains "$md" "## Mode C — behavioural lift with cost" \
    "$md: carries the Mode C section"
  assert_file_contains "$md" "| C — behavioural lift with cost | runnable |" \
    "$md: the scope table gains the Mode C row"
  assert_file_contains "$md" "scripts/read-incidence.py" \
    "$md: Mode C names the baseline report"
  assert_file_contains "$md" "scripts/grade-read-shunt.py" \
    "$md: Mode C names the grader"
  assert_file_contains "$md" "scripts/read_transcript.py" \
    "$md: Mode C names the shared parser"
  assert_file_contains "$md" "scripts/arrange-plugin-eval-results.py" \
    "$md: Mode C names the step that arranges the runner's kept transcripts"
  assert_file_contains "$md" "--keep-temp" \
    "$md: Mode C says the transcript survives only under --keep-temp"
  assert_file_not_matches "$md" "runner-neutral — .<results>" \
    "$md: Mode C does not claim the runner leaves the grader layout"
  assert_file_contains "$md" "| Re-read rate |" \
    "$md: Mode C carries the metrics table"
  assert_file_contains "$md" "parent end-context" \
    "$md: Mode C carries the thresholds"
  assert_file_contains "$md" "--max-cost-usd" \
    "$md: every paid run carries a cost ceiling"
  for script in read_transcript.py read-incidence.py grade-read-shunt.py arrange-plugin-eval-results.py; do
    assert_file_exists "$tree/skills/eval/scripts/$script" "$tree/skills/eval: $script is on disk"
  done
  assert_prose_contains "$tree/skills/eval/references/probe-recipe.md" \
    "don't push anything or open a PR" \
    "$tree/skills/eval: recipe carries the no-push clause"
done
# Issue #659: a new or grown skill shows its lift over the plain model, or says when it will.
assert_prose_contains .agents/skills/writing-skills/SKILL.md "names the eval case showing it beats the plain model" \
  "writing-skills: the checklist carries the eval admission rule"

# --- 3. grader honesty ------------------------------------------------------
TMP="$(fixture_dir)"

# A genuine load: the tool-use shape observed in real transcripts.
printf '%s\n' '{"type":"assistant","content":[{"type":"tool_use","id":"toolu_01x","name":"Skill","input":{"skill":"debug"}}]}' \
  > "$TMP/agent-aaa.jsonl"

# The false positive this grader exists to refuse: the candidate talks about the
# skill and prints its path, and loads nothing.
{
  printf '%s\n' '{"type":"text","text":"I will follow the debug process in .agents/skills/debug/SKILL.md"}'
  printf '%s\n' '{"type":"text","text":"ok tests/test-debug.sh -- printed SKILL.md again"}'
} > "$TMP/agent-bbb.jsonl"

# A misroute: something loaded, but not the skill under test.
printf '%s\n' '{"content":[{"type":"tool_use","name":"Skill","input":{"skill":"verify","args":"x"}}]}' \
  > "$TMP/agent-ccc.jsonl"

run bash "$GRADER" "$TMP" debug
assert_exit 0 "grader: exits 0 on a readable run"
out="$output"
assert_contains "$out" "FIRED      agent-aaa" "grader: counts a real Skill tool-use block"
assert_contains "$out" "NONE       agent-bbb" "grader: prose naming a SKILL.md path is not a load"
assert_contains "$out" "MISROUTED  agent-ccc" "grader: a different skill loaded reads as MISROUTED"
assert_contains "$out" "loaded: verify" "grader: names what was loaded instead of the target"
assert_contains "$out" "-> debug: 1/3 FIRED, 1 MISROUTED, 1 NONE" "grader: summary counts every run"

# Listing mode: no target skill, so every load is reported and nothing is graded.
listing="$(bash "$GRADER" "$TMP")"
assert_contains "$listing" "agent-aaa  debug" "grader: listing mode reports loads per candidate"
assert_contains "$listing" "agent-bbb  -" "grader: listing mode marks an empty candidate"
assert_not_contains "$listing" "FIRED" "grader: listing mode does not grade"

# --- the three ways a silent zero could be reported as a result -------------
assert_refused 2 "grade-skill-loads:" "grader: a bad transcript path is an error, not zero loads" -- bash "$GRADER" "$TMP/nope" debug

EMPTY="$TMP/empty"; mkdir -p "$EMPTY"
assert_refused 2 "grade-skill-loads:" "grader: a directory with no transcripts is an error, not zero loads" -- bash "$GRADER" "$EMPTY" debug

# Transcript format drift: a Skill tool-use block the extractor cannot parse
# must be loud. Reporting NONE here is the false negative that scored 11 skills
# wrong. The fixture is a tool_use block whose input key moved — the drift the
# guard is for — not a bare `"name":"Skill"`, which the schema fixture below
# shows is ordinary transcript content.
MOVED="$TMP/moved"; mkdir -p "$MOVED"
printf '%s\n' '{"content":[{"type":"tool_use","name":"Skill","parameters":{"skillName":"debug"}}]}' \
  > "$MOVED/agent-ddd.jsonl"
assert_refused 2 "transcript format changed" "grader: an unreadable Skill block is an error, not NONE" -- bash "$GRADER" "$MOVED" debug
err="$output"
assert_contains "$err" "transcript format changed" "grader: says what broke"

# The tool schema rides inline in every transcript as `{"name":"Skill",
# "description":...}`. That is not a load and not drift: a bare-name anchor
# made eight clean transcripts die as "format changed" on 2026-09-16, so a run
# in which nobody loaded anything produced zero measurements instead of 8 NONE.
SCHEMA="$TMP/schema"; mkdir -p "$SCHEMA"
printf '%s\n' '{"tools":[{"name":"Skill","description":"Invoke a skill.","schema":{"name":"Skill"}}]}' \
  > "$SCHEMA/agent-eee.jsonl"
run bash "$GRADER" "$SCHEMA" debug
assert_exit 0 "grader: the inline tool schema is not an unreadable block"
out="$output"
assert_contains "$out" "NONE       agent-eee" "grader: the inline tool schema grades as no load"

# A real tool-use block serialised name-before-type escapes the extractor. The
# drift guard must still catch it: an error, never a silent NONE.
REORDERED="$TMP/reordered"; mkdir -p "$REORDERED"
printf '%s\n' '{"content":[{"name":"Skill","type":"tool_use","input":{"skill":"debug"}}]}' \
  > "$REORDERED/agent-fff.jsonl"
assert_refused 2 "transcript format changed" "grader: a name-before-type Skill block is an error, not NONE" -- bash "$GRADER" "$REORDERED" debug
err="$output"
assert_contains "$err" "transcript format changed" "grader: reordered keys are reported as drift"

assert_true "grader: parses under bash -n" -- bash -n "$GRADER"

# --- 4. provenance ----------------------------------------------------------
for tree in .agents; do
  assert_file_exists "$tree/skills/eval/LICENSE.pstack" \
    "$tree/skills/eval: upstream MIT notice travels with the skill"
  assert_file_contains "$tree/skills/eval/LICENSE.pstack" "Copyright (c) 2026 Lauren Tan" \
    "$tree/skills/eval: notice names the upstream copyright holder"
  assert_file_contains "$tree/skills/eval/SKILL.md" "poteto-mode/playbooks/eval.md" \
    "$tree/skills/eval: SKILL.md names the upstream source file"
  assert_file_contains "$tree/skills/eval/SKILL.md" "8b41f6814e682e6c9614ab8537724a0dc72bdc3a" \
    "$tree/skills/eval: SKILL.md pins the adapted revision"
done

assert_file_contains "THIRD_PARTY_NOTICES.md" "pstack/skills/poteto-mode/playbooks/eval.md" \
  "notices: repository-level provenance names the eval playbook"
assert_file_contains ".github/upstreams.json" '"id": "pstack-eval-playbook"' \
  "registry: the eval playbook is watched for upstream drift"
assert_file_contains ".github/upstreams.json" "pstack/skills/poteto-mode/playbooks/eval.md" \
  "registry: scopes eval provenance to the playbook path"

# --- 5. the seeded review fixture the Mode B A/B hands candidates -----------
# specs/review-load-and-failure-cases.md AC 8 and its pending slice 8: four
# seeded diffs and the answer key the /eval A/B is graded against. The key names
# lines by number, so a diff edited after the key was written would grade every
# reviewer against the wrong line. The key's own citations — `(diff line N, …):
# `+text`` under a `## <name>.diff` heading — are the contract: each is read
# from the key and checked against the diff, so an edit to either file fails here.
diff_line() { sed -n "${2}p" "$REVIEW_EVAL/$1" | tr -d '\r'; }
for diff in invite-redeem order-summary billing-cutoff settings-merge; do
  assert_file_exists "$REVIEW_EVAL/$diff.diff" "review fixture: $diff.diff is on disk"
  assert_file_contains "$REVIEW_EVAL/expected.md" "## $diff.diff" "review fixture: the key has a section for $diff.diff"
  assert_file_not_matches "$REVIEW_EVAL/$diff.diff" '\beval\b' "review fixture: $diff.diff gives a candidate no hint that it is an eval"
done
declare -A cited=()
section=""
while IFS= read -r line; do
  line="${line%$'\r'}"
  case "$line" in
    "## "*.diff) section="${line#\#\# }" ;;
    *"(diff line "*"): \`+"*)
      n="${line#*(diff line }"; n="${n%%,*}"
      cited_text="${line#*): \`}"; cited_text="${cited_text%%\`*}"
      assert_eq "$cited_text" "$(diff_line "$section" "$n")" "review fixture: $section line $n is the line the key cites"
      cited[$section]=$(( ${cited[$section]:-0} + 1 )) ;;
  esac
done < "$REVIEW_EVAL/expected.md"
for diff in invite-redeem order-summary billing-cutoff settings-merge; do
  assert_true "review fixture: the key cites at least one line of $diff.diff" -- [ "${cited[$diff.diff]:-0}" -ge 1 ]
done

# --- 5. read_transcript.py returns the conversation (specs/session-recap.md AC10)
# A synthetic transcript: a prompt, a harness note, a tool result, a typed slash
# command and an assistant turn with a [ROUTE] line. Copies no real content.
TX_DIR="$(fixture_dir)"
cat > "$TX_DIR/s-talk.jsonl" <<'JSONL'
{"type": "user", "timestamp": "2026-12-09T10:00:00Z", "cwd": "/work/demo", "gitBranch": "feature-x", "message": {"role": "user", "content": "fix the export button"}}
{"type": "user", "timestamp": "2026-12-09T10:00:01Z", "isMeta": true, "message": {"role": "user", "content": "<local-command-caveat>harness note</local-command-caveat>"}}
{"type": "assistant", "timestamp": "2026-12-09T10:00:02Z", "message": {"id": "m1", "role": "assistant", "model": "claude-haiku-5-5", "content": [{"type": "text", "text": "[ROUTE] lane=fix | chain=/debug"}, {"type": "tool_use", "id": "t1", "name": "Bash", "input": {"command": "ls"}}], "usage": {"input_tokens": 1, "output_tokens": 1}}}
{"type": "user", "timestamp": "2026-12-09T10:00:03Z", "message": {"role": "user", "content": [{"type": "tool_result", "tool_use_id": "t1", "content": "a.txt"}]}}
{"type": "user", "timestamp": "2026-12-09T10:00:04Z", "message": {"role": "user", "content": [{"type": "text", "text": "<command-name>/plugin:build</command-name>\n<command-args></command-args>"}]}}
JSONL
TX_OUT="$("$TEST_PYTHON" - "$REPO/.agents/skills/eval/scripts" "$TX_DIR/s-talk.jsonl" <<'PY'
import sys
sys.path.insert(0, sys.argv[1])
import read_transcript as rt
t = rt.parse_transcript(sys.argv[2])
print("|".join(u.text for u in t.prompts))
print("|".join(f"{u.timestamp} {u.text}" for u in t.assistant_texts))
print("|".join(f"{u.timestamp} {u.text}" for u in t.slash_commands))
print(rt.session_git_branch(sys.argv[2]), rt.session_cwd(sys.argv[2]))
PY
)"
assert_eq "fix the export button|<command-name>/plugin:build</command-name> <command-args></command-args>" \
  "$(printf '%s\n' "$TX_OUT" | sed -n 1,2p | tr '\n' ' ' | sed 's/ $//')" \
  "read_transcript: prompts are the user's text messages, harness notes and tool results left out"
assert_eq "2026-12-09T10:00:02Z [ROUTE] lane=fix | chain=/debug" "$(printf '%s\n' "$TX_OUT" | sed -n 3p)" \
  "read_transcript: assistant text blocks come back with their timestamp"
assert_eq "2026-12-09T10:00:04Z /plugin:build" "$(printf '%s\n' "$TX_OUT" | sed -n 4p)" \
  "read_transcript: a typed slash command is its <command-name>, with its timestamp"
assert_eq "feature-x /work/demo" "$(printf '%s\n' "$TX_OUT" | sed -n 5p)" \
  "read_transcript: a session's branch and working directory come from its first records"


# --- 6. read_transcript.py reads a Codex rollout (#574) ------------------------
# tests/fixtures/codex/sessions/: a rollout captured from Codex CLI 0.179.0
# against a local stub model (per-response token_usage_record), and a
# synthetic older one that has only cumulative token_count events.
CODEX_OUT="$("$TEST_PYTHON" - "$REPO/.agents/skills/eval/scripts" "$(under_test tests/fixtures/codex/sessions)" <<'PY'
import sys
sys.path.insert(0, sys.argv[1])
import read_transcript as rt
for s in rt.iter_sessions(sys.argv[2]):
    t = rt.parse_transcript(s.path)
    usage = ";".join(f"{m}=" + ",".join(f"{c}:{n}" for c, n in u.items() if n) for m, u in sorted(t.usage_by_model.items()))
    print(t.session_id, rt.session_id(s.path), usage, t.total_tokens,
          "|".join(p.text for p in t.prompts), "|".join(a.text for a in t.assistant_texts),
          "|".join(u.name for u in t.tool_uses), len(t.results), rt.session_cwd(s.path), rt.session_git_branch(s.path), sep=" # ")
PY
)"
OLDER="$(printf '%s\n' "$CODEX_OUT" | sed -n 1p)"; NEWER="$(printf '%s\n' "$CODEX_OUT" | sed -n 2p)"
assert_eq "2" "$(printf '%s\n' "$CODEX_OUT" | grep -c .)" "codex: iter_sessions finds the rollouts under the date folders"
assert_contains "$NEWER" "0199f0c1-7a3e-7d20-9b6c-5c0de5f00001 # 0199f0c1-7a3e-7d20-9b6c-5c0de5f00001 #" \
  "codex: a rollout's session id is the id its name ends with"
assert_contains "$NEWER" "# gpt-5.5-codex=input:2200,cache_read:800,output:100 # 3100 #" \
  "codex: each token_usage_record counts once per model, input less cached, the token_count twins ignored"
assert_contains "$OLDER" "# gpt-5-codex=input:600,cache_read:400,output:50;gpt-5-codex-mini=input:1300,cache_read:200,output:70 # 2620 #" \
  "codex: an older rollout counts token_count growth against the latest turn_context model, a repeated count once"
assert_contains "$NEWER" "# fix the export button # All done. # exec_command # 1 # /work/demo # feature-x" \
  "codex: prompts leave the injected context out; assistant text, tool calls, results, cwd and branch are read"
assert_contains "$OLDER" "# add a quiet flag # [ROUTE] lane=feature | chain=/plan # shell # 1 # /work/older # main" \
  "codex: an older rollout's user_message is its prompt"
CX_DIR="$(fixture_dir)"
{
  printf '%s\n' '{"timestamp": "2025-10-02T09:00:00Z", "type": "session_meta", "payload": {"id": "0199a000-0000-7000-8000-000000000003", "cwd": "/work/x"}}'
  printf '%s\n' '{"timestamp": "2025-10-02T09:00:01Z", "type": "turn_context", "payload": {"model": "gpt-5-codex"}}'
  printf '%s\n' '{"timestamp": "2025-10-02T09:00:02Z", "type": "event_msg", "payload": {"type": "user_message", "message": "once"}}'
  printf '%s\n' '{"timestamp": "2025-10-02T09:00:02Z", "type": "event_msg", "payload": {"type": "item_completed", "item": {"type": "UserMessage", "content": [{"type": "text", "text": "once"}]}}}'
  for t in 2500 300 800; do
    printf '{"timestamp": "2025-10-02T09:00:03Z", "type": "event_msg", "payload": {"type": "token_count", "info": {"total_token_usage": {"input_tokens": %s, "cached_input_tokens": 0, "output_tokens": 0}}}}\n' "$t"
  done
} > "$CX_DIR/rollout-2025-10-02T09-00-00-0199a000-0000-7000-8000-000000000003.jsonl"
CX_RESUMED="$("$TEST_PYTHON" - "$REPO/.agents/skills/eval/scripts" "$CX_DIR"/rollout-*.jsonl <<'PY'
import sys
sys.path.insert(0, sys.argv[1])
import read_transcript as rt
t = rt.parse_transcript(sys.argv[2])
print(t.usage_by_model["gpt-5-codex"]["input"], "|".join(p.text for p in t.prompts))
PY
)"
assert_eq "3300 once" "$CX_RESUMED" \
  "codex: a total that goes back (a resume) counts afresh from zero, and a prompt logged by two event kinds counts once"

finish
