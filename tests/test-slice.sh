#!/bin/bash
# tests/test-slice.sh — `/slice`'s script half: validate, ready, check, and the
# shared glob matcher it imports from `registry/globs.py`.
#
# `/slice` writes a spec's § Build Order and a `## Plan:` block that a human
# never re-derives by hand — so the three questions this script answers
# (does the plan even parse? which slices can go now? did a closed slice stay
# inside its declared surface?) are pinned here against small fixtures rather
# than against the real, 7-slice `specs/plan-slices-and-handover.md`, whose
# Build Order this suite models its fixtures on.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

PY="$TEST_PYTHON"   # resolved once in tests/lib.sh
SLICE="$(under_test .agents/skills/slice/scripts)/slice.py"
GLOBS_ROOT="$(under_test .agents/skills/task-registry/scripts)"
RENDER_SCRIPTS="$(under_test .agents/skills/visual-plan/scripts)"
SR_SCRIPTS="$(under_test .agents/skills/spec-review/scripts)"
# Relative to $REPO (the cwd below): `ready`'s plan-block match compares the
# `--spec` argument against the fixture's own `> Spec:` line, which is written
# relative -- exactly as a real `## Plan:` block always is.
FIXTURES="tests/fixtures/slice"


printf '\n--- validate: a clean Build Order passes all three checks ---\n'

OUT="$("$PY" "$SLICE" validate --spec "$FIXTURES/validate-clean/spec.md" 2>&1)"
CODE=$?
assert_eq "0" "$CODE" "validate: clean fixture exits 0"
assert_eq "" "$OUT" "validate: clean fixture prints nothing"

printf '\n--- validate and ready: a Build Order with or without a Test first column ---\n'
# specs/slice-close-checks.md AC3. The column is advice to the builder: slice.py
# finds its columns by name and gains no rule for this one (decision 9), so a
# Build Order written before the column existed parses exactly as before.

OUT="$("$PY" "$SLICE" validate --spec "$FIXTURES/test-first/spec.md" 2>&1)"
CODE=$?
assert_eq "0" "$CODE" "test first: validate exits 0 on a Build Order with the column"
assert_eq "" "$OUT" "test first: validate prints nothing for the column"
OUT="$("$PY" "$SLICE" ready --plan "$FIXTURES/test-first/plan.md" --spec "$FIXTURES/test-first/spec.md" 2>&1)"
CODE=$?
assert_eq "0" "$CODE" "test first: ready exits 0 on a Build Order with the column"
assert_contains "$OUT" "ready: 1 one" "test first: ready names slice 1 with the column present"
assert_contains "$OUT" "surface: src/one/**" "test first: the Surface cell is still read by name"
assert_not_contains "$OUT" "ready: 2 two" "test first: the Blocked by cell is still read by name"
# /slice writes the column: its § Build Order template has it, with the rule.
TEMPLATE_DOC=".agents/skills/slice/SKILL.md"
assert_file_contains "$TEMPLATE_DOC" "| # | Slice | Delivers | Surface | Blocked by | ACs | Test first | Verify | Size |" \
  "test first: /slice's Build Order template carries the Test first column"
assert_prose_contains "$TEMPLATE_DOC" "\`Test first\` lists the slice's acceptance criteria whose test is written and seen to fail before the code, or \`—\`." \
  "test first: /slice says what the cell lists"
assert_prose_contains "$TEMPLATE_DOC" "Mark a criterion only where a failing test first buys something: a bug's expected behaviour, logic with many edge cases, or a contract another slice builds against." \
  "test first: /slice gives the rule for marking a criterion"
"$PY" "$SLICE" validate --spec "$FIXTURES/validate-clean/spec.md" >/dev/null 2>&1
assert_eq "0" "$?" "test first: validate exits 0 on a Build Order without the column"
"$PY" "$SLICE" ready --plan "$FIXTURES/ready/todo-open.md" --spec "$FIXTURES/ready/spec.md" >/dev/null 2>&1
assert_eq "0" "$?" "test first: ready exits 0 on a Build Order without the column"

printf '\n--- validate: a fenced example above the real Build Order is skipped ---\n'

# The real spec shows the § Build Order grammar inside a ```markdown fence
# before the section itself. Reading the first heading found parses the decoy
# table and refuses a clean plan (found on the first live run).
OUT="$("$PY" "$SLICE" validate --spec "$FIXTURES/validate-fenced/spec.md" 2>&1)"
CODE=$?
assert_eq "0" "$CODE" "validate: a fenced decoy Build Order is not the section"
assert_eq "" "$OUT" "validate: the fenced decoy's outside path is never reported"

printf '\n--- validate: an intersecting pair with no blocker ---\n'

OUT="$("$PY" "$SLICE" validate --spec "$FIXTURES/validate-intersect/spec.md" 2>&1)"
CODE=$?
assert_eq "1" "$CODE" "validate: intersecting pair with no blocker exits 1"
assert_contains "$OUT" "intersecting surfaces" "validate: names the intersection, not just a generic failure"
assert_contains "$OUT" "1 and 2" "validate: names both slices of the intersecting pair"

printf '\n--- validate: a cycle in Blocked by ---\n'

OUT="$("$PY" "$SLICE" validate --spec "$FIXTURES/validate-cycle/spec.md" 2>&1)"
CODE=$?
assert_eq "1" "$CODE" "validate: a cycle exits 1"
assert_contains "$OUT" "cycle:" "validate: names the cycle, not just a generic failure"
assert_contains "$OUT" "2 -> 3 -> 2" "validate: the cycle path names both slices in the loop"

printf '\n--- validate: a Blocked by number that names no slice ---\n'

# Refused once, at parse time, so a typo (`9` for `1`) is an error the author
# sees -- not a slice that validates clean and is never ready.
OUT="$("$PY" "$SLICE" validate --spec "$FIXTURES/validate-unknown-blocker/spec.md" 2>&1)"
CODE=$?
assert_eq "2" "$CODE" "validate: an unknown Blocked by number is a malformed table, exit 2"
assert_contains "$OUT" "slice 2 (two) is blocked by 9, which names no slice" "validate: names the slice and the unknown number"

printf '\n--- validate: a surface with an unsupported glob token ---\n'

# Surfaces go through the same validator as implementation_paths; without it
# `[a,b]` reaches `check` as a literal that matches nothing and `ready` as a
# pattern that intersects nothing.
OUT="$("$PY" "$SLICE" validate --spec "$FIXTURES/validate-bad-surface-glob/spec.md" 2>&1)"
CODE=$?
assert_eq "2" "$CODE" "validate: an unsupported glob token in a surface is refused, exit 2"
assert_contains "$OUT" "unsupported glob syntax" "validate: the surface refusal names the unsupported syntax"

printf '\n--- validate: a Build Order row with fewer cells than the header ---\n'

OUT="$("$PY" "$SLICE" validate --spec "$FIXTURES/validate-ragged-row/spec.md" 2>&1)"
CODE=$?
assert_eq "2" "$CODE" "validate: a ragged row is a malformed table, exit 2 -- not a traceback"
assert_contains "$OUT" "Build Order row has 2 cells, header has 8" "validate: the refusal counts the cells"

printf '\n--- validate: a spec with no Build Order section ---\n'

OUT="$("$PY" "$SLICE" validate --spec "$FIXTURES/validate-no-build-order/spec.md" 2>&1)"
CODE=$?
assert_eq "2" "$CODE" "validate: a missing Build Order is unreadable input, exit 2"
assert_contains "$OUT" "no '## Build Order' section found" "validate: names the missing section"

printf '\n--- validate: a surface outside implementation_paths ---\n'

OUT="$("$PY" "$SLICE" validate --spec "$FIXTURES/validate-outside-paths/spec.md" 2>&1)"
CODE=$?
assert_eq "1" "$CODE" "validate: a surface outside implementation_paths exits 1"
assert_contains "$OUT" "src/other/thing.py" "validate: names the offending path"
assert_contains "$OUT" "outside implementation_paths" "validate: says why the path was refused"

printf '\n--- validate and ready: a TDD row whose test file is outside its slice surface ---\n'

# Found live on specs/design-stack-hyperframes.md: slice 4's row targeted
# tests/test-design-stack-video.sh while its Surface named only skill text, so
# the build noticed only when slice 4 became ready and widened the surface by
# hand. Only an open row whose token before ` § ` is a `tests/...` path is
# checked: slice 2's open row matches its surface, its `t3 -> impl3` row
# carries no path, its `[x]` row's test is already written, and the session
# summary after the last heading is not slice 2's span (the live todo.md
# attributed every later `## Fix:` row to the last slice before the `##` stop).
TDD_FIX="$FIXTURES/validate-tdd-outside-surface"
OUT="$("$PY" "$SLICE" validate --spec "$TDD_FIX/spec.md" --index "$TDD_FIX/todo.md" 2>&1)"
CODE=$?
assert_eq "1" "$CODE" "validate: a TDD row naming a test file outside its slice's surface exits 1"
assert_contains "$OUT" "slice 1 (one): TDD row names tests/test-one.sh, which no surface pattern matches" "validate: names the slice and the test path"
assert_not_contains "$OUT" "slice 2" "validate: a matched tests/ path and a row with no tests/ path both pass"
assert_not_contains "$OUT" "tests/test-done.sh" "validate: a done [x] row outside the surface is history, not a refusal"
assert_not_contains "$OUT" "tests/test-later.sh" "validate: a row after the next ## heading is not the last slice's"

OUT="$("$PY" "$SLICE" validate --spec "$TDD_FIX/spec.md" --index "$TDD_FIX/no-such-todo.md" 2>&1)"
CODE=$?
assert_eq "0" "$CODE" "validate: with no plan block written yet (Propose step 1) the TDD check is skipped"
assert_eq "" "$OUT" "validate: a missing index is not reported"

OUT="$("$PY" "$SLICE" ready --plan "$TDD_FIX/todo.md" --spec "$TDD_FIX/spec.md" 2>&1)"
CODE=$?
assert_eq "2" "$CODE" "ready: the same plan block is refused before any slice is named ready, exit 2"
assert_contains "$OUT" "slice 1 (one): TDD row names tests/test-one.sh, which no surface pattern matches" "ready: names the slice and the test path"
assert_not_contains "$OUT" "ready: 1 one" "ready: no ready set is printed on the refusal"

printf '\n--- ready: a three-slice index, 2 blocked by 1 ---\n'

