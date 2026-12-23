#!/bin/bash
# tests/test-go-lanes.sh — /go consults the lane catalogue and carries no lanes
# of its own.
#
# /go (specs/go-front-door.md, superseded in part by specs/lane-catalogue.md) is
# a prose router: it reads a goal, picks a lane from the catalogue the registry
# ships, prints a [ROUTE] line, and runs the skills the lane's steps name. The
# lanes themselves are pinned by tests/test-lane-catalogue.sh; this test pins the
# skill's side of the contract — that it reaches the catalogue through the two
# registry commands, restates no lane table, and that no routine host invokes it.
# A green run means the skill is written down and consistent, not that an agent
# obeyed it; the behavioural half is the recorded live run in tasks/e2e-log.md.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

TREES=".agents"
# The registry skill — its lane catalogue and the CLI that serves it — is the
# artefact; relative paths keep every message below stable.
under_test .agents/skills/task-registry >/dev/null
under_test .agents/skills/go >/dev/null
LANES_DIR=".agents/skills/task-registry/lanes"

# Every `/skill` token in a file, first appearance first, one per line. A slash
# preceded by a path character (`tasks/todo.md`, `.agents/skills/go`) is a path
# segment, not a skill, and is excluded by the leading class.
skill_tokens() {
  tr -d '\r' < "$1" \
    | grep -oE '(^|[[:space:]`(,;])/[a-z][a-z0-9-]*' \
    | sed 's/^[^/]*//' \
    | awk '!seen[$0]++'
}

# --- AC1: the skill and its contract ------------------------------------------
for tree in $TREES; do
  f="$tree/skills/go/SKILL.md"
  assert_file_exists "$f" \
    "GoLanes: $f exists"
  assert_file_contains "$f" '[ROUTE] lane=<lane> | chain=<skill, skill, ...> | reason: <one sentence>' \
    "GoLanes: $f states the [ROUTE] emission format"
  assert_prose_contains "$f" '`fix` outranks `perf`, `perf` outranks `simplify`, `simplify` outranks `refactor`' \
    "GoLanes: $f states the precedence rule"
  assert_prose_contains "$f" '`investigate` is decided first' \
    "GoLanes: $f decides investigate before the change lanes"
  assert_file_contains "$f" "## The Iron Law" \
    "GoLanes: $f carries one iron law"
  assert_prose_contains "$f" "Nothing happens before the [ROUTE] line" \
    "GoLanes: $f iron law forbids action before the route"
  assert_prose_contains "$f" "/go itself never asks the human a question" \
    "GoLanes: $f iron law forbids /go asking its own question"
  # The record shape: plain numbered lines, never the checkbox rows /build runs.
  assert_file_contains "$f" "## Lane: " \
    "GoLanes: $f names the lane block heading"
  assert_prose_contains "$f" "Never checkbox rows" \
    "GoLanes: $f forbids checkbox rows in the lane block"
  # An issue reference is read with `show` and routed on its labels, then its
  # text (specs/routine-agnostic.md AC9); the catalogue serves everything else.
  assert_file_contains "$f" "task-registry.py show '#N'" \
    "GoLanes: $f reads an issue reference with task-registry show (AC9)"
  assert_prose_contains "$f" "its \`labels:\` against each lane's \`cues:\` **first**, then its title and body" \
    "GoLanes: $f matches an issue's labels before its title and body (AC9)"
  assert_prose_contains "$f" "a \`bug\`-labelled issue titled \"Add a retry\" is \`fix\`" \
    "GoLanes: $f states the label-beats-text example (AC9)"
  assert_prose_contains "$f" "Name the matching labels in \`reason:\`" \
    "GoLanes: $f names the labels in reason: (AC9)"
  assert_prose_contains "$f" "Unattended: stop non-zero" \
    "GoLanes: $f stops an unattended run on a closed or unknown issue (AC9)"
  assert_file_not_matches "$f" 'task-registry workflow' \
    "GoLanes: $f names no task-registry workflow (AC9)"
  assert_file_not_matches "$f" 'task-registry\.py workflow' \
    "GoLanes: $f runs no task-registry workflow (AC9)"
  assert_file_not_matches "$f" '\[routines\.skills\]' \
    "GoLanes: $f names no [routines.skills] (AC9)"
  assert_prose_contains "$f" "uses \`/go #N\` as the prompt and
