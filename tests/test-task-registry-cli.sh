#!/bin/bash
# tests/test-task-registry-cli.sh — contract tests for the provider-agnostic task registry:
# the one-shot migration and the CLI surface.
#
# One of the contract files of the provider-agnostic task registry, split from the
# former tests/test-task-registry.sh at its section seams (specs/test-suite-aposd.md
# D4). Every piece declares the same artefact path, so tests/affected.sh selects all of
# them on a change under the registry. Each section is a case:
# TEST_CASE='<glob>' bash tests/test-task-registry-cli.sh runs only the cases whose name matches.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
py_module .agents/skills/task-registry/scripts SCRIPTS
CLI="$SCRIPTS/task-registry.py"

PY="$TEST_PYTHON"   # resolved once in tests/lib.sh

# A project directory with the layout every scenario expects; registry_repo
# is the same inside a git repository, for scenarios that resolve their
# repository from `origin`.
registry_project() {
  local d
  d="$(fixture_dir)"
  mkdir -p "$d/tasks" "$d/specs" "$d/docs"
  printf '%s' "$d"
}
registry_repo() {
  local d
  d="$(fixture_repo)"
  mkdir -p "$d/tasks" "$d/specs" "$d/docs"
  printf '%s' "$d"
}

# Run the CLI the way a skill does.
reg() { "$PY" "$CLI" "$@"; }

# --- shared fixture content --------------------------------------------------
# The seed lives under tests/fixtures/task-registry/; these helpers only place it.

write_index() {
  fixture_copy task-registry/todo.md "$1/tasks/todo.md"
}

# The shared GitHub config plus the `[status]` stanza this file adds to it.
write_github_config() {
  fixture_copy task-registry/task-tracking-status.md "$1/docs/task-tracking.md"
}

# The gh mock first on PATH, with the shared labels and issues. The issue list
# also returns pull requests, marked by a `pull_request` key -- #45 is one,
# carrying a managed block so that a provider that fails to drop it would
# surface a fourth task.
install_gh_mock() {
  local d="$1"
  mkdir -p "$d/bin" "$d/ghdata"
  fixture_copy task-registry/gh "$d/bin/gh"
  chmod +x "$d/bin/gh"
  fixture_copy task-registry/labels.json "$d/ghdata/labels.json"
  fixture_copy task-registry/issues.json "$d/ghdata/issues.json"
  fixture_copy task-registry/issue-42.json "$d/ghdata/issue-42.json"
  fixture_copy task-registry/next-number "$d/ghdata/next-number"
}

git_init_github_remote() {
  git -C "$1" remote add origin https://github.com/fixture-owner/fixture-repo.git
}

# The GitHub fixture of test-task-registry-providers.sh § 7: the index, the GitHub
# configuration, the gh mock and a remote.
F_GH="$(registry_repo)"
write_index "$F_GH"
write_github_config "$F_GH"
install_gh_mock "$F_GH"
git_init_github_remote "$F_GH"
# A local row deliberately sharing issue #44's title, with a different id and no
# link: if anything ever matches on title, this row silently disappears.
printf -- '- [ ] Decide on dither strategy <!-- task-id: local.dither-note --> — different task, same words\n' \
  >> "$F_GH/tasks/todo.md"

# =============================================================================
# 10. Migration — an ascii_video_pipeline-shaped repository
#
# The migration moved out of the skill in Cut 1 (specs/workflow-routing.md) and
# is now `scripts/migrate-task-registry.py`. These assertions are deliberately
# the same ones the subcommand had: a remedy that is documented but never
# exercised is not a remedy, and the one-shot has to keep behaving identically
# for the projects the retired command was the only answer for.
# =============================================================================
if begin_case "10. Migration"; then
MIGRATE="$REPO/scripts/migrate-task-registry.py"

# The subcommand is gone, and it fails as an unknown command rather than as a
# broken import — a project that scripted it learns that from the CLI.
mig_retired="$(reg migrate --repo "$REPO" 2>&1)"
mig_retired_code=$?
assert_eq "2" "$mig_retired_code" "Migrate: the retired subcommand exits 2 as unknown"
assert_contains "$mig_retired" "invalid choice: 'migrate'" \
  "Migrate: argparse refuses migrate by name"

# The Cut 2 precondition: `registry/index.py` and `registry/reconcile.py` are
# deleted one phase from now, so a one-shot that imported them would break the
# moment Cut 2 lands.
#
# Two guards, because neither alone is enough. The static one uses POSIX
# [[:space:]] rather than \s -- \s is a GNU extension that degrades to a literal
# 's' under BSD grep, which would make this pass by matching nothing, on exactly
# the runners least likely to be watched. The dynamic one is the real proof: a
# lazy importlib call inside a function body evades any import-line grep.
mig_import_lines="$(grep -cE "^[[:space:]]*(from|import)[[:space:]]" "$MIGRATE")"
if [ "$mig_import_lines" -gt 0 ]; then
  pass "Migrate: the import-line pattern matches this grep (found $mig_import_lines lines)"
else
  fail "Migrate: the import-line pattern matched nothing -- the guard below is vacuous here"
fi
mig_imports="$(grep -nE "^[[:space:]]*(from|import)[[:space:]]" "$MIGRATE" | grep -E "registry|skills" || true)"
assert_eq "" "$mig_imports" \
  "Migrate: the one-shot imports nothing from the skill (offenders: ${mig_imports:-none})"

# Execution beats inspection: run it against a tree with both Cut 2 casualties
# actually deleted. This is the assertion the todo row's wording claims.
F_CUT2="$(registry_project)"
mkdir -p "$F_CUT2/skillcopy"
cp -R "$SCRIPTS/." "$F_CUT2/skillcopy/"
rm -f "$F_CUT2/skillcopy/registry/index.py" "$F_CUT2/skillcopy/registry/reconcile.py" \
      "$F_CUT2/skillcopy/registry/upsert.py"
printf '# Plan\n\n- [ ] Survives the cut\n' > "$F_CUT2/tasks/todo.md"
cut2_out="$(PYTHONPATH="$F_CUT2/skillcopy" "$PY" "$MIGRATE" --repo "$F_CUT2" 2>&1)"
cut2_code=$?
assert_eq "0" "$cut2_code" \
  "Migrate: the one-shot still runs with index.py, reconcile.py and upsert.py deleted"
