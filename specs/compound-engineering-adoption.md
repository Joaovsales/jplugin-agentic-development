---
implementation_paths:
  - AGENTS.md
  - README.md
  - PI_SETUP.md
  - config/agent-policy.toml
  - .agents/references/finding-model.md
  - .agents/references/model-routing.md
  - .agents/references/review-dispatch-contract.md
  - .agents/hooks/session-start.sh
  - .agents/hooks/pre-compact.sh
  - .agents/skills/quality-gate/SKILL.md
  - .agents/skills/quality-gate/references/reviewer.md
  - .agents/skills/quality-gate/scripts/receipt.py
  - .agents/skills/quality-gate/scripts/review_evidence.py
  - .agents/skills/software-design-expert-review/SKILL.md
  - .agents/skills/yolo/SKILL.md
  - .agents/skills/auto-push/SKILL.md
  - .agents/skills/learn/SKILL.md
  - .agents/skills/memory-maintain/SKILL.md
  - .agents/skills/debug/SKILL.md
  - .agents/skills/debug/templates/bug-report-template.md
  - .agents/skills/sync/SKILL.md
  - .agents/skills/writing-skills/SKILL.md
  - .agents/skills/receive-review/SKILL.md
  - scripts/migrate-learning-store.py
  - tasks/solutions/README.md
  - tasks/concepts.md
  - tasks/history.md
  - project-template/tasks/solutions/README.md
  - project-template/tasks/concepts.md
  - project-template/tasks/history.md
  - tests/lib.sh
  - tests/test-doc-conventions.sh
  - tests/test-skill-references.sh
  - tests/test-skill-paths.sh
  - tests/test-skill-frontmatter.sh
  - tests/test-model-tiers.sh
  - tests/test-solutions-schema.sh
  - tests/test-migrate-learning-store.sh
  - tests/test-session-start.sh
  - tests/test-pre-compact.sh
  - tests/test-install-sh.sh
---

# Spec: Compound Engineering Mechanism Adoption

> Superseded in part by #671: /learn's five-dimension overlap scoring was replaced by § *3. Update Before You Add*.

> Source analysis: `EveryInc/compound-engineering-plugin` @ `249f68c` (2026-08-04, MIT).
> Seven mechanisms adopted into this harness. Ideas and protocols only — no code,
> prose, or file is copied verbatim from the source repo.

## Behavior

Seven mechanisms from the compound-engineering plugin are part of this workflow.
They group into three tiers by cost and risk:

| Tier | Mechanisms | Why grouped |
|------|-----------|-------------|
| **Tier 1 — Foundations** | M5 model-tier resolution, M6 skill prose admission rules, M7 mechanical skill guards | No behavioral risk to running loops. M7's guards protect every later edit. |
| **Tier 2 — Review epistemics** | M1 independence accounting, M2 four-axis findings | How reviews report and what they auto-apply. M2's promotion rule depends on M1. |
| **Tier 3 — Knowledge compounding** | M3 typed learning store + migration, M4 accreting concept glossary | Replaces the monolithic knowledge store and ships a migration tool for existing projects. |

### M1 — Independence accounting

Agreement is not evidence. Two reviewers naming the same finding, or two passes
of `/quality-gate`'s depth knob, merge into one finding at the anchor its evidence
earns; a finding never rises because another context saw it too. Verification —
reading the line a finding depends on — is the only promotion
(`.agents/references/finding-model.md` § *Resolving an anchor-75 finding*;
`AGENTS.md` § *Review Gate Taxonomy*).

What remains of independence is honesty about how a review ran. `/quality-gate`
dispatches one fresh-context reviewer (a second, for a high-risk diff, at most two
passes) and never a fork. Its receipt records `"dispatch": "dispatched"` or
`"inline"` with a reason. An inline review is one context grading its own work:
the receipt derives at least HOLD for it, `receipt.py check` prints
`receipt: inline review — <reason>`, and only the owner's `receipt.py approve`
makes it valid. `/software-design-expert-review` prints a `Review dispatch:` line
and promotes nothing on agreement between batches. `/wrap-up-session` dispatches
no reviewer: it reuses `/quality-gate`'s receipt. The single-reviewer contract is
`specs/single-fresh-reviewer.md`.

