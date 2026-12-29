#!/bin/bash
# tests/test-quality-receipt.sh — .agents/skills/quality-gate/scripts/receipt.py
# (specs/quality-receipt-closure.md AC 1-3): fingerprint the tasks-excluded
# diff between a branch's merge-base and its working tree, mint a
# quality-receipt/1 whose verdict is derived from findings and never accepted
# as input, and check/approve a stored receipt against the current tree and
# policy.
. "$(dirname "$0")/lib.sh"

PY="$TEST_PYTHON"
RECEIPT="$(under_test .agents/skills/quality-gate/scripts/receipt.py)"
REPO="${RECEIPT%/.agents/skills/quality-gate/scripts/receipt.py}"

BOX="$(fixture_dir)"

# receipt_in <repo> <receipt args...> — the receipt CLI with <repo> as cwd.
receipt_in() { local repo="$1"; shift; ( cd "$repo" && "$PY" "$RECEIPT" "$@" ); }

# feature_repo — a fixture repo on branch "feature" with one commit on
# "main" and one further commit on "feature", so HEAD != the base ref and
# merge-base is the "main" tip.
feature_repo() {
  local dir
  dir="$(fixture_repo)" || exit 143
  git -C "$dir" symbolic-ref HEAD refs/heads/main
  printf 'base\n' > "$dir/base.txt"
  git -C "$dir" add -A
  git -C "$dir" -c commit.gpgsign=false commit -q -m init
  git -C "$dir" checkout -q -b feature
  printf 'feature\n' > "$dir/feature.txt"
  git -C "$dir" add -A
  git -C "$dir" -c commit.gpgsign=false commit -q -m feature
  printf '%s\n' "$dir"
}

fp_field() { # fp_field <n> <fingerprint-output>
  printf '%s\n' "$2" | awk -v n="$1" '{print $n}'
}

# ===========================================================================
printf '\n--- fingerprint ---\n'
# ===========================================================================

REPO1="$(feature_repo)"

run receipt_in "$REPO1" fingerprint --base main
OUT="$output"
assert_exit 0 "fingerprint: exits 0"
WORDS=$(printf '%s' "$OUT" | wc -w | tr -d ' ')
assert_eq "3" "$WORDS" "fingerprint: prints merge-base, tree and fingerprint"

EXPECT_BASE="$(git -C "$REPO1" merge-base HEAD main)"
assert_eq "$EXPECT_BASE" "$(fp_field 1 "$OUT")" "fingerprint: first field is the merge-base"

FP0="$(fp_field 3 "$OUT")"

# --- unchanged by tasks/** ------------------------------------------------
mkdir -p "$REPO1/tasks"
printf 'notes\n' > "$REPO1/tasks/notes.md"
OUT2="$(receipt_in "$REPO1" fingerprint --base main)"
assert_eq "$FP0" "$(fp_field 3 "$OUT2")" "fingerprint: an untracked file under tasks/** does not change it"
git -C "$REPO1" config diff.relative true
assert_eq "$OUT2" "$(receipt_in "$REPO1/tasks" fingerprint --base main)" \
  "fingerprint: a subdirectory and diff.relative cannot hide changes elsewhere in the tree"
git -C "$REPO1" config --unset diff.relative

git -C "$REPO1" add -A
git -C "$REPO1" -c commit.gpgsign=false commit -q -m "tasks bookkeeping"
OUT3="$(receipt_in "$REPO1" fingerprint --base main)"
assert_eq "$FP0" "$(fp_field 3 "$OUT3")" "fingerprint: committing the same non-tasks tree does not change it"

# --- unchanged by diff config --------------------------------------------
git -C "$REPO1" config diff.noprefix true
git -C "$REPO1" config diff.external "echo fake"
OUT4="$(receipt_in "$REPO1" fingerprint --base main)"
assert_eq "$FP0" "$(fp_field 3 "$OUT4")" "fingerprint: diff.noprefix/diff.external config does not change it"
git -C "$REPO1" config --unset diff.noprefix
git -C "$REPO1" config --unset diff.external

# --- changed by a tracked edit --------------------------------------------
printf 'feature changed\n' > "$REPO1/feature.txt"
OUT5="$(receipt_in "$REPO1" fingerprint --base main)"
assert_not_contains "$FP0" "$(fp_field 3 "$OUT5")" "fingerprint: a tracked edit changes it"
git -C "$REPO1" add -A
git -C "$REPO1" -c commit.gpgsign=false commit -q -m "edit feature.txt"
FP1="$(fp_field 3 "$OUT5")"

# --- changed by a line-ending-only edit -----------------------------------
printf 'feature changed\r\n' > "$REPO1/feature.txt"
OUT5B="$(receipt_in "$REPO1" fingerprint --base main)"
assert_not_contains "$FP1" "$(fp_field 3 "$OUT5B")" "fingerprint: a CRLF-only edit changes it"
git -C "$REPO1" checkout -q -- feature.txt

# --- changed by an untracked file -----------------------------------------
printf 'new\n' > "$REPO1/untracked.txt"
OUT6="$(receipt_in "$REPO1" fingerprint --base main)"
assert_not_contains "$FP1" "$(fp_field 3 "$OUT6")" "fingerprint: an untracked file outside tasks/** changes it"
rm -f "$REPO1/untracked.txt"

# --- changed by a specs/ edit ---------------------------------------------
mkdir -p "$REPO1/specs"
printf 'spec\n' > "$REPO1/specs/thing.md"
OUT7="$(receipt_in "$REPO1" fingerprint --base main)"
assert_not_contains "$FP1" "$(fp_field 3 "$OUT7")" "fingerprint: an edit under specs/ changes it (stays in scope)"
rm -rf "$REPO1/specs"

# --- base resolution: omitted, falls back to local main -------------------
run receipt_in "$REPO1" fingerprint
OUT8="$output"
assert_exit 0 "fingerprint: --base omitted resolves a default"
EXPECT_BASE_LOCAL="$(git -C "$REPO1" merge-base HEAD main)"
assert_eq "$EXPECT_BASE_LOCAL" "$(fp_field 1 "$OUT8")" "fingerprint: omitted --base resolves local main when no remote exists"

# --- base resolution: origin/master preferred when present ----------------
git -C "$REPO1" update-ref refs/remotes/origin/master "$(git -C "$REPO1" rev-parse main)"
OUT9="$(receipt_in "$REPO1" fingerprint)"
EXPECT_BASE_ORIGIN="$(git -C "$REPO1" merge-base HEAD refs/remotes/origin/master)"
assert_eq "$EXPECT_BASE_ORIGIN" "$(fp_field 1 "$OUT9")" "fingerprint: omitted --base prefers origin/master over local main"

# ===========================================================================
printf '\n--- write ---\n'
# ===========================================================================

REPO2="$(feature_repo)"
GIT_COMMON_DIR_2="$(git -C "$REPO2" rev-parse --path-format=absolute --git-common-dir)"

# A reviewer's evidence, as a harness leaves it: the reply the gate saved
# (output.md) and the reviewer's own transcript, whose first message is the
# dispatch prompt carrying the review nonce. <extra> lands in the transcript
# only -- the place an inherited builder context shows up.
CLEAN_LENSES='structure: none
deslop: none
security: none
design: none
tests: none
feedback: none'
make_evidence() { # make_evidence <dir> <nonce> <lens-and-findings-body> [extra transcript text]
  mkdir -p "$1"
  printf 'review-nonce: %s\n%s\n' "$2" "$3" > "$1/output.md"
  "$PY" -c 'import json, sys
print(json.dumps({"type": "user", "message": {"role": "user", "content": "Review this change. review-nonce: " + sys.argv[1]}}))
if sys.argv[3]:
    print(json.dumps({"type": "user", "message": {"role": "user", "content": sys.argv[3]}}))
print(json.dumps({"type": "assistant", "message": {"role": "assistant", "content": [{"type": "text", "text": open(sys.argv[2]).read()}]}}))' \
    "$2" "$1/output.md" "${4:-}" > "$1/transcript.jsonl"
}

# mint_nonce <repo> — a fresh nonce pair for <repo>'s branch, into NONCE and CANARY.
mint_nonce() {
  local out
  out="$(receipt_in "$1" nonce)" || exit 1
  NONCE="$(printf '%s\n' "$out" | awk '/^review-nonce: /{print $2}')"
  CANARY="$(printf '%s\n' "$out" | awk '/^builder-canary: /{print $2}')"
  NONCE_REPO="$1"
  NONCE_ROUND="$(printf '%s\n' "$out" | awk '/^round: /{print $2}')"
}

