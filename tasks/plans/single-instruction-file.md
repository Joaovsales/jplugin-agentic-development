## Plan: single-instruction-file
> Spec: specs/single-instruction-file.md
> Visual: specs/single-instruction-file.plan.html
> Approved 2026-09-22 by Joaovsales (reviewer decisions recorded in the spec; /build invoked on the spec)

### Slice 1/6
- [x] References move <!-- task-id: design.specs-single-instruction-file-md.references-move --> — Slice 1/6: the three protocol references under .agents/references/ with verbatim text, CLAUDE.md stubs, citations repoi… ([design.specs-single-instruction-file-md.references-move](tasks/details/design.specs-single-instruction-file-md.references-move.md))
  [x] TDD: test-review-context.sh, test-model-tiers.sh, test-agents.sh, test-doc-conventions.sh M1/M2 repointed to `.agents/references/*.md` -> `.agents/references/{finding-model,review-dispatch-contract,model-routing}.md` with verbatim text and the fixed heading set; the CLAUDE.md sections become three-line stubs
  [x] TDD: new tests/test-citations.sh resolves every backticked-path § *Heading* citation under .agents/, .claude/agents/ and AGENTS.md to a heading in that file -> the 11 citing files repointed in both agent trees
  [x] TDD: test-syncable-paths.sh passes with `.agents/references/` in every copy -> doc block, both diff commands, the drift check and the CI mirror gain the root
  [x] TDD: test-review-context.sh requires the reference and the refusal line at every dispatch site -> /quality-gate, /wrap-up-session, /software-design-expert-review, /sweep read finding-model.md § Emission format at dispatch time and refuse when it is missing

