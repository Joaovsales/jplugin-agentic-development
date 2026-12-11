#!/bin/bash
# tests/test-sync-keep.sh — .claude/sync-keep means "the project owns this path"
# for overwrite (/sync Step 5, via `sync-retire.py --keep-filter`) as well as
# retirement. One matcher serves both; the session-start drift check is covered
# in tests/test-session-start.sh.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
RETIRE="$(under_test .agents/skills/sync/scripts/sync-retire.py)"

P="$(fixture_repo)"
mkdir -p "$P/.claude"
printf '%s\n' '# project-owned' '.agents/skills/verify-evidence/scripts/visual_check.py' '.agents/skills/mine/**' > "$P/.claude/sync-keep"

filter() { run sh -c "printf '%s\n' \"\$@\" | \"$TEST_PYTHON\" \"$RETIRE\" --repo \"$P\" --keep-filter" _ "$@"; }

filter .agents/skills/verify-evidence/scripts/visual_check.py .agents/skills/build/SKILL.md .agents/skills/mine/a/b.md
assert_exit 0 "keep-filter: exits 0"
assert_contains "$output" "kept	.agents/skills/verify-evidence/scripts/visual_check.py" "keep-filter: an exact kept path is marked kept"
assert_contains "$output" "kept	.agents/skills/mine/a/b.md" "keep-filter: ** crosses directories"
assert_contains "$output" "sync	.agents/skills/build/SKILL.md" "keep-filter: an unmatched template file stays open to sync"

# No file: nothing is kept.
rm "$P/.claude/sync-keep"
filter .agents/skills/build/SKILL.md
assert_contains "$output" "sync	.agents/skills/build/SKILL.md" "keep-filter: no sync-keep keeps nothing"

# A malformed line is a loud failure, never a silent "kept nothing".
printf '%s\n' '.agents/skills/[ab]/x' > "$P/.claude/sync-keep"
filter .agents/skills/build/SKILL.md
assert_exit 1 "keep-filter: an unsupported glob refuses"
assert_contains "$output" "unsupported glob" "keep-filter: names the problem"

# Vendored copies (specs/plugin-resolved-payload.md AC5). Every directory in
# the real § Syncable Paths block is RETIRED: /sync checks nothing out and
# removes each copy whose bytes the template once shipped at that path. A
# sync-keep match, an edited copy and the project's own skill survive.
T="$(fixture_repo)"
P2="$(fixture_repo)"
tcommit() { git -C "$T" add -A && git -C "$T" -c user.name=t -c user.email=t@example.com commit -qm "$1"; }
mkdir -p "$T/.agents/skills/sync" "$T/.agents/skills/build/scripts" "$T/.agents/skills/verify-evidence/scripts" "$T/.agents/references"
cp "$REPO/.agents/skills/sync/SKILL.md" "$T/.agents/skills/sync/SKILL.md"
echo v1 > "$T/.agents/skills/build/SKILL.md"
echo orig > "$T/.agents/skills/build/scripts/x.py"
echo upstream > "$T/.agents/skills/verify-evidence/scripts/visual_check.py"
echo r1 > "$T/.agents/references/finding-model.md"
tcommit one
echo v2 > "$T/.agents/skills/build/SKILL.md"
tcommit two
mkdir -p "$P2/.agents/skills/build/scripts" "$P2/.agents/skills/verify-evidence/scripts" "$P2/.agents/skills/mine" "$P2/.agents/references" "$P2/.claude"
echo v1 > "$P2/.agents/skills/build/SKILL.md"
echo edited > "$P2/.agents/skills/build/scripts/x.py"
echo upstream > "$P2/.agents/skills/verify-evidence/scripts/visual_check.py"
echo r1 > "$P2/.agents/references/finding-model.md"
echo own > "$P2/.agents/skills/mine/SKILL.md"
printf '%s\n' '.agents/skills/verify-evidence/scripts/visual_check.py' > "$P2/.claude/sync-keep"
git -C "$P2" add -A; git -C "$P2" -c user.name=t -c user.email=t@example.com commit -qm fx
run "$TEST_PYTHON" "$RETIRE" --repo "$P2" --from-dir "$T"
assert_exit 0 "vendored: the dry run succeeds before the plugin is enabled"
assert_contains "$output" "does not enable jplugin@jplugin-agentic-development" \
  "vendored: copies stay while the project does not enable the plugin — they are its only skills"
assert_not_contains "$output" "retire: .agents" "vendored: nothing is listed before the declaration"
printf '{"enabledPlugins": {"jplugin@jplugin-agentic-development": true}}\n' > "$P2/.claude/settings.json"
git -C "$P2" add -A; git -C "$P2" -c user.name=t -c user.email=t@example.com commit -qm settings
run "$TEST_PYTHON" "$RETIRE" --repo "$P2" --from-dir "$T"
assert_exit 0 "vendored: the dry run succeeds"
assert_contains "$output" "retire: .agents/skills/build/SKILL.md" "vendored: a copy of an older release is listed"
assert_contains "$output" "retire: .agents/references/finding-model.md" "vendored: a vendored reference is listed"
assert_contains "$output" "kept:   .agents/skills/verify-evidence/scripts/visual_check.py" "vendored: a sync-keep match is kept"
assert_not_contains "$output" "build/scripts/x.py" "vendored: an edited copy is the project's and is not listed"
assert_not_contains "$output" "mine/SKILL.md" "vendored: the project's own skill is not listed"
assert_file_exists "$P2/.agents/skills/build/SKILL.md" "vendored: the dry run deletes nothing"
run "$TEST_PYTHON" "$RETIRE" --repo "$P2" --from-dir "$T" --apply
assert_exit 0 "vendored: --apply succeeds"
assert_file_absent "$P2/.agents/skills/build/SKILL.md" "vendored: --apply removes the vendored skill copy"
assert_file_absent "$P2/.agents/references/finding-model.md" "vendored: --apply removes the vendored reference"
assert_file_exists "$P2/.agents/skills/verify-evidence/scripts/visual_check.py" "vendored: the sync-keep path survives"
assert_file_exists "$P2/.agents/skills/build/scripts/x.py" "vendored: the edited copy survives"
assert_file_exists "$P2/.agents/skills/mine/SKILL.md" "vendored: the project's own skill survives"

finish
