# tests/test-agents.sh — dispatch runs on briefs, not personas (#548).
#
# Verifies:
#   - the template ships no persona: no .agents/agents/ or .claude/agents/, and
#     the plugin manifest declares no agents
#   - every brief model-routing.md § Agents names exists, and the review briefs
#     emit all four finding axes (see § 3)
#   - no skill, shared reference or managed-block text names a persona (see § 5)
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

ROUTING=.agents/references/model-routing.md
REVIEWER=.agents/skills/quality-gate/references/reviewer.md
ADVERSARIAL=.agents/references/adversarial-review.md
RED_FLAGS=.agents/skills/software-design-expert-review/references/red-flags.md
SLICE_BRIEF=.agents/skills/build/references/delegated-slice.md
under_test "$ROUTING" >/dev/null

# --- 1. No persona ships ------------------------------------------------------
for dir in .agents/agents .claude/agents; do
  assert_true "Agents: $dir is gone" -- test ! -e "$dir"
done
assert_true "Agents: the plugin manifest declares no agents" -- \
  python3 -c 'import json,sys; sys.exit("agents" in json.load(open(".claude-plugin/plugin.json")))'

# --- 2. Every brief the routing table names exists ----------------------------
# The § Agents briefs table is what a dispatcher copies into a prompt: a path
# there with no file is a dispatch that reads nothing.
briefs="$(awk '
  { sub(/\r$/, "") }
  /^## Agents/ { inside = 1; next }
  inside && /^## / { exit }
  inside && /^\| / { while (match($0, /`<jplugin root>\/[^`]*\.md`/)) { print substr($0, RSTART + 16, RLENGTH - 17); $0 = substr($0, RSTART + RLENGTH) } }
' "$ROUTING")"
brief_count="$(printf '%s\n' "$briefs" | grep -c . || true)"
assert_true "Agents: model-routing.md § Agents names at least five briefs ($brief_count)" -- test "$brief_count" -ge 5
for brief in $briefs; do
  assert_file_exists ".agents/$brief" "Agents: brief .agents/$brief exists"
done

# --- 3. The review briefs emit all four finding axes --------------------------
# These briefs' output feeds the Apply Gate. A brief that drops an axis sends a
# finding with no confidence downstream, where it degrades to anchor 50 and is
# never applied -- a silently dropped axis reads as "reviewer found nothing".
for f in "$REVIEWER" "$ADVERSARIAL" "$RED_FLAGS"; do
  for axis in "four axes" "evidence:" "failure:" "confidence: 100" "autofix_class:" "owner: agent"; do
    assert_file_contains "$f" "$axis" "Findings: $f names '$axis'"
  done
  assert_file_matches "$f" 'do not edit files|You do not edit files' "Findings: $f says in plain words that the reviewer edits nothing"
  assert_file_not_matches "$f" 'MUST NOT|STOP and report|CONSTRAINT' "Findings: $f carries no capitals block"
done

# --- 4. The retired persona text stays out of the briefs ----------------------
# The 2026-12-14 audit listed what the personas carried that no skill should.
for needle in '10-100x' 'guilty until proven innocent' 'Pre-commitment' 'HIGH / MEDIUM / LOW'; do
  assert_not_contains "$(cat "$ADVERSARIAL")" "$needle" "Agents: adversarial-review.md has no '$needle'"
done
for needle in 'Do not stop while you still owe work' 'turnBudget'; do
  assert_not_contains "$(cat "$SLICE_BRIEF")" "$needle" "Agents: delegated-slice.md has no '$needle'"
done
for needle in '**backend**' '**frontend**' '**debug**' '**diagnose**' '[BLOCKED]' '[SURFACE]' '[AMBIGUITY]' '## Not finished'; do
  assert_file_contains "$SLICE_BRIEF" "$needle" "Agents: delegated-slice.md names $needle"
done
assert_prose_contains "$ADVERSARIAL" 'A finding you can neither prove nor refute from the code is UPHOLD' \
  "Agents: the tie-break keeps its UPHOLD default"

# --- 5. No skill, reference or managed block names a persona ------------------
# The names below were personas; `builder` and `planner` stay as Codex role and
# tier names, so only their persona forms are swept.
PERSONA_RE='`(code-reviewer|critic|security-reviewer|test-engineer|context-document-optimizer|frontend-design-validator)`|subagent_type: (code-reviewer|critic|planner|builder|software-design-expert-review)|`(builder|planner|software-design-expert-review)` (agent|persona)|agents/[a-z-]+\.md'
SWEEP_CTL="$(fixture_dir)"
printf 'Dispatch the `critic` agent.\n' > "$SWEEP_CTL/persona.md"
assert_sweep_empty "Agents: no skill or shared reference names a persona" "$SWEEP_CTL/persona.md" \
  -- grep -rlE "$PERSONA_RE" -- .agents/skills .agents/references
sed -n '/jplugin-agentic-development:begin/,/jplugin-agentic-development:end/p' AGENTS.md > "$SWEEP_CTL/managed-block.md"
assert_false "Agents: the AGENTS.md managed block names no persona" -- \
  grep -qE "$PERSONA_RE" "$SWEEP_CTL/managed-block.md"
assert_file_contains "$SWEEP_CTL/managed-block.md" "## Agents" "Agents: the managed-block extract is not empty (non-vacuity)"

# --- 6. One shortcut rule, one home (specs/review-load-and-failure-cases.md AC2) --
# The rule used to be restated per reviewer prompt, and each copy drifted on its
# own. It lives in finding-model.md § Deferrals; everyone else cites it. The
# single-home check is the guard: a brief that grows its own copy again turns
# the count to 2.
FM=.agents/references/finding-model.md
deferrals="$(section_body "$FM" '## Deferrals')"
assert_contains "$deferrals" 'the assumed load already crosses the limit it names' \
  "AC2: § Deferrals names the load exception"
assert_contains "$deferrals" 'never-on-the-chopping-block list' \
  "AC2: § Deferrals names the never-cut exception"
assert_contains "$deferrals" 'the shortcut itself is the finding' \
  "AC2: § Deferrals makes the shortcut itself the finding"
homes=""
for f in .agents/references/*.md "$REVIEWER" "$RED_FLAGS" "$SLICE_BRIEF"; do
  case "$(tr -s '[:space:]' ' ' < "$f")" in *'load already crosses'*) homes="$homes $f" ;; esac
done
assert_eq " $FM" "$homes" \
  "AC2: the 'load already crosses' clause lives in exactly one file"
for f in .agents/references/review-dispatch-contract.md .agents/skills/software-design-expert-review/SKILL.md \
         "$REVIEWER" "$RED_FLAGS" "$ADVERSARIAL"; do
  assert_prose_contains "$f" 'finding-model.md` § *Deferrals*' \
    "AC2: $f cites finding-model.md § Deferrals"
done
item5="$(grep '^| 5 |' .agents/references/review-dispatch-contract.md)"
assert_contains "$item5" '§ *Deferrals*' \
  "AC2: dispatch contract item 5 is where the citation sits"

# --- 7. Expected load (AC3) ---------------------------------------------------
# A scale finding means nothing without the load it was judged against, so the
# load is stated first and its source named. The six patterns are pinned one by
# one: a heading with an emptied list would otherwise stay green.
load="$(section_body "$FM" '## Expected load')"
assert_contains "$load" 'Load assumed: <who and how many run this> (source: <path | none found>)' \
  "AC3: § Expected load defines the Load assumed: line"
assert_contains "$load" '§ Edge Cases and § Decisions' \
  "AC3: § Expected load reads the spec first"
assert_contains "$load" '`[NON-FUNCTIONAL]`' \
  "AC3: § Expected load reads tasks/project-context.md next"
assert_contains "$load" 'the README and the deploy or routine config' \
  "AC3: § Expected load reads the README and deploy config last"
assert_contains "$load" 'one operator, one process (source: none found)' \
  "AC3: § Expected load states the no-source default"
for pattern in 'check-then-write races' 'the same work done by every process or session' \
               'state or lists that only grow' 'one query or call per item' \
               'O(n²) on input that can be large' 'per-process state that has to be shared'; do
  assert_contains "$load" "$pattern" "AC3: scale checklist names '$pattern'"
done
assert_contains "$load" 'valid only when the assumed load reaches it' \
  "AC3: a scale finding needs the load to reach it"
for f in "$REVIEWER" "$RED_FLAGS" "$ADVERSARIAL"; do
  assert_prose_contains "$f" '§ *Expected load*' \
    "AC3: $f references § Expected load"
  assert_file_contains "$f" 'failure:' \
    "AC3: $f output carries a failure: line"
done
dispatch="$(grep 'The instruction: "Review ONLY these changed files' .agents/skills/software-design-expert-review/SKILL.md)"
assert_contains "$dispatch" '`failure:` line' \
  "AC3: the software-design-expert-review dispatch instruction asks for failure:"

# --- 8. The reviewer's brief: a human layer, no filler (AC4) ----------------
# An opener, numbered findings with a failure case each, and closing lines; no
# Strengths section, no free-form recommendations and no question to the user.
CR="$REVIEWER"
for cite in 'finding-model.md` § *Deferrals*' 'finding-model.md` § *Expected load*'; do
  assert_prose_contains "$CR" "$cite" "AC4: the reviewer brief cites $cite"
done
for absent in '^## Strengths' '^## Recommendations' '[Ee]lite' '[Mm]aster craftsman' \
              '[Aa]sk for clarification' 'which (finding|one)s? (to|should I) fix'; do
  assert_file_not_matches "$CR" "$absent" "AC4: the reviewer brief has no '$absent'"
done
for line in 'review-nonce: <the value from your prompt>' 'What this change does:' 'Load assumed:' \
            '1. [SHOULD-FIX' '  failure: ' 'Not checked:' '(lens: tests)'; do
  assert_file_contains "$CR" "$line" "AC4: the reviewer brief template shows '$line'"
done
assert_prose_contains "$CR" 'no "consider…"' "AC4: the reviewer brief bans 'consider'"
assert_prose_contains "$CR" 'no style taste' "AC4: the reviewer brief bans style taste"
assert_file_contains .agents/skills/quality-gate/SKILL.md '<this skill>/references/reviewer.md' \
  "AC4: /quality-gate names the reviewer brief at its dispatch"

# --- 9. The test adequacy review has one home (AC13) --------------------------
for needle in 'An AC with no test' 'An edge case neither tested nor defined away' \
              'A test that reaches past the interface'; do
  assert_prose_contains .agents/skills/quality-gate/references/lens-tests.md "$needle" \
    "AC13: lens-tests.md names '$needle'"
done

# --- 10. APOSD red flags: R2 and R10 follow the book (AC16) -------------------
assert_file_matches "$RED_FLAGS" '^\| \*\*MEDIUM\*\*[^|]*\| `SHOULD-FIX` \|[^|]*R2 \(Pass-Through' "AC16: red-flags.md rates R2 pass-through SHOULD-FIX in the severity-mapping row"
assert_prose_contains "$RED_FLAGS" 'cannot be understood apart' "AC16: red-flags.md defines R10 as conjoined methods that cannot be understood apart"
assert_file_contains .agents/skills/quality-gate/references/lens-design.md 'software-design-expert-review/references/red-flags.md' \
  "AC16: the design lens points at the red-flag catalogue"

# --- floor: the doc guards count through the library only (AC 12) --------------
# pass and fail in lib.sh are the only writers of the counters, and finish fails a
# file that asserted nothing, so the hand-rolled counter bookkeeping and the
# assertion floor it fed are gone from all eight doc-guard files. lib.sh is the
# positive control: it is where the arithmetic legitimately lives.
DOC_GUARDS="tests/test-agents.sh tests/test-model-tiers.sh tests/test-skill-frontmatter.sh
            tests/test-skill-references.sh tests/test-skills-table.sh tests/test-instruction-budget.sh
            tests/test-grilling-adoption.sh tests/test-doc-conventions.sh"
# shellcheck disable=SC2086 -- the list is words by construction.
assert_sweep_empty "floor: no doc-guard test does its own counter arithmetic" tests/lib.sh \
  -- grep -nE '_(TESTS|FAILS)=\$\(\(' -- $DOC_GUARDS
# shellcheck disable=SC2086
assert_sweep_empty "floor: no doc-guard test makes its own scratch directory" tests/lib.sh \
  -- grep -nE 'mktemp [-]d' -- $DOC_GUARDS

finish