OUT="$("$PY" "$SLICE" ready --plan "$FIXTURES/ready/todo-open.md" --spec "$FIXTURES/ready/spec.md" 2>&1)"
CODE=$?
assert_eq "0" "$CODE" "ready: parses and exits 0"
assert_contains "$OUT" "ready: 1 one" "ready: slice 1 (no blockers) is ready"
assert_contains "$OUT" "ready: 3 three" "ready: slice 3 (no blockers) is ready"
assert_not_contains "$OUT" "ready: 2 two" "ready: slice 2 is absent while its blocker (1) is open"
assert_contains "$OUT" "surface: src/one/**" "ready: prints slice 1's surface"
assert_contains "$OUT" "surface: src/one/sub/**" "ready: prints slice 3's surface"
assert_contains "$OUT" "intersects: 1 ↔ 3 (no blocker; serialize in table order)" "ready: reports the intersecting ready pair with the exact separator"

printf '\n--- ready: after slice 1 closes, 2 joins the ready set ---\n'

OUT="$("$PY" "$SLICE" ready --plan "$FIXTURES/ready/todo-slice1-done.md" --spec "$FIXTURES/ready/spec.md" 2>&1)"
CODE=$?
assert_eq "0" "$CODE" "ready: still exits 0 once slice 1 is [x]"
assert_contains "$OUT" "ready: 2 two" "ready: slice 2 is ready once its blocker (1) is done"
assert_contains "$OUT" "ready: 3 three" "ready: slice 3 stays ready"
assert_not_contains "$OUT" "ready: 1 one" "ready: a done slice is absent from the ready set"

printf '\n--- ready: a fenced example row above the real header row ---\n'

# `registry/index.py` parses every `[ ]` line, fenced or not; `ready` must
# attribute only prose rows to a heading, or a pasted example marks a finished
# slice as ready again.
OUT="$("$PY" "$SLICE" ready --plan "$FIXTURES/ready/todo-fenced-decoy.md" --spec "$FIXTURES/ready/spec.md" 2>&1)"
CODE=$?
assert_eq "0" "$CODE" "ready: a fenced decoy row still exits 0"
assert_not_contains "$OUT" "ready: 1 one" "ready: the fenced decoy row is not slice 1's header; the real [x] row is"
assert_contains "$OUT" "ready: 2 two" "ready: slice 2 is ready because the real slice 1 row is [x]"

printf '\n--- ready: a flat legacy plan with no ### Slice headings ---\n'

OUT="$("$PY" "$SLICE" ready --plan "$FIXTURES/ready-implicit/todo-open.md" --spec "$FIXTURES/ready-implicit/spec.md" 2>&1)"
CODE=$?
assert_eq "0" "$CODE" "ready: an implicit slice still exits 0"
assert_contains "$OUT" "ready: 1 legacy-feature" "ready: the implicit slice takes the plan's name"
assert_contains "$OUT" "surface: src/legacy/**, tests/test-legacy.sh" "ready: the implicit slice's surface is the spec's whole implementation_paths"

printf '\n--- ready: a plan block that drifted from the Build Order ---\n'

# Slice 2 has a table row and no heading: without the refusal it is never
# ready and never named, and slice 3 would look ready on its own.
OUT="$("$PY" "$SLICE" ready --plan "$FIXTURES/ready/todo-missing-heading.md" --spec "$FIXTURES/ready/spec.md" 2>&1)"
CODE=$?
assert_eq "2" "$CODE" "ready: a Build Order row with no heading is drift, exit 2"
assert_contains "$OUT" "slices [2] have no \`### Slice\` heading" "ready: names the slice the plan block lost"

printf '\n--- ready: a missing index file ---\n'

OUT="$("$PY" "$SLICE" ready --plan "$FIXTURES/ready/no-such-todo.md" --spec "$FIXTURES/ready/spec.md" 2>&1)"
CODE=$?
assert_eq "2" "$CODE" "ready: a missing index exits 2"
assert_contains "$OUT" "no such plan file" "ready: names the missing plan file"

printf '\n--- ready: a malformed index fails at load ---\n'

DM="$(fixture_dir)"
{ cat "$FIXTURES/ready/todo-header-open.md"; printf '\n- [ ] broken row <!-- never closed\n'; } > "$DM/todo.md"
OUT="$("$PY" "$SLICE" ready --plan "$DM/todo.md" --spec "$FIXTURES/ready/spec.md" 2>&1)"
CODE=$?
assert_eq "2" "$CODE" "ready: a malformed index exits 2"
assert_contains "$OUT" "slice: refusing to act on a malformed index" "ready: a malformed index is a slice: refusal"
assert_not_contains "$OUT" "Traceback" "ready: a malformed index is not a traceback"

printf '\n--- header-plan: bare slice headers under one feature row ---\n'

# specs/aposd-first-build.md AC1/AC2: a block `/slice` writes carries no task id,
# no `(blocked-by:)` and no `TDD:` child on a slice row; `ready` reads it through
# the same index path as a legacy block.
OUT="$("$PY" "$SLICE" ready --plan "$FIXTURES/ready/todo-header-open.md" --spec "$FIXTURES/ready/spec.md" 2>&1)"
CODE=$?
assert_eq "0" "$CODE" "header-plan: a block of bare slice headers exits 0"
assert_contains "$OUT" "ready: 1 one" "header-plan: slice 1 (no blockers) is ready"
assert_not_contains "$OUT" "ready: 2 two" "header-plan: slice 2 waits on slice 1, whose blocker lives only in the Build Order"
OUT="$("$PY" "$SLICE" ready --plan "$FIXTURES/ready/todo-header-slice1-done.md" --spec "$FIXTURES/ready/spec.md" 2>&1)"
assert_contains "$OUT" "ready: 2 two" "header-plan: slice 2 is ready once its header is [x]"
assert_not_contains "$OUT" "ready: 1 one" "header-plan: a done header is absent from the ready set"

printf '\n--- ready: a blocked slice and the slices waiting on it (#440) ---\n'

# specs/blocked-exit.md AC1/AC3: a `> Blocked:` line under a slice heading keeps
# that slice and every slice whose `Blocked by` chain reaches it out of the
# ready set, so `/build` never re-dispatches an impossible slice or its dependents.
BLK="$FIXTURES/ready-blocked"
OUT="$("$PY" "$SLICE" ready --plan "$BLK/todo-slice1-blocked.md" --spec "$BLK/spec.md" 2>&1)"
CODE=$?
assert_eq "0" "$CODE" "blocked: a plan with a blocked slice exits 0"
assert_contains "$OUT" "blocked: 1 one" "blocked: the slice carrying > Blocked: is named blocked"
assert_not_contains "$OUT" "ready: 1 one" "blocked: the blocked slice is never ready"
assert_contains "$OUT" "waits: 2 two on blocked 1" "blocked: a direct dependent waits on the blocked slice"
assert_contains "$OUT" "waits: 3 three on blocked 1" "blocked: a transitive dependent waits on the blocked slice"
assert_not_contains "$OUT" "ready: 2 two" "blocked: a direct dependent is never ready"
assert_not_contains "$OUT" "ready: 3 three" "blocked: a transitive dependent is never ready"
assert_contains "$OUT" "ready: 4 four" "blocked: a slice with no path to the blocked one stays ready"

OUT="$("$PY" "$SLICE" ready --plan "$BLK/todo-done-and-blocked.md" --spec "$BLK/spec.md" 2>&1)"
assert_not_contains "$OUT" "blocked: 1 one" "blocked: a > Blocked: line under an [x] slice changes nothing"
assert_contains "$OUT" "blocked: 2 two" "blocked: slice 2 is blocked once its own line says so"
assert_contains "$OUT" "waits: 3 three on blocked 2" "blocked: slice 3 waits on the blocked slice its chain reaches"
assert_contains "$OUT" "ready: 4 four" "blocked: the independent slice stays ready"

OUT="$("$PY" "$SLICE" ready --plan "$BLK/todo-two-blocked.md" --spec "$BLK/spec.md" 2>&1)"
assert_contains "$OUT" "blocked: 1 one" "blocked: the first of two blocked slices is named"
assert_contains "$OUT" "blocked: 2 two" "blocked: a blocked slice is named blocked, not waiting"
assert_not_contains "$OUT" "waits: 2 two" "blocked: a blocked slice is not also printed as waiting"
assert_contains "$OUT" "waits: 3 three on blocked 1" "blocked: a slice reaching two blocked slices names the lowest-numbered one"

OUT="$("$PY" "$SLICE" ready --plan "$BLK/todo-no-ready.md" --spec "$BLK/spec.md" 2>&1)"
assert_eq "0" "$?" "blocked: no-ready partial build exits 0"
assert_not_contains "$OUT" "ready:" "blocked: closed independent work leaves no ready slice"
assert_contains "$OUT" "blocked: 1 one" "blocked: no-ready partial build preserves the blocked slice"
assert_contains "$OUT" "waits: 3 three on blocked 1" "blocked: no-ready partial build preserves waiting slices"

for malformed in bare empty-fields; do
  OUT="$("$PY" "$SLICE" ready --plan "$BLK/todo-$malformed.md" --spec "$BLK/spec.md" 2>&1)"
  CODE=$?
  assert_eq "2" "$CODE" "blocked: $malformed refuses malformed state"
  assert_contains "$OUT" "invalid: 1 blocked line malformed" "blocked: $malformed identifies the malformed slice"
  assert_not_contains "$OUT" "ready:" "blocked: $malformed refuses before dispatching any slice"
done

OUT="$("$PY" "$SLICE" ready --plan "$BLK/todo-implicit-blocked.md" --spec "$FIXTURES/ready-implicit/spec.md" 2>&1)"
assert_eq "0" "$?" "blocked: an implicit blocked slice exits 0"
assert_contains "$OUT" "blocked: 1 legacy-feature" "blocked: an implicit slice retains blocked state"
assert_not_contains "$OUT" "ready:" "blocked: an implicit blocked slice is never ready"
# Removing the persisted marker, with the task still open, releases the slice.
IMPLICIT_RELEASED="$(fixture_dir)"
sed '/^> Blocked:/d' "$BLK/todo-implicit-blocked.md" > "$IMPLICIT_RELEASED/todo.md"
OUT="$("$PY" "$SLICE" ready --plan "$IMPLICIT_RELEASED/todo.md" --spec "$FIXTURES/ready-implicit/spec.md" 2>&1)"
assert_eq "0" "$?" "blocked: removing an implicit marker exits 0"
assert_contains "$OUT" "ready: 1 legacy-feature" "blocked: removing an implicit marker releases the slice"

