#!/bin/bash
# tests/test-adr-decisions.sh — pins specs/adr-decisions.md AC1–AC8 and AC10.
#
# WHY THIS EXISTS
#
# Both planning skills write one § Decisions table, its ADR-marked rows reach
# tasks/solutions/architecture/ at wrap-up, and the retired ideation skill is
# gone. All of it
# is prose a harness follows, so the guard is the load-bearing tokens: the
# table header, the column vocabulary, the wrap-up ADR step's parts, and the
# parser reading the new shape beside the old ones.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

SKILLS=".agents/skills"
PLAN="$SKILLS/plan/SKILL.md"
SDP="$SKILLS/system-design-planning/SKILL.md"
SDP_TMPL="$SKILLS/system-design-planning/templates/architecture-spec-template.md"
SPEC_REVIEW="$SKILLS/spec-review/SKILL.md"
py_module .agents/skills/visual-plan/scripts >/dev/null
HEADER='| ID | Question | Decision | Why | Source | ADR |'

# ── AC1: one table in both planning skills ───────────────────────────────────
for f in "$PLAN" "$SDP_TMPL"; do
  assert_file_contains "$f" "$HEADER" "AC1: $f carries the six-column Decisions header"
done
for f in "$PLAN" "$SDP"; do
  for word in '`user`' '`assumed`' '`open`' 'hard to reverse' 'surprising without context' 'real trade-off'; do
    assert_prose_contains "$f" "$word" "AC1: $f defines Source and ADR ($word)"
  done
done
SDP_ROW="$(grep -F '| Decisions |' "$SDP")"
assert_not_contains "$SDP_ROW" 'Status' "AC1: the SDP Decisions row names no Status column"
assert_not_contains "$SDP_ROW" 'recommended option,' "AC1: the SDP Decisions row has no separate recommended option"
assert_prose_contains "$PLAN" 'rewrite the Decision cell to the chosen option and change its Source from `open` to `user`' \
  "AC1: /plan Step 4 settles a row by rewriting Decision and Source"
assert_false "AC1: /plan no longer settles through an Options cell" -- grep -qF 'Options cell' "$PLAN"

# ── AC2: the parser reads the new shape and the old ones ─────────────────────
TMP="$(fixture_dir)"
cat > "$TMP/new.md" <<'EOF'
# Spec: New

## Decisions

| ID | Question | Decision | Why | Source | ADR |
|---|---|---|---|---|---|
| D1 | Where? | Store | one home | user | yes |
| D2 | Name? | ADR | one word | assumed | |
| D3 | When? | A) wrap-up B) build — recommended A | decisions move | open | yes |
EOF
cat > "$TMP/old.md" <<'EOF'
# Spec: Old

## Decisions

| ID | Decision | Options | Recommended | Wrong when | Status |
|----|----------|---------|-------------|------------|--------|
| D1 | Wire format | A, B | A | consumers outside | settled |
| D2 | Retry | A, B | B | never | open |
EOF
cat > "$TMP/parse.py" <<'EOF'
import sys
sys.dont_write_bytecode = True
from plan_md import parse_document, plain
from plan_sections import parse_decisions
for path in sys.argv[1:]:
    doc = parse_document(open(path, encoding="utf-8").read())
    sec = next(s for s in doc.sections if plain(s.title).lower() == "decisions")
    print(" ".join("%s=%s:%s" % (d.id, d.status, plain(d.chosen)) for d in parse_decisions(sec)))
EOF
run "$TEST_PYTHON" "$TMP/parse.py" "$TMP/new.md" "$TMP/old.md"
assert_exit 0 "AC2: both shapes parse"
assert_contains "$output" "D1=settled:Store D2=settled:ADR D3=open:" "AC2: user and assumed are settled, open is open, ADR column ignored"
assert_contains "$output" "D1=settled:A D2=open:B" "AC2: the old architecture dialect still parses"

# ── AC3: /spec-review gate rows in the new shape, old shapes still filled ────
GATE="$(section_body "$SPEC_REVIEW" '### Gate rows' '^#')"
assert_contains "$GATE" "$HEADER" "AC3: gate rows name the six-column table"
assert_contains "$GATE" 'the options in `Decision`, `open` in `Source`' "AC3: RV rows fill the new shape"
assert_contains "$GATE" 'older shape is not migrated' "AC3: an old-shape table is still filled in its own columns"

