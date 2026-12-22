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
# Since specs/plugin-resolved-payload.md every directory row is RETIRED: the
# harness runs from the install, so the lists above shrink to the three files
# /sync still writes. Whether a skill's assets resolve in the install is
# tests/test-skill-paths.sh's invariant.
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
assert_eq "$(printf '%s\n' .agents/agents .agents/git-hooks .agents/hooks .agents/references .agents/skills \
  .claude/agents .claude/browsers .claude/hooks .claude/skills)" "$(extract_retired_rows "$SYNC_CANON")" \
  "doc block: every directory row is RETIRED (scanned for vendored copies, never checked out)"
assert_eq "$(printf '%s\n' .claude/settings.json CLAUDE.md | sort)" "$EXPECTED" \
  "doc block: /sync writes only the pointer and the settings beside the managed block"
assert_not_contains "$EXPECTED" ".claude/skills" \
  "doc block: the RETIRED .claude/skills row is not in the checkout set the lists above are pinned to"
assert_not_contains "$EXPECTED" ".claude/hooks" \
  "doc block: the RETIRED .claude/hooks row is not in the checkout set the lists above are pinned to"
assert_file_matches "$WORKFLOW" '^# Retired .*\.claude/hooks/' \
  "sync-template.yml: the header names .claude/hooks/ as retired"
assert_file_matches "$WORKFLOW" 'Retired .*`\.claude/hooks/`' \
  "sync-template.yml: the PR body names .claude/hooks/ as retired"
assert_file_matches "$WORKFLOW" '^# Retired .*\.claude/skills/' \
  "sync-template.yml: the header names .claude/skills/ as retired"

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
assert_eq "" "$(grep 'git checkout' <<<"$step5" || true)" \
  "canonical /sync: Step 5 checks out no file — CLAUDE.md and the harness files included"

# The bootstrap script four skills execute ships executable. Mode is read from
# the git index, not the filesystem — Windows checkouts do not carry the
# executable bit and would fail for unrelated reasons.
f=".agents/skills/build/scripts/bootstrap-worktree.sh"
assert_eq "100755" "$(git ls-files -s "$f" | awk '{print $1}')" \
  "$f is tracked executable in the git index"

# --- the CI mirror's apply step writes four files and names vendored copies ---
# specs/plugin-resolved-payload.md AC5. The harness runs from the install, so
# the workflow copies nothing under .agents/ or .claude/agents/, deletes nothing,
# and names each root still holding a copy of a template path for the PR body.
assert_file_not_matches "$WORKFLOW" 'rsync|mirror ' \
  "sync-template.yml: the CI mirror copies no harness directory"
assert_file_not_matches "$WORKFLOW" 'persona_transition' \
  "sync-template.yml: no persona migration is left to gate auto-merge on"
assert_prose_contains "$WORKFLOW" 'Vendored harness copies' \
  "sync-template.yml: the PR body names the vendored copies /sync removes"
SYNC_BOX="$(fixture_dir)"
APPLY="$SYNC_BOX/apply.sh"
# The step's `run: |` block, dedented: every line after it up to the next step.
# Plain awk, because CI's setup-python carries no YAML parser.
awk '/^ *- name: Apply managed files/ { step = 1; next }
     step && /^ *run: \|/ { body = 1; next }
     body && /^ *- name:/ { exit }
     body { sub(/^          /, ""); print }' "$WORKFLOW" > "$APPLY"