TWO="$FIXTURES/validate-two-links"
for ok in todo-one-row todo-one-issue; do
  OUT="$("$PY" "$SLICE" validate --spec "$TWO/spec.md" --index "$TWO/$ok.md" 2>&1)"
  CODE=$?
  assert_eq "0" "$CODE" "header-plan: $ok holds one feature link and validates"
  assert_eq "" "$OUT" "header-plan: $ok prints nothing"
done
for bad in todo-both todo-two-issues todo-two-rows; do
  OUT="$("$PY" "$SLICE" validate --spec "$TWO/spec.md" --index "$TWO/$bad.md" 2>&1)"
  CODE=$?
  assert_eq "1" "$CODE" "header-plan: $bad holds two feature links, exit 1"
  assert_contains "$OUT" "$TWO/$bad.md:6: " "header-plan: $bad names <path>:<line> of the second link"
  assert_contains "$OUT" "two feature links" "header-plan: $bad says why"
done

printf '\n--- legacy-plan: task-id blocks still validate and ready unchanged ---\n'

OUT="$("$PY" "$SLICE" ready --plan "$FIXTURES/ready/todo-slice1-done.md" --spec "$FIXTURES/ready/spec.md" 2>&1)"
assert_contains "$OUT" "ready: 2 two" "legacy-plan: a task-id block still readies slice 2 after slice 1 is [x]"
OUT="$("$PY" "$SLICE" validate --spec "$TWO/spec.md" --index "$TWO/todo-legacy.md" 2>&1)"
CODE=$?
assert_eq "0" "$CODE" "legacy-plan: a task-id block with TDD rows and no feature link still validates"
assert_eq "" "$OUT" "legacy-plan: a legacy block prints nothing"
OUT="$("$PY" "$SLICE" ready --plan "$TWO/todo-legacy.md" --spec "$TWO/spec.md" 2>&1)"
assert_contains "$OUT" "ready: 1 one" "legacy-plan: a legacy block's open slice 1 is ready"

printf '\n--- interfaces: ready names no mode; validate no longer requires a Path (AC3 withdrawn) ---\n'

MODE="$FIXTURES/mode"
OUT="$("$PY" "$SLICE" ready --plan "$MODE/todo-new.md" --spec "$MODE/spec.md" 2>&1)"
CODE=$?
assert_eq "0" "$CODE" "interfaces: a new block exits 0"
assert_contains "$OUT" "ready: 1 one" "interfaces: a slice whose Surface matches an Interfaces Path is ready"
assert_contains "$OUT" "ready: 2 two" "interfaces: a slice matching no Interfaces Path is ready"
assert_not_contains "$OUT" "mode=" "interfaces: ready prints no mode"
assert_not_contains "$OUT" "loop:" "interfaces: ready prints no loop line"
OUT="$("$PY" "$SLICE" validate --spec "$MODE/spec.md" --index "$MODE/todo-new.md" 2>&1)"
CODE=$?
assert_eq "0" "$CODE" "interfaces: validate passes when every Interfaces entry has a Path"
OUT="$("$PY" "$SLICE" validate --spec "$MODE/spec-no-path.md" --index "$MODE/todo-new.md" 2>&1)"
CODE=$?
assert_eq "0" "$CODE" "interfaces: validate accepts an Interfaces entry with no Path, exit 0"

printf '\n--- link: one classification of how a plan block links its feature ---\n'

LINKF="$FIXTURES/link"
link_case() {  # <label> <index> <spec> <expected link> <expected done>
  OUT="$("$PY" "$SLICE" link --plan "$2" --spec "$3" 2>&1)"
  CODE=$?
  OUT="${OUT//$'\r'/}"
  assert_eq "0" "$CODE" "link: $1 exits 0"
  assert_eq "link: $4
done: $5" "$OUT" "link: $1 prints link and done"
}
link_case "a task-id on a slice header" "$TWO/todo-legacy.md" "$TWO/spec.md" "legacy" "no"
link_case "a > Issue: line" "$TWO/todo-one-issue.md" "$TWO/spec.md" "issue o/r#7" "no"
link_case "a feature row with no provider link" "$TWO/todo-one-row.md" "$TWO/spec.md" "unlinked plan.two-links" "no"
link_case "a feature row with a provider link" "$LINKF/todo-linked.md" "$FIXTURES/ready/spec.md" "linked plan.ready-fixture o/r#42" "no"
link_case "no feature link" "$LINKF/todo-none.md" "$FIXTURES/ready/spec.md" "none" "no"
link_case "a flat block" "$FIXTURES/ready-implicit/todo-open.md" "$FIXTURES/ready-implicit/spec.md" "none" "no"
link_case "every header [x]" "$LINKF/todo-done.md" "$FIXTURES/ready/spec.md" "issue o/r#42" "yes"
link_case "an Issue ref already #N" "$LINKF/todo-issue-ref.md" "$FIXTURES/ready/spec.md" "issue #9" "no"
link_case "a bare-number Issue ref closes as #N" "$LINKF/todo-issue-bare.md" "$FIXTURES/ready/spec.md" "issue #9" "no"
link_case "an Issue URL in another repo keeps its repo" "$LINKF/todo-issue-cross-repo.md" "$FIXTURES/ready/spec.md" "issue other/repo#213" "no"
link_case "one header [x] of three" "$FIXTURES/ready/todo-header-slice1-done.md" "$FIXTURES/ready/spec.md" "unlinked plan.ready-fixture" "no"
OUT="$("$PY" "$SLICE" link --plan "$LINKF/no-such-todo.md" --spec "$FIXTURES/ready/spec.md" 2>&1)"
CODE=$?
assert_eq "2" "$CODE" "link: a missing index exits 2"
assert_contains "$OUT" "slice: " "link: a missing index is a slice: refusal"
OUT="$("$PY" "$SLICE" link --plan "$LINKF/todo-none.md" --spec "$LINKF/other-spec.md" 2>&1)"
CODE=$?
assert_eq "2" "$CODE" "link: a spec the index has no block for exits 2"
assert_contains "$OUT" "has no \`## Plan:\` block naming" "link: a spec the index has no block for says why"
OUT="$("$PY" "$SLICE" validate --spec "$FIXTURES/ready/spec.md" --index "$LINKF/todo-feature-no-id.md" 2>&1)"
CODE=$?
assert_eq "1" "$CODE" "link: a feature row with no task-id fails validate"
assert_contains "$OUT" "todo-feature-no-id.md:5: " "link: the no-id feature row is named by <path>:<line>"
assert_contains "$OUT" "no task-id" "link: the no-id feature row refusal says why"
for verb in link ready; do
  OUT="$("$PY" "$SLICE" "$verb" --plan "$LINKF/todo-feature-no-id.md" --spec "$FIXTURES/ready/spec.md" 2>&1)"
  CODE=$?
  assert_eq "2" "$CODE" "link: $verb refuses a feature row with no task-id, exit 2"
  assert_contains "$OUT" "todo-feature-no-id.md:5: " "link: $verb names the no-id feature row by <path>:<line>"
  assert_contains "$OUT" "no task-id" "link: $verb says why"
done
for bad in todo-both todo-two-issues todo-two-rows; do
  for verb in link ready; do
    OUT="$("$PY" "$SLICE" "$verb" --plan "$TWO/$bad.md" --spec "$TWO/spec.md" 2>&1)"
    CODE=$?
    assert_eq "2" "$CODE" "link: $verb on $bad holds two feature links, exit 2"
    assert_contains "$OUT" "two feature links" "link: $verb on $bad says why"
  done
done
OUT="$("$PY" "$SLICE" link --plan "$LINKF/todo-multi.md" 2>&1)"
CODE=$?
OUT="${OUT//$'\r'/}"
assert_eq "0" "$CODE" "link: without --spec exits 0"
assert_eq "tests/fixtures/slice/ready/spec.md link: issue o/r#42 done: yes
tests/fixtures/slice/link/other-spec.md link: linked plan.second-fixture o/r#43 done: no" "$OUT" "link: without --spec prints one line per block that names a spec"
OUT="$("$PY" "$SLICE" validate --spec "$FIXTURES/ready/spec.md" --index "$LINKF/todo-issue-odd.md" 2>&1)"
CODE=$?
assert_eq "1" "$CODE" "link: an Issue ref no provider can close fails validate"
assert_contains "$OUT" "todo-issue-odd.md:5: " "link: the unclosable Issue line is named by <path>:<line>"
assert_contains "$OUT" "closing reference" "link: the unclosable Issue refusal says why"
for verb in link ready; do
  OUT="$("$PY" "$SLICE" "$verb" --plan "$LINKF/todo-issue-odd.md" --spec "$FIXTURES/ready/spec.md" 2>&1)"
  CODE=$?
  assert_eq "2" "$CODE" "link: $verb refuses an Issue ref no provider can close, exit 2"
  assert_contains "$OUT" "closing reference" "link: $verb says why"
done
OUT="$("$PY" "$SLICE" validate --spec "$FIXTURES/ready/spec.md" --index "$LINKF/todo-same-spec.md" 2>&1)"
CODE=$?
assert_eq "1" "$CODE" "link: two blocks naming one spec fail validate"
assert_contains "$OUT" "more than one plan block" "link: the duplicate-spec refusal says why"
for verb in link ready; do
  OUT="$("$PY" "$SLICE" "$verb" --plan "$LINKF/todo-same-spec.md" --spec "$FIXTURES/ready/spec.md" 2>&1)"
  CODE=$?
  assert_eq "2" "$CODE" "link: $verb --spec refuses a spec two blocks name, exit 2"
  assert_contains "$OUT" "more than one plan block" "link: $verb --spec says why"
done
OUT="$("$PY" "$SLICE" validate --spec "$FIXTURES/ready/spec.md" --index "$LINKF/todo-two-done.md" 2>&1)"
CODE=$?
assert_not_contains "$OUT" "more than one plan block" "link: two finished blocks for one spec are history, validate says nothing of it"
for mode in "--spec $FIXTURES/ready/spec.md" ""; do
  OUT="$("$PY" "$SLICE" link --plan "$LINKF/todo-two-done.md" $mode 2>&1)"
  CODE=$?
  assert_eq "0" "$CODE" "link: two finished blocks for one spec exit 0 (${mode:-no --spec})"
