#!/bin/bash
# tests/test-spec-review.sh — the /spec-review skill (specs/spec-review.md):
# spec_review.py's begin, findings and record against fixture specs of both
# § Decisions shapes (AC2, AC3), the skill's frontmatter and record layout (AC4),
# its lens files and pinned wording (AC6-AC8), attribution (AC13) and the
# glossary (AC14).
. "$(dirname "$0")/lib.sh"

PY="$TEST_PYTHON"
SR="$(under_test .agents/skills/spec-review/scripts/spec_review.py)"
SKILL_DIR="$(under_test .agents/skills/spec-review)"
SKILL="$SKILL_DIR/SKILL.md"
REPO_ROOT="${SKILL_DIR%/.agents/skills/spec-review}"
SLICE="$REPO_ROOT/.agents/skills/slice/scripts/slice.py"

BOX="$(fixture_dir)"

# The working directory the script runs in: a repository with one commit, so
# its branch and git common directory exist.
WORK="$(fixture_repo)"
printf 'x\n' > "$WORK/seed.txt"
git -C "$WORK" add -A && git -C "$WORK" commit -q -m init

sr() { ( cd "$WORK" && "$PY" -B "$SR" "$@" ); }

# make_spec <path> <sdp|plan> [extra decision rows...] — a fixture spec whose
# § Decisions table has the architecture shape (sdp) or the /plan shape.
make_spec() {
  local path="$1" shape="$2"; shift 2
  mkdir -p "$(dirname "$path")"
  {
    printf -- '---\nimplementation_paths:\n  - src/x.py\n---\n\n# Spec: Fixture\n\n> Origin: test\n\n## Summary\n\nA fixture.\n\n## Decisions\n\n'
    if [ "$shape" = sdp ]; then
      printf '| ID | Decision | Options | Recommended | Wrong when | Status |\n'
      printf '|----|----------|---------|-------------|------------|--------|\n'
      printf '| D1 | One | A) a, B) b | A | — | settled |\n'
    else
      printf '| # | Question | Decision | Source | Why |\n'
      printf '|---|----------|----------|--------|-----|\n'
      printf '| 1 | One | A | user | — |\n'
    fi
    for row in "$@"; do printf '%s\n' "$row"; done
    printf '\n## Acceptance Criteria\n\n- AC1: it works.\n'
  } > "$path"
}

# rv_row <sdp|plan> <id> <status> — a gate row in the table's own shape.
rv_row() {
  if [ "$1" = sdp ]; then
    printf '| %s | change the spec as finding asks | A) change the spec, B) keep it | A | — | %s |' "$2" "$3"
  else
    printf '| %s | change the spec as finding asks | A) change the spec, B) keep it | %s | — |' "$2" "$3"
  fi
}

# edit_rows <spec> <id to drop or ""> <row to add or ""> — edit § Decisions in
# place, keeping every other line (the Review line included).
edit_rows() {
  "$PY" -c 'import sys
p, drop, add = sys.argv[1:4]
lines = open(p, encoding="utf-8").read().split("\n")
if drop:
    lines = [l for l in lines if not l.startswith("| " + drop + " |")]
if add:
    at = max(i for i, l in enumerate(lines) if l.startswith("|"))
    lines.insert(at + 1, add)
open(p, "w", encoding="utf-8").write("\n".join(lines))' "$1" "$2" "$3"
}

# begin_run <spec> — run begin, into RUN, NONCE and CANARY.
begin_run() {
  local out
  out="$(sr begin "$1")" || { printf 'begin failed: %s\n' "$out" >&2; exit 1; }
  RUN="$(printf '%s\n' "$out" | awk '/^run: /{print $2}')"
  NONCE="$(printf '%s\n' "$out" | awk '/^review-nonce: /{print $2}')"
  CANARY="$(printf '%s\n' "$out" | awk '/^builder-canary: /{print $2}')"
}

FINDINGS_BODY='comprehension: none
zoom-out: 1 finding
readiness: 1 finding
design: 1 finding

1. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: human] specs/x.md:12 — the path does not exist (lens: readiness)
  evidence: "src/x.py exists" (specs/x.md:12); no such file
  failure: the builder edits a file that is not there