### Slice 2/6
- [x] Single AGENTS.md and its delivery <!-- task-id: design.specs-single-instruction-file-md.single-agents-md-and-its-delivery --> — Slice 2/6: the managed block in AGENTS.md, CLAUDE.md reduced to @AGENTS.md, .claude/project.md merged and deleted, sync… ([design.specs-single-instruction-file-md.single-agents-md-and-its-delivery](tasks/details/design.specs-single-instruction-file-md.single-agents-md-and-its-delivery.md))
  [x] TDD: tests/test-sync-managed-block.sh first half (append, replace current and legacy markers, unchanged on re-run, outside-block cmp, exit 2 on unmatched marker with nothing written, --dry-run writes nothing, CLAUDE.md written) -> `.agents/skills/sync/scripts/sync-managed-block.py` without --migrate
  [x] TDD: tests/test-instruction-budget.sh (block ≤ 200 lines, file ≤ 16 KiB, CLAUDE.md byte-equal to `@AGENTS.md`, heading set in order, no `@` line, ≤ 1 H1, no POINTER_RE match, `[AMBIGUITY]` format and `TODO(shortcut):` present) -> the managed block authored in AGENTS.md; Pi AGENTS.md and .claude/project.md project sections merged below the end marker; CLAUDE.md → `@AGENTS.md`; .claude/project.md deleted; project-template seeds
  [x] TDD: every CLAUDE.md / .claude/project.md assertion in the existing tests repointed (doc-conventions, routine-skills AC7, task-registry pointer fixtures gain the legacy notice, session-start Deployment Targets fixture, codex-install) -> readers repointed with the one-line legacy notice: POINTER_FILES, session-start.sh, /setup-deployment (writes AGENTS.md), /verify-deployment, /verify-evidence, /wrap-up-session, .claude/deployments/*.md, /build Ambiguity citation, agents
  [x] TDD: test-syncable-paths.sh passes with the rows `AGENTS.md (managed block)` and `CLAUDE.md (pointer)`; a fixture project synced from this branch ends with a block and the pointer in one run -> /sync Step 5 calls the script instead of checking out CLAUDE.md; sync-template.yml mirrors through it; render_global reads the block from AGENTS.md
  [x] TDD: test-install-sh.sh asserts `~/.claude/CLAUDE.md` is not created -> install.sh step 1 removed
  [ ] /eval triggerability gate on /plan, /build, /quality-gate — manual, before the slice-2 merge; report path goes in the PR body — DEFERRED (manual gate; run before the slice-2 PR merges, not inside /build)

### Slice 3/6
- [x] Plugin hooks, slim banner, hook retirement <!-- task-id: design.specs-single-instruction-file-md.plugin-hooks-slim-banner-hook-retirement --> — Slice 3/6: hooks/hooks.json registers the three events against .agents/hooks/*.sh, .claude/hooks/ retired, .claude/sett… ([design.specs-single-instruction-file-md.plugin-hooks-slim-banner-hook-retirement](tasks/details/design.specs-single-instruction-file-md.plugin-hooks-slim-banner-hook-retirement.md))
  [x] TDD: tests/test-hooks-json.sh (valid JSON, exactly three events, each command starts `bash "${CLAUDE_PLUGIN_ROOT}/.agents/hooks/`, each runs through `bash -c` with a spaced, backslashed root) -> `hooks/hooks.json`; scripts moved to `.agents/hooks/`; plugin `version` bump
  [x] TDD: test-settings-json.sh asserts no SessionStart/PreCompact/Stop; `.claude/hooks/` has no `*.sh` and its row begins RETIRED -> `.claude/settings.json`; syncable-paths block; install-codex.sh copies from `.agents/hooks/`; test-pre-compact.sh and test-session-start.sh run the new path
  [x] TDD: a /sync fixture settings.json carrying `bash .claude/hooks/session-stop.sh` and `pre-compact.sh` ends with neither entry and its other keys byte-identical -> /sync Step 5 settings merge drops matching entries
  [x] TDD: test-session-start.sh: clean fixture prints no ⚠ and no SKILLS AVAILABLE; stale graph prints the stale line; adopting fixture without a block prints the missing-block line, non-adopting prints nothing -> banner without skills list and footer, adoption-gated missing-block line, graphify lines
  [x] TDD: a dispatching skill with the project reference removed resolves it from `${CLAUDE_PLUGIN_ROOT}` before refusing -> D19 fallback chain in the dispatching skills; /tidy gains the `graph` check row

### Slice 4/6
- [x] Sync project migration and drift <!-- task-id: design.specs-single-instruction-file-md.sync-project-migration-and-drift --> — Slice 4/6: sync-managed-block.py --migrate moves everything but the five generic sections below the end marker and dele… ([design.specs-single-instruction-file-md.sync-project-migration-and-drift](tasks/details/design.specs-single-instruction-file-md.sync-project-migration-and-drift.md))
  [x] TDD: test-sync-managed-block.sh second half (--migrate moves pointer, targets table, `## Tech Stack` in order and deletes project.md; the five generic sections stay; exit 2 on a doubled targets table with project.md intact; re-run reports nothing to move) -> `sync-managed-block.py --migrate`
  [x] TDD: a template commit touching only text below the end marker produces no drift line -> /sync Step 6.6 runs --migrate inside the approved run; banner drift compares block hashes

### Slice 5/6
- [x] install.sh stops copying <!-- task-id: design.specs-single-instruction-file-md.install-sh-stops-copying --> — Slice 5/6: install.sh step 5 removed, one-confirmation removal of stale ~/.claude/CLAUDE.md, ~/.claude/hooks/session-st… ([design.specs-single-instruction-file-md.install-sh-stops-copying](tasks/details/design.specs-single-instruction-file-md.install-sh-stops-copying.md))
  [x] TDD: test-install-sh.sh: settings.json gains no session-start.sh; template-headed and pointer-only `~/.claude/CLAUDE.md` listed and removed on y, kept on N with Kept(n) and the double-banner note; a personal one never listed; SessionStart entry and script removed together -> install.sh step 5 removed, removal step with one confirmation
  [x] TDD: test-codex-install.sh: `$CODEX_HOME/AGENTS.md` not created; a pre-seeded block is stripped with personal text intact; render_global absent -> install-codex.sh stops rendering the global file; render-codex.py loses render_global; README Layer 1 rewritten; /tidy `installed` check updated

### Slice 6/6
- [x] README skills table generator <!-- task-id: design.specs-single-instruction-file-md.readme-skills-table-generator --> — Slice 6/6: scripts/render-skills-table.py renders the README skills table from SKILL.md frontmatter between markers; --… ([design.specs-single-instruction-file-md.readme-skills-table-generator](tasks/details/design.specs-single-instruction-file-md.readme-skills-table-generator.md))
  [x] TDD: tests/test-skills-table.sh (--check exits 0 on HEAD, 1 with a diff on a removed row, 2 naming the directory on a skill without description) -> `scripts/render-skills-table.py`, README markers, /tidy `inventory` names the generator with the `<template-clone>` prefix