# ── AC4: wrap-up spec reconciliation writes the ADR-marked rows ──────────────
RECON="$SKILLS/wrap-up-session/references/spec-reconcile.md"
ADR_STEP="$(section_body "$RECON" '## Write the ADRs')"
for needle in '`ADR` = `yes`' 'marked `updated`' "session's own spec" \
  "grep -rlF 'specs/<feature>.md § Decisions <ID>.' tasks/solutions/architecture/" \
  '`/learn` § *4. Score Overlap Before Writing*' 'knowledge track' \
  'problem_type: architecture-decision' 'applies_when:' 'title:' 'date:' 'module:' 'tags:' \
  'Source: specs/<feature>.md § Decisions <ID>.' 'two `Source:` lines' \
  'ADR pending: <spec> <ID>' 'ADR mark was removed leaves its existing ADR alone' \
  'names an ADR by its path' 'rewrite that file in place'; do
  assert_contains "$ADR_STEP" "$needle" "AC4: the ADR step names $needle"
done
assert_contains "$(section_body "$RECON" '## Persist deferred work')" \
  "--criterion 'Write the ADR-marked rows of <spec> to tasks/solutions/architecture/'" \
  "AC4: a deferred spec's reconciliation task carries the ADR criterion"
assert_prose_contains tasks/solutions/README.md "spec reconciliation, which writes a spec's ADR-marked" \
  "AC4: the store README names wrap-up as a writer"

# ── AC8: planners grep ADRs before they change an area ───────────────────────
for f in "$SDP" "$PLAN"; do
  assert_prose_contains "$f" 'ADRs (`problem_type: architecture-decision`)' "AC8: $f greps the store for ADRs"
done

# ── AC5: the retired ideation skill and every live pointer are gone ──────────
RETIRED="brain""storm"
assert_file_absent "$SKILLS/$RETIRED" "AC5: the skill directory is deleted"
live="$(git grep -lwi "$RETIRED" -- . \
  ':(exclude)specs/' ':(exclude)tasks/history.md' ':(exclude)tasks/e2e-log.md' \
  ':(exclude)tasks/plans/' ':(exclude)tasks/solutions/' ':(exclude)tasks/eval-results/' \
  ':(exclude)docs/audits/' 2>/dev/null)"
untracked="$(git ls-files --others --exclude-standard | grep -v -E '^(specs|tasks|docs/audits)/' | xargs -r grep -lwi "$RETIRED" 2>/dev/null)"
assert_eq "" "$live$untracked" "AC5: no live file outside the history records names it"
assert_file_contains "$SKILLS/task-registry/lanes/none.md" '1. `/grilling <ref>`' "AC5: the none lane runs /grilling"
assert_file_contains "$SKILLS/grill-me/SKILL.md" '`/plan`' "AC5: /grill-me points feature work at /plan"
for f in .github/upstreams.json THIRD_PARTY_NOTICES.md README.md; do
  assert_false "AC5: $f drops the domain-modeling credit" -- grep -qi 'domain-modeling' "$f"
done

# ── AC6: one word for the document ───────────────────────────────────────────
assert_eq "" "$(grep -rliE 'architecture decision|decision record' "$SKILLS" 2>/dev/null)" \
  "AC6: no skill file says architecture decision or decision record"
assert_file_matches tasks/concepts.md '^- \*\*ADR\*\* — ' "AC6: the glossary defines ADR"

# ── AC7: glossary terms come from the spec, not the interview ────────────────
assert_prose_contains "$SKILLS/learn/SKILL.md" "Read the session's spec too" "AC7: /learn takes new terms from the session's spec"
assert_prose_contains "$SKILLS/grill-me/SKILL.md" "no glossary entry" "AC7: /grill-me still writes no glossary entry"

# ── AC10: /plan Step 1 interviews through /grilling with an approaches round ─
STEP1="$(section_body "$PLAN" '### 1. ' '^### ')"
assert_contains "$STEP1" 'Invoke `/grilling`' "AC10: /plan Step 1 invokes /grilling"
assert_contains "$STEP1" 'lays out two or three approaches, each with its trade-offs, and recommends one' \
  "AC10: an open approach gets the approaches round"

finish
