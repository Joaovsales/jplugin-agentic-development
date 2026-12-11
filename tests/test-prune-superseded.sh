#!/bin/bash
# tests/test-prune-superseded.sh — scripts/prune-superseded.sh (#475): a file
# the template moved or deleted leaves the installed tree, while the user's own
# files and an edited copy of a superseded file survive. Both installers run it.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
PRUNE="$REPO/scripts/prune-superseded.sh"

T="$(fixture_repo)"
commit() { git -C "$T" add -A && git -C "$T" -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -qm "$1"; }
mkdir -p "$T/.agents/skills/build/references" "$T/.agents/skills/gone" "$T/.agents/references"
printf 'resilience v1\n' > "$T/.agents/skills/build/references/subagent-resilience.md"
printf 'old skill\n' > "$T/.agents/skills/gone/SKILL.md"
printf 'kept\n' > "$T/.agents/skills/build/SKILL.md"
printf 'edit me\n' > "$T/.agents/skills/build/references/edited.md"
commit v1
printf 'resilience v2\n' > "$T/.agents/skills/build/references/subagent-resilience.md"
commit v2

# An install at v2.
H="$(fixture_dir)"
cp -r "$T/.agents/." "$H/"
printf 'mine\n' > "$H/skills/build/references/my-notes.md"
mkdir -p "$H/skills/my-skill"; printf 'mine\n' > "$H/skills/my-skill/SKILL.md"
printf 'edited by the user\n' > "$H/skills/build/references/edited.md"

# v3 moves the reference (#430's shape), deletes a skill and the edited file.
git -C "$T" mv .agents/skills/build/references/subagent-resilience.md .agents/references/subagent-resilience.md
git -C "$T" rm -rq .agents/skills/gone .agents/skills/build/references/edited.md
commit v3
cp -r "$T/.agents/." "$H/"

OUT="$(bash "$PRUNE" "$T" "$H" .agents 2>&1)"; STATUS=$?
assert_eq 0 "$STATUS" "prune: exits 0"
assert_file_absent "$H/skills/build/references/subagent-resilience.md" "prune: a moved file is gone from its old path"
assert_file_exists "$H/references/subagent-resilience.md" "prune: ... and present at its new one"
assert_file_absent "$H/skills/gone" "prune: a deleted skill is gone, directory included"
assert_file_exists "$H/skills/build/SKILL.md" "prune: a file the template still ships stays"
assert_file_exists "$H/skills/build/references/my-notes.md" "prune: the user's own file under a synced root stays"
assert_file_exists "$H/skills/my-skill/SKILL.md" "prune: the user's own skill stays"
assert_file_contains "$H/skills/build/references/edited.md" "edited by the user" "prune: an edited copy of a superseded file stays"
assert_contains "$OUT" "removing 2 file(s) under $H that the template no longer ships:" "prune: the plan is printed with its count"
assert_contains "$OUT" "- $H/skills/gone/SKILL.md" "prune: the plan names each removal"
assert_contains "$OUT" "kept 1 file(s) the template no longer ships, because they were changed after install" \
  "prune: the edited copy is named, not removed"
assert_contains "$OUT" "- $H/skills/build/references/edited.md" "prune: ... by its path"

OUT="$(bash "$PRUNE" "$T" "$H" .agents 2>&1)"
assert_not_contains "$OUT" "removing" "prune: a second run has nothing to remove"

# An older version of a superseded file is still the installer's own copy.
H2="$(fixture_dir)"
mkdir -p "$H2/skills/build/references"
git -C "$T" show HEAD~2:.agents/skills/build/references/subagent-resilience.md > "$H2/skills/build/references/subagent-resilience.md"
bash "$PRUNE" "$T" "$H2" .agents >/dev/null 2>&1
assert_file_absent "$H2/skills/build/references/subagent-resilience.md" "prune: a copy of any shipped version is removed"

# The Codex install mirrors .agents/skills into ~/.agents/skills.
H3="$(fixture_dir)"
mkdir -p "$H3/gone"; printf 'old skill\n' > "$H3/gone/SKILL.md"
bash "$PRUNE" "$T" "$H3" .agents/skills >/dev/null 2>&1
assert_file_absent "$H3/gone" "prune: a skills-only root maps through its prefix"

# Without history nothing is removed.
SHALLOW="$(fixture_dir)/shallow"
git clone -q --depth 1 "file://$T" "$SHALLOW" 2>/dev/null
H4="$(fixture_dir)"; mkdir -p "$H4/skills/gone"; printf 'old skill\n' > "$H4/skills/gone/SKILL.md"
OUT="$(bash "$PRUNE" "$SHALLOW" "$H4" .agents 2>&1)"; STATUS=$?
assert_eq 0 "$STATUS" "shallow: exits 0"
assert_file_exists "$H4/skills/gone/SKILL.md" "shallow: nothing is removed without history"
assert_contains "$OUT" "has no full git history" "shallow: says why nothing was checked"

assert_file_contains "$REPO/install.sh" 'prune-superseded.sh" "$REPO_DIR" "$HOME/.agents/$sub" ".agents/$sub"' \
  "install.sh prunes each ~/.agents subtree after copying"
assert_file_contains "$REPO/install.sh" '[ "$sub" = agents ] && continue' \
  "install.sh leaves retired personas to the named-only notice"
assert_file_contains "$REPO/scripts/install-codex.sh" 'prune-superseded.sh" "$REPO_DIR" "$AGENTS_HOME/skills" .agents/skills' \
  "install-codex.sh prunes ~/.agents/skills after copying"

finish
