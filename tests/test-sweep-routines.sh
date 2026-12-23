#!/bin/bash
# tests/test-sweep-routines.sh — the two producer routines and the /sweep skill.
#
# specs/sweep-routines.md AC1, AC3, AC5, AC6, AC7, AC8, AC9, AC10. Every routine
# in the contract was a CONSUMER: it selected an issue by kind label and ended at
# a PR that closed it. Nothing PRODUCED issues -- the closest thing, the retired
# unattended discover-and-fix skill, sank its findings into tasks/backlog.md
# (downstream PR #407: 15 findings, zero issues). `janitor` and `architect` are
# producers: read the backlog, run an engine, file verified findings through the
# registry, commit a session record, hand off to /wrap-up-session.
#
# These are static assertions over the skill tree. AC2 (the Python surface)
# lives in test-routine-branch.sh / test-routine-selectors.sh; AC4 (the handoff
# schema) lives in test-sweep-handoff.sh.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

TREES=".agents"
# The registry skill (the subcommands /sweep names are read from its CLI) and
# the skill under review; relative paths keep every message below stable.
under_test .agents/skills/task-registry >/dev/null
under_test .agents/skills/sweep >/dev/null
WRAP=".agents/skills/wrap-up-session"
CONTRACT="$WRAP/references/routines.md"
PROMPTS=".agents/skills/task-registry/routine-prompts"

# ============================================================================
# AC1 — the contract carries both producers
# ============================================================================
for routine in janitor architect; do
  assert_file_matches "$CONTRACT" "^\| \`$routine\` \|" \
    "AC1: routine \`$routine\` has a row in the routine table"
  assert_file_matches "$CONTRACT" "^### .$routine. — steps" \
    "AC1: $routine has a step section of its own"
done

assert_file_matches "$CONTRACT" '^### (The )?[Pp]roducer spine' \
  "AC1: the producer spine is stated once, in its own section"
producer_spine="$(awk '/^### (The )?[Pp]roducer spine/{f=1;next} f&&/^### /{exit} f' "$CONTRACT")"
assert_contains "$producer_spine" "task-registry doctor" \
  "AC1: producer step 1 is task-registry doctor"
assert_contains "$producer_spine" "routine_branch.py format" \
  "AC1: producer step 2 creates the branch through the shared formatter"
assert_contains "$producer_spine" "/sweep --routine" \
  "AC1: producer step 3 is /sweep --routine <name>"
assert_contains "$producer_spine" "/wrap-up-session" \
  "AC1: producer step 4 reaches /wrap-up-session"
sweep_gate="$(printf '%s\n' "$producer_spine" | grep -E '^\| 3 \|.*/sweep' || true)"
assert_contains "$sweep_gate" "non-skippable" \
  "AC1: the /sweep step is non-skippable"
wrap_gate="$(printf '%s\n' "$producer_spine" | grep -E '^\| 4 \|.*/wrap-up-session' || true)"
assert_contains "$wrap_gate" "non-skippable" \
  "AC1: the producer's /wrap-up-session step is non-skippable"
producer_rows="$(printf '%s\n' "$producer_spine" | grep -cE '^\| [0-9]+ \|' || true)"
assert_eq "4" "$producer_rows" "AC1: the producer spine has exactly four steps"

assert_prose_contains "$CONTRACT" "never edit product code" \
  "AC1: the contract states that producers never edit product code"
assert_prose_contains "$CONTRACT" "run stamp" \
  "AC1: the producer branch number is described as a run stamp, not an issue"

# ============================================================================
# AC3 — /sweep and its two lens files exist
# ============================================================================
for f in SKILL.md references/lens-janitor.md references/lens-architect.md; do
  assert_file_exists ".agents/skills/sweep/$f" \
    "AC3: sweep/$f exists"
done

SWEEP=".agents/skills/sweep/SKILL.md"
assert_file_contains "$SWEEP" "task-registry doctor" \
  "AC3: /sweep names task-registry doctor"
assert_file_contains "$SWEEP" "/task-registry" \
  "AC3: /sweep reads the backlog through /task-registry"
assert_file_not_matches "$SWEEP" "gh issue" \
  "AC3: /sweep never calls gh issue"
assert_file_contains "$SWEEP" "upsert --apply" \
  "AC3: /sweep files through task-registry upsert --apply"
for flag in --reproduction --proposed-fix --criterion --evidence --summary --derive-id --source --fold-title; do
  assert_file_contains "$SWEEP" "$flag" "AC3: /sweep passes $flag"