done
OUT="$("$PY" "$SLICE" link --plan "$LINKF/todo-same-spec.md" 2>&1)"
CODE=$?
assert_eq "2" "$CODE" "link: without --spec two blocks naming one spec exit 2"
assert_contains "$OUT" "more than one plan block" "link: without --spec the duplicate-spec refusal says why"
OUT="$("$PY" "$SLICE" link --plan "$LINKF/no-such-todo.md" 2>&1)"
CODE=$?
assert_eq "2" "$CODE" "link: without --spec a missing index exits 2"
link_case "a feature row whose external is a local task has no closing reference" "$LINKF/todo-local-ref.md" "$FIXTURES/ready/spec.md" "unlinked plan.ready-fixture" "no"
OUT="$("$PY" "$SLICE" link --plan "$LINKF/todo-open-then-malformed.md" 2>/dev/null)"
CODE=$?
assert_eq "2" "$CODE" "link: without --spec an open block then a malformed one exits 2"
assert_eq "" "$OUT" "link: without --spec a malformed block mid-file leaves stdout empty"
OUT="$("$PY" "$SLICE" link --plan "$LINKF/todo-open-then-malformed.md" 2>&1 >/dev/null)"
assert_contains "$OUT" "no task-id" "link: without --spec the refusal goes to stderr"
OUT="$("$PY" "$SLICE" link --plan "$LINKF/todo-two-refusals.md" 2>/dev/null)"
CODE=$?
assert_eq "2" "$CODE" "link: without --spec two refusing blocks exit 2"
assert_eq "" "$OUT" "link: without --spec two refusing blocks leave stdout empty"
OUT="$("$PY" "$SLICE" link --plan "$LINKF/todo-two-refusals.md" 2>&1 >/dev/null)"
assert_contains "$OUT" "closing reference" "link: without --spec the first refusing block is named on stderr"
assert_contains "$OUT" "no task-id" "link: without --spec the second refusing block is named on stderr too"
OUT="$("$PY" "$SLICE" link --plan "$LINKF/todo-bad-row-in-x.md" --spec "$LINKF/other-spec.md" 2>&1)"
CODE=$?
OUT="${OUT//$'\r'/}"
assert_eq "0" "$CODE" "link: a malformed row in another plan block does not refuse this spec"
assert_eq "link: linked plan.second-fixture o/r#43
done: no" "$OUT" "link: this spec's block links as usual past another block's malformed row"
OUT="$("$PY" "$SLICE" link --plan "$LINKF/todo-bad-row-in-x.md" --spec "$FIXTURES/ready/spec.md" 2>&1)"
CODE=$?
assert_eq "2" "$CODE" "link: a malformed row inside the targeted block exits 2"
assert_contains "$OUT" "slice: refusing to act on a malformed index" "link: the targeted block's malformed row is a slice: refusal"
assert_contains "$OUT" "todo-bad-row-in-x.md:9" "link: the refusal names the malformed row's line"
OUT="$("$PY" "$SLICE" link --plan "$LINKF/todo-bad-row-in-x.md" 2>&1 >/dev/null)"
CODE=$?
assert_eq "2" "$CODE" "link: without --spec a malformed row in any block exits 2"

printf '\n--- link --plans: every plan file of a directory, one block per file ---\n'

PLANS="$LINKF/plans"
OUT="$("$PY" "$SLICE" link --plans "$PLANS/clean" 2>&1)"
CODE=$?
OUT="${OUT//$'\r'/}"
assert_eq "0" "$CODE" "link --plans: a clean plan directory exits 0"
assert_eq "tests/fixtures/slice/ready/spec.md link: issue o/r#42 done: yes
tests/fixtures/slice/link/other-spec.md link: linked plan.second-fixture o/r#43 done: no" "$OUT" \
  "link --plans: one line per plan file that names a spec, the same lines as one file holding them all"
OUT="$("$PY" "$SLICE" link --plans "$PLANS/clean" --spec "$LINKF/other-spec.md" 2>&1)"
OUT="${OUT//$'\r'/}"
assert_eq "link: linked plan.second-fixture o/r#43
done: no" "$OUT" "link --plans --spec: finds the spec's block in whichever file holds it"
OUT="$("$PY" "$SLICE" link --plans "$PLANS/same-spec" 2>&1)"
CODE=$?
assert_eq "2" "$CODE" "link --plans: two open plan files naming one spec exit 2"
assert_contains "$OUT" "more than one plan block" "link --plans: the cross-file duplicate says why"
assert_contains "$OUT" "same-spec/b.md:1" "link --plans: the cross-file duplicate names the other file"
OUT="$("$PY" "$SLICE" link --plans "$PLANS/no-such-dir" 2>&1)"
CODE=$?
assert_eq "2" "$CODE" "link --plans: a missing plan directory exits 2"
assert_contains "$OUT" "no such plan directory" "link --plans: a missing plan directory says why"
OUT="$("$PY" "$SLICE" link --plan "$PLANS/clean/second-fixture.md" --plans "$PLANS/clean" 2>&1)"
assert_eq "2" "$?" "link: --plan and --plans together are refused"

printf '\n--- plan-block.md: the grammar a fresh block follows ---\n'

PLAN_REF="$REPO/.agents/skills/slice/references/plan-block.md"
PLAN_FENCE="$(awk '/^```markdown$/{c=1;next} c&&/^```$/{exit} c' "$PLAN_REF" | tr -d '\r')"
assert_contains "$PLAN_FENCE" "### Slice 1/<N>" "plan-block.md: the example holds slice headings"
assert_not_contains "$PLAN_FENCE" "blocked-by" "plan-block.md: no slice row carries a blocker marker"
assert_not_contains "$PLAN_FENCE" "TDD:" "plan-block.md: the example holds no TDD row"
assert_eq "1" "$(printf '%s\n' "$PLAN_FENCE" | grep -c 'task-id')" "plan-block.md: the one task id is the feature row's"

printf '\n--- check: a clean diff exits 0 and prints nothing ---\n'

D1="$(fixture_repo)"
mkdir -p "$D1/src/feature" "$D1/tests"
printf 'one\n' > "$D1/src/feature/a.py"
printf 'test\n' > "$D1/tests/test-feature.sh"
git -C "$D1" add -A >/dev/null
git -C "$D1" commit -qm base
BASE1="$(git -C "$D1" rev-parse HEAD)"
printf 'two\n' >> "$D1/src/feature/a.py"
printf 'test2\n' >> "$D1/tests/test-feature.sh"
git -C "$D1" add -A >/dev/null
git -C "$D1" commit -qm work

OUT="$("$PY" "$SLICE" check --spec "$FIXTURES/check/spec.md" --slice 1 --base "$BASE1" --repo "$D1" 2>&1)"
CODE=$?
assert_eq "0" "$CODE" "check: a diff matching the declared surface exits 0"
assert_eq "" "$OUT" "check: a clean diff prints nothing"

printf '\n--- check: a legacy spec with no Build Order is one implicit slice ---\n'

# The implicit slice is defined once (`resolve_slices`) and read by `ready`
# and `check` alike, so a plan written before § Build Order still checks.
OUT="$("$PY" "$SLICE" check --spec "$FIXTURES/check-implicit/spec.md" --slice 1 --base "$BASE1" --repo "$D1" 2>&1)"
CODE=$?
assert_eq "0" "$CODE" "check: the implicit slice's surface is the spec's implementation_paths"
assert_eq "" "$OUT" "check: a legacy spec's clean diff prints nothing"

printf '\n--- check: an undeclared path and an untouched pattern ---\n'

D2="$(fixture_repo)"
mkdir -p "$D2/src/feature" "$D2/tests"
printf 'one\n' > "$D2/src/feature/a.py"
printf 'test\n' > "$D2/tests/test-feature.sh"
git -C "$D2" add -A >/dev/null
git -C "$D2" commit -qm base
BASE2="$(git -C "$D2" rev-parse HEAD)"
printf 'two\n' >> "$D2/src/feature/a.py"
printf 'stray\n' > "$D2/src/other.py"
git -C "$D2" add -A >/dev/null
git -C "$D2" commit -qm work

OUT="$("$PY" "$SLICE" check --spec "$FIXTURES/check/spec.md" --slice 1 --base "$BASE2" --repo "$D2" 2>&1)"
CODE=$?
assert_eq "1" "$CODE" "check: an undeclared path or untouched pattern exits 1"
assert_contains "$OUT" "undeclared: src/other.py" "check: names the changed path no surface pattern declared"
assert_contains "$OUT" "untouched: tests/test-feature.sh" "check: names the declared pattern nothing in the diff touched"

printf '\n--- check: an untouched pattern alone still exits 1 ---\n'

# The two conditions are pinned apart: a diff inside the surface that leaves
# one declared pattern untouched must fail on `untouched:` alone.
BASE3="$(git -C "$D1" rev-parse HEAD)"
printf 'three\n' >> "$D1/src/feature/a.py"
git -C "$D1" add -A >/dev/null
git -C "$D1" commit -qm more

OUT="$("$PY" "$SLICE" check --spec "$FIXTURES/check/spec.md" --slice 1 --base "$BASE3" --repo "$D1" 2>&1)"
CODE=$?
assert_eq "1" "$CODE" "check: an untouched pattern with nothing undeclared exits 1"
assert_contains "$OUT" "untouched: tests/test-feature.sh" "check: names the untouched pattern"
assert_not_contains "$OUT" "undeclared:" "check: prints no undeclared line when every changed path is declared"

OUT="$("$PY" "$SLICE" check --spec "$FIXTURES/check/spec.md" --slice 9 --base "$BASE3" --repo "$D1" 2>&1)"
CODE=$?
assert_eq "2" "$CODE" "check: a slice number the table lacks exits 2"
assert_contains "$OUT" "no slice 9 in" "check: names the missing slice number"

printf '\n--- globs: registry/globs.py rejects what spec-reconcile.py used to reject ---\n'

GLOBS_JSON="$("$PY" - "$GLOBS_ROOT" <<'PYEOF'
import sys, json
sys.path.insert(0, sys.argv[1])
from registry.globs import validate_pattern, SpecPathError

cases = {
    "absolute": "/etc/passwd",
    "traversal": "../secret",
    "backslash": "src\\thing.py",
    "unsupported": "src/[a,b]/**",
}
results = {}
for name, value in cases.items():
    try:
        validate_pattern(value, "specs/x.md")
        results[name] = None
    except SpecPathError as exc:
        results[name] = str(exc)