assert_contains "$cut2_out" "rows scanned:        1" \
  "Migrate: and still parses rows without the module it used to import them from"
F_MIG="$(registry_project)"
mkdir -p "$F_MIG/specs/pending" "$F_MIG/specs/completed"
cat > "$F_MIG/tasks/todo.md" <<'EOF'
# Task Plan

## Plan: Still-motion animation
> Spec: specs/completed/still-motion.md

[x] TDD: living texture flow -> impl
[x] TDD: zoom path agreement -> impl
[x] TDD: blur knob parameters -> impl
[ ] TDD: parametrize move intensity -> left open when the plan closed

## Session Summary — 2026-08-13
- Completed: 3 tasks
- Pending: 1

## Plan: Recipe morphs
> Spec: specs/pending/morph-recipes.md

- [ ] Morph live grid recipe — ship the live grid morph
    through the existing renderer
- [ ] Colour LUT loader — palette mapping for 8-bit sources
- [!] Verify nightly render deploy — smoke the rollout after each release
- [ ] Decide dither strategy — pick one before the next recipe lands

## Plan: Pre-convert effects
> Spec: specs/pending/pre-convert-effects.md

- [ ] Wire pre-convert effects — replaced by the stage pipeline
EOF
cat > "$F_MIG/tasks/backlog.md" <<'EOF'
# Backlog

- [ ] Phase 2 — colour management
- [ ] Phase 3 — batch renders
EOF
printf '# Morph recipes\n\nactive spec\n' > "$F_MIG/specs/pending/morph-recipes.md"
printf '# Pre-convert effects\n\n> Superseded by: specs/pending/stage-pipeline.md\n' \
  > "$F_MIG/specs/pending/pre-convert-effects.md"
printf '# Still motion\n\nshipped\n' > "$F_MIG/specs/completed/still-motion.md"
printf '# Orphaned plan\n\nnothing points here\n' > "$F_MIG/specs/pending/orphaned-plan.md"

mig_before="$(cd "$F_MIG" && find . -type f | sort)"
todo_before_mig="$(cat "$F_MIG/tasks/todo.md")"
mig_dry="$("$PY" "$MIGRATE" --repo "$F_MIG" 2>&1)"
mig_dry_code=$?
mig_after_dry="$(cd "$F_MIG" && find . -type f | sort)"
assert_eq "0" "$mig_dry_code" "Migrate: the dry run exits 0"
assert_contains "$mig_dry" "DRY RUN (nothing written)" "Migrate: dry-run is the default and says so"
assert_eq "$mig_before" "$mig_after_dry" "Migrate: the dry run writes nothing"
assert_eq "$todo_before_mig" "$(cat "$F_MIG/tasks/todo.md")" \
  "Migrate: dry-run preserves every physical continuation line byte-for-byte"
assert_contains "$mig_dry" "completed (history, no external task): 3" \
  "Migrate: the three ticked rows are classified as history"
assert_contains "$mig_dry" "stale (open in a closed plan): 1" \
  "Migrate: a row left open in a closed plan block is stale, not active"
assert_contains "$mig_dry" "superseded:          1" \
  "Migrate: a row whose spec declares itself superseded is classified superseded"
assert_contains "$mig_dry" "proposed external tasks: 2 group(s) covering 5 row(s)" \
  "Migrate: nine checkboxes propose two grouped external tasks, not nine issues"
assert_contains "$mig_dry" "operational" "Migrate: verification work keeps its own kind"
assert_contains "$mig_dry" "recipe-morphs.verify-nightly-render-deploy" \
  "Migrate: the operational row gets a stable id derived from its plan and title"
assert_contains "$mig_dry" "decision" "Migrate: a 'decide ...' row is classified as a decision"
assert_contains "$mig_dry" "spec=specs/pending/morph-recipes.md" \
  "Migrate: rows are linked to the spec that governs their plan block"
assert_contains "$mig_dry" "tasks/backlog.md: 2 open item(s) left in place" \
  "Migrate: the backlog is reported, not consumed"
assert_contains "$mig_dry" "Nothing here is deleted." "Migrate: the report states the no-deletion rule"
assert_contains "$mig_dry" "kind is inferred from row wording" \
  "Migrate: the heuristic declares itself as a heuristic"

mig_apply="$("$PY" "$MIGRATE" --repo "$F_MIG" --apply 2>&1)"
mig_apply_code=$?
assert_eq "0" "$mig_apply_code" "Migrate: --apply exits 0"
assert_contains "$mig_apply" "minted" "Migrate: --apply reports how many ids it minted"
assert_file_contains "$F_MIG/tasks/todo.md" \
  "- [ ] Morph live grid recipe <!-- task-id: recipe-morphs.morph-live-grid-recipe --> — ship the live grid morph" \
  "Migrate: the id is inserted after the title, leaving the rest of the row untouched"
assert_file_contains "$F_MIG/tasks/todo.md" "    through the existing renderer" \
  "Migrate: applying ids preserves indented legacy continuation detail"
assert_file_contains "$F_MIG/tasks/todo.md" "[x] TDD: living texture flow -> impl" \
  "Migrate: completed history rows are left exactly as they were"
completed_ids="$(grep -c 'TDD: living texture flow -> impl <!-- task-id' "$F_MIG/tasks/todo.md" || true)"
assert_eq "0" "$completed_ids" "Migrate: no id is minted for a completed history row"
assert_file_contains "$F_MIG/tasks/task-registry-migration.md" "# Task Registry Migration Audit" \
  "Migrate: an audit trail is written"
assert_file_contains "$F_MIG/tasks/task-registry-migration.md" "living texture flow" \
  "Migrate: the audit lists completed rows too — nothing is dropped from the record"
assert_file_contains "$F_MIG/tasks/task-registry-migration.md" "## Proposed grouping" \
  "Migrate: the audit records the proposed grouping"

