#!/bin/bash
# tests/test-syncable-paths.sh — the syncable-path set is enumerated by hand in
# four places; this pins them equal, and pins skill assets inside them.
#
# WHY THIS EXISTS
#
# `/sync` decides what a downstream project receives from this template. That
# decision is not stored anywhere as data — it is retyped as a list of path
# arguments in four regions across two files:
#
#   1-3. .agents/skills/sync/SKILL.md   § Syncable Paths doc block,
#                                       the `git diff --stat` command,
#                                       the full `git diff` command
#     4. .agents/hooks/session-start.sh the template-drift check
#
# Hand-maintained copies of one list drift, and had already: the
# session-start.sh drift check omitted `.agents/agents`, so a project whose
# agent personas changed upstream was never told to run `/sync`. Nobody noticed
# because nothing compared the lists. A convention asking people to update
# several regions is not a mechanism; this test is.
#
# A doc-block row whose right-hand column begins `RETIRED` is a root `/sync`
# scans for retirement but never checks out (specs/claude-plugin-manifest.md
# § Syncable Paths block). It is pinned present in the block and absent from
# every checkout list, and the CI mirror is pinned to have stopped copying it.
# One that begins `MANAGED` is a file `/sync` writes through
# `sync-managed-block.py` instead of checking out (specs/single-instruction-file.md
# § Component contracts): AGENTS.md, whose text below the end marker is the
# project's own and differs from the template's by design, so a whole-file diff
# would be permanent noise. It is pinned present in the block, absent from every
# diff list, and both the skill and the CI mirror are pinned to call the script.
#
# INVARIANT 2 — assets a skill names must live where /sync ships them.
#
# The omission above is the cheap failure. The expensive one is a skill that
# instructs an agent to run a script the downstream project never received:
# `scripts/bootstrap-worktree.sh` sat at the repo root, outside every syncable
# path, while four skills documented it as the worktree fallback. It worked in
# this repo and existed nowhere else. So: every asset path a skill names, once
# resolved, must be a descendant of a declared syncable path.
#
# Scope boundary — this test checks DISTRIBUTION (does the resolved file land
# somewhere /sync ships?). Whether a named path resolves at all is
# `test-skill-references.sh`'s invariant, not this one. A token that resolves to
# nothing is skipped here rather than double-reported.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"
# The sync skill owns the doc block every list below is pinned to.
under_test .agents/skills/sync >/dev/null

# Normalise one path per line: strip a trailing slash, drop blanks, sort unique.
# `.claude/settings.json` is a file and the rest are directories; both compare
# fine as plain strings once the trailing slash is gone.
normalise() { sed 's|/$||' | grep -v '^$' | sort -u; }

# Join backslash continuations so a command split across lines reads as one
# logical line. session-start.sh wraps its argument list; the SKILL.md commands
# do not. One extractor handles both rather than two shapes of the same parse.
join_continuations() {
  awk '{ if (sub(/\\[[:space:]]*$/, "")) { printf "%s", $0 } else { print } }' "$1"
}

# Everything after the ` -- ` pathspec separator. The drift check pipes its
# result onward (`... 2>/dev/null | wc -l | tr -d ' '`), so cut at the first
# pipe or subshell close before splitting, or `wc` and `tr` read as pathspecs.
paths_after_dashdash() {
  sed 's/.* -- //; s/[|)].*//' | tr ' ' '\n' \
    | sed -n '/^[A-Za-z._]/p' | grep -v '^2>' | normalise
}

# --- source 1: the § Syncable Paths doc block --------------------------------
# Lines inside the fence have the shape `path   → description`.
# The terminator must match `parse_syncable_roots` in sync-retire.py, which
# stops at a heading of ANY depth. `##+` rather than `#{2,6}`: mawk does not
# support interval expressions, so the bounded form silently never matches.
# When only this one stopped at `^## `, a
# `### Subsection` inside the block left the script silently scanning fewer
# roots while this test still saw them all -- the two readers disagreeing is
# worse than either rule, because the drift test stays green through it.
extract_doc_block() {
  awk '/^## Syncable Paths/ { inblock = 1; next }
       inblock && /^##+ / { exit }
       inblock && /→/ && !/→ *(RETIRED|MANAGED)/ { print $1 }' "$1" | normalise
}