### M2 — Four-axis findings

Every finding carries four orthogonal fields, defined once in
`.agents/references/finding-model.md`:

| Field | Answers | Values |
|-------|---------|--------|
| `severity` | how urgent | `MUST-FIX` / `SHOULD-FIX` / `NITPICK` |
| `confidence` | how sure | discrete anchors `50` / `75` / `100`, each tied to a behavioral criterion |
| `autofix_class` | what shape the fix is | `gated_auto` / `manual` / `advisory` |
| `owner` | who acts | `agent` / `human` / `release` |

Gates:
- A finding at `confidence` 75 or 100 carries `evidence` — the verbatim motivating
  line with `file:line`. Missing evidence demotes it to 50. A finding with no
  `failure:` line is capped at 50 the same way.
- On disagreement between reviewers, synthesis takes the **more conservative**
  `autofix_class`. It never widens.
- A finding is auto-applied only when it is `gated_auto` **and** `confidence >= 75`.
  Everything else is reported with its `owner`.
- A fix that moves a module boundary is never `gated_auto`.
- A finding with no `confidence` (an old single-axis reviewer) is read as 50 /
  `manual`: reported, never auto-applied, never discarded.

`/quality-gate` reads the file before Phase 1 and cites its sections rather than
restating them. Every review brief — the `/quality-gate` reviewer
(`references/reviewer.md`), the adversarial review, the spec review — emits the
same format, and a dispatch carries the output format as item 7 of
`.agents/references/review-dispatch-contract.md`. In `/yolo` and `/auto-push` a
finding the gate did not auto-apply stays unresolved on the receipt, and a receipt
that is not GO or approved HOLD fails the iteration or stops the pipeline without
pushing — never a prompt.

### M3 — Typed learning store

The learning store is `tasks/solutions/<category>/<slug>.md`: one document per
learning, typed YAML frontmatter, grep-first retrieval. The schema, the
`problem_type` enum and the category map are `tasks/solutions/README.md`. Two
tracks are selected by `problem_type`:

- **bug track** — requires `symptoms`, `root_cause`, `resolution`
- **knowledge track** — requires `applies_when`

Both tracks require `title`, `date`, `problem_type`, `module`, `tags`. The date
lives in frontmatter, **never in the filename** — filenames are stable slugs so
cross-links do not rot. A document with an inferred or missing required field
carries `needs_review: true`.

The retired monolith (`tasks/memory.md`, `tasks/lessons.md`, `tasks/bugs.md`)
split by kind: decisions, patterns and lessons became knowledge-track documents,
bug-register rows became bug-track documents, session-history entries became
`tasks/history.md`, and project context became `tasks/project-context.md`.

Retrieval loads only what a task needs. The session-start banner reports the
store in one line (document and `needs_review` counts) and dumps no document
bodies; `AGENTS.md` § *Session Start Checklist* tells the agent to grep
frontmatter (`problem_type`, `module`, `tags`) and never bulk-load the store. The
banner tells a project still carrying the old files to run
`scripts/migrate-learning-store.py`, and warns when old files remain beside a
migrated store. The pre-compact checkpoint's restore steps point at the same grep.

`/learn` writes the documents (creating `tasks/solutions/` on first write) and
appends a narrative entry to `tasks/history.md`. Before writing, it scores overlap
against existing documents across the five dimensions of the candidate's track —
`/learn` § *4. Score Overlap Before Writing* lists the bug-track and
knowledge-track sets — and a document on the other track scores Moderate at most:

| Score | Dimensions matched | Action |
|-------|-------------------|--------|
| High | 4–5 | Update the existing document. Do not create a second one. |
| Moderate | 2–3 | Create the new document and cross-link both. |
| Low | 0–1 | Create the new document. |

Grounding rule: a claim about how code behaves is verified against the tree and
cited as `file:line`, or softened and attributed. Cite PR numbers, not bare
commit SHAs — rebase and squash merges rewrite SHAs.