# A BOM on the first physical row is the classic vendored-parser divergence:
# under plain utf-8 it prefixes line 1, the row regex misses, and the row is
# lost without ever being reported. The live index reads utf-8-sig, so the two
# must agree on the same bytes.
F_BOM="$(registry_project)"
printf '\xef\xbb\xbf- [ ] First row\n- [ ] Second row\n' > "$F_BOM/tasks/todo.md"
bom_out="$("$PY" "$MIGRATE" --repo "$F_BOM" 2>&1)"
assert_contains "$bom_out" "rows scanned:        2" \
  "Migrate: a BOM on the first row does not hide it from the one-shot"
bom_live="$(cd "$F_BOM" && "$PY" - <<'EOF'
from registry.index import load_index
print("live-rows=" + str(len(load_index("tasks/todo.md", "tasks/todo.md").rows)))
EOF
)"
assert_contains "$bom_live" "live-rows=2" \
  "Migrate: and the live index agrees on the same bytes"

# The row shape CLAUDE.md prescribes. Splitting it on '->' alone leaves an
# unbalanced backtick in the title, mints a 'tdd-' prefixed id, and breaks every
# blocked-by that names the row by wording. --apply mints ids once, so a wrong
# title is written to a human's file permanently.
F_TDD="$(registry_project)"
printf '# Plan\n\n## Plan: Recovery\n\n- [ ] TDD: `recover active thread` -> impl detail\n- [ ] TDD: `resume` -> more (blocked-by: recover active thread)\n' \
  > "$F_TDD/tasks/todo.md"
tdd_out="$("$PY" "$MIGRATE" --repo "$F_TDD" 2>&1)"
assert_contains "$tdd_out" "recovery.recover-active-thread" \
  "Migrate: a backticked TDD row mints an id from the test name, with no tdd- prefix"
assert_not_contains "$tdd_out" "recovery.tdd-recover-active-thread" \
  "Migrate: the 'TDD:' literal never becomes part of the identity"
assert_contains "$tdd_out" "recover active thread -> recovery.recover-active-thread" \
  "Migrate: a blocked-by naming a TDD row by its wording resolves to the minted id"
assert_not_contains "$tdd_out" 'TDD: `recover active thread$' \
  "Migrate: the title carries no unbalanced backtick"

# The vendored superseded marker must not be wider than reconcile's, or the two
# tools disagree about the same repository.
F_SUP="$(registry_project)"
printf '# Plan\n\n## Plan: Effects\n> Spec: specs/loose.md\n\n- [ ] Row under a loosely-worded spec\n' \
  > "$F_SUP/tasks/todo.md"
printf '# Loose\n\nSuperseded by the stage pipeline (see notes)\n' > "$F_SUP/specs/loose.md"
sup_out="$("$PY" "$MIGRATE" --repo "$F_SUP" 2>&1)"
assert_contains "$sup_out" "superseded:          0" \
  "Migrate: prose mentioning supersession is not a marker -- same rule as reconcile"

id_count_first="$(grep -c 'task-id:' "$F_MIG/tasks/todo.md")"
"$PY" "$MIGRATE" --repo "$F_MIG" --apply >/dev/null 2>&1
id_count_second="$(grep -c 'task-id:' "$F_MIG/tasks/todo.md")"
assert_eq "$id_count_first" "$id_count_second" \
  "Migrate: re-running --apply mints no duplicate ids"

# --- the one-shot's own surface, which section 10's inherited assertions miss -
# A wrong path is a usage error (2); unreadable rows are a content failure (1).
# The sibling CLI splits these deliberately so an unattended caller can retry the
# first and page a human for the second.
F_NOIDX="$(registry_project)"
rm -f "$F_NOIDX/tasks/todo.md"
noidx_out="$("$PY" "$MIGRATE" --repo "$F_NOIDX" 2>&1)"
noidx_code=$?
assert_eq "2" "$noidx_code" "Migrate: a missing index is a usage error, exit 2"
assert_contains "$noidx_out" "no index at tasks/todo.md" \
  "Migrate: the failure names the path it looked for"

badrow_out="$("$PY" "$MIGRATE" --repo "$F_NOIDX" 2>&1)"
printf '# Plan\n\n- [ ] Fine row\n- [?] Bad box\n' > "$F_NOIDX/tasks/todo.md"
badrow_out="$("$PY" "$MIGRATE" --repo "$F_NOIDX" 2>&1)"
badrow_code=$?
assert_eq "1" "$badrow_code" "Migrate: an unreadable row is a content failure, exit 1"
assert_contains "$badrow_out" "unknown status box '[?]' (expected one of:" \
  "Migrate: the malformed-row report says which characters are accepted"

# --repo declares a root, and --apply rewrites files. A path escaping that root
# is refused rather than silently written, matching the confinement the retired
# subcommand inherited from Config.path().
F_ESCM="$(registry_project)"
printf '# Plan\n\n- [ ] Row\n' > "$F_ESCM/tasks/todo.md"
mkdir -p "$F_ESCM/../escape-probe" 2>/dev/null || true
esc_out="$("$PY" "$MIGRATE" --repo "$F_ESCM" --index ../escape-probe/todo.md --apply 2>&1)"
esc_code=$?
assert_eq "2" "$esc_code" "Migrate: a path escaping --repo is refused, exit 2"
assert_contains "$esc_out" "resolves outside" \
  "Migrate: the refusal says the path left the declared root"
rm -rf "$F_ESCM/../escape-probe"

# The path flags are the port's own invention; nothing else exercises them.
F_FLAGS="$(registry_project)"
mkdir -p "$F_FLAGS/plans"
printf '# Plan\n\n## Plan: Alt\n\n- [ ] Row in an alternate index\n' \
  > "$F_FLAGS/plans/work.md"
flags_out="$("$PY" "$MIGRATE" --repo "$F_FLAGS" --index plans/work.md 2>&1)"
flags_code=$?
assert_eq "0" "$flags_code" "Migrate: --index reads an index outside the default path"
assert_contains "$flags_out" "alt.row-in-an-alternate-index" \
  "Migrate: rows from the alternate index are the ones classified"
assert_contains "$flags_out" "rows scanned:        1" \
  "Migrate: and the default tasks/todo.md is not read instead"

