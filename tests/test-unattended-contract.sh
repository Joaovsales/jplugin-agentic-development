#!/usr/bin/env bash
# tests/test-unattended-contract.sh — what Jplugin does when nobody is watching.
#
# specs/routine-agnostic.md retired the routine contract (references/routines.md):
# the harness decides when and how a run executes. What survives is split by
# owner (AC5): wrap-up's references/unattended.md holds the meaning of
# "unattended", the step ledger and the scan; /go holds § Crossing the plan
# handover; /sweep holds its lens steps. This test pins each piece where it now
# lives, and the sweeps that keep the old contract from coming back (AC5, AC11).
#
# The step ledger is the part worth keeping: Pipeline #93 shipped green with
# /quality-gate never having run, "not by decision — by omission", and an absent
# gate leaves no trace in the diff. A materialized row on disk does.

. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

UNATTENDED=".agents/skills/wrap-up-session/references/unattended.md"
GO=".agents/skills/go/SKILL.md"
SWEEP=".agents/skills/sweep/SKILL.md"
WRAPUP=".agents/skills/wrap-up-session/SKILL.md"
LANES=".agents/skills/task-registry/lanes"

# --- AC5: the contract is split, not kept ------------------------------------
# Built at runtime so the literal sweep below does not match this file.
OLD="references/rou""tines.md"
assert_file_absent ".agents/skills/wrap-up-session/$OLD" \
  "AC5: wrap-up's routine contract is deleted"
assert_file_exists "$UNATTENDED" "AC5: $UNATTENDED exists"
for heading in '## What "unattended" means' '## Step ledger' '## Unattended scan'; do
  assert_file_contains "$UNATTENDED" "$heading" \
    "AC5: unattended.md holds § ${heading#\#\# }"
done
assert_eq "" "$(grep -rn --include='*.md' --include='*.py' "$OLD" .agents .claude AGENTS.md README.md docs || true)" \
  "AC5: nothing under .agents, .claude, AGENTS.md, README.md or docs cites the deleted contract"

# --- what "unattended" means: the prompt or the caller, never a branch -------
meaning="$(awk '/^## What "unattended" means/{f=1;next} f&&/^## /{exit} f' "$UNATTENDED")"
assert_contains "$meaning" "nobody is watching" \
  "D16: unattended is known from the prompt saying nobody is watching"
assert_contains "$meaning" "No branch name" \
  "D15: no branch name says a run is unattended"
assert_file_contains "$WRAPUP" "references/unattended.md\` § *What \"unattended\" means*" \
  "AC5: wrap-up's terminal assertion detects unattended through unattended.md"

# --- the step ledger rule ------------------------------------------------------
ledger="$(awk '/^## Step ledger/{f=1;next} f&&/^## /{exit} f' "$UNATTENDED")"
assert_contains "$ledger" "/sweep" "AC5: the step ledger is for /sweep"
assert_contains "$ledger" "/make-it-simpler --weekly" "AC5: and for weekly simplify"
assert_contains "$ledger" "skip: <reason>" \
  "Ledger: a step that could not run keeps its row with skip: <reason>"
assert_contains "$ledger" "step list into" \
  "Ledger: the executed step list is written into the PR body"
assert_contains "$ledger" "non-skippable" "Ledger: non-skippable steps are named"
assert_file_contains "$WRAPUP" "references/unattended.md\` § *Step ledger*" \
  "AC5: wrap-up cites the ledger where it writes the PR body"
assert_file_not_matches "$UNATTENDED" "gh issue" \
  "Ledger: nothing unattended calls gh issue directly"

# --- /sweep holds its lens steps ----------------------------------------------
assert_file_matches "$SWEEP" '^## Steps' "AC5: /sweep holds its own steps"
assert_file_contains "$SWEEP" "task-registry.py doctor" "AC5: /sweep's first step is doctor"
assert_file_matches "$SWEEP" '^### 7\. Wrap up' "AC5: /sweep's last step is its wrap-up"

# --- no run commits on the default branch (D15: the harness names the branch) --
assert_prose_contains "$SWEEP" "When \`git branch --show-current\` is the branch part of \`<base-branch>\`" \
  "D15: /sweep stops on the default branch instead of committing there"
assert_prose_contains .agents/skills/make-it-simpler/SKILL.md "when that is the default branch, stop non-zero naming it" \
  "D15: weekly simplify stops on the default branch"
assert_prose_contains "$GO" "it hands \`/wrap-up-session\` the PR's linkage: \`Closes #N\`, or \`--draft\` and \`Refs #N\` on the \`plan\` lane" \
  "D19: /go hands wrap-up the linkage for the issue it was given"
assert_prose_contains "$SWEEP" "an open PR whose title starts with \`chore(sweep): <routine> <YYYY-MM-DD>\`" \
  "AC7: /sweep's same-day guard matches a clean run's suffixed title too"

# --- /go holds the crossing (specs/lane-plan-handover.md AC1) -----------------
assert_file_matches "$GO" '^### Crossing the plan handover' \
  "AC5: /go holds § Crossing the plan handover"