2. [SHOULD-FIX | confidence: 75 | autofix_class: advisory | owner: agent] specs/x.md:20 — a helper already does this (lens: zoom-out)
  failure: a duplicate helper
3. [NITPICK | confidence: 50 | autofix_class: advisory | owner: agent] specs/x.md:30 — wording (lens: design)
  failure: a reader pauses'

# make_review <dir> <nonce> [body] [extra transcript text] [paraphrases: yes|no]
# — the reviewer's saved reply (output.md) and its transcript, whose first
# message is the dispatch prompt carrying the nonce.
make_review() {
  local dir="$1" nonce="$2" body="${3:-$FINDINGS_BODY}" extra="${4:-}" para="${5:-yes}"
  mkdir -p "$dir"
  {
    printf 'review-nonce: %s\n' "$nonce"
    if [ "$para" = yes ]; then
      printf 'What this proposes: a fixture that proposes nothing.\n'
      printf 'How the existing system works, per this spec: there is one file.\n'
    fi
    printf '%s\n' "$body"
  } > "$dir/output.md"
  "$PY" -c 'import json, sys
print(json.dumps({"type": "user", "message": {"content": "Review this spec. review-nonce: " + sys.argv[1]}}))
if sys.argv[3]:
    print(json.dumps({"type": "user", "message": {"content": sys.argv[3]}}))
print(json.dumps({"type": "assistant", "message": {"content": [{"type": "text", "text": open(sys.argv[2], encoding="utf-8").read()}]}}))' \
    "$nonce" "$dir/output.md" "$extra" > "$dir/transcript.jsonl"
}

# make_outcome <file> <review dir> <answers json> [python statements over o and r]
make_outcome() {
  "$PY" -c 'import json, sys
d = sys.argv[2]
r = {"dispatch": "dispatched", "passes": [{"agent": "critic", "dispatch_id": "agent-7",
     "transcript": d + "/transcript.jsonl", "output": d + "/output.md"}]}
o = {"review": r, "answers": json.loads(sys.argv[3])}
exec(sys.argv[4])
json.dump(o, open(sys.argv[1], "w"), indent=1)' "$1" "$2" "$3" "${4:-}"
}

ANSWERS_OK='[{"finding": 1, "answer": "open"}, {"finding": 2, "answer": "declined", "basis": "the helper | is for another case"}, {"finding": 3, "answer": "applied"}]'

# ===========================================================================
printf '\n--- begin (AC2) ---\n'
# ===========================================================================

assert_refused 2 "absent.md not found" "begin: a missing spec is refused by name" -- \
  sr begin "$BOX/absent.md"

printf '# Spec: none\n\n## Summary\n\nNo decisions.\n' > "$BOX/nodecisions.md"
assert_refused 2 "has no § Decisions table" "begin: a spec with no § Decisions section is refused" -- \
  sr begin "$BOX/nodecisions.md"

printf '# Spec: bare\n\n## Decisions\n\n| ID | Decision |\n|----|----------|\n| D1 | One |\n' > "$BOX/nostatus.md"
assert_refused 2 "has no § Decisions table" "begin: a table with neither a Status nor a Source column is refused" -- \
  sr begin "$BOX/nostatus.md"

OUTSIDE="$(fixture_dir)"
make_spec "$OUTSIDE/specs/outside.md" sdp
BEFORE_LS="$(ls -A "$OUTSIDE/specs")"
run sr begin "$OUTSIDE/specs/outside.md"
assert_exit 0 "begin: a spec outside the working directory's repository is accepted"
assert_contains "$output" "run: 1" "begin: the first run of a spec with no record and no RV row is run 1"
assert_true "begin: prints a 32-hex review nonce" -- grep -qE '^review-nonce: [0-9a-f]{32}$' <<<"$output"
assert_true "begin: prints a 32-hex builder canary" -- grep -qE '^builder-canary: [0-9a-f]{32}$' <<<"$output"
assert_eq "" "$(git -C "$WORK" status --porcelain)" "begin: writes nothing in the worktree"
assert_eq "$BEFORE_LS" "$(ls -A "$OUTSIDE/specs")" "begin: writes nothing beside the spec"
STATE_FILES="$(ls "$(git -C "$WORK" rev-parse --path-format=absolute --git-common-dir)/spec-reviews" 2>/dev/null | wc -l | tr -d ' ')"
assert_eq "1" "$STATE_FILES" "begin: stores the run and the pair under the git common directory"

