#!/bin/bash
# tests/test-review-context.sh — reviewers must be handed intent, not only a diff.
#
# A dispatched reviewer sees whatever the orchestrator improvised. Before this
# guard, one site of four specified a payload at all, so a reviewer routinely
# reviewed a diff without the spec it implements, without the acceptance criteria
# it must satisfy, and without the list of decisions the user already made. The
# failure is silent in the worst way: the review still runs and still reports
# findings, so a re-litigated `TODO(shortcut):` is indistinguishable from a real
# defect.
#
# What can be pinned statically is the *instruction* — that each dispatch site
# names the contract, that the contract enumerates its items, and that each
# persona declares its intake. Whether a given runtime call actually carried them
# is not observable from disk, the same limit the tier floors have.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

# The skill FILES that dispatch a reviewer. `/wrap-up-session` is NOT a dispatch
# site: it reuses the quality-gate receipt and dispatches no reviewer agent of
# its own (issue #188). `/sweep` is NOT a dispatch site either: it runs its
# engine inline and reaches a reviewer only through
# `/software-design-expert-review --scope tree`, whose repo survey is an
# exception to the *subject* of items 2/3/6 -- a repo survey has no session to
# describe -- never to stating them. `/system-design-planning` is NOT a
# dispatch site since specs/spec-review.md AC10: its Step 5 invokes
# `/spec-review`, which is.
DISPATCH_SITE_FILES="skills/quality-gate/SKILL.md skills/software-design-expert-review/SKILL.md skills/spec-review/SKILL.md"

REVIEW_BRIEFS=".agents/skills/quality-gate/references/reviewer.md .agents/references/adversarial-review.md .agents/skills/software-design-expert-review/references/red-flags.md"

# --- 1. The contract exists, in one place ------------------------------------
# Canonical rather than copied into each skill: #61 removed four model IDs that
# had been duplicated across three files because the copies nobody updates are
# the ones that go stale. A seven-item payload list is a bigger version of that.
assert_file_matches .agents/references/review-dispatch-contract.md '^## The seven items' \
  "ReviewContext: review-dispatch-contract.md has the seven-items section"

# Each payload item, pinned individually. A section heading alone would stay green
# with the table emptied.
assert_prose_contains .agents/references/review-dispatch-contract.md 'the AC list verbatim' \
  "ReviewContext: contract requires the acceptance criteria, not just the spec path"
assert_prose_contains .agents/references/review-dispatch-contract.md '[AMBIGUITY]' \
  "ReviewContext: contract requires the ambiguity lines from this run"
assert_prose_contains .agents/references/review-dispatch-contract.md 'TODO(shortcut):' \
  "ReviewContext: contract requires the shortcut markers"
assert_prose_contains .agents/references/review-dispatch-contract.md 'issues **introduced** by this session' \
  "ReviewContext: contract passes the scope boundary to the agent"
assert_prose_contains .agents/references/review-dispatch-contract.md 'Large-Artifact Handoff' \
  "ReviewContext: contract defers to the truncate-with-pointer convention for the diff"

# --- 2. Empty must be distinguishable from absent ----------------------------
# A reviewer handed no deferral list cannot tell "nothing was deferred" from
# "nobody told me", and the safe reading of the ambiguous case is to re-flag
# everything -- which is the noise this contract removes. Same hazard class as the
# vacuous `assert_not_contains` closed in #61.
assert_prose_contains .agents/references/review-dispatch-contract.md 'deferrals: none' \
  "ReviewContext: contract requires an explicit empty marker for deferrals"
assert_prose_contains .agents/references/review-dispatch-contract.md 'distinguish **empty** from **absent**' \
  "ReviewContext: contract states the absent-vs-empty rule as a rule"

# --- 3. Intent is shared; conclusions are not --------------------------------
# The load-bearing half. Sharing the builder's reasoning would import the priors
# the fresh context exists to keep out, and the reviewer would return the
# builder's verdict as its own. The needles name the *reason*, not the slogan:
# a section that says "share intent" without saying why is one edit from being
# widened to "share everything".
assert_prose_contains .agents/references/review-dispatch-contract.md '**Share intent** — spec, acceptance criteria' \
  "ReviewContext: contract says intent is shared"
assert_prose_contains .agents/references/review-dispatch-contract.md 'Withhold conclusions' \
  "ReviewContext: contract says conclusions are withheld"
assert_prose_contains .agents/references/review-dispatch-contract.md 'would import exactly those priors' \
  "ReviewContext: contract explains why conclusions are withheld"