done
# Every subcommand the skill names must exist: `task-registry sync` once did not.
commands="$("$TEST_PYTHON" -c '
import re, pathlib
src = pathlib.Path(".agents/skills/task-registry/scripts/task-registry.py").read_text()
print(" ".join(re.findall(r"\"([a-z]+)\"", re.search(r"COMMANDS = \((.*?)\)", src, re.S).group(1))))
')"
for sub in $(grep -oE 'task-registry [a-z]+' "$SWEEP" | awk '{print $2}' | sort -u); do
  case " $commands " in
    *" $sub "*) pass "AC3: /sweep names a real subcommand: $sub" ;;
    *) assert_eq "one of: $commands" "$sub" "AC3: /sweep names a real subcommand: $sub" ;;
  esac
done
assert_file_contains "$SWEEP" "--kind bug" \
  "AC3: janitor findings file as --kind bug"
assert_file_contains "$SWEEP" "--kind task --label tech-debt" \
  "AC3: architect findings file as --kind task --label tech-debt"
assert_file_contains "$SWEEP" "--kind decision" \
  "AC3: a design choice files as --kind decision"
assert_prose_contains "$SWEEP" "MUST-FIX" "AC3: /sweep maps MUST-FIX"
assert_file_contains "$SWEEP" "--label now" "AC3: MUST-FIX maps to --label now"
assert_file_contains "$SWEEP" "--label next" "AC3: SHOULD-FIX maps to --label next"
assert_prose_contains "$SWEEP" "publication pending" \
  "AC3: /sweep states the destination table's pending-publication outcome"
assert_prose_contains "$SWEEP" "require_write_approval = false" \
  "AC3: /sweep names the first write switch"
assert_prose_contains "$SWEEP" "TASK_REGISTRY_TRUSTED_CONFIG=1" \
  "AC3: /sweep names the second write switch"
assert_prose_contains "$SWEEP" "never pauses" \
  "AC3: pending publication never pauses the run"
assert_prose_contains "$SWEEP" "STOP" \
  "AC3: a failed local write STOPs the run"
assert_file_contains "$SWEEP" "tasks/sweeps/" \
  "AC3: /sweep writes the session record under tasks/sweeps/"
for section in Scope "Coverage gaps" Filed Unverified Independence "Step ledger"; do
  assert_file_contains "$SWEEP" "$section" \
    "AC3: the session record has a $section section"
done
assert_file_contains "$SWEEP" "Refs #" "AC3: the PR body carries Refs # per filed issue"
assert_file_contains "$SWEEP" "chore(sweep):" "AC3: the PR title format is stated"
assert_prose_contains "$SWEEP" "single witness" \
  "AC3: the run states every finding has a single witness"
assert_prose_contains "$SWEEP" "No sub-agent" \
  "AC3: /sweep dispatches no sub-agent"
assert_file_contains "$SWEEP" "references/lens-janitor.md" \
  "AC3: /sweep points at the janitor lens"
assert_file_contains "$SWEEP" "references/lens-architect.md" \
  "AC3: /sweep points at the architect lens"
assert_file_contains ".agents/skills/sweep/references/lens-janitor.md" \
  "/maintain-verification-skill" "AC3: the janitor lens names its engine"
assert_file_contains ".agents/skills/sweep/references/lens-architect.md" \
  "--scope tree" "AC3: the architect lens names its engine scope"

# ============================================================================
# AC5 — /debug consumer intake
# ============================================================================
for tree in $TREES; do
  f="$tree/skills/debug/SKILL.md"
  assert_file_contains "$f" "task-registry show" \
    "AC5: $tree/debug reads an issue reference through task-registry show"
  assert_prose_contains "$f" "candidate one" \
    "AC5: $tree/debug enters the proposed fix as candidate one"
  assert_file_not_matches "$f" "escalat" \
    "AC5: $tree/debug names no escalation (specs/routine-agnostic.md AC10)"
  stop="$(section_body "$f" '### Unattended stop')"
  for token in "open no PR" 'do not run `/wrap-up-session`' "write nothing to the tracker" \
               "exit non-zero" "the one question a person must answer"; do
    assert_contains "$stop" "$token" "AC10: $tree/debug's unattended stop says '$token'"
  done
  assert_prose_contains "$f" "non-zero" \
    "AC5: $tree/debug exits non-zero when blocked"
  assert_file_contains "$f" "## Fix: #N" \
    "AC8: $tree/debug writes the Fix block from the issue's criteria"
  assert_file_contains "$f" '- [ ] <criterion' \
    "AC8: $tree/debug writes plain criterion rows"
  assert_file_not_matches "$f" '\[ \] TDD:' \
    "AC8: $tree/debug writes no TDD: row"
done
# The step rows live in the lane file (specs/lane-catalogue.md); `<ref>` is `#N`
# on a scheduled run and the goal text when /go picked the lane.
assert_file_contains ".agents/skills/task-registry/lanes/fix.md" '`/debug <ref>`' \
  "AC5: the fix lane's first step reads /debug <ref>"