# Deliberately NOT asserted: that --spec-dir changes which specs a row links to.
# `SPEC_REFERENCE_RE` hardcodes `specs?/`, so a row can only ever cite a spec
# under `specs/` no matter where --spec-dir points -- the directory governs the
# superseded scan alone. That mismatch is carried verbatim from the retired
# subcommand, where `config.spec_dir` had the same relationship to the same
# regex, so it is pre-existing rather than introduced by the port. Recorded here
# so the next reader does not mistake the gap for coverage.

# An unreadable spec changes how its rows are classified, so it must reach the
# exit code rather than only a stderr warning an unattended run never reads.
if [ "$(id -u)" -eq 0 ]; then
  skip "Migrate: the unreadable-spec case needs an unprivileged user (root ignores permission bits)"
else
  F_BADSPEC="$(registry_project)"
  printf '# Plan\n\n## Plan: Thing\n> Spec: specs/locked.md\n\n- [ ] Row\n' > "$F_BADSPEC/tasks/todo.md"
  printf '# Locked\n\n> Superseded by: specs/other.md\n' > "$F_BADSPEC/specs/locked.md"
  chmod 000 "$F_BADSPEC/specs/locked.md"
  badspec_out="$("$PY" "$MIGRATE" --repo "$F_BADSPEC" 2>&1)"
  badspec_code=$?
  chmod 644 "$F_BADSPEC/specs/locked.md"
  if [ "$badspec_code" = "0" ]; then
    fail "Migrate: an unreadable spec must not report success (exit was 0)"
  else
    pass "Migrate: an unreadable spec fails the run rather than misclassifying silently"
  fi
  assert_contains "$badspec_out" "cannot read" \
    "Migrate: the unreadable spec is named in the report, not just on stderr"
fi

# `missing-id` was a reconcile diagnostic and died with it, so the migration's
# outcome is now read off the index itself: every active row carries a stable id
# and the file still parses clean.
post_mig="$(cd "$F_MIG" && "$PY" - <<'EOF'
from registry.index import load_index

index = load_index("tasks/todo.md", "tasks/todo.md")
active = [row for row in index.rows if row.task.status not in ("done", "dropped")]
print("active=" + str(len(active)))
print("without-id=" + str(len([row for row in active if not row.task.id])))
print("problems=" + str(len(index.problems)))
EOF
)"
assert_not_contains "$post_mig" "active=0" \
  "Migrate: the fixture actually has active rows to check"
assert_contains "$post_mig" "without-id=0" \
  "Migrate: active rows no longer report as missing an id"
assert_contains "$post_mig" "problems=0" \
  "Migrate: the migrated index parses without a malformed row"
fi
end_case

# =============================================================================
# 11. CLI surface — exit codes, dry-run precedence, report file
# =============================================================================
if begin_case "11. CLI surface"; then
F_CLI="$(registry_project)"
write_index "$F_CLI"

bad_cmd_out="$(reg frobnicate --repo "$F_CLI" 2>&1)"
bad_cmd_code=$?
assert_eq "2" "$bad_cmd_code" "CLI: an unknown command is a usage error (exit 2)"
assert_contains "$bad_cmd_out" "invalid choice" "CLI: the usage error names the invalid command"

no_id_out="$(reg show --repo "$F_CLI" 2>&1)"
no_id_code=$?
assert_eq "2" "$no_id_code" "CLI: 'show' without a task id is a usage error"
assert_contains "$no_id_out" "requires a task id" "CLI: the usage error says what is missing"

no_dir_out="$(reg selectors --repo "$F_CLI/nope" 2>&1)"
no_dir_code=$?
assert_eq "2" "$no_dir_code" "CLI: a missing project root is a usage error"
assert_contains "$no_dir_out" "no such directory" "CLI: the usage error names the missing path"

# `--dry-run` beating `--apply` is decided in main() for every gated command,
# so `upsert` pins it for all of them.
dry_wins="$(reg upsert cli.dry --repo "$F_CLI" --title 'Dry run wins' --apply --dry-run 2>&1)"
assert_contains "$dry_wins" "would create" "CLI: --dry-run overrides --apply"

reg selectors --repo "$F_CLI" --report "$F_CLI/report.txt" >/dev/null 2>&1
assert_file_contains "$F_CLI/report.txt" "selectors:" \
  "CLI: --report writes the same output to a file"

for command in doctor selectors; do
  out="$(reg "$command" --repo "$F_CLI" 2>&1)"
  code=$?
  assert_eq "0" "$code" "CLI: '$command' runs clean on a well-formed repository"
done

# --- upsert: a removed link flag and a pre-written feature row -------------
#
# `--parent` and `_seeded_from_row` had no caller left: the feature row a
# caller pre-writes is always `[ ]` with no blockers, so `_sync_index`
# refreshes it in place and needs neither. The flag is an unknown argument now.
parent_flag="$(reg upsert child.of-parent --repo "$(registry_project)" --title 'Child' --parent existing.parent 2>&1)"
parent_flag_code=$?
assert_eq "2" "$parent_flag_code" \
  "upsert --parent: the removed flag is an unknown argument (exit 2)"
assert_contains "$parent_flag" "unrecognized arguments: --parent" \
  "upsert --parent: argparse names the flag it no longer knows"
assert_eq "0" "$(grep -c '_seeded_from_row\|_link_parent_line' "$SCRIPTS/registry/upsert.py")" \
  "upsert: _seeded_from_row and _link_parent_line are gone from upsert.py"

F_PREWRITTEN="$(registry_project)"
cat > "$F_PREWRITTEN/tasks/todo.md" <<'EOF'
# Task Plan

- [ ] Prewritten feature <!-- task-id: plan.prewritten --> — written before it was filed
EOF
prewritten_run1="$(reg upsert plan.prewritten --repo "$F_PREWRITTEN" --title 'Prewritten feature' --summary 'written before it was filed' --apply 2>&1)"
assert_contains "$prewritten_run1" "created plan.prewritten" \
  "upsert pre-written row: the first run creates the task"