# The rows the block marks RETIRED: scanned by sync-retire.py, checked out by
# nothing. Kept out of EXPECTED so the checkout lists below are pinned to
# exclude them.
extract_retired_rows() {
  awk '/^## Syncable Paths/ { inblock = 1; next }
       inblock && /^##+ / { exit }
       inblock && /→ *RETIRED/ { print $1 }' "$1" | normalise
}

# The rows the block marks MANAGED: written by the script, checked out by nothing.
extract_managed_rows() {
  awk '/^## Syncable Paths/ { inblock = 1; next }
       inblock && /^##+ / { exit }
       inblock && /→ *MANAGED/ { print $1 }' "$1" | normalise
}

# --- sources 2-3: the two git diff commands ----------------------------------
# Keyed off ` -- `, not argument position, because one carries `--stat` and the
# other does not.
extract_diff_command() {
  join_continuations "$1" | grep '^git diff .* -- ' | sed -n "${2}p" | paths_after_dashdash
}

# --- source 7: the drift check ----------------------------------------------
extract_drift_check() {
  join_continuations "$1" | grep 'git diff --name-only .* -- ' | paths_after_dashdash
}

SYNC_CANON=".agents/skills/sync/SKILL.md"
HOOK=".agents/hooks/session-start.sh"
WORKFLOW=".github/workflows/sync-template.yml"

EXPECTED="$(extract_doc_block "$SYNC_CANON")"

# Non-vacuity: every comparison below is against EXPECTED, so an extractor that
# silently returned nothing would make all of them pass as "" = "". Anchored on
# a member rather than a count — pinning the size would force a test edit every
# time a path is legitimately added, which is how tests get edited reflexively.
assert_contains "$EXPECTED" "CLAUDE.md" \
  "doc-block extractor found the block (guards against vacuous '' = '' passes)"

assert_eq "$EXPECTED" "$(extract_diff_command "$SYNC_CANON" 1)" \
  "canonical /sync: 'git diff --stat' arg list matches the doc block"
assert_eq "$EXPECTED" "$(extract_diff_command "$SYNC_CANON" 2)" \
  "canonical /sync: full 'git diff' arg list matches the doc block"

assert_eq "$EXPECTED" "$(extract_drift_check "$HOOK")" \
  "session-start.sh: drift check covers the same set /sync applies"

# --- the RETIRED roots: in the block, out of every checkout list --------------
assert_eq "$(printf '.claude/hooks\n.claude/skills')" "$(extract_retired_rows "$SYNC_CANON")" \
  "doc block: exactly two RETIRED rows, .claude/hooks and .claude/skills (scanned for retirement, never checked out)"
assert_not_contains "$EXPECTED" ".claude/skills" \
  "doc block: the RETIRED .claude/skills row is not in the checkout set the lists above are pinned to"
assert_not_contains "$EXPECTED" ".claude/hooks" \
  "doc block: the RETIRED .claude/hooks row is not in the checkout set the lists above are pinned to"
assert_contains "$EXPECTED" ".agents/hooks" \
  "doc block: .agents/hooks is a live root — the hook scripts /build and /refresh name are delivered by /sync"
assert_false "retired root: .claude/hooks/ holds no scripts in the template" \
  -- compgen -G ".claude/hooks/*.sh"
assert_file_not_matches "$WORKFLOW" 'mirror "\.claude/hooks"' \
  "sync-template.yml: the CI mirror no longer copies .claude/hooks"
assert_file_matches "$WORKFLOW" '^ *mirror "\.agents/hooks"' \
  "sync-template.yml: the CI mirror copies .agents/hooks"
assert_file_matches "$WORKFLOW" '^# Retired .*\.claude/hooks/' \
  "sync-template.yml: the header names .claude/hooks/ as retired"
assert_file_matches "$WORKFLOW" 'Retired .*`\.claude/hooks/`' \
  "sync-template.yml: the PR body names .claude/hooks/ as retired"
assert_file_not_matches "$WORKFLOW" 'mirror "\.claude/skills"' \
  "sync-template.yml: the CI mirror no longer copies .claude/skills"
assert_file_matches "$WORKFLOW" '^# Retired .*\.claude/skills/' \
  "sync-template.yml: the header names .claude/skills/ as retired"
assert_file_matches "$WORKFLOW" 'Retired .*`\.claude/skills/`' \
  "sync-template.yml: the PR body names .claude/skills/ as retired"
