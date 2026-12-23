# tests/test-doc-conventions.sh — documentation invariants across skills/config.
# Extended as P2/P4/P5 land. Pure grep assertions; no temp state.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"
under_test .agents/skills >/dev/null

# `flatten`, `first_pos` and `section_body` for the whole-file order and section checks below come from lib.sh.

# --- M3: retired store — the old monolith files have no live references ------
# INVERTED from the pre-M3 assertion that /build and /checkpoint reference
# tasks/memory.md. The store is now tasks/solutions/ + tasks/history.md; only
# tasks/archive/ and specs/ may name the retired files. Detection logic (e.g.
# /sync, session-start.sh) constructs the paths instead of naming them literally,
# so this sweep stays strict.
# Every swept root must exist — the `|| true` below absorbs grep's no-match
# exit, but it would also absorb a missing-path error, letting a renamed root
# silently shrink the sweep's coverage.
for root in .agents \
            CLAUDE.md AGENTS.md README.md install.sh project-template; do
  assert_file_exists "$root" "M3: sweep root $root exists (sweep coverage intact)"
done
# Each sweep below runs through assert_sweep_empty against a positive control
# kept here: a file holding one line its pattern must match, so a sweep whose
# pattern stopped finding what it is for cannot report an empty result as green.
SWEEP_CTL="$(fixture_dir)"
for old in "tasks/memory.md" "tasks/lessons.md" "tasks/bugs.md"; do
  printf 'see %s for details\n' "$old" > "$SWEEP_CTL/m3.md"
  assert_sweep_empty "M3: no live reference to $old" "$SWEEP_CTL/m3.md" \
    -- grep -rlF --exclude-dir=worktrees "$old" -- .agents \
      CLAUDE.md AGENTS.md README.md install.sh project-template
done
# /build's own grep of tasks/solutions/ was deleted (specs/lean-build-skill.md): AGENTS.md's
# Session Start Checklist states it for every session.
for f in .agents/skills/checkpoint/SKILL.md AGENTS.md; do
  assert_file_contains "$f" "tasks/solutions" "M3: $f references the typed store"
done

# --- Task 5 (P2): both build copies checkpoint at task boundaries ---
for f in .agents/skills/build/SKILL.md; do
  assert_file_contains "$f" "Task-boundary checkpoint" "Task5: $f checkpoints at task boundary"
  assert_file_contains "$f" "pre-compact.sh" "Task5: $f reuses the shared PreCompact flush"
done

# --- Task 7 (P3): a fresh context is one strategy reset, rebuilt from the durable record ---
for f in .agents/skills/build/SKILL.md; do
  assert_prose_contains "$f" "a fresh context: \`/refresh\`, then the next attempt from the durable record" "Task7: $f resets into a fresh context through /refresh"
done

# --- Task 6 (P3): /refresh registered in the README table (the one skills catalog) ---
assert_file_contains "README.md" "\`/refresh\`" "Task6: README skills table lists /refresh"

# --- Task 9 (P5): Large-Artifact Handoff convention + references ---
assert_file_contains "AGENTS.md" "Large-Artifact Handoff" "Task9: AGENTS.md defines the convention"
assert_file_contains "AGENTS.md" "truncate with a" "Task9: AGENTS.md states truncate-with-pointer"
for f in .agents/skills/build/references/parallel-dispatch.md .agents/skills/verify-deployment/SKILL.md; do
  assert_file_contains "$f" "Large-Artifact Handoff" "Task9: $f references the convention"
done

# --- visual-recap: documentation contract present in both tree copies ---
for f in .agents/skills/visual-recap/SKILL.md; do
  for token in "name: visual-recap" "argument-hint:" "Skip when trivial" \
               "true by construction" "git diff" "--name-status" "--stat" \
               "data-model" "api-endpoint" "file-tree" "keychange-" \
               "scripts/visual-render.py" "tasks/recaps/"; do
    assert_file_contains "$f" "$token" "visual-recap: $f contains '$token'"
  done
done

# --- visual-plan: documentation contract present in both tree copies ---
# The renderer token was `../visual-recap/scripts/visual-render.py` until
# test-skill-references.sh surfaced it as an escaping path: the Bash tool's cwd is
# the project root, so `../visual-recap/...` resolved OUTSIDE the repo and the
# documented command could never have run. This suite passed anyway because
# test-visual-render.sh invokes the script by an explicit absolute path -- a green
# suite over a broken skill. The pin is updated to the canonical-tree path that
# actually resolves; it is not relaxed.
for f in .agents/skills/visual-plan/SKILL.md; do
  for token in "name: visual-plan" "argument-hint:" "Skip when trivial" \
               "read-only" "specs/" ".plan.html" \
               "<this skill>/scripts/plan_render.py" "Open questions" \
               "<spec>:<line>: <reason>"; do
    assert_file_contains "$f" "$token" "visual-plan: $f contains '$token'"
  done
done


# --- system-design-planning: documentation contract present in both tree copies ---
# The skill replaces /brainstorm -> /plan for boundary-crossing changes, so the
# pins are the handoffs that make it interchangeable with /plan downstream: the
# fixed section order of the spec it writes, the registry-only intake and filing,
# the shared renderer, the approval gate wording, and the plan block /build reads.
for f in .agents/skills/system-design-planning/SKILL.md; do
  for token in "name: system-design-planning" "argument-hint:" \
               "disable-model-invocation: false" \
               "Skipping system-design-planning:" \
               "task-registry.py show" \
               "<this skill>/../visual-plan/scripts/plan_render.py" ".plan.html" \
               "references/review-card.md" "templates/architecture-spec-template.md" \
               "### Slice" "UNVERIFIED"; do
    assert_file_contains "$f" "$token" "system-design-planning: $f contains '$token'"
  done
  # The four elements plus the build order, in the order the spec table lists them.
  # Pinned by ORDER, not by count: a reflow that swaps constraints below data
  # models silently changes what the reviewer reads first.
  flat_sdp="$(flatten "$f")"
  prev=""
  for needle in '| Constraints |' '| System design |' '| Component contracts |' '| Data models |' '| Build order |'; do
    if [ -n "$prev" ]; then
      assert_precedes "$flat_sdp" "$prev" "$needle" \
        "system-design-planning: $f lists the elements in dependency order ($prev before $needle)"
    fi
    prev="$needle"
  done
  # The gate: nothing is filed or built in this session; the reviewer approves
  # by starting the build session with the printed prompt instead.
  assert_contains "$flat_sdp" \
    "Nothing is filed and nothing is built in the planning session. The reviewer starts the build session with the build prompt." \
    "system-design-planning: $f carries the approval iron law"
  assert_file_contains "$f" "filed in the planning session" \
    "system-design-planning: $f's Red Flag names filing in the planning session"
  # The path is printed before the gate asks, so the reviewer opens the file
  # the approval attaches to. Pinned by ORDER: the line must precede Step 7.
  assert_precedes "$flat_sdp" '✓ Visual written:' '### 7. Review Loop' \
    "system-design-planning: $f prints the render path before the gate"
  # Every intake form the skill accepts is in the hint, so a caller sees them.
  assert_file_contains "$f" 'argument-hint: "[#issue | task-id | feature idea or problem statement]"' \
    "system-design-planning: $f advertises every intake form"
  # Tracker access is registry-only (AGENTS.md § Task Tracking); a direct gh
  # call is the regression this pin exists to catch.
  assert_file_not_matches "$f" '\bgh (issue|api|pr)\b' \
    "system-design-planning: $f never calls gh directly"
done

# The spec template is the section order every design inherits; the review
# card is the 25 dependency-ordered questions the self-review walks. Both are
# pinned by the smallest falsifiable unit — heading order and question ids —
# never by prose.
tmpl=.agents/skills/system-design-planning/templates/architecture-spec-template.md
assert_eq "Summary Problem Constraints System design Component contracts Data models Interfaces Risks Build order Decisions Open questions Acceptance Criteria Implementation Paths" \
  "$(grep '^## ' "$tmpl" | tr -d '\r' | sed 's/^## //' | paste -sd ' ' -)" \
  "system-design-planning: spec template carries the thirteen sections in order"
# specs/aposd-first-build.md AC9: both templates carry the optional § Interfaces
# section with its five fields.
for f in "$tmpl" .agents/skills/plan/SKILL.md; do
  assert_file_contains "$f" "## Interfaces" "interfaces: $f carries the section"
  for field in "Path:" "Hides:" "Interface:" "Alternative considered:" "Depth:"; do
    assert_file_contains "$f" "**$field**" "interfaces: $f carries the $field field"
  done
done
card=.agents/skills/system-design-planning/references/review-card.md
assert_eq "C1 C2 C3 C4 C5 S1 S2 S3 S4 S5 K1 K2 K3 K4 K5 D1 D2 D3 D4 D5 B1 B2 B3 B4 B5" \
  "$(grep -oE '^\| [CSKDB][1-5] ' "$card" | tr -d '| ' | paste -sd ' ' -)" \
  "system-design-planning: review card carries the 25 questions in dependency order"
# The plan block nests TDD rows under a registry row; /build must know not to
# build that row, or the first design plan dispatches a coder against a title.
for tree in .agents; do
  assert_file_contains "$tree/skills/build/SKILL.md" "slice header" \
    "system-design-planning: $tree/build names the slice header row it must not build"
done
# Registration in the one listing a new skill must appear in (the AGENTS.md
# managed block carries no skills table and the banner lists none — README is
# the one catalog).
assert_file_contains "README.md" "\`/system-design-planning\`" \
  "system-design-planning: README skills table lists it"