assert_contains "$prewritten_run1" "row refreshed" \
  "upsert pre-written row: the existing row is refreshed, not appended to"
assert_eq "1" "$(grep -c 'task-id: plan\.prewritten' "$F_PREWRITTEN/tasks/todo.md")" \
  "upsert pre-written row: exactly one row for the id after the first run"
prewritten_run2="$(reg upsert plan.prewritten --repo "$F_PREWRITTEN" --title 'Prewritten feature' --summary 'written before it was filed' --apply 2>&1)"
assert_contains "$prewritten_run2" "updated plan.prewritten" \
  "upsert pre-written row: the second run finds the record the first created"
assert_eq "1" "$(grep -c 'task-id: plan\.prewritten' "$F_PREWRITTEN/tasks/todo.md")" \
  "upsert pre-written row: still exactly one row, never a duplicate"
assert_file_contains "$F_PREWRITTEN/tasks/todo.md" "- [ ] Prewritten feature" \
  "upsert pre-written row: the open box survives the refresh"

# --- upsert: a legacy row with ambiguous '->' delimiters --------------------
#
# A prose arrow in one legacy row refused every upsert against the whole index.
# Such a row is skipped and named instead; every other malformation still refuses.
F_ARROWS="$(registry_project)"
cat > "$F_ARROWS/tasks/todo.md" <<'EOF'
# Task Plan

- [x] TDD: counts go 5 -> 0 and match the proof -> replace the tables
- [ ] Valid row <!-- task-id: plan.valid --> — still publishable
- [ ] One -> two -> three
EOF
arrows_out="$(reg upsert plan.arrows --repo "$F_ARROWS" --title 'Arrows' --summary 'y' --dry-run 2>&1)"
arrows_code=$?
assert_eq "0" "$arrows_code" "upsert ambiguous arrows: the dry run no longer aborts on the index"
assert_contains "$arrows_out" "would create plan.arrows" \
  "upsert ambiguous arrows: the dry run reaches the preview stage"
assert_contains "$arrows_out" "tasks/todo.md:3 — cannot publish legacy row: multiple '->' delimiters are ambiguous" \
  "upsert ambiguous arrows: the first skipped row is named with file:line"
assert_contains "$arrows_out" "tasks/todo.md:5 — cannot publish legacy row: multiple '->' delimiters are ambiguous" \
  "upsert ambiguous arrows: every skipped row is named at once"
printf -- '- [?] Unknown box\n' >> "$F_ARROWS/tasks/todo.md"
arrows_bad="$(reg upsert plan.arrows --repo "$F_ARROWS" --title 'Arrows' --summary 'y' --dry-run 2>&1)"
arrows_bad_code=$?
assert_eq "1" "$arrows_bad_code" "upsert ambiguous arrows: any other malformation still refuses"
assert_contains "$arrows_bad" "tasks/todo.md:6 — unknown status box '[?]'" \
  "upsert ambiguous arrows: the refusal names the other malformation"
F_ARROWS_ID="$(registry_project)"
printf -- '- [ ] Has id <!-- task-id: plan.arrowed --> a -> b -> c\n' > "$F_ARROWS_ID/tasks/todo.md"
arrows_id_out="$(reg upsert plan.arrows --repo "$F_ARROWS_ID" --title 'Arrows' --dry-run 2>&1)"
assert_eq "1" "$?" "upsert ambiguous arrows: a row carrying a stable ID still refuses"
assert_contains "$arrows_id_out" "refusing to act on a malformed index" \
  "upsert ambiguous arrows: skipping an ID-bearing row could mint a duplicate, so it is refused"

# The writer side: a title quoting the delimiter must not write a row its own
# reader refuses, or filing one such task blocks every later upsert.
F_ARROWS_WRITE="$(registry_project)"
printf '# Task Plan\n' > "$F_ARROWS_WRITE/tasks/todo.md"
reg upsert plan.quoted --repo "$F_ARROWS_WRITE" --provider local --title 'Quote a -> b' \
  --summary 'the x -> y token' --apply >/dev/null 2>&1
assert_file_contains "$F_ARROWS_WRITE/tasks/todo.md" "- [ ] Quote a → b <!-- task-id: plan.quoted --> — the x -> y token" \
  "upsert quoted arrow: the written row carries the title's arrow as '→'"
arrows_next="$(reg upsert plan.next --repo "$F_ARROWS_WRITE" --provider local --title 'Next' --apply 2>&1)"
assert_eq "0" "$?" "upsert quoted arrow: the next upsert after such a row succeeds"
assert_contains "$arrows_next" "created plan.next" \
  "upsert quoted arrow: the next upsert creates its task"
arrows_rerun="$(reg upsert plan.quoted --repo "$F_ARROWS_WRITE" --provider local --title 'Quote a -> b' \
  --summary 'the x -> y token' --apply 2>&1)"
assert_contains "$arrows_rerun" "row refreshed" \
  "upsert quoted arrow: re-filing the quoted title refreshes its row, never appends a second"

# The same writer/reader pair one level out: the reader refuses an unbalanced
# HTML comment anywhere in the row, so a title or summary quoting a comment
# marker must not be written verbatim, or filing it blocks every later upsert.
F_COMMENT_WRITE="$(registry_project)"
printf '# Task Plan\n' > "$F_COMMENT_WRITE/tasks/todo.md"
reg upsert plan.closer --repo "$F_COMMENT_WRITE" --provider local --title 'Quote a --> b' \
  --summary 'opens <!-- here' --apply >/dev/null 2>&1
reg upsert plan.opener --repo "$F_COMMENT_WRITE" --provider local --title 'Quote <!-->' \
  --summary 'closes a --> b' --apply >/dev/null 2>&1
assert_file_contains "$F_COMMENT_WRITE/tasks/todo.md" "- [ ] Quote a --› b <!-- task-id: plan.closer --> — opens ‹!-- here" \
  "upsert quoted comment marker: the written row neutralises the markers in title and summary"
assert_file_contains "$F_COMMENT_WRITE/tasks/todo.md" "- [ ] Quote ‹!--› <!-- task-id: plan.opener --> — closes a --› b" \
  "upsert quoted comment marker: an overlapping '<!-->' leaves no marker behind"