assert_file_matches "$WORKFLOW" '^ *mirror "\.agents/skills"' \
  "sync-template.yml: the canonical tree is still mirrored (non-vacuity)"

# --- the MANAGED row: in the block, written by the script everywhere -----------
assert_eq "AGENTS.md" "$(extract_managed_rows "$SYNC_CANON")" \
  "doc block: exactly one MANAGED row, AGENTS.md (block written by the script, never checked out)"
assert_not_contains "$EXPECTED" "AGENTS.md" \
  "doc block: the MANAGED row is not in the checkout set the lists above are pinned to"
assert_contains "$EXPECTED" "CLAUDE.md" \
  "doc block: CLAUDE.md stays in the drift set — a downstream copy that still holds inline rules differs until synced"
mirror_call="$(join_continuations "$WORKFLOW" | grep 'sync-managed-block\.py' || true)"
assert_contains "$mirror_call" '--source "$T/AGENTS.md" --target AGENTS.md --claude-md CLAUDE.md' \
  "sync-template.yml: the CI mirror writes AGENTS.md and CLAUDE.md through the script"
assert_file_not_matches "$WORKFLOW" 'cp "\$T/CLAUDE\.md"' \
  "sync-template.yml: the CI mirror no longer copies CLAUDE.md"
step5="$(sed -n '/^### Step 5 — Apply Changes/,/^### Step 6 — Post-Sync/p' "$SYNC_CANON")"
assert_contains "$step5" "sync-managed-block.py" \
  "canonical /sync: Step 5 writes the block through the script"
assert_contains "$step5" "--target AGENTS.md --claude-md CLAUDE.md" \
  "canonical /sync: Step 5 writes the pointer in the same run as the block"
step5_checkouts="$(grep 'git checkout' <<<"$step5" || true)"
assert_not_contains "$step5_checkouts" "CLAUDE.md" \
  "canonical /sync: Step 5 names CLAUDE.md in no git checkout"