# --- tidy: harness-hygiene contract present in both tree copies ---
# specs/tidy-skill.md. /tidy is neither a producer nor a consumer under the
# routine contract: it fixes Tier 0 tree content in place, prints Tier 1
# remedies as commands, and files Tier 2 through the registry. The pins are the
# laws that keep it from doing more than that -- clean tree, red suite first, a
# retired set computed from history, the operator's machine untouched, no
# worktree removed without forge evidence -- plus the filing block the consumer
# routines' selectors depend on. Pinned by the smallest falsifiable unit: a
# frontmatter key, a table row, a flag, a section heading order.
for f in .claude/skills/tidy/SKILL.md; do
  for token in "name: tidy" 'argument-hint: "[--report] [--check <name>[,<name>]]"' \
               "disable-model-invocation: false" "harness: claude" \
               "neither a producer nor a consumer" \
               "Tier 0" "Tier 1" "Tier 2" \
               "git log --no-renames --diff-filter=D" \
               "bash install.sh" "installed_plugins.json" \
               "never executed by the skill" "Never delete unmerged work" "forge evidence" \
               "squash-merge" "git branch --merged" \
               "task-registry.py upsert" "--derive-id tidy --source" "--fold-title" \
               "--label documentation" "--label tech-debt" "discovered: tidy" \
               "publication pending" "is not a destination" \
               "require_write_approval = false" "TASK_REGISTRY_TRUSTED_CONFIG=1" \
               "external issue is the record" \
               "git status --porcelain" \
               "Clean tree or stop" "Red suite first" "One concern per commit" \
               "Never on the default branch" \
               "tasks/sweeps/<YYYY-MM-DD>-tidy.md" "opens no pull request" \
               "/tidy --report" "/tidy --check" \
               "no commits, no \`upsert --apply\`" "never folded into" \
               "## Allowlist" "CLAUDE.local.md — " "installed:" "graphify — " \
               "'.claude/skills/*/SKILL.md'" "headRefOid" "--untracked-files=no" \
               "is-shallow-repository" "detached" \
               "unshipped, provenance unknown"; do
    assert_file_contains "$f" "$token" "tidy: $f contains '$token'"
  done
  flat_tidy="$(flatten "$f")"
  # AC-2: nine checks, each a table row naming the surfaces it reads, and a
  # surface the host repository lacks is skipped rather than reported.
  for check in suite inventory retired installed refs worktrees strays registers graph; do
    assert_file_matches "$f" "^\| \`$check\` \|" \
      "tidy: $f defines the \`$check\` check as a table row"
  done
  tidy_checks="$(awk '/^### The checks$/ { p = 1; next }
    p && /^## / { exit }
    p' "$f" | tr -d '\r' | sed -n 's/^| `\([a-z]*\)` |.*/\1/p')"
  assert_contains " $(printf '%s ' $tidy_checks)" " graph registers shortcuts tools " \
    "tidy: the check list is read from $f's check table (non-vacuity)"
  # #561: the always-loaded description counted nine checks while the table
  # held eleven; it points at the table instead of restating it.
  tidy_description="$(sed -n 's/^description: //p' "$f" | head -1)"
  assert_contains "$tidy_description" "check table" \
    "tidy: the description points at the check table (non-vacuity)"
  assert_false "tidy: the description gives no check count that can drift from the table" -- \
    bash -c 'printf "%s" "$1" | grep -qiE "(eight|nine|ten|eleven|twelve) checks"' _ "$tidy_description"
  # The banner lists no skills since specs/single-instruction-file.md slice 3, so
  # it is not an inventory surface any more.
  assert_file_not_matches "$f" 'SKILLS AVAILABLE' \
    "tidy: $f inventory no longer reads a banner skills list"
  assert_file_matches "$f" '^\| `graph` \| `command -v graphify`' \
    "tidy: $f graph check reads graphify and the graph file"
  assert_file_matches "$f" '^\| `registers` \| `tasks/todo.md`, `tasks/checkpoint.md` \|' \
    "tidy: $f registers reads the task registers"
  assert_contains "$flat_tidy" "skipped with a note" \
    "tidy: $f skips a missing surface instead of reporting it"
  # AC-4: history is exempt from the retired sweep.
  assert_contains "$flat_tidy" "outside \`tasks/\` and \`specs/\`" \
    "tidy: $f exempts tasks/ and specs/ from the retired check"
  # AC-5: the machine is the operator's -- the prohibition names its objects.
  assert_contains "$flat_tidy" "**never modifies** \`~/.claude/\` or \`~/.agents/\`" \
    "tidy: $f never modifies the installed copies"
  # AC-7: the label mapping, not the two labels' presence.
  assert_contains "$flat_tidy" "Documentation drift → \`--label documentation\`" \
    "tidy: $f maps documentation drift to the documentation label"
  assert_contains "$flat_tidy" "→ \`--label tech-debt\` (selected by \`fix\`)" \
    "tidy: $f maps structural drift to the tech-debt label"
  # AC-8: the write-policy table and its one excluded destination.
  assert_contains "$flat_tidy" "local record is canonical" \
    "tidy: $f states the local-canonical row of the write policy"
  assert_contains "$flat_tidy" "\`tasks/backlog.md\` is not a destination" \
    "tidy: $f refuses backlog.md as a destination"
  # AC-9: tracker access is registry-only. The repo-wide coupling guard below
  # covers this too; the explicit pin names the skill when it regresses.
  assert_file_not_matches "$f" "gh issue|/rest/api/" \
    "tidy: $f never calls a tracker's task API"
  assert_file_not_matches "$f" "gh pr (create|merge)" \
    "tidy: $f opens no pull request itself"
  # AC-10: the default branch is named, not implied.
  assert_contains "$flat_tidy" "\`master\`/\`main\`" \
    "tidy: $f names the default branches it refuses to commit on"
  # AC-11: the six session-record sections in /sweep's order. Pinned by ORDER:
  # a consumer routine reads *Filed* by position in the record, not by search.
  prev=""
  for needle in '**Scope**' '**Coverage gaps**' '**Filed**' '**Unverified**' '**Independence**' '**Step ledger**'; do
    if [ -n "$prev" ]; then
      assert_precedes "$flat_tidy" "$prev" "$needle" \
        "tidy: $f lists the six record sections in /sweep's order ($prev before $needle)"
    fi
    prev="$needle"
  done
  # Law 8: every allowlist entry carries a reason. An entry is a non-blank line
  # inside the fence under the Allowlist heading; a bare path is not an entry.
  bare_entries="$(awk '
    /^## Allowlist/ { on = 1; next }
    on && /^## /     { on = 0 }
    on && /^```/     { fence = !fence; next }
    on && fence && NF && !/ — / { bad++ }
    END { print bad + 0 }
  ' "$f")"
  assert_eq "0" "$bare_entries" "tidy: $f allowlist entries all carry a reason"
done
# Registration in the one listing a new skill must appear in. AGENTS.md
# carries no skills table and the banner lists none, so neither is a listing
# here -- the same rule the skill's own `inventory` check applies to a missing
# surface.
# /tidy is this repository's own skill (.claude/skills/), so it has no table
# row; the README names it beside the table instead.
assert_file_contains "README.md" '`/tidy` (the harness-hygiene sweep, run by hand)' \
  "tidy: README names it beside the skills table"

# --- Banned construct: load-time shell pre-resolution in skill bodies ---
# A SKILL.md line of the form  !`cmd`  runs cmd when the SKILL LOADS and inlines
# its stdout. It is banned outright here for two reasons that cannot be guarded
# around:
#   1. It is Claude-Code-only. On Pi the line is inert literal text, so any skill
#      depending on the inlined value is already broken on the other harness.
#   2. On Claude Code a non-zero exit ABORTS skill load with a user-facing error.
#      Every plausible use is git/gh context (`git rev-parse`, `gh pr view`) whose
#      non-zero exit is a NORMAL state -- no PR yet, detached HEAD, not a repo --
#      so the ordinary case would break the skill. The POSIX guards that force
#      exit 0 (`2>/dev/null || echo X`) then fail to PARSE under PowerShell.
# Gather context at runtime with one argv-style command per tool call instead.
# The `!\[` exclusion keeps markdown image syntax from matching.
# One ERE for "a !` that no `![` precedes on its line": the prefix may hold `!`
# only when the next character is not `[`.
printf 'Run !`git status` before the skill loads.\n' > "$SWEEP_CTL/preresolved.md"
assert_sweep_empty "BannedConstruct: no skill has a load-time !\`cmd\` pre-resolution" "$SWEEP_CTL/preresolved.md" \
  -- grep -rnE --include='*.md' --exclude-dir=worktrees '^([^!]|![^[])*![`]' -- .agents/skills

# --- Tier 2 (M1): independence accounting -----------------------------------
# Corroboration is only evidence when the findings came from separately
# dispatched contexts. The regression this guards is a skill quietly promoting a
# finding because two lenses inside ONE context agreed.
# These docs are hard-wrapped prose, so a pinned multi-word phrase can straddle a
# newline. Match against a whitespace-collapsed rendering: the guard is about the
# rule being stated, not about where the paragraph happens to wrap.
#
# `tr -d '\r'` first, and it is not optional. These files are checked out with CRLF
# on Windows, so collapsing only '\n' leaves the '\r' behind and "dispatched\r
# contexts" never matches "dispatched contexts". Without it the guard passes in a
# worktree whose files were authored with LF and fails on a fresh clone of the same
# commit -- which is exactly what it did.

# specs/single-fresh-reviewer.md AC5: agreement promotion and its accounting are
# gone; verification is the only promotion, and the taxonomy says so.
assert_file_not_matches ".agents/references/finding-model.md" '^## Independence Accounting' \
  "M1: finding-model.md has no Independence Accounting section"
assert_contains "$(flatten .agents/references/finding-model.md)" "Verification is the only promotion" \
  "M1: finding-model.md makes verification the only promotion"
printf 'see finding-model.md § *Independence Accounting* and § *Dispatch Disclosure*\n' > "$SWEEP_CTL/independence.md"
assert_sweep_empty "M1: nothing under .agents or AGENTS.md cites Independence Accounting or Dispatch Disclosure" \
  "$SWEEP_CTL/independence.md" -- grep -rnE 'Independence Accounting|Dispatch Disclosure' -- .agents AGENTS.md

taxonomy="$(sed -n '/^## Review Gate Taxonomy/,/^## Core Principles/p' AGENTS.md | tr -d '\r' | tr '\n' ' ' | tr -s ' ')"
assert_contains "$taxonomy" "agreement between reviewers promotes nothing" \
  "M1: Review Gate Taxonomy states that agreement promotes nothing"
assert_contains "$taxonomy" "a fork is never a reviewer" \
  "M1: Review Gate Taxonomy forbids forks as reviewers"
assert_contains "$taxonomy" "Finding Model" \
  "M1: Review Gate Taxonomy cross-references the Finding Model"

# --- Tier 2 (M2): four-axis findings in the finding model and both review skills -----
# Each axis, enum value, and confidence anchor is pinned as its own token. A
# dropped enum value is exactly what would let an unsure finding auto-apply, and
# it is invisible in a whole-block snapshot. `wrap-up-session` is not among them
# since #188: it dispatches no reviewer of its own and applies no finding, so it
# defines none of this machinery -- `/quality-gate` is the one place a finding
# is classified. `/quality-gate` is not among them since #372 either: it reads
# finding-model.md before Phase 1 and cites its sections instead of restating
# them, so its pins are the citations and the apply conjunction, below.
for f in .agents/references/finding-model.md \
         .agents/skills/software-design-expert-review/SKILL.md; do
  flat="$(flatten "$f")"
  for axis in severity confidence autofix_class owner; do
    assert_contains "$flat" "\`$axis\`" "M2: $f defines the \`$axis\` axis"
  done
  for value in gated_auto manual advisory release; do
    assert_contains "$flat" "\`$value\`" "M2: $f names the \`$value\` enum value"
  done
  for anchor in 50 75 100; do
    assert_contains "$flat" "\`$anchor\`" "M2: $f names confidence anchor \`$anchor\`"
  done
  # Evidence gate: 75+ requires file:line, and its absence demotes rather than drops.
  assert_contains "$flat" "file:line" "M2: $f requires file:line evidence"
  assert_contains "$flat" "demote" "M2: $f demotes on missing evidence"
  # Apply gate: the conjunction is the gate. Either half alone is the bug.
  assert_contains "$flat" "confidence >= 75" "M2: $f gates auto-apply at anchor 75+"
  # Backwards compatibility: an old single-axis finding is neither applied nor lost.
  assert_contains "$flat" "no \`confidence\`" \
    "M2: $f handles a finding arriving with no confidence"
  # Synthesis never widens the autofix class on disagreement.
  assert_contains "$flat" "more conservative" \
    "M2: $f takes the more conservative autofix_class on disagreement"
done

# /quality-gate classifies findings from the home: § Finding Model cites each
# section it applies, reads the file before Phase 1, and keeps the apply
# conjunction where its phases apply findings.
QG_FM="$(section_body .agents/skills/quality-gate/SKILL.md "## Finding Model")"
for heading in "Four axes" "Emission format" "Confidence anchors" "Gates"; do
  assert_contains "$QG_FM" "§ *$heading*" \
    "M2: quality-gate § Finding Model cites finding-model.md § $heading"
done
assert_contains "$QG_FM" "<this skill>/../../references/finding-model.md" \
  "M2: quality-gate § Finding Model names finding-model.md as the home"
assert_contains "$QG_FM" "Read it before Phase 1" \
  "M2: quality-gate reads finding-model.md before Phase 1"
assert_contains "$QG_FM" '`gated_auto` **and** `confidence >= 75`' \
  "M2: quality-gate gates auto-apply on gated_auto and anchor 75+ together"
assert_contains "$QG_FM" "the home holds every rule" \
  "M2: quality-gate's Apply Gate defers to the full rule list in the home"
assert_contains "$QG_FM" "stops before Phase 1 with the refusal" \
  "M2: quality-gate stops before Phase 1 when finding-model.md resolves nowhere"
assert_file_matches .agents/skills/quality-gate/SKILL.md '^## Claude Code Enhancements' \
  "M2: the lookup order quality-gate § Finding Model points at still exists"
# The home is not restated: no anchor-table row and no gate bullet from it.
for copy in "| \`100\` |" "| \`75\` |" "| \`50\` |" "demotes" "more conservative" "no \`confidence\`" \
            "capped at" "promotes" "**must** carry \`evidence\`" "| \`severity\` |"; do
  assert_not_contains "$QG_FM" "$copy" \
    "M2: quality-gate § Finding Model does not restate finding-model.md ('$copy')"
done

# /quality-gate reviews in one fresh context (specs/single-fresh-reviewer.md
# AC1-AC3): it mints the nonce, forbids a fork, and lets an inline review through
# only at HOLD, for the owner to approve.
QG_FLAT="$(flatten .agents/skills/quality-gate/SKILL.md)"
for token in "receipt.py nonce" "A fork is never a reviewer" "### 1.5 Inline review" \
             "only the owner's \`receipt.py approve\` makes it valid" "Never approve it yourself" \
             "(lens: <name>)" "even when it reports \`none\`" "### 1.4 Depth knob: a second pass" \
             "deduplicate them" "Two passes are the most the receipt accepts" \
             "runs only when Phase 2 disputed one" "UPHOLD" "REJECT" "Never pass \`subagent_type: fork\`"; do
  assert_contains "$QG_FLAT" "$token" "M1: /quality-gate says '$token'"
done
assert_not_contains "$QG_FLAT" "Review independence:" "M1: /quality-gate no longer emits an independence line"

# /software-design-expert-review states how it ran, and promotes nothing on
# agreement between batches. It must also stop telling the agent to emit the old
# single-axis format -- that instruction would override the persona and degrade
# every finding to anchor 50.
for f in .agents/skills/software-design-expert-review/SKILL.md; do
  assert_file_contains "$f" "Review dispatch:" \
    "M1: $f emits the dispatch line in its output block"
  assert_contains "$(flatten "$f")" "agreement promotes nothing" \
    "M1: $f promotes nothing on agreement between batches"
  assert_false "M2: $f must not instruct the agent to emit single-axis findings" \
    -- grep -qF 'format only."' "$f"
done

# --- Tier 2 (M2): unattended loops route a non-auto-appliable MUST-FIX -------
# The apply gate narrows what may be auto-applied, so a MUST-FIX can now be
# unappliable. In an unattended loop that must reach the existing FAIL/STOP
# path, never a user prompt.
for f in .agents/skills/yolo/SKILL.md \
         .agents/skills/auto-push/SKILL.md; do
  assert_file_contains "$f" "gated_auto" \
    "M2: $f states how a non-gated_auto MUST-FIX is routed"
done

# --- /wrap-up-session re-syncs a stale PR description ------------------------
# `gh pr create` writes the body once. Later commits falsify it and nothing
# re-reads it, so a PR can keep advertising a defect as deferred after the commit
# that fixed it already landed -- observed on PR #55. Two things are pinned: that
# the step exists, and that Step 7 no longer says "create if none exists" without
# handling the update case, which is the wording the gap lived in.
for f in .agents/skills/wrap-up-session/SKILL.md; do
  # The sync step lives inside the one canonical PR section that
  # specs/category-routines.md AC7 converged Step 7 and Step 7.5 onto.
  ca=.agents/skills/wrap-up-session/references/closure-actions.md
  assert_file_contains "$f" "§ *PR re-sync*" \
    "PRSync: $f points at the PR description sync step"
  assert_file_matches "$ca" "^## PR re-sync" \
    "PRSync: $ca carries the PR description sync step"
  assert_contains "$(flatten "$ca")" "Correct, do not erase" \
    "PRSync: $f forbids silently deleting a superseded claim"
  assert_file_contains "$f" "- PR: [" \
    "PRSync: $f reports the sync outcome on the Done report's PR line"
  # The create-only wording is the defect itself, not merely incomplete docs.
  assert_false "PRSync: $f must not describe PR creation as the only case" \
    -- grep -qF "Create PR if none exists" "$f" "$ca"
done

# --- Tier 3.3 (M4): accreting concept glossary --------------------------------
# tasks/concepts.md is project vocabulary: seeded, populated once by a bootstrap
# sweep, then accreted by /learn and pruned by /memory-maintain. Pinned tokens:
# both seeds exist, the repo copy defines the six harness terms, and both carry
# the Sweep marker that keys the one-time sweep.
# The template seed must SHIP pending (downstream sweep not yet run); the repo
# copy dogfooded the sweep, so its marker may read either legal state — but only
# a legal state. A loose prefix match here would stay green while the marker
# rots into a spelling the light pass's exact grep no longer recognizes.
for f in tasks/concepts.md project-template/tasks/concepts.md; do
  assert_file_exists "$f" "M4: $f exists"
  assert_eq "1" "$(grep -cE '^> Sweep: (pending|done [0-9]{4}-[0-9]{2}-[0-9]{2})$' "$f" 2>/dev/null || true)" \
    "M4: $f carries exactly one legal-state sweep marker"
done
assert_file_contains "project-template/tasks/concepts.md" "> Sweep: pending" \
  "M4: template glossary seed ships unswept"
# Anchored to the bullet form so a term surviving only in prose cannot pass.
for term in tier gate register drift ceiling store; do
  for f in tasks/concepts.md project-template/tasks/concepts.md; do
    assert_file_contains "$f" "- **$term** — " \
      "M4: $f defines '$term' as a glossary bullet"
  done
done
# /learn accretes the glossary as a side effect (no separate prompt); a file it
# bootstraps from scratch must still carry the pending marker so the sweep fires.
for f in .agents/skills/learn/SKILL.md; do
  assert_file_contains "$f" "tasks/concepts.md" \
    "M4: $f captures concepts to the glossary"
  assert_file_contains "$f" "Sweep: pending" \
    "M4: $f bootstraps an absent glossary with the sweep marker"
done
# /memory-maintain owns both glossary lifecycles: the one-time bootstrap sweep
# (keyed on the pending marker, fires from the LIGHT pass so a fresh install
# does not wait 5 sessions) and steady-state pruning in the heavy pass.
for f in .agents/skills/memory-maintain/SKILL.md; do
  assert_file_contains "$f" "tasks/concepts.md" \
    "M4: $f maintains the glossary"
  assert_file_contains "$f" "standard industry meaning" \
    "M4: $f prunes non-project-specific glossary entries"
  assert_file_contains "$f" "Phase 0" \
    "M4: $f defines the bootstrap sweep phase"
  assert_file_contains "$f" "Sweep: pending" \
    "M4: $f keys the sweep on the pending marker"
  assert_file_contains "$f" "Sweep: done" \
    "M4: $f flips the marker after the sweep"
  # Pins the fix for the one regression this feature actually shipped with: the
  # light pass's empty-store no-op swallowing Phase 0 on a fresh install. The
  # exemption clause is the smallest falsifiable unit that fails if it returns.
  assert_file_contains "$f" "runs regardless" \
    "M4: $f exempts the glossary marker check from the empty-store no-op"
done
# Registration: the glossary is a listed register in the managed block and the seed.
keydirs="$(sed -n '/^## Key Directories/,/^## Agents/p' AGENTS.md)"
assert_contains "$keydirs" "tasks/concepts.md" \
  "M4: AGENTS.md Key Directories lists tasks/concepts.md"
assert_file_contains "project-template/AGENTS.md" "concepts.md" \
  "M4: project-template AGENTS.md lists the glossary"

# --- lightpanda: JS-capable page reads offered as an OPTIONAL research fallback ---
# WebFetch returns the empty shell for a JS-rendered page and gives no signal that
# it did, so a research step can silently read nothing and report nothing found.
# `lightpanda fetch` executes the scripts. It is optional everywhere: the machines
# running this workflow differ (no Windows build exists), so each mention must say
# absence is not an error, or a skill turns a missing optional tool into a blocker.
for f in .agents/skills/prd/SKILL.md \
         .agents/skills/brainstorm/SKILL.md; do
  assert_file_contains "$f" "lightpanda fetch" \
    "lightpanda: $f offers the JS-capable fetch fallback"
  assert_prose_contains "$f" "not an error" \
    "lightpanda: $f states that its absence is not an error"
done

# --- lightpanda: the DOM tier must not leak into manual QA -------------------
# /start-qa launches a browser for a HUMAN to look at. Lightpanda has no
# rendering path, so routing manual QA to it would hand the user a browser that
# cannot show them anything. This is not a preference — it is the one place the
# tier is categorically wrong, so it is pinned rather than left to judgement.
for f in .agents/skills/start-qa/SKILL.md; do
  assert_file_not_matches "$f" "lightpanda"     "lightpanda: $f does NOT route manual QA to the DOM tier"
done

# --- agent-reach was evaluated and declined ----------------------------------
# Recorded as a guard so a later session does not quietly add the dependency the
# spec argued its way out of. specs/ is exempt: that is where the decision and
# its reversal path are written down. tests/ is exempt for the obvious reason
# that this assertion names the token itself.
printf 'depends on agent-reach\n' > "$SWEEP_CTL/agent-reach.md"
assert_sweep_empty "lightpanda: agent-reach is not a dependency anywhere outside specs/" "$SWEEP_CTL/agent-reach.md" \
  -- grep -rl --exclude-dir=worktrees "agent-reach" -- \
    .agents AGENTS.md CLAUDE.md install.sh project-template

# --- task-registry: the tracker abstraction ----------------------------------
# The capability is worth nothing if a workflow skill can still reach a tracker
# directly: the point of the abstraction is that a project can change tracker
# without editing a workflow skill. Four things are pinned — the skill is
# registered where agents look for it, the configuration contract is
# discoverable, the five workflow skills route through it, and nothing outside
# the registry itself names a provider's task API.
assert_file_contains "README.md" '`/task-registry`' \
  "task-registry: README skills table lists the skill"
assert_file_contains "AGENTS.md" "## Task Tracking" \
  "task-registry: AGENTS.md defines the task-tracking section"
# The convention is documented in the managed block, which must not itself emit
# a live pointer. The block ships to every consumer, while `docs/` is outside
# every syncable root — so a bare `Task tracking instructions: <file>` inside it
# is a pointer whose target the template can never deliver, and the loader
# refuses a pointer with no target (#82). The loader's POINTER_RE stops at a
# backtick or `<` but does not require one, so a backticked concrete path still
# matches: only the `<path>` placeholder is inert. The live pointer this
# repository does carry sits below the end marker and must resolve to a file
# this repository ships (tests/test-instruction-budget.sh pins the placement).
assert_file_contains "AGENTS.md" '`Task tracking instructions: <path>`' \
  "task-registry: AGENTS.md documents the pointer convention"
assert_file_contains "AGENTS.md" "templates/task-tracking.md" \
  "task-registry: AGENTS.md names the template a project starts its configuration from"
agents_md_pointers="$(grep -oiE 'Task tracking instructions:[[:space:]]*[^[:space:]`<>]+' AGENTS.md \
  | sed -E 's/^[^:]*:[[:space:]]*//' || true)"
for target in $agents_md_pointers; do
  assert_file_exists "$target" \
    "task-registry: live pointer in AGENTS.md resolves to a shipped file ($target)"
done
assert_prose_contains "AGENTS.md" "is an **index**" \
  "task-registry: AGENTS.md states that tasks/todo.md is an index"
assert_not_contains "$(flatten AGENTS.md)" \
  "a project without one gets the local Markdown provider and works offline" \
  "task-registry: absent configuration does not erase GitHub auto-selection"
assert_prose_contains "AGENTS.md" \
  "else GitHub when a GitHub remote and an authenticated \`gh\` both exist, else local Markdown" \
  "task-registry: AGENTS.md pins GitHub-before-local auto-selection"
wrap_up_gate_spec="$(flatten specs/wrap-up-gate-and-tdd-fold.md)"
assert_not_contains "$wrap_up_gate_spec" \
  "no \`docs/task-tracking.md\`, so the registry resolves to the offline local provider regardless" \
  "task-registry: wrap-up spec does not claim absent configuration forces local"
assert_contains "$wrap_up_gate_spec" "hook never invokes \`/task-registry\`" \
  "task-registry: wrap-up spec gives the real reason the hook cannot reach a tracker"
assert_file_matches "README.md" '^\| `/task-registry`' \
  "task-registry: the README skills table lists the skill"

for tree in .agents; do
  f="$tree/skills/task-registry/SKILL.md"
  assert_file_contains "$f" "Dry-run is the default" \
    "task-registry: $f states the dry-run default"
  assert_file_contains "$f" "A title is never an identity" \
    "task-registry: $f states that a title is not an identity"
  assert_prose_contains "$f" "or removes a label" \
    "task-registry: $f states the label-preservation rule"
  assert_file_contains "$f" "Nothing unresolved is deleted" \
    "task-registry: $f states the no-silent-deletion rule"
  assert_prose_contains "$f" "selected implicitly" \
    "task-registry: $f states that no tracker is selected implicitly"
  template="$tree/skills/task-registry/templates/task-tracking.md"
  assert_file_contains "$template" \
    "selection still prefers GitHub when a GitHub remote and an authenticated \`gh\`" \
    "task-registry: $template pins GitHub auto-selection"
  assert_file_contains "$template" \
    "both exist, then falls back to local Markdown" \
    "task-registry: $template pins the local fallback"
  # The two companion documents the skill points at must exist, or the
  # progressive-disclosure promise ("detail on demand") has nowhere to land.
  for ref in configuration progressive-disclosure; do
    assert_file_exists "$tree/skills/task-registry/references/$ref.md" \
      "task-registry: $tree/skills/task-registry/references/$ref.md exists"
  done
  # AC14's absence half (specs/workflow-routing.md). Cut 1 retired these; nothing
  # else asserts they stay retired. On a template repo the realistic way one
  # returns is a /sync or a merge restoring a path, which every presence-shaped
  # assertion above is blind to by construction.
  for retired in \
      scripts/registry/providers/jira.py \
      scripts/registry/migrate.py \
      references/migration.md; do
    assert_file_absent "$tree/skills/task-registry/$retired" \
      "task-registry: $tree/skills/task-registry/$retired stays retired (AC14)"
  done
  assert_file_exists "$tree/skills/task-registry/templates/task-tracking.md" \
    "task-registry: $tree ships the docs/task-tracking.md template"
  assert_prose_contains "$tree/skills/task-registry/references/configuration.md" \
    "nothing — configuration defaults apply; provider auto-selection still follows the table below" \
    "task-registry: $tree configuration guide separates discovery from provider selection"
done

# The five workflow skills reach tracking only through the registry. /plan
# is not one of them any more: specs/plan-slices-and-handover.md AC8 moved
# filing to /slice, so /plan reaches tracking transitively and is asserted
# separately below rather than dropped from coverage.
for tree in .agents; do
  for skill in slice build verify-evidence quality-gate wrap-up-session; do
    assert_file_contains "$tree/skills/$skill/SKILL.md" "/task-registry" \
      "task-registry: $tree/$skill routes task state through the registry"
  done
  assert_file_matches "$tree/skills/plan/SKILL.md" '^Invoke `/slice' \
    "task-registry: $tree/plan reaches tracking transitively, through /slice"
done

assert_file_absent "tests/fixtures/task-registry/fake-jira.py" \
  "task-registry: the Jira fixture retires with the adapter it served (AC14)"

# Provider coupling guard. `gh pr` is fine — /wrap-up-session opens PRs, which is
# not task state. `gh issue` and any tracker REST path are the coupling this
# abstraction exists to remove, so they may appear only inside the registry.
# `/rest/api/` stays in the pattern after the Jira adapter's removal: it guards
# the next HTTP tracker somebody is tempted to call from a skill directly.
printf 'gh issue list --label bug\n' > "$SWEEP_CTL/gh-issue.md"
assert_sweep_empty "task-registry: no skill outside the registry calls a tracker's task API" "$SWEEP_CTL/gh-issue.md" \
  -- grep -rlE --exclude-dir=task-registry --exclude-dir=worktrees "gh issue|/rest/api/" -- .agents/skills

# --- reachability wording: the GitHub requirement is REST, not gh auth status --
# specs/github-rest-in-sandboxes.md AC9. A Claude Code cloud sandbox reaches GitHub
# through a proxy that accepts REST and refuses GraphQL, and `gh auth status` exits
# non-zero there although every REST call succeeds. The provider therefore probes
# `gh api user`, and the four documents that state the environment requirement say
# the same thing: `gh api user` succeeding, never `gh auth status`.
for doc in .agents/skills/task-registry/references/configuration.md \
           .agents/skills/task-registry/templates/task-tracking.md \
           docs/task-tracking.md \
           .agents/skills/task-registry/routine-prompts/README.md; do
  assert_file_contains "$doc" 'gh api user' \
    "reachability (AC9): $doc states the requirement as \`gh api user\`"
  assert_file_not_matches "$doc" 'gh auth status' \
    "reachability (AC9): $doc no longer names \`gh auth status\`"
done

# The routines contract describes the in-flight exclusion as the registry reads
# it now -- each candidate's REST timeline -- and no longer gates a routine on a
# `gh` version or a GraphQL field (specs/github-rest-in-sandboxes.md AC11).
ROUTINES_MD=.agents/skills/wrap-up-session/references/routines.md
assert_file_not_matches "$ROUTINES_MD" 'closedByPullRequestsReferences|2\.73|GraphQL' \
  "routines (AC11): no gh version floor and no GraphQL read in routines.md"
assert_prose_contains "$ROUTINES_MD" "REST timeline" \
  "routines (AC11): the exclusion is described as a timeline read"

# --- /route is gone, and nothing in the shipping surface still names it ------
# specs/category-routines.md AC1/AC2. The issue router computed how much autonomy
# an issue permitted by running a model's description of the work through a policy
# lattice -- 923 LOC of policy plus 728 of tests, which produced three unattended
# halts in one week, two of them from routing preconditions rather than from the
# work itself. A schedule already answers the autonomy question, so routines
# replaced it (.agents/skills/wrap-up-session/references/routines.md).
#
# SCOPE. "References /route" is asserted over the SHIPPING SURFACE -- the trees
# /sync and install.sh actually copy, plus the root docs and the test suite. Three
# categories are deliberately outside it, and the exclusion is the point rather
# than an escape hatch:
#   * tasks/history.md and tasks/eval-results/ are append-only records of what
#     happened. Editing them to erase a deleted skill falsifies the log.
#   * tasks/solutions/ is exempted by AC1 itself; AC13 reconciles the two
#     documents that CITE deleted paths, which is citation hygiene, not erasure.
#   * specs/ records the design. specs/category-routines.md must name what it
#     removed to be readable at all.
assert_file_absent ".agents/skills/route" "AC1: .agents/skills/route/ is deleted"
assert_file_absent ".claude/skills/route" "AC1: .claude/skills/route/ is deleted"

# Only this file is excluded, and only because it holds the pattern itself. Every
# other absence-asserting test builds the retired token at runtime instead of
# earning an entry here -- see tasks/solutions/patterns/construct-retired-paths-
# at-runtime-to-keep-literal-sweeps-strict.md. An allowlist rots: three
# exceptions accumulated in a single session before that pattern was applied, and
# a sweep that excludes its own quarry decays into documentation.
printf 'run /route to pick a lane\n' > "$SWEEP_CTL/route.md"
assert_sweep_empty "AC1: nothing in the shipping surface references the deleted router" "$SWEEP_CTL/route.md" \
  -- grep -rlE --exclude-dir=worktrees --exclude=test-doc-conventions.sh \
    '/route\b|route_issue|materialize_route|finalize_route' -- \
    .agents .claude CLAUDE.md README.md AGENTS.md PI_SETUP.md install.sh tests scripts

assert_file_absent ".claude/hooks/user-prompt-route.sh" \
  "AC2: the UserPromptSubmit routing hook is deleted"
assert_file_not_matches ".claude/settings.json" "user-prompt-route" \
  "AC2: settings.json no longer registers the routing hook"
assert_file_not_matches ".agents/hooks/session-start.sh" "/route" \
  "AC2: the session-start banner no longer advertises the router"

# The routines that replaced it must be reachable from the skill that implements
# the branch convention, in both trees.
for tree in .agents; do
  assert_file_exists "$tree/skills/wrap-up-session/references/routines.md" \
    "AC1: $tree ships the routine contract that replaced the router"
done

# --- /plan's reuse gate must look INWARD before outward ----------------------
# The Research & Reuse rule enumerates `gh search repos`, `gh search code`, Exa,
# and package registries -- every rung points at EXTERNAL prior art. Nothing said
# "check what this repository already merged", so a session read three sibling
# skills that were present in a 9-commit-stale tree, concluded no overlap existed,
# and planned a feature that duplicated a capability merged hours earlier.
#
# Your own merged work is the highest-priority prior art AND the one category an
# outward search structurally cannot find. It goes first.
for tree in .agents; do
  P="$tree/skills/plan/SKILL.md"
  assert_prose_contains "$P" 'Check this repository first' \
    "PlanReuse($tree): pre-flight opens with the inward check"
  assert_prose_contains "$P" 'HEAD..@{upstream}' \
    "PlanReuse($tree): stale-clone check is named as a command"
  assert_prose_contains "$P" 'gh pr list --state merged' \
    "PlanReuse($tree): recently merged PRs are consulted"
  assert_prose_contains "$P" 'before any outward search' \
    "PlanReuse($tree): inward-before-outward ordering is stated"
done

# --- /go is the interactive entry point, and the listings say so -------------
# specs/go-front-door.md AC4. AC5's banner listing went with the plugin (#156:
# the hook lists no skills) and CLAUDE.md is a pointer since #177, so the two
# surfaces left are AGENTS.md § Workflow, which names /go before step 1, and the
# README skills table, rendered from the skill's own frontmatter. Pinned by
# token and by ORDER, never by the sentence's wording beyond the command.
assert_prose_contains "AGENTS.md" 'Interactive work starts with `/go <goal>`' \
  "go: AGENTS.md § Workflow names /go as the interactive entry point"
flat_agents="$(flatten AGENTS.md)"
assert_precedes "$flat_agents" '## Workflow: PRD' 'Interactive work starts with `/go <goal>`' \
  "go: the /go sentence sits inside § Workflow, not earlier in the file"
assert_precedes "$flat_agents" 'Interactive work starts with `/go <goal>`' '1. **PRD**' \
  "go: AGENTS.md names /go before Workflow step 1"
assert_file_matches "README.md" '^\| `/go` \|' \
  "go: the rendered README skills table lists /go"

# --- sync: the plugin declaration and the retired root -----------------------
# specs/claude-plugin-manifest.md § /sync. Step 5 merges the two plugin keys
# into the project's settings.json instead of overwriting it and writes no
# `ref` (a sha does not clone; plugin.json version pins — Spike S4); Step 6.4
# keeps the .claude/skills/ copies of a project that has not enabled the plugin
# out of the plan. Pinned by the smallest falsifiable unit: the marker, the two
# keys, the no-ref sentence, the guard's own wording.
for f in .agents/skills/sync/SKILL.md; do
  for token in "RETIRED —" "extraKnownMarketplaces" "enabledPlugins" "writes no \`ref\`" \
               "jplugin@jplugin-agentic-development" "rather than overwriting" \
               "does not enable" "\`version\` pins" "never in \`<selected-files>\`"; do
    assert_file_contains "$f" "$token" "sync: $f contains '$token'"
  done
  assert_file_matches "$f" '^\.claude/skills/ +→ RETIRED — ' \
    "sync: $f marks .claude/skills/ RETIRED in the doc block's right-hand column"
done
# session-start.sh: one line when the project enables the plugin and the
# machine has no record of installing it. A settings-driven install is recorded
# only by the versioned cache directory (Spike S4), install.sh's user-scope
# install by installed_plugins.json; the hook has to accept either.
for token in "enabledPlugins" "installed_plugins.json" "cache/jplugin-agentic-development/jplugin" "PLUGIN NOT INSTALLED"; do
  assert_file_contains .agents/hooks/session-start.sh "$token" \
    "session-start: names '$token' for the enabled-but-uninstalled line"
done

# --- the legacy shims are gone (specs/claude-plugin-manifest.md, slice 7) ------
# /sync Steps 2.5 and 2.6 migrated `.claude/commands/` and a CLAUDE.md
# `## Deployment Targets` section for projects synced years ago; the
# session-start hook, /verify-evidence, /verify-deployment and /setup-deployment all
# read CLAUDE.md as a fallback for the same section; the auto test-runner hook
# and tests.md were placeholders nothing wired. Each is deleted with every
# reference, so nothing can route a user to a step that no longer exists.
# The literals are assembled at runtime so this block is not itself a hit.
# The sweep roots are the tracked top-level entries bar tasks/ and specs/, the
# set `git grep -- . ':!tasks' ':!specs'` covered, so an untracked or ignored
# top-level directory stays out of it.
shim_roots=()
while IFS= read -r shim_root; do shim_roots+=("$shim_root"); done \
  < <(git ls-files | cut -d/ -f1 | sort -u | grep -vxE 'tasks|specs')
for needle in "commands.""legacy" "Step 2.""5" "Step 2.""6" "auto-test-""runner" "auto test ""runner" "TARGETS_IN_""CLAUDE"; do
  printf 'mentions %s once\n' "$needle" > "$SWEEP_CTL/shim.md"
  assert_sweep_empty "Shims: no tracked file outside tasks/ and specs/ names '$needle'" "$SWEEP_CTL/shim.md" \
    -- grep -rl --exclude-dir=worktrees -e "$needle" -- "${shim_roots[@]}"
done
for gone in tests.md .claude/hooks/auto-test-"runner.sh" .claude/hooks/auto-test-"runner.ps1"; do
  assert_file_absent "$gone" "Shims: $gone is deleted"
done
assert_file_not_matches README.md 'tests\.md' \
  "Shims: the README directory tree no longer lists tests.md"
for f in .agents/skills/verify-deployment/SKILL.md \
         .agents/skills/verify-evidence/SKILL.md \
         .agents/skills/setup-deployment/SKILL.md \
         .claude/deployments/README.md .agents/hooks/session-start.sh; do
  assert_file_not_matches "$f" \
    '[Ll]egacy (fallback|location|section|projects|Deployment Targets|`CLAUDE\.md`)|auto-migrat|Deprecation' \
    "Shims: $f no longer reads or migrates a CLAUDE.md Deployment Targets section"
done
for f in .claude/deployments/README.md .claude/deployments/github-actions.md \
         .claude/deployments/railway.md .claude/deployments/vercel.md \
         .agents/skills/verify-deployment/SKILL.md .agents/skills/setup-deployment/SKILL.md; do
  assert_file_not_matches "$f" 'CLAUDE\.md` § Deployment Targets|CLAUDE\.md § Deployment Targets' \
    "Shims: $f points at AGENTS.md, not CLAUDE.md, for the Deployment Targets table"
done
assert_file_contains .agents/hooks/session-start.sh 'grep -qE "$TARGETS_REGEX" AGENTS.md' \
  "Shims: session-start reads AGENTS.md for the section (non-vacuity)"
# The pre-single-file location is still read, second, with a notice — a
# declined migration must not silence deployment verification
# (specs/single-instruction-file.md, D3).
assert_file_contains .agents/hooks/session-start.sh 'Deployment Targets found in .claude/project.md — /sync will move them to AGENTS.md' \
  "Shims: session-start prints the one-line notice for a table still in .claude/project.md"
assert_file_contains .agents/skills/sync/SKILL.md "### Step 2 — Detect Remote Default Branch" \
  "Shims: /sync Step 2 survives the deletion of its two legacy sub-steps (non-vacuity)"

# --- slice: spec to session-sized slices, documentation contract ------------
# specs/plan-slices-and-handover.md AC4-6. /slice is the one owner of sizing,
# ordering, filing and the build-prompt handover that both /plan and
# /system-design-planning call. Pinned by the smallest falsifiable unit: the
# frontmatter, the three references' existence, the two fenced templates
# compared byte-for-byte between SKILL.md and their references (the build
# prompt verbatim, the plan block after flattening), the required output
# lines, the refusal conditions, and the negative pins that keep the removed
# ceremony (a build invocation, a 'y' gate, an approval word, a dependency
# flag `upsert` does not have) from creeping back in.
SLICE_SKILL=.agents/skills/slice/SKILL.md
for token in "name: slice" "disable-model-invocation: false" "harness: universal" \
             "argument-hint:" "slice.py validate --spec <spec> --index tasks/plans/<feature>.md" \
             "✓ Build Order written:" "✓ Plan written:" \
             "✓ Visual written:" "Skipping visual-plan:" \
             "Spec and plan are ready to be built. Start a fresh session with this prompt:" \
             "--derive-id plan"; do
  assert_file_contains "$SLICE_SKILL" "$token" "slice: SKILL.md contains '$token'"
done

# The three references exist.
for ref in plan-block sizing build-prompt; do
  assert_file_exists ".agents/skills/slice/references/$ref.md" "slice: references/$ref.md exists"
done

# In-place replacement, the no-plan-block refusal, the idempotent re-run and
# the --approve rule are hard-wrapped prose; pinned via flatten rather than a
# single-line literal.
# The plan-block grammar has one home, references/plan-block.md; SKILL.md
# cites it and carries only the fenced example (specs/simplify-duplicate-rule-in-agents-skills-slice-skill-md.md).
flat_slice="$(flatten "$SLICE_SKILL")"
flat_plan_block="$(flatten .agents/skills/slice/references/plan-block.md)"
assert_contains "$flat_plan_block" "never start with \`/\`" \
  "slice: plan-block.md states the no-leading-slash slice name rule"
assert_contains "$flat_plan_block" "replaced section by section, in place" \
  "slice: plan-block.md states the in-place plan-block replacement rule"
assert_contains "$flat_plan_block" "Never two blocks for one feature" \
  "slice: plan-block.md states the one-block-per-feature rule"
assert_contains "$flat_slice" "grammar is \`<this skill>/references/plan-block.md\`" \
  "slice: SKILL.md cites plan-block.md for the grammar"
assert_not_contains "$flat_slice" "Never two blocks for one feature" \
  "slice: SKILL.md does not restate the plan-block grammar"

# Negative pins: the ceremony this spec removed must not reappear here.
assert_file_not_matches "$SLICE_SKILL" "Invoke /build" \
  "slice: SKILL.md never itself invokes /build"
assert_file_not_matches "$SLICE_SKILL" "meet your requirements" \
  "slice: SKILL.md carries no 'y' gate sentence"
assert_file_not_matches "$SLICE_SKILL" "> Approved" \
  "slice: SKILL.md carries no approval-word line"
assert_false "slice: the upsert invocation names no --depends-on flag" \
  -- grep -qF -- "--depends-on" "$SLICE_SKILL"

# Registration in the one listing a new skill must appear in (the AGENTS.md
# managed block carries no skills table and the banner lists none — README is
# the one catalog, rendered from SKILL.md frontmatter).
assert_file_matches "README.md" '^\| `/slice`' \
  "slice: README skills table lists it"

# sizing.md: the one ceiling, no floor, no size labels/buckets.
SIZING=.agents/skills/slice/references/sizing.md
for token in "files > 8" "systems > 2" "ACs > 3"; do
  assert_file_contains "$SIZING" "$token" "slice: sizing.md states '$token'"
done
for absent in "floor" "S (" "M (" "L ("; do
  assert_false "slice: sizing.md must not contain '$absent'" -- grep -qF -- "$absent" "$SIZING"
done

# The plan-block example: the fenced ```markdown block that carries
# "## Plan:", byte-identical between SKILL.md and its reference after
# flattening.
extract_markdown_fence() {
  awk '
    /^```markdown$/ { capturing=1; buffer=""; next }
    capturing && /^```$/ { if (buffer ~ /## Plan:/) { printf "%s", buffer; exit } else { capturing=0 } }
    capturing { buffer = buffer $0 "\n" }
  ' "$1" | tr -d '\r'
}
plan_block_skill="$(extract_markdown_fence "$SLICE_SKILL" | tr '\n' ' ' | tr -s ' ')"
plan_block_ref="$(extract_markdown_fence .agents/skills/slice/references/plan-block.md | tr '\n' ' ' | tr -s ' ')"
assert_eq "$plan_block_ref" "$plan_block_skill" \
  "slice: plan-block example in SKILL.md matches references/plan-block.md (flattened)"
assert_contains "$plan_block_skill" "task-id: plan.<spec-id>" \
  "slice: plan-block example carries the feature row's plan.<spec-id> task-id"
assert_not_contains "$plan_block_skill" "TDD:" \
  "slice: plan-block example holds no TDD row"
assert_not_contains "$plan_block_skill" "blocked-by" \
  "slice: plan-block example's slice rows carry no blocker marker"
assert_eq "1" "$(printf '%s' "$plan_block_skill" | grep -o 'task-id' | wc -l | tr -d ' ')" \
  "slice: plan-block example's one task id is the feature row's, never a slice row's"

# The build-prompt template: the fenced block following the literal
# "Build prompt:" marker, byte-identical between SKILL.md and its reference.
extract_build_prompt() {
  awk '
    /Build prompt:/ { seen=1 }
    seen && /^```$/ { if (infence) { exit } else { infence=1; next } }
    infence { print }
  ' "$1" | tr -d '\r'
}
build_prompt_skill="$(extract_build_prompt "$SLICE_SKILL")"
build_prompt_ref="$(extract_build_prompt .agents/skills/slice/references/build-prompt.md)"
assert_eq "$build_prompt_ref" "$build_prompt_skill" \
  "slice: build-prompt template in SKILL.md matches references/build-prompt.md verbatim"
for token in "Surface" "§ Decisions" "[AMBIGUITY]" "> Handover:" "/wrap-up-session"; do
  assert_contains "$build_prompt_skill" "$token" \
    "slice: build prompt instruction lines name '$token'"
done

# --- plan: /plan calls /slice instead of writing the plan block itself ------
# specs/plan-slices-and-handover.md AC8. /plan keeps its six-question
# interview and the carry-forward rule, escalates to /system-design-planning
# on its own § When to Use bar, and hands off to /slice for sizing, the plan
# block and the build prompt -- so the pins are the carry-forward vocabulary,
# the seven-section spec template in order, the `Invoke /slice` line, and the
# negative pins that keep the retired ceremony (a hand-written plan block, a
# 'y' gate, a build invocation, an upsert call) from creeping back in.
PLAN_SKILL=.agents/skills/plan/SKILL.md
for token in "DECISIONS CARRIED" "/grill-me" "/brainstorm" \
             "Escalating to /system-design-planning" \
             "What is the desired behavior?" "What are the inputs and outputs?" \
             "What are the edge cases and failure modes?" \
             "What constraints exist" \
             "Which existing files/components are likely involved?" \
             "What does \"done\" look like?" \
             "Spec and plan are ready to be built" \
             "references/build-prompt.md"; do
  assert_file_contains "$PLAN_SKILL" "$token" "plan: SKILL.md contains '$token'"
done

# The spec template's seven sections, in order. Pinned by ORDER, not count:
# a reflow that moves Decisions above Edge Cases silently changes what
# /slice reads as settled versus what the human still has to answer.
flat_plan="$(flatten "$PLAN_SKILL")"
prev=""
for needle in '## Behavior' '## Inputs' '## Outputs' '## Edge Cases' '## Decisions' \
              '## Acceptance Criteria' '## Implementation Paths'; do
  if [ -n "$prev" ]; then
    assert_precedes "$flat_plan" "$prev" "$needle" \
      "plan: spec template lists the seven sections in order ($prev before $needle)"
  fi
  prev="$needle"
done

# § Decisions' three sources, in the prose that explains the column.
assert_contains "$flat_plan" '`user` for an answer the user gave' \
  "plan: SKILL.md defines Source \`user\`"
assert_contains "$flat_plan" '`assumed` for one `/plan` picked without asking' \
  "plan: SKILL.md defines Source \`assumed\`"
assert_contains "$flat_plan" '`open` for one nobody has decided yet' \
  "plan: SKILL.md defines Source \`open\`"

# Negative pins: the ceremony this spec removed must not reappear here.
assert_file_not_matches "$PLAN_SKILL" 'Invoke `/grilling' \
  "plan: SKILL.md never itself invokes /grilling"
assert_file_not_matches "$PLAN_SKILL" 'Invoke `/build' \
  "plan: SKILL.md never itself invokes /build"
assert_file_not_matches "$PLAN_SKILL" "Does this spec and plan meet your requirements" \
  "plan: SKILL.md carries no 'y' gate sentence"
assert_file_not_matches "$PLAN_SKILL" "upsert" \
  "plan: SKILL.md never calls upsert itself"
assert_file_not_matches "$PLAN_SKILL" "> Approved" \
  "plan: SKILL.md carries no approval-word line"
assert_file_not_matches "$PLAN_SKILL" '^## Plan:' \
  "plan: SKILL.md no longer carries a hand-written plan-block template"
assert_file_not_matches "$PLAN_SKILL" "Hand Off to TDD" \
  "plan: SKILL.md no longer hands off to TDD directly"
assert_file_not_matches "$PLAN_SKILL" "Register the Tasks" \
  "plan: SKILL.md no longer registers tasks itself"

# --- pipelines: /yolo and /auto-push after /plan's handover rewrite ---------
# specs/plan-slices-and-handover.md AC9 ("In-session pipelines"). Both are
# named exceptions to building in a fresh session -- /yolo because it is
# unattended end to end, /auto-push because its one gate is now its own,
# owned as an override on /plan's Step 6 instead of /plan's default handover.
YOLO_SKILL=.agents/skills/yolo/SKILL.md
AUTO_PUSH_SKILL=.agents/skills/auto-push/SKILL.md
assert_file_contains "$YOLO_SKILL" '`assumed` row' \
  "pipelines: yolo Step 1 override records gaps as \`assumed\` rows"
assert_file_matches "$YOLO_SKILL" 'Step 6.*no prompt' \
  "pipelines: yolo Step 6 row prints no prompt"
assert_file_matches "$YOLO_SKILL" 'no prompt.*in place' \
  "pipelines: yolo Step 6 row invokes /build in place"
assert_prose_contains "$YOLO_SKILL" 'pre-flight runs without `--approve`' \
  "filing-callers: yolo Phase B runs the pre-flight without --approve"
assert_prose_contains "$YOLO_SKILL" '`slice.py active` (no `--spec`: the open plan file whose last commit is newest) prints a plan file → resume it' \
  "filing-callers: yolo resumes the plan file slice.py active names"
assert_prose_contains "$YOLO_SKILL" 'Exit 2 means the active plan cannot be decided — open plans tied on their newest commit, a shallow clone, a malformed plan file: HALT (*No single plan to resume*), never resume.' \
  "filing-callers: yolo halts when slice.py active cannot decide, never reading it as no work"
assert_prose_contains "$YOLO_SKILL" '**No single plan to resume**: `slice.py active` exits 2.' \
  "filing-callers: yolo names the No single plan to resume HALT"
assert_file_not_matches "$YOLO_SKILL" '--file' \
  "filing-callers: yolo names no /slice --file"
assert_file_contains "$YOLO_SKILL" "fresh session" \
  "pipelines: yolo names the fresh-session rule it is excepted from"

assert_file_contains "$AUTO_PUSH_SKILL" \
  "Does this spec and plan meet your requirements? Once you confirm with **'y'**, I'll build, wrap up and push in this session." \
  "pipelines: auto-push Phase A owns the 'y' sentence as its own override on /plan Step 6"
assert_file_contains "$AUTO_PUSH_SKILL" "Step 6" \
  "pipelines: auto-push Phase A names /plan's Step 6 as the overridden step"
assert_file_contains "$AUTO_PUSH_SKILL" "--approve" \
  "pipelines: auto-push Phase B names --approve"
assert_file_contains "$AUTO_PUSH_SKILL" "fresh session" \
  "pipelines: auto-push names the fresh-session rule it is excepted from"

assert_file_not_matches .agents/skills/task-registry/SKILL.md '--file' \
  "filing-callers: task-registry/SKILL.md names no /slice --file"
ROUTINES_REF=.agents/skills/wrap-up-session/references/routines.md
crossing_fc="$(awk '/^### Crossing the plan handover/{f=1;next} f&&/^##/{exit} f' "$ROUTINES_REF" | tr -s '[:space:]' ' ')"
assert_contains "$crossing_fc" '`> Issue:`' \
  "filing-callers: routines.md crossing writes the claimed issue as > Issue:"
assert_contains "$crossing_fc" 'files nothing' \
  "filing-callers: routines.md crossing files nothing"
assert_not_contains "$crossing_fc" '--file' \
  "filing-callers: routines.md crossing names no /slice --file"
CA_FC=.agents/skills/wrap-up-session/references/closure-actions.md
assert_prose_contains "$CA_FC" 'one `Closes <ref>` for the feature issue' \
  "filing-callers: closure-actions writes one Closes <ref> for a new block"
assert_prose_contains "$CA_FC" 'A `legacy` block keeps the per-row path' \
  "filing-callers: closure-actions keeps the legacy per-row path"
assert_file_contains "$CA_FC" 'Closes #A, closes #B' \
  "filing-callers: closure-actions keeps Closes #A, closes #B for legacy rows"
fc_left="$(grep -rn -e 'slice.*--file' .agents --exclude=upsert.py || true)"
assert_eq "" "$fc_left" "filing-callers: no /slice --file under .agents (other than upsert.py)"
# specs/ too: a closed spec's build prompt must not tell a reader to run the removed mode. The two
# excluded files record the removal itself (aposd-first-build D16; plan-slices-and-handover's decision row).
fc_specs="$(grep -rn -e 'slice.*--file' specs --exclude='aposd-first-build.*' --exclude=plan-slices-and-handover.md || true)"
assert_eq "" "$fc_specs" "filing-callers: no build prompt under specs/ names the removed /slice --file"
assert_prose_contains AGENTS.md 'three named exceptions' \
  "pipelines: AGENTS.md's named-exceptions sentence counts three"
# specs/lane-plan-handover.md AC5: step 3 names all three exceptions and cites the section.
for token in '`/auto-push`' '`/yolo`' "unattended lane run" "Crossing the plan handover"; do
  assert_prose_contains AGENTS.md "$token" \
    "pipelines: AGENTS.md step 3 names $token among the named exceptions"
done

# --- design-planning: /system-design-planning interviews and hands off instead of filing ---
# specs/plan-slices-and-handover.md AC10. Step 1 reads a settled § Decisions
# tree instead of re-asking; the new §2.5 runs the mandatory /grilling
# interview with its own seed frontier and carry-forward rule; the template's
# build-order table and "Slice criteria" are gone because /slice now owns
# sizing (Step 3.5); Step 7 ends with the build prompt instead of an approval
# word; Step 8 (filing) is deleted outright; Step 9 (hand off) stays. The
# negative pins are the retired ceremony this rewrite removes -- a pin on
# retired text is replaced by a pin on the new contract, never silently
# dropped.
SDP_SKILL=.agents/skills/system-design-planning/SKILL.md
for token in "§ Decisions" "DECISIONS CARRIED" "frontier is empty" \
             "how a violation would be detected" \
             "who owns each fact a boundary crosses" \
             "outcomes and its failure unit" \
             "illegal states and transitions a status field must forbid" \
             "Spec and plan are ready to be built" \
             "[constraints|system-design|contracts|data-models|build-order]" \
             "### 9. Hand off" "references/build-prompt.md" \
             "Nothing is filed and nothing is built in the planning session. The reviewer starts the build session with the build prompt." \
             "filed in the planning session"; do
  assert_file_contains "$SDP_SKILL" "$token" "design-planning: SKILL.md contains '$token'"
done

# Step 1 names § Decisions specifically as what it reads from a prior spec.
step1_sdp="$(section_body "$SDP_SKILL" '### 1. Intake' '^### 2[.] Recon')"
assert_contains "$step1_sdp" "§ Decisions" \
  "design-planning: Step 1 names § Decisions"

assert_not_contains "$(awk '/^### 9\. Hand off/{p=1} /^## Why the steps hold/{p=0} p' "$SDP_SKILL")" "--file" \
  "one-issue: system-design-planning § Hand off names no /slice --file"

# §2.5 carries the mandatory /grilling invocation, at column 0 so the
# chain test can pin it beside /brainstorm's and /grill-me's.
assert_file_matches "$SDP_SKILL" '^Invoke `/grilling' \
  "design-planning: §2.5 invokes /grilling"

# Step 3.5 carries the /slice invocation, same column-0 convention.
assert_file_matches "$SDP_SKILL" '^Invoke `/slice' \
  "design-planning: Step 3.5 invokes /slice"

# --- /spec-review wiring (specs/spec-review.md AC9, AC10) -------------------
# Both planners run `slice.py review-trigger` after /slice and review through
# /spec-review only when it prints `required` (specs/spec-review-trigger.md
# AC9), re-run /slice so the readiness gate sees the rows the review left, and
# state the same three rules. No existing step is renumbered: /plan's review is
# Step 3.5, /system-design-planning's stays Step 5.
PLAN_35="$(awk '/^### 3\.5\. /{p=1} /^### 4\. Present/{p=0} p' "$PLAN_SKILL" | tr -s '[:space:]' ' ')"
SDP_5="$(awk '/^### 5\. /{p=1} /^### 6\. Render/{p=0} p' "$SDP_SKILL" | tr -s '[:space:]' ' ')"
assert_file_matches "$PLAN_SKILL" '^### 3\.5\. Review the Spec' "spec-review: /plan carries Step 3.5 between Step 3 and Step 4"
assert_precedes "$(tr -s '[:space:]' ' ' < "$PLAN_SKILL")" "### 3. Slice" "### 3.5. Review the Spec" "spec-review: /plan Step 3.5 follows Step 3"
assert_precedes "$(tr -s '[:space:]' ' ' < "$PLAN_SKILL")" "### 3.5. Review the Spec" "### 4. Present" "spec-review: /plan Step 3.5 precedes Step 4"
for step in "### 4. Present" "### 5. Divergence Check" "### 6. Hand Over"; do
  assert_file_contains "$PLAN_SKILL" "$step" "spec-review: /plan keeps its step number — $step"
done
assert_file_matches "$SDP_SKILL" '^### 5\. Spec review' "spec-review: /system-design-planning keeps the review at Step 5"
for step in "### 3.5. Slice the Spec" "### 4. Self-review" "### 6. Render (MUST persist)" "### 7. Review Loop" "### 9. Hand off"; do
  assert_file_contains "$SDP_SKILL" "$step" "spec-review: /system-design-planning keeps its step number — $step"
done
for pair in "PLAN_35:/plan Step 3.5:Step 3" "SDP_5:/system-design-planning Step 5:Step 3.5"; do
  var="${pair%%:*}"; rest="${pair#*:}"; label="${rest%%:*}"; slice_step="${rest#*:}"
  body="${!var}"
  assert_contains "$body" "Invoke \`/spec-review specs/" "spec-review: $label invokes /spec-review"
  assert_contains "$body" "then re-run $slice_step" "spec-review: $label re-runs $slice_step after the review"
  assert_contains "$body" "**A refusal ends the step.**" "spec-review: $label states that a refusal ends the step"
  assert_contains "$body" "print no build prompt" "spec-review: $label prints no build prompt on a refusal"
  assert_contains "$body" "**Not ready is shown, not hidden.**" "spec-review: $label says what an attended not ready: shows"
  assert_contains "$body" "prints that line in place of the build prompt" "spec-review: $label prints not ready: in place of the build prompt"
  assert_contains "$body" "**A settled \`RV\` row is a change request.**" "spec-review: $label treats a settled RV row as a change request"
  assert_contains "$body" "read it from the record's report" "spec-review: $label reads the edit from the record"
  assert_contains "$body" "A change request large enough to doubt the review is a reason to run \`/spec-review\` again" \
    "spec-review: $label names a large change request as a reason to review again"
  # specs/spec-review-trigger.md AC9: the trigger decides, the review runs only on `required`.
  assert_contains "$body" "slice.py review-trigger --spec specs/" "review-trigger (AC9): $label runs the trigger"
  assert_contains "$body" "\`review: required — <criteria>\`" "review-trigger (AC9): $label reviews on required"
  assert_contains "$body" "\`review: skipped — <reason>\`" "review-trigger (AC9): $label names the skip"
  assert_contains "$body" "\`review: done — run <n>\`" "review-trigger (AC9): $label names a done review"
  assert_contains "$body" "only on \`required\`" "review-trigger (AC9): $label invokes /spec-review only on required"
  assert_precedes "$body" "slice.py review-trigger --spec specs/" "Invoke \`/spec-review specs/" "review-trigger (AC9): $label runs the trigger before the review"
  assert_not_contains "$body" "for every spec" "review-trigger (AC9): $label no longer reviews every spec"
done
assert_contains "$SDP_5" "This skill dispatches no reviewer itself" "spec-review: /system-design-planning dispatches no reviewer itself"
# The hand-over step itself carries the not ready: branch, so a planner that
# reads only that step never prints a build prompt the gate refused.
PLAN_6="$(awk '/^### 6\. Hand Over/{p=1;next} /^#{2,3} /{p=0} p' "$PLAN_SKILL" | tr -s '[:space:]' ' ')"
SDP_7="$(awk '/^### 7\. Review Loop/{p=1;next} /^#{2,3} /{p=0} p' "$SDP_SKILL" | tr -s '[:space:]' ' ')"
for pair in "plan Step 6:$PLAN_6" "system-design-planning Step 7:$SDP_7"; do
  label="${pair%%:*}"; body="${pair#*:}"
  assert_contains "$body" "**Not ready.**" "spec-review: /$label carries the not ready: branch"
  assert_contains "$body" "including one an earlier \`/slice\` run" "spec-review: /$label prints no stale build prompt"
  assert_precedes "$body" "**Not ready.**" "Spec and plan are ready to be built" "spec-review: /$label checks not ready: before the ready message"
done
assert_contains "$SDP_5" "\`Review status:\` field of the \`> Origin:\` line keeps recording the human review" \
  "spec-review: the Origin line's Review status stays the human review"
assert_not_contains "$SDP_5" "review-dispatch-contract.md" "spec-review: /system-design-planning Step 5 no longer builds a dispatch prompt"
SDP_ROUTING="$(awk '/^## Model Routing/{p=1} /^## The Process/{p=0} p' "$SDP_SKILL" | tr -s '[:space:]' ' ')"
SDP_INTEGRATION="$(awk '/^## Integration/{p=1} /^## Key Principles/{p=0} p' "$SDP_SKILL" | tr -s '[:space:]' ' ')"
assert_contains "$SDP_ROUTING" "/spec-review" "spec-review: /system-design-planning § Model Routing names the skill"
assert_contains "$SDP_INTEGRATION" "/spec-review" "spec-review: /system-design-planning § Integration names the skill"
SR_OVERVIEW="$(awk '/^## Overview/{p=1;next} /^## /{p=0} p' ".agents/skills/spec-review/SKILL.md" | tr -s '[:space:]' ' ')"
assert_contains "$SR_OVERVIEW" "only when \`slice.py review-trigger\` prints \`review: required\`" "review-trigger: /spec-review says the planners call it only on required"
assert_contains "$SR_OVERVIEW" "A user may run it on any spec at any time" "review-trigger: /spec-review says a user may always run it"
# specs/spec-review-trigger.md AC11 (D14): the living spec's D5 names the narrowing; its D7 keeps #558's wording.
assert_file_contains "specs/spec-review.md" "| D5 | When the review runs | A) both planners, the same lenses, B) \`/system-design-planning\` only, C) standalone only | A, narrowed by specs/spec-review-trigger.md: both planners call \`slice.py review-trigger\` |" \
  "review-trigger (AC11): specs/spec-review.md D5 names the spec that narrows when the review runs"
assert_file_contains "specs/spec-review.md" "| D7 | What blocks the build prompt | A) a finding the author left \`open\`" "review-trigger (AC11): specs/spec-review.md D7 keeps its wording"

# --- spec-review: unattended callers (AC12) ---
# No caller crosses a `not ready:` line: routines.md states the rule, and each
# skill that overrides /plan names it beside its override. /yolo's Step 1
# override answers open rows itself, so it states it never answers an RV row.
ROUTINES_MD=".agents/skills/wrap-up-session/references/routines.md"
CROSSING="$(awk '/^### Crossing the plan handover/{p=1;next} /^#{2,3} /{p=0} p' "$ROUTINES_MD" | tr -s '[:space:]' ' ')"
assert_contains "$CROSSING" "**No caller crosses a \`not ready:\` line.**" "spec-review: routines.md § Crossing the plan handover states the not ready: rule"
assert_contains "$CROSSING" "An override never answers a row whose ID begins \`RV\`" "spec-review: routines.md says no override answers an RV row"
assert_contains "$CROSSING" "an unattended one builds nothing" "spec-review: routines.md says an unattended run builds nothing on not ready:"
YOLO_A="$(awk '/^### Phase A/{p=1;next} /^### Phase B/{p=0} p' ".agents/skills/yolo/SKILL.md" | tr -s '[:space:]' ' ')"
AUTOPUSH_A="$(awk '/^### Phase A/{p=1;next} /^### Phase B/{p=0} p' ".agents/skills/auto-push/SKILL.md" | tr -s '[:space:]' ' ')"
for pair in "yolo:$YOLO_A" "auto-push:$AUTOPUSH_A"; do
  label="${pair%%:*}"; body="${pair#*:}"
  assert_contains "$body" "not ready:" "spec-review: /$label names the not ready: line beside its /plan override"
  assert_contains "$body" "§ *Crossing the plan handover*" "spec-review: /$label points at the routines.md rule"
done
assert_contains "$YOLO_A" "This override never answers a row whose ID begins \`RV\`" "spec-review: /yolo Step 1 never answers an RV row"
assert_contains "$YOLO_A" "## HALT — not ready: <ids>" "spec-review: /yolo halts the loop on not ready:"
assert_contains "$AUTOPUSH_A" "**No \`y\` crosses a \`not ready:\` line**" "spec-review: /auto-push asks no y on not ready:"
# specs/spec-review-trigger.md AC18 (D8, D16, D18): a not-run review never
# satisfies the gate, option B is the owner's waiver through `waive`, and the
# Review line carries `spec <hash>`.
SR_DOC=.agents/skills/spec-review/SKILL.md
for doc in "$SR_DOC" specs/spec-review.md; do
  assert_file_contains "$doc" "never satisfies the gate" "review line (AC18): $doc says a not-run review never satisfies the gate"
  assert_file_contains "$doc" "· waived — <words> · not run — <reason> · spec <hash> ·" "review line (AC18): $doc gives the waived line"
  assert_file_contains "$doc" "open · spec <hash> ·" "review line (AC18): $doc gives the run line with spec <hash>"
  assert_file_contains "$doc" "not run — <reason> · spec <hash> ·" "review line (AC18): $doc gives the not-run line with spec <hash>"
done
assert_file_contains "$SR_DOC" 'spec_review.py waive <spec> --words "<the owner'"'"'s words>"' "review line (AC18): /spec-review names the waive command"
assert_file_contains "$SR_DOC" "row is the owner's waiver, and only the owner gives it" "review line (AC18): /spec-review says option B is the owner's waiver"
assert_file_contains "$SR_DOC" "no unattended run settles the row on B or calls \`waive\`" "review line (AC18): /spec-review keeps the waiver off unattended runs"
assert_file_contains specs/spec-review.md "B) build without a review — the owner's waiver, through \`waive\`" "review line (AC18): the living spec's RV<run> row names the waiver"
assert_file_contains .agents/skills/slice/SKILL.md "review stale" "review line (AC18): /slice names review stale"
# specs/spec-review-trigger.md AC10 (D3): every unattended route passes the flag
# to the trigger and to /slice, so an unattended spec is always reviewed.
# /make-it-simpler runs no planner since master #581, so it has no row here.
for pair in "yolo:$YOLO_A" "auto-push:$AUTOPUSH_A" "routines.md lane runs:$CROSSING"; do
  label="${pair%%:*}"; body="${pair#*:}"
  assert_contains "$body" "slice.py review-trigger --spec specs/<feature>.md --unattended" "review-trigger (AC10): $label passes --unattended to the trigger"
  assert_contains "$body" "\`/slice specs/<feature>.md --unattended\`" "review-trigger (AC10): $label passes --unattended to /slice"
done

# Negative pins: the retired filing ceremony must not reappear. A bare
# "upsert" pin would false-flag the pre-existing worked example
# specs/upsert-depends-on.md, so these target the actual invocation and
# markers that made up Step 8 instead of the substring.
for absent in "task-registry.py upsert" "--derive-id design" "--apply --approve" \
              "> Approved" "TODO(shortcut)" "File slices" \
              "after approval only"; do
  assert_false "design-planning: SKILL.md must not contain '$absent'" -- grep -qF -- "$absent" "$SDP_SKILL"
done
assert_file_not_matches "$SDP_SKILL" '"approved"' \
  "design-planning: SKILL.md no longer treats the bare word approved as approval"

# The template's build-order table and Slice criteria list are gone; /slice
# owns sizing now.
SDP_TEMPLATE=.agents/skills/system-design-planning/templates/architecture-spec-template.md
for absent in "| # | Slice |" "### Slice criteria"; do
  assert_false "design-planning: template must not contain '$absent'" -- grep -qF -- "$absent" "$SDP_TEMPLATE"
done
# The Build order heading survives -- it is one of the nine pinned headings --
# with one line saying /slice fills it, not the table itself.
assert_file_contains "$SDP_TEMPLATE" "## Build order" \
  "design-planning: template keeps the Build order heading"
assert_prose_contains "$SDP_TEMPLATE" "/slice fills this section's table" \
  "design-planning: template says /slice fills the Build order table"

# --- brainstorm: Step 6's template carries § Decisions with a Source column ---
# specs/plan-slices-and-handover.md AC11. /plan Step 1 carries a settled tree
# forward only when it can read a § Decisions table -- Step 6 must write one,
# every row `user`, so a brainstormed spec is on equal terms with a planned
# one.
BRAINSTORM_SKILL=.agents/skills/brainstorm/SKILL.md
assert_file_contains "$BRAINSTORM_SKILL" "## Decisions" \
  "brainstorm: Step 6 template carries a Decisions section"
assert_file_contains "$BRAINSTORM_SKILL" "| Source |" \
  "brainstorm: Step 6 template's Decisions table carries a Source column"

# Decisions sits between the free-form design section and Acceptance
# Criteria -- the template has no Edge Cases heading of its own, so the
# order check degrades to Decisions-before-Acceptance-Criteria only.
flat_brainstorm="$(flatten "$BRAINSTORM_SKILL")"
assert_precedes "$flat_brainstorm" '## Decisions' '## Acceptance Criteria' \
  "brainstorm: template lists Decisions before Acceptance Criteria"

# --- build: /build files slices, reads the ready set, closes with a handover ---
# specs/plan-slices-and-handover.md AC12. Pre-flight files an unlinked slice
# header through /slice --file --approve (/yolo omits --approve); a plan
# with no ### Slice headings is one implicit slice over implementation_paths,
# so every plan written before this spec still builds; Parallel Dispatch
# Assessment reads slice.py ready instead of guessing independence from
# prose; the delegation prompt carries the slice's Surface (with the
# [SURFACE] + escape), the blocking slices' handovers, and the tool-call
# budget with the ## Not finished list; Slice Close runs slice.py check
# (undeclared:/untouched:), writes the > Handover: blockquote, and records
# an interrupted slice as unfinished: rather than renumbering; Phase 6
# counts nested rows and calls a header/child mismatch the forbidden state.
# Pinned by the smallest falsifiable unit: the literal flags and phrases,
# plus the negative pins that keep the retired prose from creeping back.
BUILD_SKILL=.agents/skills/build/SKILL.md
for token in "upsert <id> --spec" "unlinked <id>" "implicit slice" \
             "slice.py ready" "intersecting pair" \
             "> Handover:" "## Not finished" "slice.py check" \
             "undeclared:" "untouched:" "unfinished:" "<short-sha>..<short-sha>" \
             "forbidden state" "Use in the session the build prompt starts" \
             "slice header" "omit \`--approve\`"; do
  assert_file_contains "$BUILD_SKILL" "$token" "build: SKILL.md contains '$token'"
done

# The implicit slice and the [SURFACE] line moved with their text (specs/lean-build-skill.md).
assert_file_contains .agents/skills/slice/references/plan-block.md "implementation_paths" \
  "build: plan-block.md defines the implicit slice over implementation_paths"
assert_file_contains .agents/skills/build/references/parallel-dispatch.md "[SURFACE] +" "build: the delegation prompt carries the [SURFACE] line"

# build/SKILL.md stays under a line budget; the design-stack gates and harness dispatch notes live in
# build/references/ and SKILL.md points at them.
build_lines="$(wc -l < "$BUILD_SKILL" | tr -d ' ')"
assert_eq "yes" "$([ "$build_lines" -le 600 ] && echo yes || echo "no ($build_lines lines)")" \
  "build: SKILL.md is at most 600 lines"

# specs/blocked-exit.md (#440): a Builder that cannot satisfy a slice stops with
# one `[BLOCKED]` line; /build persists it as `> Blocked:`, never retries the
# slice, and reports it in Phase 6 beside the ambiguities. The line format is
# defined once, in harness-dispatch.md § Blocked exit.
DISPATCH_REF=.agents/skills/build/references/harness-dispatch.md
assert_file_contains "$DISPATCH_REF" "## Blocked exit" "blocked: harness-dispatch.md holds § Blocked exit"
assert_file_contains "$DISPATCH_REF" "[BLOCKED] <reason> | tried: <what was attempted> | needs: <what would unblock it>" \
  "blocked: harness-dispatch.md defines the [BLOCKED] line"
assert_prose_contains "$DISPATCH_REF" "an acceptable result" "blocked: harness-dispatch.md calls BLOCKED an acceptable result"
flat_build="$(flatten "$BUILD_SKILL")"
flat_pd="$(flatten .agents/skills/build/references/parallel-dispatch.md)"
assert_precedes "$flat_pd" 'Delegation prompt must include' 'BLOCKED is an acceptable result' \
  "blocked: the delegation prompt list carries the blocked exit"
assert_precedes "$flat_pd" 'BLOCKED is an acceptable result' 'Role-based context injection' \
  "blocked: the blocked exit sits inside the delegation prompt list"
assert_prose_contains .agents/skills/build/references/parallel-dispatch.md 'references/harness-dispatch.md` § *Blocked exit*' \
  "blocked: the delegation prompt cites § Blocked exit"
for token in 'starts with `[BLOCKED]`' '`> Blocked:`' \
             'no Step 3 attempt, no escalation' \
             'leave the header `[ ]`' 'blocked: <n>' 'waits: <n>'; do
  assert_prose_contains "$BUILD_SKILL" "$token" "blocked: SKILL.md contains '$token'"
done
# The report template is gone (specs/lean-build-skill.md § The report): its first item is what is blocked.
assert_contains "$(section_body "$BUILD_SKILL" '## Phase 6 — Build Report')" '1. What is unfinished or blocked, first' \
  "blocked: the Phase 6 report opens with what is unfinished or blocked"

# A partial build with no ready slices must reach validation and the report
# without claiming its blocked/waiting headers or ACs are complete.
for phase in '## Phase 1.5 —' '## Phase 2 —'; do
  phase_body="$(section_body "$BUILD_SKILL" "$phase" '^##')"
  assert_contains "$phase_body" 'When the ready set is exhausted' \
    "blocked: $phase enters when no slice is ready"
  assert_contains "$phase_body" 'closed slices' \
    "blocked: $phase validates only closed slices"
  assert_not_contains "$phase_body" 'After every slice header is `[x]`' \
    "blocked: $phase does not require blocked headers to close"
done
phase_exit="$(section_body "$BUILD_SKILL" '## Phase 1 —' '^## Phase 1.5')"
assert_contains "$phase_exit" 'blocked and waiting slices stay `[ ]` and incomplete' \
  'blocked: exhausting ready preserves incomplete headers'
phase_validation="$(section_body "$BUILD_SKILL" '## Phase 4 —')"
assert_precedes "$(printf '%s' "$phase_validation" | tr '\n' ' ')" \
  'classify ACs owned by blocked or waiting slices as `⛔`' \
  'invoke `/verify-evidence --scope e2e`' \
  'blocked: Phase 4 classifies blocked ACs before e2e verification'
assert_contains "$phase_validation" 'For each remaining `user-facing` AC in the closed slices' \
  'blocked: Phase 4 verifies only completed user-facing work'

# Slice Close and the forbidden state hold for both plan grammars: the header is
# the row under each ### Slice heading, Slice Close fires on the dispatch's
# return (new block) or the last TDD: row (legacy), unfinished work
# is recorded in the handover, and a header [x] without a handover is forbidden.
for token in 'The `- [ ]` row under each `### Slice n/N` heading' \
             "Slice Close fires when the slice's work returns with every acceptance criterion" \
             'leave the header `[ ]`, write `unfinished: <AC ids>`' \
             'marked `[x]` with no `> Handover:`' \
             'confirm every `[x]` slice header has its `> Handover:`' \
             'a new block'"'"'s header carries no task id' \
             'its status lives in the one feature issue'; do
  assert_prose_contains "$BUILD_SKILL" "$token" "slice close: SKILL.md contains '$token'"
done
assert_prose_contains .agents/skills/slice/references/plan-block.md 'Slice Close fires when the last `TDD:` row passes' \
  "slice close: plan-block.md says when a legacy slice closes"
# --- three outcomes: Slice Close records agent, verification and slice results ---
# specs/slice-three-outcomes.md AC1, AC2, AC4. The orchestrator's own run
# through slice_outcome.py decides; only exit 0 closes a slice; the handover,
# the Phase 6 report and the PR body's Handovers section carry > Outcome:.
SLICE_CLOSE="$(section_body "$BUILD_SKILL" "### Slice Close" '^##')"
for token in 'slice_outcome.py --agent <true|false|unknown>' \
             'a sub-agent'"'"'s quoted test output never closes a slice' \
             'Only exit 0 (`slice_result=True SUCCEEDED`) closes it' \
             '`VERIFICATION_FAILED`' 'exit 3 (`Unknown`) leaves the header `[ ]`' \
             '> Outcome:' 'The first three lines are required' \
             "the script's last \`slice-outcome: agent_result=\` line" \
             'on exit 0 only, mark the header `[x]`'; do
  assert_contains "$SLICE_CLOSE" "$token" \
    "three outcomes: Slice Close contains '$token'"
done
PHASE6="$(section_body "$BUILD_SKILL" "## Phase 6 — Build Report" '^## [^#]')"
for token in 'an `> Outcome:` with `slice_result=True`' \
             'agent_result=<v> verification_result=<v> slice_result=<v> <LABEL>' \
             'an `[x]` whose `> Outcome:` is not `slice_result=True`'; do
  assert_contains "$PHASE6" "$token" "three outcomes: Phase 6 contains '$token'"
done
# --- run ledger: every run records itself (specs/run-ledger.md AC5) ---
# Phase 6 records the build run; /receive-review decides the parent
# changes_requested and records the rework with --parent; the reference names
# every caller, the merger's decide included.
for token in 'run_ledger.py record' 'references/run-ledger.md'; do
  assert_contains "$PHASE6" "$token" "run ledger: Phase 6 contains '$token'"
done
for token in 'run_ledger.py last --branch' \
             'run_ledger.py decide --run-id "$parent" --result changes_requested' \
             '--parent "$parent"'; do
  assert_file_contains .agents/skills/receive-review/SKILL.md "$token" "run ledger: /receive-review contains '$token'"
done
for token in 'run_ledger.py record --branch' '--slice "<n> attempts=<k> <Outcome line>"' \
             '--result merged' '--result closed' 'routine/fix/' \
             'a final human decision is never overwritten' 'never 0' 'run_ledger.py stats'; do
  assert_file_contains .agents/skills/build/references/run-ledger.md "$token" "run ledger: the reference contains '$token'"
done
# #504: Phase 6 was the only writer and the fix lane plus every producer routine
# never reach it, so a repository could open pull requests forever with an empty
# ledger. /wrap-up-session -- the one step every lane runs -- records the run too,
# adding the --pr the build could not know, and both call sites take the base
# from one stated derivation: derived twice, it mints a second run id for the
# same work and doubles every count. The merge itself is read from GitHub by
# `stats --github`, so no step after the merge has to record it.
RD_REF=.agents/skills/build/references/run-ledger.md
WRAP_SKILL=.agents/skills/wrap-up-session/SKILL.md
BASE_DERIVATION='--base "$(git merge-base <base-branch> HEAD)"'
assert_file_contains "$WRAP_SKILL" 'run_ledger.py record --branch' \
  "run ledger: /wrap-up-session records the run"
assert_file_contains "$WRAP_SKILL" 'commit the record alone (`chore(tasks): record the run`) and push it' \
  "wrap-up-check-in-recap AC5: /wrap-up-session commits and pushes the run record so it merges with the PR"
for token in "$BASE_DERIVATION" 'no `--slice`' 'references/run-ledger.md' 'stats --github'; do
  assert_file_contains "$WRAP_SKILL" "$token" "run ledger: /wrap-up-session contains '$token'"
done
# #594 (specs/run-ledger-private-usage.md AC5): callers pass the id the session
# recap keys its private usage on, and usage is read through `stats --usage`.
SESSION_ID='${CLAUDE_CODE_REMOTE_SESSION_ID:-$CLAUDE_CODE_SESSION_ID}'
assert_eq "" "$(grep -n -E '\$[0-9]' evals/core/README.md)" \
  "eval baseline: no dollar amount in evals/core/README.md, cost is a with/without ratio (#594 AC6)"
for f in "$WRAP_SKILL" "$RD_REF"; do
  assert_file_contains "$f" "$SESSION_ID" "run ledger: $f passes the recap's session id"
  assert_file_contains "$f" '`$CODEX_THREAD_ID`' "run ledger: $f passes Codex's own session id, never a minted one (#574)"
  # #575: Pi exposes its session id, the one the local reader keys a Pi session on.
  assert_file_contains "$f" '$PI_SESSION_ID' "run ledger: $f passes Pi's own session id, not a minted one"
done
assert_file_contains .agents/skills/session-recap/SKILL.md '`~/.codex/sessions`' \
  "session recap: the local setup names the Codex sessions root (#574)"
for token in 'stats --github --usage <data repository>' 'refuses a record that carries' "session recap's data"; do
  assert_file_contains "$RD_REF" "$token" "run ledger: the reference says usage lives in the recap's store ('$token')"
done
assert_eq "1" "$(grep -c '^## The base' "$RD_REF" | tr -d ' ')" \
  "run ledger: the base derivation is stated in exactly one section"
assert_contains "$PHASE6" "$BASE_DERIVATION" \
  "run ledger: /build Phase 6 passes the one stated base derivation"
assert_file_contains "$RD_REF" "$BASE_DERIVATION" \
  "run ledger: the reference carries the derivation it states"
assert_file_contains .agents/skills/build/references/candidates.md "$BASE_DERIVATION" \
  "run ledger: candidates.py rank writes into the same run, from the same base"
assert_false "run ledger: the reference no longer describes the base as an unnamed '<base sha>'" \
  -- grep -qF -- '--base <build base sha>' "$RD_REF" .agents/skills/build/references/candidates.md
for token in 'no slices is valid' 'stats --github'; do
  assert_file_contains "$RD_REF" "$token" "run ledger: the reference contains '$token'"
done
assert_contains "$(section_body "$RD_REF" '## `/wrap-up-session` —' '^## ')" 'A run with an empty `slices` list is valid' \
  "run ledger: the reference states a slice-less run is valid and counted"
SUPERSEDED="$(flatten "$WRAP_SKILL")"
assert_precedes "$SUPERSEDED" '### The Pull Request' 'Then record the run' \
  "run ledger: the record runs after the PR exists, which is where --pr comes from"
assert_precedes "$SUPERSEDED" 'Then record the run' '### Worktree integration' \
  "run ledger: the record runs before worktree integration's stop"
# The step lives inside the PR section, not in a section of its own: the SKILL.md
# line budget (specs/wrap-up-phases.md AC1) keeps the command here and the
# derivation in the reference.
assert_false "run ledger: /wrap-up-session adds no section for the record, keeping its line budget" \
  -- grep -qE '^### The run record' "$WRAP_SKILL"
# --- candidates: an opted-in slice runs N Builders (specs/parallel-candidates.md AC5) ---
# /build names the opt-in line and the open -> dispatch -> rank flow with
# discard on a stop; the references document the commands and the ledger field.
for token in '`> Candidates: <N>`' '<this skill>/references/candidates.md'; do
  assert_prose_contains "$BUILD_SKILL" "$token" "candidates: /build contains '$token'"
done
# The candidates flow is that case's steps, so it lives in the reference (specs/lean-build-skill.md).
for token in 'candidates.py open' 'candidates.py rank' 'discard'; do
  assert_prose_contains .agents/skills/build/references/candidates.md "$token" "candidates: candidates.md contains '$token'"
done
for token in 'candidates.py open --slice <n> --count <N>' 'candidates.py rank --spec' \
             'candidates.py discard --slice <n>' '--agent c<k>=' 'eligible' 'candidate number' \
             'candidates: applied c<k>' 'removed' 'references/run-ledger.md'; do
  assert_file_contains .agents/skills/build/references/candidates.md "$token" "candidates: the reference contains '$token'"
done
for token in '`candidates`' 'candidates.py rank'; do
  assert_file_contains .agents/skills/build/references/run-ledger.md "$token" "candidates: the run-ledger reference contains '$token'"
done
assert_prose_contains .agents/skills/wrap-up-session/references/closure-actions.md \
  '`> Do not re-derive:`, `> Outcome:`, `> Surface:`' \
  "three outcomes: the PR body's Handovers section carries > Outcome:"
# specs/slice-three-outcomes.md AC3: a check that did not run is reported as
# not checked with a reason, never as clean, in /verify-evidence and /quality-gate.
assert_prose_contains .agents/skills/verify-evidence/SKILL.md \
  '**Not checked is never clean.**' "three outcomes: /verify-evidence states not checked is never clean"
assert_prose_contains .agents/skills/verify-evidence/SKILL.md \
  '`not checked: <check> — <reason>`: never as a pass, never omitted' \
  "three outcomes: /verify-evidence names the not-checked wording"
for token in '`receipt: inline review — <reason>`' \
             'for each ancestor'"'"'s, ending `(inherited from <fp8>)`' \
             '`reason` is required when inline' \
             'Each `Not checked:` item reads `not checked: <check> — <reason>`' \
             'a check that did not run is never reported as clean'; do
  assert_prose_contains .agents/skills/quality-gate/SKILL.md "$token" \
    "three outcomes: /quality-gate contains '$token'"
done

assert_file_contains .agents/skills/slice/references/plan-block.md '## Legacy block' "legacy: plan-block.md holds the one definition"
assert_prose_contains .agents/skills/slice/references/plan-block.md 'when no open plan file in `tasks/plans/` classifies as legacy' "legacy: plan-block.md names the sunset condition"
assert_prose_contains "$BUILD_SKILL" 'slice/references/plan-block.md` § *Legacy block*' "slice close: legacy is defined by pointing at plan-block.md § Legacy block"
assert_prose_contains "$BUILD_SKILL" 'slice/references/plan-block.md' \
  "slice close: legacy is defined by pointing at plan-block.md"
assert_file_not_matches "$BUILD_SKILL" '^When a slice.s last `TDD:` row passes' \
  "slice close: the last TDD: row is no longer the only trigger"
assert_file_not_matches "$BUILD_SKILL" 'while any of its child rows stay' \
  "slice close: the forbidden state is not defined by child rows alone"
assert_prose_contains .agents/skills/task-registry/SKILL.md 'a new block'"'"'s status lives in its one feature issue' \
  "task-registry: /build claims only a legacy block's task"
assert_prose_contains .agents/skills/wrap-up-session/references/closure-actions.md \
  'only when `done: yes`' "closure-actions: Closes #N only when slice.py link prints done: yes"
assert_prose_contains .agents/skills/wrap-up-session/references/closure-actions.md \
  'A PR that lands some of the slices writes `Refs <ref>` instead' "closure-actions: a partial PR writes Refs <ref>"
assert_file_matches .agents/skills/task-registry/scripts/registry/upsert.py '^    _load_index\(config, plan, report_skipped=True\)' \
  "upsert: the refusal-only index load keeps no unused binding"
for ref in design-stack-gates harness-dispatch; do
  assert_file_contains "$BUILD_SKILL" "references/$ref.md" \
    "build: SKILL.md points at references/$ref.md"
done

# The ready call is described before the delegation prompt items -- a
# reflow that moves it after would have the assessment re-derive
# independence before it ever runs the command that replaced the guess.
flat_build="$(flatten "$BUILD_SKILL")"
assert_precedes "$flat_build" 'slice.py ready --plan' 'references/parallel-dispatch.md` when `slice.py ready` names' \
  "build: the ready call is described before the pointer to the delegation prompt items"

# Negative pins: the retired ceremony this spec removed must not reappear.
assert_file_not_matches "$BUILD_SKILL" "after /plan is confirmed" \
  "build: SKILL.md no longer says 'after /plan is confirmed'"
assert_file_not_matches "$BUILD_SKILL" "Tasks are independent when" \
  "build: SKILL.md no longer assesses independence from prose"

# specs/aposd-first-build.md AC4 (one-issue): /slice has no --file mode; /build
# pre-flight makes the one feature upsert; every slice is dispatched.
# An unattended lane run omits --approve alongside /yolo.
assert_prose_contains "$BUILD_SKILL" "\`/yolo\` and an unattended lane run (\`<this skill>/../wrap-up-session/references/routines.md\` § *Crossing the plan handover*) omit \`--approve\`" \
  "one-issue: pre-flight names an unattended lane run alongside /yolo"
assert_file_not_matches "$SLICE_SKILL" '--file' \
  "one-issue: slice/SKILL.md has no --file mode"
assert_file_not_matches .agents/skills/slice/references/build-prompt.md '--file' \
  "one-issue: build-prompt.md names no /slice --file"
assert_file_not_matches "$BUILD_SKILL" '--file' \
  "one-issue: build/SKILL.md names no /slice --file"
assert_file_contains "$BUILD_SKILL" 'upsert <id> --spec specs/<feature>.md --title "<feature>" --apply' \
  "one-issue: pre-flight upserts the id link printed, with --apply"
assert_file_not_matches "$BUILD_SKILL" 'derive-id' \
  "one-issue: pre-flight never re-derives the id link printed"
for token in "Only \`unlinked <id>\` runs one upsert" \
             "feature issue pending: <reason>" "feature issue not filed: <reason>" \
             "\`local-pending\`"; do
  assert_prose_contains "$BUILD_SKILL" "$token" \
    "one-issue: build pre-flight contains '$token'"
done
assert_prose_contains "$BUILD_SKILL" 'Pass `--approve` only when a person started the build' "one-issue: build pre-flight adds --approve when the build prompt authorized it (AC4)"
assert_prose_contains "$BUILD_SKILL" 'omit `--approve`' "one-issue: build pre-flight omits --approve for /yolo and unattended runs (AC4)"
# The legacy-block skip lives in the Pre-Flight section itself, not elsewhere in the file.
preflight_build="$(awk '/^## Pre-Flight Checks/{f=1} /^## Phase 1 /{f=0} f' "$BUILD_SKILL" | tr -s '[:space:]' ' ')"
assert_contains "$preflight_build" '`issue`, `linked`, `legacy` and `none` need nothing' \
  "one-issue: build pre-flight skips a legacy block"
assert_contains "$preflight_build" 'slice.py link --plan tasks/plans/<feature>.md --spec specs/<feature>.md' \
  "one-issue: build pre-flight classifies the block with slice.py link"
for f in "$BUILD_SKILL" .agents/skills/wrap-up-session/references/closure-actions.md; do
  assert_file_contains "$f" 'slice.py link' "link: $f names slice.py link"
done
assert_file_contains "$YOLO_SKILL" 'slice.py active' "link: yolo picks the plan to resume with slice.py active"
assert_eq "1" "$(grep -c 'task-registry.py upsert' "$BUILD_SKILL" | tr -d ' ')" \
  "one-issue: build/SKILL.md names exactly one upsert"

# The delegation prompt carries Delivers and the acceptance criteria, names no claim.
deleg_build="$(awk '/^## Delegation prompt must include/{p=1} /^## Role-based context injection/{p=0} p' .agents/skills/build/references/parallel-dispatch.md)"
assert_contains "$deleg_build" "Delivers" "one-issue: delegation prompt carries the slice's Delivers"
assert_contains "$deleg_build" "acceptance criteria" "one-issue: delegation prompt carries the acceptance criteria"
assert_not_contains "$deleg_build" "claim" "one-issue: delegation prompt names no per-slice claim"
assert_not_contains "$deleg_build" "exact task description" "one-issue: delegation prompt no longer carries plan rows"

# Who implements a slice (supersedes D22, docs/audits/2026-12-prompt-audit.md):
# the session builds a slice itself by default and delegates only for
# parallelism or context, cost first; the gate's reviewer stays a dispatch.
assert_file_not_matches "$BUILD_SKILL" 'Main context directly' \
  "one-issue: Step 1 has no 'Main context directly' row"
assert_file_not_matches "$BUILD_SKILL" 'implements nothing itself' \
  "delegation: /build no longer forces every slice to a sub-agent"
assert_file_not_matches AGENTS.md 'implements nothing itself' \
  "delegation: AGENTS.md no longer forces every slice to a sub-agent"
for token in "This session implements a slice itself by default" "A sub-agent costs more than it looks" \
             "**parallelism**" "**context**" "lone ready slice" "serialized pair" \
             "Verification stays central" "the build says so in one line" \
             "fresh-context reviewer in \`/quality-gate\` stays a dispatch"; do
  assert_prose_contains "$BUILD_SKILL" "$token" \
    "delegation: build rule contains '$token'"
done
who="$(tr -s '[:space:]' ' ' < "$BUILD_SKILL")"
assert_precedes "$who" 'A sub-agent costs more than it looks' 'Delegate only when it buys something' \
  "delegation: the rule states a sub-agent's cost before when delegation is worth it"

# [AMBIGUITY] lines are written to the plan file the moment a dispatch returns,
# and Phase 4.5 reads them from there: a compaction (auto, manual, or idle while
# a background suite runs) summarises agent output in context away.
assert_prose_contains "$BUILD_SKILL" 'copy every line of its output that starts with `[AMBIGUITY]` verbatim into the plan file' \
  "ambiguity: a returning dispatch's [AMBIGUITY] lines are persisted to the plan file"
assert_precedes "$flat_build" 'starts with `[AMBIGUITY]` verbatim' 'Step 2 — Per-Slice Spec Compliance Check' \
  "ambiguity: the persist rule sits with the dispatch, before the compliance check"
assert_prose_contains "$BUILD_SKILL" 'above any `> [AMBIGUITY]` lines already there' \
  "ambiguity: Slice Close keeps > Handover: as the blockquote's first line"
ambiguity_phase="$(section_body "$BUILD_SKILL" "## Phase 4.5 —" '^##')"
assert_contains "$ambiguity_phase" 'for lines starting with `> [AMBIGUITY]`' \
  "ambiguity: Phase 4.5 greps the persisted lines"
assert_contains "$ambiguity_phase" 'tasks/plans/<feature>.md' \
  "ambiguity: Phase 4.5 reads the plan file"
assert_file_not_matches "$BUILD_SKILL" 'Grep every agent output captured this build' \
  "ambiguity: Phase 4.5 no longer greps agent output held in context"
assert_prose_contains "$BUILD_SKILL" '`> [AMBIGUITY] …` line after the last `>` line (else the rows)' \
  "ambiguity: the writer appends after the last > line, so > Handover: stays first after a slice closed"
assert_prose_contains "$BUILD_SKILL" 'the `### Slice N/N` heading once every slice has closed' \
  "ambiguity: a post-close repair files under the Slice N/N heading, not 'the last one'"
assert_not_contains "$ambiguity_phase" 'Touched: <file paths>' \
  "ambiguity: the batch states only what the persisted line records (no Touched: paths)"
assert_prose_contains .agents/skills/quality-gate/SKILL.md 'the plan file'"'"'s `> [AMBIGUITY]` lines in `tasks/plans/<feature>.md` when a build persisted them, else this run'"'"'s lines' \
  "ambiguity: /quality-gate's deferral list reads the persisted lines, falling back to this run's"
assert_prose_contains .agents/skills/wrap-up-session/references/closure-actions.md 'then any `> [AMBIGUITY]` lines below them' \
  "ambiguity: the PR body's Handovers section carries the persisted lines"

# --- wrap-up: PR body gains a Handovers section before the linkage check ---
# specs/plan-slices-and-handover.md AC13. Step 7's Pull Request section
# writes a `## Handovers` block -- one `### Slice n/N` heading per slice,
# its lines verbatim -- before the linkage check reads the body, and falls
# back to the commit message when there is no tracker to host a PR.
WRAP_SKILL=.agents/skills/wrap-up-session/SKILL.md
CA_FILE=.agents/skills/wrap-up-session/references/closure-actions.md
for token in "## Handovers" "### Slice n/N" "commit message"; do
  assert_file_contains "$CA_FILE" "$token" "wrap-up: closure-actions.md contains '$token'"
done
assert_file_contains "$WRAP_SKILL" "§ *Handovers*" "wrap-up: SKILL.md points at the Handovers section"

flat_handovers="$(flatten "$CA_FILE")"
assert_precedes "$flat_handovers" '## Handovers' 'pr_linkage.py check' \
  "wrap-up: ## Handovers section appears before the linkage check"

# --- workflow: AGENTS.md § Workflow steps 2-4 after the build prompt replaced the y gate
# specs/plan-slices-and-handover.md AC14. The planner interviews, slices and
# hands over; the fresh session the build prompt starts files and builds. The
# pins are the vocabulary a reader needs to find the skills, the two retired
# gates as negative pins, and the five glossary terms in tasks/concepts.md.
WORKFLOW="$(awk '/^## Workflow/{p=1} p&&/^## Review Gate/{exit} p' AGENTS.md)"
for token in "/grill-me" "/brainstorm" "DECISIONS CARRIED" "/grilling" \
             "/system-design-planning" "/slice" "build prompt" "fresh session" \
             "> Handover:" "never builds and never files" \
             "Spec and plan are ready to be built" "upsert <id>" \
             "slice.py ready" "/auto-push" "/yolo"; do
  assert_contains "$WORKFLOW" "$token" "workflow: AGENTS.md § Workflow names '$token'"
done
assert_not_contains "$WORKFLOW" "--file" \
  "one-issue: AGENTS.md § Workflow names no /slice --file"
assert_not_contains "$WORKFLOW" "Confirm with 'y' to begin" \
  "workflow: the y gate is gone from AGENTS.md § Workflow"
assert_not_contains "$WORKFLOW" "**approved**" \
  "workflow: the approved parenthetical is gone from AGENTS.md § Workflow"
assert_not_contains "$WORKFLOW" "Do not proceed without user confirmation" \
  "workflow: the planning session no longer waits for a confirmation word"

for term in "build prompt" "handover" "ready set" "slice" "surface"; do
  assert_file_contains tasks/concepts.md "- **$term** —" \
    "workflow: tasks/concepts.md defines '$term'"
done

# --- fewer full runs (build): the full suite only at the cached baseline -----
# specs/fewer-full-suite-runs.md AC4. The pre-flight baseline goes through
# cached-suite.sh and records the base SHA; the pre-flight also resolves the
# project's `Affected tests:` command (with `{base}`) and the fallback when a
# project declares none. Every other checkpoint -- Step 3, the parallel
# barrier, the slice close, Phase 2 and the post-quality-gate run -- names the
# affected-test command instead of the full suite.
PREFLIGHT="$(section_body "$BUILD_SKILL" "## Pre-Flight Checks" '^##')"
for token in "cached-suite.sh -- " "base SHA" "Affected tests:" "{base}" "declares none"; do
  assert_contains "$PREFLIGHT" "$token" "fewer full runs: /build pre-flight names '$token'"
done
assert_contains "$(section_body .agents/skills/build/references/parallel-dispatch.md "## Parallel Dispatch Assessment" '^## ')" "affected-test command" \
  "fewer full runs: parallel dispatch runs the affected-test command centrally"
for heading in "### Slice Close" \
               "## Phase 2 —" "## Phase 3 — Quality Gate"; do
  assert_contains "$(section_body "$BUILD_SKILL" "$heading" '^##')" "affected-test command" \
    "fewer full runs: /build '$heading' runs the affected-test command"
done
for heading in "### Step 3 — Fix Failures" "### Slice Close" "## Phase 2 —" "## Phase 3 — Quality Gate"; do
  body="$(section_body "$BUILD_SKILL" "$heading" '^##')"
  for retired in "full test suite" "complete test suite" "run the full suite"; do
    assert_not_contains "$body" "$retired" \
      "fewer full runs: /build '$heading' no longer says '$retired'"
  done
done
assert_file_not_matches "$BUILD_SKILL" "Full test suite after every task" \
  "fewer full runs: Key Principles no longer says 'Full test suite after every task'"

# --- affected declaration: this repository's `Affected tests:` line ----------
# specs/fewer-full-suite-runs.md AC7. Below the end marker, so /sync keeps it.
BELOW_END="$(awk '/<!-- jplugin-agentic-development:end -->/{p=1; next} p' AGENTS.md)"
assert_contains "$BELOW_END" "Affected tests: bash tests/affected.sh --run {base}" \
  "affected declaration: AGENTS.md declares the command below the end marker"
# The cache key hashes the command, so every skill that runs the full suite
# reads it from one declaration instead of spelling it itself.
assert_contains "$BELOW_END" "Full suite: bash tests/run.sh" \
  "affected declaration: AGENTS.md declares the full-suite command below the end marker"
for skill in build yolo auto-push wrap-up-session; do
  assert_file_contains ".agents/skills/$skill/SKILL.md" "\`Full suite:" \
    "affected declaration: /$skill reads the declared full-suite command"
done
assert_contains "$PREFLIGHT" "cached-suite.sh -- <affected-test command>" \
  "affected declaration: /build runs the affected-test command through the lock"

# --- fewer full runs (wrap-up, pipelines): every full run goes through the cache
# specs/fewer-full-suite-runs.md AC5. /wrap-up-session Step 6 and the Step 7.5
# merged-result run, and the /yolo and /auto-push pre-flight baselines, so
# /build's baseline and a Step 6 on a proven-green tree reuse the record.
WRAP_SKILL=.agents/skills/wrap-up-session/SKILL.md
# The closure actions after pr-sync live in their own reference file, $CA_FILE.
assert_contains "$(section_body "$WRAP_SKILL" "### Full suite" '^###? ')" "cached-suite.sh -- " \
  "fewer full runs: /wrap-up-session § Full suite runs the full suite through cached-suite.sh"
assert_contains "$(section_body "$CA_FILE" "## Local worktree merge")" "cached-suite.sh -- " \
  "fewer full runs: /wrap-up-session's local worktree merge run goes through cached-suite.sh"
for pipeline in yolo auto-push; do
  baseline_line="$(grep -F '**Test baseline**' ".agents/skills/$pipeline/SKILL.md")"
  assert_contains "$baseline_line" "cached-suite.sh -- " \
    "fewer full runs: /$pipeline pre-flight baseline goes through cached-suite.sh"
  # /plan and the pre-flight write to the tree before /build starts, so a
  # baseline run here would hash a tree /build never sees.
  assert_contains "$baseline_line" "Do not run a baseline here" \
    "fewer full runs: /$pipeline leaves its baseline to /build's pre-flight"
done
assert_contains "$(flatten AGENTS.md)" "Every slice closes with the affected-test command" \
  "fewer full runs: AGENTS.md § Workflow closes a slice with the affected-test command"
assert_not_contains "$(flatten AGENTS.md)" "closes with the full suite" \
  "fewer full runs: AGENTS.md § Workflow no longer closes a slice with the full suite"
BLOCK="$(awk '/jplugin-agentic-development:begin/{p=1} p; /jplugin-agentic-development:end/{exit}' AGENTS.md)"
for token in "Full suite: <command>" "Affected tests: <command with {base}>"; do
  assert_contains "$BLOCK" "$token" "fewer full runs: the managed block tells every project to declare '$token'"
done

# --- suite admission is shared by full and targeted runs --------------------
# specs/resolve-each-wait-once.md AC4: the wait rule lives once, in
# references/waiting.md, and every place that waits cites it.
WAITING=.agents/references/waiting.md
flat_waiting="$(flatten "$WAITING")"
for token in "run_in_background" "completion notification" \
             'foreground `sleep`' 'poll loop' "leaves the working tree alone" \
             "A refusal is not a test result." "never count it as a fix attempt" \
             'already running` on stderr means nothing ran' \
             "The host's notification." "the host's blocking wait" "Never a poll loop of your own." \
             "A worker never ends its turn on a running job."; do
  assert_contains "$flat_waiting" "$token" "wait rule: waiting.md names '$token'"
done
for skill in "$BUILD_SKILL" "$WRAP_SKILL"; do
  flat="$(flatten "$skill")"
  for token in "cached-suite.sh" "targeted" "<this skill>/../../references/waiting.md" \
               "a refusal is not a test result" "waits for the running suite"; do
    assert_contains "$flat" "$token" "suite admission: $skill names '$token'"
  done
  assert_not_contains "$flat" "agent-side poll loop" "wait rule: $skill keeps no copy of the wait rule"
done
for cited in .agents/skills/debug/SKILL.md .agents/skills/verify-evidence/SKILL.md \
             .agents/skills/wrap-up-session/references/closure-actions.md; do
  assert_contains "$(flatten "$cited")" "<this skill>/../../references/waiting.md" "wait rule: $cited cites waiting.md"
done
assert_not_contains "$(flatten .agents/skills/verify-evidence/SKILL.md)" "Poll intervals" \
  "wait rule: /verify-evidence carries no fixed poll interval"
# A refusal is never a failed fix: /build calls it a wait (§ When the evidence stops changing).
assert_contains "$(flatten "$BUILD_SKILL")" "it is a wait, not an attempt" \
  "suite admission: $BUILD_SKILL says a refusal is a wait, not an attempt"
assert_contains "$(flatten "$WRAP_SKILL")" "never count it as a fix attempt" \
  "suite admission: $WRAP_SKILL says a refusal is no fix attempt"
assert_contains "$(flatten "$BUILD_SKILL")" "A green run of the same command and tree is reused." \
  "suite admission: /build states that a green run is reused"
# AGENTS.md names the wrapper and the wait; what the wrapper does inside (reuse,
# waiting for the running suite, exit 3) is /build's to state (specs/slice-close-checks.md
# edge case 7), pinned by the loop and the assertions above.
assert_contains "$(flatten AGENTS.md)" "<jplugin root>/references/waiting.md" \
  "suite admission: AGENTS.md cites waiting.md"

# --- quality receipt (gate): /quality-gate owns the one review pass and mints its receipt
# specs/quality-receipt-closure.md AC4. Security runs as phase 3 over the
# gate's own file list, before the dispatched APOSD phase 4 so the design
# reviewer sees the security fixes; nothing edits the tree after phase 4; the
# affected tests run through the cache as phase 5 and receipt.py write mints
# the receipt as phase 6. A write refusal is `Receipt: none`, never GO.
QG_SKILL=.agents/skills/quality-gate/SKILL.md
assert_file_matches "$QG_SKILL" '^argument-hint: .*--scope <path>.*--parent <fingerprint>' \
  "quality receipt: /quality-gate's argument hint takes --scope and --parent <fingerprint>"
flat_qg="$(flatten "$QG_SKILL")"
prev=""
for heading in "## Phase 0 — Gate Integrity" "## Phase 1 — Review" "## Phase 2 — Apply and Dispute" "## Phase 3 — Tie-break" \
               "## Phase 4 — Tests" "## Phase 5 — Receipt" "## Output"; do
  if [ -n "$prev" ]; then
    assert_precedes "$flat_qg" "$prev" "$heading" \
      "quality receipt: '$heading' follows the phase before it"
  fi
  prev="$heading"
done
SCOPE_QG="$(section_body "$QG_SKILL" "## Scope")"
for token in "receipt.py fingerprint" "untracked" "tasks/**" "--scope"; do
  assert_contains "$SCOPE_QG" "$token" "quality receipt: the gate's Scope names '$token'"
done
assert_not_contains "$SCOPE_QG" "git diff --name-only <base>..HEAD" \
  "quality receipt: the gate's file list is no longer the committed diff alone"
QG_LENS=.agents/skills/quality-gate/references
SEC_QG="$(cat "$QG_LENS/lens-security.md")"
for token in "/security-scan" "the gate's own file list" "untracked" "(lens: security)"; do
  assert_contains "$SEC_QG" "$token" "quality receipt: the security lens names '$token'"
done
assert_contains "$flat_qg" "No phase after 2" \
  "quality receipt: the gate forbids edits after the apply phase"
TESTS_QG="$(section_body "$QG_SKILL" "## Phase 4 — Tests")"
for token in "Affected tests:" "cached-suite.sh -- " "\"tree\"" "never a silent fix"; do
  assert_contains "$TESTS_QG" "$token" "quality receipt: phase 4 names '$token'"
done
RECEIPT_QG="$(section_body "$QG_SKILL" "## Phase 5 — Receipt")"
for token in "receipt.py write --outcome" "--parent <fingerprint>" "--git-common-dir" \
             "never supplies a verdict" "Receipt: none —" "builder canary" "sha256"; do
  assert_contains "$RECEIPT_QG" "$token" "quality receipt: phase 5 names '$token'"
done
OUTPUT_QG="$(section_body "$QG_SKILL" "## Output")"
assert_contains "$OUTPUT_QG" "Receipt: <GO|HOLD|STOP> <fp8> policy <qg1-xxxxxxxx> [parent <fp8>]" \
  "quality receipt: the Output block carries the Receipt line"
assert_contains "$OUTPUT_QG" "Receipt: none — <receipt.py stderr>" \
  "quality receipt: the Output block carries the refusal form"

# --- gate load: Phase 3 judges scale against a stated load ------------------
# specs/review-load-and-failure-cases.md AC5. The gate had no scale lens at all.
# It lives inside Phase 3 (D8): phases 1-4 are pinned in receipt.py and above,
# so a new phase number would break every receipt reader. The Output's human
# layer is presentation only (D15) — its Verdict: is the receipt's, never a new one.
assert_file_matches "$QG_LENS/lens-security.md" '^# Lens: `security` — security and load$' \
  "gate load: the security lens is headed security and load"
LOAD_QG="$(flatten "$QG_LENS/lens-security.md")"
for token in 'Load assumed:' 'finding-model.md` § *Expected load*' 'scale patterns'; do
  assert_contains "$LOAD_QG" "$token" "gate load: the security lens names '$token'"
done
for token in 'What this change does:' 'Load assumed:' 'Reported, not applied:' '1. [' \
             'failure:' 'Lean: -<N> lines possible' 'Not checked:'; do
  assert_contains "$OUTPUT_QG" "$token" "gate load: the Output block carries '$token'"
done
assert_precedes "$OUTPUT_QG" 'What this change does:' 'Phase 1 — Review' \
  "gate load: the Output opens with What this change does:"
assert_precedes "$OUTPUT_QG" 'Receipt: <GO|HOLD|STOP>' 'Lean: -<N> lines possible' \
  "gate load: Lean: follows the receipt line"
assert_precedes "$OUTPUT_QG" 'Lean: -<N> lines possible' 'Not checked:' \
  "gate load: the Output ends with Lean: then Not checked:"
assert_contains "$OUTPUT_QG" 'Verdict: <GO|HOLD|STOP> — the receipt verdict' \
  "gate load: the Output's Verdict: line is the receipt verdict"

# --- split by job: function size is a job count, not a line count -------------
# specs/review-load-and-failure-cases.md AC6. "Functions >20 LOC -> split" pushed
# toward shallow helpers that exist only to make a function shorter — the APOSD
# red flag the same gate reports in Phase 4. The structure lens is the rule's one
# home (specs/standards-single-home.md); AGENTS.md names that lens instead of
# restating it, so the two cannot drift.
CLEAN_QG="$(section_body "$QG_LENS/lens-structure.md" '## Clean code' '^#')"
AGENTS_CORE="$(section_body AGENTS.md '## Core Principles')"
assert_contains "$CLEAN_QG" 'split by job' "split by job: the /quality-gate structure lens says split by job"
assert_contains "$CLEAN_QG" 'never by line count' "split by job: the /quality-gate structure lens says never by line count"
assert_contains "$CLEAN_QG" 'long parameter list' "split by job: the /quality-gate structure lens keeps the parameter rule"
assert_contains "$AGENTS_CORE" 'quality-gate/references/lens-structure.md' "split by job: AGENTS.md § Core Principles points at the structure lens"
for body in "$CLEAN_QG" "$AGENTS_CORE"; do
  case "$body" in "$CLEAN_QG") where="/quality-gate structure lens" ;; *) where="AGENTS.md § Core Principles" ;; esac
  assert_not_contains "$body" '20 LOC' "split by job: $where no longer carries a 20-LOC rule"
done

# --- shortcuts: the ledger, on demand -----------------------------------------
# specs/review-load-and-failure-cases.md AC7. /wrap-up-session § Shortcut ledger
# stays the one home of the command and format; /tidy cites it rather than
# restating the grep, so the two cannot drift. The pattern now matches C-block
# and HTML comment markers too; tests/test-instruction-budget.sh holds wrap-up
# to its 300 lines.
WRAP_SKILL=.agents/skills/wrap-up-session/SKILL.md
ledger="$(grep -F 'TODO\(shortcut\):' "$WRAP_SKILL")"
assert_contains "$ledger" "(#|//|--|/\\*|<!--) ?TODO\\(shortcut\\):" \
  "shortcuts: the ledger pattern matches #, //, --, /* and <!-- prefixes"
# The samples run through the pattern the skill actually prints. They are built
# from a variable so this file never becomes a ledger row itself.
pattern="$(printf '%s' "$ledger" | sed -n "s/.*grep -rnE '\([^']*\)'.*/\1/p")"
tag='TODO(shortcut):'
for marker in "# $tag x" "// $tag x" "/* $tag x */" "<!-- $tag x -->"; do
  hit="$(printf '%s\n' "$marker" | grep -cE "$pattern" || true)"
  assert_eq "1" "$hit" "shortcuts: the ledger pattern matches '$marker'"