says in it that nobody is watching" \
    "GoLanes: $f says an issue trigger's prompt is /go #N saying nobody is watching (AC6)"
  assert_file_contains "$f" "task-registry.py lanes" \
    "GoLanes: $f reads the lane catalogue through the registry"
  assert_file_contains "$f" "task-registry.py lanes <lane>" \
    "GoLanes: $f fetches the chosen lane's playbook by name"
  assert_prose_contains "$f" "never routed around" \
    "GoLanes: $f refuses a misconfigured tracker"
  assert_prose_contains "$f" 'under `.agents/skills/`' \
    "GoLanes: $f resolves chains against the canonical skill root"
  assert_prose_contains "$f" "<ref>" \
    "GoLanes: $f substitutes <ref> when recording a lane's steps"
  # No lane of its own. A table row here would be a second statement of a lane
  # the catalogue already defines — the drift specs/lane-catalogue.md removed.
  assert_file_not_matches "$f" '^\| `[a-z]+` \|' \
    "GoLanes: $f carries no lane table"
  assert_file_not_matches "$f" 'lanes/[a-z]+\.md' \
    "GoLanes: $f names no playbook file of its own"
  assert_file_not_matches "$f" 'TODO\(shortcut\)' \
    "GoLanes: $f carries no TODO(shortcut) — the catalogue was the upgrade path"
  assert_file_absent "$tree/skills/go/lanes" \
    "GoLanes: $tree/skills/go/lanes/ no longer exists"
done

# --- AC1: every /skill the skill names is on disk ------------------------------
for tree in $TREES; do
  f="$tree/skills/go/SKILL.md"
  [ -f "$f" ] || continue
  tokens="$(skill_tokens "$f")"
  assert_true "GoLanes: $f names at least one skill (extractor is not a no-op)" -- \
    test -n "$tokens"
  while IFS= read -r tok; do
    [ -n "$tok" ] || continue
    assert_file_exists ".agents/skills/${tok#/}/SKILL.md" \
      "GoLanes: $f names $tok and .agents/skills/${tok#/}/SKILL.md exists"
  done <<EOF
$tokens
EOF
done

# --- AC3 (lane-plan-handover): /go crosses the plan handover by citation -------
for tree in $TREES; do
  f="$tree/skills/go/SKILL.md"
  [ -f "$f" ] || continue
  assert_prose_contains "$f" "Crossing the plan handover" \
    "GoLanes: $f cites the routines.md section that owns the handover rule"
  assert_prose_contains "$f" "handed over: build prompt" \
    "GoLanes: $f names the handed-over append as its second block edit"
  assert_prose_contains "$f" "the reply precedes the build prompt" \
    "GoLanes: $f puts its reply before the build prompt"
  assert_file_not_matches "$f" "Confirm with 'y'" \
    "GoLanes: $f no longer names \"Confirm with 'y'\" as /plan's gate"
done

# --- AC4 (lane-plan-handover): the ownerless lanes cite the handover section ----
for lane in improve refactor babysit; do
  f="$LANES_DIR/$lane.md"
  assert_file_exists "$f" "GoLanes: $f exists"
  [ -f "$f" ] || continue
  assert_prose_contains "$f" "Crossing the plan handover" \
    "GoLanes: $f cites the routines.md section that owns the handover rule"
  assert_file_not_matches "$f" "where the human is asked before code changes" \
    "GoLanes: $f no longer says where the human is asked before code changes"
done