print(json.dumps(results))
PYEOF
)"

assert_contains "$GLOBS_JSON" '"absolute": "specs/x.md: absolute path not allowed' \
  "globs: an absolute path is rejected, naming the spec and the value"
assert_contains "$GLOBS_JSON" "specs/x.md: \`..\` traversal not allowed" \
  "globs: a \`..\` traversal is rejected, naming the spec and the value"
assert_contains "$GLOBS_JSON" "specs/x.md: use POSIX separators, not backslashes" \
  "globs: a backslash is rejected, naming the spec and the value"
assert_contains "$GLOBS_JSON" "specs/x.md: unsupported glob syntax" \
  "globs: an unsupported glob character is rejected, naming the spec and the value"

printf '\n--- globs: patterns_intersect is decided per segment, not by literalizing one side ---\n'

INTERSECT_JSON="$("$PY" - "$GLOBS_ROOT" <<'PYEOF'
import sys, json
sys.path.insert(0, sys.argv[1])
from registry.globs import patterns_intersect, match_path

cases = {
    "star-vs-literal-segment": patterns_intersect("src/*/x.py", "src/one/**"),
    "disjoint-siblings": patterns_intersect("src/one/**", "src/two/**"),
    "nested-under-doublestar": patterns_intersect("src/one/**", "src/one/sub/**"),
    "depth-mismatch": patterns_intersect("a/*.py", "a/b/c.py"),
    "question-vs-literal": patterns_intersect("src/?.py", "src/a.py"),
    "different-extensions": patterns_intersect("src/*.py", "src/*.sh"),
    "match-star-stays-in-segment": match_path("src/*.py", "src/a/b.py"),
}
print(json.dumps(cases))
PYEOF
)"
assert_contains "$INTERSECT_JSON" '"star-vs-literal-segment": true' \
  "globs: a * segment intersects a literal segment under **"
assert_contains "$INTERSECT_JSON" '"disjoint-siblings": false' \
  "globs: sibling directories do not intersect"
assert_contains "$INTERSECT_JSON" '"nested-under-doublestar": true' \
  "globs: a nested surface intersects its parent's **"
assert_contains "$INTERSECT_JSON" '"depth-mismatch": false' \
  "globs: * never crosses a segment boundary"
assert_contains "$INTERSECT_JSON" '"question-vs-literal": true' \
  "globs: ? intersects one literal character"
assert_contains "$INTERSECT_JSON" '"different-extensions": false' \
  "globs: two wildcards with different literal tails do not intersect"
assert_contains "$INTERSECT_JSON" '"match-star-stays-in-segment": false' \
  "globs: match_path's * stops at /"

printf '\n--- globs: runs of wildcards match in bounded time (no catastrophic backtracking) ---\n'

REDOS_JSON="$("$PY" - "$GLOBS_ROOT" <<'PYEOF'
import sys, json, time
sys.path.insert(0, sys.argv[1])
from registry.globs import match_path

path = "a/" * 35 + "x"
cases = {"doublestar-x18": "**" * 18 + "y", "doublestar-q-x9": "**?" * 9 + "y", "star-q-x12": "*?" * 12 + "y"}
results = {}
for name, pattern in cases.items():
    start = time.monotonic()
    matched = match_path(pattern, path)
    results[name] = {"matched": matched, "fast": time.monotonic() - start < 1.0}
results["doublestar-run-still-matches"] = match_path("**" * 18 + "x", path)
print(json.dumps(results))
PYEOF
)"
for name in doublestar-x18 doublestar-q-x9 star-q-x12; do
  assert_contains "$REDOS_JSON" "\"$name\": {\"matched\": false, \"fast\": true}" \
    "globs: pattern $name fails to match a 70-char path in under a second"
done
assert_contains "$REDOS_JSON" '"doublestar-run-still-matches": true' \
  "globs: a run of ** still matches what one ** matches"

printf '\n--- globs: a framework dynamic route segment is a literal directory name ---\n'
# File-based routers name directories `[id]`, `[...slug]` and `[[...slug]]`.
# Those are real paths a surface must be able to declare, so a whole segment of
# that shape is accepted and matched literally; any other bracket is still the
# character-class syntax this format refuses.
DYNAMIC_JSON="$("$PY" - "$GLOBS_ROOT" <<'PYEOF'
import sys, json
sys.path.insert(0, sys.argv[1])
from registry.globs import validate_pattern, match_path, patterns_intersect, SpecPathError

def outcome(pattern):
    try:
        validate_pattern(pattern, "specs/x.md")
        return "accepted"
    except SpecPathError as exc:
        return str(exc)

print(json.dumps({
    "param": outcome("app/items/[id]/page.tsx"),
    "catch-all": outcome("app/docs/[...slug]/**"),
    "optional-catch-all": outcome("app/[[...slug]]/page.tsx"),
    "nested-params": outcome("app/[org]/[project]/**"),
    "class-in-filename": outcome("src/[ab].py"),
    "class-in-segment": outcome("src/[!a]/x.py"),
    "partial-segment": outcome("app/item-[id]/page.tsx"),
    "unbalanced": outcome("app/[[id]/page.tsx"),
    "double-without-dots": outcome("app/[[id]]/page.tsx"),
    "empty": outcome("app/[]/page.tsx"),
    "dots-without-name": outcome("app/[...]/page.tsx"),
    "braces-beside-param": outcome("app/[id]/{a,b}.tsx"),
    "match-literal": match_path("app/items/[id]/page.tsx", "app/items/[id]/page.tsx"),
    "match-not-class": match_path("app/items/[id]/page.tsx", "app/items/i/page.tsx"),
    "match-under-globstar": match_path("app/[...slug]/**", "app/[...slug]/a/b.tsx"),
    "intersect-same-route": patterns_intersect("app/[id]/**", "app/[id]/page.tsx"),
    "intersect-other-route": patterns_intersect("app/[id]/**", "app/[slug]/**"),
}))
PYEOF
)"
for name in param catch-all optional-catch-all nested-params; do
  assert_contains "$DYNAMIC_JSON" "\"$name\": \"accepted\"" \
    "globs: dynamic route segment ($name) is accepted"
done
for name in class-in-filename class-in-segment partial-segment unbalanced \
            double-without-dots empty dots-without-name braces-beside-param; do
  assert_contains "$DYNAMIC_JSON" "\"$name\": \"specs/x.md: unsupported glob syntax" \
    "globs: a bracket that is not a whole dynamic segment ($name) is still refused"
done
assert_contains "$DYNAMIC_JSON" '"match-literal": true' \
  "globs: a dynamic segment matches its own directory name"
assert_contains "$DYNAMIC_JSON" '"match-not-class": false' \
  "globs: a dynamic segment is a literal, never a character class"
assert_contains "$DYNAMIC_JSON" '"match-under-globstar": true' \
  "globs: a dynamic segment composes with **"
assert_contains "$DYNAMIC_JSON" '"intersect-same-route": true' \
  "globs: surfaces under the same dynamic segment intersect"
assert_contains "$DYNAMIC_JSON" '"intersect-other-route": false' \
  "globs: different dynamic segments are disjoint"