done
assert_eq "0" "$(printf 'a `%s` marker in prose\n' "$tag" | grep -cE "$pattern" || true)" \
  "shortcuts: a marker mentioned in prose is not a ledger row"
TIDY_SKILL=.claude/skills/tidy/SKILL.md
shortcuts_row="$(grep '^| `shortcuts` |' "$TIDY_SKILL")"
assert_contains "$shortcuts_row" '`/wrap-up-session` § *Shortcut ledger*' \
  "shortcuts: /tidy's shortcuts check cites the ledger's one home"
assert_contains "$shortcuts_row" '`no-trigger`' \
  "shortcuts: /tidy's shortcuts check reports no-trigger markers"
assert_contains "$shortcuts_row" 'Tier 1' \
  "shortcuts: a no-trigger marker is Tier 1"
assert_not_contains "$shortcuts_row" 'grep -rnE' \
  "shortcuts: /tidy cites the ledger command instead of restating it"

# --- no wrap-up reviewer: wrap-up dispatches no reviewer of its own ----------
# specs/quality-receipt-closure.md AC7. Before #188, wrap-up ran 4 dispatched
# review passes (Step 4) plus an inline /security-scan (Step 3.5). Both are
# gone: /quality-gate is the one review pass per diff, and wrap-up only checks
# its receipt.
flat_wrap="$(flatten "$WRAP_SKILL")"
# Targets the dispatch machinery itself, not the disclaimer sentence in Step 4
# that names these personas on purpose to say wrap-up dispatches none of them.
for token in "Review Payload" "Parallel Code Review" "Dispatch Disclosure" \
             "Finding Classification" "Agent assignments:"; do
  assert_not_contains "$flat_wrap" "$token" \
    "no wrap-up reviewer: $WRAP_SKILL no longer carries '$token'"