if [ "$(head -n 1 "$APPLY")" = "set -euo pipefail" ]; then
  # template_clone <project> -> the step's `.tpl-sync` clone: a repository, as
  # the fetch step's `git clone` leaves it, so the stamp can name its commit.
  template_clone() {
    mkdir -p "$1/.tpl-sync"
    cp -R .agents .claude .claude-plugin AGENTS.md "$1/.tpl-sync/"
    git -C "$1/.tpl-sync" init -q && git -C "$1/.tpl-sync" add -A
    git -C "$1/.tpl-sync" -c user.name=t -c user.email=t@example.invalid commit -qm tpl
    git -C "$1/.tpl-sync" rev-parse HEAD
  }
  PROJ="$(fixture_repo)"
  mkdir -p "$PROJ/.agents/skills/build" "$PROJ/.agents/skills/mine" "$PROJ/.claude"
  printf 'an older build skill\n' > "$PROJ/.agents/skills/build/SKILL.md"
  printf 'the project'"'"'s own skill\n' > "$PROJ/.agents/skills/mine/SKILL.md"
  printf '{"permissions": {"allow": ["Bash(npm test:*)"]}}\n' > "$PROJ/.claude/settings.json"
  sed 's/^Interactive work starts/OLD RULES. Interactive work starts/' AGENTS.md > "$PROJ/AGENTS.md"
  printf '# old inline rules\n' > "$PROJ/CLAUDE.md"
  git -C "$PROJ" add -A
  TPL_SHA="$(template_clone "$PROJ")"
  ( cd "$PROJ" && GITHUB_OUTPUT="$SYNC_BOX/outputs" bash -e "$APPLY" ) > "$SYNC_BOX/apply.log" 2>&1 </dev/null
  assert_eq "0" "$?" "CI apply: the workflow's apply step succeeds"
  assert_file_contains "$SYNC_BOX/outputs" 'vendored= `.agents/skills/`' \
    "CI apply: the root holding a copy of a template path is named for the PR body"
  assert_eq "an older build skill" "$(cat "$PROJ/.agents/skills/build/SKILL.md")" \
    "CI apply: the vendored copy is neither updated nor deleted"
  assert_file_contains "$PROJ/.agents/skills/mine/SKILL.md" "own skill" \
    "CI apply: the project's own skill is untouched"
  assert_file_absent "$PROJ/.agents/skills/plan" "CI apply: no template skill is copied in"
  assert_file_absent "$PROJ/.agents/references" "CI apply: no reference is copied in"
  assert_file_absent "$PROJ/.claude/agents" "CI apply: no persona is copied in"
  assert_file_contains "$PROJ/.claude/settings.json" '"jplugin@jplugin-agentic-development": true' \
    "CI apply: the plugin declaration is merged in"
  assert_file_contains "$PROJ/.claude/settings.json" 'Read(~/.claude/plugins/cache/jplugin-agentic-development/**)' \
    "CI apply: the template's allow rule is merged in"
  assert_file_contains "$PROJ/.claude/settings.json" 'Bash(npm test:*)' \
    "CI apply: the project's own allow rule survives, as in /sync Step 5"
  assert_eq "@AGENTS.md" "$(cat "$PROJ/CLAUDE.md")" "CI apply: CLAUDE.md is the pointer"
  assert_file_not_matches "$PROJ/AGENTS.md" "OLD RULES" "CI apply: the managed block is replaced"
  assert_file_absent "$PROJ/.tpl-sync" "CI apply: the template checkout is removed"
  assert_file_contains "$PROJ/.agents/.jplugin-version" "\"commit\": \"$TPL_SHA\"" \
    "CI apply: the stamp names the template commit that landed (#534)"
  assert_file_contains "$PROJ/.agents/.jplugin-version" \
    "\"version\": \"$(sed -n 's/.*"version": *"\([^"]*\)".*/\1/p' .claude-plugin/plugin.json)\"" \
    "CI apply: the stamp names the template's plugin version"

  OWN="$(fixture_repo)"
  mkdir -p "$OWN/.agents/skills/mine"
  printf 'own\n' > "$OWN/.agents/skills/mine/SKILL.md"
  cp AGENTS.md "$OWN/AGENTS.md"; printf '@AGENTS.md\n' > "$OWN/CLAUDE.md"
  git -C "$OWN" add -A
  template_clone "$OWN" >/dev/null
  ( cd "$OWN" && GITHUB_OUTPUT="$SYNC_BOX/own-outputs" bash -e "$APPLY" ) > "$SYNC_BOX/own-apply.log" 2>&1 </dev/null
  assert_eq "0" "$?" "CI apply: a project with only its own skills syncs"
  assert_file_absent "$SYNC_BOX/own-outputs" \
    "CI apply: a root holding only the project's own files is not named"
else
  fail "CI apply: the apply step could be read from sync-template.yml"
fi

finish