# --- invariant 2: skill assets resolve inside a syncable path ---------------
is_syncable() {
  while IFS= read -r p; do
    case "$1" in "$p"|"$p"/*) return 0 ;; esac
  done <<EOF
$EXPECTED
EOF
  return 1
}

is_glob() { case "$1" in *"*"*|*"?"*) return 0 ;; *) return 1 ;; esac; }

# Two token shapes reach a script: skill-dir-relative (`scripts/render.py`, the
# common case) and canonical-tree-absolute (`.agents/skills/build/scripts/x.sh`,
# how one skill reaches a sibling's shared asset).
#
# One grep over every file rather than one per file: at ~80 skill documents the
# process spawns, not the matching, dominated the runtime (70s -> ~2s on
# Windows). `-H` keeps the filename attached so the single stream stays
# attributable.
# The canonical tree only: `.claude/skills/` is a RETIRED root, so an asset a
# copy there resolves relative to itself lands outside every syncable path by
# definition, and the copy is byte-identical to the canonical skill anyway.
scan_all_asset_tokens() {
  find .agents/skills -name '*.md' -not -path '*/.claude/worktrees/*' \
    -exec grep -oHE '\.agents/skills/[A-Za-z0-9_./-]+|(^|[^./A-Za-z0-9_-])(references|scripts|assets|templates)/[A-Za-z0-9_.*?/-]+' {} + \
    | sed 's|:[^./A-Za-z]|:|' | sed 's/[.,;:)`]*$//' | sort -u
}

checked=0
while IFS= read -r hit; do
  [ -n "$hit" ] || continue
  md="${hit%%:*}"
  tok="${hit#*:}"
  [ -n "$tok" ] || continue
  is_glob "$tok" && continue
  skill_dir="$(dirname "$md")"
  # Resolve skill-dir-first, then repo-root — the same order agents experience.
  if [ -e "$skill_dir/$tok" ]; then resolved="$skill_dir/$tok"
  elif [ -e "$tok" ]; then resolved="$tok"
  else continue   # existence is test-skill-references.sh's invariant, not ours
  fi
  checked=$((checked + 1))
  if ! is_syncable "$resolved"; then
    fail "Distribution: $md names $tok -> $resolved, outside every syncable path"
  fi
done <<EOF
$(scan_all_asset_tokens)
EOF

assert_true "asset scan resolved at least one token (sanity: scanner is not a no-op)" \
  -- test "$checked" -gt 0

# The regression this test was written for: four skills execute this script, so
# it has to ship. Mode is read from the git index, not the filesystem — Windows
# checkouts do not carry the executable bit and would fail for unrelated reasons.
for tree in .agents; do
  f="$tree/skills/build/scripts/bootstrap-worktree.sh"
  assert_eq "100755" "$(git ls-files -s "$f" | awk '{print $1}')" \
    "$f is tracked executable in the git index"
done

# --- previous-to-current sync with both persona generations (PR #529 review) --
# A project synced by the workflow on 1.8.42 holds backend-developer,
# frontend-developer and code-debugger; 1.8.43's /build asks for builder. The
# workflow's own apply step must land builder in .agents/agents/ (the tree Pi
# discovers) as well as .claude/agents/, and keep the old personas beside it.
assert_file_matches "$WORKFLOW" '^ *mirror "\.agents/agents"' \
  "sync-template.yml: the CI mirror copies the canonical persona tree"
SYNC_BOX="$(fixture_dir)"
APPLY="$SYNC_BOX/apply.sh"
# The step's `run: |` block, dedented: every line after it up to the next step.
# Plain awk, because CI's setup-python carries no YAML parser.
awk '/^ *- name: Apply managed paths/ { step = 1; next }
     step && /^ *run: \|/ { body = 1; next }
     body && /^ *- name:/ { exit }
     body { sub(/^          /, ""); print }' "$WORKFLOW" > "$APPLY"
# The step mirrors with rsync, which ubuntu-latest carries; a local clone
# without it skips the run, and the hosted job still exercises it.
if ! command -v rsync >/dev/null 2>&1 && [ -z "${GITHUB_ACTIONS:-}" ]; then
  skip "previous-to-current sync: rsync is not installed here; the hosted CI job runs this"
elif [ "$(head -n 1 "$APPLY")" = "set -euo pipefail" ]; then
  PROJ="$SYNC_BOX/project"; mkdir -p "$PROJ/.agents/agents" "$PROJ/.claude/agents"
  for old in backend-developer frontend-developer code-debugger; do
    printf -- '---\nname: %s\n---\nprevious generation\n' "$old" > "$PROJ/.agents/agents/$old.md"
    printf -- '---\nname: %s\nmodel: sonnet\n---\nprevious generation\n' "$old" > "$PROJ/.claude/agents/$old.md"
  done
  cp AGENTS.md "$PROJ/AGENTS.md"; printf '@AGENTS.md\n' > "$PROJ/CLAUDE.md"
  mkdir -p "$PROJ/.agents/skills/build"
  printf '%s\n' '| Coding agents | `backend-developer`, `frontend-developer` | Builder | `sonnet` |' > "$PROJ/.agents/skills/build/SKILL.md"
  COLLISION="$SYNC_BOX/collision"
  cp -R "$PROJ" "$COLLISION"
  printf '%s\n' 'Project-specific builder persona' > "$COLLISION/.agents/agents/builder.md"
  mkdir -p "$COLLISION/.tpl-sync"
  cp -R .agents .claude AGENTS.md "$COLLISION/.tpl-sync/"
  ( cd "$COLLISION" && GITHUB_OUTPUT="$SYNC_BOX/collision-outputs" bash -e "$APPLY" ) > "$SYNC_BOX/collision-apply.log" 2>&1 </dev/null
  assert_eq "0" "$?" "builder collision: the workflow's apply step succeeds"
  assert_file_contains "$SYNC_BOX/collision-outputs" "persona_transition=true" \
    "builder collision: a project-local builder does not bypass the migration"
  assert_file_contains "$SYNC_BOX/collision-outputs" 'builder_replacements= `.agents/agents/builder.md`' \
    "builder collision: the apply step names the project persona it will replace"
  assert_files_identical .agents/agents/builder.md "$COLLISION/.agents/agents/builder.md" \
    "builder collision: the migration PR contains the proposed replacement"
  assert_files_identical .agents/skills/build/SKILL.md "$COLLISION/.agents/skills/build/SKILL.md" \
    "builder collision: the migration PR updates the shipped dispatch contract"
  cp .claude/agents/builder.md "$PROJ/.claude/agents/builder.md"
  mkdir -p "$PROJ/.tpl-sync"
  cp -R .agents .claude AGENTS.md "$PROJ/.tpl-sync/"
  ( cd "$PROJ" && GITHUB_OUTPUT="$SYNC_BOX/outputs" bash -e "$APPLY" ) > "$SYNC_BOX/apply.log" 2>&1 </dev/null
  assert_eq "0" "$?" "previous-to-current sync: the workflow's apply step succeeds"
  assert_files_identical .agents/agents/builder.md "$PROJ/.agents/agents/builder.md" \
    "previous-to-current sync: builder lands in .agents/agents/, where Pi discovers it"
  assert_files_identical .claude/agents/builder.md "$PROJ/.claude/agents/builder.md" \
    "previous-to-current sync: builder lands in .claude/agents/"
  for old in backend-developer frontend-developer code-debugger; do
    assert_file_contains "$PROJ/.agents/agents/$old.md" "previous generation" \
      "previous-to-current sync: the retired $old persona stays in .agents/agents/"
    assert_file_contains "$PROJ/.claude/agents/$old.md" "previous generation" \
      "previous-to-current sync: the retired $old persona stays in .claude/agents/"
  done
  assert_file_absent "$PROJ/.tpl-sync" "previous-to-current sync: the template checkout is removed"
  # Pi and Codex need manual setup before builder works, so this sync's PR is
  # never auto-merged (PR #529 delta review C).
  assert_file_contains "$SYNC_BOX/outputs" "persona_transition=true" \
    "previous-to-current sync: the apply step flags the builder transition"
  assert_not_contains "$(cat "$SYNC_BOX/outputs")" "builder_replacements=" \
    "previous-to-current sync: missing and identical builder files need no replacement warning"

  mkdir -p "$PROJ/.tpl-sync"
  cp -R .agents .claude AGENTS.md "$PROJ/.tpl-sync/"
  ( cd "$PROJ" && GITHUB_OUTPUT="$SYNC_BOX/routine-outputs" bash -e "$APPLY" ) > "$SYNC_BOX/routine-apply.log" 2>&1 </dev/null
  assert_eq "0" "$?" "routine sync: the workflow's apply step succeeds with builder installed"
  assert_file_absent "$SYNC_BOX/routine-outputs" "routine sync: the apply step does not flag another builder migration"

  # .claude/sync-keep (#489, #492): the workflow honours it as /sync does. An
  # existing kept file is not overwritten and is named in the PR body; a kept
  # file the project lacks is still installed; everything else is updated.
  KEEPER="$SYNC_BOX/keeper"
  mkdir -p "$KEEPER/.claude" "$KEEPER/.agents/skills/eval"
  cp AGENTS.md "$KEEPER/AGENTS.md"; printf '@AGENTS.md\n' > "$KEEPER/CLAUDE.md"
  printf '%s\n' '.agents/skills/eval/SKILL.md' '.agents/skills/grilling/*.md' > "$KEEPER/.claude/sync-keep"
  printf 'project eval\n' > "$KEEPER/.agents/skills/eval/SKILL.md"
  printf 'stale\n' > "$KEEPER/.agents/skills/eval/LICENSE.pstack"
  mkdir -p "$KEEPER/.agents/skills/grilling"
  cp .agents/skills/grilling/LICENSE.mattpocock "$KEEPER/.agents/skills/grilling/LICENSE.mattpocock"
  printf '%s\n' '.agents/skills/grilling/LICENSE.*' >> "$KEEPER/.claude/sync-keep"
  mkdir -p "$KEEPER/.tpl-sync"
  cp -R .agents .claude AGENTS.md "$KEEPER/.tpl-sync/"
  mkdir -p "$KEEPER/.tpl-sync/.agents/skills/eval/odd name"
  printf 'spaced\n' > "$KEEPER/.tpl-sync/.agents/skills/eval/odd name/file.md"
  ( cd "$KEEPER" && GITHUB_OUTPUT="$SYNC_BOX/keep-outputs" bash -e "$APPLY" ) > "$SYNC_BOX/keep-apply.log" 2>&1 </dev/null
  assert_eq "0" "$?" "sync-keep: the workflow's apply step succeeds"
  assert_eq "project eval" "$(cat "$KEEPER/.agents/skills/eval/SKILL.md")" \
    "sync-keep: an existing kept file is not overwritten"
  assert_file_contains "$SYNC_BOX/keep-outputs" 'kept= `.agents/skills/eval/SKILL.md`' \
    "sync-keep: the apply step names the kept file for the PR body"
  assert_files_identical .agents/skills/grilling/SKILL.md "$KEEPER/.agents/skills/grilling/SKILL.md" \
    "sync-keep: a kept file the project lacks is still installed"
  assert_files_identical .agents/skills/eval/LICENSE.pstack "$KEEPER/.agents/skills/eval/LICENSE.pstack" \
    "sync-keep: a file the project does not keep is updated"
  assert_file_contains "$KEEPER/.agents/skills/eval/odd name/file.md" "spaced" \
    "sync-keep: a template path with a space is mirrored"
  assert_not_contains "$(cat "$SYNC_BOX/keep-outputs")" "LICENSE.mattpocock" \
    "sync-keep: a kept file identical to the template is not named in the PR body"

  # A kept builder persona and build skill are the project's own: the sync
  # neither claims to replace them nor treats every run as the builder migration.
  OWNER="$SYNC_BOX/owner"
  mkdir -p "$OWNER/.claude" "$OWNER/.agents/agents" "$OWNER/.agents/skills/build"
  cp AGENTS.md "$OWNER/AGENTS.md"; printf '@AGENTS.md\n' > "$OWNER/CLAUDE.md"
  printf '%s\n' '.agents/agents/builder.md' '.agents/skills/build/SKILL.md' > "$OWNER/.claude/sync-keep"
  printf 'my builder\n' > "$OWNER/.agents/agents/builder.md"
  printf 'my build\n' > "$OWNER/.agents/skills/build/SKILL.md"
  mkdir -p "$OWNER/.tpl-sync"
  cp -R .agents .claude AGENTS.md "$OWNER/.tpl-sync/"
  ( cd "$OWNER" && GITHUB_OUTPUT="$SYNC_BOX/owner-outputs" bash -e "$APPLY" ) > "$SYNC_BOX/owner-apply.log" 2>&1 </dev/null
  assert_eq "0" "$?" "sync-keep: the apply step succeeds with a kept builder"
  assert_not_contains "$(cat "$SYNC_BOX/owner-outputs")" "persona_transition=true" \
    "sync-keep: a kept build skill never makes the sync a builder migration"
  assert_not_contains "$(cat "$SYNC_BOX/owner-outputs")" "builder_replacements=" \
    "sync-keep: a kept builder persona is never reported as replaced"
  assert_eq "my builder" "$(cat "$OWNER/.agents/agents/builder.md")" "sync-keep: the kept builder persona is untouched"
else
  fail "previous-to-current sync: the apply step could be read from sync-template.yml"
fi
assert_file_matches "$WORKFLOW" "^ *if: .*inputs\.auto_merge.*steps\.apply\.outputs\.persona_transition != 'true'" \
  "sync-template.yml: auto-merge is withheld on the sync that brings builder"
assert_file_contains "$WORKFLOW" "steps.apply.outputs.persona_transition == 'true' && 'chore/sync-jplugin-builder-migration' || 'chore/sync-jplugin-agentic-development'" \
  "sync-template.yml: the migration gets its own PR branch, away from routine auto-merge"
assert_prose_contains "$WORKFLOW" 'Kept by project (`.claude/sync-keep`)' \
  "sync-template.yml: the PR body lists the files the project kept"
assert_prose_contains "$WORKFLOW" 'The migration PR requires a manual merge' \
  "sync-template.yml: the PR body says why auto-merge was withheld"
assert_prose_contains "$WORKFLOW" 'This PR replaces project-local builder personas at' \
  "sync-template.yml: the PR body warns about project persona replacements"
assert_prose_contains "$WORKFLOW" 'Pi: add a `builder` key to `subagents.agentOverrides`' \
  "sync-template.yml: the PR body carries the Pi override prerequisite"
assert_prose_contains "$WORKFLOW" 'Codex: re-run `scripts/install-codex.sh` from the template' \
  "sync-template.yml: the PR body carries the Codex reinstall prerequisite"
assert_prose_contains "$SYNC_CANON" 'On Pi, add a `builder` key to `subagents.agentOverrides`' \
  "canonical /sync: the post-sync step carries the Pi override prerequisite"
assert_prose_contains "$SYNC_CANON" 'On Codex, re-run the template'"'"'s Codex installer (`install-codex.sh` in its checkout)' \
  "canonical /sync: the post-sync step carries the Codex reinstall prerequisite"

finish