# --- 4. Anchor 75 has a named dependency and a way out ------------------------
# The anchor already says correctness "turns on a caller, config, or runtime value
# outside the reviewed scope" -- and then nothing tells the reviewer to go read it.
# So findings park at 75, where the Apply Gate reports and never applies them,
# even when one grep would settle it. Two rules close that: name the dependency,
# then resolve it.
assert_prose_contains .agents/references/finding-model.md 'must **name** the specific caller, config key, or runtime value' \
  "ReviewContext: a finding at 75 must name what it depends on"
assert_prose_contains .agents/references/finding-model.md 'without naming one is a `50`' \
  "ReviewContext: an unnamed dependency demotes to 50"
assert_prose_contains .agents/references/finding-model.md 'promote to `100` with a second `evidence` line' \
  "ReviewContext: the verification path resolves a 75 rather than parking it"
assert_prose_contains .agents/references/finding-model.md 'must say what stopped the check' \
  "ReviewContext: a finding held at 75 states why it could not be verified"

# --- 5. Verification is the only promotion (#507) --------------------------
# Agreement promotion is gone: two passes over one diff merge into one finding at
# the anchor its evidence earns. Verification still promotes, on evidence, in one
# context.
assert_prose_contains .agents/references/finding-model.md 'Verification is the only promotion' \
  "ReviewContext: finding-model.md makes verification the only promotion"
assert_prose_contains .agents/references/finding-model.md 'promotes on *evidence*' \
  "ReviewContext: verification promotes on evidence, so one context suffices"
assert_prose_contains .agents/references/finding-model.md 'Agreement promotes nothing' \
  "ReviewContext: agreement between reviewers promotes nothing"
assert_prose_contains .agents/references/review-dispatch-contract.md 'A fork is never a reviewer' \
  "ReviewContext: the contract forbids forks as reviewers"

# --- 6. Every dispatch site cites the contract and its empty markers ----------
# Pinned per tree, not once: the `.agents` -> `.claude` copy is a plain `cp`, and
# a site updated canonically but not copied ships the old prompt to Claude Code
# while the test reads the fixed one. Parity tests catch a diff, not a stale pair
# that was never re-copied -- so both are named here.
for tree in .agents; do
  for site in $DISPATCH_SITE_FILES; do
    f="$tree/$site"
    # Prose, not literal: the citation is a sentence and wraps. A wrap-fragile
    # needle here would fail on reflow and teach the next author to delete it.
    assert_prose_contains "$f" '/references/review-dispatch-contract.md`' \
      "ReviewContext: $f cites the Review Dispatch Contract"
    assert_file_contains "$f" 'deferrals: none' \
      "ReviewContext: $f passes an explicit empty marker for deferrals"
    assert_file_contains "$f" 'no spec —' \
      "ReviewContext: $f passes an explicit marker when there is no spec"
  done
done