# patch_outcome <in> <out> <python statements over o (the outcome) and r (its review)>
patch_outcome() {
  "$PY" -c 'import json, sys
o = json.load(open(sys.argv[1])); r = o["review"]
exec(sys.argv[3])
json.dump(o, open(sys.argv[2], "w"), indent=1)' "$1" "$2" "$3"
}

# make_outcome writes an outcome for OUTCOME_REPO. <review> is GO for a dispatched
# review with clean evidence, HOLD for an inline review.
make_outcome() { # make_outcome <file> <tree> <must-fix?> <should-fix-count> <review> <tests-exit> <scope-json> <verdict-lie>
  local file="$1" tree="$2" mustfix="$3" shouldfix="$4" review="$5" texit="$6" scope="$7" lie="$8"
  local entries=() i=0 joined="" e ev review_json
  if [ "$mustfix" = "yes" ]; then
    entries+=('{"severity":"MUST-FIX","confidence":100,"autofix_class":"manual","owner":"human","location":"x.py:1","summary":"bad"}')
  fi
  while [ "$i" -lt "$shouldfix" ]; do
    entries+=('{"severity":"SHOULD-FIX","confidence":75,"autofix_class":"manual","owner":"human","location":"x.py:2","summary":"minor"}')
    i=$((i + 1))
  done
  for e in "${entries[@]:-}"; do
    [ -z "$e" ] && continue
    if [ -z "$joined" ]; then joined="$e"; else joined="$joined,$e"; fi
  done
  [ "${NONCE_REPO:-}" = "$OUTCOME_REPO" ] || mint_nonce "$OUTCOME_REPO"
  ev="$file.evidence"
  make_evidence "$ev" "$NONCE" "$CLEAN_LENSES"
  ev="$(native_path "$ev")"
  if [ "$review" = "HOLD" ]; then
    review_json='{"dispatch": "inline", "reason": "no sub-agent dispatch in this harness", "passes": [{"agent": "inline", "output": "'"$ev/output.md"'"}]}'
  else
    review_json='{"dispatch": "dispatched", "passes": [{"agent": "code-reviewer", "dispatch_id": "agent-1", "transcript": "'"$ev/transcript.jsonl"'", "output": "'"$ev/output.md"'"}]}'
  fi
  cat > "$file" <<EOF
{
  "review": $review_json,
  "unresolved": [$joined],
  "tests": {"command": "bash tests/run.sh", "exit": $texit, "tree": "$tree"},
  "scope": $scope
EOF
  if [ -n "$lie" ]; then printf '  ,"verdict": "%s"\n' "$lie" >> "$file"; fi
  printf '}\n' >> "$file"
}

FP_OUT="$(receipt_in "$REPO2" fingerprint --base main)"
TREE2="$(fp_field 2 "$FP_OUT")"
FP2="$(fp_field 3 "$FP_OUT")"
STORE2="$GIT_COMMON_DIR_2/quality-receipts"
OUTCOME_REPO="$REPO2"

# --- valid GO --------------------------------------------------------------
make_outcome "$BOX/outcome-go.json" "$TREE2" no 0 GO 0 '"full"' ""
run receipt_in "$REPO2" write --outcome "$BOX/outcome-go.json"
OUT="$output"
assert_exit 0 "write: a clean outcome exits 0"
assert_contains "$OUT" "receipt: written ${FP2:0:8} verdict GO policy qg1-" "write: prints the written line with verdict GO"
assert_file_contains "$STORE2/$FP2.json" "\"schema\": \"quality-receipt/2\"" "write: stores the schema field"
assert_file_contains "$STORE2/$FP2.json" "\"verdict\": \"GO\"" "write: stores the derived verdict"
assert_file_contains "$STORE2/$FP2.json" "\"fingerprint\": \"$FP2\"" "write: stores its own fingerprint"
BRANCH_SAN="$(git -C "$REPO2" rev-parse --abbrev-ref HEAD | tr '/' '-')"
assert_file_exists "$STORE2/branch-$BRANCH_SAN.json" "write: stores the branch pointer"
assert_file_contains "$STORE2/branch-$BRANCH_SAN.json" "\"fingerprint\": \"$FP2\"" "write: pointer names this fingerprint"
assert_contains "$OUT" "base $(fp_field 1 "$FP_OUT")" "write: identifies the resolved base of the reviewed diff"
assert_contains "$OUT" "round: 1" "write: the branch's first receipt is round 1"
assert_file_contains "$STORE2/branch-$BRANCH_SAN.json" '"round": 1' "write: the pointer records the round"

# set_round <store> <branch> <n>: the pointer as if <n> gate rounds had run on the branch.
set_round() {
  "$TEST_PYTHON" - "$1/branch-$2.json" "$3" <<'PY'
import json, sys
pointer = json.load(open(sys.argv[1]))
pointer["round"] = int(sys.argv[2])
json.dump(pointer, open(sys.argv[1], "w"))
PY
}

# --- review evidence: a dispatched review is accepted only with verifiable evidence
# (specs/single-fresh-reviewer.md AC1, AC3, AC6)
assert_file_contains "$STORE2/$FP2.json" "\"dispatch_id\": \"agent-1\"" "write: the receipt records the reviewer's dispatch id"
assert_file_contains "$STORE2/$FP2.json" "\"output_sha256\": \"" "write: the receipt records the reviewer output's hash"
assert_file_contains "$STORE2/$FP2.json" "\"transcript_sha256\": \"" "write: the receipt records the reviewer transcript's hash"
assert_not_contains "$(cat "$STORE2/$FP2.json")" "\"reviewers\"" "write: the per-phase reviewers list is gone"
assert_not_contains "$(cat "$STORE2/$FP2.json")" "design_verdict" "write: design_verdict is gone"
assert_false "nonce: the review nonce and the builder canary differ" -- [ "$NONCE" = "$CANARY" ]
assert_true "nonce: the review nonce is 32 hex characters" -- bash -c 'printf %s "$1" | grep -Eqx "[0-9a-f]{32}"' _ "$NONCE"

refuse_review() { # refuse_review <name> <python patch> <expected stderr> <label>
  patch_outcome "$BOX/outcome-go.json" "$BOX/outcome-$1.json" "$2"
  run receipt_in "$REPO2" write --outcome "$BOX/outcome-$1.json"
  assert_exit 2 "write: $4 is refused"
  assert_contains "$output" "$3" "write: the refusal for $4 names its reason"
}
refuse_review fork 'r["passes"][0]["agent"] = "fork"' "fork" "a fork as reviewer"
refuse_review noid 'r["passes"][0]["dispatch_id"] = ""' "dispatch_id" "a review with no dispatch id"
refuse_review notranscript 'r["passes"][0]["transcript"] = r["passes"][0]["transcript"] + ".missing"' "transcript" "a review whose transcript does not exist"
refuse_review three 'r["passes"] = r["passes"] * 3' "passes" "three review passes"
refuse_review nodispatch 'r["dispatch"] = "lost"' "review.dispatch" "an unknown dispatch value"

# The cases write paths into JSON, where Git Bash does not convert them for a native Python.
NATIVE_BOX="$(native_path "$BOX")"
make_evidence "$BOX/ev-nononce" "0000" "$CLEAN_LENSES"
refuse_review nononce 'r["passes"][0]["transcript"] = "'"$NATIVE_BOX/ev-nononce/transcript.jsonl"'"' "nonce" "a transcript without this gate's nonce"

make_evidence "$BOX/ev-canary" "$NONCE" "$CLEAN_LENSES" "earlier builder turn: builder-canary: $CANARY"
refuse_review canary 'r["passes"][0]["transcript"] = "'"$NATIVE_BOX/ev-canary/transcript.jsonl"'"' "builder canary" "a transcript that inherited the builder's context"

evidence_case() { # evidence_case <name> <body> — evidence whose output and transcript carry <body>
  make_evidence "$BOX/ev-$1" "$NONCE" "$2"
  patch_outcome "$BOX/outcome-go.json" "$BOX/outcome-$1.json" \
    'r["passes"][0]["transcript"] = "'"$NATIVE_BOX/ev-$1/transcript.jsonl"'"; r["passes"][0]["output"] = "'"$NATIVE_BOX/ev-$1/output.md"'"'
}
FINDING='[SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] x.py:2 — minor'
evidence_case nofeedback "${CLEAN_LENSES%$'\n'feedback: none}"
run receipt_in "$REPO2" write --outcome "$BOX/outcome-nofeedback.json"
assert_exit 2 "write: a review with no feedback line is refused"
assert_contains "$output" "missing lens line: feedback" "write: the refusal names the feedback lens"
evidence_case collapsed 'structure: none | deslop: none | security: none | design: none | tests: none | feedback: none'
run receipt_in "$REPO2" write --outcome "$BOX/outcome-collapsed.json"
assert_exit 2 "write: lens lines collapsed onto one line are refused"
assert_contains "$output" "missing lens line: deslop" "write: the collapsed-lens refusal names the first missing lens"

evidence_case unnumbered "$(printf 'structure: 1 finding\ndeslop: none\nsecurity: none\ndesign: none\ntests: none\nfeedback: none\n%s (lens: structure)' "$FINDING")"
run receipt_in "$REPO2" write --outcome "$BOX/outcome-unnumbered.json"
assert_exit 2 "write: a finding without a number is refused"
assert_contains "$output" "not numbered" "write: the unnumbered refusal says so"

evidence_case untagged "$(printf 'structure: 1 finding\ndeslop: none\nsecurity: none\ndesign: none\ntests: none\nfeedback: none\n1. %s' "$FINDING")"
run receipt_in "$REPO2" write --outcome "$BOX/outcome-untagged.json"
assert_exit 2 "write: a finding without a lens tag is refused"
assert_contains "$output" "(lens: <name>)" "write: the untagged refusal names the tag it wants"

evidence_case miscount "$(printf 'structure: none\ndeslop: none\nsecurity: none\ndesign: none\ntests: none\nfeedback: none\n1. %s (lens: structure)' "$FINDING")"
run receipt_in "$REPO2" write --outcome "$BOX/outcome-miscount.json"
assert_exit 2 "write: a lens line whose count differs from its tagged findings is refused"
assert_contains "$output" "structure: the lens line says 0" "write: the miscount refusal names the lens and both counts"

evidence_case onefinding "$(printf 'structure: 1 finding\ndeslop: none\nsecurity: none\ndesign: none\ntests: none\nfeedback: none\n1. %s (lens: structure)\n  failure: y' "$FINDING")"
run receipt_in "$REPO2" write --outcome "$BOX/outcome-onefinding.json"
assert_exit 0 "write: a review with one numbered, lens-tagged finding is accepted"
assert_file_contains "$STORE2/$FP2.json" "\"structure\": 1" "write: the receipt records the per-lens counts"

evidence_case bold "$(printf -- '- **structure:** none\n**deslop:** none\n**security:** none\n**design:** none\n**tests:** none\n**feedback:** none')"
run receipt_in "$REPO2" write --outcome "$BOX/outcome-bold.json"
assert_exit 0 "write: lens lines in markdown bold or list markup are still lens lines"

patch_outcome "$BOX/outcome-go.json" "$BOX/outcome-twopass.json" \
  'p = dict(r["passes"][0]); p["dispatch_id"] = "agent-2"; r["passes"].append(p)'
run receipt_in "$REPO2" write --outcome "$BOX/outcome-twopass.json"
assert_exit 0 "write: a second independent pass (the depth knob) is accepted"
assert_file_contains "$STORE2/$FP2.json" "\"dispatch_id\": \"agent-2\"" "write: the second pass is recorded"

# --- tie-break: disputes only, every dispute decided, a rejected finding gone (AC4)
evidence_case twofindings "$(printf 'structure: 1 finding\ndeslop: none\nsecurity: none\ndesign: none\ntests: 1 finding\nfeedback: none\n1. %s (lens: structure)\n2. %s (lens: tests)' "$FINDING" "$FINDING")"
cp "$BOX/outcome-twofindings.json" "$BOX/outcome-go.json.disputable"
make_evidence "$BOX/ev-tiebreak" "$NONCE" "1.1: REJECT — the guard exists at x.py:9"
TB='{"agent": "critic", "dispatch_id": "agent-9", "transcript": "'"$NATIVE_BOX/ev-tiebreak/transcript.jsonl"'", "output": "'"$NATIVE_BOX/ev-tiebreak/output.md"'"}'
refuse_disputable() { # as refuse_review, over the two-finding review
  patch_outcome "$BOX/outcome-go.json.disputable" "$BOX/outcome-$1.json" "$2"
  run receipt_in "$REPO2" write --outcome "$BOX/outcome-$1.json"
  assert_exit 2 "write: $4 is refused"
  assert_contains "$output" "$3" "write: the refusal for $4 names its reason"
}
refuse_disputable unknownfinding 'r["disputes"] = [{"finding": "1.7", "reason": "x"}]; r["tiebreak"] = '"$TB" \
  "1.7 is no reported finding" "a dispute naming no reported finding"
refuse_disputable notiebreak 'r["disputes"] = [{"finding": "1.1", "reason": "the guard exists"}]' "tiebreak" "a dispute with no tie-break"
refuse_disputable tiebreakfork 'r["disputes"] = [{"finding": "1.1", "reason": "x"}]; r["tiebreak"] = '"$TB"'; r["tiebreak"]["agent"] = "fork"' \
  "fork" "a forked tie-break"
refuse_disputable undecided 'r["disputes"] = [{"finding": "1.1", "reason": "x"}, {"finding": "1.2", "reason": "y"}]; r["tiebreak"] = '"$TB" \
  "1.2" "a tie-break that leaves a dispute undecided"
refuse_disputable rejectedkept 'r["disputes"] = [{"finding": "1.1", "reason": "x"}]; r["tiebreak"] = '"$TB"'; o["unresolved"] = [{"id": "1.1", "severity": "SHOULD-FIX", "confidence": 75, "autofix_class": "manual", "owner": "agent", "location": "x.py:2", "summary": "minor"}]' \
  "rejected by the tie-break" "a rejected finding left in unresolved"
patch_outcome "$BOX/outcome-go.json.disputable" "$BOX/outcome-decided.json" 'r["disputes"] = [{"finding": "1.1", "reason": "the guard exists"}]; r["tiebreak"] = '"$TB"
run receipt_in "$REPO2" write --outcome "$BOX/outcome-decided.json"
assert_exit 0 "write: a dispute the tie-break decided is accepted"
assert_file_contains "$STORE2/$FP2.json" "\"decision\": \"REJECT\"" "write: the tie-break decision is recorded per dispute"

# --- inline review: allowed, but only an owner's approval makes it valid (AC2)
refuse_review inlinenoreason 'r["dispatch"] = "inline"; r["passes"] = [{"agent": "inline", "output": r["passes"][0]["output"]}]' \
  "review.reason" "an inline review with no reason"
make_outcome "$BOX/outcome-inline.json" "$TREE2" no 0 HOLD 0 '"full"' ""
run receipt_in "$REPO2" write --outcome "$BOX/outcome-inline.json"
assert_exit 0 "write: an inline review with a reason is written"
assert_contains "$output" "verdict HOLD" "write: an otherwise clean inline review derives HOLD"
assert_contains "$output" "receipt: inline review — no sub-agent dispatch in this harness" "write: an inline review is disclosed with its reason"
assert_refused 3 "receipt: stale verdict HOLD" "check: an unapproved inline review is not valid" -- receipt_in "$REPO2" check --base main
receipt_in "$REPO2" approve --fingerprint "$FP2" --by owner >/dev/null
run receipt_in "$REPO2" check --base main
assert_exit 0 "check: the owner's approval makes the inline review valid"
assert_contains "$output" "receipt: valid HOLD-approved" "check: an approved inline review reads HOLD-approved"
make_outcome "$BOX/outcome-go.json" "$TREE2" no 0 GO 0 '"full"' ""
receipt_in "$REPO2" write --outcome "$BOX/outcome-go.json" >/dev/null

# --- MUST-FIX forces STOP regardless of a supplied verdict -----------------
make_outcome "$BOX/outcome-mustfix.json" "$TREE2" yes 0 GO 0 '"full"' "GO"
OUT="$(receipt_in "$REPO2" write --outcome "$BOX/outcome-mustfix.json")"
assert_contains "$OUT" "verdict STOP" "write: an unresolved MUST-FIX forces STOP"
assert_file_contains "$STORE2/$FP2.json" "\"verdict\": \"STOP\"" "write: a supplied verdict of GO is ignored in favor of STOP"

# --- red tests forces STOP -------------------------------------------------
make_outcome "$BOX/outcome-redtests.json" "$TREE2" no 0 GO 1 '"full"' ""
OUT="$(receipt_in "$REPO2" write --outcome "$BOX/outcome-redtests.json")"
assert_contains "$OUT" "verdict STOP" "write: tests.exit != 0 forces STOP"

# A pre-existing failure claim must preserve a failing affected-test run at the base.
BASE2="$(git -C "$REPO2" rev-parse main)"
HEAD2="$(git -C "$REPO2" rev-parse HEAD)"
for invalid_claim in \
  'True' \
  "{'base': '$HEAD2', 'command': 'bash tests/run.sh tests/test-example.sh', 'exit': 1, 'result': 'FAIL example'}" \
  "{'base': '$BASE2', 'exit': 1, 'result': 'FAIL example'}" \
  "{'base': '$BASE2', 'command': 'bash tests/run.sh tests/test-example.sh', 'exit': 1}" \
  "{'base': '$BASE2', 'command': 'bash tests/run.sh tests/test-example.sh', 'exit': 0, 'result': 'PASS example'}"; do
  patch_outcome "$BOX/outcome-redtests.json" "$BOX/outcome-unproved.json" "o['tests']['pre_existing'] = $invalid_claim"
  assert_refused 2 "tests.pre_existing" "write: rejects unproved pre-existing claim $invalid_claim" -- \
    receipt_in "$REPO2" write --outcome "$BOX/outcome-unproved.json"
done

patch_outcome "$BOX/outcome-redtests.json" "$BOX/outcome-proved.json" \
  "o['tests']['pre_existing'] = {'base': '$BASE2', 'command': 'bash tests/run.sh tests/test-example.sh', 'exit': 1, 'result': 'FAIL example'}"
run receipt_in "$REPO2" write --outcome "$BOX/outcome-proved.json"
assert_exit 0 "write: accepts a complete pre-existing claim"
assert_contains "$output" "verdict STOP" "write: base evidence does not override a red reviewed tree"
assert_file_contains "$STORE2/$FP2.json" 'bash tests/run.sh tests/test-example.sh' "receipt: records the base test command"
assert_file_contains "$STORE2/$FP2.json" 'FAIL example' "receipt: records the base test result"

# --- >3 unresolved SHOULD-FIX forces HOLD ----------------------------------
set_round "$STORE2" "$BRANCH_SAN" 1
make_outcome "$BOX/outcome-hold4.json" "$TREE2" no 4 GO 0 '"full"' ""
OUT="$(receipt_in "$REPO2" write --outcome "$BOX/outcome-hold4.json")"
assert_contains "$OUT" "verdict HOLD" "write: more than 3 unresolved SHOULD-FIX forces HOLD"
assert_contains "$OUT" "round: 2" "write: the next receipt on the branch is the next round"
mint_nonce "$REPO2"
assert_eq "3" "$NONCE_ROUND" "nonce: names the round this gate run will record"
make_outcome "$BOX/outcome-hold4.json" "$TREE2" no 4 GO 0 '"full"' ""
make_outcome "$BOX/outcome-mustfix.json" "$TREE2" yes 0 GO 0 '"full"' ""

# --- round 3: SHOULD-FIX are known limits, a MUST-FIX still stops ------------
OUT="$(receipt_in "$REPO2" write --outcome "$BOX/outcome-hold4.json")"
assert_contains "$OUT" "round: 3" "write: the third receipt on the branch is round 3"
assert_contains "$OUT" "verdict GO" "write: from round 3, SHOULD-FIX findings no longer derive HOLD"
assert_file_contains "$STORE2/$FP2.json" '"severity": "SHOULD-FIX"' "write: the round-3 SHOULD-FIX findings stay recorded"
OUT="$(receipt_in "$REPO2" write --outcome "$BOX/outcome-mustfix.json")"
assert_contains "$OUT" "verdict STOP" "write: from round 3, a MUST-FIX still forces STOP"
set_round "$STORE2" "$BRANCH_SAN" 1

# --- exactly 3 SHOULD-FIX stays GO -----------------------------------------
make_outcome "$BOX/outcome-should3.json" "$TREE2" no 3 GO 0 '"full"' ""
OUT="$(receipt_in "$REPO2" write --outcome "$BOX/outcome-should3.json")"
assert_contains "$OUT" "verdict GO" "write: exactly 3 unresolved SHOULD-FIX stays GO"

# --- an inline review with a MUST-FIX is STOP, not HOLD ----------------------
make_outcome "$BOX/outcome-inline-mustfix.json" "$TREE2" yes 0 HOLD 0 '"full"' ""
OUT="$(receipt_in "$REPO2" write --outcome "$BOX/outcome-inline-mustfix.json")"
assert_contains "$OUT" "verdict STOP" "write: an inline review never softens a MUST-FIX below STOP"

# --- schema failure: nothing written, exit 2 -------------------------------
cat > "$BOX/outcome-bad-schema.json" <<'EOF'
{"review": {}, "unresolved": [], "tests": {"exit": 0}, "scope": "full"}
EOF
BEFORE_COUNT=$(ls "$STORE2" | wc -l | tr -d ' ')
assert_refused 2 "receipt: invalid outcome" "write: a schema failure exits 2 and names the refusal" -- \
  receipt_in "$REPO2" write --outcome "$BOX/outcome-bad-schema.json"
AFTER_COUNT=$(ls "$STORE2" | wc -l | tr -d ' ')
assert_eq "$BEFORE_COUNT" "$AFTER_COUNT" "write: a schema failure writes nothing"

# --- tests.tree mismatch: exit 2, nothing written --------------------------
make_outcome "$BOX/outcome-wrongtree.json" "0000000000000000000000000000000000000000000000000000000000000000" no 0 GO 0 '"full"' ""
assert_refused 2 "tests.tree" "write: a tests.tree mismatch exits 2 and names the tree mismatch" -- \
  receipt_in "$REPO2" write --outcome "$BOX/outcome-wrongtree.json"

# --- delta scope with no stored parent: exit 2, nothing written ------------
make_outcome "$BOX/outcome-delta-noparent.json" "$TREE2" no 0 GO 0 '["x.py"]' ""
assert_refused 2 "parent: no stored receipt" "write: a delta scope naming an unstored parent exits 2 and names the missing parent" -- \
  receipt_in "$REPO2" write --outcome "$BOX/outcome-delta-noparent.json" --parent deadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeef

# --- delta receipt: SHOULD-FIX carried back to the nearest approved HOLD ---
REPO2B="$(feature_repo)"
OUTCOME_REPO="$REPO2B"
FP_OUT_B="$(receipt_in "$REPO2B" fingerprint --base main)"
TREE2B="$(fp_field 2 "$FP_OUT_B")"
FP2B="$(fp_field 3 "$FP_OUT_B")"
GIT_COMMON_2B="$(git -C "$REPO2B" rev-parse --path-format=absolute --git-common-dir)"
STORE2B="$GIT_COMMON_2B/quality-receipts"

make_outcome "$BOX/outcome-parent-hold.json" "$TREE2B" no 2 HOLD 0 '"full"' ""
receipt_in "$REPO2B" write --outcome "$BOX/outcome-parent-hold.json" >/dev/null
assert_file_contains "$STORE2B/$FP2B.json" "\"verdict\": \"HOLD\"" "write: parent receipt with 2 unresolved SHOULD-FIX is HOLD"
receipt_in "$REPO2B" approve --fingerprint "$FP2B" --by tester >/dev/null
assert_file_contains "$STORE2B/$FP2B.json" "\"hold_approved_by\": \"tester\"" "approve: records the approver on the parent HOLD"

printf 'delta change\n' > "$REPO2B/feature.txt"
git -C "$REPO2B" add -A
git -C "$REPO2B" -c commit.gpgsign=false commit -q -m "delta change"
FP_OUT_B2="$(receipt_in "$REPO2B" fingerprint --base main)"
TREE2B2="$(fp_field 2 "$FP_OUT_B2")"
FP2B2="$(fp_field 3 "$FP_OUT_B2")"
make_outcome "$BOX/outcome-delta-carry.json" "$TREE2B2" no 2 GO 0 '["feature.txt"]' ""
OUT="$(receipt_in "$REPO2B" write --outcome "$BOX/outcome-delta-carry.json" --parent "$FP2B")"
assert_contains "$OUT" "verdict GO" "write: an approved-HOLD parent's SHOULD-FIX were accepted, so a delta's own 2 stay GO"

# A GO link is summed through: this delta's 2 plus its GO parent's 2 exceed 3,
# and the walk stops at the approved HOLD behind them.
printf 'second delta\n' > "$REPO2B/feature.txt"
git -C "$REPO2B" add -A
git -C "$REPO2B" -c commit.gpgsign=false commit -q -m "second delta"
TREE2B3="$(fp_field 2 "$(receipt_in "$REPO2B" fingerprint --base main)")"
set_round "$STORE2B" "$(git -C "$REPO2B" rev-parse --abbrev-ref HEAD | tr '/' '-')" 1
make_outcome "$BOX/outcome-delta-carry2.json" "$TREE2B3" no 2 GO 0 '["feature.txt"]' ""
OUT="$(receipt_in "$REPO2B" write --outcome "$BOX/outcome-delta-carry2.json" --parent "$FP2B2")"
assert_contains "$OUT" "verdict HOLD" "write: SHOULD-FIX carried through a GO link back to the approved HOLD force HOLD"
# From round 3 the carry stops counting too: the same delta as round 4 is GO.
set_round "$STORE2B" "$(git -C "$REPO2B" rev-parse --abbrev-ref HEAD | tr '/' '-')" 3
OUT="$(receipt_in "$REPO2B" write --outcome "$BOX/outcome-delta-carry2.json" --parent "$FP2B2")"
assert_contains "$OUT" "round: 4" "write: a delta after round 3 is round 4"
assert_contains "$OUT" "verdict GO" "write: from round 3, SHOULD-FIX carried up the chain no longer derive HOLD"

# --- an inline review in the parent chain stays disclosed on a delta receipt --
# The delta reviews only its own paths, so the parent's inline review still
# covers the rest of the diff.
REPO2C="$(feature_repo)"
OUTCOME_REPO="$REPO2C"
FP_OUT_C="$(receipt_in "$REPO2C" fingerprint --base main)"
FP2C="$(fp_field 3 "$FP_OUT_C")"
make_outcome "$BOX/outcome-inlineparent.json" "$(fp_field 2 "$FP_OUT_C")" no 0 HOLD 0 '"full"' ""
receipt_in "$REPO2C" write --outcome "$BOX/outcome-inlineparent.json" >/dev/null
receipt_in "$REPO2C" approve --fingerprint "$FP2C" --by owner >/dev/null
printf 'delta b\n' > "$REPO2C/b.txt"
git -C "$REPO2C" add -A
git -C "$REPO2C" -c commit.gpgsign=false commit -q -m "delta b"
make_outcome "$BOX/outcome-cleandelta.json" "$(fp_field 2 "$(receipt_in "$REPO2C" fingerprint --base main)")" no 0 GO 0 '["b.txt"]' ""
run receipt_in "$REPO2C" write --outcome "$BOX/outcome-cleandelta.json" --parent "$FP2C"
assert_exit 0 "write: a dispatched delta over an approved inline parent is accepted"
assert_contains "$output" "receipt: inline review — no sub-agent dispatch in this harness (inherited from ${FP2C:0:8})" \
  "write: a delta discloses the inline review it inherits from its parent"
run receipt_in "$REPO2C" check --base main
assert_exit 0 "check: the delta over an approved inline parent is valid"
assert_contains "$output" "receipt: inline review — no sub-agent dispatch in this harness (inherited from ${FP2C:0:8})" \
  "check: a delta discloses the inline review it inherits from its parent"

# ===========================================================================
printf '\n--- check and approve ---\n'
# ===========================================================================

REPO3="$(feature_repo)"
OUTCOME_REPO="$REPO3"
GIT_COMMON_3="$(git -C "$REPO3" rev-parse --path-format=absolute --git-common-dir)"
STORE3="$GIT_COMMON_3/quality-receipts"

assert_refused 3 "receipt: stale missing" "check: a tree with no receipt and no pointer is stale missing" -- \
  receipt_in "$REPO3" check --base main

FP_OUT3="$(receipt_in "$REPO3" fingerprint --base main)"
TREE3="$(fp_field 2 "$FP_OUT3")"
FP3="$(fp_field 3 "$FP_OUT3")"
make_outcome "$BOX/outcome3-go.json" "$TREE3" no 0 GO 0 '"full"' ""
receipt_in "$REPO3" write --outcome "$BOX/outcome3-go.json" >/dev/null

run receipt_in "$REPO3" check --base main
assert_exit 0 "check: a valid GO receipt exits 0"
assert_contains "$output" "receipt: valid GO ${FP3:0:8} policy qg1-" "check: names the valid GO line"

# --- empty diff: tasks are excluded and a pushed base can reach HEAD (#429) ---
EMPTY_REPO="$(feature_repo)"
OUTCOME_REPO="$EMPTY_REPO"
EMPTY_STORE="$(git -C "$EMPTY_REPO" rev-parse --path-format=absolute --git-common-dir)/quality-receipts"
EMPTY_REMOTE="$BOX/receipt-remote.git"
git clone -q --bare --single-branch --branch main "$EMPTY_REPO" "$EMPTY_REMOTE"
git -C "$EMPTY_REPO" remote add origin "$EMPTY_REMOTE"
git -C "$EMPTY_REPO" fetch -q origin main
REVIEWED="$(receipt_in "$EMPTY_REPO" fingerprint)"
REVIEWED_BASE="$(fp_field 1 "$REVIEWED")"
REVIEWED_FP="$(fp_field 3 "$REVIEWED")"
make_outcome "$BOX/outcome-reviewed.json" "$(fp_field 2 "$REVIEWED")" no 0 GO 0 '"full"' ""
assert_exit 0 "write: a real diff against origin/main is accepted" -- \
  receipt_in "$EMPTY_REPO" write --outcome "$BOX/outcome-reviewed.json"
git -C "$EMPTY_REPO" push -q -u origin feature
assert_exit 0 "check: pushing the feature keeps the real diff valid" -- receipt_in "$EMPTY_REPO" check
git -C "$EMPTY_REPO" push -q origin HEAD:main
assert_exit 0 "check: after the base advances, the intended base still verifies" -- \
  receipt_in "$EMPTY_REPO" check --base "$REVIEWED_BASE"
assert_contains "$output" "receipt: valid GO ${REVIEWED_FP:0:8}" "check: the intended base verifies the original receipt"

mkdir "$EMPTY_REPO/tasks"
printf 'bookkeeping\n' > "$EMPTY_REPO/tasks/notes.md"
EMPTY="$(receipt_in "$EMPTY_REPO" fingerprint)"
EMPTY_FP="$(fp_field 3 "$EMPTY")"
make_outcome "$BOX/outcome-empty.json" "$(fp_field 2 "$EMPTY")" no 0 GO 0 '"full"' ""
assert_refused 2 "empty diff" "write: a tasks-only diff cannot mint a receipt" -- \
  receipt_in "$EMPTY_REPO" write --outcome "$BOX/outcome-empty.json"
assert_file_absent "$EMPTY_STORE/$EMPTY_FP.json" "write: no empty-diff receipt file is written"
assert_file_contains "$EMPTY_STORE/branch-feature.json" "\"fingerprint\": \"$REVIEWED_FP\"" \
  "write: the branch pointer still names the reviewed diff"

# Model a stored GO from a version that allowed receipts for the empty diff.
sed "s/$REVIEWED_FP/$EMPTY_FP/g" "$EMPTY_STORE/$REVIEWED_FP.json" > "$EMPTY_STORE/$EMPTY_FP.json"
CURRENT_BASE="$(git -C "$EMPTY_REPO" rev-parse origin/main)"
assert_refused 3 "receipt: stale record-only base $CURRENT_BASE (tasks/** only)" "check: a record-only diff does not reuse a stored receipt" -- \
  receipt_in "$EMPTY_REPO" check
rm "$EMPTY_REPO/tasks/notes.md"
assert_refused 3 "receipt: stale empty-diff" "check: omitting the base cannot reuse a stored empty receipt" -- \
  receipt_in "$EMPTY_REPO" check
assert_refused 3 "receipt: stale empty-diff" "check: an explicit empty base cannot reuse a stored empty receipt" -- \
  receipt_in "$EMPTY_REPO" check --base origin/main

printf 'new feature change\n' > "$EMPTY_REPO/feature.txt"
NEW_TREE="$(fp_field 2 "$(receipt_in "$EMPTY_REPO" fingerprint)")"
make_outcome "$BOX/outcome-empty-parent.json" "$NEW_TREE" no 0 GO 0 '["feature.txt"]' ""
assert_refused 2 "no stored receipt $EMPTY_FP" "write: a delta cannot inherit an empty review" -- \
  receipt_in "$EMPTY_REPO" write --outcome "$BOX/outcome-empty-parent.json" --parent "$EMPTY_FP"

# --- diff-changed: a new tree with the branch pointer naming a valid parent -
OUTCOME_REPO="$REPO3"
printf 'diff changed\n' > "$REPO3/feature.txt"
git -C "$REPO3" add -A
git -C "$REPO3" -c commit.gpgsign=false commit -q -m "diff change"
run receipt_in "$REPO3" check --base main
assert_exit 3 "check: an unreviewed new tree is stale"
assert_contains "$output" "receipt: stale diff-changed parent $FP3 " "check: diff-changed names the parent's full fingerprint"
assert_contains "$output" "delta feature.txt" "check: diff-changed names the changed path"

# write a HOLD outcome for this new tree, then check reports stale verdict HOLD
FP_OUT3B="$(receipt_in "$REPO3" fingerprint --base main)"
TREE3B="$(fp_field 2 "$FP_OUT3B")"
FP3B="$(fp_field 3 "$FP_OUT3B")"
make_outcome "$BOX/outcome3-hold.json" "$TREE3B" no 4 GO 0 '"full"' ""
receipt_in "$REPO3" write --outcome "$BOX/outcome3-hold.json" >/dev/null
assert_refused 3 "receipt: stale verdict HOLD" "check: an unapproved HOLD receipt is stale, reason verdict HOLD" -- \
  receipt_in "$REPO3" check --base main

# --- approve refuses a non-HOLD receipt ------------------------------------
assert_refused 2 "only HOLD can be approved" "approve: refuses a GO receipt" -- \
  receipt_in "$REPO3" approve --fingerprint "$FP3" --by tester

assert_refused 2 "no such receipt" "approve: refuses an unknown fingerprint" -- \
  receipt_in "$REPO3" approve --fingerprint deadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeef --by tester

# --- approve makes the HOLD receipt valid and a valid chain link ----------
receipt_in "$REPO3" approve --fingerprint "$FP3B" --by tester >/dev/null
run receipt_in "$REPO3" check --base main
assert_exit 0 "check: an approved HOLD receipt is valid"
assert_contains "$output" "receipt: valid HOLD-approved ${FP3B:0:8}" "check: names the approved HOLD line"

# --- schema: corrupt the stored receipt's schema field ---------------------
cp "$STORE3/$FP3B.json" "$BOX/backup-schema.json"
"$PY" - "$STORE3/$FP3B.json" <<'PYEOF'
import json, sys
path = sys.argv[1]
with open(path) as f:
    data = json.load(f)
data["schema"] = "quality-receipt/0"
with open(path, "w") as f:
    json.dump(data, f)
PYEOF
assert_refused 3 "receipt: stale schema" "check: a receipt with another schema is stale, reason schema" -- \
  receipt_in "$REPO3" check --base main
cp "$BOX/backup-schema.json" "$STORE3/$FP3B.json"

# --- corrupt: a stored receipt that is not JSON is stale schema, not a crash --
printf '{"schema":' > "$STORE3/$FP3B.json"
assert_refused 3 "receipt: stale schema" "check: a corrupt stored receipt is stale, reason schema" -- \
  receipt_in "$REPO3" check --base main
assert_not_contains "$output" "Traceback" "check: a corrupt stored receipt prints no traceback"
cp "$BOX/backup-schema.json" "$STORE3/$FP3B.json"

# --- policy-changed: a copied skill tree with one policy file edited -------
COPY_ROOT="$BOX/policy-copy"
mkdir -p "$COPY_ROOT"
cp -r "$REPO/.agents" "$COPY_ROOT/.agents"
RECEIPT_COPY="$COPY_ROOT/.agents/skills/quality-gate/scripts/receipt.py"
printf '\n<!-- test edit -->\n' >> "$COPY_ROOT/.agents/skills/quality-gate/SKILL.md"
assert_refused 3 "receipt: stale policy-changed" "check: an edited policy file is stale, reason policy-changed" -- \
  bash -c 'cd "$1" && shift && "$@"' _ "$REPO3" "$PY" "$RECEIPT_COPY" check --base main

# --- policy-changed: editing the reviewer's brief alone stales a receipt
COPY_ROOT2="$BOX/policy-copy-brief"
mkdir -p "$COPY_ROOT2"
cp -r "$REPO/.agents" "$COPY_ROOT2/.agents"
printf '
<!-- test edit -->
' >> "$COPY_ROOT2/.agents/skills/quality-gate/references/reviewer.md"
OUT="$(cd "$REPO3" && "$PY" "$COPY_ROOT2/.agents/skills/quality-gate/scripts/receipt.py" check --base main)"
CODE=$?
assert_eq "3" "$CODE" "check: an edited reviewer brief is stale"
assert_contains "$OUT" "receipt: stale policy-changed" "check: the reviewer brief edit names policy-changed"

# --- parent-invalid: corrupt a chain ancestor's policy ---------------------
REPO4="$(feature_repo)"
OUTCOME_REPO="$REPO4"
GIT_COMMON_4="$(git -C "$REPO4" rev-parse --path-format=absolute --git-common-dir)"
STORE4="$GIT_COMMON_4/quality-receipts"
FP_OUT4="$(receipt_in "$REPO4" fingerprint --base main)"
TREE4="$(fp_field 2 "$FP_OUT4")"
FP4="$(fp_field 3 "$FP_OUT4")"
make_outcome "$BOX/outcome4-go.json" "$TREE4" no 0 GO 0 '"full"' ""
receipt_in "$REPO4" write --outcome "$BOX/outcome4-go.json" >/dev/null

printf 'child change\n' > "$REPO4/feature.txt"
git -C "$REPO4" add -A
git -C "$REPO4" -c commit.gpgsign=false commit -q -m "child change"
FP_OUT4B="$(receipt_in "$REPO4" fingerprint --base main)"
TREE4B="$(fp_field 2 "$FP_OUT4B")"
FP4B="$(fp_field 3 "$FP_OUT4B")"
make_outcome "$BOX/outcome4-delta.json" "$TREE4B" no 0 GO 0 '["feature.txt"]' ""
receipt_in "$REPO4" write --outcome "$BOX/outcome4-delta.json" --parent "$FP4" >/dev/null

run receipt_in "$REPO4" check --base main
assert_exit 0 "check: a delta receipt with a valid GO parent is valid"

"$PY" - "$STORE4/$FP4.json" <<'PYEOF'
import json, sys
path = sys.argv[1]
with open(path) as f:
    data = json.load(f)
data["policy"] = "qg1-00000000"
with open(path, "w") as f:
    json.dump(data, f)
PYEOF
assert_refused 3 "receipt: stale parent-invalid" "check: a delta receipt whose parent's policy no longer matches is stale, reason parent-invalid" -- \
  receipt_in "$REPO4" check --base main

# --- delta after a base merge excludes files only the base changed ---------
REPO5="$(feature_repo)"
OUTCOME_REPO="$REPO5"
GIT_COMMON_5="$(git -C "$REPO5" rev-parse --path-format=absolute --git-common-dir)"
STORE5="$GIT_COMMON_5/quality-receipts"
FP_OUT5="$(receipt_in "$REPO5" fingerprint --base main)"
TREE5="$(fp_field 2 "$FP_OUT5")"
FP5="$(fp_field 3 "$FP_OUT5")"
make_outcome "$BOX/outcome5-go.json" "$TREE5" no 0 GO 0 '"full"' ""
receipt_in "$REPO5" write --outcome "$BOX/outcome5-go.json" >/dev/null

# main advances with a file the feature branch never touched, feature merges
# it in, and then the branch makes its own further edit. The delta must name
# only the branch's own edit, not the base-only file the merge brought in.
git -C "$REPO5" checkout -q main
printf 'main advanced\n' > "$REPO5/base-only.txt"
git -C "$REPO5" add -A
git -C "$REPO5" -c commit.gpgsign=false commit -q -m "base-only change"
git -C "$REPO5" checkout -q feature
git -C "$REPO5" -c commit.gpgsign=false merge -q --no-edit main
printf 'feature edited after merge\n' > "$REPO5/feature.txt"
git -C "$REPO5" add -A
git -C "$REPO5" -c commit.gpgsign=false commit -q -m "feature edit after merge"

run receipt_in "$REPO5" check --base main
assert_exit 3 "check: after a base merge plus a branch edit the tree is stale"
assert_not_contains "$output" "base-only.txt" "check: the delta excludes a file only the base branch changed"
assert_contains "$output" "delta feature.txt" "check: the delta still names the branch's own edit"
assert_contains "$output" "receipt: stale diff-changed" "check: reports diff-changed after the base merge"

# --- a fingerprint argument never names a path outside the store ----------
REPO6="$(feature_repo)"
OUTCOME_REPO="$REPO6"
STORE6="$(git -C "$REPO6" rev-parse --path-format=absolute --git-common-dir)/quality-receipts"
mkdir -p "$STORE6"
printf '{"verdict": "HOLD"}\n' > "$BOX/escape.json"
assert_refused 2 "receipt: not a fingerprint" "approve: a non-hex fingerprint exits 2 and names the refused fingerprint" -- \
  receipt_in "$REPO6" approve --fingerprint "../../../escape" --by mallory
assert_file_not_matches "$BOX/escape.json" "mallory" "approve: never writes outside the receipt store"

# ===========================================================================
printf '\n--- findings (specs/review-debt.md) ---\n'
# ===========================================================================

REPOF="$(feature_repo)"
OUTCOME_REPO="$REPOF"
assert_refused 3 "receipt: stale missing" "findings: a tree with no receipt is refused like check (AC6)" -- \
  receipt_in "$REPOF" findings --base main

# finding_json <severity> <location> <summary>
finding_json() {
  printf '{"severity":"%s","confidence":75,"autofix_class":"manual","owner":"human","location":"%s","summary":"%s"}' "$1" "$2" "$3"
}
LONG='the retry loop sleeps a fixed second between attempts, so a slow provider stalls every caller for the whole budget'
FP_OUT_F="$(receipt_in "$REPOF" fingerprint --base main)"
FPF="$(fp_field 3 "$FP_OUT_F")"
make_outcome "$BOX/outcome-f.json" "$(fp_field 2 "$FP_OUT_F")" no 0 GO 0 '"full"' ""
"$PY" -c 'import json, sys
o = json.load(open(sys.argv[1])); o["unresolved"] = [json.loads(x) for x in sys.argv[2:]]
json.dump(o, open(sys.argv[1], "w"))' "$BOX/outcome-f.json" \
  "$(finding_json SHOULD-FIX feature.txt:1 'parent finding on the re-reviewed file')" \
  "$(finding_json SHOULD-FIX lib/other.py:3-9 "$LONG")" \
  "$(finding_json NITPICK lib/other.py 'a nitpick')" \
  "$(finding_json SHOULD-FIX lib/third.py:1 'third')" \
  "$(finding_json SHOULD-FIX lib/fourth.py:1 'fourth')"
receipt_in "$REPOF" write --outcome "$BOX/outcome-f.json" >/dev/null
assert_refused 3 "receipt: stale verdict HOLD" "findings: an unapproved HOLD is refused like check" -- \
  receipt_in "$REPOF" findings --base main
receipt_in "$REPOF" approve --fingerprint "$FPF" --by owner >/dev/null

run receipt_in "$REPOF" findings --base main
assert_exit 0 "findings: an approved HOLD prints its findings (AC2)"
F_LIST="$(printf '%s' "$output" | "$PY" -c 'import json, sys
for f in json.load(sys.stdin):
    print(f["severity"], f["source"], f["receipt"], f["title"], sep="|")')"
assert_contains "$F_LIST" "SHOULD-FIX|feature.txt|${FPF:0:8}|parent finding on the re-reviewed file" \
  "findings: a file:line location yields the file as source, with the receipt that reported it"
assert_contains "$F_LIST" "SHOULD-FIX|lib/other.py|${FPF:0:8}|the retry loop sleeps a fixed second between attempts, so a slow" \
  "findings: a line range is stripped from the source and a long summary is cut at a word for the title"
assert_contains "$F_LIST" "NITPICK|lib/other.py|${FPF:0:8}|a nitpick" "findings: a bare path is its own source; NITPICKs are listed too"
assert_eq "$F_LIST" "$(receipt_in "$REPOF" findings --base main | "$PY" -c 'import json, sys
for f in json.load(sys.stdin):
    print(f["severity"], f["source"], f["receipt"], f["title"], sep="|")')" \
  "findings: the same receipt prints the same sources and titles again (AC3)"

# A delta over feature.txt reports its own finding and drops the parent's on
# that file; the parent's findings elsewhere still stand (D4).
printf 'delta f\n' > "$REPOF/feature.txt"
git -C "$REPOF" add -A
git -C "$REPOF" -c commit.gpgsign=false commit -q -m "delta f"
make_outcome "$BOX/outcome-f-delta.json" "$(fp_field 2 "$(receipt_in "$REPOF" fingerprint --base main)")" no 0 GO 0 '["feature.txt"]' ""
"$PY" -c 'import json, sys
o = json.load(open(sys.argv[1])); o["unresolved"] = [json.loads(sys.argv[2])]
json.dump(o, open(sys.argv[1], "w"))' "$BOX/outcome-f-delta.json" "$(finding_json SHOULD-FIX feature.txt:2 'delta finding')"
receipt_in "$REPOF" write --outcome "$BOX/outcome-f-delta.json" --parent "$FPF" >/dev/null
run receipt_in "$REPOF" findings --base main
assert_exit 0 "findings: a valid GO delta receipt prints its chain's findings (AC1)"
assert_contains "$output" '"summary": "delta finding"' "findings: a delta reports its own finding"
assert_contains "$output" "$LONG" "findings: a delta keeps the parent's finding on a file it did not re-review"
assert_not_contains "$output" "parent finding on the re-reviewed file" "findings: a delta drops the parent's finding on a file it re-reviewed"

# --- recording: wrap-up's review_debt.py, run twice ------------------------
# closure-actions.md § Review debt, through a local store (no tracker, AC5).
REVIEW_DEBT="$(under_test .agents/skills/wrap-up-session/scripts/review_debt.py)"
debt_rows() { grep -c 'task-id: review-finding\.' "$REPOF/tasks/todo.md"; }
( cd "$REPOF" && "$PY" "$REVIEW_DEBT" --context 'feature @ abc1234' ) > "$BOX/debt.out" 2> "$BOX/debt.err"
assert_eq "0" "$?" "recording: every recordable finding upserts into the local store"
assert_file_contains "$BOX/debt.err" "review-debt: 4 recorded — 0 publication pending, 0 failed" \
  "recording: the summary line counts what was recorded"
assert_eq "4" "$(debt_rows)" "recording: one task per MUST-FIX and SHOULD-FIX, none for the NITPICK (AC1, AC2)"
DEBT_ID="$(sed -n 's/.*task-id: \(review-finding\.feature-txt[^ ]*\) .*/\1/p' "$REPOF/tasks/todo.md")"
assert_file_contains "$BOX/debt.out" "## Review debt" "recording: stdout is the PR body section (AC4)"
assert_file_contains "$BOX/debt.out" "- SHOULD-FIX feature.txt:2 — delta finding (local:$DEBT_ID)" \
  "recording: each recorded finding's line carries its location, title and task reference (AC4)"
assert_file_contains "$BOX/debt.out" "- NITPICK lib/other.py — a nitpick (not recorded)" \
  "recording: a NITPICK is listed but not recorded (D3)"
assert_file_contains "$REPOF/tasks/details/$DEBT_ID.md" "receipt: " "recording: the task's evidence names the receipt"
( cd "$REPOF" && "$PY" "$REVIEW_DEBT" ) >/dev/null 2>&1
assert_eq "4" "$(debt_rows)" "recording: recording the same receipt again creates no duplicate (AC3)"

# Finding text is reviewer output about an arbitrary diff: it reaches the
# registry as argv, so quotes and shell syntax are stored, never run.
REPOQ="$(feature_repo)"
Q_SUMMARY="AC2 isn't tested; touch \$HOME/pwned"
OUTCOME_REPO="$REPOQ"
FP_OUT_Q="$(receipt_in "$REPOQ" fingerprint --base main)"
make_outcome "$BOX/outcome-q.json" "$(fp_field 2 "$FP_OUT_Q")" no 0 GO 0 '"full"' ""
"$PY" -c 'import json, sys
o = json.load(open(sys.argv[1])); o["unresolved"] = [json.loads(sys.argv[2])]
json.dump(o, open(sys.argv[1], "w"))' "$BOX/outcome-q.json" \
  "$(finding_json SHOULD-FIX q.sh:1 "$Q_SUMMARY")"
receipt_in "$REPOQ" write --outcome "$BOX/outcome-q.json" >/dev/null
run bash -c 'cd "$1" && HOME="$2" "$3" "$4"' _ "$REPOQ" "$BOX/qhome" "$PY" "$REVIEW_DEBT"
assert_exit 0 "recording: a finding with a quote and shell syntax records"
assert_file_absent "$BOX/qhome/pwned" "recording: finding text is never run by a shell"
assert_contains "$output" "$Q_SUMMARY" "recording: finding text is kept verbatim"

# debt_repo <name> <setup> — a feature repo, set up by <setup> before its valid
# GO receipt (holding one SHOULD-FIX) is cut, for the two ways an upsert does
# not simply record.
debt_repo() {
  local repo fp_out
  repo="$(feature_repo)"
  "$2" "$repo"
  OUTCOME_REPO="$repo"
  fp_out="$(receipt_in "$repo" fingerprint --base main)"
  make_outcome "$BOX/outcome-$1.json" "$(fp_field 2 "$fp_out")" no 0 GO 0 '"full"' ""
  "$PY" -c 'import json, sys
o = json.load(open(sys.argv[1])); o["unresolved"] = [json.loads(sys.argv[2])]
json.dump(o, open(sys.argv[1], "w"))' "$BOX/outcome-$1.json" \
    "$(finding_json SHOULD-FIX "$1.py:1" "$1 finding")"
  receipt_in "$repo" write --outcome "$BOX/outcome-$1.json" >/dev/null
  printf '%s' "$repo"
}

# Publication pending: a GitHub tracker that cannot be reached keeps the local
# record and says the publication is still owed.
github_tracker() {
  fixture_copy task-registry/task-tracking-status.md "$1/docs/task-tracking.md"
  git -C "$1" remote add origin https://github.com/fixture-owner/fixture-repo.git
}
REPOP="$(debt_repo pending github_tracker)"
mkdir -p "$BOX/offline-bin"
printf '#!/bin/sh\necho "gh: not reachable" >&2\nexit 1\n' > "$BOX/offline-bin/gh"
chmod +x "$BOX/offline-bin/gh"; exe_shim "$BOX/offline-bin/gh"
run bash -c 'cd "$1" && PATH="$2:$PATH" "$3" "$4" 2>&1' _ "$REPOP" "$BOX/offline-bin" "$PY" "$REVIEW_DEBT"
assert_exit 0 "recording: an unreachable tracker still records the finding locally"
assert_contains "$output" "publication pending)" "recording: the PR body line says the publication is pending"
assert_contains "$output" "review-debt: 1 recorded — 1 publication pending, 0 failed" \
  "recording: the summary line counts the pending publication"

# A failed upsert: the registry refuses, nothing is claimed recorded, and the
# run exits 1 with the registry's own message passed on.
missing_tracker_config() { printf 'Task tracking instructions: docs/missing.md\n' > "$1/AGENTS.md"; }
REPOX="$(debt_repo failed missing_tracker_config)"
run bash -c 'cd "$1" && "$2" "$3" 2>&1' _ "$REPOX" "$PY" "$REVIEW_DEBT"
assert_exit 1 "recording: a failed upsert makes the run exit 1"
assert_contains "$output" "failed finding (not recorded — upsert failed)" \
  "recording: the PR body line says the finding was not recorded"
assert_contains "$output" "docs/missing.md" "recording: the registry's refusal is passed on"
assert_contains "$output" "review-debt: 0 recorded — 0 publication pending, 1 failed" \
  "recording: the summary line counts the failure"

assert_refused 3 "receipt: stale" "recording: a tree with no valid receipt records nothing" -- \
  bash -c 'cd "$1" && printf x > stale.txt && "$2" "$3"' _ "$REPOQ" "$PY" "$REVIEW_DEBT"

# ===========================================================================
printf '\n--- review contract: a lens set other than the gate'"'"'s (specs/spec-review.md AC1) ---\n'
# ===========================================================================

# contract_check <lens set, comma-separated> <review text file> — runs
# review_evidence's contract and findings parser against that lens set and
# prints `ok` plus one line per finding, or `refused: <message>` with exit 2.
contract_check() {
  "$PY" -B - "$(dirname "$RECEIPT")" "$1" "$2" <<'PYEOF'
import sys
sys.path.insert(0, sys.argv[1])
import review_evidence as rv
lenses = tuple(sys.argv[2].split(","))
with open(sys.argv[3], encoding="utf-8") as handle:
    text = handle.read()
try:
    found = rv.review_findings(text, lenses)
except rv.EvidenceError as error:
    print(f"refused: {error}")
    sys.exit(2)
print("ok")
for finding in found:
    print(finding["number"], finding["severity"], finding["confidence"],
          finding["autofix_class"], finding["owner"], finding["lens"])
PYEOF
}

SPEC_FINDING='[MUST-FIX | confidence: 100 | autofix_class: manual | owner: human] specs/x.md:12 — the path does not exist'
SPEC_LENSES="comprehension,zoom-out,readiness,design"

printf 'comprehension: none\nzoom-out: none\nreadiness: 1 finding\ndesign: 1 finding\n\n1. %s (lens: readiness)\n  failure: x\n2. [NITPICK | confidence: 50 | autofix_class: advisory | owner: agent] specs/x.md:3 — wording (lens: design)\n' "$SPEC_FINDING" > "$BOX/four-ok.txt"
run contract_check "$SPEC_LENSES" "$BOX/four-ok.txt"
assert_exit 0 "contract: a four-lens review that keeps the contract is accepted for the four-lens set"
assert_contains "$output" "1 MUST-FIX 100 manual human readiness" "review_findings: reports finding 1's number, four axes and lens"
assert_contains "$output" "2 NITPICK 50 advisory agent design" "review_findings: reports finding 2's number, four axes and lens"

run contract_check "structure,deslop,security,design,tests,feedback" "$BOX/four-ok.txt"
assert_exit 2 "contract: the same four-lens review is refused against the gate's six lenses"

printf 'comprehension: none\nzoom-out: none\ndesign: 1 finding\n\n1. %s (lens: design)\n' "$SPEC_FINDING" > "$BOX/four-missing.txt"
run contract_check "$SPEC_LENSES" "$BOX/four-missing.txt"
assert_exit 2 "contract: a four-lens review with a missing lens line is refused"
assert_contains "$output" "missing lens line: readiness" "contract: the refusal names the missing four-set lens"

printf 'comprehension: none\nzoom-out: 2 findings\nreadiness: none\ndesign: none\n\n1. %s (lens: zoom-out)\n' "$SPEC_FINDING" > "$BOX/four-miscount.txt"
run contract_check "$SPEC_LENSES" "$BOX/four-miscount.txt"
assert_exit 2 "contract: a four-lens review whose count disagrees is refused"
assert_contains "$output" "zoom-out: the lens line says 2, but 1 findings name it" "contract: the miscount refusal names the four-set lens and both counts"

printf 'comprehension: none\nzoom-out: none\nreadiness: 1 finding\ndesign: none\n\n1. %s\n' "$SPEC_FINDING" > "$BOX/four-untagged.txt"
run contract_check "$SPEC_LENSES" "$BOX/four-untagged.txt"
assert_exit 2 "contract: a four-lens finding with no lens tag is refused"
assert_contains "$output" "finding 1 names no lens" "contract: the untagged refusal names the finding"

printf 'comprehension: none\nzoom-out: none\nreadiness: 1 finding\ndesign: none\n\n1. %s (lens: structure)\n' "$SPEC_FINDING" > "$BOX/four-foreign.txt"
run contract_check "$SPEC_LENSES" "$BOX/four-foreign.txt"
assert_exit 2 "contract: a finding tagged with a lens outside the set is refused as untagged"

finish