fix_section="$(awk 'index($0, "### `fix` — steps") == 1 {found=1; next} found && /^### / {exit} found {print}' "$CONTRACT")"
assert_contains "$fix_section" '`#N`' \
  "AC5: the contract states that <ref> is #N on a scheduled run"

# ============================================================================
# AC6 — engine amendments
# ============================================================================
for tree in $TREES; do
  mvs="$tree/skills/maintain-verification-skill/SKILL.md"
  assert_prose_contains "$mvs" "inline" \
    "AC6: $tree/maintain-verification-skill runs the source wave inline when dispatch is unavailable"
  assert_prose_contains "$mvs" "lost corroboration" \
    "AC6: $tree/maintain-verification-skill states the lost corroboration"
  assert_file_contains "$mvs" "/sweep" \
    "AC6: $tree/maintain-verification-skill defers shipping to /sweep"
  sder="$tree/skills/software-design-expert-review/SKILL.md"
  assert_file_contains "$sder" "--scope tree" \
    "AC6: $tree/software-design-expert-review documents --scope tree"
  assert_prose_contains "$sder" "inline — <reason>" \
    "AC6: $tree/software-design-expert-review reports the inline fallback with its reason"
done

# ============================================================================
# AC7 — wrap-up's linkage table has the producer row
# ============================================================================
for tree in $TREES; do
  # The linkage table lives in the contract's wrap-up section.
  w="$tree/skills/wrap-up-session/references/routines.md"
  assert_file_matches "$w" '^\| `routine/(janitor|architect|\(janitor\|architect\))/' \
    "AC7: $tree/wrap-up-session linkage table has a producer row"
  assert_file_contains "$w" "chore(sweep):" \
    "AC7: $tree/wrap-up-session states the producer PR title format"
  assert_prose_contains "$w" "run stamp" \
    "AC7: $tree/wrap-up-session says the producer branch number is a run stamp"
done

# ============================================================================
# AC8 — seven routine prompts, each short and project-agnostic
# ============================================================================
declare -A PROMPT_SKILL=([janitor]="/sweep" [architect]="/sweep" [simplify]="/make-it-simpler")
for name in janitor architect simplify; do
  # fix, improve and plan have no prompt: an issue trigger runs /go #N (specs/routine-agnostic.md).
  p="$PROMPTS/$name.md"
  assert_file_exists "$p" \
    "AC8: routine prompt $name.md exists"
  lines="$(wc -l < "$p" 2>/dev/null || echo 999)"
  assert_true "AC8: $name.md is under 25 lines" -- test "$lines" -lt 25
  assert_file_contains "$p" "${PROMPT_SKILL[$name]}" \
    "AC8: $name.md names the skill it invokes"
  assert_file_contains "$p" "$name" "AC8: $name.md names its routine"
  assert_prose_contains "$p" "sub-agent" \
    "AC8: $name.md says sub-agent dispatch is not required"
  assert_file_not_matches "$p" 'jplugin|agentic-development|github\.com/' \
    "AC8: $name.md carries no repository name"
done
readme="$PROMPTS/README.md"
assert_prose_contains "$readme" "Planner" "AC8: the README states the producer tier"
assert_prose_contains "$readme" "weekly" "AC8: the README suggests a producer cadence"
assert_prose_contains "$readme" "require_write_approval = false" \
  "AC8: the README checklist names the first write switch"
assert_prose_contains "$readme" "TASK_REGISTRY_TRUSTED_CONFIG=1" \
  "AC8: the README checklist names the second write switch"
assert_file_contains "$readme" 'authenticated `gh`' "AC8: the README checklist requires an authenticated gh"
assert_file_contains "$readme" "allow_label_creation" \
  "AC8: the README checklist covers pre-existing labels"
assert_file_contains "$readme" "verify-<app>" \
  "AC8: the README checklist covers janitor's app launch prerequisite"
assert_file_matches "$readme" '^\| `simplify` \| consumer \| `simplify.md` \| `/make-it-simpler --weekly` \|' \
  "AC8: the README table routes simplify to its prompt and skill"

for name in fix improve plan; do
  assert_file_absent "$PROMPTS/$name.md" "routine-agnostic AC1: no $name routine prompt -- nothing selects issues"
done