`/debug` writes each investigated bug as a bug-track document
(`tasks/solutions/bugs/<slug>.md`, from `templates/bug-report-template.md`).
`/memory-maintain` — run by `/wrap-up-session` — resolves `needs_review`
documents, merges duplicates, and moves stale or contradicted documents to
`tasks/archive/solutions/`, never deleting them.

### M3-MIG — Standalone migration script

`scripts/migrate-learning-store.py` converts a project that still carries the old
store without an agent session. It is standalone, idempotent and dry-run by
default. This repository's own store was migrated with it; the originals are in
`tasks/archive/20260811T183743Z/`.

**Interface**

```
migrate-learning-store.py [--apply] [--force] [--repo <path>] [--report <path>]
```

| Flag | Effect |
|------|--------|
| *(none)* | Dry run. Prints the full plan — every document it would write, every file it would archive, every unmappable entry, every date fallback and conflict — and writes nothing. |
| `--apply` | Performs the migration. |
| `--force` | Proceed with `--apply` despite a dirty git tree (default: refuse, so `git checkout` is always an escape hatch). A dry run is allowed on a dirty tree. |
| `--repo` | Target repository root. Defaults to `git rev-parse --show-toplevel`, then the working directory. |
| `--report` | Write the report to a file as well as stdout. |

**Inputs** — all optional. A missing input is a normal state, not an error. When
none is present the store counts as migrated and the script exits 0.

**Source-schema tolerance.** `tasks/bugs.md` exists in the wild with at least two
column sets: an 8-column form (`ID | Date | Description | Root Cause | Fix |
Files | Status | Regression Test`) and the old template's 5-column form
(`ID | Date | Description | Status | Notes`). The script maps columns by header
name, does not assume a fixed arity, reads every table in the file, and carries an
unknown column into the document body rather than dropping it.

**Unmappable content** is migrated, not skipped. Any document with an inferred or
absent required field is stamped `needs_review: true` and listed in the report.
Free-form `lessons.md` prose and 5-column bug rows (no root cause, no fix) are the
expected sources of this flag. `/memory-maintain` later sweeps the flagged
documents.

**Safety model**

- Dry run is the default. Writing requires `--apply`.
- Originals are **moved** to `tasks/archive/<UTC-timestamp>/`, never deleted.
- `--apply` refuses a dirty git tree without `--force`.
- Idempotent: a second run on a migrated tree detects the completed migration and
  exits 0 having done nothing, saying so.
- An existing `tasks/project-context.md` or `tasks/history.md` is never
  overwritten: the script writes `tasks/project-context.migrated.md` or
  `tasks/history.migrated.md` and reports the conflict. When the diversion target
  exists too, it refuses rather than clobber it.
- A symlinked source is refused.
- Slugs are ASCII kebab-case derived from the title; a collision gets a numeric
  suffix rather than overwriting a sibling.
- Dates come from the source (bug row `Date`, session-history heading), else the
  source file's last-commit date, else today — and the fallback used is recorded.
- Exit non-zero on any failure, with the failing source named.

### M4 — Accreting concept glossary

`tasks/concepts.md` holds project-specific vocabulary: entities, named processes,
and status terms whose meaning is local to the project. It accretes as a **side
effect** of `/learn` (Step 7), never as a separate prompt, and `/memory-maintain`
prunes entries with a standard industry meaning. While the file carries a
`> Sweep: pending` marker, `/memory-maintain` Phase 0 runs a one-time bootstrap
sweep of the project's own material and then flips the marker. The seed's
`## Harness vocabulary` section carries tier, gate, register, drift, ceiling and
store; `AGENTS.md` § *Session Start Checklist* tells the agent to consult it and use
its vocabulary when naming things.

### M5 — Model-tier resolution

`.agents/references/model-routing.md` defines the tiers Ceiling, Planner, Builder,
Reviewer and Scout. **Ceiling** means *omit the model override and inherit the
session model*; it is not a model name. A pinned reviewer would cap the
highest-stakes review below the model the user chose, and omission is also the
cross-harness fallback — a working review on the parent model beats a failed
dispatch on an unrecognized model name.

- The `/quality-gate` reviewer, the APOSD design review and the security review run
  at Ceiling. The adversarial review and the `/quality-gate` tie-break run at
  `ceiling (planner floor)`: inherit, but never resolve below Planner.