done
assert_file_not_matches "$WRAP_SKILL" '^### Pass [0-9]' \
  "no wrap-up reviewer: $WRAP_SKILL no longer defines its own review passes"
assert_file_not_matches "$WRAP_SKILL" '^## Step 3\.5' \
  "no wrap-up reviewer: $WRAP_SKILL no longer has a Step 3.5 security scan"
assert_file_not_matches "$WRAP_SKILL" '^## Step 5 —' \
  "no wrap-up reviewer: $WRAP_SKILL no longer has a Step 5 apply-and-reconcile"
assert_file_not_matches "$WRAP_SKILL" '^#+ Step ' \
  "wrap-up phases: $WRAP_SKILL has no numbered step heading"

# --- receipt check: wrap-up § Quality receipt reuses the gate's receipt --------------
# specs/quality-receipt-closure.md AC8. On `valid` it reuses the receipt; on
# `diff-changed` it re-enters the gate at delta scope with --parent; on any
# other stale reason, at full scope, once. It approves a HOLD only after a
# human answer in an interactive run, and never on an unattended one.
WRAP_STEP4="$(section_body "$WRAP_SKILL" "### Quality receipt" '^###? ')"
for token in "receipt.py check" "diff-changed" "--scope <delta paths> --parent <fp>" \
             "at full scope" "Quality receipt:" "receipt.py approve --fingerprint" \
             "Interactive run" "Unattended run" "never approves" "Terminal PR assertion"; do
  assert_contains "$WRAP_STEP4" "$token" \
    "receipt check: /wrap-up-session § Quality receipt names '$token'"