# --- AC7: /build runs a plan, so /plan comes first ----------------------------
# /build reads a plan file in tasks/plans/ and only /plan writes one, so every
# lane that names /build names /plan before it. The rule runs over every lane
# file, not a list, so a new lane is checked without an edit here.
# /debug is no gate before /build: it fixes a defect end to end and leaves no
# plan for /build to read (specs/debug-owns-bug-fixes.md).
# fix has no /build step: /debug owns the fix end to end, so its gate precedes /quality-gate.
assert_precedes "$(flatten "$LANES_DIR/fix.md")" '/debug' '/quality-gate' \
  "GoLanes: $LANES_DIR/fix.md names /debug before /quality-gate"
lanes_with_build=0
for f in "$LANES_DIR"/*.md; do
  flat="$(flatten "$f")"
  [ -n "$(first_pos "$flat" '/build')" ] || continue
  lanes_with_build=$((lanes_with_build + 1))
  assert_precedes "$flat" '/plan' '/build' "GoLanes: $f names /plan before /build"
done
# A glob that matched nothing would pass the loop vacuously.
assert_true "GoLanes: the /plan-before-/build rule checked at least one lane" -- \
  test "$lanes_with_build" -gt 0
assert_file_not_matches "$LANES_DIR/investigate.md" '/wrap-up-session' \
  "GoLanes: investigate never names /wrap-up-session"

# A lane names a skill; it does not describe it, and no chain runs /build after
# /debug (specs/debug-owns-bug-fixes.md AC6, AC7). Copied descriptions are how
# the old fix and perf chains outlived the lane change that retired them. The
# spec, its review record and its plan page quote the old wording on purpose.
# Each pattern is checked against the spec first, so an empty sweep is evidence.
lane_wording_sweep() {  # <label> <pattern> <path>...
  local label="$1" pattern="$2"; shift 2
  assert_true "GoLanes: positive control for '$label' matches the spec" -- \
    grep -qF -- "$pattern" specs/debug-owns-bug-fixes.md
  assert_eq "" "$(grep -rnF --exclude='debug-owns-bug-fixes*' -- "$pattern" "$@")" "GoLanes: $label"
}
for root in .agents specs; do
  assert_file_exists "$root" "GoLanes: lane-wording sweep root $root exists"
done
lane_wording_sweep "no skill or spec runs /build after /debug (->)" '/debug -> /build' .agents specs
lane_wording_sweep "no skill or spec runs /build after /debug (→)" '/debug → /build' .agents specs
lane_wording_sweep "no skill or spec describes /quality-gate as structural, anti-pattern passes" 'structural, anti-pattern' .agents specs
lane_wording_sweep "the lane tables carry no /debug, /build chain" '/debug`, `/build' specs/lane-catalogue.md specs/go-front-door.md
assert_file_not_matches specs/workflow-routing.md '^fix *= */debug, */build' \
  "GoLanes: the [routines.skills] example has no fix = /debug, /build line"

# --- AC9: an issue's labels are lane cues ------------------------------------
# The old selector labels moved into the lanes' cues (D12), so a `bug` label
# picks `fix` even when the title ("Add a retry") reads like `improve`.
REG=".agents/skills/task-registry/scripts/task-registry.py"
for pair in fix:bug fix:tech-debt improve:enhancement improve:documentation plan:design-decision; do
  lane="${pair%%:*}" label="${pair#*:}"
  assert_true "GoLanes: the $lane lane's cues carry the $label label (AC9)" -- \
    bash -c "\"$TEST_PYTHON\" '$REG' lanes '$lane' | grep -E '^  cues:' | grep -qw -- '$label'"
done
assert_true "GoLanes: the improve lane's cues carry 'add', so the label is what routes 'Add a retry' to fix (AC9)" -- \
  bash -c "\"$TEST_PYTHON\" '$REG' lanes improve | grep -E '^  cues:' | grep -qw add"