- A dispatch is a general agent at a tier whose prompt names a brief; there are no
  agent persona files to carry a pin. On Claude Code, Ceiling dispatches
  `general-purpose` with no `model`, and every other tier passes its alias
  explicitly.
- Pi and Codex cannot express Ceiling by omission and spell it as a directive:
  `"model": "inherit"` in Pi's `subagents.agentOverrides`, `inherit_model = true`
  on Codex's `Ceiling` tier. Concrete provider model IDs live only in
  `PI_SETUP.md` § Sub-Agent Routing and `config/agent-policy.toml`.

### M6 — Skill prose admission rules

`/writing-skills` § *Prose Admission Rules* admits a line of skill prose only if it:

- states a **falsifiable constraint**, or
- counters a **known default tendency** of the model, or
- supplies domain knowledge that **materially changes a decision**.

It names the inadmissible categories: vague effort language ("be thorough") as a
standalone instruction; motivational rationale appended to a directive that
already stands on its own; an instruction repeated anywhere other than a
demonstrated drift point. § *Right-Sizing Mechanical Guards* carries the guard
rule (M7).

`/receive-review` § *Triage: Change / Verify / Consider* is the matching protocol
for applying feedback to a skill:

1. **Classify** each item `Change` / `Verify` / `Consider`. Do not edit for
   `Verify` or `Consider`.
2. **Locate the owning layer** — activation contract, outcome spine, runtime
   protocol, placement, deterministic enforcement, or shared rule.
3. **Fix at the smallest mechanism** in that layer. Prose only when it *is* the
   smallest mechanism.
4. **Reconcile** — reread the block and remove what the change made redundant or
   contradictory.

### M7 — Mechanical skill guards

Deterministic invariants about skill content live in the zero-dependency bash
harness (`tests/test-*.sh` sourcing `tests/lib.sh`). Non-deterministic prose
*behavior* stays out of tests — it is evidence gathered by running the skill.

| Guard | Test | Catches |
|-------|------|---------|
| Reference integrity | `tests/test-skill-references.sh` | A skill names a `references/`, `scripts/`, `templates/` or `assets/` path that resolves to no file (skill directory first, then repo root), or a `<this skill>/../` path whose tail does not resolve |
| Self-containment | `tests/test-skill-references.sh`, `tests/test-skill-paths.sh` | An executed command (a `bash`/`sh`/`shell`/`console` fence) names `.claude/skills/…`; skill text names an install-shipped file by a project-relative `.agents/…` path instead of `<this skill>` or `<jplugin root>` |
| Frontmatter validity | `tests/test-skill-frontmatter.sh` | A skill in `.agents/skills/` or `.claude/skills/` (the skills only this repository runs) with no frontmatter block, no `name`, a `name` not matching its directory, or a missing or over-1024-character `description` |
| Banned constructs | `tests/test-doc-conventions.sh` | A load-time `` !`cmd` `` shell pre-resolution in a skill body |
| Ceiling un-pinned | `tests/test-model-tiers.sh` | A Ceiling row in `model-routing.md` that gains a model alias, or a cheap tier that loses its alias |
| Store schema | `tests/test-solutions-schema.sh` | A store document with an unknown `problem_type`, a missing track-required field, or a date in its filename |

The skill-tree guards exclude `.claude/worktrees/`, which would otherwise
double-scan full copies of the skill tree. Each sweep in `test-doc-conventions.sh`
runs against a positive control, so a pattern that stopped matching cannot pass
empty.

Right-sizing rule for all guards: prefer tightening an existing assertion over
adding a new file; pin the **smallest falsifiable unit** (a token, enum, path, or
heading) that would have failed on the regressing change; never snapshot whole
skill bodies or pin incidental wording.

## Inputs

- The seven mechanisms above, as analyzed from the source repo.
- The old store's content shapes the migration consumes: `tasks/memory.md` with
  five heterogeneous sections (`## Architecture Decisions`, `## Patterns &
  Lessons`, `## Session History` with `- Pattern:` bullets leaked into entries,
  `## Project Context`, and any project-specific `##` section), free-form or
  heading-structured `tasks/lessons.md`, and `tasks/bugs.md` in the 8- or 5-column
  form.

