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
VP_DIR="$REPO_ROOT/.agents/skills/visual-plan/scripts"

BOX="$(fixture_dir)"

# The working directory the script runs in: a repository with one commit, so
# its branch and git common directory exist.
WORK="$(fixture_repo)"
printf 'x\n' > "$WORK/seed.txt"
git -C "$WORK" add -A && git -C "$WORK" commit -q -m init

sr() { ( cd "$WORK" && "$PY" -B "$SR" "$@" ); }

# rhash <spec> — plan_model.review_sha256 of the spec (specs/spec-review-trigger.md D16).
rhash() { ( cd "$VP_DIR" && "$PY" -B -c 'import sys, plan_model
print(plan_model.review_sha256(open(sys.argv[1], encoding="utf-8").read()))' "$1" ); }

# rstatus <spec> — plan_model.review_status of the spec, as `kind run reviewed_hash stale`.
rstatus() { ( cd "$VP_DIR" && "$PY" -B -c 'import sys, plan_model
s = plan_model.review_status(open(sys.argv[1], encoding="utf-8").read())
print(s.kind, s.run, s.reviewed_hash, s.stale)' "$1" ); }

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
r = {"dispatch": "dispatched", "passes": [{"agent": "general-purpose", "dispatch_id": "agent-7",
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
printf '# Review record: n.md\n> Run: 1 · general-purpose · dispatch a\n' > "$BOX/numbered/specs/n.review.md"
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
  record_refused unexplained "open rows no open answer of run 1 explains: RV1-1" "an open row whose finding was applied is refused" \
    '[{"finding": 1, "answer": "applied"}, {"finding": 2, "answer": "applied"}, {"finding": 3, "answer": "applied"}]'
  # An open RV<run> row beside a review that did run is unexplained too.
  edit_rows "$SPEC" "" "$(rv_row "$SHAPE" RV1 open)"
  cp "$SPEC" "$DIR/pristine.md"
  record_refused notrunrow "open rows no open answer of run 1 explains: RV1 — remove them" "an open RV<run> row beside a verified review is refused" "$ANSWERS_OK"
  edit_rows "$SPEC" "RV1" ""
  cp "$SPEC" "$DIR/pristine.md"
  printf '{"not_run": "the reviewer returned no report"}\n' > "$DIR/notrun.json"
  assert_refused 2 "no open row RV1" "record ($SHAPE): a not-run review with no row is refused" -- \
    sr record "$SPEC" --outcome "$DIR/notrun.json"
  assert_file_absent "$DIR/specs/feature.review.md" "record ($SHAPE): the refused not-run review wrote no record"
  # A not-run review explains its RV<run> row only, never a finding row of the run.
  edit_rows "$SPEC" "" "$(rv_row "$SHAPE" RV1 open)"
  cp "$SPEC" "$DIR/notrun-rows.md"
  assert_refused 2 "open rows no open answer of run 1 explains: RV1-1" "record ($SHAPE): a not-run review beside an open finding row is refused" -- \
    sr record "$SPEC" --outcome "$DIR/notrun.json"
  assert_files_identical "$DIR/notrun-rows.md" "$SPEC" "record ($SHAPE): the refused not-run review left the spec unchanged"
  assert_file_absent "$DIR/specs/feature.review.md" "record ($SHAPE): the not-run review beside a finding row wrote no record"
  edit_rows "$SPEC" "RV1" ""
  cp "$SPEC" "$DIR/pristine.md"

  # The accepted run.
  run sr record "$SPEC" --outcome "$DIR/ok.json"
  assert_exit 0 "record ($SHAPE): a verified review with every finding answered is recorded"
  REC="$DIR/specs/feature.review.md"
  assert_contains "$output" "✓ Review record written: " "record ($SHAPE): prints the record path"
  assert_contains "$output" "Review: run 1 · 3 findings — 1 applied, 1 declined, 1 open" "record ($SHAPE): prints the summary"
  assert_contains "$output" "open: RV1-1" "record ($SHAPE): names the open row"
  assert_file_contains "$REC" "# Review record: " "record ($SHAPE): the record opens with its title"
  assert_file_contains "$REC" "> Run: 1 · general-purpose · dispatch agent-7" "record ($SHAPE): the run line names the agent and dispatch"
  assert_file_contains "$REC" "| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |" "record ($SHAPE): the answers table header"
  assert_file_contains "$REC" "| 1 | readiness | MUST-FIX | 100 | manual | human | open | RV1-1 |" "record ($SHAPE): an open answer's basis is its row"
  assert_file_contains "$REC" '| 2 | zoom-out | SHOULD-FIX | 75 | advisory | agent | declined | the helper \| is for another case |' "record ($SHAPE): a declined answer carries its escaped reason"
  assert_file_contains "$REC" "| 3 | design | NITPICK | 50 | advisory | agent | applied | — |" "record ($SHAPE): an applied answer's basis is a dash"
  assert_file_contains "$REC" "What this proposes: a fixture" "record ($SHAPE): the report is kept verbatim, paraphrases included"
  assert_file_contains "$REC" "## Report" "record ($SHAPE): the report section"
  H="$(rhash "$SPEC")"
  assert_eq "12" "${#H}" "record ($SHAPE): the review hash is 12 characters"
  assert_file_contains "$SPEC" "> Review: run 1 · 3 findings — 1 applied, 1 declined, 1 open · spec $H · feature.review.md" "record ($SHAPE): the spec carries the Review line, stamped with the review hash (AC13)"
  assert_eq "> Review: run 1 · 3 findings — 1 applied, 1 declined, 1 open · spec $H · feature.review.md" \
    "$(grep -A1 '^> Origin: test' "$SPEC" | tail -1 | tr -d '\r')" "record ($SHAPE): the Review line is the last line of the blockquote under the title"
  assert_file_contains "$REC" "> Run: 1 · general-purpose · dispatch agent-7 · spec $H" "record ($SHAPE): the record's run line ends with the review hash (AC13)"
  assert_eq "reviewed 1 $H False" "$(rstatus "$SPEC" | tr -d '\r')" "record ($SHAPE): review_status reads a review that ran back, fresh (AC13)"
  SUM1="$(cat "$REC" "$SPEC" | cksum)"
  run sr record "$SPEC" --outcome "$DIR/ok.json"
  assert_exit 0 "record ($SHAPE): recording the same outcome again exits 0"
  assert_eq "$SUM1" "$(cat "$REC" "$SPEC" | cksum)" "record ($SHAPE): the same outcome writes the same bytes"
  assert_eq "1" "$(grep -c '^> Review:' "$SPEC")" "record ($SHAPE): one Review line"
  run "$PY" -B "$SLICE" readiness --spec "$SPEC"
  assert_exit 1 "record ($SHAPE): the written spec still parses with the visual-plan parser"
  assert_contains "$output" "not ready: RV1-1" "record ($SHAPE): the readiness gate reads the open row"
  # specs/spec-review-trigger.md AC4: the run line `record` writes satisfies a required review.
  run "$PY" -B "$SLICE" readiness --spec "$SPEC" --unattended
  assert_eq "not ready: RV1-1" "$output" "record ($SHAPE): a recorded run satisfies a required review — no review missing"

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
  H="$(rhash "$SPEC")"
  assert_file_contains "$REC" "> Run: 2 · not run — the reviewer returned no report · spec $H" "record ($SHAPE): the not-run record's run line ends with the review hash (AC13)"
  assert_file_not_matches "$REC" "^## (Answers|Report)" "record ($SHAPE): a not-run record carries neither section"
  assert_file_contains "$SPEC" "> Review: run 2 · not run — the reviewer returned no report · spec $H · feature.review.md" "record ($SHAPE): the not-run Review line, stamped with the review hash (AC13)"
  assert_eq "not_run 2 $H False" "$(rstatus "$SPEC" | tr -d '\r')" "record ($SHAPE): review_status reads a review that did not run back (AC13)"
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
assert_eq "> Review: run 1 · not run — no dispatch in this harness · spec $(rhash "$BOX/nq/specs/nq.md") · nq.review.md" \
  "$(grep -A2 '^# Spec: Fixture' "$BOX/nq/specs/nq.md" | tail -1 | tr -d '\r')" "record: the Review line is a new blockquote directly under the title"

# ===========================================================================
printf '\n--- review hash and status (specs/spec-review-trigger.md AC12, AC13) ---\n'
# ===========================================================================

# AC12: the hash leaves out the Review line, the whole § Build Order (its prompt
# fence included) and the RV rows; any other line changes it.
HASHES="$(cd "$VP_DIR" && "$PY" -B -c 'import plan_model
base = """---
implementation_paths:
  - src/x.py
---

# Spec: H

> Origin: test
> Review: run 1 · 0 findings — 0 applied, 0 declined, 0 open · spec 000000000000 · h.review.md

## Summary

A fixture.

## Build Order

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | One | x | `src/x.py` | — | 1 | `make` | 1 file |

Build prompt:

```
Invoke `/build` for `specs/h.md`.
```

## Decisions

| # | Question | Decision | Source | Why |
|---|----------|----------|--------|-----|
| D1 | One | A | user | — |
| RV1-1 | change it | open | — | — |

## Acceptance Criteria

- AC1: it works.
"""
h = plan_model.review_sha256
same = {
    "review line": base.replace("spec 000000000000 · h.review.md", "spec 111111111111 · h.review.md"),
    "no review line": base.replace("> Review: run 1 · 0 findings — 0 applied, 0 declined, 0 open · spec 000000000000 · h.review.md\n", ""),
    "build order": base.replace("| 1 | One | x |", "| 1 | Two | y |").replace("Invoke `/build`", "Run `/build`"),
    "rv row": base.replace("| RV1-1 | change it | open | — | — |", "| RV1-1 | change it | A | user | — |"),
    "crlf": base.replace("\n", "\r\n"),
}
other = {
    "summary": base.replace("A fixture.", "A changed fixture."),
    "decision": base.replace("| D1 | One | A |", "| D1 | One | B |"),
    "criterion": base.replace("it works.", "it still works."),
}
print(len(h(base)))
for name, text in same.items():
    print(name, "same" if h(text) == h(base) else "differs")
for name, text in other.items():
    print(name, "same" if h(text) == h(base) else "differs")
print("full-text hash", "same" if plan_model.spec_sha256(base)[:12] == h(base) else "differs")
')"
HASHES="$(printf '%s' "$HASHES" | tr -d '\r')"
assert_contains "$HASHES" $'12\n' "review_sha256: 12 characters"
for name in "review line" "no review line" "build order" "rv row" "crlf"; do
  assert_contains "$HASHES" "$name same" "review_sha256 (AC12): unchanged by the $name"
done
for name in summary decision criterion; do
  assert_contains "$HASHES" "$name differs" "review_sha256 (AC12): a changed $name changes the hash"
done
assert_contains "$HASHES" "full-text hash differs" "review_sha256: not the page's full-text hash, which plan_render.py --hash keeps"

# AC13: review_status reads every line form; a line with no hash is stale with no reviewed hash.
FORMS="$(cd "$VP_DIR" && "$PY" -B -c 'import plan_model
head = "# Spec: F\n\n> Origin: test\n"
body = "\n## Summary\n\nA fixture.\n"
cur = plan_model.review_sha256(head + body)
lines = {
    "none": None,
    "skipped": "> Review: skipped — one slice, one component, no contract change, attended run",
    "reviewed": "> Review: run 3 · 2 findings — 2 applied, 0 declined, 0 open · spec %s · f.review.md" % cur,
    "stale": "> Review: run 3 · 2 findings — 2 applied, 0 declined, 0 open · spec 0123456789ab · f.review.md",
    "legacy": "> Review: run 3 · 2 findings — 2 applied, 0 declined, 0 open · f.review.md",
    "not_run": "> Review: run 4 · not run — no dispatch · spec %s · f.review.md" % cur,
    "waived": "> Review: run 4 · waived — ship it · not run — no dispatch · spec %s · f.review.md" % cur,
    "quoted": None,
}
for name, line in lines.items():
    text = head + (line + "\n" if line else "") + body
    if name == "quoted":
        text = head + body + "\n> Review: run 9 · 0 findings — 0 applied, 0 declined, 0 open · spec %s · f.review.md\n" % cur
    s = plan_model.review_status(text)
    print(name, s.kind, s.run, "cur" if s.reviewed_hash == cur else s.reviewed_hash, s.stale, s.words, "|", s.label)
')"
FORMS="$(printf '%s' "$FORMS" | tr -d '\r')"
assert_contains "$FORMS" "none none None None False None | not reviewed" "review_status (AC13): no line"
assert_contains "$FORMS" "skipped skipped None None False None | review skipped" "review_status (AC13): a skip line"
assert_contains "$FORMS" "reviewed reviewed 3 cur False None | reviewed run 3 at " "review_status (AC13): a review that ran, of this version"
assert_contains "$FORMS" "stale reviewed 3 0123456789ab True None | run 3 reviewed an earlier version (0123456789ab → " "review_status (AC13): a review of an earlier version names both hashes"
assert_contains "$FORMS" "legacy reviewed 3 None True None | run 3 reviewed an earlier version (version not recorded → " "review_status (AC13): a line with no hash is stale, with no reviewed hash"
assert_contains "$FORMS" "not_run not_run 4 cur False None | run 4 did not run" "review_status (AC13): a review that did not run"
assert_contains "$FORMS" "waived waived 4 cur False ship it | run 4 waived by the owner" "review_status (AC13): an owner waiver keeps its words"
assert_contains "$FORMS" "quoted none None None False None | not reviewed" "review_status: a Review line quoted in the body is no review line"

# AC12, end to end: an applied finding edits the spec, record runs, then /slice
# rewrites § Build Order and its fence and the user settles the RV row — the
# review stays fresh.
E2E="$BOX/e2e/specs/e.md"
make_spec "$E2E" plan
"$PY" -c 'import sys
p = sys.argv[1]; t = open(p, encoding="utf-8").read()
t = t.replace("\n## Decisions\n", "\n## Build Order\n\n| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |\n|---|-------|----------|---------|------------|-----|--------|------|\n| 1 | One | x | `src/x.py` | — | 1 | `make` | 1 file |\n\n## Decisions\n")
open(p, "w", encoding="utf-8").write(t)' "$E2E"
begin_run "$E2E"
edit_rows "$E2E" "" "$(rv_row plan RV1-1 open)"
make_review "$BOX/e2e/rev" "$NONCE"
make_outcome "$BOX/e2e/ok.json" "$BOX/e2e/rev" "$ANSWERS_OK"
"$PY" -c 'import sys
p = sys.argv[1]; t = open(p, encoding="utf-8").read()
open(p, "w", encoding="utf-8").write(t.replace("A fixture.", "A fixture, with the finding applied."))' "$E2E"
run sr record "$E2E" --outcome "$BOX/e2e/ok.json"
assert_exit 0 "review hash (AC12): record runs on the edited spec"
E2E_H="$(rhash "$E2E")"
"$PY" -c 'import sys
p = sys.argv[1]; t = open(p, encoding="utf-8").read()
t = t.replace("| 1 | One | x |", "| 1 | One, resliced | x |")
t = t.replace("\n## Decisions\n", "\nBuild prompt:\n\n```\nInvoke `/build` for `specs/e.md`.\n```\n\n## Decisions\n")
t = t.replace("| RV1-1 | change the spec as finding asks | A) change the spec, B) keep it | open | — |", "| RV1-1 | change the spec as finding asks | A) change the spec, B) keep it | A | — |")
open(p, "w", encoding="utf-8").write(t)' "$E2E"
assert_file_contains "$E2E" "| 1 | One, resliced | x |" "review hash (AC12): the fixture's § Build Order was rewritten"
assert_file_contains "$E2E" "| RV1-1 | change the spec as finding asks | A) change the spec, B) keep it | A | — |" "review hash (AC12): the fixture's RV row was settled"
assert_eq "reviewed 1 $E2E_H False" "$(rstatus "$E2E" | tr -d '\r')" "review hash (AC12): after the re-slice and the settled row the review is fresh, of the text record read"
assert_eq "$E2E_H" "$(rhash "$E2E")" "review hash (AC12): the re-slice and the settled row leave the hash unchanged"

# ===========================================================================
printf '\n--- waive: the owner waives a review that did not run (specs/spec-review-trigger.md AC16, D18) ---\n'
# ===========================================================================

for SHAPE in plan sdp; do
  WDIR="$BOX/w-$SHAPE"
  WSPEC="$WDIR/specs/feature.md"
  WREC="$WDIR/specs/feature.review.md"
  make_spec "$WSPEC" "$SHAPE"
  begin_run "$WSPEC"
  edit_rows "$WSPEC" "" "$(rv_row "$SHAPE" RV1 open)"
  printf '{"not_run": "no dispatch in this harness"}\n' > "$WDIR/notrun.json"
  run sr record "$WSPEC" --outcome "$WDIR/notrun.json"
  assert_exit 0 "waive ($SHAPE): the fixture records a review that did not run"
  WH="$(rhash "$WSPEC")"
  # waive_refused <fragment> <message> <words>
  waive_refused() {
    cp "$WSPEC" "$WDIR/before.md"; cp "$WREC" "$WDIR/before.review.md"
    assert_refused 2 "$1" "waive ($SHAPE): $2" -- sr waive "$WSPEC" --words "$3"
    assert_files_identical "$WDIR/before.md" "$WSPEC" "waive ($SHAPE): $2 — the spec is unchanged"
    assert_files_identical "$WDIR/before.review.md" "$WREC" "waive ($SHAPE): $2 — the record is unchanged"
  }
  waive_refused "the owner's words are required" "empty words are refused" "  "
  waive_refused "RV1 is open" "an open RV row is refused" "ship it"
  if [ "$SHAPE" = plan ]; then
    edit_rows "$WSPEC" "RV1" "| RV1 | review did not run | A) run it again, B) build without a review | user | — |"
    waive_refused "RV1 is settled but does not choose B — replace its Decision cell with B" "a settled row listing both options is refused" "ship it"
    edit_rows "$WSPEC" "RV1" "| RV1 | review did not run | A | user | — |"
    waive_refused "does not choose B" "a row settled on A is refused" "ship it"
    edit_rows "$WSPEC" "RV1" "| RV1 | review did not run | B) build without a review | user | — |"
  else
    edit_rows "$WSPEC" "RV1" "| RV1 | review did not run | A) run it again, B) build without a review | A | — | settled |"
    waive_refused "replace its Recommended cell with B" "an architecture row settled on A is refused, naming its Recommended cell" "ship it"
    edit_rows "$WSPEC" "RV1" "| RV1 | review did not run | A) run it again, B) build without a review | B | — | settled |"
  fi
  waive_refused "'·' separates the Review line's fields" "words carrying the field separator are refused" "ship · it"
  mv "$WREC" "$WDIR/kept.review.md"
  cp "$WSPEC" "$WDIR/before.md"
  assert_refused 2 "the review record feature.review.md is missing" "waive ($SHAPE): a missing record is refused" -- \
    sr waive "$WSPEC" --words "ship it"
  assert_files_identical "$WDIR/before.md" "$WSPEC" "waive ($SHAPE): a missing record — the spec is unchanged"
  grep -v '^> Run:' "$WDIR/kept.review.md" > "$WREC"
  waive_refused "holds no \`> Run: 1\` line" "a record with no run line is refused" "ship it"
  mv "$WDIR/kept.review.md" "$WREC"
  # A retry after a spec write that failed: the record already carries a waiver.
  "$PY" -c 'import sys, re
p = sys.argv[1]; t = open(p, encoding="utf-8").read()
open(p, "w", encoding="utf-8").write(re.sub(r"^(> Run: 1 .*)$", r"\1 · waived — an earlier try", t, count=1, flags=re.M))' "$WREC"
  run sr waive "$WSPEC" --words "ship it,  the owner said"
  assert_exit 0 "waive ($SHAPE): a not-run review whose row is settled on B is waived"
  assert_file_contains "$WSPEC" "> Review: run 1 · waived — ship it, the owner said · not run — no dispatch in this harness · spec $WH · feature.review.md" \
    "waive ($SHAPE): the line reads as the owner's waiver (AC16)"
  assert_eq "1" "$(grep -c '^> Review:' "$WSPEC")" "waive ($SHAPE): one Review line"
  assert_file_contains "$WREC" "> Run: 1 · not run — no dispatch in this harness · spec $WH · waived — ship it, the owner said" \
    "waive ($SHAPE): the record's run line carries the waiver"
  assert_eq "waived 1 $WH False" "$(rstatus "$WSPEC" | tr -d '\r')" "waive ($SHAPE): review_status reads the waiver"
  waive_refused "is not a review that did not run" "a waived line is not waived twice" "again"
  run "$PY" -B "$SLICE" readiness --spec "$WSPEC"
  assert_exit 0 "waive ($SHAPE): readiness passes attended once no other id is open"
  run "$PY" -B "$SLICE" readiness --spec "$WSPEC" --unattended
  assert_eq "not ready: review missing" "$output" "waive ($SHAPE): an unattended run takes no waiver (AC16)"
done
make_spec "$BOX/w-fresh/specs/f.md" plan
begin_run "$BOX/w-fresh/specs/f.md"
make_review "$BOX/w-fresh/rev" "$NONCE" 'comprehension: none
zoom-out: none
readiness: none
design: none'
make_outcome "$BOX/w-fresh/ok.json" "$BOX/w-fresh/rev" "[]"
sr record "$BOX/w-fresh/specs/f.md" --outcome "$BOX/w-fresh/ok.json" >/dev/null
assert_refused 2 "only a \`not run\` review is waived" "waive: a review that ran is never waived" -- \
  sr waive "$BOX/w-fresh/specs/f.md" --words "ship it"

# The Review line is read through plan_model (D19): spec_review holds no grammar of its own.
assert_file_not_matches "$SR" 'REVIEW_LINE = ' "review line: spec_review.py no longer defines the Review line pattern"
assert_file_not_matches "$SR" 'def review_line' "review line: spec_review.py keeps no reader of its own"

# `with_review_line` is public: `slice.py review-trigger` writes its skip line
# through it, and a later run line replaces that skip line (specs/spec-review-trigger.md D11).
WRL="$(cd "$(dirname "$SR")" && "$PY" -B -c 'import spec_review
t = "# Spec: X\n\n> Origin: test\n> Review: skipped — one slice, one component, no contract change, attended run\n\nBody\n"
print(spec_review.with_review_line(t, "> Review: run 1 · 0 findings — 0 applied, 0 declined, 0 open · x.review.md"), end="")' | tr -d '\r')"
assert_eq $'# Spec: X\n\n> Origin: test\n> Review: run 1 · 0 findings — 0 applied, 0 declined, 0 open · x.review.md\n\nBody' "$WRL" \
  "with_review_line: a run line replaces a skip line in place"
assert_file_not_matches "$SR" '_with_review_line' "with_review_line: the private name is gone, so there is one writer"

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
assert_file_contains "$SKILL" "> Run: <n> · general-purpose · dispatch <id>" "SKILL.md: § Review record shows the run line"
assert_file_matches "$REPO_ROOT/README.md" '^\| `/spec-review` \|' "README: the skills table carries the /spec-review row"

# ===========================================================================
printf '\n--- lens files (AC6) ---\n'
# ===========================================================================

REFS="$SKILL_DIR/references"
for lens in comprehension zoom-out readiness design; do
  f="$REFS/lens-$lens.md"
  assert_file_matches "$f" "^# Lens: \`$lens\`" "lens $lens: opens '# Lens: ' with its name in backticks"
  assert_file_matches "$f" '^\*\*Question\*\*' "lens $lens: carries a **Question** line"
  assert_file_contains "$f" "Tag every finding from this lens \`(lens: $lens)\`." "lens $lens: tells the reviewer its tag"
done

f="$REFS/lens-comprehension.md"
assert_file_contains "$f" "What this proposes:" "comprehension: has the reviewer write What this proposes"
assert_file_contains "$f" "How the existing system works, per this spec:" "comprehension: has the reviewer write How the existing system works, per this spec"
assert_prose_contains "$f" "Until both paraphrases below are written, open nothing beyond the spec, \`AGENTS.md\` and \`tasks/concepts.md\`" \
  "comprehension: nothing beyond the spec, AGENTS.md and concepts.md is opened before the paraphrases"
assert_prose_contains "$f" "A section you cannot paraphrase is a MUST-FIX" "comprehension: an unparaphrasable section is a MUST-FIX"
assert_prose_contains "$f" "Flag a term only when it is specific to this project and defined neither in the spec" \
  "comprehension: a term is flagged only when project-specific and undefined"
assert_prose_contains "$f" "nor in \`tasks/concepts.md\`" "comprehension: the glossary counts as a definition"

f="$REFS/lens-zoom-out.md"
assert_prose_contains "$f" "Before any reuse finding, search the tree" "zoom-out: searches the tree before any reuse finding"
assert_prose_contains "$f" "\`AGENTS.md\` § *Code Economy* is the standard. Walk its seven rungs" "zoom-out: judges against the seven Code Economy rungs"
for rung in "Necessity (YAGNI)" "Existing code" "Standard library" "Native platform" "Existing dependency" "One line" "Minimal viable code"; do
  assert_file_contains "$f" "**$rung**" "zoom-out: names the rung $rung"
done

f="$REFS/lens-readiness.md"
assert_prose_contains "$f" "Every path and symbol the spec says exists" "readiness: checks every path and symbol against the tree"
assert_prose_contains "$f" "the code contradicts is a MUST-FIX" "readiness: a statement the code contradicts is a MUST-FIX"
assert_prose_contains "$f" "A choice left to the builder" "readiness: reports a choice left to the builder"
assert_prose_contains "$f" "A slice whose Surface cannot deliver its criteria" "readiness: reports a Surface that cannot deliver its criteria"
assert_prose_contains "$f" "A slice whose Verify does not run a test its criteria name" "readiness: reports a Verify that runs no named test"
assert_prose_contains "$f" "Do not report a path the spec marks \`NEW\`" "readiness: a NEW path is not reported"
assert_prose_contains "$f" "or lists only as a path to create" "readiness: a path to create is not reported"

f="$REFS/lens-design.md"
assert_prose_contains "$f" "Two spec lines that contradict each other are a MUST-FIX that quotes both lines" "design: a contradiction is a MUST-FIX quoting both"
assert_prose_contains "$f" "Stated behaviour no acceptance criterion covers" "design: reports stated behaviour no criterion covers"
assert_prose_contains "$f" "A criterion no test could pin" "design: reports a criterion no test could pin"
assert_prose_contains "$f" "Answer the questions of \`<jplugin root>/skills/system-design-planning/references/review-card.md\` for the sections the spec carries" \
  "design: answers the review card for the sections the spec carries"

# ===========================================================================
printf '\n--- the skill (AC7, AC8) ---\n'
# ===========================================================================

SK="$(tr -s '[:space:]' ' ' < "$SKILL")"
assert_prose_contains "$SKILL" "**Input:** one argument, the path to a spec" "AC7: the skill takes one argument"
assert_prose_contains "$SKILL" "Run these steps in this order, and nothing before step 1: 1. **Begin.** \`python3 <this skill>/scripts/spec_review.py begin <spec>\`" \
  "AC7: begin is the first thing the skill does"
assert_contains "$SK" 'Read `<this skill>/../../references/finding-model.md`, the copy installed with this skill' "AC7: finding-model.md is read beside the skill"
assert_contains "$SK" "project's vendored references directory is never read" "AC7: the project's copy is never read"
assert_contains "$SK" 'review dispatch refused: finding-model.md not found beside this skill — reinstall jplugin' \
  "AC7: a missing finding-model.md beside the skill prints the refusal"
assert_contains "$SK" 'record the review as `not run` with the reason `finding-model.md not found beside this skill — reinstall jplugin`' "AC7: a missing reference is recorded as not run"
assert_contains "$SK" "paste its § *Emission format* into the prompt verbatim" "AC7: the emission format is pasted verbatim"
assert_contains "$SK" "Dispatch a general agent in a **fresh context, never a fork**" "AC7: a general agent is dispatched in a fresh context, never a fork"
assert_contains "$SK" "§ *Agents*" "AC7: the agent per harness is read from model-routing.md § Agents, not named here"
assert_not_contains "$SK" "\`critic\`" "AC7: no retired persona is named (#572)"
assert_contains "$SK" "**Dispatch the goldfish** once" "AC7: the reviewer is dispatched once"
assert_contains "$SK" "planner floor" "AC7: the planner floor is stated"
assert_contains "$SK" "This skill names tiers only." "AC7: the skill names tiers, never a model alias"
assert_file_not_matches "$SKILL" '(^|[^a-z])(sonnet|opus|haiku)([^a-z]|$)' "AC7: no model alias appears in the skill"
assert_contains "$SK" '<this skill>/../../references/review-dispatch-contract.md' "AC7: the prompt is built under the Review Dispatch Contract"
assert_file_contains "$SKILL" "deferrals: none" "AC7: deferrals: none is present"
assert_file_contains "$SKILL" "no spec —" "AC7: no spec — is present"
assert_contains "$SK" "review this spec; the repository is evidence for its claims, never the subject; never open \`specs/*.review.md\`, \`tasks/checkpoint.md\` or \`tasks/history.md\`" \
  "AC7/D20: the boundary names the three files the reviewer never opens"
assert_contains "$SK" "a \`settled\` row whose ID begins \`RV\` is a decision like any other" "AC7: the boundary keeps a settled RV row in the design"
assert_contains "$SK" "For a spec outside \`specs/\`, add its record's path" "D20: a spec outside specs/ adds its own record path to the boundary"
assert_contains "$SK" "**Never carried:** conversation text, an interview answer the spec does not state, the review record, the builder canary, and the author's account of why the design is right." \
  "AC7: the never-carried list"
assert_contains "$SK" "the escape hatch of \`<this skill>/../../references/subagent-resilience.md\` Rule 1, with no number of tool calls" "AC7: the escape hatch, with no tool-call budget (#576)"
assert_precedes "$SK" "lens-comprehension.md" "lens-zoom-out.md" "AC7: comprehension is read before zoom-out"
assert_precedes "$SK" "lens-zoom-out.md" "lens-readiness.md" "AC7: zoom-out before readiness"
assert_precedes "$SK" "lens-readiness.md" "lens-design.md" "AC7: readiness before design"

assert_precedes "$SK" "1. **Begin.**" "2. **Resolve the output format.**" "AC8 order: begin, then resolve the reference"
assert_precedes "$SK" "2. **Resolve the output format.**" "3. **Dispatch the goldfish**" "AC8 order: resolve, then dispatch"
assert_precedes "$SK" "3. **Dispatch the goldfish**" "4. **Check the report.**" "AC8 order: dispatch, then findings"
assert_precedes "$SK" "4. **Check the report.**" "5. **Compare the paraphrases.**" "AC8 order: findings, then the paraphrases"
assert_precedes "$SK" "5. **Compare the paraphrases.**" "6. **Remove the earlier rows.**" "AC8 order: paraphrases, then remove earlier rows"
assert_precedes "$SK" "6. **Remove the earlier rows.**" "7. **Answer every finding**" "AC8 order: remove rows, then answer"
assert_precedes "$SK" "7. **Answer every finding**" "8. **Record.**" "AC8 order: answer, then record"
assert_contains "$SK" "run \`spec_review.py findings <spec> --outcome <json>\`. On exit 2, or when the dispatch returned no report, dispatch once more with the same prompt" \
  "AC8: findings on exit 2 or no report retries once with the same prompt"
assert_contains "$SK" "A second failure is a review that did not run." "AC8: a second failure is not run"
assert_contains "$SK" 'Print `Paraphrase: matches`, or `Paraphrase: differed — <what was made clearer>`' "AC8: prints the Paraphrase line"
assert_contains "$SK" "edit the spec so the next reader cannot misread it" "AC8: a misread is fixed in the spec"
assert_contains "$SK" "never before the dispatch" "AC8: earlier rows are removed only after the dispatch"
assert_contains "$SK" "The author may apply any finding it accepts, whatever class or owner the reviewer gave it" "AC8/D19: any accepted finding may be applied"
assert_contains "$SK" "A finding whose fix would change what a \`settled\` § Decisions row decides is never applied" "AC8: a settled decision is never overridden"
assert_contains "$SK" "a SHOULD-FIX or NITPICK the author does not fix, only with a reason" "AC8: a lesser finding is declined only with a reason"
assert_contains "$SK" "A MUST-FIX is never declined." "AC8: a MUST-FIX is never declined"
assert_contains "$SK" "writes an \`RV<run>-<n>\` row in § Decisions (§ *Gate rows*)" "AC8: an open answer writes an RV<run>-<n> row"
assert_contains "$SK" "after writing an \`RV<run>\` row" "AC8: a review that did not run writes an RV<run> row"
assert_contains "$SK" "This skill dispatches no second reviewer and no tie-break, and never reviews inline" "AC8/D6/D8/D12: no second reviewer, tie-break or inline review"
assert_contains "$SK" "run \`spec_review.py record <spec> --outcome <json>\`. Relay what it prints; a refusal is relayed as printed" "AC8: ends by calling record and relaying it"
assert_contains "$SK" "re-run /slice <spec>" "AC8: prints the re-run /slice line"
assert_contains "$SK" "(only when the spec carries § Build Order)" "AC8: only when the spec carries § Build Order"
assert_contains "$SK" "A review with no verified report is never recorded as zero findings." "no silent pass: not run is never zero findings"

# ===========================================================================
printf '\n--- attribution (AC13) ---\n'
# ===========================================================================

EGM_REV=70406c4d22cc7ea8299637c2c5b44625c48b3f08
EGM_PATHS="LICENSE agents/comprehension.md agents/zoom_out.md agents/implementation_readiness.md resources/document_standards/zoom-out-standard.md resources/document_standards/implementation-readiness-standard.md"
SOURCE="$("$PY" -c 'import json, sys
s = [x for x in json.load(open(sys.argv[1], encoding="utf-8"))["sources"] if x.get("id") == "elephant-goldfish-model"]
if len(s) == 1:
    s = s[0]
    print("url", s.get("url")); print("ref", s.get("ref")); print("baseline", s.get("baseline"))
    print("notice", s.get("source_notice"))
    for p in s.get("paths", []): print("path", p)' "$REPO_ROOT/.github/upstreams.json")"
assert_contains "$SOURCE" "url https://github.com/google/elephant-goldfish-model.git" "upstreams: one source with id elephant-goldfish-model and its url"
assert_contains "$SOURCE" "ref refs/heads/main" "upstreams: the source tracks refs/heads/main"
assert_contains "$SOURCE" "baseline $EGM_REV" "upstreams: the baseline is the pinned revision"
assert_contains "$SOURCE" "notice THIRD_PARTY_NOTICES.md" "upstreams: the source names THIRD_PARTY_NOTICES.md"
NOTICES="$REPO_ROOT/THIRD_PARTY_NOTICES.md"
NOTICE_BODY="$(awk '/^## Elephant-Goldfish Model/{p=1;next} p&&/^## /{exit} p' "$NOTICES" | tr -s '[:space:]' ' ')"
for path in $EGM_PATHS; do
  assert_contains "$SOURCE" "path $path" "upstreams: the source lists $path"
  assert_contains "$NOTICE_BODY" "blob/$EGM_REV/$path" "notices: the entry lists $path at the pinned revision"
done
assert_eq "6" "$(printf '%s\n' "$SOURCE" | grep -c '^path ')" "upstreams: the five adapted files plus LICENSE, and nothing else"
assert_contains "$NOTICE_BODY" "google/elephant-goldfish-model" "notices: the entry names the upstream repository"
assert_contains "$NOTICE_BODY" "pinned at revision \`$EGM_REV\`" "notices: the entry names the revision"
assert_contains "$NOTICE_BODY" "five source files below other than \`LICENSE\` were modified" "notices: the entry states the files were modified"
assert_contains "$NOTICE_BODY" "Licensed under the Apache License, Version 2.0" "notices: the entry carries the Apache-2.0 notice"
PROVENANCE="$(awk '/^## Provenance/{p=1;next} p&&/^## /{exit} p' "$SKILL" | tr -s '[:space:]' ' ')"
assert_contains "$PROVENANCE" "google/elephant-goldfish-model" "SKILL.md § Provenance names the upstream"
assert_contains "$PROVENANCE" "$EGM_REV" "SKILL.md § Provenance names the revision"
assert_contains "$PROVENANCE" "**Upstream's:**" "SKILL.md § Provenance says what is upstream's"
assert_contains "$PROVENANCE" "**Local:**" "SKILL.md § Provenance says what is local"

# ===========================================================================
printf '\n--- glossary (AC14) ---\n'
# ===========================================================================

CONCEPTS="$REPO_ROOT/tasks/concepts.md"
VOCAB="$(awk '/^## Project vocabulary/{p=1;next} p&&/^## /{exit} p' "$CONCEPTS")"
TERMS="$(printf '%s\n' "$VOCAB" | grep -oE '^- \*\*[^*]+\*\*' | sed 's/^- \*\*//; s/\*\*$//')"
assert_contains "$TERMS" "goldfish" "concepts: defines goldfish under Project vocabulary"
assert_contains "$TERMS" "review record" "concepts: defines review record under Project vocabulary"
assert_eq "$(printf '%s\n' "$TERMS" | sort -f)" "$TERMS" "concepts: Project vocabulary stays in alphabetical order"
ROUND_NOW="$(grep -E '^- \*\*round\*\*' "$CONCEPTS" | tr -d '\r')"
ROUND_BASE="$(git -C "$REPO_ROOT" show fa4ee00:tasks/concepts.md 2>/dev/null | grep -E '^- \*\*round\*\*' | tr -d '\r')"
if [ -n "$ROUND_BASE" ]; then
  assert_eq "$ROUND_BASE" "$ROUND_NOW" "concepts: the existing round entry is unchanged"
else
  assert_true "concepts: a round entry exists" -- test -n "$ROUND_NOW"
fi
OVERVIEW="$(awk '/^## Overview/{p=1;next} p&&/^## /{exit} p' "$SKILL" | tr -s '[:space:]' ' ')"
assert_contains "$OVERVIEW" "a **goldfish**" "SKILL.md: the overview calls its reviewer a goldfish"

finish