done
assert_contains "$WRAP_STEP4" "an unchanged tree" \
  "receipt check: /wrap-up-session § Quality receipt runs no second gate on the same tree"
# receipt.py reports an unapproved HOLD as `stale verdict HOLD`, never as
# `valid HOLD`; the approval path keys on that line, before any re-entry, and
# takes the fingerprint from `receipt.py fingerprint` (check prints none there).
assert_contains "$WRAP_STEP4" "stale verdict HOLD" \
  "receipt check: /wrap-up-session § Quality receipt keys the approval path on 'stale verdict HOLD'"
assert_contains "$WRAP_STEP4" "receipt.py fingerprint" \
  "receipt check: /wrap-up-session § Quality receipt reads the HOLD's fingerprint from receipt.py fingerprint"
assert_not_contains "$WRAP_STEP4" "\`valid HOLD\` (not yet approved)" \
  "receipt check: /wrap-up-session § Quality receipt names no 'valid HOLD' line receipt.py never prints"

# --- closure PR: § The closure loop is rewritten around the closure engine -------------
# specs/quality-receipt-closure.md AC9. From § Quality receipt on, wrap-up performs the
# actions closure.py step prints, with its state file under the git common
# dir, never --no-verify, and the PR body carries the receipt line and a
# Closure section while still passing the linkage check.
STEP7="$(section_body "$WRAP_SKILL" "### The closure loop" '^###? ')"
for token in "closure.py step" "git-common-dir" "action <name>" "terminal"; do
  assert_contains "$STEP7" "$token" "closure PR: § The closure loop names '$token'"