## Outputs

- `tasks/solutions/<category>/<slug>.md` documents, `tasks/history.md` entries and
  `tasks/concepts.md` terms, written by `/learn`, `/debug` and the migration.
- Four-axis findings from every review gate, applied only through the apply gate.
- The migration's report (stdout, and the `--report` file) and
  `tasks/archive/<UTC-timestamp>/` holding the originals.
- The new-project seeds `project-template/tasks/{solutions/README.md,history.md,concepts.md}`,
  which `install.sh` copies with the rest of `project-template/`.

## Edge Cases

### Migration

- **A source file is absent.** Normal state. Skip it silently; do not create an
  empty document or fail.
- **`tasks/bugs.md` uses an unknown column set.** Map by header name, not position.
  Carry unrecognized columns into the document body. Never drop a column silently.
- **A bug row has no root cause or fix** (5-column schema). Migrate on the bug track
  with those fields empty and `needs_review: true`. Report it.
- **`tasks/lessons.md` is free-form prose with no entry delimiter.** Split on
  headings when present, else on blank-line-separated blocks; one document per
  block, `needs_review: true`. Template boilerplate yields no documents.
- **Patterns leaked into `## Session History`.** Extract each `- Pattern:` bullet as
  its own knowledge-track document *and* leave the narrative bullet in
  `tasks/history.md`, cross-linked. Duplication between a log and a learning is
  correct; the log is a record of what happened.
- **`tasks/project-context.md` or `tasks/history.md` already exists.** Do not
  overwrite. Write the `.migrated.md` sibling, report the conflict, exit 0.
- **The migration is run twice.** Detect the completed state, do nothing, exit 0,
  and say why. Never produce duplicate documents.
- **The git tree is dirty.** `--apply` refuses without `--force`, so
  `git checkout` remains an escape hatch.
- **Not a git repository.** `--repo` or the working directory is the root; the
  dirty-tree check is skipped with a note, not an error.
- **Two entries slug to the same filename.** Numeric suffix. Never overwrite.
- **An entry has no date anywhere.** Fall back to the source file's last-commit
  date, then today, and record which fallback was used in the document.
- **A downstream project has diverged `memory.md` sections.** Unrecognized `##`
  sections are copied verbatim into `tasks/archive/` and named in the report as
  unmigrated. The script does not guess at a destination.

### Review epistemics

- **A reviewer emits the old single-axis format.** Read a finding with no
  `confidence` as anchor 50 and `autofix_class: manual` — reported, never
  auto-applied. No reviewer output is discarded.
- **Confidence 100 with no `file:line` evidence.** Demote to 50; keep the finding.
- **A harness with no sub-agent dispatch.** `/quality-gate` reviews inline in the
  same output contract, records `"dispatch": "inline"` with the reason, and its
  receipt holds at HOLD until the owner approves it. The agent never approves it.

### Guards

- **A stale worktree under `.claude/worktrees/`.** It holds full copies of the skill
  tree; the skill-tree guards exclude it.
- **Reference-integrity false positive on a teaching example.** A skill quoting a
  broken path as an anti-pattern fences it in a non-executable fence. Anti-pattern
  examples in an executed fence are a finding, not an exemption.

### Store

- **Overlap scored High but the existing document is wrong.** Update the existing
  document rather than adding a contradicting sibling; note the correction in it.
- **`tasks/solutions/` does not exist.** `/learn` creates it on first write; the
  banner prints `No learning store yet`.
- **A learning has no verifiable code claim.** Write it on the knowledge track with
  claims attributed to the session rather than stated as fact.
- **`tasks/concepts.md` is absent.** `/learn` recreates the full template seed,
  including the pending-sweep marker and the six harness terms.
- **`tasks/concepts.md` grows into a catch-all.** `/memory-maintain` prunes any
  entry that is not project-specific vocabulary.
- **`/sync` reaches a project that has not migrated.** `/sync` lists any
  `tasks/{memory,lessons,bugs}.md` still present and tells the user to run
  `python3 <template-clone>/scripts/migrate-learning-store.py --repo .`; the
  session-start banner says the same on every session until they do.