crossing="$(awk '/^### Crossing the plan handover/{f=1;next} f&&/^##/{exit} f' "$GO")"
for owner in /auto-push /yolo; do
  assert_contains "$crossing" "$owner" "Crossing: names $owner as owning its crossing"
done
assert_contains "$crossing" "\`simplify\` never crosses" "Crossing: simplify has no planner to cross"
for lane in improve refactor babysit; do
  assert_contains "$crossing" "$lane" "Crossing: names ownerless lane $lane"
done
assert_contains "$crossing" "unattended.md" "Crossing: unattended keys on unattended.md"
assert_contains "$crossing" '`> Issue:`' "Crossing: the issue /go was given is the > Issue: line"
assert_contains "$(printf '%s' "$crossing" | tr -s '[:space:]' ' ')" "files nothing" \
  "Crossing: the unattended run files nothing"
assert_contains "$crossing" "no build prompt" "Crossing: an unattended run prints no build prompt"
assert_contains "$crossing" "in place" "Crossing: an unattended run builds in place"
assert_contains "$crossing" "/system-design-planning" "Crossing: covers /system-design-planning too"
assert_contains "$crossing" "last message" "Crossing: an interactive build prompt stays last"
assert_contains "$crossing" "handed over: build prompt" "Crossing: interactive lane lines carry the marker"
assert_contains "$crossing" "not ready:" "Crossing: no caller crosses a not ready: line"
assert_not_contains "$crossing" "claimed" "D4: nothing is claimed"
for f in .agents/skills/build/SKILL.md .agents/skills/yolo/SKILL.md .agents/skills/auto-push/SKILL.md \
  "$LANES/improve.md" "$LANES/refactor.md" "$LANES/babysit.md"; do
  assert_file_contains "$f" "§ *Crossing the plan" "AC5: $f cites the crossing in /go"
done

# --- the lanes that build keep their gates ------------------------------------
assert_file_contains "$LANES/fix.md" "/tdd" "Lanes: fix builds through /debug's /tdd run"
for lane in fix improve; do
  assert_file_contains "$LANES/$lane.md" "/quality-gate" "Lanes: $lane reaches /quality-gate"
  assert_file_contains "$LANES/$lane.md" "non-skippable" "Lanes: $lane marks its gates non-skippable"
done

# --- AC11: AGENTS.md, the glossary, the .claude skills, the specs -------------
assert_file_not_matches AGENTS.md "$OLD|routine with no owning skill" \
  "AC11: AGENTS.md names no routine contract and no ownerless routine"
assert_file_contains AGENTS.md "\`improve\`, \`refactor\` or \`babysit\` started by \`/go\` with nobody watching" \
  "AC11: AGENTS.md states the unattended lane-run exception"

for term in "claim label" "consumer routine" "contract routine" "deferred routine" "run stamp" "selector"; do
  assert_file_not_matches tasks/concepts.md "^- \*\*$term\*\*" \
    "AC11: the glossary has no **$term** entry"
done
for term in "lane" "lane catalogue" "producer routine" "skill chain"; do
  entry="$(awk -v t="- **$term** " 'index($0, t) == 1 {print; exit}' tasks/concepts.md)"
  assert_contains "$entry" "$term" "AC11: the glossary keeps its **$term** entry"
  assert_eq "" "$(printf '%s' "$entry" | grep -E 'routine:|selects:|\bselect\b|\bclaim|\[routines\.skills\]' || true)" \
    "AC11: **$term** names no routine:, selects:, select, claim or [routines.skills]"
done

for f in .claude/skills/tidy/SKILL.md .agents/skills/sync/SKILL.md $(find .claude/skills/verify-task-registry -type f -name '*.md'); do
  assert_file_not_matches "$f" "[Ss]elector|task-registry (select|claim)|claim label|routine/" \
    "AC11: $f describes no selector, claim or routine branch"
done

# The files specs/routine-agnostic.md deleted, built at runtime like $OLD.
DELETED_RX='routine-prompts/|registry/(escalation|lease|rou''tines)\.py|wrap-up-session/references/rou''tines\.md|routine_''branch\.py|verify-task-registry/features/(escalate-investigation|rou''tines)\.md|tests/test-(routine-(branch|claim-lease|escalation-handoff|reproduction-e2e|selectors|skills)|task-escalation|workflow-lane|rou''tines-contract)\.sh'
stale="$(awk 'FNR==1{fm=0} /^---$/{fm++; next} fm==1 && /^  - /{print FILENAME": "$2}' specs/*.md | grep -E ": ($DELETED_RX)" || true)"
assert_eq "" "$stale" "AC11: no spec's implementation_paths names a deleted file"

for spec in category-routines github-claim-status routine-reproduction-report; do
  first_quote="$(awk 'FNR==1&&/^---$/{fm=1;next} fm&&/^---$/{fm=0;next} fm{next} /^>/{print; exit}' "specs/$spec.md")"
  assert_contains "$first_quote" "> Superseded by specs/routine-agnostic.md" \
    "AC11: specs/$spec.md opens with its Superseded line"
done

finish