printf '\n--- readiness: an open decision or a blocking question refuses the build prompt ---\n'
# specs/readable-visual-plans.md AC16 (D23, D26): `/slice` runs `readiness`
# before printing a build prompt. The ids it names are the ones the visual
# plan page shows as `Not ready:`, because both read the spec the same way.
READY_TMP="$(fixture_dir)"
readiness_spec() {  # <file> <D2 status> <Q1 Blocks> [title blockquote] [extra decision row]
  # Two slices over two components require a review (specs/spec-review-trigger.md),
  # so the default fixture carries a run line: these checks are about decisions.
  cat > "$1" <<SPEC
# Spec: Readiness fixture

${4-> Review: run 1 · 0 findings — 0 applied, 0 declined, 0 open · fixture.review.md}

## Decisions

| ID | Decision | Options | Recommended | Wrong when | Status |
|---|---|---|---|---|---|
| D1 | Format | CSV, JSON | CSV | A consumer needs nesting | settled |
| D2 | Threshold | 50000, 100000 | 50000 | Rows grow | $2 |
${5:-}

## Open questions

| ID | Question | Blocks | Needed from |
|---|---|---|---|
| Q1 | Which region? | $3 | platform |
| Q2 | Add a BOM? | none | data |

## Build Order

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Writer | CSV | \`src/a/**\` | — | 1 | \`make\` | 1 file |
| 2 | Splitter | Parts | \`src/b/**\` | 1 | 2 | \`make\` | 1 file |
SPEC
}
readiness_spec "$READY_TMP/open.md" open 2
OUT="$("$PY" "$SLICE" readiness --spec "$READY_TMP/open.md" 2>&1)"; CODE=$?
assert_eq "1" "$CODE" "readiness: an open decision and a blocking question exit 1"
assert_eq "not ready: D2, Q1" "$OUT" "readiness: prints not ready with the decision and question ids"
readiness_spec "$READY_TMP/question.md" settled 2
OUT="$("$PY" "$SLICE" readiness --spec "$READY_TMP/question.md" 2>&1)"; CODE=$?
assert_eq "1" "$CODE" "readiness: a blocking question alone exits 1"
assert_eq "not ready: Q1" "$OUT" "readiness: names only the blocking question"
readiness_spec "$READY_TMP/ready.md" settled none
OUT="$("$PY" "$SLICE" readiness --spec "$READY_TMP/ready.md" 2>&1)"; CODE=$?
assert_eq "0" "$CODE" "readiness: settled decisions and non-blocking questions exit 0"
assert_eq "" "$OUT" "readiness: a ready spec prints nothing"
printf '# Spec: Broken\n\n## Decisions\n\n| ID | Decision | Status |\n|---|---|---|\n| D1 | Format |\n' > "$READY_TMP/broken.md"
OUT="$("$PY" "$SLICE" readiness --spec "$READY_TMP/broken.md" 2>&1)"; CODE=$?
assert_eq "2" "$CODE" "readiness: a malformed Decisions table exits 2"
assert_contains "$OUT" "broken.md:7: " "readiness: the failure names <spec>:<line>"
assert_eq "" "$(find "$RENDER_SCRIPTS" -name __pycache__)" "readiness: importing the renderer's parser writes no bytecode"

# A required review that never ran refuses the build prompt (AC4, D8, D9, D10).
readiness_spec "$READY_TMP/no-review.md" open 2 ""
OUT="$("$PY" "$SLICE" readiness --spec "$READY_TMP/no-review.md" 2>&1)"; CODE=$?
assert_eq "1" "$CODE" "readiness (AC4): a required review with no run line exits 1"
assert_eq "not ready: D2, Q1, review missing" "$OUT" "readiness (AC4): review missing follows the open ids"
readiness_spec "$READY_TMP/skipped.md" settled none "> Review: skipped — one slice, one component, no contract change, attended run"
OUT="$("$PY" "$SLICE" readiness --spec "$READY_TMP/skipped.md" 2>&1)"; CODE=$?
assert_eq "1" "$CODE" "readiness (AC4): a skip line never satisfies a required review"
assert_eq "not ready: review missing" "$OUT" "readiness (AC4): review missing alone"
readiness_spec "$READY_TMP/not-run.md" settled none "> Review: run 2 · not run — no dispatch · fixture.review.md" "| RV2 | Review did not run | rerun | rerun | — | open |"
OUT="$("$PY" "$SLICE" readiness --spec "$READY_TMP/not-run.md" 2>&1)"; CODE=$?
assert_eq "not ready: RV2, review missing" "$OUT" "readiness (AC4): a not-run line is no review — its RV row and review missing both refuse"
printf -- '---\nimplementation_paths:\n  - src/a/x.py\n---\n\n# Spec: One\n\n> Origin: test\n\n## Decisions\n\n| # | Question | Decision | Source | Why |\n|---|---|---|---|---|\n| D1 | Format | CSV | user | fixed |\n' > "$READY_TMP/one.md"
OUT="$("$PY" "$SLICE" readiness --spec "$READY_TMP/one.md" 2>&1)"; CODE=$?
assert_eq "0" "$CODE" "readiness (D10): a spec that needs no review passes with no Review line at all"
OUT="$("$PY" "$SLICE" readiness --spec "$READY_TMP/one.md" --unattended 2>&1)"; CODE=$?
assert_eq "1" "$CODE" "readiness (AC5): --unattended requires the review"
assert_eq "not ready: review missing" "$OUT" "readiness (AC5): an unattended run names review missing"
SLICE_DOC="$REPO/.agents/skills/slice/SKILL.md"
assert_file_contains "$SLICE_DOC" "slice.py readiness --spec" "readiness: /slice runs the readiness check before the build prompt"
assert_file_contains "$SLICE_DOC" "not ready: <ids>" "readiness: /slice documents the not-ready output"
assert_file_contains "$SLICE_DOC" "slice.py readiness --spec specs/<feature>.md [--unattended]" "readiness (AC5): /slice forwards its --unattended to readiness"
assert_file_contains "$SLICE_DOC" "review missing" "readiness (AC4): /slice names the review-missing refusal"
assert_file_contains "$REPO/.agents/skills/slice/references/build-prompt.md" "slice.py readiness" "readiness: the build-prompt reference names the gate"
assert_file_not_matches "$SLICE_DOC" 'An `open` row is an `\[AMBIGUITY\]` line' "readiness: the retired open-row [AMBIGUITY] rule is gone (D26)"
assert_file_not_matches "$REPO/.agents/skills/slice/references/build-prompt.md" 'An `open` row is an `\[AMBIGUITY\]` line' "readiness: the retired rule is gone from the reference too"

printf '\n--- review-trigger: which specs need a /spec-review (specs/spec-review-trigger.md) ---\n'
# The trigger reads the spec, its § Build Order and the tree; a spec that meets
# no criterion carries a visible skip line, one that does is reviewed.
TRIG="$(fixture_dir)"
trigger_spec() {  # <file> <implementation_paths, one per line> [extra body]
  {
    printf -- '---\nimplementation_paths:\n'
    printf '%s\n' "$2" | sed 's/^/  - /'
    printf -- '---\n\n# Spec: Trigger fixture\n\n> Origin: test\n\n## Behavior\n\nIt works.\n'
    [ -n "${3:-}" ] && printf '\n%s\n' "$3"
    printf '\n## Decisions\n\n| # | Question | Decision | Source | Why |\n|---|---|---|---|---|\n| D1 | Format | CSV | user | fixed |\n'
  } > "$1"
}
SKIP_REASON="one slice, one component, no contract change, attended run"

trigger_spec "$TRIG/plain.md" "src/a/x.py"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/plain.md"
assert_exit 0 "review-trigger (AC2): a spec that meets no criterion exits 0"
assert_eq "review: skipped — $SKIP_REASON" "$output" "review-trigger (AC2): prints the skip reason"
assert_eq "> Review: skipped — $SKIP_REASON" "$(grep -A1 '^> Origin: test' "$TRIG/plain.md" | tail -1)" \
  "review-trigger (AC2): the skip line is the last line of the title blockquote"
cp "$TRIG/plain.md" "$TRIG/plain-once.md"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/plain.md"
assert_exit 0 "review-trigger (AC2): a second run exits 0"
assert_files_identical "$TRIG/plain-once.md" "$TRIG/plain.md" "review-trigger (AC2): a second run leaves the file byte-identical"

trigger_spec "$TRIG/crlf.md" "src/a/x.py"
"$PY" -c 'import sys; p=sys.argv[1]; t=open(p,newline="").read(); open(p,"w",newline="").write(t.replace("\n","\r\n"))' "$TRIG/crlf.md"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/crlf.md"
assert_exit 0 "review-trigger: a CRLF spec is skipped too"
assert_eq "0" "$(grep -vc $'\r$' "$TRIG/crlf.md")" "review-trigger: the skip line keeps the spec's own CRLF line endings"

printf -- '---\nimplementation_paths:\n  - src/a/x.py\n---\n\n# Spec: No quote\n\n## Behavior\n\nIt works.\n' > "$TRIG/noquote.md"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/noquote.md"
assert_exit 0 "review-trigger: a spec with no title blockquote is skipped"
assert_eq "> Review: skipped — $SKIP_REASON" "$(sed -n '8p' "$TRIG/noquote.md")" "review-trigger: the skip line is inserted under the title"

trigger_spec "$TRIG/done.md" "src/a/x.py" "## Interfaces

- one"
# rhash <spec> — the spec's review hash (plan_model.review_sha256, specs/spec-review-trigger.md D16).
rhash() { ( cd "$RENDER_SCRIPTS" && "$PY" -B -c 'import sys, plan_model
print(plan_model.review_sha256(open(sys.argv[1], encoding="utf-8").read()))' "$1" ) | tr -d '\r'; }
# add_review_line <spec> <line> — the line as the last line of the title blockquote.
add_review_line() {
  "$PY" -c 'import sys
p, line = sys.argv[1:3]; t = open(p, encoding="utf-8").read()
open(p, "w", encoding="utf-8").write(t.replace("> Origin: test\n", "> Origin: test\n" + line + "\n", 1))' "$1" "$2"
}
DONE_H="$(rhash "$TRIG/done.md")"
add_review_line "$TRIG/done.md" "> Review: run 3 · 0 findings — 0 applied, 0 declined, 0 open · spec $DONE_H · done.review.md"
cp "$TRIG/done.md" "$TRIG/done-before.md"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/done.md" --unattended
assert_exit 0 "review-trigger (AC3): a reviewed spec exits 0 whatever the criteria say"
assert_eq "review: done — run 3 at $DONE_H" "$output" "review-trigger (AC3): names the run and the hash it reviewed"
assert_files_identical "$TRIG/done-before.md" "$TRIG/done.md" "review-trigger (AC3): a reviewed spec is not written"

trigger_spec "$TRIG/body-quote.md" "src/a/x.py" "> Review: run 1 · 0 findings — 0 applied, 0 declined, 0 open · x.review.md"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/body-quote.md" --unattended
assert_eq "review: required — unattended run" "$output" "review-trigger: a Review line quoted in the body is no run — only the title blockquote's counts"
trigger_spec "$TRIG/unattended.md" "src/a/x.py"
cp "$TRIG/unattended.md" "$TRIG/unattended-before.md"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/unattended.md" --unattended
assert_exit 1 "review-trigger (AC5): --unattended requires a review for a spec that otherwise skips"
assert_eq "review: required — unattended run" "$output" "review-trigger (AC5): names the unattended criterion"
assert_files_identical "$TRIG/unattended-before.md" "$TRIG/unattended.md" "review-trigger: a required review writes nothing"

trigger_spec "$TRIG/sysdesign.md" "src/a/x.py" "## System design

A box."
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/sysdesign.md"
assert_exit 1 "review-trigger (AC8): a ## System design heading requires a review"
assert_eq "review: required — from /system-design-planning" "$output" "review-trigger (AC8): names the planner criterion"
for section in "Interfaces" "Data models" "Component contracts"; do
  trigger_spec "$TRIG/contract.md" "src/a/x.py" "## $section

- a thing"
  run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/contract.md"
  assert_exit 1 "review-trigger (AC8): a non-empty ## $section requires a review"
  assert_eq "review: required — contract change: § $section" "$output" "review-trigger (AC8): names § $section"
done
trigger_spec "$TRIG/empty-section.md" "src/a/x.py" "## Interfaces

"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/empty-section.md"
assert_exit 0 "review-trigger (AC8): an empty ## Interfaces section is no contract change"
trigger_spec "$TRIG/fenced.md" "src/a/x.py" '```markdown
## Interfaces

- an example
```'
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/fenced.md"
assert_exit 0 "review-trigger (AC8): a fenced ## Interfaces example is no section"

trigger_spec "$TRIG/two.md" "src/a/**" "## Build Order

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | One | x | \`src/a/x.py\` | — | 1 | \`make\` | 1 file |
| 2 | Two | y | \`src/a/y.py\` | 1 | 2 | \`make\` | 1 file |"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/two.md" --unattended
assert_exit 1 "review-trigger (AC1): two slices require a review"
assert_eq "review: required — unattended run, 2 slices" "$output" "review-trigger (AC1): names every criterion that holds, in table order"

trigger_spec "$TRIG/skipped-grows.md" "src/a/x.py"
"$PY" -B "$SLICE" review-trigger --spec "$TRIG/skipped-grows.md" >/dev/null
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/skipped-grows.md" --unattended
assert_exit 1 "review-trigger: a skip line never stands for a review once a criterion holds"
assert_eq "review: required — unattended run" "$output" "review-trigger: a skipped spec that now meets a criterion is required"

trigger_spec "$TRIG/ragged.md" "src/a/x.py" "## Build Order

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | One |"
cp "$TRIG/ragged.md" "$TRIG/ragged-before.md"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/ragged.md"
assert_exit 2 "review-trigger: a malformed Build Order exits 2"
assert_contains "$output" "ragged.md: Build Order row has 2 cells, header has 8" "review-trigger: names the malformed table as validate does"
assert_files_identical "$TRIG/ragged-before.md" "$TRIG/ragged.md" "review-trigger: a malformed spec is not written"
printf '# Spec: no frontmatter\n' > "$TRIG/nofm.md"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/nofm.md"
assert_exit 2 "review-trigger: a spec with no frontmatter and no Build Order exits 2"
assert_contains "$output" "no frontmatter block found" "review-trigger: names the missing frontmatter"
assert_eq "" "$(find "$(dirname "$SR_SCRIPTS")" -name __pycache__)" "review-trigger: importing spec_review writes no bytecode"

printf '\n--- review status in the gate: not run, stale, fresh (specs/spec-review-trigger.md AC4, AC14, AC15) ---\n'
# AC14: a not-run line is never done. With a criterion holding the trigger
# requires a review; with none it keeps the line and skips.
trigger_spec "$TRIG/nr-req.md" "src/a/x.py"
add_review_line "$TRIG/nr-req.md" "> Review: run 2 · not run — no dispatch · spec $(rhash "$TRIG/nr-req.md") · nr-req.review.md"
cp "$TRIG/nr-req.md" "$TRIG/nr-req-before.md"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/nr-req.md" --unattended
assert_exit 1 "review-trigger (AC14): a not-run line with a criterion holding exits 1"
assert_eq "review: required — unattended run, run 2 did not run" "$output" "review-trigger (AC14): names the criteria, then the run that did not run"
assert_files_identical "$TRIG/nr-req-before.md" "$TRIG/nr-req.md" "review-trigger (AC14): a required review writes nothing over the not-run line"
trigger_spec "$TRIG/nr-skip.md" "src/a/x.py"
add_review_line "$TRIG/nr-skip.md" "> Review: run 2 · not run — no dispatch · spec $(rhash "$TRIG/nr-skip.md") · nr-skip.review.md"
cp "$TRIG/nr-skip.md" "$TRIG/nr-skip-before.md"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/nr-skip.md"
assert_exit 0 "review-trigger (AC14): a not-run line on a spec that needs no review exits 0"
assert_eq "review: skipped — $SKIP_REASON (run 2 did not run)" "$output" "review-trigger (AC14): skips, naming the run that did not run"
assert_files_identical "$TRIG/nr-skip-before.md" "$TRIG/nr-skip.md" "review-trigger (AC14): keeps the not-run line byte for byte and writes no skip line"
"$PY" -c 'import sys
p = sys.argv[1]; t = open(p, encoding="utf-8").read()
open(p, "w", encoding="utf-8").write(t + "| RV2 | Spec review run 2 did not run: no dispatch | A) run it again, B) build without a review | open | the review is not run |\n")' "$TRIG/nr-skip.md"
run "$PY" -B "$SLICE" readiness --spec "$TRIG/nr-skip.md"
assert_exit 1 "readiness (§ Edge Cases): the open RV row of a not-run review still blocks a spec that needs no review"
assert_eq "not ready: RV2" "$output" "readiness (§ Edge Cases): names the RV row and no review missing"
"$PY" -c 'import sys
p = sys.argv[1]; t = open(p, encoding="utf-8").read()
open(p, "w", encoding="utf-8").write(t.replace("A) run it again, B) build without a review | open |", "A | user |"))' "$TRIG/nr-skip.md"
run "$PY" -B "$SLICE" readiness --spec "$TRIG/nr-skip.md"
assert_exit 0 "readiness (§ Edge Cases): once the RV row is settled a spec that needs no review is ready"

# AC15: a review of an earlier version is labelled attended and refused unattended.
trigger_spec "$TRIG/stale.md" "src/a/x.py" "## Interfaces

- one"
STALE_H="$(rhash "$TRIG/stale.md")"
add_review_line "$TRIG/stale.md" "> Review: run 1 · 2 findings — 2 applied, 0 declined, 0 open · spec 0123456789ab · stale.review.md"
cp "$TRIG/stale.md" "$TRIG/stale-before.md"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/stale.md"
assert_exit 0 "review-trigger (AC15): a review of an earlier version exits 0 attended"
assert_eq "review: done — run 1, of an earlier version: reviewed 0123456789ab, spec now $STALE_H" "$output" \
  "review-trigger (AC15): names both hashes"
assert_files_identical "$TRIG/stale-before.md" "$TRIG/stale.md" "review-trigger (AC15): writes nothing"
run "$PY" -B "$SLICE" readiness --spec "$TRIG/stale.md"
assert_exit 0 "readiness (AC15): an attended run passes on a review of an earlier version"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/stale.md" --unattended
assert_exit 1 "review-trigger (AC15): an unattended run refuses a review of an earlier version"
assert_eq "review: required — unattended run, contract change: § Interfaces, run 1 reviewed an earlier version: reviewed 0123456789ab, spec now $STALE_H" \
  "$output" "review-trigger (AC15): the unattended refusal names both hashes"
run "$PY" -B "$SLICE" readiness --spec "$TRIG/stale.md" --unattended
assert_exit 1 "readiness (AC15): --unattended refuses a review of an earlier version"
assert_eq "not ready: review stale" "$output" "readiness (AC15): names review stale"

# AC16: a waived line passes attended and never unattended.
trigger_spec "$TRIG/waived.md" "src/a/x.py" "## Interfaces

- one"
WV_H="$(rhash "$TRIG/waived.md")"
add_review_line "$TRIG/waived.md" "> Review: run 2 · waived — ship it · not run — no dispatch · spec $WV_H · waived.review.md"
cp "$TRIG/waived.md" "$TRIG/waived-before.md"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/waived.md"
assert_exit 0 "review-trigger (AC16): a waived line passes attended"
assert_eq "review: waived — run 2 did not run; owner waiver: ship it" "$output" "review-trigger (AC16): names the run and the owner's words"
assert_files_identical "$TRIG/waived-before.md" "$TRIG/waived.md" "review-trigger (AC16): writes nothing"
run "$PY" -B "$SLICE" readiness --spec "$TRIG/waived.md"
assert_exit 0 "readiness (AC16): a waiver satisfies an attended run"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/waived.md" --unattended
assert_exit 1 "review-trigger (AC16): an unattended run takes no waiver"
assert_eq "review: required — unattended run, contract change: § Interfaces, run 2 did not run (a waiver does not count unattended)" \
  "$output" "review-trigger (AC16): the unattended refusal names the waiver"
run "$PY" -B "$SLICE" readiness --spec "$TRIG/waived.md" --unattended
assert_eq "not ready: review missing" "$output" "readiness (AC16): an unattended run names review missing for a waiver"
"$PY" -c 'import sys
p = sys.argv[1]; t = open(p, encoding="utf-8").read()
open(p, "w", encoding="utf-8").write(t.replace("It works.", "It works, changed after the waiver."))' "$TRIG/waived.md"
WV_NOW="$(rhash "$TRIG/waived.md")"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/waived.md"
assert_exit 0 "review-trigger (D9): a waiver of an earlier version still passes attended"
assert_eq "review: waived — run 2 did not run; owner waiver: ship it; waived for an earlier version: reviewed $WV_H, spec now $WV_NOW" \
  "$output" "review-trigger (D9): a waiver of an earlier version names both hashes"

# A line recorded before the hash existed counts as a review of an unrecorded version.
trigger_spec "$TRIG/legacy.md" "src/a/x.py" "## Interfaces

- one"
LEGACY_H="$(rhash "$TRIG/legacy.md")"
add_review_line "$TRIG/legacy.md" "> Review: run 1 · 0 findings — 0 applied, 0 declined, 0 open · legacy.review.md"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/legacy.md"
assert_exit 0 "review-trigger: a line with no hash passes attended"
assert_eq "review: done — run 1, of an earlier version: reviewed version not recorded, spec now $LEGACY_H" "$output" \
  "review-trigger: a line with no hash reads reviewed version not recorded"
run "$PY" -B "$SLICE" readiness --spec "$TRIG/legacy.md" --unattended
assert_eq "not ready: review stale" "$output" "readiness: an unattended run refuses a line with no hash as review stale"

# AC15, end to end: record a review that ran, then rewrite § Build Order and its
# fence as /slice does and settle the RV row — the review stays fresh.
SRX="$(fixture_repo)"
printf 'x\n' > "$SRX/seed.txt"
git -C "$SRX" add -A && git -C "$SRX" commit -q -m init
mkdir -p "$SRX/specs"
trigger_spec "$SRX/specs/e.md" "src/a/x.py" "## Interfaces

- one

## Build Order

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | One | x | \`src/a/x.py\` | — | 1 | \`make\` | 1 file |"
SRX_BEGIN="$(cd "$SRX" && "$PY" -B "$SR_SCRIPTS/spec_review.py" begin specs/e.md)"
# The skill writes the finding's open row after begin, as /spec-review does.
"$PY" -c 'import sys
p = sys.argv[1]; t = open(p, encoding="utf-8").read()
open(p, "w", encoding="utf-8").write(t.rstrip("\n") + "\n| RV1-1 | reword it | A) reword, B) keep | open | — |\n")' "$SRX/specs/e.md"
SRX_NONCE="$(printf '%s\n' "$SRX_BEGIN" | awk '/^review-nonce: /{print $2}' | tr -d '\r')"
{
  printf 'review-nonce: %s\n' "$SRX_NONCE"
  printf 'What this proposes: a fixture.\nHow the existing system works, per this spec: one file.\n'
  printf 'comprehension: none\nzoom-out: none\nreadiness: none\ndesign: 1 finding\n\n'
  printf '1. [NITPICK | confidence: 50 | autofix_class: advisory | owner: agent] specs/e.md:1 — wording (lens: design)\n  failure: a reader pauses\n'
} > "$SRX/output.md"
"$PY" -c 'import json, sys
d, nonce = sys.argv[1:3]
with open(d + "/transcript.jsonl", "w") as fh:
    fh.write(json.dumps({"type": "user", "message": {"content": "Review this spec. review-nonce: " + nonce}}) + "\n")
    fh.write(json.dumps({"type": "assistant", "message": {"content": [{"type": "text", "text": open(d + "/output.md", encoding="utf-8").read()}]}}) + "\n")
json.dump({"review": {"dispatch": "dispatched", "passes": [{"agent": "general-purpose", "dispatch_id": "agent-1",
           "transcript": d + "/transcript.jsonl", "output": d + "/output.md"}]},
           "answers": [{"finding": 1, "answer": "open"}]}, open(d + "/outcome.json", "w"))' "$SRX" "$SRX_NONCE"
# An applied finding edits the spec before record runs.
sed -i 's/^It works\.$/It works, as the finding asked./' "$SRX/specs/e.md"
run bash -c "cd '$SRX' && '$PY' -B '$SR_SCRIPTS/spec_review.py' record specs/e.md --outcome '$SRX/outcome.json'"
assert_exit 0 "review status (AC15): record writes the run line"
SRX_H="$(rhash "$SRX/specs/e.md")"
"$PY" -c 'import sys
p = sys.argv[1]; t = open(p, encoding="utf-8").read()
t = t.replace("| 1 | One | x |", "| 1 | One, resliced | x |")
t = t.replace("\n## Decisions\n", "\nBuild prompt:\n\n```\nInvoke `/build` for `specs/e.md`.\n```\n\n## Decisions\n")
t = t.replace("| RV1-1 | reword it | A) reword, B) keep | open |", "| RV1-1 | reword it | A | user |")
open(p, "w", encoding="utf-8").write(t)' "$SRX/specs/e.md"
assert_file_contains "$SRX/specs/e.md" "| 1 | One, resliced | x |" "review status (AC15): § Build Order was rewritten"
assert_file_contains "$SRX/specs/e.md" "| RV1-1 | reword it | A | user |" "review status (AC15): the RV row was settled"
run "$PY" -B "$SLICE" review-trigger --spec "$SRX/specs/e.md" --unattended
assert_exit 0 "review status (AC15): the re-sliced spec's review is still done"
assert_eq "review: done — run 1 at $SRX_H" "$output" "review status (AC15): done at the hash record took"
run "$PY" -B "$SLICE" readiness --spec "$SRX/specs/e.md" --unattended
assert_exit 0 "review status (AC15): readiness --unattended passes after the re-slice and the settled row"
assert_eq "" "$output" "review status (AC15): readiness names no review id"
assert_file_not_matches "$SLICE" 'REVIEW_RUN_RE' "review status (D19): slice.py holds no Review line grammar of its own"

printf '\n--- review-trigger: components and shared scripts (specs/spec-review-trigger.md § Components, § Shared scripts) ---\n'
# Run from the empty fixture directory: in this repository other skills import
# slice's scripts, which would add a contract criterion to the component checks.
trigger_spec "$TRIG/one-comp.md" ".agents/skills/slice/**
tests/test-slice.sh"
run bash -c "cd '$TRIG' && '$PY' -B '$SLICE' review-trigger --spec one-comp.md"
assert_exit 0 "components (AC6): a skill and the test that covers it are one component"
trigger_spec "$TRIG/two-comp.md" ".agents/skills/slice/**
.agents/skills/plan/SKILL.md"
run bash -c "cd '$TRIG' && '$PY' -B '$SLICE' review-trigger --spec two-comp.md"
assert_exit 1 "components (AC6): two skills are two components"
assert_eq "review: required — surfaces span 2 components: plan, slice" "$output" "components (AC6): names the count and the components"
trigger_spec "$TRIG/root-files.md" "README.md
specs/x.md
tasks/todo.md
docs/a.md
test/b.sh
hooks/a.sh
hooks/b.sh"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/root-files.md"
assert_exit 0 "components: root files and tests/specs/tasks/docs paths belong to no component"
trigger_spec "$TRIG/container.md" "src/main.py
src/a/x.py"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/container.md"
assert_eq "review: required — surfaces span 2 components: a, src" "$output" "components: a file directly in a container belongs to the container"
trigger_spec "$TRIG/slices.md" "src/**" "## Build Order

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | One | x | \`src/a/x.py\` | — | 1 | \`make\` | 1 file |
| 2 | Two | y | \`src/b/y.py\`, \`tests/b.sh\` | 1 | 2 | \`make\` | 1 file |"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/slices.md"
assert_eq "review: required — 2 slices, surfaces span 2 components: a, b" "$output" "components: every Surface cell of § Build Order is read"

# A fixture tree: skill `a` imports `b` through the cross-skill idiom, `b`
# imports only itself, `c` has no SKILL.md.
TREE="$(fixture_dir)"
mkdir -p "$TREE/.agents/skills/a/scripts" "$TREE/.agents/skills/b/scripts" "$TREE/.agents/skills/c/scripts"
: > "$TREE/.agents/skills/a/SKILL.md"; : > "$TREE/.agents/skills/b/SKILL.md"
printf 'import os\nB = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "b", "scripts")\n' > "$TREE/.agents/skills/a/scripts/a.py"
printf 'import os\nSELF = os.path.join(os.path.dirname(__file__), "..", "..", "b", "scripts")\nC = os.path.join(HERE, "..", "c", "scripts")\n' > "$TREE/.agents/skills/b/scripts/b.py"
printf 'x = 1\n' > "$TREE/.agents/skills/c/scripts/c.py"
trigger_spec "$TREE/glob.md" ".agents/skills/*/SKILL.md"
run bash -c "cd '$TREE' && '$PY' -B '$SLICE' review-trigger --spec glob.md"
assert_eq "review: required — surfaces span 2 components: a, b" "$output" "components: a glob before the component segment counts each skill directory it matches"
trigger_spec "$TREE/shared.md" ".agents/skills/b/scripts/b.py"
run bash -c "cd '$TREE' && '$PY' -B '$SLICE' review-trigger --spec shared.md"
assert_exit 1 "shared scripts (AC7): a Surface script another skill imports requires a review"
assert_eq "review: required — contract change: .agents/skills/b/scripts/b.py imported by a" "$output" "shared scripts (AC7): names the path and its importer, never the skill itself"
trigger_spec "$TREE/unshared.md" ".agents/skills/a/scripts/a.py"
run bash -c "cd '$TREE' && '$PY' -B '$SLICE' review-trigger --spec unshared.md"
assert_exit 0 "shared scripts (AC7): a script no other skill imports is no contract change"
trigger_spec "$TREE/odd-idiom.md" ".agents/skills/c/scripts/c.py"
run bash -c "cd '$TREE' && '$PY' -B '$SLICE' review-trigger --spec odd-idiom.md"
assert_exit 0 "shared scripts: only the os.path.join(<dir>, \"..\", \"..\", <x>, \"scripts\") idiom counts"
trigger_spec "$TRIG/registry.md" ".agents/skills/task-registry/scripts/registry/globs.py"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/registry.md"
assert_exit 1 "shared scripts (AC7): task-registry's scripts, which slice.py imports, require a review"
assert_contains "$output" "contract change: .agents/skills/task-registry/scripts/registry/globs.py imported by " "shared scripts (AC7): names the shared path"
assert_true "shared scripts (AC7): slice is among the importers" grep -qE 'imported by (.*, )?slice(,|$)' <<<"$output"
trigger_spec "$TREE/shared-glob.md" ".agents/skills/b/**"
run bash -c "cd '$TREE' && '$PY' -B '$SLICE' review-trigger --spec shared-glob.md"
assert_eq "review: required — contract change: .agents/skills/b/** imported by a" "$output" "shared scripts (AC7): a skill-wide glob reaches the shared scripts too"
trigger_spec "$TREE/dir-form.md" ".agents/skills/b/
.agents/skills/b/SKILL.md"
run bash -c "cd '$TREE' && '$PY' -B '$SLICE' review-trigger --spec dir-form.md"
assert_eq "review: required — contract change: .agents/skills/b/ imported by a" "$output" "components: a directory-form path is its skill, not a file of the container"
trigger_spec "$TRIG/root-dir.md" "hooks/
hooks/a.sh"
run "$PY" -B "$SLICE" review-trigger --spec "$TRIG/root-dir.md"
assert_exit 0 "components: a top-level directory and a file under it are one component"

printf '\n--- primitives: the skill-script tests keep no private harness (specs/test-suite-aposd.md AC 13) ---\n'
# The fourteen skill-script files say what they check and let tests/lib.sh own
# the how. The suite-wide rules (counter arithmetic, present/gone, PATH,
# interpreter environment, temp directory, repository init, artefact header) are swept
# once, over every file, in tests/test-lib.sh § invariants; this one keeps the
# private-helper names these files used to define, and the check that each names
# its artefact. The pattern is written with a one-character class so this file
# never matches its own source, and the positive control is built from split
# strings for the same reason.
SKILL_SCRIPT_FILES=(
  tests/test-slice.sh tests/test-plan-render.sh tests/test-agent-policy.sh
  tests/test-visual-render.sh tests/test-recap-page.sh tests/test-html-presentation.sh
  tests/test-e2e-evidence.sh tests/test-eval-skill.sh tests/test-diagram-skill.sh
  tests/test-design-stack-brief.sh tests/test-design-stack-catalog.sh
  tests/test-design-stack-evidence.sh tests/test-design-stack-install.sh
  tests/test-design-stack-video.sh
)
PRIM_CONTROL="$(fixture_dir)/forms.txt"
{
  printf '%s%s\n' 'tr' 'ap cleanup EXIT'
  printf '%s%s\n' 'new_fi' 'xture() { :; }'
  printf '%s%s\n' 'fixture_re' 'po() { :; }'
  printf '%s%s\n' 'run_ch' 'eck() { :; }'
} > "$PRIM_CONTROL"
assert_sweep_empty "primitives: no private cleanup, fixture, repo or run helper in a skill-script test" "$PRIM_CONTROL" -- \
  grep -nE '(^[[:space:]]*tr[a]p [^ ]|^(cleanup|new_fixtur[e]|new_rep[o]|pyre[g]|fixture_rep[o]|fixture_di[r]|assert_exi[t]|ru[n])\(\)|^run_[a-z_]+\(\))' -- \
  "${SKILL_SCRIPT_FILES[@]}"
DECLARED_BY="$(bash tests/affected.sh --declared "${SKILL_SCRIPT_FILES[@]}")"
for f in "${SKILL_SCRIPT_FILES[@]}"; do
  assert_contains $'\n'"$DECLARED_BY" $'\n'"$f " "primitives: $f names the artefact it covers through under_test"
done

finish