## Acceptance Criteria

### Tier 1 — Foundations

- `tests/test-skill-references.sh` runs under `tests/run.sh`, excludes
  `.claude/worktrees/`, and fails on a dangling skill-asset path or an
  unresolvable `<this skill>/../` path.
- `tests/test-skill-references.sh` fails on an executed `.claude/skills/…` path,
  and `tests/test-skill-paths.sh` fails on a project-relative `.agents/…` path to
  an install-shipped file.
- `tests/test-skill-frontmatter.sh` asserts every skill in `.agents/skills/` and
  `.claude/skills/` has `name` + `description`, that `name` matches its directory,
  and that `description` is at most 1024 characters.
- `tests/test-doc-conventions.sh` fails on a load-time `` !`cmd` `` pre-resolution
  in any skill.
- Every skill passes every guard; a real violation is fixed, never allowlisted
  without a written reason.
- `.agents/references/model-routing.md` § *Ceiling* defines Ceiling as "omit the
  override, inherit the session model" and names it as the cross-harness fallback.
- The `/quality-gate` reviewer, the APOSD design review and the security review
  resolve to Ceiling, and the adversarial review to `ceiling (planner floor)`, in
  `model-routing.md` § *Agents*.
- `AGENTS.md` § *Agents* and `model-routing.md` § *Rules* tell Claude Code to pass
  `model` for Planner, Builder, Reviewer and Scout and **nothing** for Ceiling.
- `tests/test-model-tiers.sh` fails if the Ceiling row gains a model alias or a
  cheap tier loses its alias.
- `/writing-skills` carries the three-part prose admission test, the inadmissible
  categories, and the guard right-sizing rule.
- `/receive-review` carries Change/Verify/Consider plus the four-step owning-layer
  protocol.

### Tier 2 — Review epistemics

- `.agents/references/finding-model.md` makes verification the only promotion and
  has no agreement-based promotion; `AGENTS.md` § *Review Gate Taxonomy* says
  agreement between reviewers promotes nothing and a fork is never a reviewer.
- `/quality-gate`'s receipt records whether its review was dispatched or inline,
  an inline review derives at least HOLD, and only the owner's approval clears it.
- `/software-design-expert-review` prints a `Review dispatch:` line and promotes
  nothing on agreement between batches.
- `finding-model.md` and `/software-design-expert-review` define all four axes and
  every enum value, with the behavioral criterion for each confidence anchor.
- `finding-model.md` requires `file:line` evidence at anchor 75+ and demotes on
  its absence.
- A finding is auto-applied only when `gated_auto` at anchor 75+; `/quality-gate`
  § *Finding Model* cites `finding-model.md` for the rule instead of restating it.
- Synthesis takes the more conservative `autofix_class` on reviewer disagreement
  and never widens.
- A finding arriving with no `confidence` is treated as 50 / `manual`.
- `/yolo` and `/auto-push` leave a finding the gate did not auto-apply unresolved
  on the receipt and stop without pushing on a receipt that is not GO or approved
  HOLD, with no new prompt.

### Tier 3.1 — Store schema and migration script

- `tasks/solutions/README.md` defines the frontmatter schema, both tracks with
  their required fields, the `problem_type` enum, the category map, and
  `needs_review`, and cites `/learn` § *4. Score Overlap Before Writing* for overlap.
- `tests/test-solutions-schema.sh` fails on a document with an unknown
  `problem_type`, a missing track-required field, or a date in the filename, and
  validates every document in the real store.
- `scripts/migrate-learning-store.py` dry-runs by default, printing a plan that
  names every document it would write and writing nothing.
- The script converts all five `memory.md` section kinds to their destinations,
  including leaked `- Pattern:` bullets.
- The script maps `bugs.md` columns by header name and handles the 8-column and
  5-column schemas.
- The script stamps `needs_review: true` on every document with an inferred or
  missing required field, and lists each in the report.
- The script archives originals to `tasks/archive/<UTC-timestamp>/` and deletes
  nothing.
- `--apply` refuses a dirty git tree without `--force`.
- A second run detects the completed migration, changes nothing, and exits 0.
- The script never overwrites an existing `tasks/project-context.md` or
  `tasks/history.md`; it writes the `.migrated.md` sibling and reports the conflict.