done
assert_contains "$flat_wrap" "closure/<sanitized branch>.json" \
  "closure PR: the closure state path lives under the git common dir"
assert_not_contains "$flat_wrap" "--no-verify" \
  "closure PR: wrap-up commits never pass --no-verify"
flat_ca="$(flatten "$CA_FILE")"
assert_not_contains "$flat_ca" "--no-verify" \
  "closure PR: closure-action commits never pass --no-verify"
assert_contains "$flat_wrap" "the \`Quality receipt: <verdict> · <fp8> · policy <v>\` line" \
  "closure PR: the PR body carries the Quality receipt line from § Quality receipt"
assert_contains "$flat_wrap" "a \`## Closure\` section" \
  "closure PR: the PR body carries a ## Closure section"
PR_SECTION="$(section_body "$WRAP_SKILL" '### The Pull Request' '^###? ')"
assert_contains "$PR_SECTION" "pr_linkage.py" \
  "closure PR: the PR section still runs the linkage check"
assert_contains "$PR_SECTION" "pr-sync" \
  "closure PR: the pull-request section is the pr-sync action"

# --- closure CI: mergeability, CI watch and bounded repair ------------------
# specs/quality-receipt-closure.md AC10.
CI_SECTION="$(section_body "$CA_FILE" "## CI watch and repair")"
MERGE_SECTION="$(section_body "$CA_FILE" "## Mergeability")"
assert_contains "$MERGE_SECTION" "gh_pr.py mergeable <n>" \
  "closure CI: mergeability names 'gh_pr.py mergeable <n>' (REST, specs/github-rest-in-sandboxes.md AC11)"
for token in "gh_pr.py checks <n> --watch --required" "run_in_background" \
             "gh_pr.py checks <n> --watch" "30 minutes" "2-minute registration window" \
             "gh run view <run-id> --log-failed" "/debug" "re-enters \`/wrap-up-session\` § *Quality receipt*" "§ *Full suite*" \
             "2 total"; do
  assert_contains "$CI_SECTION" "$token" "closure CI: CI Watch and Repair names '$token'"
done
assert_contains "$flat_ca" "triggers on \`pull_request\`" \
  "closure CI: ci: none requires no pull_request-triggered workflow too"

