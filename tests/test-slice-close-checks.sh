#!/bin/bash
# tests/test-slice-close-checks.sh — a slice closes on evidence, not on the
# order the work was done in (specs/slice-close-checks.md).
#
# WHY THIS EXISTS
#
# /build used to require a failing test first for every criterion and ran "a
# linter / type checker if configured", which left the builder to guess a
# command. Now a slice closes when every criterion has a passing test and the
# project's declared `Lint:` / `Typecheck:` commands exit 0; test-first is a
# per-criterion mark /slice makes. These are prose contracts: a green run means
# the skills say it, not that an agent obeyed them.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

BUILD="$(under_test .agents/skills/build/SKILL.md)"
BLOCK="$(awk '/jplugin-agentic-development:begin/{p=1} p; /jplugin-agentic-development:end/{exit}' AGENTS.md \
         | tr -d '\r' | tr '\n' ' ' | tr -s ' ')"

# --- AC1: the managed block documents the two optional lines ----------------
for token in '`Lint: <command>`' '`Typecheck: <command>`'; do
  assert_contains "$BLOCK" "$token" "AC1: the managed block documents $token"
done
assert_contains "$BLOCK" "may declare \`Lint: <command>\` and \`Typecheck: <command>\`, which every slice close runs" \
  "AC1: the managed block says the lines are optional and run at slice close"

# --- AC2: /build runs the declared checks at Slice Close and in Phase 3 -----
close="$(section_body "$BUILD" '### Slice Close' | tr -d '\r' | tr '\n' ' ' | tr -s ' ')"
for token in '**Declared checks.**' '`Lint: <command>` and `Typecheck: <command>`' \
             'directly rather than through `cached-suite.sh`' \
             '`slice_outcome.py` does not run until every check exits 0' \
             'never search for a linter or guess a command' \
             'run the declared checks, then `slice_outcome.py`'; do
  assert_contains "$close" "$token" "AC2: Slice Close says '$token'"
done
assert_precedes "$close" '**Declared checks.**' 'slice_outcome.py --agent' \
  "AC2: Slice Close runs the declared checks before slice_outcome.py"
phase3="$(section_body "$BUILD" '## Phase 3 — Quality Gate' | tr -d '\r' | tr '\n' ' ' | tr -s ' ')"
assert_contains "$phase3" "re-run the affected-test command and the declared checks" \
  "AC2: Phase 3 re-runs the declared checks with the affected tests"
assert_file_not_matches "$BUILD" 'Run linter / type checker if configured' \
  "AC2: Phase 2 no longer runs a linter 'if configured'"
# Decision 8: this repository declares neither line.
assert_file_not_matches AGENTS.md '^(Lint|Typecheck): ' \
  "AC2: this repository declares no Lint: or Typecheck: line"

finish