# --- 6b. Wrap-up is no longer a dispatch site --------------------------------
# Before #188, wrap-up carried two reviewer-dispatch sites (Step 4 and the
# Parallel Code Review enhancement) and cited the contract at both. It now
# reuses the quality-gate receipt instead, so it dispatches no review persona
# and carries no Review Payload or Parallel Code Review path. The needles below
# target the dispatch machinery itself, not the sentence that documents its
# absence -- that sentence names `code-reviewer`/`critic`/`security-reviewer`
# on purpose, to say wrap-up dispatches none of them.
# The reference files SKILL.md delegates to are scanned too: moving text out
# of SKILL.md must not move a dispatch path out of the check's sight.
for f in .agents/skills/wrap-up-session/SKILL.md .agents/skills/wrap-up-session/references/*.md; do
  for needle in 'Review Payload' 'Parallel Code Review' 'Dispatch Disclosure' \
                'Finding Classification' 'Agent assignments:'; do
    assert_not_contains "$(cat "$f")" "$needle" \
      "ReviewContext: $f no longer carries '$needle' — wrap-up dispatches no reviewer"
  done
  assert_file_not_matches "$f" '^### Pass [0-9]' \
    "ReviewContext: $f no longer defines its own review passes"
done

# --- 7. Each reviewer brief declares its intake ------------------------------
# Anthropic's multi-agent guidance requires four things of a sub-agent prompt:
# objective, output format, tools/sources, boundaries. Without the last two each
# agent improvises its own scope -- and a reviewer that decides its own scope is
# the one that reports pre-existing patterns as this session's defects.
for f in $REVIEW_BRIEFS; do
    assert_file_matches "$f" '^## What you are given and what you fetch' \
      "ReviewContext: $f declares its intake section"
    # Anchored at line start. `assert_file_contains` is a substring match and
    # `**Never out of scope**:` contains `Out of scope`, so the unanchored needle
    # stayed green with the entire boundary paragraph deleted from the one brief
    # that also carries a carve-out. Found by probing, not by reading.
    assert_file_matches "$f" '^\*\*Out of scope\*\*' \
      "ReviewContext: $f states its boundary"
    assert_file_matches "$f" '^\*\*Given to you\*\*' \
      "ReviewContext: $f states what it will be handed"
    assert_file_contains "$f" 'Fetch yourself' \
      "ReviewContext: $f says what to fetch itself"
    assert_prose_contains "$f" '/references/review-dispatch-contract.md`' \
      "ReviewContext: $f points at the contract it is the receiving end of"
    assert_file_contains "$f" 'deferrals: none' \
      "ReviewContext: $f knows an empty deferral list from a missing one"
done

# The Ceiling-in-a-table-cell rule lives in tests/test-model-tiers.sh section 8b,
# not here. An earlier draft asserted it in both files and called that redundancy;
# probing showed this copy was strictly weaker (it required exact single spacing,
# so `|Design review | sonnet |` walked past it while 8b caught it). Two guards
# where one is weaker is not two witnesses -- it is one witness and a decoy that
# makes the pair look stronger than it is.


# --- 8. The reference is read beside the skill, never from the project (D19) --
# specs/plugin-resolved-payload.md: the skill body and its reference come from
# one install, so a project's vendored (possibly stale) .agents/references/ is
# never consulted; a missing file refuses the dispatch rather than sending a
# reviewer with no output format. /sweep reads the same reference.
# The rule lives once, in the contract (#498); each dispatch site cites it.
for f in .agents/references/review-dispatch-contract.md .agents/skills/sweep/SKILL.md; do
  flat="$(tr -s '[:space:]' ' ' < "$f")"
  assert_contains "$flat" 'references/finding-model.md' \
    "D19: $f reads the reference installed with the skill"
  assert_contains "$flat" 'the copy installed with' \
    "D19: $f reads the copy installed with the skill, not the project's"
  assert_contains "$flat" 'review dispatch refused: finding-model.md not found beside this skill — reinstall jplugin' \
    "D19: $f refuses when the installed reference is missing"
done
assert_contains "$(tr -s '[:space:]' ' ' < .agents/references/review-dispatch-contract.md)" \
  "A project's vendored \`.agents/references/\` is never read" \
  "D19: the contract never reads the project's copy"
assert_contains "$(tr -s '[:space:]' ' ' < .agents/references/review-dispatch-contract.md)" \
  "pastes its § *Emission format* into the prompt verbatim" \
  "D19: the contract pastes the emission format verbatim"
for f in $DISPATCH_SITE_FILES skills/sweep/SKILL.md; do
  f=".agents/$f"
  flat="$(tr -s '[:space:]' ' ' < "$f")"
  assert_not_contains "$flat" '${CLAUDE_PLUGIN_ROOT}/.agents/references/' \
    "D19: $f has no lookup order through the project's copy"
done
for f in $DISPATCH_SITE_FILES; do
  f=".agents/$f"
  flat="$(tr -s '[:space:]' ' ' < "$f")"
  assert_contains "$flat" 'review-dispatch-contract.md` § *Item 7 is read, not remembered*' \
    "D19: $f cites the contract's item-7 rule instead of restating it"
  assert_eq "0" "$(grep -c 'is never read' "$f")" \
    "D19: $f does not restate the item-7 rule (#498)"
done

# --- 9. Every finding carries a failure case (AC1) ---------------------------
# `evidence:` proves the reviewer read a line; it does not prove the line fails.
# `failure:` names the input and the wrong result, so a finding with no failure
# case is capped the same way one with no evidence is. The emission format is
# pinned as adjacent lines: a `failure:` line that drifts away from `evidence:`
# is one a parser reading the block in order no longer sees.
fm=.agents/references/finding-model.md
fm_flat="$(tr -s '[:space:]' ' ' < "$fm")"
assert_eq "1" "$(grep -A1 '^  evidence: ' "$fm" | grep -c '^  failure: ')" \
  "AC1: finding-model.md emission format shows failure: directly under evidence:"
assert_contains "$fm_flat" 'A finding with no `failure:` line is capped at `50`' \
  "AC1: finding-model.md § Gates caps a finding with no failure: at 50"
gates="$(section_body "$fm" '## Gates')"
assert_contains "$gates" '`failure:`' \
  "AC1: the failure: cap lives in § Gates"

finish