- The script exits non-zero on failure, naming the failing source.
- `tests/test-migrate-learning-store.sh` covers absent inputs, both bug schemas,
  free-form and heading-structured lessons, slug collision, missing date, re-run
  idempotency, dirty-tree refusal, both diversion conflicts, unrecognized `##`
  sections, malformed inputs and symlinked sources, running the script through the
  interpreter `tests/lib.sh` probes (`python3`, `python`, `py`).

### Tier 3.2 — The harness on the new store

- This repository's store is migrated, and `tasks/archive/` holds the originals.
- No file under `.agents/`, `CLAUDE.md`, `AGENTS.md`, `README.md`, `install.sh` or
  `project-template/` names `tasks/memory.md`, `tasks/lessons.md` or
  `tasks/bugs.md` (`tests/test-doc-conventions.sh`); detection logic constructs the
  paths instead.
- `session-start.sh` reports store counts in one line, dumps no document bodies,
  and points an unmigrated or partially migrated project at the migration script
  (`tests/test-session-start.sh`).
- The pre-compact checkpoint points at `tasks/solutions/` and never at
  `tasks/memory.md` (`tests/test-pre-compact.sh`).
- `AGENTS.md` § *Session Start Checklist* and § *Key Directories* describe the
  store, `tasks/history.md` and `tasks/concepts.md`.
- `/learn` writes `tasks/solutions/<category>/<slug>.md` with the date in
  frontmatter, scores overlap on the candidate track's five dimensions, updates
  rather than duplicates at High, and carries the grounding rule.
- `/debug` and its bug-report template write bug-track documents.
- `/memory-maintain` sweeps the store for stale, contradicted, duplicate and
  `needs_review` documents.
- `/sync` detects an unmigrated store and tells the user to run the script.
- `project-template/` seeds `tasks/solutions/README.md`, `tasks/history.md` and
  `tasks/concepts.md` and carries no `lessons.md` or `bugs.md`
  (`tests/test-install-sh.sh`).

### Tier 3.3 — Concept glossary

- `tasks/concepts.md` exists and carries the harness vocabulary (tier, gate,
  register, drift, ceiling, store).
- `/learn` adds or refines a concept entry when a learning surfaces
  project-specific vocabulary, with no separate prompt.
- `/memory-maintain` prunes non-project-specific entries and runs the one-time
  bootstrap sweep while the `> Sweep: pending` marker stands.
- `AGENTS.md` § *Key Directories* lists `tasks/concepts.md`.
- `project-template/tasks/concepts.md` carries the glossary seed.

## Non-Goals

- **No rewriting of migrated content.** The script converts structure and stamps
  metadata. It does not improve prose, infer root causes from the codebase, or
  merge near-duplicates. `needs_review: true` plus `/memory-maintain` is how quality
  gets fixed, on a later deliberate pass.
- No cross-model peer review, model identity receipts, or detached job
  infrastructure. The one idea kept from that area is covered by M1: never claim
  independent corroboration from a model whose identity was only requested.
- No word-count or leanness target for existing skills. M6 governs new and revised
  prose; it is not a licence to sweep the corpus.

## Out of Scope — candidates for a follow-up spec

Two mechanisms from the same analysis are deliberately **not** in this spec:

- **Subagents write to disk, return a path.** A subagent asked to return long prose
  inline intermittently returns a summary instead, and the original is unrecoverable
  from the orchestrator side. Complements `AGENTS.md` § *Large-Artifact Handoff*,
  which covers only the inbound direction.
- **Settled-decision provenance.** Annotate decisions the user examined at the
  `/plan` gate so `/quality-gate` and the adversarial review augment rather than
  re-litigate them, with the rule that an unexamined assertion is a directive and
  gets exactly one challenge. Pairs with the `[AMBIGUITY]` protocol, which covers
  only the agent's own forced picks.

## Decisions