# --- closure conflicts: merge, never rebase, never force ---------------------
# specs/quality-receipt-closure.md AC11.
CONFLICT_SECTION="$(section_body "$CA_FILE" "## Conflict repair")"
for token in "git merge origin/<base>" "git merge origin/<branch>" \
             "never \`rebase\`" "never \`--force\`" "git merge --abort" \
             "merge: unresolved" "at most 1 round"; do
  assert_contains "$CONFLICT_SECTION" "$token" "closure conflicts: Conflict Repair names '$token'"
done
assert_not_contains "$flat_wrap" "pull --rebase" \
  "closure conflicts: wrap-up no longer resolves a non-fast-forward push with pull --rebase"
assert_not_contains "$flat_ca" "pull --rebase" \
  "closure conflicts: closure-actions.md never resolves a non-fast-forward push with pull --rebase"
PUSH_FAILURE="$(section_body "$CA_FILE" "## Push failures")"
assert_contains "$PUSH_FAILURE" "Conflict repair" \
  "closure conflicts: the non-fast-forward row routes to Conflict Repair"

# --- closure deploy: verify-deploy runs when a target applies, else n/a -----
# specs/quality-receipt-closure.md AC12. A moved HEAD re-enters § Quality receipt once.
STEP8="$(section_body "$CA_FILE" "## Deployment verification")"
for token in "/verify-evidence --scope deployment" "head-moved: true" "head-moved: false" \
             "re-enters \`/wrap-up-session\` § *Quality receipt*" "deploy_reentries" "at most once" \
             "Deployments: not applicable —" "\`--skip-deploy\`"; do
  assert_contains "$STEP8" "$token" "closure deploy: § Deployment verification names '$token'"
done
assert_contains "$STEP8" "applies to the pushed branch" \
  "closure deploy: § Deployment verification names the applying-target case"
assert_contains "$STEP8" "Accepted exception" \
  "closure deploy: § Deployment verification names the accepted exception"

# --- closure record: record-closure and mark-draft are described, and the ---
# Done report carries a Closure line. specs/quality-receipt-closure.md AC13.
DONE_SECTION="$(section_body "$WRAP_SKILL" "## Done")"
RECORD_SECTION="$(section_body "$CA_FILE" "## Recording the closure") $(section_body "$CA_FILE" "## Marking a partial PR draft")"
for token in "record-closure" "gh_pr.py edit <n> --body-file" "record: recorded" "record: record-failed" \
             "mark-draft" "gh_pr.py ready <n> --undo" "partial: drafted" "partial: draft-failed" \
             "partial: no-pr" "facts known before the push"; do
  assert_contains "$RECORD_SECTION" "$token" "closure record: closure-actions.md names '$token'"
done
for token in "Closure: [complete / partial" "closure engine failed"; do
  assert_contains "$DONE_SECTION" "$token" "closure record: the Done section names '$token'"
done

# --- closure loop table: the three pointers now name real sections ----------
LOOP_TABLE="$(section_body "$CA_FILE" "## Action map")"
assert_contains "$LOOP_TABLE" "§ *Deployment verification*" \
  "closure loop table: verify-deploy points at its own section"
assert_contains "$LOOP_TABLE" "Recording the closure" \
  "closure loop table: record-closure points at its own section"
assert_contains "$LOOP_TABLE" "Marking a partial PR draft" \
  "closure loop table: mark-draft points at its own section"
# An unapproved HOLD is its own observation and action, so the engine and
# Step 4 route it the same way; a terminal line ends the run for good.
for token in "approve-hold" "receipt: hold" "approve: approved" "starts a fresh run"; do
  assert_contains "$LOOP_TABLE" "$token" "closure loop table: names '$token'"
done

# --- closure history: § Task register states the pre-push-only recording rule --------
STEP2="$(section_body "$WRAP_SKILL" "### Task register" '^###? ')"
for token in "facts known" "before" "the push" "CI, conflict-repair and deployment outcomes" \
             "never written here"; do
  assert_contains "$STEP2" "$token" "closure history: § Task register names '$token'"
done

# --- routine spine: step 5/4 name the receipt, not review passes ------------
# specs/quality-receipt-closure.md AC13.
ROUTINES=.agents/skills/wrap-up-session/references/routines.md
flat_routines="$(flatten "$ROUTINES")"
assert_contains "$flat_routines" "checks the quality receipt" \
  "routine spine: routines.md names the quality receipt in place of review passes"
assert_not_contains "$flat_routines" "review passes, tests, and the pull request" \
  "routine spine: routines.md no longer names review passes in either spine table"
# specs/wrap-up-phases.md AC10: the same ban reaches every lane file and the
# README's flow line, which described wrap-up as running review passes.
for lane in .agents/skills/task-registry/lanes/*.md; do
  assert_file_not_matches "$lane" 'wrap-up-session` — review passes' \
    "routine spine: $lane no longer says wrap-up runs review passes"
done
for lane in architect build fix improve janitor plan workflow; do
  assert_file_contains ".agents/skills/task-registry/lanes/$lane.md" \
    "\`/wrap-up-session\` — checks the quality receipt, tests" \
    "routine spine: lanes/$lane.md names the quality receipt check"
done
assert_file_not_matches README.md 'wrap-up-session.*(code review|review agents|parallel review)' \
  "routine spine: README describes wrap-up without its retired review passes"
assert_file_contains README.md "/wrap-up-session ──► sync learnings → reconcile specs → quality receipt" \
  "routine spine: README's flow line names the quality receipt"

# --- verify-deployment merges, never rebases (specs/wrap-up-phases.md AC8) --
# Its fix loop pushes the same way wrap-up's closure loop does, so its
# non-fast-forward row follows closure-actions.md § Conflict repair.
VD=.agents/skills/verify-deployment/SKILL.md
assert_file_not_matches "$VD" 'pull --rebase|git rebase' \
  "verify-deployment: never resolves a non-fast-forward push with a rebase"
vd_nonff="$(grep '^| Non-fast-forward' "$VD")"
for token in "git merge origin/<branch>" "Conflict repair" "never" "--force"; do
  assert_contains "$vd_nonff" "$token" "verify-deployment: the non-fast-forward row names '$token'"
done

# --- wrap-up phases: callers cite wrap-up by section name, and it resolves --
# specs/wrap-up-phases.md AC6 and Decision 1. A step number is a pointer that
# every insertion renumbers; a § name is one tests/test-citations.sh-style check
# can resolve. Files are flattened first, because a citation hard-wrapped
# across a line break ("`/wrap-up-session`\nStep 6") is still a citation.
cite_report="$("$TEST_PYTHON" - <<'PY'
import re, subprocess
from pathlib import Path

files = subprocess.run(
    ["git", "ls-files", "--", ".agents", ".claude/AGENTS.md", "README.md", "AGENTS.md"],
    capture_output=True, text=True, check=True).stdout.split()
# A `/wrap-up-session` § citation names a SKILL.md section. A section of a
# reference file is cited by its path, which tests/test-citations.sh resolves;
# one flat namespace would let a caller send the reader to the wrong file.
heading = re.compile(r"^#{2,3} (.+?)\s*$", re.M)
skill = Path(".agents/skills/wrap-up-session/SKILL.md").read_text(encoding="utf-8")
names = {re.sub(r"\s+", " ", h) for h in heading.findall(skill)}
step = re.compile(r"wrap-up\S* \(?(§ 5\.1|Step [0-9])")
cite = re.compile(r"`/wrap-up-session` § \*([^*]+?)\*")
count = 0
for f in files:
    if not f.endswith((".md", ".py", ".sh")) and "/git-hooks/" not in f:
        continue
    flat = re.sub(r"\s+", " ", Path(f).read_text(encoding="utf-8", errors="replace"))
    for m in step.finditer(flat):
        print(f"STEP {f}: ...{flat[max(0, m.start() - 30):m.end() + 10]}...")
    for m in cite.finditer(flat):
        count += 1
        if m.group(1) not in names:
            print(f"UNRESOLVED {f}: § *{m.group(1)}*")
print(f"COUNT {count}")
PY
)"
assert_eq "" "$(printf '%s\n' "$cite_report" | grep '^STEP' || true)" \
  "wrap-up phases: no caller cites wrap-up by step number"
assert_eq "" "$(printf '%s\n' "$cite_report" | grep '^UNRESOLVED' || true)" \
  "wrap-up phases: every \`/wrap-up-session\` § citation names a real section"
cite_count="$(printf '%s\n' "$cite_report" | sed -n 's/^COUNT //p')"
assert_true "wrap-up phases: the scan saw the section citations it exists to check (non-vacuous)" \
  -- test "${cite_count:-0}" -ge 8

# Codex installation and route inspection are discoverable without touching
# personal configuration. The doctor command is implemented in the next slice.
for command in 'bash scripts/install-codex.sh --preview' \
               'python3 scripts/agent-policy explain --harness codex' \
               'python3 scripts/agent-policy doctor --harness codex'; do
  assert_file_contains README.md "$command" \
    "Codex guide: README documents $command"
done

# specs/aposd-first-build.md D23: design mode is reverted from /build; /build runs the tdd loop only.
assert_file_absent .agents/skills/build/references/design-mode.md \
  "revert: design-mode.md is gone"
PHASE1_INTRO="$(section_body "$BUILD_SKILL" "## Phase 1 —" '^##')"
for token in "Route every slice before it starts" "one slice or many" "dot-directory" "stops the build"; do
  assert_contains "$PHASE1_INTRO" "$token" "build: Phase 1 opens with routing that names '$token'"
done
BUILD_TEXT="$(cat "$BUILD_SKILL")"
for token in "mode=design" "mode=tdd" "design-mode" "> Frozen:" "> Interface:" "exit 3 stops the build" "--base <sha> --index"; do
  assert_not_contains "$BUILD_TEXT" "$token" "revert: build SKILL.md carries no '$token'"
done
assert_file_not_matches "$BUILD_SKILL" 'Steps 1–4' "build: no stale Steps 1–4 reference"
assert_not_contains "$(cat .agents/skills/build/references/harness-dispatch.md)" "Design-mode" \
  "revert: harness-dispatch carries no design-mode section"
assert_not_contains "$(cat AGENTS.md)" "stub → Write → freeze → implement" \
  "revert: AGENTS.md Workflow step 4 names no design-mode loop"

# --- slice 12: test adequacy, now the gate's tests lens (AC14, #507) ---------
# The test-adequacy review is the one reviewer's tests lens.
TESTS_LENS="$(flatten .agents/skills/quality-gate/references/lens-tests.md)"
for token in "An AC with no test" "An edge case neither tested nor defined away" \
             "A test that reaches past the interface" "With no spec" "(lens: tests)"; do
  assert_contains "$TESTS_LENS" "$token" "quality-gate tests lens: mentions '$token'"
done
assert_not_contains "$TESTS_LENS" "Write job" "revert: the tests lens has no Write job"
assert_not_contains "$TESTS_LENS" "> Frozen:" "revert: the tests lens reads no freeze line"
# --- slice 13: gate fixes (AC15, AC16, D17) ----------------------------------
P1="$(flatten .agents/skills/quality-gate/references/lens-structure.md)"
P2="$(flatten .agents/skills/quality-gate/references/lens-deslop.md)"
assert_not_contains "$P1" 'options object' "gate fixes: the structure lens does not say 'options object'"
assert_contains "$P1" 'long parameter list signals a shallow interface' "gate fixes: the structure lens says a long parameter list signals a shallow interface"
for token in 'interface comment' 'a comment stating a decision or a hidden assumption' 'hidden assumption' 'contradicts the code'; do
  assert_contains "$P2" "$token" "gate fixes: the deslop lens mentions '$token'"
done
assert_contains "$P1" 'fix the interface (hide what callers need not pass), not the call site' "gate fixes: the structure lens carries the D17 parameter rule (its one home since standards-single-home)"
assert_not_contains "$AGENTS_CORE" '≤3 parameters' "gate fixes: AGENTS.md drops the 3-parameter cap"
assert_contains "$(section_body AGENTS.md '## Quality Gate')" 'its design lens' "gate fixes: AGENTS.md § Quality Gate names the /quality-gate design lens"
assert_contains "$(flatten .agents/references/finding-model.md)" 'moves a module boundary is never `gated_auto`' "gate fixes: finding-model § Gates says a boundary-moving fix is never gated_auto"
# --- section-body: one heading extractor (AC 12) -----------------------------
# lib.sh's section_body is the only way this file reads a heading's body. The five
# private functions that each re-implemented it are gone, and with them the awk
# that opened a section by matching the heading prefix. The stems are joined at
# runtime so this block is not itself a hit; lib.sh is the control for the awk sweep.
SELF="$REPO/tests/${0##*/}"
for stem in "build_""section" "wrap_""section" "wrap_""sub" "ca_""section" "qg_""section"; do
  assert_file_not_matches "$SELF" "\\b$stem\\b" \
    "section-body: $stem is gone — section_body is the one heading extractor"
done
assert_sweep_empty "section-body: no private awk heading extractor remains in this file" tests/lib.sh \
  -- grep -nE 'index\(\$0, h\) == 1' -- "$SELF"

# --- gate integrity (specs/gate-integrity.md AC1, AC4, AC7) -------------------
# Slice Close runs the content-hash check beside slice.py check and stops the
# slice on GATE_TAMPERED; /quality-gate runs it as Phase 0 and maps its lines to
# findings; a check that cannot run is recorded as not checked, never clean.
GI_CLOSE="$(section_body "$BUILD_SKILL" '### Slice Close')"
for token in 'gate-integrity.py --base <gate-base> --spec <spec> --slice <n>' \
             'never the session base SHA' 'passes `--slice` once' \
             'Exit 1 (`GATE_TAMPERED`) stops the slice' 'the header stays `[ ]`' \
             'unfinished: GATE_TAMPERED <paths>' 'gate integrity: not checked — <reason>' 'never as clean'; do
  assert_contains "$GI_CLOSE" "$token" "gate integrity: build Slice Close says '$token'"
done
GI_P0="$(section_body "$QG_SKILL" '## Phase 0 — Gate Integrity')"
for token in 'gate-integrity.py --base <merge-base>' \
             '`GATE_TAMPERED` is `[MUST-FIX | confidence: 100 | autofix_class: manual | owner: human]`' \
             '`EXPECTED_FAILURE_ADDED`' '`GATE_CHANGED`' 'confidence: 50' 'refuted' \
             'Exit 3' '`Not checked:`'; do
  assert_contains "$GI_P0" "$token" "gate integrity: quality-gate Phase 0 says '$token'"
done
# The gate base is a per-slice snapshot taken at dispatch (review of PR #447).
GI_PHASE1="$(section_body "$BUILD_SKILL" '## Phase 1 — Slice Execution (TDD Loop)')"
assert_contains "$GI_PHASE1" 'gate-integrity.py --snapshot' "gate integrity: build records a gate base before each dispatch"
assert_precedes "$(flatten "$BUILD_SKILL")" 'gate-integrity.py --snapshot' '### Step 1 — Implement the Slice' \
  "gate integrity: the gate base is recorded before the slice is implemented"
assert_precedes "$(flatten "$QG_SKILL")" '## Phase 0 — Gate Integrity' '## Phase 1 — Review' \
  "gate integrity: Phase 0 runs before Phase 1"
# The full procedure lives in the build reference the skill points to.
GI_REF=.agents/skills/build/references/gate-integrity.md
assert_contains "$GI_CLOSE" 'references/gate-integrity.md' "gate integrity: Slice Close points to the build reference"
for token in 'gate-integrity.py --snapshot' 'never an earlier slice' 'the union of its Surfaces' \
             'The finding lines it prints on any exit' '`/quality-gate` Phase 0 against' 'never as clean'; do
  assert_file_contains "$GI_REF" "$token" "gate integrity: the build reference contains '$token'"
done
assert_contains "$BELOW_END" "Protected paths: tests/run.sh tests/affected.sh tests/lib.sh" \
  "gate integrity: AGENTS.md declares this repository's runners below the end marker"

# --- crash recovery (#500, #501) ------------------------------------------------
# The gate base goes to disk under the slice heading, a resumed session compares
# it before redoing work, and unsafe effects are re-read before they re-run.
for token in '> Dispatched: attempt <k> · gate base <tree> · <UTC time>' \
             '· returned <UTC time>' '· worktree <path>' 'references/resume.md'; do
  assert_contains "$(flatten "$BUILD_SKILL")" "$token" "crash recovery: build Phase 1 says '$token'"
done
for token in '**Resuming a crashed slice.**' "':(exclude)tasks/'" 'resilience Rule 3' 'resilience Rule 6' \
             '/task-registry show <task-id>'; do
  assert_contains "$(flatten .agents/skills/build/references/resume.md)" "$token" "crash recovery: references/resume.md says '$token'"
done
for token in 'stop the rest of' 'before any cleanup' '> Blocked: moot'; do
  assert_contains "$flat_pd" "$token" "crash recovery: references/parallel-dispatch.md says '$token'"
done
assert_not_contains "$GI_PHASE1" 'Wait for all to return' "crash recovery: the parallel batch is no longer a barrier"
assert_precedes "$(flatten "$BUILD_SKILL")" '> Dispatched: attempt' '### Step 1 — Implement the Slice' \
  "crash recovery: the dispatch is recorded before the slice is implemented"
RESILIENCE=.agents/references/subagent-resilience.md
for token in '### Rule 6 — Never re-run an unsafe effect blind' '`task-registry upsert` / `claim`' \
             're-read the provider' 'stop them **before** any cleanup'; do
  assert_file_contains "$RESILIENCE" "$token" "crash recovery: the resilience reference says '$token'"
done
assert_file_contains .agents/skills/build/references/run-ledger.md '**Counting `attempts`.**' \
  "crash recovery: the ledger states how attempts are counted, once"


# --- ownership and reader-first reports (2026-12 prompt audit, Part 2 items 4 and 11) ---
# AGENTS.md § Changing Code keeps the two habits that make ownership reviewable;
# the builder finishes the brief and reports for a reader who did not watch;
# /build and /wrap-up-session write their reports the same way.
CHANGING="$(section_body AGENTS.md "## Changing Code" '^## ')"
for token in "You are the owner and long-term maintainer of this codebase" \
             "Unrelated work goes in its own commit" \
             "The summary lists every change beyond the request"; do
  assert_prose_contains AGENTS.md "$token" "ownership: AGENTS.md § Changing Code says '$token'"
done
assert_contains "$CHANGING" "how an existing feature behaves" \
  "ownership: the summary names behaviour changes"
for token in "## Your report" "without having seen your tool calls" \
             "stalled: <Tried lines> | owner <product|verifier|environment|external>" \
             "At your first stall" "The dispatcher writes them and owns the one reset."; do
  assert_prose_contains .agents/skills/build/references/delegated-slice.md "$token" "delegated slice: the brief says '$token'"
done
assert_file_not_matches .agents/skills/build/references/delegated-slice.md 'fails twice|failed twice' \
  "delegated slice: the brief counts no failed attempts"
assert_prose_contains .agents/skills/build/SKILL.md 'A dispatch that returns `stalled:` under `## Not finished` stopped at its first stall: write its `Tried` lines and own the one reset.' \
  "escalation: /build routes a dispatch's stalled return to the one reset it owns"

# --- stalled attempts (#588) -----------------------------------------------------
# /build judges a failing fix by its evidence, never by a count: an attempt that
# shows something new is progress, an attempt that shows nothing is a stall, one
# reset follows the first stall, and a stall after it is a Blocked line.
STALL="$(section_body .agents/skills/build/SKILL.md "## When the evidence stops changing" '^## ')"
for needle in "**An attempt** is one hypothesis, the change made to test it, and the smallest direct proof that exercises it" \
  "the hypothesis is disproved, the failure changes or moves later, or another criterion goes green" \
  "a criterion is met only when its own direct proof passes" \
  "its proof shows the same failure at the same place as the attempt before, or it restates a hypothesis a \`Tried\` line already ruled out" \
  "A verifier that returns GO from reading the source, while no new behaviour was shown, is a stall too" \
  "**On the first stall, change the strategy once**, and name what will be different." \
  "When the evidence points at the spec or the design rather than the fix" \
  "ask the user instead of resetting" \
  "> Blocked: <blocker> (owner <product|verifier|environment|external>) | tried: <the Tried lines, by hypothesis> | needs: <the next decision> — <who decides>" \
  "Running a suite or waiting for a reviewer, CI or a background job is a wait, not an attempt" \
  "\`product\`: the code under change fails its criterion. Fix the product." \
  "including a proof that passes and fails on the same tree" \
  "a verifier repair earns no acceptance" \
  "\`environment\`: a missing service, credential, runtime or an unsupported host. Report it as a blocker with the exact command and evidence." \
  "\`external\`: a provider, a third party or a promise someone outside the session owns. Report it as a blocker naming that owner."; do
  assert_contains "$STALL" "$needle" "stall: /build § When the evidence stops changing says '$needle'"
done
assert_not_contains "$STALL" "twice" "stall: the rule counts no failed attempts"
assert_file_not_matches .agents/skills/build/SKILL.md 'retry budget|attempt budget|fails twice' \
  "stall: /build states no retry count or attempt budget"
assert_prose_contains .agents/skills/build/SKILL.md 'it is a wait, not an attempt (§ *When the evidence stops changing*)' \
  "stall: a cached-suite refusal is a wait, not an attempt"
# The Tried record (#547's plan file is the one record a crash leaves), the
# resume read, the dispatched reset and review-is-not-proof.
for needle in "**A failed attempt leaves one line on disk**, under its slice heading in the plan file" \
  "> Tried: <hypothesis> | change <what changed> | proof <command> | showed <what the proof showed> | owner <product|verifier|environment|external>" \
  "the \`diagnose\` work type, given the \`Tried\` lines and the failing proof, returning a root cause and the next hypothesis without editing" \
  "A record of the reset is a \`Tried\` line whose hypothesis reads \`reset: <what changed>\`." \
  "**Review never stands in for proof**: a source review at the reset can redirect the work, but a required test or runtime proof is still required"; do
  assert_contains "$STALL" "$needle" "stall: /build § When the evidence stops changing says '$needle'"
done
assert_prose_contains .agents/skills/build/references/resume.md 'read the slice'"'"'s `> Tried:` lines, then start attempt `<k+1>` with a strategy none of them names' \
  "stall: a resumed slice reads its Tried lines before choosing a strategy"