comment_next="$(reg upsert plan.after --repo "$F_COMMENT_WRITE" --provider local --title 'Next' --apply 2>&1)"
assert_eq "0" "$?" "upsert quoted comment marker: the next upsert after such a row succeeds"
assert_contains "$comment_next" "created plan.after" \
  "upsert quoted comment marker: the next upsert creates its task"
comment_rerun="$(reg upsert plan.closer --repo "$F_COMMENT_WRITE" --provider local --title 'Quote a --> b' \
  --summary 'opens <!-- here' --apply 2>&1)"
assert_contains "$comment_rerun" "row refreshed" \
  "upsert quoted comment marker: re-filing the quoted title refreshes its row, never appends a second"
fi
end_case

if begin_case "12. Upsert existing summaries and GitHub creation"; then
F_REFRESH="$(registry_project)"
reg upsert keep.summary --repo "$F_REFRESH" --provider local --title 'Original' --apply >/dev/null
index="$F_REFRESH/tasks/todo.md"
detail="$F_REFRESH/tasks/details/keep.summary.md"
long_summary="$(printf '%140s' x | tr ' ' 's')"
printf '* [ ] Original <!-- task-id: keep.summary --> — %s ([keep.summary](tasks/details/keep.summary.md))\r\n  continuation  spacing\r\n' \
  "$long_summary" > "$index"
cp "$index" "$F_REFRESH/unchanged"
reg upsert keep.summary --repo "$F_REFRESH" --provider local --title 'Original' --apply >/dev/null
cmp -s "$index" "$F_REFRESH/unchanged"
assert_eq "0" "$?" "upsert omitted: unchanged legacy row retains its exact bytes"

refresh_out="$(reg upsert keep.summary --repo "$F_REFRESH" --provider local --title 'Renamed' --apply 2>&1)"
assert_eq "0" "$?" "upsert omitted: changing the title refreshes the existing row"
assert_contains "$refresh_out" "updated keep.summary" "upsert omitted: writes the existing local task"
assert_file_contains "$index" "— $long_summary" "upsert omitted: keeps the full inline summary"
assert_file_contains "$index" "  continuation  spacing" "upsert omitted: retains continuation detail"
assert_file_contains "$detail" "# Renamed" "upsert omitted: updates the provider title"

printf '* [x] Renamed <!-- task-id: keep.summary --> — %s ([keep.summary](tasks/details/keep.summary.md))\n  continuation  spacing\n' \
  "$long_summary" > "$index"
sed -i.bak 's/^- status: open/- status: done/' "$detail"
reg upsert keep.summary --repo "$F_REFRESH" --provider local --title 'Renamed' --apply >/dev/null
assert_file_contains "$index" "- [ ] Renamed" "upsert omitted: reopens the existing row"
assert_file_contains "$index" "— $long_summary" "upsert omitted: reopening retains its summary"
assert_file_contains "$index" "](tasks/details/keep.summary.md)) — " \
  "upsert omitted: reopening uses the same layout as other changes"

reg upsert keep.summary --repo "$F_REFRESH" --provider local --title 'Renamed' --summary 'Replacement' --apply >/dev/null
assert_file_contains "$index" "— Replacement" "upsert explicit: replaces the summary"
assert_eq "0" "$(grep -c 'continuation' "$index")" "upsert explicit: replaces continuation detail"
printf '* [ ] Renamed <!-- task-id: keep.summary --> — Replacement ([keep.summary](tasks/details/keep.summary.md))\r\n' > "$index"
cp "$index" "$F_REFRESH/unchanged"
reg upsert keep.summary --repo "$F_REFRESH" --provider local --title 'Renamed' --summary 'Replacement' --apply >/dev/null
cmp -s "$index" "$F_REFRESH/unchanged"
assert_eq "0" "$?" "upsert explicit: the same index projection retains the original bytes"
reg upsert keep.summary --repo "$F_REFRESH" --provider local --title 'Renamed again' --apply >/dev/null
cp "$index" "$F_REFRESH/omitted"
cp "$F_REFRESH/unchanged" "$index"
reg upsert keep.summary --repo "$F_REFRESH" --provider local --title 'Renamed again' --summary 'Replacement' --apply >/dev/null
cmp -s "$index" "$F_REFRESH/omitted"
assert_eq "0" "$?" "upsert: equivalent changed rows use the same layout"
printf '* [ ] Renamed <!-- task-id: keep.summary --> — Inline ([keep.summary](tasks/details/keep.summary.md))\n  continuation\n' > "$index"
cp "$index" "$F_REFRESH/unchanged"
reg upsert keep.summary --repo "$F_REFRESH" --provider local --title 'Renamed again' --apply >/dev/null
cp "$index" "$F_REFRESH/omitted"
cp "$F_REFRESH/unchanged" "$index"
reg upsert keep.summary --repo "$F_REFRESH" --provider local --title 'Renamed again' --summary 'Inline continuation' --apply >/dev/null
cmp -s "$index" "$F_REFRESH/omitted"
assert_eq "0" "$?" "upsert: equivalent changed rows retain the same continuation layout"
reg upsert keep.summary --repo "$F_REFRESH" --provider local --title 'Renamed again' --summary '' --apply >/dev/null
assert_eq "0" "$(grep -c 'Inline\|continuation' "$index")" "upsert explicit empty: clears the index summary"

