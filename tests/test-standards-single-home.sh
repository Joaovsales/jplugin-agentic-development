#!/bin/bash
# tests/test-standards-single-home.sh — each standard an agent works to is
# written in one place, the place that checks it (specs/standards-single-home.md).
#
# WHY THIS EXISTS
#
# Clean Code, SOLID and APOSD were stated twice: in the always-loaded AGENTS.md
# managed block and in the /quality-gate lens files that check them. Project
# conventions had a half-home in tasks/project-context.md, and /build carried
# its own copy of the model-routing policy. These pins keep one home for each:
# a rule that leaves the managed block must be found in the lens the spec's
# Behavior table names. Prose contracts: a green run means the files say it.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

STRUCT="$(under_test .agents/skills/quality-gate/references/lens-structure.md)"
DESIGN="$(under_test .agents/skills/quality-gate/references/lens-design.md)"
BLOCK="$(awk '/jplugin-agentic-development:begin/{p=1} p; /jplugin-agentic-development:end/{exit}' AGENTS.md \
         | tr -d '\r' | tr '\n' ' ' | tr -s ' ')"

# --- AC1: one Design standards entry, every rule in its lens ----------------
CORE="$(section_body AGENTS.md '## Core Principles')"
assert_contains "$CORE" '**Design standards.**' "AC1: Core Principles has a Design standards entry"
for gone in '**Clean Code**' '**APOSD Design.**' '**SOLID**'; do
  assert_not_contains "$CORE" "$gone" "AC1: Core Principles no longer has the $gone entry"
done
assert_contains "$CORE" '`<jplugin root>/skills/quality-gate/references/lens-structure.md`' \
  "AC1: the entry names lens-structure.md by its <jplugin root> path"
assert_contains "$CORE" '`<jplugin root>/skills/quality-gate/references/lens-structure.md` and `lens-design.md`' \
  "AC1: the entry names lens-design.md beside it"
for std in 'Clean Code' 'SOLID' 'APOSD'; do
  assert_contains "$CORE" "$std" "AC1: the entry names $std"
done

S_CLEAN="$(section_body "$STRUCT" '## Clean code')"
S_REUSE="$(section_body "$STRUCT" '## Code reuse')"
S_SOLID="$(section_body "$STRUCT" '## SOLID')"
S_SIMPLE="$(section_body "$STRUCT" '## Unnecessary complexity')"
D_ALL="$(flatten "$DESIGN")"

# The Behavior table, row by row: the rule and the text of its home.
assert_contains "$S_CLEAN" 'several unrelated jobs** → split by job; never by line count, and never into helpers that exist only to make it shorter' \
  "AC1: split by job, not by line count (Clean code)"
assert_contains "$S_CLEAN" 'A long parameter list signals a shallow interface → fix the interface' \
  "AC1: a long parameter list is a shallow interface (Clean code)"
assert_contains "$S_CLEAN" 'one level per function' "AC1: one abstraction level per function (Clean code)"
assert_contains "$S_CLEAN" '**Poor naming**' "AC1: meaningful names (Clean code)"
assert_contains "$S_REUSE" '**Duplicated logic**' "AC1: DRY (Code reuse)"
assert_contains "$S_SIMPLE" '**Over-abstraction**' "AC1: KISS (Unnecessary complexity)"
assert_contains "$S_SOLID" '**Single Responsibility**' "AC1: single responsibility (SOLID)"
assert_contains "$S_SOLID" '**Open/Closed**' "AC1: open/closed through strategy or registry (SOLID)"
assert_contains "$S_SOLID" 'strategy or registry' "AC1: open/closed names strategy or registry (SOLID)"
assert_contains "$S_SOLID" '**Liskov Substitution**' "AC1: Liskov substitution (SOLID)"
assert_contains "$S_SOLID" 'small interfaces' "AC1: small interfaces (SOLID)"
assert_contains "$S_SOLID" '**Dependency Inversion**' "AC1: injected dependencies (SOLID)"
assert_contains "$D_ALL" '**Information leakage**' "AC1: hide information behind simple interfaces (design item 2)"
assert_contains "$D_ALL" '**Pull complexity down**' "AC1: pull complexity downward (design item 3)"
assert_contains "$D_ALL" '**Deep vs shallow**' "AC1: deep modules over shallow (design item 1)"
assert_contains "$D_ALL" 'general-purpose one costs no more complexity' "AC1: general-purpose over special-case (design)"
assert_contains "$D_ALL" 'define out of existence' "AC1: define errors out of existence (design item 8)"
# Each added rule reads like its neighbours: the defect, an arrow, the fix or flag.
for added in 'one level per function' '**Liskov Substitution**' 'small interfaces' 'general-purpose one costs no more complexity'; do
  line="$(grep -F -- "$added" "$STRUCT" "$DESIGN" | head -1)"
  assert_contains "$line" '→' "AC1: the added rule '$added' has the defect → fix form"
done