make_spec "$BOX/numbered/specs/n.md" sdp "$(rv_row sdp RV3-1 settled)"
printf '# Review record: n.md\n> Run: 1 · critic · dispatch a\n' > "$BOX/numbered/specs/n.review.md"
run sr begin "$BOX/numbered/specs/n.md"
assert_contains "$output" "run: 4" "begin: the run is one above the highest RV id when it beats the record"
printf '# Review record: n.md\n> Run: 5 · not run — x\n' > "$BOX/numbered/specs/n.review.md"
run sr begin "$BOX/numbered/specs/n.md"
assert_contains "$output" "run: 6" "begin: the run is one above the record's run when it beats the RV ids"

# ===========================================================================
printf '\n--- findings (AC3) ---\n'
# ===========================================================================

SPEC_F="$BOX/f/specs/f.md"
make_spec "$SPEC_F" sdp
begin_run "$SPEC_F"
make_review "$BOX/f/ok" "$NONCE"
make_outcome "$BOX/f/ok.json" "$BOX/f/ok" "[]"
run sr findings "$SPEC_F" --outcome "$BOX/f/ok.json"
assert_exit 0 "findings: a verified review exits 0"
assert_contains "$output" "1 MUST-FIX 100 manual human readiness" "findings: one line per finding with its axes and lens (1)"
assert_contains "$output" "2 SHOULD-FIX 75 advisory agent zoom-out" "findings: one line per finding with its axes and lens (2)"
assert_contains "$output" "3 NITPICK 50 advisory agent design" "findings: one line per finding with its axes and lens (3)"
assert_file_absent "$BOX/f/specs/f.review.md" "findings: writes no record"

# findings_refused <name> <fragment> <message> <outcome patch> [review dir]
findings_refused() {
  make_outcome "$BOX/f/$1.json" "${5:-$BOX/f/ok}" "[]" "$4"
  assert_refused 2 "$2" "$3" -- sr findings "$SPEC_F" --outcome "$BOX/f/$1.json"
}
findings_refused inline "no inline spec review" "findings: an inline review is refused" 'r["dispatch"] = "inline"'
findings_refused fork "a fork is never a reviewer" "findings: a fork is refused" 'r["passes"][0]["agent"] = "fork"'
findings_refused twopass "exactly one pass" "findings: a second pass is refused" 'r["passes"].append(dict(r["passes"][0]))'
make_review "$BOX/f/nonce" "0000"
findings_refused othernonce "carries no review nonce" "findings: a transcript without this run's nonce is refused" "" "$BOX/f/nonce"
make_review "$BOX/f/canary" "$NONCE" "$FINDINGS_BODY" "earlier builder turn: builder-canary: $CANARY"
findings_refused canary "builder canary" "findings: a transcript carrying the canary is refused" "" "$BOX/f/canary"
make_review "$BOX/f/nolens" "$NONCE" "comprehension: none
zoom-out: none
readiness: none"
findings_refused nolens "missing lens line: design" "findings: a missing lens line is refused by name" "" "$BOX/f/nolens"
make_review "$BOX/f/repeat" "$NONCE" "comprehension: none
comprehension: none
zoom-out: none
readiness: none
design: none"
findings_refused repeat "lens line repeated: comprehension" "findings: a repeated lens line is refused" "" "$BOX/f/repeat"
make_review "$BOX/f/untagged" "$NONCE" "comprehension: none
zoom-out: none
readiness: 1 finding
design: none

1. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/x.md:1 — no tag"
findings_refused untagged "finding 1 names no lens" "findings: an untagged finding is refused" "" "$BOX/f/untagged"
make_review "$BOX/f/unnumbered" "$NONCE" "comprehension: none
zoom-out: none
readiness: 1 finding
design: none

[MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/x.md:1 — x (lens: readiness)"
findings_refused unnumbered "finding not numbered" "findings: an unnumbered finding is refused" "" "$BOX/f/unnumbered"
make_review "$BOX/f/miscount" "$NONCE" "comprehension: none
zoom-out: none
readiness: 2 findings
design: none

1. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/x.md:1 — x (lens: readiness)"
findings_refused miscount "readiness: the lens line says 2" "findings: a count that disagrees is refused" "" "$BOX/f/miscount"
make_review "$BOX/f/nopara" "$NONCE" "$FINDINGS_BODY" "" no
findings_refused nopara "paraphrase line" "findings: a missing paraphrase line is refused" "" "$BOX/f/nopara"
assert_file_absent "$BOX/f/specs/f.review.md" "findings: no refused run wrote a record"

# ===========================================================================
printf '\n--- record (AC3) ---\n'
# ===========================================================================

for SHAPE in sdp plan; do
  DIR="$BOX/r-$SHAPE"
  SPEC="$DIR/specs/feature.md"
  make_spec "$SPEC" "$SHAPE"
  begin_run "$SPEC"
  assert_eq "1" "$RUN" "record ($SHAPE): the fixture's run is 1"
  # The skill writes the gate row after begin, as /spec-review does.
  edit_rows "$SPEC" "" "$(rv_row "$SHAPE" RV1-1 open)"
  make_review "$DIR/rev" "$NONCE"
  make_outcome "$DIR/ok.json" "$DIR/rev" "$ANSWERS_OK"
  cp "$SPEC" "$DIR/pristine.md"

  # record_refused <name> <fragment> <message> <answers json> [patch] [review dir]
  record_refused() {
    make_outcome "$DIR/$1.json" "${6:-$DIR/rev}" "$4" "${5:-}"
    assert_refused 2 "$2" "record ($SHAPE): $3" -- sr record "$SPEC" --outcome "$DIR/$1.json"
    assert_file_absent "$DIR/specs/feature.review.md" "record ($SHAPE): $3 — no record is written"
    assert_files_identical "$DIR/pristine.md" "$SPEC" "record ($SHAPE): $3 — the spec is unchanged"
  }
  record_refused inline "no inline spec review" "an inline review is refused" "$ANSWERS_OK" 'r["dispatch"] = "inline"'
  record_refused fork "a fork is never a reviewer" "a fork is refused" "$ANSWERS_OK" 'r["passes"][0]["agent"] = "fork"'
  record_refused twopass "exactly one pass" "a second pass is refused" "$ANSWERS_OK" 'r["passes"].append(dict(r["passes"][0]))'
  make_review "$DIR/canary" "$NONCE" "$FINDINGS_BODY" "builder-canary: $CANARY"
  record_refused canary "builder canary" "a review from another context is refused" "$ANSWERS_OK" "" "$DIR/canary"
  make_review "$DIR/nolens" "$NONCE" "comprehension: none
zoom-out: none
readiness: none"
  record_refused nolens "missing lens line: design" "a broken output contract is refused" "[]" "" "$DIR/nolens"
  record_refused unanswered "finding 3 has no answer" "a finding with no answer is refused" \
    '[{"finding": 1, "answer": "open"}, {"finding": 2, "answer": "applied"}]'
  record_refused stranger "finding 9 is no reported finding" "an answer naming no finding is refused" \
    '[{"finding": 1, "answer": "open"}, {"finding": 2, "answer": "applied"}, {"finding": 3, "answer": "applied"}, {"finding": 9, "answer": "applied"}]'
  record_refused mustdecline "is a MUST-FIX" "a MUST-FIX answered declined is refused" \
    '[{"finding": 1, "answer": "declined", "basis": "no"}, {"finding": 2, "answer": "applied"}, {"finding": 3, "answer": "applied"}]'
  record_refused noreason "declined with no reason" "declined with no reason is refused" \
    '[{"finding": 1, "answer": "open"}, {"finding": 2, "answer": "declined"}, {"finding": 3, "answer": "applied"}]'
  record_refused norow "no open row RV1-3" "an open answer with no row is refused" \
    '[{"finding": 1, "answer": "open"}, {"finding": 2, "answer": "applied"}, {"finding": 3, "answer": "open"}]'
  printf '{"not_run": "the reviewer returned no report"}\n' > "$DIR/notrun.json"
  assert_refused 2 "no open row RV1" "record ($SHAPE): a not-run review with no row is refused" -- \
    sr record "$SPEC" --outcome "$DIR/notrun.json"
  assert_file_absent "$DIR/specs/feature.review.md" "record ($SHAPE): the refused not-run review wrote no record"

  # The accepted run.
  run sr record "$SPEC" --outcome "$DIR/ok.json"
  assert_exit 0 "record ($SHAPE): a verified review with every finding answered is recorded"
  REC="$DIR/specs/feature.review.md"
  assert_contains "$output" "✓ Review record written: " "record ($SHAPE): prints the record path"
  assert_contains "$output" "Review: run 1 · 3 findings — 1 applied, 1 declined, 1 open" "record ($SHAPE): prints the summary"
  assert_contains "$output" "open: RV1-1" "record ($SHAPE): names the open row"
  assert_file_contains "$REC" "# Review record: " "record ($SHAPE): the record opens with its title"
  assert_file_contains "$REC" "> Run: 1 · critic · dispatch agent-7" "record ($SHAPE): the run line names the agent and dispatch"
  assert_file_contains "$REC" "| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |" "record ($SHAPE): the answers table header"
  assert_file_contains "$REC" "| 1 | readiness | MUST-FIX | 100 | manual | human | open | RV1-1 |" "record ($SHAPE): an open answer's basis is its row"
  assert_file_contains "$REC" '| 2 | zoom-out | SHOULD-FIX | 75 | advisory | agent | declined | the helper \| is for another case |' "record ($SHAPE): a declined answer carries its escaped reason"
  assert_file_contains "$REC" "| 3 | design | NITPICK | 50 | advisory | agent | applied | — |" "record ($SHAPE): an applied answer's basis is a dash"
  assert_file_contains "$REC" "What this proposes: a fixture" "record ($SHAPE): the report is kept verbatim, paraphrases included"
  assert_file_contains "$REC" "## Report" "record ($SHAPE): the report section"
  assert_file_contains "$SPEC" "> Review: run 1 · 3 findings — 1 applied, 1 declined, 1 open · feature.review.md" "record ($SHAPE): the spec carries the Review line"
  assert_eq "> Review: run 1 · 3 findings — 1 applied, 1 declined, 1 open · feature.review.md" \
    "$(grep -A1 '^> Origin: test' "$SPEC" | tail -1 | tr -d '\r')" "record ($SHAPE): the Review line is the last line of the blockquote under the title"
  SUM1="$(cat "$REC" "$SPEC" | cksum)"
  run sr record "$SPEC" --outcome "$DIR/ok.json"
  assert_exit 0 "record ($SHAPE): recording the same outcome again exits 0"
  assert_eq "$SUM1" "$(cat "$REC" "$SPEC" | cksum)" "record ($SHAPE): the same outcome writes the same bytes"
  assert_eq "1" "$(grep -c '^> Review:' "$SPEC")" "record ($SHAPE): one Review line"
  run "$PY" -B "$SLICE" readiness --spec "$SPEC"
  assert_exit 1 "record ($SHAPE): the written spec still parses with the visual-plan parser"
  assert_contains "$output" "not ready: RV1-1" "record ($SHAPE): the readiness gate reads the open row"

  # A second run: the earlier run's open row must be gone before it records.
  begin_run "$SPEC"
  assert_eq "2" "$RUN" "record ($SHAPE): the next run is numbered above the record"
  printf '{"not_run": "the reviewer returned no report"}\n' > "$DIR/notrun2.json"
  edit_rows "$SPEC" "" "$(rv_row "$SHAPE" RV2 open)"
  cp "$SPEC" "$DIR/stale.md"
  assert_refused 2 "open rows of an earlier run: RV1-1" "record ($SHAPE): an open RV row of an earlier run is refused" -- \
    sr record "$SPEC" --outcome "$DIR/notrun2.json"
  assert_files_identical "$DIR/stale.md" "$SPEC" "record ($SHAPE): the refused stale-row run left the spec unchanged"
  edit_rows "$SPEC" "RV1-1" ""
  run sr record "$SPEC" --outcome "$DIR/notrun2.json"
  assert_exit 0 "record ($SHAPE): a not-run review with its row is recorded"
  assert_contains "$output" "open: RV2" "record ($SHAPE): the not-run row is named open"
  assert_file_contains "$REC" "> Run: 2 · not run — the reviewer returned no report" "record ($SHAPE): the not-run record's run line"
  assert_file_not_matches "$REC" "^## (Answers|Report)" "record ($SHAPE): a not-run record carries neither section"
  assert_file_contains "$SPEC" "> Review: run 2 · not run — the reviewer returned no report · feature.review.md" "record ($SHAPE): the not-run Review line"
  assert_eq "1" "$(grep -c '^> Review:' "$SPEC")" "record ($SHAPE): the new Review line replaced the earlier one"

  # A § Decisions table the parser no longer reads.
  "$PY" -c 'import sys
p = sys.argv[1]; t = open(p, encoding="utf-8").read()
t = t.replace("\n\n## Acceptance Criteria", "\n| RV9 | broken |\n\n## Acceptance Criteria")
open(p, "w", encoding="utf-8").write(t)' "$SPEC"
  cp "$SPEC" "$DIR/broken.md"
  assert_refused 2 "row has 2 cells" "record ($SHAPE): a § Decisions table the parser cannot read is refused with its line" -- \
    sr record "$SPEC" --outcome "$DIR/notrun2.json"
  assert_files_identical "$DIR/broken.md" "$SPEC" "record ($SHAPE): the unreadable table left the spec unchanged"
done

# A spec with no blockquote under its title gets a new one.
make_spec "$BOX/nq/specs/nq.md" sdp
"$PY" -c 'import sys
p = sys.argv[1]; t = open(p, encoding="utf-8").read().replace("> Origin: test\n\n", "")
open(p, "w", encoding="utf-8").write(t)' "$BOX/nq/specs/nq.md"
begin_run "$BOX/nq/specs/nq.md"
edit_rows "$BOX/nq/specs/nq.md" "" "$(rv_row sdp RV1 open)"
printf '{"not_run": "no dispatch in this harness"}\n' > "$BOX/nq/notrun.json"
run sr record "$BOX/nq/specs/nq.md" --outcome "$BOX/nq/notrun.json"
assert_exit 0 "record: a spec with no blockquote under its title is recorded"
assert_eq "> Review: run 1 · not run — no dispatch in this harness · nq.review.md" \
  "$(grep -A2 '^# Spec: Fixture' "$BOX/nq/specs/nq.md" | tail -1 | tr -d '\r')" "record: the Review line is a new blockquote directly under the title"

# ===========================================================================
printf '\n--- skill file (AC4) ---\n'
# ===========================================================================

assert_file_contains "$SKILL" "name: spec-review" "SKILL.md: frontmatter name"
assert_file_contains "$SKILL" "description: Review a spec with one reviewer that never saw the planning conversation, answer every finding, and turn what still blocks into open decisions. Use after a spec is written and sliced, or on any spec by path." "SKILL.md: frontmatter description, verbatim"
assert_file_contains "$SKILL" 'argument-hint: "<spec path>"' "SKILL.md: frontmatter argument hint"
assert_file_contains "$SKILL" "disable-model-invocation: false" "SKILL.md: frontmatter model invocation"
assert_file_contains "$SKILL" "harness: universal" "SKILL.md: frontmatter harness"
assert_file_contains "$SKILL" "## Review record" "SKILL.md: a § Review record section"
assert_file_contains "$SKILL" "| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |" "SKILL.md: § Review record shows the answers table"
assert_file_contains "$SKILL" "> Run: <n> · critic · dispatch <id>" "SKILL.md: § Review record shows the run line"
assert_file_matches "$REPO_ROOT/README.md" '^\| `/spec-review` \|' "README: the skills table carries the /spec-review row"

finish