printf '# Plan\n' > "$index"
cp "$detail" "$F_REFRESH/detail-before"
preview="$(reg upsert keep.summary --repo "$F_REFRESH" --provider local --title 'Left — Right' --summary 'Kept prose' --dry-run 2>&1)"
assert_eq "1" "$?" "upsert provider-only update: preview refuses an ambiguous title"
apply="$(reg upsert keep.summary --repo "$F_REFRESH" --provider local --title 'Left — Right' --summary 'Kept prose' --apply 2>&1)"
assert_eq "1" "$?" "upsert provider-only update: apply refuses an ambiguous title"
assert_eq "$preview" "$apply" "upsert provider-only update: refuses identically in preview and apply"
assert_eq "# Plan" "$(cat "$index")" "upsert provider-only update: refusal appends no index row"
cmp -s "$detail" "$F_REFRESH/detail-before"
assert_eq "0" "$?" "upsert provider-only update: refusal leaves the provider untouched"
reg upsert keep.summary --repo "$F_REFRESH" --provider local --title 'Left and right' --summary 'Kept prose' --apply >/dev/null
assert_file_contains "$index" "— Kept prose" "upsert provider-only update: a valid projection restores its index row"
reg upsert keep.summary --repo "$F_REFRESH" --provider local --title 'Left and right' --kind bug --apply >/dev/null
sed -i.bak 's/<!-- task-id: keep.summary -->/<!-- task-id: keep.summary --> <!-- task-kind: bug -->/' "$index"
cp "$index" "$F_REFRESH/unchanged-kind"
reg upsert keep.summary --repo "$F_REFRESH" --provider local --title 'Left and right' --apply >/dev/null
cmp -s "$index" "$F_REFRESH/unchanged-kind"
assert_eq "0" "$?" "upsert: a matching legacy kind keeps the unchanged row intact"
reg upsert keep.summary --repo "$F_REFRESH" --provider local --title 'Left and right' --kind feature --apply >/dev/null
assert_eq "0" "$(grep -c 'task-kind:' "$index")" "upsert: a kind change removes the stale legacy marker"
assert_file_contains "$index" "— Kept prose" "upsert: dropping the stale marker retains the summary"

F_PUBLICATION="$(registry_repo)"
write_github_config "$F_PUBLICATION"
install_gh_mock "$F_PUBLICATION"
git_init_github_remote "$F_PUBLICATION"
fixture_github() {
  PATH="$F_PUBLICATION/bin:$PATH" GH_MOCK_DIR="$F_PUBLICATION/ghdata" \
    GH_MOCK_LOG="$F_PUBLICATION/gh.log" GH_CONFIG_DIR="$F_PUBLICATION/gh-config" \
    reg upsert "$@" --repo "$F_PUBLICATION" --provider github
}
index="$F_PUBLICATION/tasks/todo.md"
ref='([#42](https://github.com/fixture-owner/fixture-repo/issues/42))'
printf -- '- [~] Morph live grid recipe <!-- task-id: recipe.morph-live-grid --> — Keep the index prose %s (blocked-by: recipe.color-lut)\n' \
  "$ref" > "$index"
fixture_github recipe.morph-live-grid --title 'Renamed grid' --kind feature --apply --approve >/dev/null
assert_file_contains "$index" "Renamed grid" "upsert GitHub update: renders the changed title"
assert_file_contains "$index" "— Keep the index prose" "upsert GitHub update: preserves the omitted summary"
assert_file_contains "$F_PUBLICATION/gh.log" "PATCH" "upsert GitHub update: updates the existing issue"

"$PY" - "$index" "$ref" <<'PY'
import sys

prefix = " Renamed grid <!-- task-id: recipe.morph-live-grid --> — "
suffix = f" {sys.argv[2]} (blocked-by: recipe.color-lut)"
with open(sys.argv[1], "w", encoding="utf-8") as index:
    index.write("- [~]" + prefix + "s" * (60_000 - len(prefix) - len(suffix)) + suffix + "\n")
PY
cp "$index" "$F_PUBLICATION/before"
: > "$F_PUBLICATION/gh.log"
preview="$(fixture_github recipe.morph-live-grid --title 'A longer grid title' --kind feature --dry-run --approve 2>&1)"
assert_eq "1" "$?" "upsert oversized update: preview refuses"
apply="$(fixture_github recipe.morph-live-grid --title 'A longer grid title' --kind feature --apply --approve 2>&1)"
assert_eq "1" "$?" "upsert oversized update: apply refuses"
assert_eq "$preview" "$apply" "upsert oversized update: preview and apply report the same diagnostic"
assert_contains "$apply" "60000-character publish limit" "upsert oversized update: names the boundary"
assert_contains "$apply" "supply a shorter --summary" "upsert oversized update: names a recovery"
assert_eq "0" "$(grep -Ec 'POST|PATCH|DELETE|PUT' "$F_PUBLICATION/gh.log")" \
  "upsert oversized update: no GitHub write follows refusal"
cmp -s "$index" "$F_PUBLICATION/before"
assert_eq "0" "$?" "upsert oversized update: index is untouched"

tracking="$F_PUBLICATION/docs/task-tracking.md"
sed -i.bak 's/require_write_approval = false/require_write_approval = true/' "$tracking"
fallback_title='A much longer title used to exercise the index limit when approval-gated publication falls back to local'
fallback_preview="$(fixture_github recipe.morph-live-grid --title "$fallback_title" --dry-run 2>&1)"
assert_eq "1" "$?" "upsert oversized fallback: preview refuses"
fallback_apply="$(fixture_github recipe.morph-live-grid --title "$fallback_title" --apply 2>&1)"
assert_eq "1" "$?" "upsert oversized fallback: apply refuses"
assert_eq "$fallback_preview" "$fallback_apply" "upsert oversized fallback: refusal agrees"
assert_file_absent "$F_PUBLICATION/tasks/details/recipe.morph-live-grid.md" \
  "upsert oversized fallback: refusal creates no local detail"
cmp -s "$index" "$F_PUBLICATION/before"
assert_eq "0" "$?" "upsert oversized fallback: index is untouched"