| # | Question | Decision | Source | Why |
|---|---|---|---|---|
| 1 | What language is the migration script? | Python 3, at `scripts/migrate-learning-store.py` | assumed | Python is an established dependency of the skills, and parsing three markdown formats in bash is worse engineering than the dependency costs. |
| 2 | Where do the guards live? | The existing bash harness — `tests/test-*.sh` sourcing `tests/lib.sh`, zero external dependencies | assumed | A Node/TS test layer buys nothing here. |
| 3 | Where do the store and glossary live? | `tasks/solutions/` and `tasks/concepts.md` | assumed | Matches the `tasks/` register convention in `AGENTS.md` § Key Directories rather than the source repo's root `CONCEPTS.md` and `docs/solutions/`. |
| 4 | Where do shared rules go? | The `AGENTS.md` managed block and `.agents/references/`, which ship to every project; skill mechanics go in the relevant `SKILL.md` | assumed | Text below the managed block's end marker is the project's own and never reaches downstream projects. |
| 5 | What confidence scale? | Anchors 50 / 75 / 100, with 75 as the actionable threshold | assumed | Matches the source repo's calibration rather than inventing a new scale. |
| 6 | Does migration delete the originals? | No. It archives them; a human decides whether to remove `tasks/archive/` | assumed | Nothing is lost and every run is reversible. |
| 7 | Is M3 additive or a full migration? | A full migration with a standalone script; `memory.md` is split by kind and retired | user | Session history and project context are not learnings and get their own files. |
| 8 | What happens to unmappable content? | It migrates with `needs_review: true` rather than being skipped | user | Nothing is lost, and nothing silently claims to be complete. |

## Implementation Paths

- `AGENTS.md` — Review Gate Taxonomy (agreement promotes nothing, no fork reviewers), Agents (Ceiling passes no model), Session Start Checklist and Key Directories for the store
- `README.md` — the store description and the migration pointer for old-format projects
- `.agents/references/finding-model.md` — the one home of the four axes, anchors, gates and verification-only promotion
- `.agents/references/review-dispatch-contract.md` — the seven items every reviewer dispatch carries, the output format among them
- `.agents/references/model-routing.md`, `PI_SETUP.md`, `config/agent-policy.toml` — tiers, Ceiling and floors, and each harness's spelling of them
- `.agents/skills/quality-gate/**` (`SKILL.md`, `references/reviewer.md`, `scripts/receipt.py`, `scripts/review_evidence.py`) — the fresh-context reviewer, the inline-review receipt rule and the apply gate
- `.agents/skills/software-design-expert-review/SKILL.md` — its `Review dispatch:` line and four-axis findings
- `.agents/skills/{yolo,auto-push}/SKILL.md` — handling unapplied findings and a non-GO receipt unattended
- `.agents/skills/{learn,memory-maintain,debug}/SKILL.md`, `.agents/skills/debug/templates/bug-report-template.md` — writing, scoring, sweeping and pruning the store and glossary
- `.agents/skills/sync/SKILL.md` — detecting an unmigrated store downstream
- `.agents/skills/{writing-skills,receive-review}/SKILL.md` — prose admission rules, guard right-sizing, and the review triage protocol
- `.agents/hooks/session-start.sh`, `.agents/hooks/pre-compact.sh` — the one-line store banner, migration pointers and checkpoint restore steps
- `scripts/migrate-learning-store.py` — the migration tool
- `tasks/solutions/README.md`, `tasks/concepts.md`, `tasks/history.md` — this repository's store schema, glossary and narrative log
- `project-template/tasks/{solutions/README.md,concepts.md,history.md}` — downstream seeds
- `tests/test-skill-references.sh`, `tests/test-skill-paths.sh`, `tests/test-skill-frontmatter.sh` — M7 reference, self-containment and frontmatter guards
- `tests/test-doc-conventions.sh` — retired-path sweep, banned constructs, M1/M2/M4 prose pins
- `tests/test-model-tiers.sh` — Ceiling stays un-pinned
- `tests/test-solutions-schema.sh` — store schema and overlap-dimension pins
- `tests/test-migrate-learning-store.sh`, `tests/lib.sh` — fixture-driven migration tests and the interpreter probe
- `tests/test-session-start.sh`, `tests/test-pre-compact.sh`, `tests/test-install-sh.sh` — the banner, checkpoint and template seeds
