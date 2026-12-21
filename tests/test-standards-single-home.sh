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

finish