mv "$tracking.bak" "$tracking"
fixture_github recipe.morph-live-grid --title 'A longer grid title' --kind feature --summary 'Shorter summary' --apply --approve >/dev/null
assert_file_contains "$index" "— Shorter summary" "upsert oversized update: explicit replacement can recover"
sed -i.bak 's/require_write_approval = false/require_write_approval = true/' "$tracking"
fallback_apply="$(fixture_github recipe.morph-live-grid --title 'Pending grid title' --apply 2>&1)"
assert_eq "0" "$?" "upsert fallback: refreshes the already-linked task locally"
assert_contains "$fallback_apply" "external publication pending" "upsert fallback: reports pending publication"
assert_file_contains "$index" "$ref — Shorter summary" "upsert fallback: keeps the existing issue link and summary"
mv "$tracking.bak" "$tracking"
printf -- '- [ ] Prewritten <!-- task-id: new.prewritten --> — draft summary\n' >> "$index"
for id in new.fresh new.prewritten; do
  preview="$(fixture_github "$id" --title 'New issue' --summary 'Publication summary' --dry-run --approve 2>&1)"
  assert_contains "$preview" "would create $id" "upsert $id: previews issue creation"
  apply="$(fixture_github "$id" --title 'New issue' --summary 'Publication summary' --apply --approve 2>&1)"
  assert_eq "0" "$?" "upsert $id: creates the new GitHub issue"
  assert_contains "$apply" "created $id" "upsert $id: reports provider creation"
  # A declared GitHub provider is the index (specs/tracker-owned-index.md AC1):
  # the fresh task gets no row, the prewritten one is refreshed with its link.
  rows=1; [ "$id" = new.fresh ] && rows=0
  assert_eq "$rows" "$(grep -Fc "task-id: $id --> — Publication summary ([#" "$index")" \
    "upsert $id: a prewritten row holds the summary and new issue link; a fresh task adds none"
done
assert_eq "2" "$(grep -Ec 'POST .*fixture-repo/issues([[:space:]]|$)' "$F_PUBLICATION/gh.log")" \
  "upsert new issues: one creation each for the fresh and prewritten rows"
fi
end_case

# --- list: one read for open work, wherever the index lives -----------------
# specs/tracker-owned-index.md AC4: under a declared GitHub provider `list`
# prints the open issues as index rows and the pending records; a failed read
# exits 1 and still prints the pending records; under the local provider it
# prints the rows of tasks/todo.md and the plan files.
if begin_case "list: open issues and pending records, or the file rows"; then
L="$(registry_repo)"
write_github_config "$L"
install_gh_mock "$L"
git -C "$L" remote add origin https://github.com/fixture-owner/fixture-repo.git
mkdir -p "$L/tasks/details"
printf '# An unpublished task\n\n<!-- task-registry:begin -->\ntask-id: pending.one\nkind: task\n<!-- task-registry:end -->\n\n- status: open\n' \
  > "$L/tasks/details/pending.one.md"
printf '# A finished record\n\n<!-- task-registry:begin -->\ntask-id: history.one\nkind: task\n<!-- task-registry:end -->\n\n- status: done\n' \
  > "$L/tasks/details/history.one.md"
lreg() { (cd "$L" && PATH="$L/bin:$PATH" GH_MOCK_DIR="$L/ghdata" GH_MOCK_LOG="$L/gh.log" "$@"); }
out="$(lreg reg list --repo "$L" 2>&1)"
assert_eq "0" "$?" "list (AC4): a complete tracker listing exits 0"
assert_contains "$out" "index: tracker (github)" "list (AC4): the index owner is named first"
assert_contains "$out" "Morph live grid recipe" "list (AC4): an open issue is printed as an index row"
assert_contains "$out" "issues/42)" "list (AC4): the row carries the issue link"
assert_not_contains "$out" "Colour LUT loader crashes" "list (AC4): a closed issue is left out by default"
assert_not_contains "$out" "Fix the colour LUT loader" "list (AC4): a pull request is never listed as a task"
assert_contains "$out" "  pending.one — An unpublished task (tasks/details/pending.one.md)" \
  "list (AC4): a pending record is listed under pending:"
assert_not_contains "$out" "history.one" "list (AC4): a done record is history, never listed"
assert_contains "$out" "2 open, 1 pending publication" "list (AC4): the last line counts open and pending tasks"
assert_file_contains "$L/gh.log" "issues?state=open&per_page=100&page=1" "list (R1): the tracker is asked for open issues only"
out="$(lreg reg list --all --repo "$L" 2>&1)"
assert_contains "$out" "Colour LUT loader crashes" "list (AC4): --all lists closed issues too"
out="$(lreg env GH_MOCK_FAIL_READS=1 "$PY" "$CLI" list --repo "$L" 2>&1)"
assert_eq "1" "$?" "list (AC4): a failed tracker read exits 1"
assert_contains "$out" "failed:" "list (AC4): the failure is named"
assert_contains "$out" "pending.one" "list (AC4): the pending records are still printed when the tracker fails"
# A gh that records any call and fails, first on PATH: --offline must never reach it.
mkdir -p "$L/nogh"
printf '#!/bin/sh\necho called >> "%s/nogh/called"\nexit 1\n' "$L" > "$L/nogh/gh" && chmod +x "$L/nogh/gh"
out="$(cd "$L" && PATH="$L/nogh:$PATH" "$PY" "$CLI" list --offline --repo "$L" 2>&1)"
assert_eq "0" "$?" "list --offline: exits 0 without a working gh"
assert_file_absent "$L/nogh/called" "list --offline: never runs gh"
assert_contains "$out" "index: tracker (github)" "list --offline: names the tracker as the index"
assert_contains "$out" "1 pending publication" "list --offline: counts the pending records"
assert_not_contains "$out" "Morph live grid recipe" "list --offline: reads no tracker"

F="$(registry_project)"
write_index "$F"
printf '# Tracking\n\n```ini\n[tracker]\nprovider = local\n```\n' > "$F/docs/task-tracking.md"
mkdir -p "$F/tasks/plans"
printf '## Plan: p\n> Spec: specs/p.md\n- [~] Plan row <!-- task-id: plan.p --> — in progress\n' > "$F/tasks/plans/p.md"
out="$(reg list --repo "$F" 2>&1)"
assert_eq "0" "$?" "list (AC4): the local provider's listing exits 0"
assert_contains "$out" "index: file" "list (AC4): the local provider's index is the file"
assert_contains "$out" "task-id: recipe.color-lut" "list (AC4): a tasks/todo.md row is printed"
assert_contains "$out" "task-id: plan.p" "list (AC4): a plan-file row is printed"
assert_contains "$out" "task-id: ops.verify-deploy" "list (AC4): a blocked row is open work"
assert_not_contains "$out" "legacy checkbox row" "list (AC4): a done row is left out by default"
fi
end_case

finish