assert_prose_contains .agents/skills/build/references/resume.md '`Dispatched` lines record dispatches, not attempts.' \
  "stall: Dispatched lines are not attempts"
DEBUG_STALL="$(section_body .agents/skills/debug/SKILL.md "### When the evidence stops changing" '^##' | tr -s '[:space:]' ' ')"
for needle in "\`/build\` § *When the evidence stops changing* applies here as written" \
  "Write each \`> Tried:\` line into the bug document's investigation narrative" \
  "Ask the user instead of resetting when the evidence points at the design"; do
  assert_contains "$DEBUG_STALL" "$needle" "stall: /debug § When the evidence stops changing says '$needle'"
done
assert_file_not_matches .agents/skills/debug/SKILL.md 'fails twice|failed twice|two-failure' \
  "stall: /debug counts no failed attempts"
assert_prose_contains .agents/skills/build/SKILL.md "Write it for a reader who did not watch the build" \
  "reports: /build Phase 6 is written for a reader who did not watch"
assert_prose_contains .agents/skills/wrap-up-session/SKILL.md "Write it for a reader who did not watch the session" \
  "reports: /wrap-up-session's report is written for a reader who did not watch"

# --- scaffolding removal (#567) --------------------------------------------------
# /yolo and /auto-push state their gates as plain rules: no all-caps law block,
# no excuse table, no red-flag list, and every gate still written down. No
# skill or reference states a tool-call budget number, the compression-layer
# rules are conditional with no 400-line Read rule, and the managed block names
# no coverage percentage.
for f in .agents/skills/yolo/SKILL.md .agents/skills/auto-push/SKILL.md; do
  for dead in "## The Iron Law" "Common Rationalizations" "## Red Flags"; do
    assert_file_not_matches "$f" "$dead" "scaffolding: $f drops '$dead'"
  done
  assert_file_matches "$f" '^## The Rules$' "scaffolding: $f states its gates under ## The Rules"
  for gate in 'Tests always run' 'A MUST-FIX, or a quality receipt that is not GO or approved HOLD' 'Never push to `main`, `master` or `develop`.'; do
    assert_prose_contains "$f" "$gate" "scaffolding: $f keeps the gate '$gate'"
  done
done
assert_prose_contains .agents/skills/yolo/SKILL.md 'approved HOLD, marks the iteration FAIL and blocks its push' \
  "scaffolding: /yolo's MUST-FIX/receipt gate still blocks the push"
assert_prose_contains .agents/skills/auto-push/SKILL.md 'approved HOLD, blocks the push' \
  "scaffolding: /auto-push's MUST-FIX/receipt gate still blocks the push"
for gate in 'every iteration gets its entry before the next one starts' 'Mark a backlog item `[x]` only when it was built.'; do
  assert_prose_contains .agents/skills/yolo/SKILL.md "$gate" "scaffolding: /yolo keeps the gate '$gate'"
done
assert_prose_contains .agents/skills/yolo/SKILL.md 'emit the `[AMBIGUITY]` line' \
  "scaffolding: /yolo routes a spec gap through the [AMBIGUITY] protocol"
for gate in 'The only question is the approval at the plan step' 'Nothing is pushed without that approval.' \
            'it is withdrawn: stop and ask for it again'; do
  assert_prose_contains .agents/skills/auto-push/SKILL.md "$gate" "scaffolding: /auto-push keeps the gate '$gate'"
done
# A count of calls is a budget unless it is one of the two prose uses below.
budget_hits="$(grep -rnE '[0-9]+(-| )(tool[- ])?calls?\b|[0-9]+-call\b' --include='*.md' \
  .agents/skills .agents/references .claude/skills 2>/dev/null \
  | grep -vE 'N\+1 calls|5 calls hide' || true)"
assert_eq "" "$budget_hits" "scaffolding: no skill or reference states a tool-call budget number"
RESILIENCE_FILE=.agents/references/subagent-resilience.md
assert_file_not_matches "$RESILIENCE_FILE" '400 lines' "scaffolding: the 400-line Read rule is gone"
assert_prose_contains "$RESILIENCE_FILE" "only when a compression layer is present" \
  "scaffolding: the compression-layer rules are conditional"
assert_file_not_matches AGENTS.md '[0-9]+% (test )?coverage' "scaffolding: the managed block names no coverage percentage"

for f in .agents/skills/yolo/SKILL.md .agents/skills/auto-push/SKILL.md; do
  assert_file_not_matches "$f" "architectural circuit breaker" "escalation: $f no longer names /build's retired circuit breaker"
  assert_prose_contains "$f" 'If `/build` stalls after its one reset, or the evidence points at the spec or design (`/build` § *When the evidence stops changing*)' \
    "escalation: $f turns /build's stall into a defined unattended outcome"
  assert_prose_contains "$f" 'the iteration is a FAIL with the `> Blocked:` line, nothing is pushed for it' \
    "escalation: $f fails the iteration with the blocker line and pushes nothing for it"
done

# --- stalled attempts (#588): callers follow the rename ---------------------------
# The fail-twice rule is gone from every live surface (history in docs/audits/,
# tasks/ and other specs is out of scope). verify-evidence's "Auth fails twice"
# is a sign-in rule, not a failing fix, so it is the one line let through.
stall_hits="$(grep -rnE 'fails twice|failed twice|fix failed twice:|[0-9]+ fix attempts' .agents mods PI_SETUP.md README.md 2>/dev/null \
  | grep -vF '**Auth fails twice**' || true)"
assert_eq "" "$stall_hits" "stall: no live surface says 'fails twice' or 'fix failed twice:'"
for f in .agents/references/model-routing.md .agents/skills/build/references/harness-dispatch.md \
         .agents/skills/refresh/SKILL.md .agents/skills/yolo/SKILL.md .agents/skills/auto-push/SKILL.md \
         .agents/references/subagent-resilience.md .agents/skills/wrap-up-session/SKILL.md PI_SETUP.md README.md; do
  assert_prose_contains "$f" "When the evidence stops changing" "stall: $f cites /build § When the evidence stops changing"
done
assert_prose_contains .agents/skills/auto-push/SKILL.md 'Build stalled after its one reset, or on the design → stop after Phase B, report the `> Blocked:` line' \
  "stall: /auto-push's stop-and-report list names the stalled build"
assert_prose_contains mods/session-viz/hooks/dispatch.tsx "const ESCALATION_MARKER = 'stalled:'" \
  "stall: the session-viz mod recognises stalled: as the escalation marker"
assert_prose_contains specs/session-viz-mod.md 'whose prompt starts with `stalled:`' \
  "stall: the session-viz spec names stalled: as the escalation marker"

assert_prose_contains .agents/skills/debug/SKILL.md 'Delegate to a Builder-tier agent with the `diagnose` work type' \
  "debug: a delegated Phase 1 investigates without fixing"
assert_prose_contains .agents/skills/build/references/delegated-slice.md "edit no source file, and report the root cause" "delegated slice: the diagnose work type does not fix"

assert_prose_contains .agents/skills/debug/SKILL.md "never as a fixed bug" \
  "debug: Phase 3 does not claim a fixed bug before the full suite"
assert_prose_contains .agents/skills/debug/SKILL.md "the full suite as not run here" \
  "debug: the report does not fill a full-suite line Phase 3 never ran"
assert_prose_contains PI_SETUP.md "falls through to \`defaultModel\`, the Scout tier" \
  "pi: the overrides note says why every tier builtin needs its own override"
assert_prose_contains .agents/skills/debug/SKILL.md "verified — YYYY-MM-DD (full suite pending)" \
  "debug: Phase 4 records a bug as verified, not fixed, before the full suite"

WRAP_COMMIT="$(section_body .agents/skills/wrap-up-session/SKILL.md "### Commit and push" '^###? ')"
assert_contains "$WRAP_COMMIT" 'In solo mode mark `fixed — [YYYY-MM-DD]` only a `verified` bug document this branch changed, committed or not (`git diff --name-only $(git merge-base <base-branch> HEAD) -- tasks/solutions/` plus the new files `git ls-files --others --exclude-standard tasks/solutions/` lists)' \
  "debug status: /wrap-up-session marks fixed only a bug document this branch changed, including the uncommitted one /debug just wrote"
assert_contains "$WRAP_COMMIT" 'whose `**Regression test**:` the green full suite just ran' \
  "debug status: /wrap-up-session marks a verified bug fixed only after its regression test ran green in the full suite"
assert_contains "$WRAP_COMMIT" 'any other `verified` document, inherited from another branch, stays `verified` and is named on the report'"'"'s `Bugs:` line' \
  "debug status: an inherited verified document stays verified and is reported"
assert_file_contains .agents/skills/wrap-up-session/SKILL.md '- Bugs: [N opened, N closed, N still verified — <paths> / no changes]' \
  "debug status: the report names bugs still verified"
assert_contains "$WRAP_COMMIT" 'A batch worker ran only affected tests, so it leaves the document `verified`' \
  "debug status: a batch worker never marks a bug fixed on affected tests alone"
BATCH_WORKER="$(section_body .agents/skills/wrap-up-session/references/batch-close.md "## Worker wrap-up" '^## ')"
assert_contains "$BATCH_WORKER" 'the coordinator marks it `fixed` once the batch merges' \
  "debug status: batch-close tells the worker to leave a verified bug verified"
BATCH_MARK="$(section_body .agents/skills/wrap-up-session/references/batch-close.md "### Marking the batch's bugs fixed" '^##' | tr -s '[:space:]' ' ')"
assert_contains "$BATCH_MARK" 'Once every PR in the batch has merged into the target branch' \
  "debug status: the coordinator marks the batch's verified bugs fixed only after the batch merges"
assert_contains "$BATCH_MARK" 'never edits the integration branch, which stays the tree it tested' \
  "debug status: the marking never edits the tested integration branch"
assert_contains "$BATCH_MARK" 'git diff --name-only <base> <tested commit> -- tasks/solutions/' \
  "debug status: the coordinator names the bug documents from the batch diff"
assert_contains "$BATCH_MARK" 'Leave any other `verified` document alone' \
  "debug status: a verified document the batch did not test stays verified"
assert_contains "$BATCH_MARK" 'read it as it is on the fetched target commit. Require the same status and `**Regression test**:` name as on the tested commit.' \
  "batch close: the merged target must still carry the batch bug's status and regression"
assert_contains "$BATCH_MARK" 'Run that test on the fetched target even when the trees match.' \
  "batch close: equal trees still require a targeted test run"
assert_contains "$BATCH_MARK" 'the named test exists on the fetched target and the runner shows that specific test ran and passed there. Leave any other as it is and name it in the report' \
  "batch close: a dropped test, a red test or a changed status keeps the document as it is"
assert_contains "$BATCH_MARK" 'git rev-parse origin/<target>^{tree}` differs from `git rev-parse <tested commit>^{tree}' \
  "debug status: the coordinator checks the merged tree against the tested tree"
assert_contains "$BATCH_MARK" 'run the project'"'"'s `Full suite:` command through `cached-suite.sh` on the fetched target, and mark nothing until it is green' \
  "debug status: a merged tree that differs from the tested one reruns the full suite first"
assert_contains "$BATCH_MARK" 'On a new branch off the same fetched target commit, change each document step 2 cleared to `fixed — [YYYY-MM-DD]` and nothing else, then run `/wrap-up-session`' \
  "debug status: the coordinator marks the bugs on a new branch of its own through wrap-up"
assert_contains "$BATCH_MARK" '§ *Record-only closure*, whose target merge-base check runs before the push and the pull request' \
  "debug status: the marking takes the record-only closure and its target-base check"
assert_prose_contains .agents/skills/debug/SKILL.md '`/wrap-up-session` § *Commit and push* makes it `fixed` after its full suite' \
  "debug status: /debug points at the section that marks the bug fixed"
assert_prose_contains .agents/skills/debug/SKILL.md 'a batch'"'"'s coordinator does it once the batch merges' \
  "debug status: /debug names the batch coordinator's later marking"
assert_prose_contains .agents/skills/debug/SKILL.md '`<this skill>/../wrap-up-session/references/batch-close.md` § *Marking the batch'"'"'s bugs fixed*' \
  "debug status: /debug's pointer to the coordinator step is an install path"
assert_file_contains .agents/skills/debug/templates/bug-report-template.md 'or for a batch by its coordinator once the batch merges' \
  "debug status: the template's Field Notes name the batch coordinator"
assert_prose_contains .agents/skills/wrap-up-session/SKILL.md 'a `verified` bug becomes `fixed` in § *Commit and push*, never earlier, and never in a batch worker' \
  "debug status: Bookkeeping leaves a verified bug verified"
assert_file_contains .agents/skills/debug/templates/bug-report-template.md '**Status**: open | verified — YYYY-MM-DD (full suite pending) | fixed — YYYY-MM-DD' \
  "debug status: the bug template's status line names verified"
assert_file_contains .agents/skills/debug/templates/bug-report-template.md '`verified — 2026-03-19 (full suite pending)` |' \
  "debug status: the template's Field Notes example is verified, not fixed"

# A lean /debug (specs/debug-owns-bug-fixes.md AC8, AC9): outcomes and reasons
# instead of fixed templates, every behaviour kept, at most 1,500 words.
# The spec's measure is GNU `wc -w` in the C locale (a token is a word when it
# holds a printable ASCII character), counted in Python because uutils `wc` on
# CI runners counts every token (test-lean-build-skill.sh § AC5).
debug_words="$("$TEST_PYTHON" -c 'import re, sys
print(sum(1 for w in open(sys.argv[1], encoding="utf-8").read().split() if re.search("[!-~]", w)))' .agents/skills/debug/SKILL.md)"
assert_true "lean debug: SKILL.md is at most 1,500 words ($debug_words)" -- test "$debug_words" -le 1500
for dead in '^## The Iron Law' '^## Key Principles' '^## Error Handling' '^## When the user says the approach is off' 'Top-3'; do
  assert_file_not_matches .agents/skills/debug/SKILL.md "$dead" "lean debug: no '$dead'"
done
DEBUG_PRELUDE="$(section_body .agents/skills/debug/SKILL.md "## Phase 0.5" '^## ' | tr -s '[:space:]' ' ')"
assert_contains "$DEBUG_PRELUDE" 'state the reproduction, the cause you picked with its `file:line` and evidence level, and at least one alternative with the check that ruled it out' \
  "lean debug: the prelude requires the reproduction, the pick and one ruled-out alternative"
assert_contains "$DEBUG_PRELUDE" 're-run the prelude with the new information' \
  "lean debug: a redirect re-runs the prelude"
assert_contains "$(section_body .agents/skills/debug/SKILL.md "## Phase 4 — Record & Learn" '^## ' | tr -s '[:space:]' ' ')" \
  'Several root causes are fixed one at a time, each with its own bug document' \
  "lean debug: Phase 4 fixes several root causes one at a time"
DEBUG_P5="$(section_body .agents/skills/debug/SKILL.md "## Phase 5 — Report" '^## ' | tr -s '[:space:]' ' ')"
for item in 'the root cause, with its `file:line`' 'the fix and the files changed' \
  'the reproduction test and the affected tests, with their results' 'the full suite as not run here' \
  "the bug document's path" 'the lesson, captured or skipped' 'the next steps: `/quality-gate`, then `/wrap-up-session`'; do
  assert_contains "$DEBUG_P5" "$item" "lean debug: the report contains '$item'"
done
assert_not_contains "$DEBUG_P5" '═' "lean debug: the report is a list, not a boxed template"

# /debug keeps Prove-It on both paths (PR #529 review item 3): manual steps
# diagnose, a failing regression test precedes every edit, and the issue fix
# block's red step runs before the fix, not after it.
DEBUG_P1="$(section_body .agents/skills/debug/SKILL.md "## Phase 1 — Reproduce & Isolate" '^## ' | tr -s '[:space:]' ' ')"
assert_contains "$DEBUG_P1" "they never stand in for the failing regression test Phase 2 starts from" \
  "prove-it: manual reproduction steps are for diagnosis only"
assert_not_contains "$DEBUG_P1" "or exact steps when a test cannot hold it" \
  "prove-it: Phase 1 no longer offers steps in place of a failing test"
# A known fix from the learning store is a candidate, not an early edit: it
# waits for the same failing test (PR #529 delta review B).
DEBUG_PRE="$(section_body .agents/skills/debug/SKILL.md "## Pre-Flight — Load Context" '^## ' | tr -s '[:space:]' ' ')"
assert_contains "$DEBUG_PRE" "Its known fix is the first candidate unless the issue supplies a *Proposed fix*. Like any candidate, it waits for Phase 2's failing regression test." \
  "prove-it: a known fix from the learning store waits for the red test"
assert_prose_contains .agents/skills/debug/SKILL.md "**candidate one** in the Phase 0.5 prelude, ahead of any different fix from the learning store. Investigate both and wait for Phase 2's failing regression test before applying either." \
  "prove-it: the issue proposal ranks first and both candidates wait for the red test"
assert_not_contains "$DEBUG_PRE" "apply the known fix first" \
  "prove-it: Pre-Flight no longer applies a known fix before the red test"
assert_prose_contains .agents/skills/debug/SKILL.md 'The status is `verified — YYYY-MM-DD (full suite pending)`, with the `**Regression test**:` line naming the test Phase 2 ran red and then green' \
  "prove-it: the verified status carries the named regression test"
DEBUG_P2="$(section_body .agents/skills/debug/SKILL.md "## Phase 2 — Fix" '^## ' | tr -s '[:space:]' ' ')"
for needle in "**A failing regression test comes before any edit to source** (\`/tdd\` § *Prove-It — for bugs*), on both paths." \
  "In the session, run the bug through \`/tdd\`" \
  "the failing test and its red output first, the fix after; its report shows both runs" \
  "When no automated test can exhibit the bug, stop before editing and ask the user how to prove it" \
  "write the fix block before the fix"; do
  assert_contains "$DEBUG_P2" "$needle" "prove-it: Phase 2 says '$needle'"
done
DEBUG_INTAKE="$(section_body .agents/skills/debug/SKILL.md "### Issue intake: the fix block comes first" '^### ' | tr -s '[:space:]' ' ')"
assert_contains "$DEBUG_INTAKE" "Prove-It: each row's test fails first, then the fix makes it pass" \
  "prove-it: each issue criterion's test is red before the fix"
_dbg_order="$(grep -nE '^(## Phase 2 — Fix|### Issue intake: the fix block comes first|### When the evidence stops changing|## Phase 3 — Verify)' .agents/skills/debug/SKILL.md | cut -d: -f2- | tr '\n' '|')"
assert_eq "## Phase 2 — Fix|### Issue intake: the fix block comes first|### When the evidence stops changing|## Phase 3 — Verify|" "$_dbg_order" \
  "prove-it: the issue fix block sits inside Phase 2, before the fix is verified"
DEBUG_P4="$(section_body .agents/skills/debug/SKILL.md "## Phase 4 — Record & Learn" '^## ')"
assert_not_contains "$DEBUG_P4" "fix block" "prove-it: the fix block no longer waits until after the fix"
assert_prose_contains .agents/skills/build/references/delegated-slice.md "Reproduce it with a regression test that fails on the reported symptom before you edit any source" \
  "prove-it: the delegated debug work type writes the failing test first"
assert_prose_contains .agents/skills/build/references/delegated-slice.md "A known fix in the brief still needs that failing test." \
  "prove-it: the delegated debug work type requires a red test for a known fix too"

# /build loads prerequisite handovers and rechecks the UI approval on the
# inline path too, not only in the delegation prompt (PR #529 review item 6).
BUILD_STEP1="$(section_body .agents/skills/build/SKILL.md "### Step 1 — Implement the Slice" '^\*\*Ambiguities go to disk' | tr -s '[:space:]' ' ')"
assert_contains "$BUILD_STEP1" "Before either path, read the whole \`> Handover:\` blockquote (every \`>\` line) of each slice this one is blocked by" \
  "inline path: /build reads the blockers' handovers before building in the session or dispatching"
assert_contains "$BUILD_STEP1" "recheck the design approval receipt and the concept digest" \
  "inline path: /build rechecks the UI approval before either path"
assert_contains "$BUILD_STEP1" "immediately before the first source edit or the dispatch; a mismatch stops the UI slice" \
  "inline path: the UI recheck runs right before the first inline edit"
assert_prose_contains .agents/skills/build/references/design-stack-gates.md "immediately before the first inline source edit, and again before any dispatch" \
  "inline path: the design-stack gate rechecks before inline edits as well as dispatch"

# --- the install layout and the one-time migration (plugin-resolved-payload AC9) ---
# A downstream project learns where the harness runs from, and how to stop
# vendoring it, from these two files; nothing else explains either.
for token in "## Where the Harness Runs From" "<jplugin root>/skills/<name>/" "<jplugin root>/git-hooks/pre-push" \
             '`~/.agents`, filled by `scripts/install-codex.sh`' "One-time migration for a project that vendored the harness" \
             "VENDORED HARNESS FILES" "removes them when you confirm"; do
  assert_file_contains README.md "$token" "README: describes the install layout — '$token'"
done
for token in "~/.pi/agent/agents/" "### The install layout and the one-time migration" \
             "On Pi the jplugin root is \`~/.agents\`" "lists the" ; do
  assert_file_contains PI_SETUP.md "$token" "PI_SETUP: describes the install layout — '$token'"
done


# --- tracker-owned-index AC8: readers name the task index, never the file -----
# Only the registry (which owns the file index), /sync and /tidy (which detect the
# old layout), the earlier one-shot migration and the two hooks name tasks/todo.md;
# everything else reads open work as the tracker doc's § Reading work says.
printf 'read tasks/todo.md for open work\n' > "$SWEEP_CTL/todo.md"
assert_sweep_empty "AC8: no skill or reference outside the allow-list names tasks/todo.md" "$SWEEP_CTL/todo.md" \
  -- grep -rlF \
    --exclude-dir=task-registry --exclude-dir=__pycache__ \
    --exclude=migrate_task_files.py \
    "tasks/todo.md" -- \
    $(find .agents/skills .claude/skills -mindepth 1 -maxdepth 1 -type d ! -name task-registry ! -name sync ! -name tidy | sort) \
    .agents/references
assert_file_contains .agents/skills/task-registry/templates/task-tracking.md "## Reading work" \
  "AC8: the tracker doc template says how to read open work"

finish