# --- AC2: /tdd and the provider comments cite the lenses ---------------------
TDD_REFACTOR="$(awk '/^5\. \*\*Refactor\.\*\*/{p=1} p && /^6\./{exit} p' "$(under_test .agents/skills/tdd/SKILL.md)" | tr '\n' ' ' | tr -s ' ')"
assert_contains "$TDD_REFACTOR" 'lens-structure.md' "AC2: /tdd's refactor step cites lens-structure.md"
assert_contains "$TDD_REFACTOR" 'lens-design.md' "AC2: /tdd's refactor step cites lens-design.md"
assert_not_contains "$TDD_REFACTOR" 'AGENTS.md' "AC2: /tdd's refactor step no longer cites AGENTS.md"
for f in .agents/skills/task-registry/scripts/registry/providers/base.py \
         .agents/skills/task-registry/scripts/registry/providers/__init__.py; do
  assert_file_contains "$(under_test "$f")" 'lens-structure.md § *SOLID*' "AC2: $f cites lens-structure.md § SOLID"
done
# Positive control for the sweep below: the old citation read AGENTS.md § *SOLID*.
assert_sweep_empty "AC2: no skill or script cites AGENTS.md § SOLID, Clean Code or APOSD" "$0" \
  -- grep -rlIE \
     'AGENTS\.md`? § \*?(SOLID|Clean Code|APOSD)' -- .agents

# --- AC3: the conventions template ships empty --------------------------------
CONV="$(under_test project-template/docs/conventions.md)"
CONV_FLAT="$(flatten "$CONV")"
assert_file_matches "$CONV" '^# ' "AC3: the template has a title"
assert_contains "$CONV_FLAT" 'no tool can check' "AC3: the template says what belongs in it"
assert_contains "$CONV_FLAT" 'belong in the linter and type-checker configuration' "AC3: the template says what does not"
assert_contains "$CONV_FLAT" 'the account behind a lesson stays in the learning store (`tasks/solutions/`)' \
  "AC3: the template states the boundary with the learning store"
assert_contains "$CONV_FLAT" '<!-- One line per convention, under a heading that names the area: - <the rule, in one sentence> — <why, in one clause> -->' \
  "AC3: the entry format sits inside an HTML comment"
# An entry is a `- ` item outside an HTML comment; headings are left to the project.
outside="$(awk '/<!--/{c=1} !c{print} /-->/{c=0}' "$CONV")"
assert_not_contains "$outside" $'\n- ' "AC3: the template has no entry outside a comment"
case "$outside" in "- "*) fail "AC3: the template's first line outside a comment is an entry" ;; esac
assert_eq "$(printf '%s\n' "$outside" | grep -c '^##')" 0 "AC3: the template has no per-stack heading"

# --- AC4: the managed block names the file; the reviewer reads it ------------
n="$(printf '%s' "$BLOCK" | grep -o 'docs/conventions.md' | wc -l | tr -d ' ')"
assert_eq "$n" 1 "AC4: the managed block names docs/conventions.md once"
REV="$(flatten "$(under_test .agents/skills/quality-gate/references/reviewer.md)")"
for token in 'When the project has `docs/conventions.md` with at least one entry' \
             'Changed code that breaks an entry is a finding tagged `(lens: structure)`' \
             'the entry wins and the lens item is not reported' \
             'A missing file, or one with no entries, changes nothing and is not mentioned'; do
  assert_contains "$REV" "$token" "AC4: reviewer.md says '$token'"
done

# --- AC5: the [CONVENTIONS] section of project-context.md is retired ---------
# Positive control for the sweep: the retired heading read [CONVENTIONS].
assert_sweep_empty "AC5: no skill names the [CONVENTIONS] section" "$0" \
  -- grep -rlIF '[CONVENTIONS]' -- .agents
for f in .agents/skills/plan/SKILL.md .agents/skills/build/SKILL.md; do
  line="$(grep -F 'tasks/project-context.md' "$(under_test "$f")" | grep -F 'architecture' || true)"
  assert_contains "$line" 'protection list' "AC5: $f still describes the project context"
  assert_not_contains "$line" 'conventions' "AC5: $f no longer says the project context holds conventions"
done

# --- AC6: model routing out of /build -----------------------------------------
BUILD="$(under_test .agents/skills/build/SKILL.md)"
ROUTING="$(under_test .agents/references/model-routing.md)"
assert_file_not_matches "$BUILD" '^## Model Routing' "AC6: /build has no Model Routing section"
assert_file_not_matches "$BUILD" '^## Claude Code Enhancements' "AC6: /build has no Claude Code Enhancements section"
PDA="$(section_body "$(under_test .agents/skills/build/references/parallel-dispatch.md)" '## Parallel Dispatch Assessment' '^## ')"
assert_contains "$PDA" 'Disjoint slices dispatch in parallel: multiple Agent tool calls in one message' \
  "AC6: Parallel Dispatch Assessment keeps the one-message dispatch sentence"
assert_contains "$PDA" '`<this skill>/references/harness-dispatch.md` § *Pi Dispatch* and § *Codex Dispatch*' \
  "AC6: Parallel Dispatch Assessment keeps the Pi and Codex pointer"
assert_contains "$(section_body "$ROUTING" '## Tiers')" \
  'Tiers are a cost policy: run each job on the cheapest tier that does it well, and pay for a stronger one only when the cheaper one has shown it cannot.' \
  "AC6: model-routing.md § Tiers holds the cost-policy sentence"
assert_file_not_matches "$BUILD" 'Tiers are a cost policy' "AC6: /build no longer states the cost policy"
# Decision 12: the evidence rule stays in /build under its name (its wording is
# pinned by test-model-tiers.sh; this build left it byte for byte unchanged).
assert_file_matches "$BUILD" '^## When the evidence stops changing$' "AC6: /build keeps § When the evidence stops changing"

finish