# --- AC3: no routine host invokes /go ------------------------------------------
# The routine contract chooses the lane from the label; there is no prompt to
# match. The session-start hook lists no skills since the plugin took over
# (#156), so the hook root is swept like every other host: zero mentions.
GO_INVOCATION='(^|[^A-Za-z0-9_/.-])/go([^A-Za-z0-9_/-]|$)'
HOST_ROOTS=".agents/skills/sweep .claude/skills/tidy .agents/skills/yolo .agents/skills/auto-push
  .agents/skills/wrap-up-session/references .agents/skills/task-registry/lanes
  .agents/skills/task-registry/routine-prompts
  .agents/hooks"
# A negative sweep passes on nothing if a root moved or the regex is dead, so
# every root is asserted present and the skill's own file is the positive
# control: the same regex must hit it before the sweep's empty result counts.
# assert_sweep_empty enforces both; the per-root and control checks stay as
# named assertions so a failure says which half broke.
for root in $HOST_ROOTS; do
  assert_file_exists "$root" "GoLanes: host sweep root $root exists"
done
assert_true "GoLanes: host sweep regex matches /go in the skill's own file (positive control)" -- \
  grep -qE "$GO_INVOCATION" .agents/skills/go/SKILL.md
# shellcheck disable=SC2086 — HOST_ROOTS is a word list on purpose.
assert_sweep_empty "GoLanes: no routine host, lane file, or hook invokes /go" \
  .agents/skills/go/SKILL.md -- grep -rnE "$GO_INVOCATION" -- $HOST_ROOTS

# --- perf modes (specs/perf-audit-and-debug.md AC1) -----------------------------
for tree in $TREES; do
  f="$tree/skills/go/SKILL.md"
  assert_prose_contains "$f" 'A goal that asks how fast something is, or asks for a performance audit, is `perf`, not `investigate`' \
    "GoLanes: $f routes how-fast and audit goals to perf"
  assert_prose_contains "$f" "the \`perf\` lane's step 1 picks Audit or Debug mode" \
    "GoLanes: $f leaves the mode to the lane's step 1"
done


# --- the lane block lives in a per-branch file (tracker-owned-index AC8, D5) ---
f="$(under_test .agents/skills/go/SKILL.md)"
assert_file_contains "$f" 'tasks/lanes/<branch-slug>.md' "GoLanes: /go records its lane block in tasks/lanes/<branch-slug>.md"
assert_file_not_matches "$f" 'tasks/todo\.md' "GoLanes: /go writes nothing into tasks/todo.md"
wrap="$(under_test .agents/skills/wrap-up-session/SKILL.md)"
assert_file_contains "$wrap" '--lane-from tasks/lanes/<branch-slug>.md' \
  "GoLanes: /wrap-up-session reads the lane back from the branch's lane file"
LR="$(fixture_repo)"
git -C "$LR" checkout -q -b Feat/Lane_X
: > "$LR/README" && git -C "$LR" add README && git -C "$LR" commit -qm base
LBASE="$(git -C "$LR" rev-parse HEAD)"
mkdir -p "$LR/tasks/lanes"
printf '## Lane: fix — a goal\n<!-- go lane=fix chain=debug,quality-gate,wrap-up-session date=2026-12-22 -->\n1. step\n' \
  > "$LR/tasks/lanes/feat-lane-x.md"
LEDGER="$(under_test .agents/skills/build/scripts)/run_ledger.py"
run sh -c 'cd "$1" && shift && exec "$@"' sh "$LR" "$TEST_PYTHON" "$LEDGER" record --ledger runs \
  --branch Feat/Lane_X --base "$LBASE" --lane-from tasks/lanes/feat-lane-x.md
assert_exit 0 "GoLanes: run_ledger records from the branch's lane file"
assert_eq "fix" "$("$TEST_PYTHON" -c 'import glob,json,sys; print(json.load(open(glob.glob(sys.argv[1]+"/runs/*.json")[0])).get("lane"))' "$LR")" \
  "GoLanes: --lane-from on tasks/lanes/<branch-slug>.md stores the lane"

finish