# specs/routine-agnostic.md AC8: weekly simplify reads its issue the way
# docs/task-tracking.md § Reading work says and finds last week's PR by title.
mis=.agents/skills/make-it-simpler/SKILL.md
assert_file_not_matches "$mis" 'task-registry select' "routine-agnostic AC8: /make-it-simpler names no task-registry select"
assert_file_not_matches "$mis" 'routine_branch\.py' "routine-agnostic AC8: /make-it-simpler names no routine_branch.py"
assert_prose_contains "$mis" "§ *Reading work* says, for the project's own repository, with \`labels=simplify&sort=created&direction=asc\`" \
  "routine-agnostic AC8: the simplify issue is read per § Reading work, oldest first"
assert_prose_contains "$mis" "Under the local provider there is no issue candidate" \
  "routine-agnostic AC8: the local provider has no issue candidate"
assert_prose_contains "$mis" "Work on the branch the run started on" \
  "routine-agnostic AC8: the run works on the branch it started on"
assert_prose_contains "$mis" "whose title starts with \`refactor(simplify): week of\`" \
  "routine-agnostic AC8: the earlier PR is found by its title prefix"
assert_prose_contains "$mis" "does not already name in a \`Closes #N\` line" \
  "routine-agnostic AC8: an issue the earlier PR already closes is skipped"
assert_prose_contains "$mis" "carry its \`Closes #N\` lines into this PR's body, and once this PR is open close it" \
  "routine-agnostic AC8: the earlier PR's commits and Closes lines carry forward and it is closed"
assert_prose_contains "$mis" "A scheduled task's prompt is \`/make-it-simpler --weekly\`, and it should say that nobody is watching" \
  "routine-agnostic AC6: the scheduled prompt is the skill call, saying nobody is watching"

# specs/weekly-simplify.md AC1, AC3: the weekly routine carries no ranking
# script or reference pages, and the tidy routine left no prompt or lane.
assert_eq "SKILL.md" "$(git ls-files .agents/skills/make-it-simpler | sed 's|.*/||')" \
  "weekly-simplify AC1: /make-it-simpler is its SKILL.md alone"
assert_file_absent "$PROMPTS/tidy.md" "weekly-simplify AC3: no tidy routine prompt"
assert_file_absent .agents/skills/task-registry/lanes/tidy.md "weekly-simplify AC3: no tidy lane"
assert_file_not_matches "$readme" '^\| `tidy` \|' "weekly-simplify AC3: the routine table has no tidy row"

# ============================================================================
# AC9 — the retired skill is gone from everything outside tasks/ and specs/
# ============================================================================
# The needle is BUILT at runtime rather than written literally so this file does
# not match its own sweep -- see
# tasks/solutions/patterns/construct-retired-paths-at-runtime-to-keep-literal-sweeps-strict.md
retired="auto""-improve"
# The positive control is a file holding the needle: the sweep's pattern must
# find it before an empty sweep of the repository counts for anything.
retired_control="$(fixture_dir)/control.txt"
printf 'mentions %s\n' "$retired" > "$retired_control"
assert_sweep_empty "AC9: no file outside tasks/ and specs/ mentions the retired skill" \
  "$retired_control" -- grep -rlF \
  --exclude-dir=.git --exclude-dir=tasks --exclude-dir=specs \
  --exclude-dir=node_modules --exclude-dir=worktrees --exclude-dir=graphify-out \
  -e "$retired" -- .
for tree in $TREES; do
  assert_file_absent "$tree/skills/$retired" \
    "AC9: $tree/skills/$retired is deleted"
done
assert_file_absent "tests/test-$retired-rewire.sh" \
  "AC9: the retired skill's rewire test is deleted"

survey="$(awk '/repo-survey dispatch has no session/{f=1} f{print} f&&/^$/{exit}' .agents/references/review-dispatch-contract.md)"
assert_contains "$survey" "/sweep" \
  "AC9: the review dispatch contract's repo-survey exception names /sweep"
assert_file_matches README.md '^\| `/sweep' \
  "AC9: the README skills table lists /sweep"
assert_file_matches README.md '^\| `/sweep' \
  "AC9: README.md's skills table lists /sweep"

# ============================================================================
# AC10 — configuration.md has the unattended-runs checklist
# ============================================================================
CONF=".agents/skills/task-registry/references/configuration.md"
assert_file_matches "$CONF" '^## Unattended runs' \
  "AC10: configuration.md has an Unattended runs section"
unattended="$(awk '/^## Unattended runs/{f=1;next} f&&/^## /{exit} f' "$CONF")"
assert_contains "$unattended" "require_write_approval = false" \
  "AC10: the section names the first write switch"
assert_contains "$unattended" "TASK_REGISTRY_TRUSTED_CONFIG=1" \
  "AC10: the section names the second write switch"
assert_contains "$unattended" 'authenticated `gh`' "AC10: the section names gh"
assert_contains "$unattended" "allow_label_creation" \
  "AC10: the section names allow_label_creation"

finish
