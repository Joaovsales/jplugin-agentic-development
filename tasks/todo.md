## Plan: Session recap
> Spec: specs/session-recap.md
- [ ] Session recap <!-- task-id: plan.specs-session-recap-md -->

### Slice 1/4 — Session records
- [ ] Session records — the reader extension and session_recap.py writing the week's settled records with their counted fields and the summary line

### Slice 2/4 — Cost, routing, test wait
- [ ] Cost, routing, test wait — estimated cost, route source and lane, and suite runs with their wait time on each record

### Slice 3/4 — Redacted packets, gaps, bounds
- [ ] Redacted packets, gaps, bounds — redacted judge packets and traces, per-session gaps, and the session cap

### Slice 4/4 — Recap skill
- [ ] Recap skill — SKILL.md with the rubric, Notion layout, stop rules and workflow-record links, plus its README row

## Plan: single fresh-context reviewer for /quality-gate (#507)
> Spec: specs/single-fresh-reviewer.md

- [x] TDD: tests/test-quality-receipt.sh § review evidence — a dispatched review needs the branch nonce in its transcript, no builder canary, a dispatch id and existing files; a fork, three passes, a broken lens contract, an undecided dispute or a rejected finding left unresolved is refused; inline derives HOLD until approved -> `review_evidence.py`, `receipt.py nonce`, schema 2 (AC1–AC4, AC6)
- [x] `/quality-gate` Phases 1–5 become review → apply and dispute → tie-break → tests → receipt; five lens files; `code-reviewer` and `critic` output contracts; Independence Accounting and Dispatch Disclosure removed with every citation (AC1, AC5); doc tests repointed
- [x] Bump `.claude-plugin/plugin.json` (1.8.33); one PR to master referencing #507

## Plan: upstream configurable pre-push gate and dynamic route segments
> No spec — two small fixes upstreamed from a downstream project so `/sync` stops reverting them.

- [x] TDD: tests/test-pre-push-gate.sh § configurable-gates — `package.json` `config.prepush` runs exactly the declared scripts in order; a declared name with no script, or a malformed list, blocks naming the problem; without the config the hook still runs `typecheck` then `lint` when present and stays silent when absent; the unattended scan still runs first -> resolver in `.agents/git-hooks/pre-push`
- [x] TDD: tests/test-slice.sh § globs — a whole path segment naming a framework dynamic route (`[id]`, `[...slug]`, `[[...slug]]`) is accepted and matched literally; a bracket that is not a whole dynamic segment (`[ab].py`, `src/[a-b]/x`) is still refused -> `.agents/skills/task-registry/scripts/registry/globs.py`
- [x] Drop the template `.claude/settings.json` `env` block — Claude Code env overrides are a per-user choice in `~/.claude/settings.json`; tests/test-plugin-manifest.sh pins its absence
- [x] Bump `.claude-plugin/plugin.json` patch version (1.8.29); quality gate GO; one PR to master

## Plan: ui-design-stack
> Spec: specs/ui-design-stack.md

### Slice 1/9 — Shared setup
- [x] Shared setup <!-- task-id: plan.specs-ui-design-stack-md.shared-setup --> — Slice 1/9: One user-scope setup/update with verified revisions and rollback, distributed through the existing skill pat… ([#237](https://github.com/Joaovsales/jplugin-agentic-development/issues/237))
  [x] TDD: tests/test-design-stack-install.sh § setup — isolated user home exposes Taste, Impeccable, references and 3D through the adapter; a second offline UI run makes no network call and the project holds no upstream repository -> shared setup using official installers and one verified release (AC 1)
  [x] TDD: tests/test-design-stack-install.sh § update — staged update failure or timeout preserves the prior manifest and working commands; success records new revisions; same revision is a no-op -> explicit validated update with rollback (AC 2)
  [x] TDD: tests/test-design-stack-install.sh § distribution — install/sync carries only the adapter and brief template, never fetched upstream payload; the visual-plan/recap renderer diff is empty -> canonical skill and README entry (AC 12)
> Handover: landed 1d7c57a..0f4530f — shared user-scope setup/update, verified release manifest, rollback and offline reads; fixture test 43/43, affected tests and live upstream setup passed.
> Do not re-derive: manifest.catalog_path names the release's sources directory; source revisions are in manifest.sources; real installers wrote Taste and Impeccable skills under the release's .agents/skills. Catalog promotion validation belongs to slice 2.
> Surface: none (slice.py check --slice 1 --base 1d7c57a).

### Slice 2/9 — Complete catalog
- [x] Complete catalog <!-- task-id: plan.specs-ui-design-stack-md.complete-catalog --> — Slice 2/9: Discovery of every installed style, archetype and reference, plus selection and fit warnings. ([#238](https://github.com/Joaovsales/jplugin-agentic-development/issues/238)) (blocked-by: plan.specs-ui-design-stack-md.shared-setup)
  [x] TDD: tests/test-design-stack-catalog.sh § discovery — a fixture adding a Taste style/archetype and reference appears without changing an enumerated count; Impeccable commands and img2threejs appear as tools; spatial/custom remain selectable -> catalog scan over installed sources (AC 3)
  [x] TDD: tests/test-design-stack-catalog.sh § selection — one primary direction, optional references and a custom brief are accepted; unsuitable use shows a warning and an owner override succeeds -> catalog selection contract (AC 4)
> Handover: landed ffc4051..b682444 — dynamic offline catalog, owner selection validation, fit warnings, and candidate catalog validation; fixture 12/12 and affected 34/34 green.
> Do not re-derive: IDs are `taste:<skill>[:<archetype>]`, `reference:<name>`, `impeccable:<command>`, `three:img2threejs`, `spatial`, `custom`; `select_direction` validates without writing a brief. Live release yielded 15 directions, 13 archetypes, 74 references, 25 tools.
> Surface: undeclared `.claude-plugin/plugin.json` — required 1.3.1 to 1.4.0 bump for the plugin payload version guard; no untouched patterns.

### Slice 3/9 — Stable brief
- [x] Stable brief <!-- task-id: plan.specs-ui-design-stack-md.stable-brief --> — Slice 3/9: A versioned `DESIGN.md` contract whose authored rules survive tool updates. ([#239](https://github.com/Joaovsales/jplugin-agentic-development/issues/239)) (blocked-by: plan.specs-ui-design-stack-md.complete-catalog)
  [x] TDD: tests/test-design-stack-brief.sh § stability — an upstream update changes available guidance but not a project's approved palette, type, layout or motion; explicit owner refresh changes the same brief -> versioned brief template and reader/writer (AC 6)
> Handover: landed 0bcdf90..694c021 — v1 project brief template, parser, guarded creation and explicit owner refresh; focused and affected tests passed.
> Do not re-derive: `design_stack.py brief` requires an owner choice; spatial has usable defaults while other directions require authored rules; shared updates leave project bytes unchanged.
> Surface: none (`slice.py check --slice 3 --base 0bcdf90`).

### Slice 4/9 — Project onboarding
- [x] Project onboarding <!-- task-id: plan.specs-ui-design-stack-md.project-onboarding --> — Slice 4/9: New UI selection with spatial preselected, existing UI preservation, and non-UI bypass. ([#240](https://github.com/Joaovsales/jplugin-agentic-development/issues/240)) (blocked-by: plan.specs-ui-design-stack-md.stable-brief)
  [x] TDD: tests/test-design-stack-brief.sh and tests/test-design-stack-workflow.sh § onboarding — new UI project saves an owner-selected brief with spatial preselected; existing UI is not rewritten before choice; unattended missing choice stops UI planning; backend/CLI bypasses design setup -> `/prd` and design-skill onboarding (AC 5)
> Handover: landed 694c021..6909917 — UI onboarding chooses spatial for a new project, preserves existing UI until owner selection, and bypasses design setup for backend projects; focused and affected tests passed.
> Do not re-derive: `onboard_project` is the decision boundary; an existing UI with no brief returns `SelectionRequired` and needs authored visual rules; `/prd` carries the resulting brief into requirements.
> Surface: none (`slice.py check --slice 4 --base 694c021`).

### Slice 5/9 — Concept review
- [x] Concept review <!-- task-id: plan.specs-ui-design-stack-md.concept-review --> — Slice 5/9: UI plans carry the brief, concept digest and owner approval receipt contract before the build prompt. ([#241](https://github.com/Joaovsales/jplugin-agentic-development/issues/241)) (blocked-by: plan.specs-ui-design-stack-md.project-onboarding)
  [x] TDD: tests/test-design-stack-workflow.sh § concept — a major UI writes a concept and digest into its plan/build prompt; an owner-started prompt for that digest records one approval receipt, while unattended or stale-digest builds stop; localized UI changes follow the brief -> `/plan` and `/system-design-planning` integration (AC 7)
> Handover: landed 6909917..a792062 — both planners read `DESIGN.md`, save a reviewable concept for major UI work, and carry its SHA-256 into the spec and build prompt; affected tests passed.
> Do not re-derive: `/slice` copies the digest from a spec Decision into the prompt; `/build` must validate the current concept bytes and owner-started prompt before recording approval. Localized UI work needs no concept.
> Surface: none (`slice.py check --slice 5 --base 6909917`).

### Slice 6/9 — Frontend dispatch
- [x] Frontend dispatch <!-- task-id: plan.specs-ui-design-stack-md.frontend-dispatch --> — Slice 6/9: Builders and design validators receive the approved brief/concept and stop on missing selection. ([#242](https://github.com/Joaovsales/jplugin-agentic-development/issues/242)) (blocked-by: plan.specs-ui-design-stack-md.concept-review)
  [x] TDD: tests/test-design-stack-workflow.sh § dispatch — UI frontend implementer and validator receive the exact brief/concept paths; an existing unselected UI stops before edits while a non-UI build follows its prior route -> `/build` dispatch contract and agent personas (AC 8)
> Handover: landed a792062..f9c430d — build pre-flight validates the UI brief and digest-bound owner prompt, records approval, and passes exact design context to frontend agents; affected tests passed.
> Do not re-derive: missing existing-UI brief is `SelectionRequired`; missing or stale major concept approval is `ConceptReviewRequired`; personas now use supplied project commands rather than fixed Docker/port paths.
> Surface: none (`slice.py check --slice 6 --base a792062`).

### Slice 7/9 — Strict 3D
- [x] Strict 3D <!-- task-id: plan.specs-ui-design-stack-md.strict-3d --> — Slice 7/9: Opt-in img2threejs execution with production gates and explicit prototype labeling. ([#243](https://github.com/Joaovsales/jplugin-agentic-development/issues/243)) (blocked-by: plan.specs-ui-design-stack-md.frontend-dispatch)
  [x] TDD: tests/test-design-stack-3d.sh § trigger/gate — no 3D invocation without request or brief intent; a failed strict spec or later forge gate cannot be marked production-complete and records a prototype label -> design-stack 3D contract and build check (AC 9)
> Handover: landed f9c430d..ede7dfd — opt-in guard and strict production status, with installed img2threejs sculpt/forge contract; affected tests passed.
> Do not re-derive: `three.py` returns `prototype` and open gates unless both strict spec and forge stages pass; the verified upstream `sources/three/SKILL.md` owns the exact commands and additional domain gates.
> Surface: none (`slice.py check --slice 7 --base f9c430d`).

### Slice 8/9 — Browser QA
- [x] Browser QA <!-- task-id: plan.specs-ui-design-stack-md.browser-qa --> — Slice 8/9: A locally proven project visual check with Playwright CLI desktop/mobile captures, interactions and visual r… ([#244](https://github.com/Joaovsales/jplugin-agentic-development/issues/244)) (blocked-by: plan.specs-ui-design-stack-md.strict-3d)
  [x] TDD: tests/test-design-stack-evidence.sh § browser — a committed project-specific visual script or existing suite runs locally against each changed UI state with desktop/mobile captures and interaction/visual disposition; missing CLI/browser, console error or broken interaction prevents completion -> `/verify-evidence` Playwright CLI path after its branch merges (AC 10)
> Handover: landed ede7dfd..dd8dd5a — committed project visual script runner validates every changed state, desktop/mobile PNGs, interactions, console errors and visual disposition; affected tests passed.
> Do not re-derive: `visual_check.py` runs `tests/visual/<feature>.sh` with `JPLUGIN_UI_OUTPUT`; the script owns its states, real app launch and Playwright steps, then writes `manifest.json` for validation.
> Surface: none (`slice.py check --slice 8 --base ede7dfd`).

### Slice 9/9 — Evidence closure
- [x] Evidence closure <!-- task-id: plan.specs-ui-design-stack-md.evidence-closure --> — Slice 9/9: Append-only E2E records and a CI workflow that reruns the committed visual check and uploads its own capture… ([#245](https://github.com/Joaovsales/jplugin-agentic-development/issues/245)) (blocked-by: plan.specs-ui-design-stack-md.browser-qa)
  [x] TDD: tests/test-design-stack-evidence.sh § links/closure — retries append E2E rows; a GitHub PR fixture runs the committed visual check in CI, uploads its own captures as a resolvable 30-day Actions artifact and links that run to the task/PR; local-only projects link readable workspace files; missing publication blocks UI closure -> verifier and wrap-up gate (AC 11)
> Handover: landed dd8dd5a..c2426f5 — append-only UI E2E records, reusable PR workflow with CI-generated captures and 30-day artifact retention, authenticated artifact lookup and UI closure gate; affected tests passed.
> Do not re-derive: the workflow runs every committed `tests/visual/*.sh` on the PR head SHA; `ui_publication.py lookup` validates the successful run and artifact metadata; local retries remain in the log.
> Surface: none (`slice.py check --slice 9 --base dd8dd5a`).

## Plan: plan-slices-and-handover
> Spec: specs/plan-slices-and-handover.md
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/106
> Note: written by hand in the grammar `/slice` will own (slice 2); ids minted by `upsert --derive-id plan --spec specs/plan-slices-and-handover.md --fold-title` dry runs; nothing filed by the planning session, the build session files first (spec § Build Order, build prompt)

### Slice 1/7 — slice script and shared glob matcher
- [x] slice script and shared glob matcher <!-- task-id: plan.specs-plan-slices-and-handover-md.slice-script-and-shared-glob-matcher --> — Slice 1/7 of #106: `slice.py validate`, `ready`, `check`; `registry/globs.py` extracted from `spec-reconcile.py`; fixtu… ([#169](https://github.com/Joaovsales/jplugin-agentic-development/issues/169))
  [x] TDD: tests/test-slice.sh § validate — fixture with an intersecting pair and no blocker exits 1 naming both slices; a cycle exits 1 naming the cycle; a surface path outside `implementation_paths` exits 1 naming the path; the clean fixture exits 0 -> `slice.py validate --spec` parsing § Build Order and the frontmatter (AC 1)
  [x] TDD: tests/test-slice.sh § ready — fixture index with three slices where 2 is blocked by 1: `ready` lists 1 and 3 with surfaces and the intersecting pair `1 ↔ 3`; after 1 is `[x]` it lists 2 and 3; a block with no `### Slice` headings yields one implicit slice whose surface equals `implementation_paths` -> `slice.py ready --index --spec` over `TaskIndex` (AC 2)
  [x] TDD: tests/test-slice.sh § check — fixture repo where the diff touches one declared and one undeclared path: prints `undeclared:` and `untouched:`, exit 1; clean diff exits 0 and prints nothing -> `slice.py check --spec --slice --base` over `git diff --name-only` (AC 3)
  [x] TDD: tests/test-slice.sh § globs — `registry/globs.py` rejects absolute, `..`, backslash and unsupported-glob patterns naming spec and value; tests/test-living-spec-reconciliation.sh stays green with `spec-reconcile.py` importing `_pattern_to_regex` and `match_path` from it -> extract the matcher, repoint `spec-reconcile.py` through `sys.path` (AC 3)

> Handover: landed 27d5ab7 + ec2e62b — `.agents/skills/slice/scripts/slice.py` (`validate`, `ready`, `check`), `.agents/skills/task-registry/scripts/registry/globs.py` (matcher, frontmatter reader, `patterns_intersect`, `pattern_covered_by`), `spec-reconcile.py` repointed to it through `sys.path`, `tests/test-slice.sh` (36 assertions) over `tests/fixtures/slice/**`; `tests/test-living-spec-reconciliation.sh` still 178 green.
> Do not re-derive: two surface patterns intersect by the literalize-and-match heuristic in `globs.patterns_intersect`; headings and tables are read from prose only (`_without_fences`) because this very spec carries a fenced `## Build Order` example above the real section; `ready` prints `ready: <n> <name>` / `  surface: …` and `intersects: a ↔ b (no blocker; serialize in table order)`; `check` exits 1 on either `undeclared:` or `untouched:`, so a plan-only commit shows `tasks/todo.md` as undeclared by design; `sync-retire.py` still carries its own matcher copy (open task `glob-matcher-shared-module`). Plain `python` calls must NOT run under `MSYS_NO_PATHCONV=1` — it stops Git Bash converting POSIX path arguments and every script call breaks; reserve it for `claude -p /skill` prompts.
> Surface: undeclared none; untouched none (`check --slice 1 --base 9e9f104`).

### Slice 2/7 — slice skill
- [x] slice skill <!-- task-id: plan.specs-plan-slices-and-handover-md.slice-skill --> — Slice 2/7 of #106: `SKILL.md`, `references/plan-block.md`, `references/sizing.md`, `references/build-prompt.md`, the th… ([#170](https://github.com/Joaovsales/jplugin-agentic-development/issues/170))
  [x] TDD: tests/test-doc-conventions.sh § slice — `.agents/skills/slice/SKILL.md` has `name: slice`, `disable-model-invocation: false`, `harness: universal`, an `argument-hint`; the three references exist; `CLAUDE.md` and `README.md` skills tables and `.claude/hooks/session-start.sh` list `/slice`; `sizing.md` states `files > 8`, `systems > 2`, `ACs > 3` and contains no `floor`, `S (`, `M (` or `L (` label -> write the skill, the three references and the three rows (AC 4)
  [x] TDD: tests/test-doc-conventions.sh § slice propose — SKILL.md names `slice.py validate`, `✓ Build Order written:`, `✓ Plan written:`, `Spec and plan are ready to be built`, `--derive-id plan`, `--fold-title`, the leading-`/` rule, and the in-place replacement rule; the plan-block example in SKILL.md and `references/plan-block.md` compare equal after flattening; the build-prompt template in SKILL.md and `references/build-prompt.md` compare equal and its instruction lines name `--file --approve`, `Surface`, `§ Decisions`, `[AMBIGUITY]`, `> Handover:`, `/wrap-up-session`; SKILL.md has no `Invoke /build` line and no "meet your requirements" sentence -> document the propose phase against the two references (AC 5)
  [x] TDD: tests/test-doc-conventions.sh § slice file — SKILL.md names the no-plan-block refusal, `--parent`, `--approve` with the `/build` and `/yolo` rule, the idempotent re-run, `local-pending` and `✓ Filed:`; the upsert invocation contains no `--depends-on`; no `> Approved` anywhere in the skill -> document the `--file` phase (AC 6)
> Handover: landed d3e584e — `.agents/skills/slice/SKILL.md` (194 lines), `references/plan-block.md`, `references/sizing.md`, `references/build-prompt.md`, one `/slice` row each in `CLAUDE.md`, `README.md` and `.claude/hooks/session-start.sh`, `# --- slice:` pins appended to `tests/test-doc-conventions.sh` (468 assertions green, 104 in test-skill-references.sh).
> Do not re-derive: the build-prompt fenced block is byte-identical in `SKILL.md` and `references/build-prompt.md` and pinned equal; the plan-block example is pinned equal after `flatten`; `Invoke /build`, "meet your requirements" and `> Approved` are negative pins on the skill — a caller that quotes the prompt cites `references/build-prompt.md` rather than restating it. `sizing.md` is the one place the ceiling lives; `SKILL.md` § Integration already names `/plan` Step 3, `/system-design-planning` Step 3.5 and `/build`'s pre-flight as callers.
> Surface: undeclared none; untouched none.

### Slice 3/7 — upsert parent flag
- [x] upsert parent flag <!-- task-id: plan.specs-plan-slices-and-handover-md.upsert-parent-flag --> — Slice 3/7 of #106: `--parent` through `link_parent`, disclosure, docs ([#171](https://github.com/Joaovsales/jplugin-agentic-development/issues/171))
  [x] TDD: tests/test-task-registry.sh § parent — `--parent '#N'` on the local fixture records a native parent; on the github fixture writes `parent:` metadata and prints the disclosure line; the dry run calls no provider; `SKILL.md` documents the flag -> `--parent` on `upsert` wired to `link_parent` (AC 7) — superseded: `--parent` removed by specs/aposd-first-build.md slice 5 (#315, D14)
  [x] TDD: tests/test-task-registry.sh § seeded blocked-by — a first `upsert --apply` against an index row that carries `(blocked-by: id)` keeps the marker on the refreshed row, and a second run keeps it too -> carry the index row's `depends_on` into the merge when the incoming task has none (added in `/build` pre-flight: the probe on a local fixture dropped the marker, so filing before this fix would corrupt the plan block)

> Handover: landed c6f5708 — `--parent REF` on `upsert` (refused on any other command), `_preview_parent_line` (dry run, decided from capabilities, no provider call), `_link_parent_line` (apply: `escalation._authoritative_parent` imported lazily to dodge the import cycle, then `target.link_parent` on the provider the body landed on; unreachable tracker prints `parent link pending`), `_sync_index` carries the seeded row's `depends_on` when the task has none; `task-registry/SKILL.md` § upsert documents the flag; two new blocks in `tests/test-task-registry.sh`.
> unfinished: the § parent row — the GitHub-fixture pins are proven only by the PR's Linux CI run (#129); the local fixture and the seeded row pass here
> Do not re-derive: `upsert_task(registry, task, apply, parent_ref=None)` keeps its `(lines, code)` contract and escalation callers are untouched; the disclosure line is `LinkResult.detail` verbatim (`GitHub issues expose no parent link through gh; stored as `parent:` metadata`); the three GitHub-mock apply assertions fail on this Windows host only (real `gh.exe` shadows the mock, #129) and pass nowhere else yet — CI is the proof. The seeded row's status box is NOT carried: a `[x]` header re-filed as a new task reads `[ ]` again, so re-mark done slices after any filing.
> Surface: undeclared none; untouched none (`check --slice 3 --base 7cf4117`).

### Slice 4/7 — plan skill calls slice
- [x] plan skill calls slice <!-- task-id: plan.specs-plan-slices-and-handover-md.plan-skill-calls-slice --> — Slice 4/7 of #106: Step 1 carry-forward without `/grilling`, Step 1.5 escalation, § Decisions template, `Invoke /slice`… ([#172](https://github.com/Joaovsales/jplugin-agentic-development/issues/172)) (blocked-by: plan.specs-plan-slices-and-handover-md.slice-skill)
  [x] TDD: tests/test-doc-conventions.sh + tests/test-skill-invocation-chain.sh § plan — Step 1 keeps its six questions, has no `Invoke /grilling` line, names `/grill-me` and `/brainstorm` as optional precursors and states `DECISIONS CARRIED`; Step 1.5 has `Escalating to /system-design-planning`; the template lists Behavior, Inputs, Outputs, Edge Cases, Decisions, Acceptance Criteria, Implementation Paths in order with `user`, `assumed`, `open`; Step 3 has an `Invoke /slice` line; "Does this spec and plan meet your requirements" is absent; Step 6 names `Spec and plan are ready to be built`; no `Invoke /build`, no hand-written `## Plan:` template, no `upsert` invocation and no `> Approved` remains -> rewrite `/plan` Steps 3 to 6, delete Step 7 (AC 8)
  [x] TDD: tests/test-doc-conventions.sh § pipelines — `/yolo`'s override table has a Step 1 row naming `assumed` rows, a Step 6 row naming no prompt and `/build` in place, and a Phase B line naming `--file` without `--approve`; `/auto-push` Phase A contains "Does this spec and plan meet your requirements?" as an override on `/plan` Step 6 and Phase B names `--approve`; both name the fresh-session rule they are excepted from -> edit the rows in both pipelines (AC 9)
> Handover: landed 9d3e27f — `/plan` Steps 1, 1.5, 2, 3, 4, 6 rewritten and Step 7 deleted; `/yolo` override table rows for Steps 1, 3, 4, 6 and its Phase B; `/auto-push` Phase A owns the `y` sentence as an override on `/plan` Step 6, Phase B `--approve`s in place. Pins: `# --- plan:` and `# --- pipelines:` blocks in `tests/test-doc-conventions.sh` (502 assertions green); the chain test's `/plan -> /task-registry` block became `/plan -> /slice`; the registry-only loop lists `slice` instead of `plan` and asserts `/plan`'s transitive route. Follow-up b222285: `slice.py` reconfigures stdout and stderr to UTF-8 — the boundary suite ran without `PYTHONUTF8` and `ready` died printing `↔`.
> Do not re-derive: `/plan` names `/slice` only by pointing at `.agents/skills/slice/SKILL.md` and `references/build-prompt.md`, never by restating its grammar; the seven-section template order is pinned through `flatten`; `upsert`, `Invoke /build`, `> Approved` and the gate sentence are negative pins on `/plan`. `/system-design-planning` Step 1 should describe the same `DECISIONS CARRIED: <n> from <spec path | conversation>` line `/plan` Step 1 prints, and its § Decisions column vocabulary is `user` / `assumed` / `open`.
> Surface: undeclared none; untouched none (`slice.py check --slice 4 --base ab3242a` exit 0).

### Slice 5/7 — design planning and brainstorm call slice
- [x] design planning and brainstorm call slice <!-- task-id: plan.specs-plan-slices-and-handover-md.design-planning-and-brainstorm-call-slice --> — Slice 5/7 of #106: Step 1 reads § Decisions, Step 2.5 interviews through `/grilling`, template trimmed, Step 3.5 invoke… ([#173](https://github.com/Joaovsales/jplugin-agentic-development/issues/173)) (blocked-by: plan.specs-plan-slices-and-handover-md.plan-skill-calls-slice)
  [x] TDD: tests/test-doc-conventions.sh + tests/test-skill-invocation-chain.sh § design planning — Step 1 names § Decisions; Step 2.5 has an `Invoke /grilling` line with its seed questions, `DECISIONS CARRIED` and the empty-frontier rule, pinned in the invocation-chain test beside `/brainstorm`'s; the template has no `| # | Slice |` table and no `### Slice criteria`; Step 3.5 has an `Invoke /slice` line; Step 7 keeps the `[constraints|system-design|contracts|data-models|build-order]` format, names `Spec and plan are ready to be built` and no longer says the bare word is approval; no `File slices` heading, `upsert` invocation, `> Approved` or `TODO(shortcut)` remains; `### 9. Hand off` present; Iron Law and Red Flag name the planning session; the chain pin "files slices through task-registry" moves to `slice/SKILL.md`, the other three (reads issues, renders, hands off) still hold -> rewrite Steps 1, 3, 3.5, 7, 9, the Iron Law, the Red Flags and the description; delete Step 8; trim the template; move one chain pin (AC 10)
  [x] TDD: tests/test-grilling-adoption.sh stays green and tests/test-doc-conventions.sh § brainstorm pins `## Decisions` with a `Source` column in the Step 6 template -> extend Step 6's template by one section (AC 11)
> Handover: landed 75544fc — `/system-design-planning` description, Iron Law, Red Flag and rationalization row name the planning session; Step 1 reads § Decisions; new mandatory §2.5 `Invoke /grilling` with the seed frontier, `DECISIONS CARRIED` and the empty-frontier rule; Step 3 leaves build order to `/slice`; new Step 3.5 `Invoke /slice … --issue #N`; Step 7 is the review loop ending with the build prompt; Step 8 deleted; `### 9. Hand off` says the build session files first. Template lost the slice table and `### Slice criteria`, kept the `## Build order` heading for the nine-section order pin. `/brainstorm` Step 6 template gained § Decisions (`Source` = `user`). Follow-up 00e01a0: `templates/content-model.json` reflection and build-order example, `task-registry/SKILL.md` caller row, spec frontmatter gains `content-model.json`. Pins: `# --- design-planning:` and `# --- brainstorm:` blocks (531 assertions green); chain test pins `^Invoke \`/grilling` and `^Invoke \`/slice` on the design skill and moved "files slices through task-registry" to `slice/SKILL.md`.
> Do not re-derive: a `Shims` guard in `tests/test-doc-conventions.sh` bans the literal `Step 2.5` outside `tasks/` and `specs/`, so the design skill writes `§2.5` in prose and `### 2.5.` as the heading — `/build`'s text must not say `Step 2.5` either. The design skill's Step 9 already states that the build session files first through `/build`'s pre-flight `/slice … --file --approve` and that `/build` claims the `- [ ]` slice header through `/task-registry`; `/build` should describe the same pre-flight, not a different one. `/build`'s existing `slice header` paragraph says the header is written by `/system-design-planning`; it is now written by `/slice`.
> Surface: undeclared none; untouched none (`slice.py check --slice 5 --base 3234de1` exit 0); the follow-up touched `content-model.json` and `task-registry/SKILL.md` outside the slice's surface, reported as `[SURFACE]` by the agent and landed by the orchestrator.

### Slice 6/7 — build and wrap-up on slices
- [x] build and wrap-up on slices <!-- task-id: plan.specs-plan-slices-and-handover-md.build-and-wrap-up-on-slices --> — Slice 6/7 of #106: pre-flight filing through `/slice --file`, implicit slice, `ready`, delegation items, `check`, hando… ([#174](https://github.com/Joaovsales/jplugin-agentic-development/issues/174)) (blocked-by: plan.specs-plan-slices-and-handover-md.slice-script-and-shared-glob-matcher, plan.specs-plan-slices-and-handover-md.design-planning-and-brainstorm-call-slice)
  [x] TDD: tests/test-doc-conventions.sh + tests/test-skill-invocation-chain.sh § build — pre-flight has an `Invoke /slice` line with `--file --approve`, the missing-link condition and the `/yolo` exception, and names the implicit slice; the description no longer says "after `/plan` is confirmed"; Phase 1 names `slice.py ready` and no longer assesses independence from prose; the delegation list has items 5 to 7 with `[SURFACE] +`, `> Handover:` and the budget; slice close names `slice.py check`, `undeclared:`, `untouched:`; the handover rule names the two required facts and `unfinished:`; Phase 6 counts nested `[x]` rows and names the forbidden state; `slice header` still present -> rewrite Phase 1 and Phase 6 (AC 12)
  [x] TDD: tests/test-doc-conventions.sh § wrap-up — the PR body step names `## Handovers` before the linkage check and the commit-message fallback -> add the section rule to Step 7 (AC 13)
> Handover: landed db4055c — `/build` pre-flight step 3 + `### Pre-Flight: File the Slices` (Invoke `/slice … --file --approve`, `lacks a provider link`, `/yolo` omits `--approve`, implicit slice over `implementation_paths`); Parallel Dispatch Assessment reads `slice.py ready`; delegation items 5 to 7; new `### Slice Close` (`slice.py check`, `undeclared:` / `untouched:`, `> Handover:` with `<short-sha>..<short-sha>` and the do-not-re-derive fact, `unfinished:`, forbidden state, boundary checkpoint); Phase 6 proof 4 counts nested rows. `/wrap-up-session` `#### Handovers` before the linkage check with the commit-message fallback. Pins: `# --- build:` and `# --- wrap-up:` blocks (557 assertions green), `/build -> /slice` chain block.
> Do not re-derive: `CLAUDE.md` § Workflow step 3 should point at `/build`'s pre-flight filing and Slice Close by the names above, not restate them; the glossary terms slice, surface, ready set, handover and build prompt are defined by `slice/SKILL.md`, `slice/references/sizing.md` and `/build` § Slice Close — `tasks/concepts.md` entries cite those. The literal `Step 2.5` is banned outside `tasks/` and `specs/` by the Shims guard.
> Surface: undeclared none; untouched none (`slice.py check --slice 6 --base 4822f53` exit 0).

### Slice 7/7 — workflow text and live run
- [ ] workflow text and live run <!-- task-id: plan.specs-plan-slices-and-handover-md.workflow-text-and-live-run --> — Slice 7/7 of #106: `CLAUDE.md` § Workflow with the build prompt replacing the `y` gate, glossary terms through `/learn`… ([#175](https://github.com/Joaovsales/jplugin-agentic-development/issues/175)) (blocked-by: plan.specs-plan-slices-and-handover-md.slice-skill, plan.specs-plan-slices-and-handover-md.upsert-parent-flag, plan.specs-plan-slices-and-handover-md.build-and-wrap-up-on-slices)
  [ ] TDD: tests/test-doc-conventions.sh § workflow — `CLAUDE.md` steps 1 to 3 name `/grill-me` and `/brainstorm` as optional precursors, `/grilling` as mandatory in `/system-design-planning`, `DECISIONS CARRIED`, `/slice`, the build prompt, a fresh session and `> Handover:`; "Confirm with 'y' to begin" and the **approved** parenthetical are gone; `tasks/concepts.md` defines slice, surface, ready set, handover and build prompt; `bash tests/run.sh` green on CI -> rewrite § Workflow 1 to 3; `/learn` the five terms (AC 14) — pending: `bash tests/run.sh` green on the PR's Linux CI run (580 § workflow assertions pass here; Windows carries 159 pre-existing failures)
  [x] Verify: one live two-slice run across two sessions on a fixture feature: the `/plan` session ends with the build prompt and files nothing; the fresh session started with it files the slices in pre-flight, shows `DECISIONS CARRIED`, parallel dispatch of two disjoint slices, a handover read by a blocked slice and a surface report; recorded in tasks/e2e-log.md with the commit sha (AC 15) — observed 2026-09-22 (tasks/e2e-log.md): planning contract, filing before the build, ready set with disjoint surfaces, a `> Handover:` per slice, a surface report per slice; the two clauses below were not
  [ ] Verify: parallel dispatch of two disjoint slices and a handover read by a dispatched blocked slice — rerun under an isolated `CLAUDE_CONFIG_DIR` with two ready slices each large enough for `/build` to dispatch (tasks/backlog.md § From #106)
> Handover: landed f9fc232 — `CLAUDE.md` § Workflow steps 1 to 3 are `### 1. Specify` / `### 2. Slice (Hard Gate)` / `### 3. Build (Fresh Session, Autonomous Execution)`: optional `/grill-me` or `/brainstorm` precursors with `DECISIONS CARRIED`, `/grilling` mandatory in `/system-design-planning`, the planner invokes `/slice` and ends with `Spec and plan are ready to be built. Start a fresh session with this prompt:`, `/auto-push` and `/yolo` the two named exceptions, pre-flight filing through `/slice … --file --approve`, `slice.py ready`, `> Handover:`; the `Confirm with 'y' to begin` line and the **approved** parenthetical are gone; five glossary entries (build prompt, handover, ready set, slice, surface) in `tasks/concepts.md` § Harness vocabulary; `# --- workflow:` block in `tests/test-doc-conventions.sh` (580 assertions green). 4526ff8 — the `/plan` and `/system-design-planning` inventory rows in `CLAUDE.md`, `README.md` and `.claude/hooks/session-start.sh` describe the slice → build-prompt flow. 83e6539 — the living-spec `> Spec:` plan-block pin follows the template from `/plan` to `slice/SKILL.md`. a99d307 + f6e9049 — quality gate (Phase 1 inline, Phase 2 inline, Phase 3 dispatched HOLD → 3 MUST-FIX, 1 SHOULD-FIX and 2 NITPICKs applied; 1 SHOULD-FIX and 1 NITPICK reported, not applied). 51a3af2 — AC 15 walkthrough in `tasks/e2e-log.md`: plan session ee94098b ended with the build prompt and filed nothing; build session d0ac3717 filed four slices in pre-flight (`✓ Filed` × 4), `ready` printed slices 1 and 2 with disjoint surfaces, every slice closed with a `> Handover:` and a `slice.py check` surface report; parallel dispatch NOT OBSERVED (the session built 1–3-file slices inline, five `Agent` calls all reviewers), handover-read PARTIAL (no dispatch boundary for a handover to cross), `DECISIONS CARRIED` shown by the plan session only. Full suite at f6e9049 (`tests/run.sh --jobs 8` in the detached worktree `106-base`): 8/47 files, 162 failing assertions against 159 in the 87ff22c baseline; the 3 new ones are the `upsert --parent` GitHub-mock pins unreachable from Python on Windows (#129), every other failure is in the baseline set.
> unfinished: the § workflow row (CI green on the PR) and the dispatch Verify row (AC 15 rerun) — both stay `[ ]` until their evidence exists; the slice stays in the ready set once slice 3's CI row closes
> Do not re-derive: AC 14's `bash tests/run.sh` green on CI is unverified here — Windows carries 159 pre-existing failures, so the PR's Linux CI is the evidence. Both fixture sessions were routed by the harness to the user-scope `~/.claude/skills/` copies of `/plan`, `/build`, `/quality-gate` and `/wrap-up-session` (only `/slice` resolved project-local) and read the project-local `SKILL.md` themselves; a rerun wants an isolated `CLAUDE_CONFIG_DIR` and two ready slices each large enough to earn a sub-agent. `slice.py check` reports `tasks/todo.md` and the tracker's detail records as `undeclared:` on every slice that files or hands over, so its exit code is 1 by construction there — backlog. The main checkout carries uncommitted single-instruction-file work (`CLAUDE.md` → `@AGENTS.md`, managed block in `AGENTS.md`); this branch edits the old-form `CLAUDE.md` § Workflow, so the PR will conflict with that work when one of them lands — the § Workflow text moves into the managed block, not back into `CLAUDE.md`. The fixture `.claude/worktrees/e2e-106` (own repo, git-excluded, 812bb0d…c6a5b98) and the detached `106-base` worktree are left in place for re-reading.
> Surface: `slice.py check --slice 7 --base 2556d29` exit 1 — `undeclared:` the quality gate's edits (`slice.py`, `globs.py`, `upsert.py`, `spec-reconcile.py`, three slice fixtures, `tests/test-slice.sh`, `tests/test-task-registry.sh`), the two orchestrator follow-ups outside the surface (`README.md`, `.claude/hooks/session-start.sh`, `tests/test-living-spec-reconciliation.sh`) and the spec's own `implementation_paths`; none is slice 7 work and all are named above. No `untouched:` line: `CLAUDE.md`, `tasks/concepts.md`, `tasks/e2e-log.md` and `tests/test-doc-conventions.sh` were all edited.

## Session Summary — 2026-09-22 [87ff22c..828f7f8]
- Completed: 21 rows of `## Plan: plan-slices-and-handover` (#169–#175 under #106), quality gate, AC 15 walkthrough
- Pending: 3 rows — the § parent GitHub pins (slice 3) and the § workflow CI-green row (slice 7) wait for the PR's Linux CI run; the AC 15 dispatch Verify row (slice 7) waits for a rerun with slices sized to dispatch; three follow-ups filed in `tasks/backlog.md` § From #106
- Carry-forward: AC 14's suite-green-on-CI is proven by the PR's Linux run, not locally; the `CLAUDE.md` § Workflow edit will conflict with the pending single-instruction-file work (`CLAUDE.md` → `@AGENTS.md`) — the text moves into the managed block when that lands; fixture `.claude/worktrees/e2e-106` and detached worktree `106-base` left in place

---

# Fix: stdin hang in tests/test-pre-push-gate.sh Banner block
> No issue, no spec — user-directed test-hardening fix from a chat message.

- [x] Add `</dev/null` to the two Banner-block session-start.sh invocations (tests/test-pre-push-gate.sh:218, :224) -> matches the sibling at :262; every other hook call in tests/*.sh already pipes stdin from printf; hook unchanged; both `</dev/null` and `< <(sleep 30)` launches complete with 51 assertions

## Session Summary — 2026-09-21 [0de3f8a..188b7da]
- Completed: 1 task (stdin redirect fix, one commit, rebased onto master after #156 landed)
- Pending: none for this fix; the tidy cloud-routine item below is another session's
- Carry-forward: none. The reviewer advisory (tests/run.sh launched every suite with inherited stdin) was resolved by #166 while this PR was open — the runner now passes `</dev/null` to every file

# Fix: #136 — Full suite takes 20–51 minutes on Windows because every process spawn costs over a second
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/136 (no spec — issue-driven fix via /debug)
> Baseline (clean HEAD 0de3f8a, idle Windows 11, sequential): TOTAL 3051 s; sync-retirement 1275 s, install-sh 296 s, task-registry 236 s, solutions-schema 193 s. Root cause: the suite is process-bound (every spawn 100–500 ms), not Python-bound (launcher delta is 6 % of the slowest file).

- [x] TDD: tests/test-run-sh.sh pins per-file timing -> tests/run.sh prints `--- <file>: <n> s ---` after each file and a `TOTAL:` line with the slowest files; `RESULT:` line unchanged; each file runs with stdin closed
- [x] TDD: tests/test-run-sh.sh pins `--jobs N` / `TEST_JOBS` -> files run concurrently up to N, each file's output is captured and printed as one block on completion, exit status and `RESULT:` identical to sequential; `--jobs 0` or non-numeric is a usage error (exit 2)
- [x] TDD: tests/test-run-sh.sh pins TEST_PYTHON resolution -> tests/lib.sh exports TEST_PYTHON once: a preset value wins; otherwise python3/python not under WindowsApps; otherwise the newest `Programs/Python/Python3*/python.exe`; otherwise python3. Every test invocation of `python3` becomes `"$TEST_PYTHON"`; string pins and comments untouched
- [x] TDD: tests/test-upstream-drift.sh deadline assertion -> millisecond timing relative to the noisy-helper run made just before it (same python+git path), plus a PID-liveness check when the helper was spawned; fails on an outliving helper, not on spawn latency
- [x] TDD: tests/test-sync-retirement.sh fixture helpers spend fewer processes with identical semantics -> `_f` uses `${1%/*}` and skips mkdir when the directory exists; make_template/make_project pre-create their directories in one mkdir; user.name/email written into .git/config instead of two git config calls; run_retire captures via `$(<out)` when stderr is empty; tree_hash hashes in one sha256sum pass. Assertion names and count (365) unchanged; Windows failure set (47) unchanged
- [x] Verify: `bash tests/run.sh` sequential and `--jobs 4` on this machine; compare failing assertion names per file against the baseline; record timings in the bug document
- [x] Record: tasks/solutions/performance/<slug>.md status fixed, regression tests named; process doc gains the virtualized-AppData gotcha; tasks/history.md entry

## Session Summary — 2026-09-21 [0de3f8a..HEAD]
- Completed: 7 tasks — runner timing + `--jobs`, TEST_PYTHON resolution (64 call sites), sync-retirement helpers (1275 s -> 695 s, identical 365 results), upstream-drift relative bound + pid check, Codex adapter bash resolution, learning-store documents. Review pass: 3 MUST-FIX + 5 SHOULD-FIX applied, 1 NITPICK applied.
- Pending: 0 in this plan.
- Carry-forward: the ten-minute acceptance target is not met on this machine (936 s at eight jobs; 3051 s serial baseline) — the spawn throughput ceiling means install-sh (296 s), solutions-schema (193 s), task-registry (236 s), routine-selectors (131 s) and session-start (113 s) need the same builtin-first helper treatment; `scripts/check-upstream-drift.py` cannot kill a helper's process tree on Windows (`process.kill()` reaches git.exe only).
- Tests: `bash tests/run.sh --jobs 8` on Windows: 45 files, wall 936 s, 8 files failing with exactly the baseline's assertion names minus upstream-drift; codex-install and verification-skill-integration re-verified in a CRLF checkout.

# Fix: #123 — A single `Closes #A, #B` list only closes the first issue
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/123 (no spec — issue-driven bug fix via /debug)

- [x] TDD: multi-issue pins in tests/test-routine-wrapup.sh + tests/test-pr-linkage.sh -> wrap-up states `Closes #A, closes #B` and the failing form; `scripts/pr_linkage.py check` runs on the draft before create and on the fetched body during every re-sync (exit 3 lists orphaned refs); Done report `PR:` line gains `linkage repaired`; byte-identical .claude copy
- [x] Follow-up filed as [#146](https://github.com/Joaovsales/jplugin-agentic-development/issues/146) (row in the index below): post-merge closure check for PRs merged by the GitHub Actions app — evidence in tasks/solutions/bugs/bot-merged-pr-leaves-linked-issue-open.md

## Session Summary — 2026-09-18 [2608d0a..35adb24]
- Completed: 48 tasks — specs/claude-plugin-manifest.md slices 1–7 plus 5b (version pinning) and 5c (verify → verify-evidence); slice 6 deleted `.claude/skills/` and the parity test
- Pending: 0 in this plan; two human-owned MUST-FIX review findings hold the push (CI-synced projects keep a frozen `.claude/skills/`; AC3 github-source re-run after merge)
- Carry-forward: decide the CI retired-root question (spec § Decisions, OPEN row), then push `worktree-plugin-manifest` and open the PR closing #148–#154; remove the S4 scratch marketplace/cache and the `s4-clone*` worktrees

## Session Summary — 2026-09-16 [a1d7c84..HEAD]
- Completed: 1 task (#123 root-cause fix, tests, two bug documents)
- Pending: 1 follow-up recorded above; the tidy cloud-routine item below is another session's
- Carry-forward: the second #123 symptom (bot-merged PR leaves linked issue open) needs a registry-owned post-merge check downstream

# Fix: #132 — Align metadata reader with writer when task bodies contain stray or incomplete markers
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/132 (no spec — issue-driven bug fix)

- [x] TDD: regression block in tests/test-task-registry.sh § 12 -> parse_metadata_block reads the span metadata_bounds returns; local _unmanaged_regions takes the same span; metadata_block_state names stray, competing, and damaged bodies, providers note them, writers refuse a damaged or competing one; byte-identical .claude copy

## Session Summary — 2026-09-16 [80e265c..e96a9e3]
- Completed: the scheduled `tidy` routine's first run — 8 checks inline, record at
  `tasks/sweeps/2026-09-16-tidy.md`, 3 findings filed, 1 record commit.
- Pending: the 3 filed tasks are **publication pending** — `gh` is not installed in
  the routine container, so provider `github` is unreachable and the local records
  under `tasks/details/` are canonical until published.
- Carry-forward: **the routine cannot repair anything in this environment.** The
  container runs as uid 0, so the 11 permission-contract assertions in
  test-sync-retirement.sh and test-task-registry.sh can never pass, the suite is
  permanently red, and Law 3 withholds every Tier 0 fix — including the one this
  sweep found (`verify-task-registry` missing from all three inventory surfaces).
  Fixing the uid-0 guard is what unblocks every future run. Two further gaps are
  environmental: the checkout is shallow (`retired` inconclusive) and `install.sh`
  has never run here (`installed` inconclusive). The configured tracker repo
  (`Joaovsales/jplugin-agentic-development`) turns out to be the *same* repository
  as the scoped `coding-agent-workflow` under a rename — PR #140 opened against the
  scoped name landed there — so installing `gh` is the only thing standing between
  these filings and publication.
- Tests: `bash tests/run.sh` → 2/42 files fail locally (11 assertions),
  **pre-existing and unrelated to this diff** — the session changed only
  `tasks/*.md`. Cause proven: a `chmod 000` file is readable by root (rc=0) and
  denied to `nobody` (rc=1). **CI on PR #140 ran the identical command on a
  non-root runner and passed in 52s**, so the repository is sound and the routine
  host is the defect. Preferred remedy is therefore to run the container as
  non-root rather than to add `geteuid()` guards, which would trade away coverage
  CI still has.

## Session Summary — 2026-09-15 [07e1ac0]
- Completed: 1 task — #132 metadata parser reads the span the writer owns
  (three locators unified on `metadata_spans` / `metadata_bounds`; five block
  states noted by both providers, damaged and competing bodies refused as
  rewrite targets; 50 new regression assertions; bug and pattern docs).
- Pending: none for this fix.
- Carry-forward: the configured `in-progress` label does not exist in the
  GitHub repo, so `/task-registry claim` cannot mark issues; 44 registry
  assertions and 8 suite files fail on this Windows host identically on clean
  master (#129, gh mock unreachable from Python; upstream-drift timing
  assertion at one-second clock granularity); pre-existing availability
  advisory — `_to_task` in `providers/github.py` lets a hostile `kind:` raise
  `TaskModelError` uncaught, fix shape is routing through `safe_task`.

---

# Plan: routine reproduction report — escalate, hold, and unblock
> Spec: specs/routine-reproduction-report.md
> Approved by direct `/build` request on 2026-09-12.

- [x] TDD: investigation hold configuration and selector enforcement -> add escalation-label config/default validation, additive label provider operation, authoritative readback, select/claim/workflow exclusion, and rollout guidance; mirror skill files (AC3, AC4, AC8, AC11, AC13)
- [x] TDD: structured blocker upsert outcomes -> expose `UpsertResult` behind the compatible public wrapper, preserve labels and terminal/held blockers, and distinguish unknown creation from confirmed external publication followed by index failure (AC6, AC7, AC12)
- [x] TDD: escalation command and ordered reporting -> add the validated `escalate` CLI/request v1, safe payload parsing, hold/readback/blocker/comment coordination, dry-run behavior, retained run artifact, and every partial-failure result (AC2, AC5–AC10, AC12)
- [x] TDD: routine integration and retained execution evidence -> update every debug/build/verify/wrap-up/sweep entry and stop path, run isolated reproduced/fixable and escalation scenarios, preserve canonical/Claude parity, and record e2e evidence (AC1, AC2, AC9, AC13, AC14)

## Session Summary — 2026-09-12 [ba11f75..7707342]
- Completed: 4 routine reproduction-report tasks, including implementation,
  deterministic regressions, verification-map maintenance, and retained CLI and
  debug-skill execution evidence.
- Pending: none for this plan.
- Carry-forward: live GitHub delivery remains outside the local verifier's
  capability ceiling; provider failure behavior is covered by deterministic
  adapter integration tests.

---

# Fix: #117 — Preserve published issue references across local-pending upserts
> Spec: specs/preserve-published-issue-references.md

- [x] TDD: regression test for local-pending fallback preserving a GitHub reference -> exercise the approval-gated local write and assert the compact index keeps the original issue link
- [x] TDD: regression test for approved publication after fallback -> assert the second upsert updates the original issue and does not create a duplicate
- [x] TDD: local provider preserves incoming external references -> keep the local detail location separate from a previously published tracker address
- [x] Verification: run the focused task-registry tests and full test suite -> confirm all acceptance criteria and parity checks

# Active issue

- [x] Unblock comprehensive verification audits and Git project bootstrap <!-- task-id: verification.full-audit-unblock --> <!-- task-kind: operational --> — Umbrella for #100–#103; bootstrap fixed via `git scaffold`, waves bounded. AC1 reinterpreted (git has no post-init hook, so `newproject` is the one-command path); AC5's `verify-coding-agent-workflow` audit lives outside this repo — re-run it there with the `git init` entry point remapped to `git scaffold`. ([#99](https://github.com/Joaovsales/jplugin-agentic-development/issues/99))
- [x] Replace the unsupported Git post-init bootstrap trigger <!-- task-id: bug.git-post-init-bootstrap --> <!-- task-kind: bug --> — Git has no post-init hook; explicit `git scaffold` alias, loud failure, `newproject` tested as printed. ([#100](https://github.com/Joaovsales/jplugin-agentic-development/issues/100))
- [x] Remove the bootstrap helper's hardcoded HOME checkout path <!-- task-id: bug.bootstrap-template-path --> <!-- task-kind: bug --> — Template installed to `~/.agents/project-template`, resolved relative to the script; spaced/non-default checkout covered. ([#101](https://github.com/Joaovsales/jplugin-agentic-development/issues/101))
- [x] Make automatic and manual project bootstrap complete and preservation-safe <!-- task-id: bug.bootstrap-template-completeness --> <!-- task-kind: bug --> — Full inventory copied, existing files byte-identical, README `cp` block replaced. ([#102](https://github.com/Joaovsales/jplugin-agentic-development/issues/102))
- [x] Allow full verifier maintenance to use bounded independent review waves <!-- task-id: verification.bounded-source-waves --> <!-- task-kind: operational --> — Source wave batched to worker slots, one independent review per feature, per-feature summary accounting. ([#103](https://github.com/Joaovsales/jplugin-agentic-development/issues/103))

## Plan: Memory maintenance history counting
> Spec: specs/memory-maintain-history-count.md
> Approved 2026-09-09; all four tasks completed and independently reviewed.

- [x] TDD: alternate and mixed history fixtures in tests/test-session-start.sh fail on the original hook -> recognize both existing session heading formats in the hook counter.
- [x] TDD: missing/empty history, four/six sessions, unrelated headings, and malformed dates -> preserve the positive-multiple-of-five boundary without false counts.
- [x] TDD: memory-maintain counting contract and skill parity -> align both skill copies with the hook while preserving force, light-pass, and glossary behavior.
- [x] TDD: relevant tests and full suite -> review the change, record hook walkthrough evidence in tasks/e2e-log.md, and update the bug document with verified results.

- [x] task-registry publish: a legacy prose row becomes an issue with a truncated title and an empty body <!-- task-id: task-registry-publish-a-legacy-prose-row-becomes-an-issue-with-a-truncated-title-and-an-empty-body --> <!-- task-kind: bug --> — Preserve legacy multi-line plan detail, derive a clean title, and refuse unpublishable rows. ([#90](https://github.com/Joaovsales/jplugin-agentic-development/issues/90))

# Plan: sweep routines — `janitor` and `architect` producers, cheap-model consumers
> Spec: specs/sweep-routines.md (supersedes specs/auto-improve-findings-to-registry.md, deleted)
> Branch: Joaovsales/routine-issue-creation-fix (worktree)
> Why: nothing in the routine contract produces issues; `/auto-improve` conflates discover+fix and sinks findings to backlog.md (downstream PR #407: 15 findings, 0 issues)

- [x] TDD: `tests/test-sweep-routines.sh` RED — static assertions for AC1, AC3, AC5, AC6, AC7, AC8, AC9, AC10 across both trees (sourcing `tests/lib.sh`); confirm it fails today
- [x] TDD: `tests/test-routine-branch.sh` + `tests/test-routine-selectors.sh` + `tests/test-routines-contract.sh` extended RED — producers in `CONTRACT_ROUTINES`, run-stamp round-trip, `PRODUCER_ROUTINES`, `select`/`claim` exit 2 naming "producer", selector for a producer refused at load, producer rows/spine/sections in routines.md (AC2 + AC1 shape)
- [x] TDD: AC2 GREEN -> `routine_branch.py` `CONTRACT_ROUTINES += ("janitor","architect")`, docstring on run stamp; `config.py` `PRODUCER_ROUTINES`, load-time refusal; `task-registry.py` `_select`/`_claim` producer refusal
- [x] TDD: AC1 GREEN -> `references/routines.md`: producer table rows, "Producer spine" section, `### \`janitor\` — steps` / `### \`architect\` — steps`, "never edit product code", `fix` 4a row → `/debug #N`
- [x] TDD: `tests/test-sweep-handoff.sh` RED (Python) -> AC4 GREEN: `model.Task.reproduction`/`proposed_fix`, metadata block round-trip, `upsert --reproduction`/`--proposed-fix`, github + jira `_seed_body` five sections in order (summary, Reproduction, Proposed fix, Acceptance Criteria, Evidence), local provider managed sections, `show` renders both; confirm `--derive-id` folds the title (extend if it only folds `--spec`)
- [x] TDD: AC3 GREEN -> write `.agents/skills/sweep/SKILL.md` (7 steps, Filing, Session record, edge cases) + `references/lens-janitor.md` + `references/lens-architect.md`
- [x] TDD: AC5 GREEN -> `.agents/skills/debug/SKILL.md`: issue-ref intake via `task-registry show`, candidate-one rule, unattended `blocked:` non-zero path replacing "ask the user" on routine branches, final phase writes `[ ] TDD:` tasks from the issue
- [x] TDD: AC6 GREEN -> `maintain-verification-skill/SKILL.md` inline source-wave fallback + sweep-owned shipping bullet; `software-design-expert-review/SKILL.md` `--scope tree` + inline fallback
- [x] TDD: AC7 GREEN -> `wrap-up-session/SKILL.md` linkage table producer row, `chore(sweep): <routine> <date>` title, `Refs` per filed issue read from the record
- [x] TDD: AC8 GREEN -> `references/routine-prompts/{README,janitor,architect,fix,improve,plan}.md` (<25 lines each, project-agnostic, one skill each; README: tiers, cadence, environment checklist)
- [x] TDD: AC9 GREEN -> delete `.agents/skills/auto-improve` + `.claude/skills/auto-improve` + `tests/test-auto-improve-rewire.sh`; repoint CLAUDE.md (skills table + repo-survey exception → `/sweep --routine architect`), README.md, session-start.sh, build SKILL.md, subagent-resilience.md; update loops in test-doc-conventions.sh, test-model-tiers.sh, test-review-context.sh, test-skill-invocation-chain.sh, test-routines-contract.sh
- [x] TDD: AC10 GREEN -> `task-registry/references/configuration.md` "Unattended routines" section
- [x] TDD: AC11 -> copy every edited/new file byte-identical into `.claude/`; `tests/test-skill-parity.sh` + `bash tests/run.sh` fully green; record output
- [x] Wrap-up: `/wrap-up-session` — commit `feat(routines): add janitor and architect sweep routines, retire /auto-improve`, push, open PR against master

---

# Yolo iteration 1 — qwen spend guardrails

- [x] TDD: spec written (specs/qwen-spend-guardrails.md) — config task, no test suite; validation = JSON parse + doctor + API GET
- [x] C1 — settings.json defaultModel + builder turnBudget caps
- [ ] C2 — OpenRouter key limit PATCH + GET verify — **DEFERRED: requires a management key only the user can create (inference-key PATCH → 404). Pending user action.**
- [x] verify — subagent doctor + AC checks + yolo log entry

## Session Summary — 2026-09-02 d6b0bbe (wrap-up adds review fixes; sha updated at commit)
- Completed: 2 tasks (C1 settings + frontmatter turn caps, verification) — C2 reopened after review caught the premature [x]
- Pending: 1 (OpenRouter key limit — needs user-created management key)
- Carry-forward: verify AC3 after user sets key limit

---

## Task 1 — Store schema + validator guard

[x] TDD: `tests/test-solutions-schema.sh` fails on fixture docs with (a) unknown `problem_type`, (b) missing track-required field (bug track without `root_cause`; knowledge track without `applies_when`), (c) a date in the filename; passes on valid fixtures and on the real (initially empty) `tasks/solutions/` tree -> write `tasks/solutions/README.md` (frontmatter schema, `problem_type` enum, category map, two tracks, `needs_review`), `tasks/solutions/.gitkeep`, and the validator test sourcing `tests/lib.sh`, excluding `.claude/worktrees/`

## Task 2 — Migration script + fixture-driven tests

[x] TDD: `tests/test-migrate-learning-store.sh` covers: absent inputs (exit 0, no output files), 8-column and 5-column `bugs.md` schemas (header-name mapping, unknown column carried into body), free-form `lessons.md` (split on headings else blank-line blocks, `needs_review: true`), slug collision (numeric suffix), missing date (fallback chain recorded), re-run idempotency (second run exits 0, changes nothing), dirty-tree refusal without `--force`, existing `tasks/project-context.md` conflict (`.migrated.md` written, exit 0), unrecognized `##` section (archived verbatim, reported unmigrated), dry-run default writes nothing, `--apply` archives originals to `tasks/archive/<UTC-timestamp>/` and deletes nothing, non-zero exit on failure naming the source -> write `scripts/migrate-learning-store.py` (stdlib only, Python 3) with interpreter probing `python3`/`python`/`py` in the test harness

## Task 3 — Migrate this repo with --apply

[x] TDD: dry run prints a plan naming every document; `--apply` produces `tasks/solutions/<category>/<slug>.md` docs for the 7 Architecture Decisions rows + 2 `- Pattern:` bullets leaked into the 2026-07-08 session-history entry, `tasks/history.md` retaining the narrative entry (cross-linked), `tasks/project-context.md` (does not pre-exist here), originals moved to `tasks/archive/<UTC-timestamp>/`; `tests/test-solutions-schema.sh` green over the migrated docs; second run exits 0 no-op -> run the script on this worktree

## Task 4 — Hooks cutover

[x] TDD: `tests/test-session-start.sh` asserts the hook reports store counts in one line, dumps no document bodies, banner grows ≤1 line, and references none of the retired files; `tests/test-pre-compact.sh` asserts flush targets the new destinations -> edit `.claude/hooks/session-start.sh` + `.claude/hooks/pre-compact.sh`

## Task 5 — CLAUDE.md / README / install.sh cutover

[x] TDD: `tests/test-doc-conventions.sh` `tasks/memory.md` assertion INVERTED (asserts /build and /checkpoint do NOT reference it) and green; `tests/test-install-sh.sh` green with new seeds -> CLAUDE.md Session Start Checklist + Key Directories describe `tasks/solutions/`, `tasks/history.md`; CLAUDE.md names the migration script; README store description; install.sh seeds `tasks/solutions/README.md` + `tasks/history.md`, stops seeding `lessons.md`/`bugs.md`

## Task 6 — Skills cutover (canonical tree)

[x] TDD: grep across `.agents/skills/` finds zero references to `tasks/memory.md`, `tasks/lessons.md`, `tasks/bugs.md` -> `/learn` writes typed docs with date in frontmatter, five-dimension overlap scoring (High=update, Moderate=create+cross-link, Low=create), grounding rule (file:line or attribute; PR numbers not SHAs); `/memory-maintain` sweeps `tasks/solutions/` for stale/contradicted/`needs_review` docs; `/debug` + bug-report template emit bug-track documents; `/sync` detects an unmigrated store and points at the script; path-reference updates in auto-improve, brainstorm, build, checkpoint, prd, refresh, start-qa, wrap-up-session

## Task 7 — project-template seeds

[x] TDD: `project-template/tasks/` carries `solutions/README.md` + `history.md`, no longer carries `lessons.md`/`bugs.md`; template `.gitattributes`/docs consistent -> add/remove the seed files

## Task 8 — Parity copies

[x] TDD: `tests/test-skill-parity.sh` green -> byte-identical copy of every edited `.agents/skills/**` file into `.claude/skills/**`

## Task 9 — Full validation + reference sweep proof

[x] TDD: `bash tests/run.sh` fully green; `grep -rn "tasks/(memory|lessons|bugs)\.md"` across both trees, hooks, CLAUDE.md, README.md, install.sh returns hits only under `tasks/archive/` and `specs/` -> record the sweep output as evidence

## Session Summary — 2026-08-13 [128952c..18e3304]
- Completed: 9 tasks (M3 typed learning store + M3-MIG migration script, all ACs evidenced)
- Pending: 0 tasks
- Carry-forward: M4 (Tier 3.3 concepts glossary) — picked up below on `feat/compound-engineering-tier-3.3-glossary`

---

## Plan: M4 — Accreting Concept Glossary (Tier 3.3)
> Spec: specs/compound-engineering-adoption.md § M4 / Tier 3.3, plus delta addendum specs/compound-engineering-m4-concept-glossary.md (both live untracked on the main clone, per the convention noted at the top of this file)
> Branch: feat/compound-engineering-tier-3.3-glossary (worktree off worktree-m3-typed-learning-store)

[x] Setup: worktree on `feat/compound-engineering-tier-3.3-glossary` off `worktree-m3-typed-learning-store` @ 53db64d; baseline `tests/run.sh` green (15 files)
[x] TDD: doc-conventions asserts both glossary seeds exist, define the six terms (tier, gate, register, drift, ceiling, store) as anchored bullets, and carry exactly one legal-state sweep marker (template must be `pending`) -> `tasks/concepts.md` + `project-template/tasks/concepts.md` written
[x] TDD: test-install-sh asserts `copy_if_missing "tasks/concepts.md"` -> install.sh seeds the glossary
[x] TDD: doc-conventions asserts both `learn/SKILL.md` copies reference `tasks/concepts.md` + the pending marker -> /learn Step 7 concept capture (side effect, refine-in-place, seed-shape bootstrap when absent)
[x] TDD: doc-conventions asserts both `memory-maintain/SKILL.md` copies carry Phase 0, both marker states, and the pruning rule -> Phase 0 bootstrap sweep fires from the light pass (exempt from the empty-store no-op), pruning in Phase 4, glossary line in Output
[x] TDD: doc-conventions asserts CLAUDE.md Key Directories + project-template/CLAUDE.md list the glossary -> both registered; Session Start Checklist gained the read path (consult glossary for unknown project terms)
[x] Evidence: Phase 0 dogfooded on this repo — swept 10 project terms into `## Project vocabulary`, marker flipped to `> Sweep: done 2026-08-13`; second run: `grep -c '^> Sweep: pending'` = 0 → no-op. README scaffold lists (post-init, manual copy, repo tree) and template `.gitattributes` exclusion list updated after critic review.
[x] TDD: full `tests/run.sh` green + parity green; critic dispatched (ceiling tier), verdict HOLD → all MUST-FIX/SHOULD-FIX findings fixed (empty-store/Phase 0 interaction, legal-state marker guard, README drift, CLAUDE.md wording, .gitattributes, read path); re-run green

## Session Summary — 2026-08-13 [53db64d..HEAD]
- Completed: 8 tasks (M4 Tier 3.3 — glossary, bootstrap sweep, capture/prune hooks, guards, dogfood evidence)
- Pending: 0 tasks
- Carry-forward: stacked on unmerged `worktree-m3-typed-learning-store` — M3 PR merges first, then this branch's PR retargets/merges


## Plan: Codex Harness Adapter
> Spec: specs/codex-harness-adapter.md
> Branch: agent/codex-harness-adapter-pr

[x] TDD: `tests/test-codex-install.sh` covers isolated installation, personal-content preservation, valid rendered agents/hooks, and idempotence -> add the failing integration/static test
[x] TDD: renderer tests cover shared AGENTS block, Markdown-agent-to-TOML conversion, and hooks JSON merge -> add the stdlib renderer/merger
[x] TDD: Codex adapter installs canonical skills, agents, hooks, and managed global rules from any working directory -> add `scripts/install-codex.sh` and hook adapters
[x] TDD: project scaffold test requires neutral `AGENTS.md` -> add template seed and copy it from the git `post-init` hook
[x] TDD: documentation test requires Codex setup/update instructions and harness-neutral language -> update README and installer help text
[x] Full validation: `bash tests/run.sh`, shell syntax checks, Python compile/parse checks, and security review of changed scripts

## Session Summary — 2026-08-14
- Completed: 6 tasks (Codex harness adapter, renderer, hooks, neutral project seed, docs, and validation)
- Pending: 0
- Carry-forward: review and merge the draft PR

## Plan: Review Context Contract
> Spec: specs/review-context-contract.md
> Base: origin/master @ 23f0d7d — branch feat/review-context-contract (worktree)

[x] TDD: `tests/test-review-context.sh` fails on master because `CLAUDE.md` has no § Review Dispatch Contract -> add the section with the 7-item payload table and the absent-vs-empty rule
[x] TDD: same test asserts the intent-shared / conclusions-withheld split names Independence Accounting as the reason -> add the split to the new section
[x] TDD: test asserts a finding at `75` must name its dependency and that an unnamed one reads as `50` -> extend `CLAUDE.md` § Finding Model
[x] TDD: test asserts the verification path (read dependency → promote to 100 with evidence, drop, or hold and say what stopped it) and that verification-promotion is NOT agreement-promotion -> extend § Finding Model
[x] TDD: test asserts all four dispatch sites (wrap-up Step 4 + Parallel Code Review, quality-gate Phase 3, software-design-expert-review Phase 2) cite the contract by section name, in BOTH trees -> edit 3 skills canonical-first, then byte-identical copy
[x] TDD: test asserts each dispatch site states the absent-vs-empty rule for spec and deferrals -> add the payload lines at each site
[x] TDD: test asserts all 8 reviewer persona files (4 personas x 2 trees) carry a `## Context Intake` section naming given / fetch-yourself / out-of-scope -> add the section; `tests/test-agents.sh` must stay green (frontmatter untouched)
[x] TDD: `tests/test-model-tiers.sh` §8 widened to fail when a Ceiling role is pinned in a bare table cell -> widen the guard, then unpin `auto-improve`'s design-review charter to *ceiling* (both trees)
[x] TDD: mutation probes — delete the contract section, remove one site's pointer, remove one persona's intake, delete the anchor-75 rule; each must turn the suite red. Commit first, then probe -> record counts in the spec
[x] TDD: `bash tests/test-skill-parity.sh` green over every edited skill; `bash tests/run.sh` green with assertion count recorded against the 1108-assertion baseline -> run both, then `/quality-gate`

---

## Session Summary — [2026-08-18] [25999b1..f96255d]
- Completed: 0 planned tasks (direct bug-fix request; no /plan run this session)
- Pending: 0 — the plan blocks above belong to earlier worktrees and are all closed
- Carry-forward: decide whether the no-session_id guard fallback should exist at all
  (the critic argued for "no session_id -> just print", since the guard suppresses a
  cosmetic duplicate but fails by losing a functional banner); ~290 unreaped
  `.ccw-session-start-*` sentinels in /tmp with nothing reaping them

---

## Plan: UTF-8 at every Python IO boundary
> No /plan — direct user bug report: `generate-presentation.py` decoded stdin with the platform default codec.
> Branch: claude/vibrant-chaum-2cad9b (worktree off master @ 25999b1)

[x] Fix the reported stdin decode in both mirror copies -> `tests/test-html-presentation.sh` (26 assertions) pins the `--markdown -` path, and asserts PYTHONIOENCODING took effect so the pin cannot go vacuous
[x] Review-driven: `utf-8-sig` on both markdown branches -> a retained BOM defeated the H1 match and silently dropped the title and every section at exit 0
[x] Review-driven: pin stdout in `generate-presentation.py`; explicit encoding on `visual-render.py`'s subprocess capture (`text=True` left `result.stderr` as `None` on a failing child)
[x] Learnings: encoding-class pattern doc

## Session Summary — 2026-08-18 [25999b1..HEAD]
- Completed: 3 items (1 as reported, 2 surfaced by the review gate)
- Pending: 0
- Carry-forward: none. This branch also fixed the Codex adapter and diagnosed the
  session guard; both were superseded by #66 and #68, which landed on master first.
  Taken from upstream at merge — see the history entry for what my diagnosis got wrong.
## Plan: Lightpanda Optional E2E Browser Tier
> Spec: specs/lightpanda-browser-adoption.md
> Branch: `feat/lightpanda-e2e-tier` off master @ 25999b1 (PR #65 merged, so
> `tests/test-syncable-paths.sh` is now on master — Task 2's dependency is satisfied
> and its red-then-green runs normally).
> Status: Complete — rebased onto master @ 8828ba0 (#66/#67/#68 landed mid-session,
> which cleared the pre-existing Windows red baseline this plan's Task 8 was blocked on)
>
> **Decision:** lightpanda enters as an optional, capability-scoped e2e tier gated by a
> fail-closed AC classifier. agent-reach declined (spec §2). `/start-qa` and `install.sh`
> unmodified.

[x] Setup: branch `feat/lightpanda-e2e-tier` created off master @ 25999b1

## Task 1 — Runbook: `.claude/browsers/lightpanda.md` (AC-1)

[x] TDD: new `tests/test-browser-runbook.sh` asserts `.claude/browsers/lightpanda.md` exists; frontmatter carries `name`, `display_name`, `fidelity`, `detect_command`, `mcp_command`, `platforms`, `license`; `name` equals the filename stem; `fidelity` is `dom` or `full`; body contains the capability-ceiling tokens (`screenshot`, `Canvas`, `Flexbox`, `Service Worker`), the Windows gap, `AGPL-3.0`, the pinned release tag, and the MCP registration one-liner -> write the runbook per spec §4.6: per-platform install (Homebrew, AUR, `.deb`, pinned `0.3.6` binary, Docker), registration command, ceiling from §1.1, Windows→WSL2/Docker note, AGPL unmodified-binary constraint, troubleshooting

## Task 2 — Declare `.claude/browsers/` syncable (AC-9)

[x] TDD: `tests/test-syncable-paths.sh` green with `.claude/browsers/` present in all seven enumerations, and red when any single one is perturbed (demonstrate by temporary edit + revert, capture output); INVARIANT 2 resolves the runbook to a declared syncable path -> add `.claude/browsers/` to the § Syncable Paths doc block, the `git diff --stat` arg list, and the full `git diff` arg list in `.agents/skills/sync/SKILL.md`; copy byte-identical into `.claude/skills/sync/SKILL.md`; add it to the drift-check arg list in `.claude/hooks/session-start.sh`

## Task 3 — Tier resolution + fail-closed classifier in `/verify --scope e2e` (AC-2, AC-3, AC-4 static)

[x] TDD: new `tests/test-e2e-classifier.sh` asserts BOTH tree copies of `verify/SKILL.md` contain the four-row resolution-order table (Chrome MCP, Playwright MCP, Lightpanda, none→STOP), both tier definitions (VISUAL, DOM-FUNCTIONAL), the fail-closed sentence **verbatim** (`when classification is uncertain, the AC is VISUAL`), the `BLOCKED` outcome row, and the Iron Law 1 cross-reference; `tests/test-skill-parity.sh` green -> edit `.agents/skills/verify/SKILL.md` Pre-Flight + Failure Handling per spec §4.1–§4.4, then copy byte-identical to `.claude/skills/verify/SKILL.md`

## Task 4 — Evidence records the backend and fidelity (AC-6)

[x] TDD: `tests/test-e2e-classifier.sh` asserts both tree copies' Evidence Format block includes a `Browser:` line carrying backend and fidelity tier -> add the line to the `tasks/e2e-log.md` template in § Evidence Format, both trees byte-identical

## Task 5 — `lightpanda fetch` as an optional research fallback (spec §3.6)

[x] TDD: `tests/test-doc-conventions.sh` asserts both tree copies of `prd/SKILL.md` and `brainstorm/SKILL.md` name `lightpanda fetch` as an optional fallback for JS-heavy pages AND state that its absence is not an error -> add one paragraph to each skill's research step; four files, parity-copied

## Task 6 — Guards: agent-reach absent, `/start-qa` untouched (AC-10, AC-11)

[x] TDD: `tests/test-doc-conventions.sh` asserts no `agent-reach` token outside `specs/`, and that `.agents/skills/start-qa/SKILL.md` is byte-identical to its `.claude/` copy (base-commit check done via git diff, not encoded as a test — "base" has no meaning post-merge; the durable pin is that start-qa never routes to the DOM tier) -> assertions only; no implementation

## Task 7 — Behavioural evidence for AC-4 (the one static tests cannot cover)

[x] TDD: `tasks/e2e-log.md` gains an entry with `Browser: lightpanda 0.3.6 (DOM-tier)` showing one VISUAL AC as `BLOCKED` and one DOM-functional AC as `PASS`, run with lightpanda as the only available backend -> run against a throwaway two-AC spec via the pinned Docker image (no Windows binary exists). **If lightpanda cannot be run in this environment, mark this task BLOCKED and report it — do not mark AC-4 satisfied on static assertions alone**

## Task 8 — Full suite + quality gate

[x] TDD: `bash tests/run.sh` green with a 600s timeout; new test-file count recorded against the Setup baseline -> run, fix fallout, then `/quality-gate`; verify every AC in `specs/lightpanda-browser-adoption.md` including the AC-4 evidence from Task 7

## Session Summary — [2026-08-18] [8828ba0..HEAD]
- Completed: 8 planned tasks (all of the Lightpanda plan above) + 1 review-driven fix
- Pending: 0
- Carry-forward: `.claude/deployments/` has the same syncable-path gap `.claude/browsers/`
  just closed, and `/verify --scope deployment` names `tasks/deployments/<service>.md`
  while the directory in this repo is `.claude/deployments/` — a pre-existing mismatch,
  left alone under the orphan rule rather than folded into this change. Lightpanda `0.3.7`
  is published upstream; the pin stays at `0.3.6`, the version AC-4 evidence was taken on.

---

## Plan: Provider-Agnostic Task Registry
> Spec: specs/task-registry.md
> Branch: feat/task-registry-provider-adapters off master @ 2022b10
> Note: implementation lives under `.agents/skills/task-registry/scripts/` because
> `tests/test-syncable-paths.sh` INVARIANT 2 requires every skill-named asset to sit
> inside a syncable path — repo-root `scripts/` is not one.

[x] TDD: `tests/test-task-registry.sh` model block — canonical kinds/statuses/priorities accepted, unknown value rejected by name, IDs never provider numbers -> `scripts/registry/model.py`
[x] TDD: config block — ini config parsed from `docs/task-tracking.md`, pointer indirection from AGENTS.md/CLAUDE.md/.claude/project.md, selection precedence (explicit > github+gh auth > local; jira never implicit) -> `scripts/registry/config.py`
[x] TDD: index block — compact row parse/render, `<!-- task-id: -->` identity, legacy checkbox-only rows, malformed row reported with file:line, byte-preserving rewrite -> `scripts/registry/index.py`
[x] TDD: provider contract block run against all three adapters — capabilities declared, write gate refuses without `--apply`, dependency reported native vs inferred -> `scripts/registry/providers/base.py` + `__init__.py`
[x] TDD: local adapter — fully offline create/update/close/comment/parent/dependency, detail files under the configured dir -> `scripts/registry/providers/local.py`
[x] TDD: github adapter with a `gh` PATH mock — label→kind/priority mapping, every label preserved, open/closed→open/done, no status-label creation, no title-only matching, dry-run vs apply -> `scripts/registry/providers/github.py`
[x] TDD: jira adapter against a stdlib fake HTTP server — auth, capability degradation, credential/Authorization redaction on failure, loud offline write failure -> `scripts/registry/providers/jira.py`
[x] TDD: reconcile/frontier block — unlinked local, unlinked external, stale/completed/superseded specs, duplicate detection without title equality, idempotence, summary-first output, `show` progressive disclosure, partial-failure exit 1 -> `scripts/registry/reconcile.py`
[x] TDD: migration block against an ascii_video_pipeline-shaped fixture — classification, ID generation, spec links, grouping (no issue per historical checkbox), operational work preserved, dry-run report, audit trail -> `scripts/registry/migrate.py`
[x] TDD: CLI block — `reconcile|publish|pull|frontier|show|migrate`, exit codes 0/1/2, dry-run default -> `scripts/task-registry.py`
[x] TDD: docs block — SKILL.md, configuration/migration/progressive-disclosure references, `docs/task-tracking.md` template, GitHub/Jira/local examples, offline+auth troubleshooting, kind guidance, index-not-source-of-truth statement
[x] TDD: integration block — CLAUDE.md skills table + Task Tracking pointer, README, session-start banner, `/plan` `/build` `/verify` `/quality-gate` `/wrap-up-session` route through the registry and call no provider directly
[x] TDD: parity — `tests/test-skill-parity.sh` green over byte-identical `.claude/skills/task-registry/`
[x] Full validation: `bash tests/run.sh` green, security review of the new scripts, `/quality-gate`

## Session Summary — 2026-08-29 [2022b10..HEAD]
- Completed: 14 tasks (three-layer task registry, three adapters, CLI, migration, docs, integration)
- Pending: 0
- Evidence: `bash tests/run.sh` green — 23 test files; `tests/test-task-registry.sh` 202
  assertions; `tests/test-doc-conventions.sh` 388; parity 66; invocation chain 30.
  Mutation probes: title-matching restored -> 1 failure, write gate forced open -> 4,
  redaction disabled -> 1; all restored green. ruff clean, flake8 clean at the repo's
  existing line-length style. Migration dry-run against this repository: 60 rows,
  46 completed-history, 14 active, 1 proposed group, nothing written.
- Carry-forward: IDs minted from long TDD row titles are truncated at 80 chars and read
  poorly (`provider-agnostic-task-registry.tdd-jira-adapter-against-a-stdlib-fake-http-serv`).
  Migration is a proposal a human edits, so this is cosmetic — but a shorter minting
  strategy (leading words plus a hash) would be an improvement.


---

## Plan: Task Registry — Review Gate Remediation
> Spec: specs/task-registry.md
> Follows the `critic` and `security-reviewer` gates run against PR #76.
> Scope: fix every finding, add a regression test per fix, replace the PR.

[x] Security: strip `Authorization`/`Cookie` on cross-origin redirects — `_CredentialStrippingRedirectHandler` + a single built opener in `HttpTransport` -> `providers/jira.py`
[x] Security: reject a reference id that could become a second `gh` flag, and pass `--` before every positional -> `index.py` `REF_ID_RE`, `providers/github.py` `_number`
[x] Security: validate and percent-encode Jira issue keys before they become a request path -> `providers/jira.py` `_key`
[x] Security: redact the Jira base URL (which can carry userinfo) everywhere it is printed; mask the whole Authorization value, not just the scheme word -> `providers/jira.py`, `redaction.py`
[x] Security: a top-level handler that scrubs an unexpected traceback before printing it, and still exits 1 -> `task-registry.py`
[x] Security: confine the config pointer, `index_path`, and `local_detail_dir` to the project root -> `config.py` `confine`
[x] Security: `require_write_approval` is a floor — a repository file may raise it, only `TASK_REGISTRY_TRUSTED_CONFIG` lowers it -> `config.py`
[x] Security: refuse Basic auth over plain http to a remote host; loopback and an env override remain -> `config.py` `require_secure_transport`
[x] Correctness: a foreign vocabulary value defaults and reports instead of raising -> `model.py` `safe_task`
[x] Correctness: the local provider merges an incoming record with what is on disk — no more deleted Summary/Acceptance Criteria/kind, and loose prose survives -> `providers/local.py`
[x] Correctness: never overwrite a local `in_progress`/`blocked` from a provider that cannot express it -> `reconcile.py` `_reconciled_status`
[x] Correctness: a declared config section layers over the shipped defaults instead of replacing them -> `config.py`
[x] Correctness: migration rewrites `blocked-by:` prose to the id it minted, and reports what it could not resolve -> `migrate.py`
[x] Correctness: `publish` reports rows it skipped for having no id, and never claims agreement while skipping -> `reconcile.py`
[x] Correctness: minting is seeded with the ids already in the index, so it cannot collide -> `migrate.py`
[x] Correctness: approval gates external writes only; the offline provider is not blocked by a message about a tracker -> `providers/base.py` `WriteGate.authorize`
[x] Correctness: `allow_label_creation` actually creates the label through `gh label create`; AC-6 corrected -> `providers/github.py`, `specs/task-registry.md`
[x] Correctness: `migrate --apply` exits 1 when rows could not be read -> `task-registry.py`
[x] Correctness: a truncated provider read refuses to publish rather than duplicating -> `providers/github.py`, `providers/jira.py`, `reconcile.py`
[x] Correctness: `_link_dependencies` sees the tasks published this run, and skips links already recorded -> `reconcile.py`
[x] Correctness: `frontier` orders by dependency, reports cycles, and reports dependencies naming no task -> `reconcile.py` `_dependency_order`
[x] Correctness: an unbalanced metadata marker never eats the body — the innermost pair is the one replaced -> `model.py`
[x] Correctness: a title beginning with a dash is no longer trimmed -> `index.py`
[x] Design: URL and reference-label classification moves behind the provider registry -> `providers/base.py`, `providers/__init__.py`
[x] Design: row indentation is preserved on rewrite -> `index.py`, `reconcile.py`
[x] Design: the closed-plan marker is configurable and its absence is reported -> `migrate.py`, `config.py`
[x] Design: the spec lookback stops at its own heading block -> `migrate.py`
[x] Design: dead `Registry.backlog_index()` removed; `_note`/`limitations` pulled up to the base provider -> `reconcile.py`, `providers/base.py`
[x] Tests: the `gh` mock validates `--label` against `labels.json` and refuses a positional without `--`; the fake Jira site can redirect and echo auth
[x] Tests: weak assertions replaced — `missing-id` counted rather than pattern-excluded, idempotence proves the first apply changed something
[x] Tests: `tests/test-skill-parity.sh` skips git-ignored paths so build residue is not read as drift
[x] Tests: section 12 — one regression block per defect, each verified to fail without its fix

## Session Summary — 2026-08-29 [review remediation]
- Completed: 32 fixes across 8 security findings, 22 critic findings, and 1 self-found defect.
- Evidence: `bash tests/run.sh` green — 23 test files. `tests/test-task-registry.sh` grew
  202 -> 277 assertions. flake8 clean at the repo's existing style, ruff clean.
  24 mutation probes run: reverting each fix produces 1-7 failing assertions, so every
  fix has a test that bites. Migration dry-run against this repository: 60 rows, nothing
  written, exit 0.
- Two defects were found while writing the regression tests rather than by either gate:
  a malformed Jira base URL escaped as an unredacted `InvalidURL`, and pattern 1 of the
  redactor masked the word `Basic` while leaving the payload beside it.
- Carry-forward (unchanged): minted ids from long TDD row titles read poorly; a shorter
  minting strategy would be an improvement, and migration output is a human-edited
  proposal, so it stays cosmetic.

---

## Plan: pstack Verification Skill Integration
> Spec: specs/pstack-verification-skill-integration.md
> Upstream: cursor/plugins pstack @ 68836ddaf5697224520f1847d90cdb90ca8babaa

[x] TDD: `tests/test-verification-skill-integration.sh` rejects missing or invalid creator/maintainer frontmatter, required workflow sections, feature-map reference headings, unsafe process-name cleanup, and absent provenance -> add the focused red contract test, the full pstack MIT notice in `THIRD_PARTY_NOTICES.md`, and README source credit
[x] TDD: creator contract assertions require instructions that generate canonical `.agents/skills/verify-<app>/` output mirrored byte-identically to `.claude/skills/`, grounded Launch/Doctor/Drive/Evidence/Cleanup/Helpers sections, a declared surface/capability ceiling, a 3-5 entry indexed map, and creation-time proof whose evidence survives cleanup -> adapt `create-verification-skill` and its reference assets from the pinned upstream revision
[x] TDD: maintainer contract assertions require full mode's index/source/live coverage and exact `clean|changed|blocked` outcomes plus idempotent `--scope changed` reconciliation that consumes session intent/diff, edits only the verification skill on the active branch, skips internal-only changes, and never opens its own PR -> adapt `maintain-verification-skill`
[x] TDD: `tests/test-e2e-classifier.sh` fails when project-local resolution, ambiguity STOP, absent-skill fallback, or capability-ceiling enforcement is removed -> integrate exactly-one `verify-*` discovery into `/verify --scope e2e` without weakening the Chrome/Playwright/Lightpanda fail-closed classifier
[x] TDD: `tests/test-skill-invocation-chain.sh` fails unless both skill trees route user-facing changes from `/build` and `/wrap-up-session` through `/maintain-verification-skill --scope changed` before `/verify --scope e2e`, and the Stop hook remains free of maintenance invocation -> add the two idempotent lifecycle handoffs and backward-compatible no-skill recommendation
[x] TDD: documentation/distribution assertions require both skills and the two-speed update mechanism in README, CLAUDE.md, and the session-start banner while existing install/sync paths remain sufficient -> update only those discoverability surfaces and preserve canonical/compat parity
[x] TDD: `tests/test-upstream-drift.sh` uses temporary local Git repositories to cover schema validation, multiple registered sources, whole-repo and path-scoped clean/drift detection, unavailable refs/remotes, rewritten history, aggregate checking, silent success, and bounded failure evidence -> add `.github/upstreams.json` with the pinned pstack import, a stdlib-plus-Git `scripts/check-upstream-drift.py`, and a read-only weekly/manual `.github/workflows/check-upstream-drift.yml` that reports non-clean results without applying updates
[x] TDD: mutation probes make each load-bearing contract fail, including a registry baseline/path mutation; `bash tests/test-skill-parity.sh` and `bash tests/run.sh` pass with recorded counts -> run focused mutations, full validation, `/quality-gate`, and acceptance-criterion evidence review

Build evidence: 10/10 mutation probes rejected after tightening one false-green
heading assertion. Wrap-up review resolved all 13 findings and strengthened the
focused gates to 82 verification-integration assertions, 64 upstream-drift
assertions, and 51 parity assertions. Initial quality gate: APOSD GO.

## Session Summary — [2026-08-29] [2022b10..HEAD]
- Completed: 8 planned tasks
- Pending: 0
- Carry-forward: none; wrap-up review fixes completed 2026-08-30

---

## Plan: Living Spec Reconciliation During Wrap-Up
> Spec: specs/living-spec-reconciliation.md
> Branch: Joaovsales/wrap-u (Orca-managed worktree off master @ 907ac6d)
> Baseline: `bash tests/run.sh` green — 26 test files

[x] TDD: `tests/test-living-spec-reconciliation.sh` requires workflow-created specs to use valid `implementation_paths` frontmatter, factual `## Implementation Paths` prose, ordinary-bullet Acceptance Criteria, and one exact `> Spec: specs/<name>.md` plan association -> update `/plan`, `/brainstorm`, and `specs/README.md`
[x] TDD: change-set fixtures cover committed, staged, unstaged, added, modified, copied, renamed, and deleted paths while retaining both rename endpoints -> add a stdlib-only wrap-up reconciliation helper that captures one immutable pre-reconciliation snapshot
[x] TDD: path-matcher fixtures pin whole-path case-sensitive `*`, `?`, and `**` semantics and reject malformed frontmatter, absolute paths, traversal, and unsupported glob syntax with spec/value evidence -> implement metadata parsing, validation, and matching in the reconciliation helper
[x] TDD: candidate-discovery fixtures always include the completed plan's exact spec association, prefer metadata over legacy `## Files Likely Involved`, retain rename/deletion reasons, support overlapping specs, and deduplicate without losing reasons -> implement deterministic ordered discovery
[x] TDD: semantic reconciliation fixtures require exactly one `updated|unchanged|deferred` outcome per candidate for behavior change, unrelated shared-file change, and insufficient evidence without a keyword classifier -> add the evidence-reading and outcome protocol to `/wrap-up-session`
[x] TDD: updated legacy-spec fixtures add accurate metadata, replace prospective path prose, convert AC checkboxes to bullets, remove stale/change-log language, and preserve unrelated accurate content while unchanged legacy specs remain byte-identical -> add the legacy migration contract to reconciliation
[x] TDD: task-registry fixtures create, update, and reopen one `research` task keyed by `spec-reconciliation.<normalized-full-spec-path>` with required evidence, revision, criteria, and compact-index linkage -> add a provider-neutral idempotent reconciliation-task upsert
[x] TDD: deferred-publication fixtures use the configured external provider only when its existing write policy permits, otherwise persist one canonical local Markdown record and report publication pending without duplicate canonical bodies -> integrate local fallback orchestration through `/task-registry`
[x] TDD: invocation-order assertions place snapshot, task-register update, discovery, reconciliation, and deferral persistence before verification-map maintenance, security, review, and deterministic tests, with downstream failures blocking both code and spec commits -> integrate reconciliation into `/wrap-up-session`
[x] TDD: review/PR assertions pass every relevant spec and stripped AC list through `CLAUDE.md`, `project-template/CLAUDE.md`, and wrap-up review payloads, and link every deferred task in the PR while retaining the introduced-this-session boundary -> generalize downstream context from one spec to many
[x] TDD: summary/parity assertions cover zero-candidate and all-unchanged success, bounded candidate/updated/unchanged/deferred counts and paths, and byte-identical canonical/compatibility skill trees -> finish reporting, mirror `.agents/skills/**` changes to `.claude/skills/**`, and run the full suite

## Session Summary — 2026-09-02 [907ac6d..c000b04]
- Completed: 11 tasks (all of the Living Spec Reconciliation plan)
- Pending: 0
- Carry-forward: one `owner: human` design question from the adversarial critic —
  whether an `unchanged` reconciliation outcome should require evidence beyond
  naming the spec it compared. Answered in part (the report now lists candidate
  and unchanged paths, per the AC); the residual is a contract change to
  `specs/living-spec-reconciliation.md` and needs a human decision.
- Resolution: put to the user at the Step 7 gate and approved — the current
  contract stands. Shipped as c000b04, PR #88. The gate defect the finding
  exposed is filed as `review-gate.define-finding-resolution`.
- [ ] Define finding resolution per owner, and remove the owner carve-out from every gate <!-- task-id: review-gate.define-finding-resolution --> — The word "unresolved" is load-bearing in four commit gates and defined nowhere, so each gate re-derives it and two deri… ([review-gate.define-finding-resolution](tasks/details/review-gate.define-finding-resolution.md))
- [x] /sync is non-deterministic: retired-vs-project-specific is re-judged every run <!-- task-id: sync.deterministic-retirement --> — record the keep/retire decision as data (`.claude/sync-keep`) so `/sync` is reproducible instead of re-judged per run ([#89](https://github.com/Joaovsales/jplugin-agentic-development/issues/89))
- [ ] Collapse the seven-region syncable-path enumeration into script-owned data <!-- task-id: sync.syncable-paths-single-source --> — the list is retyped in seven regions across three files; deterministic retirement made it machine-read for the first time ([sync.syncable-paths-single-source](tasks/details/sync.syncable-paths-single-source.md))
- [ ] Extract the shared path-glob matcher out of spec-reconcile.py <!-- task-id: glob-matcher-shared-module --> — two scripts implement the same three-token whole-path glob semantics; they agree today, which is the dangerous state ([glob-matcher-shared-module](tasks/details/glob-matcher-shared-module.md))
- [ ] A syncable root retired upstream leaves permanent orphans <!-- task-id: sync.retired-root-orphans --> — retirement works within declared roots; removing a whole root from the doc block leaves the project's copy forever ([sync.retired-root-orphans](tasks/details/sync.retired-root-orphans.md))
- [ ] Bound the retirement blast radius before --apply deletes <!-- task-id: sync.retire-blast-radius-cap --> — the plan is printed but nothing acts on it; a cap bounds defects that inflate the set ([sync.retire-blast-radius-cap](tasks/details/sync.retire-blast-radius-cap.md))
- [ ] A root retired upstream turns a valid sync-keep into a hard failure <!-- task-id: sync.stale-root-blocks-retirement --> — a pattern naming a root the template dropped exits 1 and blocks every unrelated retirement ([sync.stale-root-blocks-retirement](tasks/details/sync.stale-root-blocks-retirement.md))
- [ ] Adjacent unbounded quantifiers make the glob matcher hang <!-- task-id: glob-matcher-redos --> — `**`/`*?` runs compile to catastrophic backtracking; fix belongs with the shared-matcher extraction ([glob-matcher-redos](tasks/details/glob-matcher-redos.md))
- [ ] Step 6.4 deletes after Step 6 already asked the user to commit <!-- task-id: sync.retirement-lands-after-commit --> — pre-existing ordering, amplified now the deletion set is computed rather than four fixed paths ([sync.retirement-lands-after-commit](tasks/details/sync.retirement-lands-after-commit.md))
- [x] Finalizing reviewers regenerates the lane block and discards its completion state — **obsolete: `finalize_route` deleted with `/route`** <!-- task-id: route.finalize-discards-lane-completion --> — a demotion re-renders the checklist from the playbook template, so every `[x]` reverts to `[ ]` at exactly the moment the record matters most ([route.finalize-discards-lane-completion](tasks/details/route.finalize-discards-lane-completion.md))
- [x] Bootstrap projects never remove the four legacy retired skills <!-- task-id: sync.bootstrap-skips-legacy-retirements --> — the only mechanism that deleted tdd/deslop/simplify/verify-e2e is gone; the one case the new design is strictly weaker ([sync.bootstrap-skips-legacy-retirements](tasks/details/sync.bootstrap-skips-legacy-retirements.md))
- [x] A root legitimately emptied upstream disables the whole retirement pass <!-- task-id: sync.emptied-root-blocks-retirement --> — assert_roots_present conflates a wrong source with a root emptied upstream ([sync.emptied-root-blocks-retirement](tasks/details/sync.emptied-root-blocks-retirement.md))
- [ ] The bootstrap candidate protects a generated skill file-by-file <!-- task-id: sync.candidate-emits-per-file-patterns --> — one exact rule per file, so anything added to a project-local skill is a fresh retire candidate ([sync.candidate-emits-per-file-patterns](tasks/details/sync.candidate-emits-per-file-patterns.md))


## Session Summary — 2026-09-04 [c3809a1..HEAD]
- Completed: issue #95 via `/debug`; corrected five documentation surfaces and added regression coverage.
- Pending: 0 tasks for issue #95.
- Carry-forward: none; the route radius prediction miss (declared scope overflowed, reviewer finalization ran before the runtime tripwire passed) was recorded in `tasks/route-decision.md`, which now carries the sync-retirement lane — see PR #96 for that record.

## Lane: gated-at-plan-and-pre-push

1. prelude: skip: not needed for this kind
2. /plan (auto-confirm: no) — spec + 12-task plan approved before any code
3. /build — 12/12 tasks, /quality-gate run on completion
4. route radius tripwire: finalize_route ran; recorded overflow — 4 paths outside declared scope (the spec, checkpoint, two task details). status: failed
5. /verify (evidence: tests) — 33/33 files, 2937 assertions; e2e walkthrough in tasks/e2e-log.md
6. reviewers: code-reviewer, security-reviewer — finalize_reviewers run: both completed, 0 unresolved, independently dispatched. Demoted on the tripwire, which had already failed (`critic` was also dispatched but is not in the decision's reviewer list, so it cannot be recorded there)
7. /wrap-up-session — user authorized the pre-push gate; pushed, PR #104 open, CI green

---

## Plan: Deterministic Retirement in /sync
> Spec: specs/sync-deterministic-retirement.md
> Task: sync.deterministic-retirement (#89) — routed gated-at-plan-and-pre-push
> Branch: Joaovsales/sync-is-non-deterministic-retired-vs-project-spe (worktree off master @ c3809a1)
> Baseline: `bash tests/run.sh` green before Task 1

[x] TDD: `tests/test-sync-retirement.sh` covers pattern parsing and validation — blank lines and `#` comments ignored; empty, absolute, `..`-traversing, backslash-separated, `[ab]`-globbed, and outside-every-syncable-root patterns each fail non-zero naming the offending pattern and its line, deleting nothing -> `.agents/skills/sync/scripts/sync-retire.py`: argparse CLI, `.claude/sync-keep` reader, pattern validator, `_pattern_to_regex`/`match_path` with `TODO(shortcut):` naming the spec-reconcile.py duplication
[x] TDD: syncable roots are parsed from the `## Syncable Paths` doc block — a fixture SKILL.md with an added root changes what is scanned, file roots (`CLAUDE.md`, `.claude/settings.json`) are excluded from retirement, a root absent from the project is empty rather than an error, and a root absent from the template is an error -> doc-block parser + root resolution
[x] TDD: `--from-ref` and `--from-dir` yield identical retirement sets for the same template content; supplying both or neither is a usage error (exit 2) -> template inventory via `git ls-tree -r --name-only` and via directory walk
[x] TDD: retirement set is project − template − allowlist; the default run lists every retire path in full (no truncation) and deletes nothing -> plan computation + report rendering
[x] TDD: `--apply` deletes exactly the retirement set, prunes emptied directories, prints the same full list before deleting, and leaves non-retired paths untouched -> apply step
[x] TDD: a path matched by `sync-keep` survives and is reported `kept: <path> (matched <pattern>)`; an empty `sync-keep` is distinct from an absent one and permits deletion -> allowlist wiring
[x] TDD: absent `.claude/sync-keep` retires nothing, reports `bootstrap: required` with every project-only path as a candidate, and under `--apply` writes `.claude/sync-keep.candidate` and never `.claude/sync-keep` -> bootstrap mode
      ↳ **amended on the user's call**: "retires nothing" left every bootstrap project keeping retired skills forever. Bootstrap now retires files that are byte-identical to something the template's history shows it shipped at that path, and holds everything else — customised, uncommitted, or same-name-different-file — as a candidate. Kept as an amendment rather than a rewrite: the original scope is what the earlier commits implement.
[x] TDD: two `--apply` runs against an unchanged template leave a byte-identical tree and the second reports zero retirements -> idempotency assertions over a tree hash
[x] TDD: two project branches with different project-only sets converge to the same harness path set against one template ref -> branch-independence fixture
[x] TDD: `.claude/sync-keep` appears in the § Syncable Paths never-sync list, the retirement pass is documented in the procedure, and it applies for options 1 and 2 but not 3 or 4 -> edit `.agents/skills/sync/SKILL.md`
[x] TDD: `tests/test-skill-parity.sh`, `tests/test-syncable-paths.sh`, `tests/test-skill-references.sh` and full `bash tests/run.sh` green -> byte-identical mirror of `.agents/skills/sync/**` into `.claude/skills/sync/**`
[x] Follow-ups filed as registry tasks + GitHub issues: (a) collapse the seven-region syncable-path enumeration into script-owned data; (b) extract the shared `match_path` glob matcher out of spec-reconcile.py -> `/task-registry upsert --apply` for each, then publish

## Session Summary — 2026-09-05 [c3809a1..101cdfc]
- Completed: deterministic retirement in `/sync` — all 12 planned tasks, plus two
  behaviour changes the user requested mid-session (bootstrap provenance; empty
  roots skipped rather than fatal).
- Review: 6 dispatched reviewers across two rounds this session. Round 2 found
  4 MUST-FIX (2 corroborated by both contexts) — all reproduced, fixed, and
  mutation-probed. 11 fixes total, every one pinned by an assertion that goes
  red when the fix is reverted.
- The load-bearing correction: bootstrap deleted on **path identity**, so a file
  the project authored at a colliding path — or a synced file it had edited, or
  one with uncommitted changes — was destroyed. Provenance is now content:
  the working-tree hash must match a blob the template actually shipped there.
- Tests: 33/33 files, 2911 → 315 assertions in the retirement suite alone.
- Pending: nothing carried forward from this plan.
- [ ] task-registry: provider-selection docs claim "no config = local + offline"; a GitHub remote actually selects github <!-- task-id: task-registry.provider-selection-docs-drift --> — Two documents state that a project without docs/task-tracking.md resolves to the offline local provider. The real order… ([#95](https://github.com/Joaovsales/jplugin-agentic-development/issues/95))

---

## Plan: Category Routines (specs/category-routines.md)

Detail lives in the spec (revision 3, internally reconciled). These rows are the
index.

- [x] Routine branch parser + formatter <!-- task-id: routines.branch-parser --> — TDD `tests/test-routine-branch.sh`: `parse_routine_branch` yields `(routine, issue)` for the four namespaced forms and `None` for `fix/2024-refactor`, `feature/2024-refactor`, `routine/fix/no-number`, `routine/fix/90`, `master`, `routine//90-x`; `format_routine_branch` round-trips every contract name -> `.agents/skills/wrap-up-session/scripts/routine_branch.py` + `.claude` parity copy (AC3, AC4, AC5)
- [x] Routine contract document <!-- task-id: routines.contract-doc --> — TDD `tests/test-routines-contract.sh` asserts four routines (three active, `build` marked deferred naming #97/#98), kind selectors, precedence chain, branch convention, and each active routine's mandatory step list with its non-skippable gates -> `.agents/skills/wrap-up-session/references/routines.md` + parity copy (AC8)
- [x] Selector vocabulary + claim label from configuration <!-- task-id: routines.selector-config --> — TDD: configured selector label absent upstream exits non-zero naming it; `tech-debt`/`documentation` resolve; claim label defaults to `in-progress` and an already-claimed issue is skipped -> extend the kind vocabulary and add a precedence + claim reader to task-registry config; update `templates/task-tracking.md` (AC12, concurrency, folded selector-vocabulary gap) (blocked-by: routines.contract-doc)
- [x] Wrap-up PR procedure convergence <!-- task-id: routines.wrap-up-pr --> — TDD `tests/test-routine-wrapup.sh`: PR creation described in exactly one place, Step 7 and Step 7.5 both reach it, `--draft` iff routine is `plan`, body carries `Closes #N` (`Refs #N` for `plan`), branch outside `routine/` keeps today's behavior -> `.agents/skills/wrap-up-session/SKILL.md` + parity copy (AC6, AC7) (blocked-by: routines.branch-parser)
- [x] Step ledger in todo.md and PR body <!-- task-id: routines.step-ledger --> — TDD: an executed step list with skipped rows and `skip: <reason>` appears in both sinks; silent omission fails the test -> wrap-up PR procedure + contract doc (AC9) (blocked-by: routines.wrap-up-pr)
- [x] Delete /route and its assertions <!-- task-id: routines.route-deletion --> — TDD: replace the three `/route` presence assertions in `tests/test-doc-conventions.sh`, drop `skills/route/SKILL.md` from `DISPATCH_SITE_FILES` in `tests/test-review-context.sh`, replace the `route_issue.py` assertion in `tests/test-skill-invocation-chain.sh`; coupling guard passes unmodified -> delete both route skill trees, `user-prompt-route.sh`, its `UserPromptSubmit` entry, the session-start banner line, `tests/test-route-{decision,hook,skill}.sh`, `specs/issue-lane-routing.md` (AC1, AC2, AC11)
- [x] Rewire /auto-improve Phases 3, 4, 5 <!-- task-id: routines.auto-improve-rewire --> — TDD: no phase names a routing engine or "materialized lane"; Phase 4 names its reviewer set directly and carries all seven Review Dispatch Contract items; one PR per run preserved -> `.agents/skills/auto-improve/SKILL.md` + parity copy (AC10) (blocked-by: routines.route-deletion)
- [x] Reconcile two learning-store documents <!-- task-id: routines.learning-reconcile --> — cite the routine contract instead of deleted paths -> `tasks/solutions/architecture/hard-gate-on-tasks-todo-md.md`, `tasks/solutions/patterns/consume-structured-records-before-rendering-human-summaries.md` (AC13) (blocked-by: routines.route-deletion)
- [x] Skill tables + full suite <!-- task-id: routines.tables-and-suite --> — no `/route` row in the `CLAUDE.md` or `README.md` skill tables; `bash tests/run.sh` green (AC14) (blocked-by: routines.auto-improve-rewire)

## Session Summary — 2026-09-05 c3809a1..HEAD (sha range closes at commit)
- Completed: 9 tasks — the whole Category Routines plan except the deferred `build` routine
- Pending: 1 in this plan (`routines.build-routine`, tracked as #98, blocked on #97)
- Branch: `analysis/simplify-routing`, outside the `routine/` namespace — so no routine
  step ledger applies to this session, per the contract's opt-in-by-shape rule
- Carry-forward: `build` needs #97's `blockedBy` provider capability first.
- Wrap-up review (4 dispatched passes) found 6 MUST-FIX, all fixed: the linked-PR
  exclusion failed *open* on a degraded `gh`; the claim label escaped the upstream
  vocabulary check; `known_labels()` conflated "unsupported" with "failed"; a
  backtick in `test-routine-step-ledger.sh` ran `tasks/todo.md` as a command
  instead of matching it; the AC12 vocabulary check lived only in `selectors`,
  which nothing invokes; and the claim label was read but never written.
- Shipped in response: `task-registry claim`, the contract's missing write. Both
  spec claims found unsound are now corrected in specs/category-routines.md, which
  was also migrated to `implementation_paths` frontmatter (Step 3.2).
- Skipped, deliberately (3 SHOULD-FIX, all needing a routine host that does not yet
  exist): `/auto-improve` does not run the routine spine; `select` emits prose with
  no machine-readable form; no assertion pins that categorization lives only in the
  contract. All three belong with #98.

## Deferred — tracked externally, not part of this build

Not executed by `/build`. Listed so the frontier shows the real dependency graph.

- [ ] task-registry: github provider reports native_hierarchy/native_dependencies false, but gh now exposes parent, subIssues, blockedBy and blocking <!-- task-id: task-registry.github-native-hierarchy-and-dependencies --> — The github provider hardcodes native_hierarchy=False and native_dependencies=False, so link_parent and add_dependency d… ([#97](https://github.com/Joaovsales/jplugin-agentic-development/issues/97))
- [ ] routines: implement the `build` routine (deferred from the first category-routines PR) <!-- task-id: routines.build-routine --> — specs/category-routines.md defines four routines. Three (plan, fix, improve) ship in the first PR. `build` is deferred… ([#98](https://github.com/Joaovsales/jplugin-agentic-development/issues/98)) (blocked-by: task-registry.github-native-hierarchy-and-dependencies)

## Session Summary — 2026-09-06 [fb41c7a..18ac574]
- Completed: 0 planned tasks — `/debug 82` session, no todo plan; fix shipped on
  branch `Joaovsales/task-tracking-config-a-pointer-to-a-missing-file`
- Pending: 0 active; 2 deferred externally (#97, #98) unchanged
- Carry-forward: none from this session
- [x] route/debug: bug lanes should enter TDD directly after root-cause confirmation <!-- task-id: route.debug-bug-lane-plan-gate --> — resolved by PR #105: `/route` was deleted and the `fix` routine now runs `/debug` directly into `/build`/TDD ([#107](https://github.com/Joaovsales/jplugin-agentic-development/issues/107))

## Session Summary — 2026-09-07 [bbef230..7aedccb]
- Completed: 1 bug fix — issue #90 preserves complete legacy-row detail and clean
  provider titles through publication and canonical rewrite.
- Pending: 0 tasks from this session; issue #107 was closed as superseded by PR #105.
- Carry-forward: pre-existing task-registry reconciliation findings remain outside
  this session's scope.

## Session Summary — 2026-09-07 [d1b4b14..db07dcd]
- Completed: 13/13 plan tasks for specs/sweep-routines.md plus the wrap-up row;
  rebased onto #110 before push (register conflicts only)
- Pending: 0 active; 2 deferred externally (#97, #98) unchanged
- Carry-forward: `/plan` has no issue-reference intake (prompts hand it
  `task-registry show` output by hand); follow-up scope call for a human

---

## Plan: Phase A — the `workflow` command (specs/workflow-routing.md)

> Spec: `specs/workflow-routing.md` (R2, R3, R6). Handover: `tasks/handover-workflow-routing.md` — **read it first.**
> **Gate: satisfied.** #82 merged as PR #109 (`bbef230`, 2026-09-07). This branch is off `master` at that commit.
> Phase B (Cut 1) and Phase C (Cut 2) are deliberately **not** rows here — one phase per `/build`, one PR per phase, because the spec's rollback story requires each cut to be a single revertable commit. Their rows live in the handover, §§ 7–8.

- [x] TDD: `tests/test-routine-skills.sh` — a config with no `[routines.skills]` yields the shipped default chain for each of `plan`/`fix`/`improve`/`build`; a chain naming a skill absent from disk is refused naming the skill (AC4); a chain whose last element is not `/wrap-up-session` is refused (AC5); an override supplying one chain replaces all of them rather than merging per key (AC8); a routine carrying a selector but no chain is refused naming the routine (AC9) -> `registry/config.py`: `DEFAULT_ROUTINE_SKILLS` beside `DEFAULT_KIND_PRECEDENCE`, a `routine_skills` field on `Config`, its reader, and three validators beside the existing selector validators <!-- task-id: routines.skill-chains -->
- [x] TDD: `tests/test-routine-selectors.sh` gains a `workflow` block asserting all six outcomes of spec § 3 are distinguishable in **both** stdout and exit code — routine found, resolves to deferred `build`, no kind label, claim label present (names the claimant), unknown reference (exit 1), config or upstream-label fault (exit 2); `workflow` takes exactly one required argument (AC13) -> `task-registry.py`: `workflow` subcommand + `_workflow()` over the existing `select_routine()` (`routines.py:49`), which today collapses five of these into one `None` (AC1, AC2) <!-- task-id: routines.workflow-command --> (blocked-by: routines.skill-chains)
- [x] TDD: `select --routine <name>` orders candidates by `(priority rank: now < next < unset, then ascending issue number)`; a shuffled provider response yields the same head; two runs on an unchanged backlog return the same issue (AC3) -> `registry/model.py` `by_priority` — today it tie-breaks on `task.id`, a title-derived slug (`model.py:305`, `fallback_id=""` at `github.py:262`), **not** the issue number; change the key and amend spec § *Ordering* + AC3 in the same commit. Both callers (`routines.py:105`, `reconcile.py`) change together <!-- task-id: routines.total-order --> <!-- see handover § 5 -->
- [x] TDD: `doctor` reports this project's configured path rather than `configuration: none`; `.claude/project.md` carries the declaration and `/sync`'s syncable-paths block does not cover it; `CLAUDE.md` emits no bare parseable pointer (AC7's project half, AC12) -> create `docs/task-tracking.md` from `.agents/skills/task-registry/templates/task-tracking.md` with a `[routines.skills]` section, and declare it in `.claude/project.md`. **The engine half — declared-but-missing refused loudly — belongs to #82's worktree. If that agent already did this half, drop this task and say so** <!-- task-id: routines.project-config --> (blocked-by: routines.skill-chains)
- [x] TDD: `tests/test-routine-wrapup.sh` — a **scheduled** run whose branch has no PR at completion reports it loudly and exits non-zero; an unattended run producing no PR is never silent (AC11). Do not assert that every session ends in a PR: `/wrap-up-session` has six documented no-PR exits and the spec restates R4 as "attempts a PR, and says so loudly when it fails" -> `.agents/skills/wrap-up-session/SKILL.md` terminal assertion (`gh pr view` on the branch) + parity copy <!-- task-id: routines.pr-assertion --> (blocked-by: routines.workflow-command)
- [x] TDD: assertions pinning the two ACs that are **already shipped** — AC6 (a workflow label absent upstream is refused naming it, `task-registry.py:436` `_selector_upstream_check`) and AC10 (`claim` without `--apply` writes nothing and says so; idempotent; refuses an issue claimed by another routine). Verify, do not reimplement. Every new assertion in this plan must be falsifiable by mutation — break it, watch it go red, restore -> no new implementation <!-- task-id: routines.pin-shipped-acs --> (blocked-by: routines.workflow-command)
- [x] TDD: `tests/test-skill-parity.sh` green (AC15); `bash tests/run.sh` fully green -> byte-identical copies of every edited `.agents/skills/**` file into `.claude/skills/**` <!-- task-id: routines.parity-suite --> (blocked-by: routines.pr-assertion)

## Session Summary — 2026-09-07 [40f6b5e..15a6c29] Phase A complete (specs/workflow-routing.md), base bbef230
- Completed: 7 of 7 Phase A rows. Branch `feat/workflow-routing-phase-a` off `bbef230`.
- Gate: #82 merged as PR #109 before any Phase A work began, per the handover's Step 0.
- Delivered: `task-registry workflow <ref>` (R2, the only real gap), `[routines.skills]`
  configuration layer, issue-number tie-break, this project's `docs/task-tracking.md`,
  and wrap-up Step 8.5.
- Phase A owns AC1-AC13 and AC15; all have falsifiable assertions. AC14 and AC16
  belong to Phase B/C.
- Suite: 37 files green. Every new gate verified falsifiable by mutation; four
  assertions that could not fail were found and narrowed rather than kept.
- Next: Phase B (Cut 1) — rows in `tasks/handover-workflow-routing.md` § 7. Do not
  start it on this branch; one phase per `/build`, one PR per phase.

## Session Summary — 2026-09-07 [15a6c29..31edf29] Phase A review fixes
- Applied the four dispatched review passes: 7 MUST-FIX and 16 SHOULD-FIX, none skipped.
- `workflow` rewritten to resolve through `provider.resolve_reference` +
  `get_task`. That one change closed four defects: `workflow '#11'` refusing a
  live issue, the 500-issue page-limit blind spot, a closed issue routed as
  runnable, and a tracker outage exiting on the code a scheduler pages on.
- Two previously-green assertion sets were reproduced as vacuous and rebuilt: the
  AC4 traversal guard (the bait file now exists, so refusing and traversing
  diverge) and the wrap-up early-exit routing (derived from Step 8.5's own table).
- `AGENTS.md` had no task-tracking pointer while `.claude/project.md` claimed it
  did — this repository was loading defaults on Pi. Both halves now pinned.
- Suite: 39 files green. Every new guard mutation-tested red-then-restored.
- Carry-forward: four `owner: human` findings recorded in
  `tasks/handover-workflow-routing.md` § 11, led by AC2 being unsatisfiable as
  worded against spec § 3's own table.
- Next: Phase B (Cut 1), handover § 7 — which now carries what Phase A changed
  for it, including an eleventh `Registry` caller Cut 2's table does not list.

## Plan: Phase B — Cut 1, the two dead modules (`specs/workflow-routing.md`, handover § 7)

> Base `f6bb43c` (Phase A, PR #111 merged). Branch `feat/workflow-routing-phase-b`.
> **Ships as one commit** — the spec's rollback story requires Cut 1 to be a single
> `git revert`. No interleaved changes.
> Caller lists below were regenerated with grep on this branch (trap 1); the handover's
> § 7 row named three doc files and the live surface is seventeen.

- [x] TDD: `tests/test-task-registry.sh` — `--provider jira` is refused naming the available providers; `PROVIDERS` is `("github","local")`; a Jira-shaped URL classifies as `local` via `FALLBACK_PROVIDER` rather than a Jira adapter; sections 4/5/8 and the `:1823` regression block retire with their subject -> delete `registry/providers/jira.py` (437) and `tests/fixtures/task-registry/fake-jira.py`; drop `JiraProvider` from `providers/__init__.py` (`PROVIDER_CLASSES`, import, `__all__`) <!-- task-id: cut1.jira-module -->
- [x] TDD: `load_config` on a `[jira.issuetype]`/`[jira.priority]` section leaves no `jira_*` attribute on `Config`; `JIRA_BASE_URL`/`JIRA_EMAIL`/`JIRA_API_TOKEN` are not read; `redactor_for` still scrubs a generic `token=...` via `_PATTERNS` with no configured secret -> `registry/config.py`: remove `DEFAULT_JIRA_ISSUE_TYPES`, `DEFAULT_JIRA_PRIORITIES`, the five `jira_*` `Config` fields, their readers (`:402`, `:453`, `:472`), `Secret`, `is_secure_transport`, `INSECURE_TRANSPORT_ENV` and the insecure-transport guard; `registry/redaction.py`: `redactor_for` keeps its two callers (`github.py:85`, `task-registry.py:193`) and returns `Redactor([])`, `_url_credentials` retires with the only config field that fed it; `registry/__init__.py` drops `Secret` <!-- task-id: cut1.jira-config --> (blocked-by: cut1.jira-module)
- [x] TDD: `grep -rni jira` over `CLAUDE.md README.md .agents .claude tests specs` returns only Phase-B provenance lines; `tests/test-doc-conventions.sh:374`'s "Jira is never selected implicitly" assertion retires with the sentence it pins -> provider vocabulary becomes `github`/`local` in `CLAUDE.md:420,439,444,478`, `README.md:291`, `task-registry/SKILL.md` (frontmatter `description`, `:142`, `:206`, `:211`), `references/configuration.md`, `templates/task-tracking.md` (`[jira.issuetype]`, `[jira.priority]`), `.claude/hooks/session-start.sh:418`, and the four boundary-prose sites that name Jira as the tracker workflow code must not call directly (`wrap-up-session/SKILL.md:223,604`, `verify/SKILL.md:212`, `build/SKILL.md:173`, `wrap-up-session/references/routines.md:158`) — the boundary argument survives, the dead provider name does not <!-- task-id: cut1.jira-docs --> (blocked-by: cut1.jira-config)
- [x] TDD: `task-registry migrate` exits non-zero as an unknown command; `scripts/migrate-task-registry.py` mints stable ids on the same ascii_video_pipeline-shaped fixture section 10 uses, imports nothing from the skill, and still runs with `registry/index.py` and `registry/reconcile.py` absent (the Cut 2 precondition); `reconcile`'s `missing-id` text names a path that exists on disk -> delete `registry/migrate.py` (437), its `migrate` subcommand in `task-registry.py`, `references/migration.md`, and the `apply_migration`/`plan_migration` exports in `registry/__init__.py`; ship the self-contained one-shot under `scripts/` (precedent: `scripts/migrate-learning-store.py`) vendoring the slice it needs — index row parse/replace, `slugify_id`, `TERMINAL_STATUSES`, `_scan_specs`; **repoint section 10's assertions at the one-shot rather than deleting them**, so the remedy keeps a falsifiable test <!-- task-id: cut1.migrate-oneshot --> (blocked-by: cut1.jira-docs)
- [x] TDD: `SKILL.md:207` and `references/progressive-disclosure.md:48` name the one-shot's real path, not `migrate`; `references/configuration.md:258`'s `missing-id` remedy resolves to a shipped file; no `references/migration.md` link dangles in `tests/test-skill-references.sh` -> the `migrate` documentation surface, repointed rather than dropped (trap 6: never delete it silently) <!-- task-id: cut1.migrate-docs --> (blocked-by: cut1.migrate-oneshot)
- [x] TDD: `tests/test-skill-parity.sh` green — `.agents/` and `.claude/` byte-identical (AC15); `bash tests/run.sh </dev/null` fully green; AC16 recorded as a **measured delta** against this branch's base rather than the spec's stale absolute (see the ambiguity below) -> parity copies of every edited `.agents/skills/**` file; amend spec § *Honest accounting* + AC16 in this same commit so the spec never states a number the tree contradicts <!-- task-id: cut1.parity-suite --> (blocked-by: cut1.migrate-docs)

## Session Summary — 2026-09-07 [f6bb43c..HEAD] Phase B / Cut 1 complete (specs/workflow-routing.md)
- Completed: 6 of 6 Phase B rows. Branch `feat/workflow-routing-phase-b` off `f6bb43c` (PR #111).
- Deleted: `providers/jira.py` (437), `registry/migrate.py` (437),
  `references/migration.md`, `tests/fixtures/task-registry/fake-jira.py`, and the
  configuration the Jira adapter orphaned — `DEFAULT_JIRA_*`, five `Config`
  fields, `Secret`, `is_secure_transport`/`INSECURE_TRANSPORT_ENV`,
  `_url_credentials`. 991 lines off the scripts tree (5,539 -> 4,548).
- Shipped: `scripts/migrate-task-registry.py`, a self-contained one-shot (689 LOC)
  replacing `task-registry migrate`. It imports nothing from the skill — pinned by
  an assertion — because Cut 2 deletes the `index.py` and `reconcile.py` it used
  to read through. Test section 10 was repointed at it rather than deleted, so the
  `missing-id` remedy keeps a falsifiable test instead of only a mention.
- The Jira sweep ran to 17 files, not the 3 the handover listed (trap 1 again).
- Every new guard mutation-tested red-then-restored. One assertion set was found
  vacuous mid-run (`--provider jira` pinned `PROVIDER_CLASSES`, never
  `config.PROVIDERS`) and a config-file assertion was added to cover the path a
  downstream project actually hits.
- Suite: 37 files green. `.agents`/`.claude` byte-identical (AC15).
- Next: Phase C (Cut 2), handover § 8. Regenerate the caller list — `workflow`,
  `select` and `claim` are callers the § 8 table predates.

## Plan: Phase C — Cut 2, the todo.md sync engine (specs/workflow-routing.md)

> Branch `feat/workflow-routing-phase-c` off `6c5fe6f` (Phase B / PR #113).
> Ships as **one commit**: the spec's rollback story requires the module deletions
> and their caller repoints to revert together.
> Caller list below was **regenerated by grep** (trap 1), not taken from handover § 8.

- [x] TDD: `show` survives with its local half — `task-registry show <id>` renders an index-row-only task (no external ref) and a provider-only task, on both providers; `grep -n 'from .index\|from .reconcile' registry/*.py task-registry.py` names only the new home -> rehome the surviving read surface (`Registry` + `show` + `_render_detail` + the `index.py` row **parser**) into a module Cut 2 does not delete; `reconcile.py`, `index.py`, `upsert.py` then go whole. See decision **D1** below <!-- task-id: cut2.rehome-show -->
- [x] TDD: `for c in reconcile publish pull frontier; do` each exits non-zero as an unknown command; `registry/__init__.py` exports no `Registry`/`Report` from a deleted module; `python3 task-registry.py --help` lists only the surviving commands -> delete `registry/reconcile.py` (797), `registry/index.py` (394), the `publish`/`pull`/`frontier` dispatch entries in `task-registry.py:262-269`, and `_dependency_order`/`_cycles` <!-- task-id: cut2.delete-modules --> (blocked-by: cut2.rehome-show)
- [x] TDD: the wrap-up debt ledger's remedy resolves to a command that exists — `session-start.sh` banner + `tests/test-pre-push-gate.sh:227` + `specs/wrap-up-gate-and-tdd-fold.md:173` (a **shipped AC**) agree with the shipped CLI; `wrap-up-session/SKILL.md:226`'s deferred-work recorder still runs -> resolve decision **D2** below on `upsert.py`, then repoint every surface in this same commit <!-- task-id: cut2.debt-remedy --> (blocked-by: cut2.rehome-show)
- [x] TDD: `grep -rn` over `.agents .claude tests specs CLAUDE.md README.md docs` finds no live `reconcile`/`publish`/`pull`/`frontier` task-registry invocation (AC14) -> repoint the regenerated caller list: `plan/SKILL.md:195,200`, `wrap-up-session/SKILL.md:81,85`, `task-registry/SKILL.md` (18 refs incl. frontmatter `argument-hint:4`, the command table `:59-64`, `:43-52`, `:173,177,184,217`), `references/progressive-disclosure.md` (4 refs), `CLAUDE.md:480`, `session-start.sh:214,418` <!-- task-id: cut2.repoint-callers --> (blocked-by: cut2.delete-modules)
- [x] TDD: no living spec asserts a deleted command — `/wrap-up-session`'s spec reconciliation (`b157369`) fires **actively** on these, so they are amended in the cut commit, not after -> `specs/task-registry.md`: **AC-18 (`frontier`)** at `:188`, the command table `:78-83`, and `:52,118,122,129,138,173,190,201`; `specs/workflow-routing.md`: AC14/AC16 + § *Honest accounting* per D1's measured delta; `specs/wrap-up-gate-and-tdd-fold.md:99,173` per D2 <!-- task-id: cut2.spec-amendments --> (blocked-by: cut2.repoint-callers)
- [x] TDD: every retired assertion is retired **with the behavior it pinned**, never silenced — `tests/test-task-registry.sh` § 9 (reconcile/frontier/progressive-disclosure, `:1058-1205`), the publish blocks (`:908-1052`, `:1814`, `:1895-1969`), the CLI sweep `:1493` (trims to `doctor`), `:2002,2041` frontier; `tests/test-routine-selectors.sh:456`; `tests/test-skill-invocation-chain.sh:146,152` (wrap-up→`reconcile` chain); `tests/test-pre-push-gate.sh:227` -> retire or repoint each; **`scripts/migrate-task-registry.py` must still run** — § 10's "imports nothing from the skill" assertion going red means the fix is in the script, never in the assertion <!-- task-id: cut2.test-retirement --> (blocked-by: cut2.spec-amendments)
- [x] TDD: `tests/test-skill-parity.sh` green (AC15); `tests/test-syncable-paths.sh` green (no `SKILL.md` names a `scripts/…` path — use the `<template-clone>/scripts/…` prefix); `bash tests/run.sh </dev/null` fully green against the 37-file / 3362-assertion baseline -> parity copies of every edited `.agents/skills/**` file into `.claude/skills/**`; record AC16 as a measured delta against `6c5fe6f` <!-- task-id: cut2.parity-suite --> (blocked-by: cut2.test-retirement)

### Decisions this plan needs before it builds

**D1 — `show` keeps a local half, so `index.py` cannot go whole.**
Handover § 8 states every surviving command "uses only those three attributes and
none of the methods." Regenerated evidence says otherwise: `show` is a `Registry`
method (`reconcile.py:587`) that calls `self.local_index()` (`:141` → `index.py`),
`_resolve_task`, and `_render_detail`. `index.py`'s write half is only **71 LOC**;
its read/parse half is **~320**.
- (a) **Recommended** — rehome `Registry` + `show` + the row parser into a module
  the cut does not touch, then delete all three files whole. Keeps the cut boundary
  at module ownership, which is what "one revertable commit" is built on.
- (b) Keep `reconcile.py`/`index.py` as files, delete only the sync methods.
  Smaller diff; both files keep names that no longer describe them.
- (c) Make `show` provider-only and delete `index.py` whole. Only option that hits
  AC16's literal 1,395, but drops detail for a row never published.
Independent corroboration for keeping the parser: the spec's own #90 row calls
`_split_title_summary` (`index.py:127`) a function that "runs on every row parse"
and marks #90 **not affected** by this work — which only holds if the parser survives.
**Consequence either way:** AC16's "a further 1,395" becomes ~**1,075**. AC16 already
prefers measured deltas over absolutes, so this is an amendment, not a miss.

**D2 — deleting `upsert` leaves the repo with no task-creation command.**
Cut 2 as specced deletes `upsert.py` (204). But `upsert` is not a todo.md *mirror* —
it is runtime task creation, and two surfaces depend on it existing:
- `specs/wrap-up-gate-and-tdd-fold.md:173` is a **shipped, checked AC** requiring
  `session-start.sh` to print the filing invocation, pinned by
  `tests/test-pre-push-gate.sh:227`.
- `wrap-up-session/SKILL.md:226` records deferred spec-reconciliation work with it.
- (a) **Recommended** — keep `upsert`, delete only its index-sync side effect
  (`from .index import load_index, render_row`, `_sync_index`). The mirror dies; the
  create-one-task capability stays.
- (b) Delete it and repoint both surfaces at `gh issue create` — but that puts a
  tracker call in a hook banner and in wrap-up prose, crossing the "workflow code
  never calls the tracker itself" boundary `SKILL.md:222` states.
- (c) Delete it and retire the debt-ledger remedy, amending the other spec's AC.

## Session Summary — 2026-09-08 [6c5fe6f..314f007] Phase C / Cut 2 complete (specs/workflow-routing.md)
- Completed: 7 of 7 Phase C rows. Branch `feat/workflow-routing-phase-c` off `6c5fe6f` (PR #113).
- Deleted: `registry/reconcile.py` (797) and with it the `reconcile`, `publish`,
  `pull` and `frontier` commands and the local `_dependency_order`/`_cycles`
  topological solver. 591 lines off the scripts tree (4,562 -> 3,971).
- Added: `registry/detail.py` (199) — reconcile.py's surviving half, so `show`
  keeps working after the module it lived in went away.
- **Cut 2 came in at 591, not the projected 1,395**, and that is the session's
  main finding. `index.py` and `upsert.py` were both slated for deletion; both
  have a reader that survives the cut. `show` resolves against the local index,
  and `upsert._published_ref` reads the link row `_sync_index` writes — the only
  memory of a GitHub publication, because `providers/local.py:86,93` overwrites
  `external` with its own local ref. Deleting the write while keeping the read
  would have re-opened the duplicate-issue bug the read exists to prevent.
- Trap 1 paid a third time: the spec's caller table listed 10 callers, every line
  number had moved, and it missed four surfaces — including a **shipped AC** in
  `specs/wrap-up-gate-and-tdd-fold.md:173` (pinned live by
  `tests/test-pre-push-gate.sh:227`) requiring the debt banner to name a command
  Cut 2 deletes. The banner now names `upsert`.
- Resolved during the APOSD gate (was recorded here as an accepted consequence):
  `index.py`'s `problems` list briefly had no reader once `reconcile` was gone, so
  a malformed row reached no CLI surface. `load_index_strict` + `IndexUnreadable`
  (`index.py:369,373`) restored it — every command that resolves by id or rewrites
  a row now refuses and renders the failing rows, while `doctor` keeps the
  permissive `load_index`. This also closes a duplicate-append that reproduces on
  base `6c5fe6f`, i.e. pre-dates the cut.
- Suite: 37 files green, 3340 assertions total; 318 in the registry suite (was 307 — ~200
  retired with their commands, the survivors repointed rather than deleted).
- Every new guard mutation-probed red-then-restored. One probe came back green:
  `assert_contains "$gh_degraded" "degraded"` matched the limitation's own text
  ("reads degraded to local-only") with the `degraded:` header deleted. Rescoped to
  the block and re-probed red (`tests/test-task-registry.sh:1924`).
- Next: `/wrap-up-session`. Downstream re-scoping (#97, #93, #98) per handover § 9.

### Review round — 4 dispatched passes (2026-09-08)

All four passes independently found the same defect: `upsert --apply` reached the
provider **before** the strict index load, so on the GitHub path a malformed
`tasks/todo.md` let the issue be created and only then refused — an orphaned
upstream issue, reported to the operator as a failure. AC-19 says "before any
provider write"; it was not delivered on the only path that writes. Fixed by
hoisting one `load_index_strict` above `provider.discover()`, which also makes
the dry run refuse identically.

Pass 4 found a second one nobody else did: `tests/test-task-registry.sh:1690`
still invoked the deleted `frontier`, so argparse exited 2, the suite has no
`set -e`, and `assert_not_contains` passed on the error text. A green assertion
proving nothing — the exact failure closed task 6 claims to have prevented.

Pass 3 mutation-proved two more surfaces had lost their only guard when the
`publish` assertions were retired: the legacy-row publish diagnostics, and
`Report.exit_code` / the `failures:` render / `offline_reads = fail`.

Corrected while fixing: `show` was made permissive again. It writes nothing, so
refusing there denied every task over one unrelated bad row — and left no command
able to diagnose the file, because `doctor` never reads the index. The
`load_index_strict` docstring had justified the permissive variant by naming a
reader that did not exist. The code now matches the comment rather than the
reverse.

- Suite: 37 files, 3340 assertions, green. 9 mutation probes this round, all red
  then restored.
- Deferred, reported not applied: `backlog_path` and `dependency_strategy` are
  orphaned config knobs, but were already orphaned before this cut — out of scope
  under the orphan rule. `spec_dir` *was* orphaned by this cut and was removed.
- [ ] Preserve published issue references across local-pending upserts <!-- task-id: task-registry-local-pending-upsert-shadows-published-reference --> — When an approval-gated upsert falls back to the local provider for a task already linked to GitHub, the local provider… ([#117](https://github.com/Joaovsales/jplugin-agentic-development/issues/117))

## Session Summary — 2026-09-08 [2bde026..2bde026]
- Completed: create-verification-skill invocation — mirrored verify-task-registry, three feature maps, live local CLI walkthrough and durable evidence.
- Pending: no remaining work for the requested skill creation; GitHub, installation, and full agent routines remain outside verified coverage; derived source/spec entry points passed during wrap-up.
- Carry-forward: use /maintain-verification-skill --scope changed after changes to mapped CLI behavior.

## Session Summary — 2026-09-09 [9017248..3ed5bcb]
- Completed: 5 tasks (#99, #100, #101, #102, #103 — Git bootstrap via `git scaffold`, bounded verifier waves)
- Pending: 0 tasks from this plan
- Carry-forward: `tests/test-task-registry.sh` "Doctor: the refused relaxation is visible to the user" fails on untouched `master` too — pre-existing, not addressed here

## Session Summary — 2026-09-09 [9017248..ca8142d]
- Completed: all four memory-maintenance history-count tasks. Hook and mirrored
  skill recognize canonical and alternate history headings; added boundary and
  pattern-parity regressions.
- Verification: 38 files / 3,589 assertions pass with the inherited
  TASK_REGISTRY_TRUSTED_CONFIG override cleared for tests. Nine live-hook cases,
  four mutation probes, five dispatched review passes; zero findings.
- Pending: none for this fix. Catch-up and duplicate-sweep prevention remain
  outside the approved heading-recognition scope.
- Carry-forward: specs/memory-maintain-history-count.md; diagnosis in
  tasks/solutions/bugs/memory-maintain-history-heading-drift.md;
  walkthrough in tasks/e2e-log.md.

## Plan: /system-design-planning — upstream architecture review skill
> Spec: specs/system-design-planning.md
> Requested 2026-09-11; skill authored for human review of the SKILL.md itself (the plan gate was the review of the delivered skill, not a pre-approval)

[x] Author `.agents/skills/system-design-planning/SKILL.md` -> iron law, when-to-use bar, 9-step process (intake via task-registry show, read-only recon, spec in fixed order, self-review, conditional critic, render, human gate, upsert per slice, /build handoff)
[x] Author `references/review-card.md`, `templates/architecture-spec-template.md`, `templates/content-model.json` -> review card in dependency order; spec skeleton; renderable content model
[x] Copy to `.claude/skills/system-design-planning/` -> byte-identical parity
[x] Register in `CLAUDE.md` (table + Spec First bullet), `README.md`, `.claude/hooks/session-start.sh`
[x] Pin the contract in `tests/test-doc-conventions.sh` (tokens, section order, iron law, registration, live render of the template) and `tests/test-skill-invocation-chain.sh` (task-registry, visual-render.py, /build handoffs)

## Session Summary — 2026-09-11 [bf58555..HEAD]
- Completed: 5 tasks — the /system-design-planning skill (SKILL.md, review card, spec template, content model), its spec, registration in CLAUDE.md/README/session-start, static pins in test-doc-conventions and test-skill-invocation-chain, byte-identical .claude copy. Plus: one worked example run of the skill against its own TODO(shortcut) → specs/upsert-depends-on.md + .plan.html (dispatched critic: 0 MUST-FIX, 9 SHOULD-FIX, 5 NITPICK, all folded in); tests/test-tdd-retirement.sh now excludes .claude/worktrees.
- Pending: filing the three upsert-depends-on slices waits for the reviewer's "approved" on the rendered document (D2 open: refuse or report a dangling dependency id).
- Carry-forward: /system-design-planning Step 8 keeps its TODO(shortcut) until specs/upsert-depends-on.md is built; 31 stale worktrees removed, the live bulk-read-gate worktree kept.

## Plan: /tidy — harness hygiene skill
> Spec: specs/tidy-skill.md
> Branch: feat/tidy-skill off origin/master d6c5e5b — built in the shared clone on feat/system-design-planning (whose PR #125 had already merged), moved to its own worktree at wrap-up
> Base: e7ab8fa. Skill only; the host routine (branch vocabulary, prompt, cadence) is out of scope.

[x] TDD: tests/test-doc-conventions.sh RED — `/tidy` pin block over both tree copies: frontmatter tokens, eight check rows, "skipped with a note", neither-producer-nor-consumer + three tiers, `git log --diff-filter=D` + tasks/ specs/ exemption, `bash install.sh` + `--prune-skills` + never modifies, squash-merge + `git branch --merged`, filing block (`--derive-id tidy`, `--fold-title`, documentation/tech-debt labels, `discovered: tidy`), write-policy table + backlog not a destination, no tracker task API, Laws 1/3/9/10, `tasks/sweeps/` + six sections in order + opens no PR, `--report` and `--check`, allowlist entries carry a reason; registration in CLAUDE.md, README.md, session-start.sh (AC-2..AC-12)
[x] TDD: GREEN -> write .agents/skills/tidy/SKILL.md — position in the routine contract, eight checks with surfaces, risk tiers, filing block, laws, inputs, outputs, edge cases, seed allowlist (AC-1..AC-11, AC-13: no script, no asset reference)
[x] TDD: GREEN -> register `/tidy` in CLAUDE.md skills table, README.md skills table, .claude/hooks/session-start.sh SKILLS AVAILABLE; AGENTS.md carries no skills table at baseline, so that surface is skipped per the skill's own rule (AC-12)
[x] TDD: copy byte-identical to .claude/skills/tidy/SKILL.md; test-skill-parity, test-skill-frontmatter, test-skill-references, test-syncable-paths green (AC-1, AC-13)
[x] Verification: `/tidy --report` executed by hand against a clean detached worktree at the base commit; report captured to the build's evidence (not committed) and checked against the six live Problem-table rows (AC-14)
[x] Verification: bash tests/run.sh — not fully green, but no regression: the changed tree fails the same 8 files / 148 assertions as a clean detached worktree at e7ab8fa (install-sh, routine-selectors, routine-skills, skill-invocation-chain, sync-retirement, task-registry, verification-skill-integration, upstream-drift), zero new failing assertion names; total assertions 3789 → 3903 (doc-conventions 521 → 620) (AC-15)

## Session Summary — 2026-09-15 [d6c5e5b..HEAD]
- Completed: 6 tasks — the /tidy skill (SKILL.md + byte-identical .claude copy), its spec, registration in CLAUDE.md/README/session-start, the static pin block in tests/test-doc-conventions.sh (670 assertions in that file), the AC-14 `--report` evidence run, the AC-15 no-regression check. Wrap-up: four dispatched review passes → 3 MUST-FIX fixed (retired set over both trees; inventory tiers by repository kind; Law 10 resolves origin/HEAD and STOPs on detached HEAD), the remaining applicable findings applied (pass 1: 4, pass 2: 10, pass 3: 8, pass 4: 3), AC-12/AC-15 spec wording and the descendant-allowlist home reported to the human. Suite duration on Windows filed as #136.
- Pending: none for this plan. The branch was moved out of the shared clone into its own worktree; the other session's stash@{0} in the main checkout still carries the pre-review copies of these files together with its own specs/bulk-read-gate.md — that stash is theirs to drop.
- Carry-forward: docs/task-tracking.md declares `tech-debt` and `design-decision` in kind_precedence, but the tracker carries only bug/enhancement/documentation/question, so the `fix` and `plan` selectors have nothing to select until the labels exist (surfaced while filing #136).
- Tests: bash tests/run.sh over the worktree at d6c5e5b + this change: 42 files, 35 pass, 7 fail (install-sh 1/94, routine-selectors 60/196, routine-skills 2/64, sync-retirement 47/329, task-escalation 1/62, task-registry 44/348, verification-skill-integration 2/90 — 157 assertions). Every failing file re-run in a clean detached worktree at d6c5e5b fails the same count with identical assertion names (gh resolved through PATHEXT, mktemp path forms, chmod on Windows): zero regressions. skill-invocation-chain and upstream-drift, failing at e7ab8fa, pass at this base. Guards: doc-conventions 670, parity 96, references 186, frontmatter 272, syncable-paths 10. The full run was killed at file 35 after 38 minutes and the remaining 8 files were run separately (#136).

## Plan: register `tidy` as a producer routine
> Spec: specs/tidy-skill.md § Out of scope (the host routine) — this is that host work
> Branch: feat/tidy-routine off origin/master 4637138 (#138 merged), own worktree
> Requested 2026-09-15 after #138 merged: "set the skill as a routine and run the routine for the first time"

[x] TDD: tests/test-routine-branch.sh RED -> `tidy` in CONTRACT_ROUTINES; `routine/tidy/20260915-sweep` round-trips
[x] TDD: tests/test-routines-contract.sh RED -> routines.md has a `tidy` table row and a `### tidy — steps` section that does not restate /wrap-up-session
[x] TDD: tests/test-routine-selectors.sh -> PRODUCER_ROUTINES names janitor,architect,tidy; `select --routine tidy` exits 2 naming "producer"
[x] TDD: tests/test-sweep-routines.sh -> wrap-up linkage table has the `routine/tidy/<YYYYMMDD>-sweep` row and `chore(tidy):` title; routine-prompts/tidy.md exists (<25 lines, names /tidy, says sub-agent, no repo name, parity copy); README routes tidy
[x] TDD: tests/test-doc-conventions.sh -> tidy SKILL.md names its branch and prompt file
[x] GREEN -> routine_branch.py + registry config.py vocabularies; routines.md (row, producers paragraph, spine step 3, tidy section, edge row); wrap-up parser row; routine-prompts/tidy.md + README row and checklist bullet; tidy SKILL.md host paragraph; tasks/concepts.md counts; byte-identical .claude copies
[ ] Cloud routine: update the existing `tidy` routine (trig_0156hDQVc2Qp5MuUx6j7ttxF) with routine-prompts/tidy.md, Planner-tier model, weekly cron; enable and run once after this PR merges; verify the run opened `chore(tidy): <date>` from `routine/tidy/<YYYYMMDD>-sweep` with the record under tasks/sweeps/

## Session Summary — 2026-09-15 [4637138..HEAD]
- Completed: 6 of 7 tasks — `tidy` is a contract producer routine (branch vocabulary, registry refusal, step ledger, wrap-up linkage row, scheduler prompt, README routing, glossary). Filed #136 (Windows suite duration) earlier this session; #138 merged.
- Pending: the cloud routine's first run waits for this PR to merge — a run against master before that fails at spine step 2 because `routine_branch.py format tidy` refuses a name outside CONTRACT_ROUTINES.
- Carry-forward: the cloud routine API exposes no environment-variable field, so `TASK_REGISTRY_TRUSTED_CONFIG=1` is stated in the scheduler prompt itself; if the cloud `gh` is unauthenticated the first run files everything as *publication pending* and the PR body names both switches. Label gap from the earlier summary still stands (`tech-debt`, `design-decision` absent from the tracker).
- Tests: affected files run in the worktree — routine-branch 21, routines-contract 71, sweep-routines 160, skill-parity 97, skill-frontmatter 272, skill-references 190, syncable-paths 10, doc-conventions 676, all green; routine-selectors 60/200, routine-skills 2/64 and skill-invocation-chain 4/72 fail with exactly the assertion names a clean detached worktree at 4637138 fails (the Windows gh-stub, cp1252 and grep-ordering set) — zero regressions, and every new tidy assertion passes. Full suite deferred to CI (#136).

## Tidy: 2026-09-16

> Record: `tasks/sweeps/2026-09-16-tidy.md`, swept at `80e265c` on
> `routine/tidy/20260916-sweep`. Outcome: **findings**. Tier 0 applied: **0** —
> withheld under Law 3, the suite is red. Tier 2 filed: **3**, all publication
> pending (provider `github` unreachable, `gh` not installed).

- [x] `suite` — RED, 2/42 files (11 assertions); cause established as uid 0
- [x] `inventory` — 3 findings; AGENTS.md surface skipped (absent)
- [x] `retired` — inconclusive (shallow clone)
- [x] `installed` — inconclusive (`install.sh` never run on this host)
- [x] `refs` — clean (17 expected-to-be-created, recorded as Unverified)
- [x] `worktrees` — inconclusive / report-only (no `gh`); nothing removable
- [x] `strays` — clean (no untracked or ignored files)
- [x] `registers` — 2 findings (16 closed plan blocks; checkpoint 6 days stale)

Filed this sweep:

- [x] Permission-contract assertions cannot pass when the suite runs as uid 0 <!-- task-id: tidy.tests-test-sync-retirement-sh.permission-contract-assertions-cannot-pass-when-the-suite-runs-as-uid-0 --> — Eleven assertions across two test files encode "the OS refuses this write/read"; uid 0 holds CAP_DAC_OVERRIDE, so they… ([#141](https://github.com/Joaovsales/jplugin-agentic-development/issues/141))
- [ ] verify-task-registry is absent from every skills inventory surface <!-- task-id: tidy.claude-md.verify-task-registry-is-absent-from-every-skills-inventory-surface --> — The skill ships in both trees but appears in no skills table and not in the session-start banner, so it is invisible to… ([#142](https://github.com/Joaovsales/jplugin-agentic-development/issues/142))
- [ ] Sixteen closed plan blocks are still in the todo index <!-- task-id: tidy.tasks-todo-md.sixteen-closed-plan-blocks-are-still-in-the-todo-index --> — tasks/todo.md is specified as an index but carries 16 fully-checked plan blocks older than the last two session summari… ([#143](https://github.com/Joaovsales/jplugin-agentic-development/issues/143))
- [ ] Verify issue closure after a PR merged by the GitHub Actions app <!-- task-id: issue-linkage.agents-skills-wrap-up-session-references-routines-md --> — A PR whose body carried a single, correctly linked Closes #N merged into the default branch and the issue stayed open.… ([#146](https://github.com/Joaovsales/jplugin-agentic-development/issues/146))

## Plan: /go — natural-language front door over lane playbooks
> Spec: specs/go-front-door.md
> Approved by direct `build specs/go-front-door.md` request on 2026-09-16 (spec is v2, design-reviewed; the plan gate is the spec itself).

[x] TDD: test-go-lanes.sh pins the skill, five playbooks, no frontmatter, and skill resolution in both trees -> author `.agents/skills/go/SKILL.md` (lane table, precedence, `[ROUTE]` format, one Iron Law) and `lanes/{investigate,fix,refactor,perf,babysit}.md`; mirror to `.claude/skills/go/` (AC1, AC2)
[x] TDD: test-go-lanes.sh pins fix chain == DEFAULT_ROUTINE_SKILLS["fix"], investigate never names /wrap-up-session, refactor/babysit name /plan or /debug before /build, no routine host or hook invokes /go -> playbook step wording that satisfies each pin (AC3)
[x] TDD: test-doc-conventions.sh pins the CLAUDE.md entry-point sentence + `/go` row, the README `/go` row, and the banner closing line -> edit CLAUDE.md § Workflow, CLAUDE.md skills table, README.md skills table, session-start.sh (banner lists /go first; closing line "Use /go <goal> to start, or continue from tasks/todo.md.") (AC4, AC5)
[x] Live proof: run `/go` three times (investigate; issue-referenced; refactor) and record each `[ROUTE]` line, the lane block shape, and where the chain stopped in tasks/e2e-log.md (AC6)
[x] Eval: /eval mode A triggerability on four boundary prompts (fix-vs-perf, refactor-vs-feature, investigate-vs-fix, babysit), N=2, result table in tasks/e2e-log.md; a miss is a cue defect fixed in the lane table (AC7)
[x] Verify: `bash tests/run.sh` fully green with output recorded; `/quality-gate` on all changed files (AC8)

## Plan: lane catalogue — one definition per lane, read by both routers
> Spec: specs/lane-catalogue.md
> Approved by direct "do the lane class unification in this PR" request on 2026-09-16 during review of PR #147; design reviewed by software-design-expert-review before code.

[x] TDD: tests/test-lane-catalogue.sh RED — shipped catalogue views (routines, producers, deferred, selectors, chains, interactive, names) equal the spec table; eight load refusals on temp fixture directories each name the file -> `registry/lanes.py` (frontmatter + step grammar, Lane, LaneCatalogue, load_catalogue) and the twelve lane files under `.agents/skills/task-registry/lanes/` (AC1, AC2, AC3)
[x] TDD: test-routine-skills.sh, test-routine-selectors.sh (literal-in-config.py pin repointed at the catalogue), test-routines-contract.sh deferred pins, test-task-registry.sh, test-sweep-routines.sh all green with config.py's five constants bound to the catalogue and holding no lane literal -> config.py edit (AC1, AC5)
[x] TDD: `lanes` table with effective chain; `lanes <name>` steps + Reply; unknown name exit 2 listing lanes; chain skill absent from both roots exit 2 naming it; `[routines.skills]` override prints `note:`; misconfigured tracker exit 2 -> `lanes` command in task-registry.py; SKILL.md command table row and section (AC4)
[x] TDD: test-routines-contract.sh pins the routine table equal to the catalogue and reads each routine's step rows from its lane file; per-routine sections carry no step rows; test-sweep-routines.sh section pins repointed -> routines.md per-routine sections shrink to the lane pointer plus rationale (AC6)
[x] TDD: test-go-lanes.sh rewritten — SKILL.md names `task-registry lanes` and `workflow`, no lane table, no `go/lanes/`; interactive code-changing lanes gate before /build; investigate never names /wrap-up-session; host sweep and banner pins unchanged -> rewrite `.agents/skills/go/SKILL.md`, delete `go/lanes/`, README row, concepts.md entries, go-front-door.md supersession note, template `[routines.skills]` comment (AC7, AC8)
[x] Verify: byte-identical `.claude` copies (test-skill-parity.sh); `bash tests/run.sh` against the recorded baseline; `/quality-gate` on all changed files (AC9)

## Lane: investigate — how does task-registry choose a provider
1. Restate the question as a falsifiable claim and name the files it turns on
2. Read those files; quote the lines that answer it
3. Trace one live run if the code alone is inconclusive — skip: answered from source (config.py:795-805 is a single function)
4. Reply with the cited answer
5. `/checkpoint` only if the human asks to keep the answer

## Session Summary — 2026-09-16 [d7b6cf0..fd4001a]
- Completed: 6 tasks — the `/go` front door (SKILL.md, five lane playbooks, byte-identical `.claude` copy), `tests/test-go-lanes.sh`, CLAUDE.md/README rows + entry-point sentence, banner, three live `/go` proofs, the Mode A eval, the recorded suite run and quality gate; plus the `grade-skill-loads.sh` anchor fix and the `/tidy` host sweep.
- Pending: 1 task — master's `Cloud routine: update the existing tidy routine` row (not this build's; waits on its PR merging).
- Carry-forward: `/go` lane blocks accumulate in this file and neither `/wrap-up-session` Step 2 nor `/tidy` folds them (advisory, human decision); `docs/task-tracking.md` names `Joaovsales/jplugin-agentic-development` and four routine labels are absent there, so `task-registry workflow '#N'` exits 2 live; the grader anchor still assumes `"type"` precedes `"name"` in a tool-use object.
## Plan: Claude Code plugin manifest over the canonical skill tree
> Spec: specs/claude-plugin-manifest.md
> Visual: specs/claude-plugin-manifest.plan.html
> Approved 2026-09-17 by Joaovsales
> Branch: worktree-plugin-manifest (worktree .claude/worktrees/plugin-manifest) off master 2608d0a. Slice order is the spec's Build order; slice 6 is gated on the S2 spike answer.

### Slice 1/7
- [x] Spike: manifest, routing, declaration <!-- task-id: design.specs-claude-plugin-manifest-md.spike-manifest-routing-declaration --> — Slice 1/7: .claude-plugin/plugin.json and marketplace.json, tests/test-plugin-manifest.sh, and four live answers in tas… ([#148](https://github.com/Joaovsales/jplugin-agentic-development/issues/148))
  [x] TDD: tests/test-plugin-manifest.sh RED — both manifests parse as JSON; `plugin.json.skills == "./.agents/skills"` and the directory exists; `plugin.json.name == marketplace.plugins[0].name == "jplugin"`; no `commands`/`agents`/`hooks` key; exactly one marketplace plugin with `source: "./"` -> write `.claude-plugin/plugin.json` and `.claude-plugin/marketplace.json` per § Component contracts (slice criterion 1, AC 1, AC 10)
  [x] Spike S1: `claude plugin validate .` then a `claude --plugin-dir .` session lists exactly `basename(.agents/skills/*/)` as `jplugin:<name>` (33 skills) -> record command, output path and PASS/FAIL in tasks/e2e-log.md (slice criterion 3, AC 11)
  [x] Spike S2 (FAIL — `/verify` collides with Claude Code's bundled skill; see tasks/e2e-log.md): `/eval` triggerability for `/quality-gate`, `/verify`, `/task-registry` with the `~/.claude/skills/` template copies removed and the project `.claude/skills/` moved aside, plugin loaded via `--plugin-dir` -> PASS recorded in tasks/e2e-log.md; a FAIL halts the plan here and reopens § Decisions (slice criterion 4, AC 2)
  [x] Spike S3: add a directory-source marketplace named `jplugin-agentic-development`, then a github-source one under the same name -> record refused / replaced / coexisting; on "replaced" fix the directory-source name as `jplugin-agentic-development-dev` in § Decisions before slice 4 (slice criterion 3)
  [x] Spike S4 (PASS on 2.1.277 after a clean-trust re-run — the plugin is cached and loaded when the folder is trusted; `ref` must be a branch/tag and `version` pins; the 2.1.274 FAIL was a contaminated trust dialog; see tasks/e2e-log.md): scratch clone whose `.claude/settings.json` declares the github marketplace at a `ref` and enables the plugin -> record whether the install is offered/auto-registered and whether that ref is what loads; a FAIL rewrites the pinning-model row of § Decisions before slice 5 (slice criterion 4, AC 3)
  [x] Verification: `bash tests/run.sh` — same pass set as the 2608d0a baseline, zero new failing assertion names

### Slice 2/7
- [x] Repository identity <!-- task-id: design.specs-claude-plugin-manifest-md.repository-identity --> — Slice 2/7: every coding-agent-workflow literal in tracked files outside tasks/ and specs/ becomes jplugin-agentic-devel… ([#149](https://github.com/Joaovsales/jplugin-agentic-development/issues/149))
  [x] TDD: tests/test-repo-identity.sh RED — `git grep` (never `grep -r`: stale worktree checkouts under `.claude/worktrees/` carry the old name) for the old repository name and its title-case form over tracked files outside `tasks/` and `specs/` is empty; the needle is built at runtime so the test file itself is not a hit -> rename the literals in the 16 tracked files the census found (install.sh, README.md, sync and tidy SKILL.md in both trees, sync-template.yml, session-start.sh banner and comment, scaffold-project.sh, .agents/git-hooks/pre-push, .claude/deployments/github-actions.md, install-codex.sh, render-codex.py markers, codex/hooks/session_start.py, tests/test-install-sh.sh, tests/test-codex-install.sh); install path becomes `~/jplugin-agentic-development` (slice criterion 1, AC 4)
  [x] TDD: tests/test-codex-install.sh — a fixture `hooks.json` pre-seeded with the three old hook commands ends with exactly three hooks, all carrying `jplugin-agentic-development-*` ids, after one `install-codex.sh` run -> rename the four hook files in install-codex.sh and `session_start.py`; `merge_hooks` in render-codex.py replaces a hook whose command names the same event under the old id instead of appending (slice criterion 2, AC 4)
  [x] TDD: tests/test-repo-identity.sh — README.md contains `git remote set-url origin https://github.com/Joaovsales/jplugin-agentic-development.git` -> README § Keeping It Up to Date gains the one-line existing-clone step (slice criterion 3, AC 4)
  [x] Verification: `.claude/skills/` copies re-synced byte-identical (parity test still live until slice 6); `bash tests/run.sh` green (slice criterion 4)

### Slice 3/7
- [x] Canonical extras <!-- task-id: design.specs-claude-plugin-manifest-md.canonical-extras --> — Slice 3/7: setup-deployment and verify-deployment move to .agents/skills/ with harness: claude; the parity allowlist sh… ([#150](https://github.com/Joaovsales/jplugin-agentic-development/issues/150))
  [x] TDD: tests/test-skill-parity.sh `ALLOWLIST="README.md"` RED; tests/test-skill-frontmatter.sh green with `harness: claude` on the two moved skills -> `git mv` `.claude/skills/setup-deployment` and `verify-deployment` to `.agents/skills/`, add `harness: claude` with a `TODO(shortcut):` noting Pi and Codex installers copy them too, copy back to `.claude/skills/` byte-identical (slice criteria 1–2)
  [x] TDD: tests/test-doc-conventions.sh — `writing-skills/SKILL.md` no longer instructs the Claude-only extras allowlist -> rewrite the authoring instruction to the one-tree layout (spec § Build order slice 3)
  [x] Verification: `bash tests/run.sh` green (slice criterion 3)

### Slice 4/7
- [x] Installer <!-- task-id: design.specs-claude-plugin-manifest-md.installer --> — Slice 4/7: install_claude_plugin and remove_legacy_skill_copies (current plus retired template names, one y/N); step 2… ([#151](https://github.com/Joaovsales/jplugin-agentic-development/issues/151))
  [x] TDD: tests/test-install-sh.sh — a stub `claude` on PATH logs its argv: first run records one `plugin marketplace add <REPO_DIR>` and one `plugin install jplugin@<marketplace> --scope user`; a second run (stub reports the marketplace known and the plugin present) records neither and prints `already`; without `claude` on PATH the step prints the NOTE, exits 0 and touches nothing -> `install_claude_plugin REPO_DIR` replaces step 2 at install.sh:98-118; marketplace name per the S3 answer (slice criteria 1–2, AC 5)
  [x] TDD: tests/test-install-sh.sh — fixture `~/.claude/skills/` holding `aws-saml2aws-auth` (never carried), `plan` (current) and `tdd` (retired in history): `y` deletes `plan` and `tdd` and keeps `aws-saml2aws-auth`; `N` and EOF keep all three and print the manual command; `--prune-skills` exits 1 with the usage text -> `remove_legacy_skill_copies REPO_DIR CLAUDE_HOME` with candidates = current names ∪ `git log --diff-filter=D` names over both trees (shallow history → candidates are current names only, said aloud); delete `extra_global_skills`, `prune_extra_skills`, `PRUNE_SKILLS` and the flag; header comment and usage rewritten (slice criteria 3–4, AC 5)
  [x] TDD: tests/test-install-sh.sh — step 3 still copies `.agents/skills/` to `~/.agents/skills/` unchanged -> no change to step 3 beyond the repository name (AC 6)
  [x] TDD: tests/test-doc-conventions.sh — `/tidy` `installed` row names `~/.claude/plugins/installed_plugins.json` and the legacy-copy list; no `--prune-skills` literal anywhere in tracked files -> tidy SKILL.md `installed` check and remedy text; README install section describes the plugin step (spec § Build order slice 4)
  [x] Verification: `.claude/skills/` copies re-synced; `bash tests/run.sh` green

### Slice 5/7
- [x] Sync contract <!-- task-id: design.specs-claude-plugin-manifest-md.sync-contract --> — Slice 5/7: .claude/settings.json plugin declaration in the template; Syncable Paths RETIRED row; sync-retire.py retired… ([#152](https://github.com/Joaovsales/jplugin-agentic-development/issues/152))
  [x] TDD: tests/test-sync-retirement.sh — `parse_syncable_roots` returns `(live_roots, retired_roots)` with `.claude/skills/` in `retired_roots` only; `usable_roots` never counts a retired root toward the one-empty-root budget -> Syncable Paths row `.claude/skills/ → RETIRED — …`; parser reads the right-hand `RETIRED` marker; three existing callers updated (slice criterion 1, AC 7)
  [x] TDD: tests/test-sync-retirement.sh — fixture project with a history-known `.claude/skills/plan/SKILL.md`: settings lacking `enabledPlugins["jplugin@jplugin-agentic-development"]` exits non-zero naming `.claude/settings.json` and the `/sync` step that writes it; with the key present the path is listed under `retire`; a project-local `.claude/skills/verify-myapp/SKILL.md` appears under neither; unreadable settings JSON raises `RetireError` naming the file -> `retired_root_candidates` (bytes matched against template history, never path membership) and `require_project_plugin` in sync-retire.py (slice criterion 2, AC 7)
  [x] TDD: tests/test-plugin-manifest.sh — template `.claude/settings.json` carries `extraKnownMarketplaces["jplugin-agentic-development"]` as a github source with no `ref`, `enabledPlugins["jplugin@jplugin-agentic-development"] == true`, and the `hooks`/`env` blocks unchanged -> settings.json declaration (slice criterion 3, AC 3)
  [x] TDD: tests/test-syncable-paths.sh — six hand copies pinned (`SYNC_COPY` assertions removed), the `RETIRED` row present in the doc block and excluded from every checkout list; `.claude/hooks/session-start.sh` drift list drops `.claude/skills`; `sync-template.yml` contains no `mirror ".claude/skills"` and its header and PR body name the retirement -> `/sync` diff commands, session-start.sh:356, README, workflow (slice criteria 3–4, AC 7)
  [x] TDD: tests/test-doc-conventions.sh — `/sync` Step 5 states it writes the checked-out sha as `ref` into the project's `extraKnownMarketplaces` entry and merges the two keys rather than overwriting; Step 6.4 states the project-plugin guard; session-start.sh prints one line when `enabledPlugins` names the plugin and `~/.claude/plugins/installed_plugins.json` does not -> SKILL.md Steps 5 and 6.4, session-start.sh (AC 3, AC 7)
  [x] Verification: `.claude/skills/` copies re-synced; `bash tests/run.sh` green

### Slice 5b — Pinning model (decision A, 2026-09-18)
- [x] Release-pinned declaration <!-- task-id: design.specs-claude-plugin-manifest-md.release-pinned-declaration --> — Slice 5b: `/sync` Step 5 writes no `ref`; `plugin.json` `version` pins; `session-start.sh` accepts the versioned cache as the install record (S4 corrections 1 and 2)
  [x] TDD: tests/test-plugin-manifest.sh — `.agents/skills/sync/SKILL.md` Step 5 contains no `["ref"]` write and names `version` as the pin; README § Keeping It Up to Date names the version bump -> rewrite the Step 5 paragraph and snippet to merge the two keys only; README release step (AC 3)
  [x] TDD: tests/test-doc-conventions.sh — the `/sync` token list drops `"ref"` and `Step 5 writes`, gains `version` -> token list (AC 3)
  [x] TDD: tests/test-session-start.sh — enabled + no `installed_plugins.json` record + `plugins/cache/jplugin-agentic-development/jplugin/<version>/` present is silent; enabled with neither prints the line -> session-start.sh checks the cache directory as well (S4: a settings-driven install writes no `installed_plugins.json` record)
  [x] Verification: `.claude/skills/` copies re-synced; `bash tests/run.sh` green

### Slice 5c — Rename `verify` → `verify-evidence` (S2 decision A, 2026-09-18)
- [x] Rename the verify skill <!-- task-id: design.specs-claude-plugin-manifest-md.rename-verify-evidence --> — Slice 5c: `.agents/skills/verify/` becomes `verify-evidence` in both trees; every `/verify` reference outside the historical logs follows; the old name retires through history
  [x] TDD: tests/test-plugin-manifest.sh — `.agents/skills/verify/` absent; `.agents/skills/verify-evidence/SKILL.md` frontmatter `name: verify-evidence`; `git grep -E '(^|[^a-zA-Z0-9_-])/verify([^a-zA-Z0-9_-]|$)' -- .agents .claude/hooks .claude/browsers CLAUDE.md README.md tests` empty -> `git mv` both trees; rewrite the references, the banner line, the CLAUDE.md and README tables, the test paths (AC 2)
  [x] Gate re-probe: `claude -p "/verify-evidence"` with `--plugin-dir` on a tree without `.claude/skills/` expands to `<command-name>/jplugin:verify-evidence</command-name>` -> recorded in tasks/e2e-log.md as the S2 follow-up (AC 2)
  [x] Verification: `.claude/skills/` copies re-synced; `bash tests/run.sh` green

### Slice 6/7
- [x] Remove the copy <!-- task-id: design.specs-claude-plugin-manifest-md.remove-the-copy --> — Slice 6/7: delete .claude/skills/ and tests/test-skill-parity.sh; rewrite the two-tree tests to loop over .agents/skill… ([#153](https://github.com/Joaovsales/jplugin-agentic-development/issues/153))
  [x] Gate: tasks/e2e-log.md holds the S2 follow-up PASS for `/verify-evidence` (slice 5c); otherwise stop here and reopen § Decisions (AC 2)
  [x] TDD: the 23 tests that walk `.claude/skills/` rewritten to loop over `.agents/skills/` only; `tests/test-skill-parity.sh` deleted; `git grep -l test-skill-parity` empty -> `git rm -r .claude/skills` (slice criteria 1, 3, AC 1, AC 10)
  [x] TDD: tests/test-plugin-manifest.sh — `git grep -l 'jplugin:' -- .agents/skills .claude/agents AGENTS.md PI_SETUP.md` empty; CLAUDE.md contains the namespace sentence exactly once -> CLAUDE.md Key Directories loses the `.claude/skills/` row and § Skills gains the sentence from spec § CLAUDE.md — namespace sentence (slice criterion 2, AC 9)
  [x] TDD: tests/test-skill-references.sh premise reworded (the template ships nothing under `.claude/skills/`; executed paths there still forbidden) -> README.md § Skills row, `.agents/agents/README.md:11`, tasks/concepts.md, tidy inventory rows, task-registry `SKILL_ROOTS` comment and `templates/task-tracking.md:119`, project-local-skill wording in `create-verification-skill`, `maintain-verification-skill`, `verify` (spec § Project-local skills)
  [x] Verification: `bash tests/run.sh` green (slice criterion 4)

### Slice 7/7
- [x] Retire legacy shims <!-- task-id: design.specs-claude-plugin-manifest-md.retire-legacy-shims --> — Slice 7/7: /sync Steps 2.5 and 2.6 deleted; session-start.sh CLAUDE.md fallback and deprecation hint deleted; .claude/d… ([#154](https://github.com/Joaovsales/jplugin-agentic-development/issues/154))
  [x] TDD: tests/test-doc-conventions.sh pin block RED — `git grep -l` for `commands.legacy`, `Step 2.5`, `Step 2.6`, `auto-test-runner` is empty; `tests.md` absent; session-start.sh contains no `TARGETS_IN_CLAUDE` -> delete `/sync` Steps 2.5 and 2.6 (SKILL.md:195-262), the session-start.sh CLAUDE.md fallback and deprecation hint (:275-295), `.claude/deployments/README.md:151` sentence, `verify/SKILL.md:65` "primary"; `git rm` `.claude/hooks/auto-test-runner.sh`, `.ps1`, `tests.md` with README.md:345,369,376 (slice criteria 1–2, AC 8)
  [x] Verification: `/tidy --report` `retired` check lists zero live references for auto-improve route tdd deslop simplify verify-e2e aposd-guardrail (slice criterion 3)
  [x] Verification: `bash tests/run.sh` green (slice criterion 4)

## Plan: Grilling Adoption
> Spec: specs/grilling-adoption.md
> Branch: worktree-grilling-adoption (worktree .claude/worktrees/grilling-adoption), rebased onto master 0de3f8a (#156) on 2026-09-21 — one canonical skill tree, no `.claude/skills/` copy, `/verify-evidence`.

[x] TDD: tests/test-grilling-adoption.sh RED — frontmatter pins for `grilling` (`disable-model-invocation: false`) and `grill-me` (`true`), round-format tokens (`❓`, `➡️`, frontier, "Do not act"), the opt-out sentence, brainstorm naming `/grilling` and `references/domain-modeling.md`, the three gates, `tasks/concepts.md` and `tasks/solutions/architecture`, the writing-skills exception naming `/grill-me`, the `c55ee46` baseline in `.github/upstreams.json`, the THIRD_PARTY_NOTICES section, CLAUDE.md / README / banner rows, `LICENSE.mattpocock` present -> write the assertions first; `tests/run.sh` discovers it through its `tests/test-*.sh` glob (AC 1–10)
[x] TDD: grilling pins green -> `.agents/skills/grilling/SKILL.md` adapted from upstream (design tree, frontier rounds, `❓`/`➡️` format, facts via Scout tier, decisions to the user, empty-frontier end, confirmation gate, opt-out in `CLAUDE.local.md` / `~/.pi/agent/AGENTS.md`) + `LICENSE.mattpocock`; no `jplugin:` literal in the body (AC 1, 3)
[x] TDD: grill-me pins green and the writing-skills pin green -> `.agents/skills/grill-me/SKILL.md` (`disable-model-invocation: true`, `argument-hint`, invokes `/grilling`, writes no files, needs no repo, routes repo features to `/brainstorm`) + `LICENSE.mattpocock`; amend the writing-skills frontmatter note (false default, true exception naming `/grill-me`, harness check) (AC 2, 3, 6)
[x] TDD: brainstorm pins green while `tests/test-doc-conventions.sh` (lightpanda), `tests/test-tdd-retirement.sh` and `tests/test-living-spec-reconciliation.sh` stay green -> rewrite Step 3 to invoke `/grilling` with the seed frontier and the domain layer; add `references/domain-modeling.md` (glossary challenge, sharpening, scenarios, code cross-reference, inline `tasks/concepts.md` writes in the `/learn` format, glossary-only rule, three-gate `tasks/solutions/architecture/<slug>.md` offered not assumed, overlap-scored per `/learn`); add the `tasks/concepts.md` read to Step 1; replace the one-question-at-a-time principle with rounds, facts-vs-decisions and glossary-only in Overview and Key Principles (AC 4, 5)
[x] TDD: `tests/test-skill-invocation-chain.sh` asserts `brainstorm` → `/grilling` and `grill-me` → `/grilling` -> add the two chain blocks (AC 10)
[x] TDD: registry pins green and `python3 scripts/check-upstream-drift.py` accepts the registry -> add the `mattpocock-skills` source (url, `refs/heads/main`, baseline `c55ee46073ed923f86ce59a5eb3b6d895095d1b7`, four paths, `source_notice`) to `.github/upstreams.json`; add the THIRD_PARTY_NOTICES.md section with pinned links and MIT text (AC 7, 8)
[x] TDD: inventory pins green and `tests/test-session-start.sh` green -> `/grilling` and `/grill-me` rows in the CLAUDE.md skills table, the README.md skills table, and the `SKILLS AVAILABLE` block of `.claude/hooks/session-start.sh`; `mattpocock/skills` in README § Sources (AC 9)
[x] TDD: `bash tests/run.sh` green with frontmatter, references, plugin-manifest, repo-identity, syncable-paths and solutions-schema included -> fix any drift; no test skipped (AC 10)
[x] e2e: `/jplugin:grill-me <idea>` typed in the desktop harness starts a `❓`/`➡️` round and leaves `git status` unchanged; a refusal flips the flag per the spec's Edge Cases and emits `[AMBIGUITY]` -> `/verify-evidence --scope e2e`, entry in `tasks/e2e-log.md` (AC 11)
[x] e2e: `/brainstorm` on a sample idea produces a first `❓`/`➡️` round and writes one term to `tasks/concepts.md` before the spec step, then the sample term is reverted -> `/verify-evidence --scope e2e`, entry in `tasks/e2e-log.md` (AC 12)
[x] eval: `/eval` Mode A triggerability of `grilling` from at least three organic brainstorm-shaped prompts, hit rate recorded; `UNVERIFIED` with the reason if the eval harness cannot run here -> entry in `tasks/e2e-log.md` (AC 13)

## Session Summary — 2026-09-21 [0de3f8a..HEAD]
- Completed: 11 tasks (Grilling Adoption plan: 7 TDD + suite task + 2 e2e + 1 eval; all 13 ACs evidenced)
- Pending: 1 task (the unrelated `tidy` cloud-routine row above; whole file 158 [x])
- Carry-forward: six `manual`/`advisory` design-review findings on brainstorm Step 3 and `references/domain-modeling.md` (rhythm rule stated in two files, callee format restated in the caller, undeclared seed frontier, glossary rule stated three times, `/learn` overlap rule bug-track shaped, `harness: universal` proven on Claude Code only) — reported in the PR, not applied; the `/plan` Step 1 / `/prd` / `/system-design-planning` follow-up is filed through `/task-registry` only after confirmation (spec § Out of Scope)
- [x] /learn overlap dimensions are bug-track shaped, so knowledge-track decisions cannot reach the update-in-place branch <!-- task-id: learn.agents-skills-learn-skill-md --> — The five overlap dimensions in /learn Step 4 (problem, root cause, solution, files touched, prevention rule) describe a… ([#168](https://github.com/Joaovsales/jplugin-agentic-development/issues/168))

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

## Session Summary — 2026-09-22 [dfbbe2b..5d1c595 + bookkeeping]
- Completed: origin/master (#176, dfbbe2b) merged into `feat/single-agents-file` with #176's `CLAUDE.md` § Workflow ported into `AGENTS.md` § Workflow steps 2 to 4 and its inventory pins onto the rendered `README.md` row; spec `implementation_paths` expanded for the shared glob matcher; living-spec reconciliation (17 specs updated, `specs/separate-project-config.md` removed); wrap-up review applied (install.sh exact hook match + atomic settings write + `.pre-plugin.bak`, `sync-managed-block.py` rules-segment keep + migration notes + padded markers + UTF-8 refusals, `/sync` prune by script name, `/system-design-planning` reads the finding model, orphaned `.claude/project.md` banner line, CI mirror body); `tests/lib.sh` exports `PYTHONUTF8=1`
- Pending: 1 row — the `/eval` triggerability gate on `/plan`, `/build`, `/quality-gate` (slice 2, manual, before the PR merges); the 3 `upsert --parent` GitHub-mock pins from #176 wait for the PR's Linux CI run (#129)
- Carry-forward: owner-human decisions reported in the PR body — CI executes the fetched sync script from a mutable ref and interpolates `template_ref` unquoted (pre-existing), the `/tmp` sentinel (pre-existing), whether the CI mirror should ever migrate `.claude/project.md`, the D4 `~/.claude/CLAUDE.md` overwrite policy; the three legacy-format specs received factual path edits only; 12 stale worktrees under `.claude/worktrees/` belong to other sessions

## Plan: fewer-full-suite-runs
> Spec: specs/fewer-full-suite-runs.md
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/178

### Slice 1/4 — Cached suite runner
- [x] Cached suite runner <!-- task-id: plan.specs-fewer-full-suite-runs-md.cached-suite-runner --> — Slice 1/4 of #178: `cached-suite.sh` reuses a green run per working tree and command, and refuses a second concurrent s… ([#183](https://github.com/Joaovsales/jplugin-agentic-development/issues/183))
  [x] TDD: tests/test-cached-suite.sh § reuse — first run passes output and status through; second run on the same tree and command prints `cached-suite: reused green run` without running; a red run is not recorded; an edited file, an untracked new file and a different command each run again -> `.agents/skills/build/scripts/cached-suite.sh`: working-tree key via temporary index (`GIT_INDEX_FILE`, `git add -A`, `git write-tree`) plus the hashed command; records under `$(git rev-parse --git-common-dir)/cached-suite/`; uncached with a stderr note outside a git repo (AC 1)
  [x] TDD: tests/test-cached-suite.sh § lock — a second invocation while one runs exits 3 with `cached-suite: a suite is already running` and starts nothing; a lock naming a dead pid is reclaimed -> `mkdir` lock with pid and start time, removed on exit trap, `kill -0` staleness check (AC 2)

> Handover: landed cddf272..5362005 — `.agents/skills/build/scripts/cached-suite.sh -- <cmd>` (100755) and `tests/test-cached-suite.sh` (32 assertions green)
> Do not re-derive: the lock is taken before the cache lookup, so even a would-be reuse exits 3 while a suite runs; the lock is `<common-dir>/cached-suite/lock/owner` = `<pid> <ISO UTC>`, taken by `mkdir` as the atomic test-and-set with the owner line written right after, removed only by the process the owner line names; an ownerless lock over a minute old is stale (449765d, 1cf575a); key = temp-index `write-tree` (seeded from a copy of the real index) + `git hash-object` of the NUL-joined argv; reuse line is `cached-suite: reused green run of <argv joined by spaces> on tree <sha> from <YYYY-MM-DD HH:MM:SS UTC>`; exit 2 on usage or an unhashable tree
> Surface: none undeclared in cddf272..5362005

### Slice 2/4 — Affected-test selector
- [x] Affected-test selector <!-- task-id: plan.specs-fewer-full-suite-runs-md.affected-test-selector --> — Slice 2/4 of #178: `tests/affected.sh` lists and runs the test files a change touches; `tests/run.sh` takes named files ([#180](https://github.com/Joaovsales/jplugin-agentic-development/issues/180))
  [x] TDD: tests/test-run-sh.sh § named files — `bash tests/run.sh tests/test-alpha.sh` runs only that file; no arguments runs every file as before; a missing named path exits 2 -> positional file arguments in `tests/run.sh` (AC 3)
  [x] TDD: tests/test-affected.sh — in a fixture repo: a changed test file, an added untracked test file and a test naming a changed path verbatim are listed sorted and unique; an unrelated test is not; a change to `tests/lib.sh`, `tests/run.sh` or `tests/affected.sh` lists every file; no change prints `affected: none` and exits 0; `--run` runs the list through `tests/run.sh` -> `tests/affected.sh <base> [--run]` (AC 3)

> Handover: landed 5362005..53f0f94 — `tests/run.sh [--jobs N] [file ...]` (missing path exits 2) and `tests/affected.sh [--run] <base>` (either argument order; unknown base exits 2); `tests/test-affected.sh` 15 and `tests/test-run-sh.sh` 41 assertions green
> Do not re-derive: the declared command for slice 3 is `bash tests/affected.sh --run {base}`; any change to `tests/run.sh`, `tests/lib.sh` or `tests/affected.sh` selects every file, so on this branch the affected run is still the whole suite until the base moves past 53f0f94; `git diff` runs with `core.safecrlf=false` because the Windows CRLF warning otherwise lands in the list
> Surface: none undeclared in 5362005..53f0f94

### Slice 3/4 — Build runs affected tests
- [x] Build runs affected tests <!-- task-id: plan.specs-fewer-full-suite-runs-md.build-runs-affected-tests --> — Slice 3/4 of #178: `/build` runs the full suite only at its cached baseline and the declared affected-test command ever… ([#181](https://github.com/Joaovsales/jplugin-agentic-development/issues/181)) (blocked-by: plan.specs-fewer-full-suite-runs-md.cached-suite-runner, plan.specs-fewer-full-suite-runs-md.affected-test-selector)
  [x] TDD: tests/test-doc-conventions.sh § fewer full runs (build) — pre-flight baseline names `cached-suite.sh` and records the base SHA; Step 3, the slice close, the parallel barrier, Phase 2 and the post-quality-gate step name the `Affected tests:` command with `{base}` and the declared-none fallback; "Full test suite after every task" is gone -> rewrite those `/build` steps and Key Principles (AC 4)
  [x] TDD: tests/test-doc-conventions.sh § affected declaration — `AGENTS.md` below the end marker carries `Affected tests: bash tests/affected.sh --run {base}` -> add the line under § Project-Specific Rules (AC 7)

> Handover: landed 53f0f94..cc18008, amended by 449765d — `/build` pre-flight records the base SHA, runs the baseline through `cached-suite.sh`, and resolves the affected-test command; Step 3, the parallel barrier, Slice Close, Phase 2 (renamed "Affected-Test Validation") and Phase 3 run it; `AGENTS.md` § Test Commands declares `Full suite: bash tests/run.sh` and `Affected tests: bash tests/affected.sh --run {base}`
> Do not re-derive: the design review made the full-suite command a declaration too (the cache key hashes argv, so five skills spelling it by hand would miss) and put the affected run behind the lock; `tests/test-skill-invocation-chain.sh` anchors Phase 2 on `^## Phase 2 .*Validation`
> Surface: +tests/test-skill-invocation-chain.sh (Phase 2 heading anchor), reported as [SURFACE]

### Slice 4/4 — Wrap-up and pipelines use the cache
- [x] Wrap-up and pipelines use the cache <!-- task-id: plan.specs-fewer-full-suite-runs-md.wrap-up-and-pipelines-use-the-cache --> — Slice 4/4 of #178: `/wrap-up-session`, `/yolo` and `/auto-push` run full suites through the cache; `/build` and `/wrap-… ([#182](https://github.com/Joaovsales/jplugin-agentic-development/issues/182)) (blocked-by: plan.specs-fewer-full-suite-runs-md.build-runs-affected-tests)
  [x] TDD: tests/test-doc-conventions.sh § fewer full runs (wrap-up, pipelines) — `/wrap-up-session` Step 6 and the Step 7.5 merged-result run, `/yolo` and `/auto-push` pre-flight baselines name `cached-suite.sh` -> one sentence each (AC 5)
  [x] TDD: tests/test-doc-conventions.sh § one suite, no polling — `/build` and `/wrap-up-session` forbid any test run while a suite runs and forbid foreground `sleep` or poll loops, and launch the full suite in the background waiting on its completion notification -> a shared rule paragraph in each (AC 6)
  [x] Verify: `gh run list --workflow tests.yml --status success --limit 10` — every run under 2 min, so `timeout-minutes: 15` exceeds the Linux suite time; `tests.yml` unedited (AC 8)

> Handover: landed cc18008..73b0944, amended by 449765d — `/wrap-up-session` Step 6 and the Step 7.5 merged-result run, `/yolo` and `/auto-push` baselines go through `cached-suite.sh -- <the declared Full suite: command>`; `/build` pre-flight and `/wrap-up-session` Step 6 carry the "One suite at a time, no polling." paragraph; AC 8: the last ten green `tests.yml` runs took 45–64 s, `tests.yml` unedited
> Do not re-derive: the no-polling paragraph is duplicated in two skills on purpose within this surface (a shared reference file was reported, not applied); red proven by running the new `test-doc-conventions.sh` on the cddf272 tree — exactly the 38 new assertions failed
> Surface: none undeclared in cc18008..73b0944

## Session Summary — 2026-09-23 [cddf272..d1d04eb]
- Completed: 4 slices of `## Plan: fewer-full-suite-runs` (#183, #180, #181, #182 — 8 TDD rows, 1 Verify row); quality-gate portability fixes; design review's `Full suite:` declaration; pre-push review fixes (rename-aware selector, safecrlf-proof hashing, owner-checked lock, no record for a tree edited mid-run, pipelines leave the baseline to `/build`, lock refusal is not a test result, no tree edits during a run, test commands in the managed block, `tasks/*.log` ignored)
- Pending: none in this plan; the issues close on merge through the PR's `Closes` lines
- Carry-forward (reported, not applied): `tests/affected.sh` selects ~17 files whenever `tasks/todo.md` changes (verbatim match on a register every task edits); `cached-suite.sh` is reached by a project-relative path with no `${CLAUDE_PLUGIN_ROOT}` fallback; a hard-killed wrapper leaves its suite orphaned while the lock reads stale; the stale-lock reclaim race is narrowed, not closed; `--path-format=absolute` needs git 2.31; the no-polling paragraph is duplicated in `/build` and `/wrap-up-session`; `/debug` Phase 3 still loops a full suite every 30 s; the AC4 negative pins cover five `/build` sections, not the whole file; cache records are never pruned

## Plan: quality-receipt-closure
> Spec: specs/quality-receipt-closure.md
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/163

### Slice 1/6 — Quality receipt script
- [x] Quality receipt script <!-- task-id: plan.specs-quality-receipt-closure-md.quality-receipt-script --> — Slice 1/6 of #163: `receipt.py` fingerprints the tasks-excluded diff and writes, checks and approves `quality-receipt/1… ([#185](https://github.com/Joaovsales/jplugin-agentic-development/issues/185))
  [x] TDD: tests/test-quality-receipt.sh § fingerprint — in a fixture repo: prints merge-base, tree and fingerprint; unchanged by an edit under `tasks/**`, by committing the same tree and by `diff.noprefix`/`diff.external` config; changed by a tracked edit, an untracked file and a `specs/` edit; base resolved from `origin/main|master|develop` then local when `--base` is omitted -> `receipt.py fingerprint [--base <ref>]`: temp-index `write-tree` with `core.safecrlf=false`, sha256 of the pinned-flag `git diff` in § Component contracts (AC 1)
  [x] TDD: tests/test-quality-receipt.sh § write — stores every § Data models field at `<common-dir>/quality-receipts/<fp>.json` and the branch pointer; unresolved MUST-FIX, design STOP or red tests -> STOP; >3 SHOULD-FIX or design HOLD -> HOLD; else GO; a supplied `verdict` is ignored; a delta receipt counts SHOULD-FIX back to the nearest approved HOLD; schema failure, a delta scope with no stored parent, or `tests.tree` ≠ the computed tree exits 2 and writes nothing -> `receipt.py write --outcome [--parent]` (AC 2)
  [x] TDD: tests/test-quality-receipt.sh § check and approve — valid GO exits 0; each of missing, diff-changed (with parent and delta paths), policy-changed (edit a policy file), schema, verdict, parent-invalid exits 3 with its reason; `approve` sets `hold_approved_by` on HOLD and refuses GO/STOP; approved HOLD checks valid and is a valid chain link; after a base merge the delta excludes files only the base changed -> `receipt.py check`, `receipt.py approve`, policy `qg1-<sha8>` of the seven verdict-deciding files (AC 3)

> Handover: landed d89f76a..69df204 — `receipt.py fingerprint|write|check|approve` and 63 assertions in `tests/test-quality-receipt.sh`
> Do not re-derive: `check` exits 0 valid, 3 stale, 2 error; `stale diff-changed` prints `parent <64-hex> delta <path> ...`, so pass that full fingerprint verbatim as `--parent`; the outcome JSON lives at `$(git rev-parse --path-format=absolute --git-common-dir)/quality-receipts/outcome.json`; SHOULD-FIX carry sums through GO links and stops at, excluding, the nearest approved HOLD
> Surface: none — `slice.py check` diffs base..HEAD for the whole build, so its report lists the other slices' files too

### Slice 2/6 — Gate emits the receipt
- [x] Gate emits the receipt <!-- task-id: plan.specs-quality-receipt-closure-md.gate-emits-the-receipt --> — Slice 2/6 of #163: `/quality-gate` runs security as phase 3 (before APOSD) and tests as phase 5, takes `--parent`, and… ([#186](https://github.com/Joaovsales/jplugin-agentic-development/issues/186)) (blocked-by: plan.specs-quality-receipt-closure-md.quality-receipt-script)
  [x] TDD: tests/test-doc-conventions.sh § quality receipt (gate) — `/quality-gate` names the `/security-scan` checklist over the gate's own file list as phase 3 before the dispatched APOSD phase 4, no edit after phase 4, the `Affected tests:` command through `cached-suite.sh` as phase 5, `receipt.py write` as phase 6, `--parent <fingerprint>` in its argument hint, the `Receipt:` output line and `Receipt: none —` on a write refusal -> rewrite the gate's phases, argument hint and Output block (AC 4)

> Handover: landed 69df204..5772288 — `/quality-gate` runs 1 simplify · 2 deslop · 3 security (the `/security-scan` checklist inline over the gate's own file list) · 4 APOSD (dispatched) · 5 affected tests through `cached-suite.sh` · 6 `receipt.py write`; hint `[--scope <path> ...] [--parent <fingerprint>]`; Output `Receipt: <GO|HOLD|STOP> <fp8> policy <v> [parent <fp8>]` or `Receipt: none — <stderr>`
> Do not re-derive: the gate's file list runs from the merge-base (field 1 of `receipt.py fingerprint`, no `--base`) to the working tree, untracked included, `tasks/**` excluded; `build/SKILL.md` Phase 3 still says "all 3 phases" — no slice's surface owns it
> Surface: none

### Slice 3/6 — Closure engine
- [x] Closure engine <!-- task-id: plan.specs-quality-receipt-closure-md.closure-engine --> — Slice 3/6 of #163: `closure.py step` implements the transition table and bounds, and replays the seven AC-6 scenarios f… ([#187](https://github.com/Joaovsales/jplugin-agentic-development/issues/187))
  [x] TDD: tests/test-closure.sh § transitions — each row of the spec's closure transition table maps its observation to its action; an observation the phase does not accept exits 2 with the state file unchanged; each accepted (phase, observation) pair has exactly one row; a table walk finds no cycle without a counter; bounds (2 CI rounds, 1 conflict round, 1 deploy re-entry, `gated`), CI timeout and unknown mergeability end `stopped` before a PR and `mark-draft` then `terminal partial` after -> `.agents/skills/wrap-up-session/scripts/closure.py step --state --observe` (AC 5)
  [x] TDD: tests/test-closure.sh § scenarios — green CI, CI repair, conflict repair, deployment success, deployment failure, stale receipt and draft partial PR each replay from `tests/fixtures/closure/scenarios.json` to their expected action trace and terminal line -> the fixture file plus a replay loop (AC 6)

> Handover: landed d89f76a..b10ef08 (merged at ce30e1f) — `closure.py step --state --observe` plus `table` for the cycle walk; 101 assertions and seven replayed scenarios in `tests/test-closure.sh`
> Do not re-derive: one observation key per phase — `receipt` (+`scope`), `gate`, `suite`, `push` (+`branch` on non-ff), `pr` (number or "failed"), `mergeable` (+`base` on conflicting), `merge`, `ci` (+`checks`), `debug`, `deploy` (+`head-moved`, +`reason` on n/a), `record` ("recorded"|"record-failed"), `partial` ("drafted"|"draft-failed"|"no-pr"); `pr_open` turns true on the reported PR number; the caller resolves the state path `<git-common-dir>/closure/<sanitized branch>.json`
> Surface: the agent's `tasks/todo.md` edit was dropped at merge; /build wrote this handover

### Slice 4/6 — Wrap-up reuses the receipt
- [x] Wrap-up reuses the receipt <!-- task-id: plan.specs-quality-receipt-closure-md.wrap-up-reuses-the-receipt --> — Slice 4/6 of #163: Wrap-up Step 4 checks the receipt and re-enters the gate once on a miss; Steps 3.5, 5 and the review… ([#188](https://github.com/Joaovsales/jplugin-agentic-development/issues/188)) (blocked-by: plan.specs-quality-receipt-closure-md.gate-emits-the-receipt)
  [x] TDD: tests/test-review-context.sh, tests/test-model-tiers.sh, tests/test-doc-conventions.sh § no wrap-up reviewer — wrap-up is no longer a dispatch site and names no `code-reviewer`, `critic`, `security-reviewer` dispatch, no `/security-scan`, no Review Payload, no Parallel Code Review; model-tiers no longer expects critic's floor in wrap-up; `AGENTS.md` Layer 3 names the receipt -> delete Steps 3.5, 4 (old), 5 and the Claude Code Enhancements section; update the two tests and the taxonomy line (AC 7)
  [x] TDD: tests/test-living-spec-reconciliation.sh, tests/test-doc-conventions.sh § receipt check — `## Step 4 — Quality Gate Receipt` runs `receipt.py check`, reuses on valid, invokes `/quality-gate --scope <delta> --parent <fp>` on diff-changed and full scope otherwise, proceeds only on GO or approved HOLD, approving only on a human answer in an interactive run; spec reconciliation still precedes Step 4; Step 6 keeps `cached-suite.sh`; Step 8.5's exit table names Step 4 in place of Step 5 (tests/test-routine-wrapup.sh) -> new Step 4; placement test drops the Step 3.5 anchor (AC 8)

> Handover: landed 5772288..6006f19 (merged at c3f427a) — wrap-up `## Step 4 — Quality Gate Receipt` runs `receipt.py check`, re-enters `/quality-gate` once at delta or full scope, approves a HOLD only interactively on `stale verdict HOLD`; Steps 3.5, 5 and the Parallel Code Review section are gone; Step 8.5's exit row names Step 4; `AGENTS.md` Layer 3 names the receipt check, full suite and closure loop
> Do not re-derive: Step 4 proceeds to Step 5.5; Step 7's `### Code Review Gate` points at the receipt; the review-context, model-tiers and living-spec pins that encoded wrap-up's reviewer dispatch were inverted, not weakened; affected run 20 files, every failure already on the Windows baseline
> Surface: none

### Slice 5/6 — Closure loop: PR, CI, conflicts
- [x] Closure loop: PR, CI, conflicts <!-- task-id: plan.specs-quality-receipt-closure-md.closure-loop-pr-ci-conflicts --> — Slice 5/6 of #163: Wrap-up drives `closure.py` from Step 4 on, through commit, push, PR, mergeability, CI watch and bou… ([#189](https://github.com/Joaovsales/jplugin-agentic-development/issues/189)) (blocked-by: plan.specs-quality-receipt-closure-md.closure-engine, plan.specs-quality-receipt-closure-md.wrap-up-reuses-the-receipt)
  [x] TDD: tests/test-doc-conventions.sh, tests/test-routine-step-ledger.sh § closure PR — from Step 4 on wrap-up performs the actions `closure.py step` prints, state under the git common dir; commits never use `--no-verify`; the PR body carries `Quality receipt:` and `## Closure` and still passes the linkage check -> Step 7 rewritten around the engine (AC 9)
  [x] TDD: tests/test-doc-conventions.sh § closure CI — `gh pr view --json mergeable`, `gh pr checks <n> --watch --required` as a background task with the all-checks fallback and 30-min budget, `gh run view --log-failed` to `/debug`, re-entry through Step 4 and Step 6, 2 rounds; `ci: none` only after the registration window with no `pull_request` workflow; each repair commit adds a `## Session Summary … — closure repair <n>` line -> CI watch and repair section (AC 10)
  [x] TDD: tests/test-doc-conventions.sh § closure conflicts — on CONFLICTING or a non-fast-forward push wrap-up merges with no `rebase` and no `--force`, 1 round, aborts an unresolved merge -> conflict repair section; Push Failure Handling row no longer says `pull --rebase` (AC 11)

> Handover: landed 6006f19..693e3ed (merged at 5cd65a3) — Step 7 opens with `### The Closure Loop` (the `closure.py step` call, state under the git common dir, an action → section → observation table); `### Commit & Push`, `### The Pull Request` (body carries `Quality receipt:` and `## Closure`), `#### Mergeability`, `#### CI Watch and Repair`, `#### Conflict Repair`; Push Failure Handling's non-ff row routes to Conflict Repair, never `pull --rebase`
> Do not re-derive: `debug: fixed` is reported once the fix is committed and the engine routes it through `check-receipt`, `run-suite`, `commit-push`; `BEHIND` is `mergeStateStatus`, never a trigger; every closure end routes through Step 8.5
> Surface: none

### Slice 6/6 — Closure loop: deploy, record, partial
- [x] Closure loop: deploy, record, partial <!-- task-id: plan.specs-quality-receipt-closure-md.closure-loop-deploy-record-partial --> — Slice 6/6 of #163: Wrap-up verifies deployment or records it as not applicable, writes the closure record, and drafts a… ([#190](https://github.com/Joaovsales/jplugin-agentic-development/issues/190)) (blocked-by: plan.specs-quality-receipt-closure-md.closure-loop-pr-ci-conflicts)
  [x] TDD: tests/test-doc-conventions.sh § closure deploy — `/verify-evidence --scope deployment` when a target applies, `Deployments: not applicable —` otherwise, a moved HEAD re-enters Step 4 once -> deployment step inside the loop (AC 12)
  [x] TDD: tests/test-doc-conventions.sh § closure record — registers record pre-push facts only; the Done report carries `Closure: <complete|partial — state>`; a partial run runs `gh pr ready --undo`; `routines.md` spine step names the quality receipt, not review passes -> Done report, partial path, routines.md (AC 13)
  [x] Verify: this PR's own wrap-up drives the loop to `terminal complete` on green CI and is recorded in `tasks/e2e-log.md` (Decision 13)

> Handover: landed 693e3ed..c0b2c6d (merged) — Step 8 is the `verify-deploy` action (`head-moved` compare, one re-entry, `Deployments: not applicable — <reason>`); `## Done` gains *Recording the closure* (`gh pr edit`) and *Marking a partial PR draft* (`gh pr ready <n> --undo`) and the `Closure:` line; `routines.md` spine names the quality receipt
> Do not re-derive: registers record pre-push facts only (Step 2 says so); the `Closure:` line quotes the engine's `state=`, `reason=` and `draft=`
> Surface: none
> Open: none — PR #191's own `/wrap-up-session` drove the loop to `terminal complete state=record reason=closure recorded` on green CI (entry in `tasks/e2e-log.md`)

## Session Summary — 2026-09-23 [3525c70..5e00630]
- Completed: 6 slices of `## Plan: quality-receipt-closure` (filed as issues, refs #163 and #162), with every TDD row done; slice 6's `Verify:` row stays open because it is this PR's own closure run (Decision 13); quality-gate fixes: receipt.py refuses a non-hex fingerprint; HOLD routes through the `approve` phase and the receipt is re-checked; a closure run ends at `done` and keeps `pr_open`; corrupt state and receipt files are handled
- Pending: none in this plan; the issues close on merge through #191's `Closes` lines
- Carry-forward (reported, not applied; recorded in receipt 39e94696): the base choice duplicated across `check --base`, `write` and Base Branch Detection; the gate's file list rebuilt by hand (no `receipt.py paths`); the `quality-gate` action carries no parent or delta paths; `key=value` output with spaces in values; destination strings parsed twice in closure.py; one shared `outcome.json` path; a corrupt receipt reported as `stale schema`; `build/SKILL.md` Phase 3 still says "all 3 phases"; the installed plugin copy of `/wrap-up-session` predates this branch until the plugin is reinstalled

## Plan: wrap-up-phases
> Spec: specs/wrap-up-phases.md

### Slice 1/7 — Extract spec reconciliation
- [x] Extract spec reconciliation <!-- task-id: plan.specs-wrap-up-phases-md.extract-spec-reconciliation --> — Slice 1/7 of specs/wrap-up-phases.md: the Step 3.2 detail moves to references/spec-reconcile.md and its prose tests are… ([#195](https://github.com/Joaovsales/jplugin-agentic-development/issues/195))
  [x] TDD: test-living-spec-reconciliation prose tokens read references/spec-reconcile.md and SKILL.md links it (AC 3) -> move outcome table, semantic rule, legacy migration, derive-id upsert, write-policy table and report format out of SKILL.md

> Handover: landed 6d370d1 — the reconciliation procedure (outcomes, semantic rule, migration, deferred tasks, write policy, report) lives in `references/spec-reconcile.md`, headings promoted to `##`; SKILL.md keeps the discover command, the one-outcome rule, the `task-registry.py upsert --derive-id` line and the STOP
> Do not re-derive: test-living-spec-reconciliation reads prose from `$SR`; only the heading-order (placement) loop still reads `$WU` and is keyed to `## Step N` — slice 4 re-keys it. The reference's STOP line names the terminal PR assertion in plain text; slice 4 turns it into a § citation once the heading exists
> Surface: none

### Slice 2/7 — Extract routine-only wrap-up rules
- [x] Extract routine-only wrap-up rules <!-- task-id: plan.specs-wrap-up-phases-md.extract-routine-only-wrap-up-rules --> — Slice 2/7 of specs/wrap-up-phases.md: routines.md gains ## Wrap-up on a routine branch and its tests are repointed ([#196](https://github.com/Joaovsales/jplugin-agentic-development/issues/196)) (blocked-by: plan.specs-wrap-up-phases-md.extract-spec-reconciliation)
  [x] TDD: routine-wrapup, step-ledger, escalation-handoff and sweep-routines tokens read routines.md § Wrap-up on a routine branch (AC 2) -> move fix-escalation terminal, ledger rows, draft/linkage table, routine/fix e2e handoff, unattended detection

> Handover: landed 5dc3647 — `references/routines.md` § *Wrap-up on a routine branch* (before § *Edge cases*) holds the fix-escalation terminal, step-ledger rows, branch parsing, the draft/linkage table, the `routine/fix` e2e handoff and unattended detection; SKILL.md keeps one-line pointers citing each `###` by name
> Do not re-derive: the section's intro must not name `/wrap-up-session` — test-routines-contract cuts the `tidy` steps section up to the next `###`, which now runs into this intro. The moved text still says "Step 8.5" (fix terminal, unattended detection); slice 4 renames it. The multi-issue `Closes #A, closes #B` paragraph stayed in SKILL.md for slice 3
> Surface: none

### Slice 3/7 — Extract closure actions
- [x] Extract closure actions <!-- task-id: plan.specs-wrap-up-phases-md.extract-closure-actions --> — Slice 3/7 of specs/wrap-up-phases.md: references/closure-actions.md holds one section per action after pr-sync; negativ… ([#197](https://github.com/Joaovsales/jplugin-agentic-development/issues/197)) (blocked-by: plan.specs-wrap-up-phases-md.extract-routine-only-wrap-up-rules)
  [x] TDD: doc-conventions CI/mergeability/conflict/deploy/record/mark-draft cuts read references/closure-actions.md (AC 2, 3) -> move those sections plus PR re-sync, linkage, handovers, push-failure table
  [x] TDD: review-context and model-tiers negative checks also scan the new reference files (AC 2) -> extend the file lists; add closure-actions.md to instruction-budget's .claude/project.md allowlist

> Handover: landed 723b1f1 — `references/closure-actions.md` holds `##` Handovers, Issue linkage, PR re-sync, Push failures, Mergeability, CI watch and repair, Conflict repair, Deployment verification, Recording the closure, Marking a partial PR draft; SKILL.md's closure-loop table cites each by `§ *Name*`, and § The Pull Request keeps the only `gh pr create`
> Do not re-derive: test-doc-conventions reads these through `ca_section` (cut at the next `## `) and `flat_ca`; test-routine-wrapup's `$ca` must count zero `gh pr create`. The moved text still says "Step 4", "Step 6", "Step 8.5", "§ Done" and the CI/deploy tests still pin "re-enters Step 4" / "Step 6" — slice 4 renames both sides together. `.claude/project.md` is named in § Deployment verification, so closure-actions.md joined the instruction-budget allowlist
> Surface: `undeclared: tasks/todo.md` (the slice-2 close commit); `untouched: tests/test-skill-invocation-chain.sh` — nothing it pins moved in this slice

### Slice 4/7 — Rewrite SKILL.md into five phases
- [x] Rewrite SKILL.md into five phases <!-- task-id: plan.specs-wrap-up-phases-md.rewrite-skill-md-into-five-phases --> — Slice 4/7 of specs/wrap-up-phases.md: five named phases, E2E coverage in Reconcile, one exits table, SKILL.md at most 3… ([#198](https://github.com/Joaovsales/jplugin-agentic-development/issues/198)) (blocked-by: plan.specs-wrap-up-phases-md.extract-closure-actions)
  [x] TDD: instruction-budget asserts SKILL.md ≤300 lines and exactly the five ## phases, no ## Step heading (AC 1) -> rewrite SKILL.md under Bookkeeping/Reconcile/Gate/Ship/Done
  [x] TDD: skill-invocation-chain and living-spec heading-order checks require maintain-verification < e2e < Quality receipt < Full suite (AC 4) -> move E2E coverage into Reconcile
  [x] TDD: routine-wrapup exits loop asserts exactly 6 exits, each section naming § Terminal PR assertion (AC 5) -> single exits table keyed by section name

> Handover: landed 22c381e — SKILL.md is exactly 300 lines under `## Bookkeeping`/`## Reconcile`/`## Gate`/`## Ship`/`## Done`; `### E2E coverage` sits in Reconcile; the exits table keys six rows by `§ *Section*`; the closure-loop action table moved to `closure-actions.md` § *Action map* and the local merge to § *Local worktree merge*. Section names callers cite: No-change exit, Learnings, Task register, Bug documents and project context, Shortcut ledger, Spec reconciliation, Changed verification map, E2E coverage, The closure loop, Quality receipt, Full suite, Commit and push, The Pull Request, Worktree integration, Terminal PR assertion, Report
> Do not re-derive: the budget is spent to the line — anything added to SKILL.md must be paid for elsewhere. Base-branch detection folded into § *No-change exit*. Callers (yolo, auto-push) must now name a **Terminal PR assertion — unattended** row: routines.md § *Unattended detection* already says so. `grep -i` aborts (exit 134) on this Windows host, so the two `maintains before e2e` failures in test-skill-invocation-chain are environmental; the new ordered check uses `grep -F`
> Surface: [SURFACE] +references/closure-actions.md, +references/routines.md, +references/spec-reconcile.md | reason: their "Step N" pointers had to become § names in the same commit as the headings they named

### Slice 5/7 — Repoint caller override tables
- [x] Repoint caller override tables <!-- task-id: plan.specs-wrap-up-phases-md.repoint-caller-override-tables --> — Slice 5/7 of specs/wrap-up-phases.md: the yolo and auto-push override tables cite wrap-up sections by name and drop dea… ([#199](https://github.com/Joaovsales/jplugin-agentic-development/issues/199)) (blocked-by: plan.specs-wrap-up-phases-md.rewrite-skill-md-into-five-phases)
  [x] TDD: routine-wrapup requires yolo and auto-push to name § Terminal PR assertion and carry no "Step 5.1" / "MUST-FIX" row (AC 7) -> rewrite both override tables and the "4 parallel passes" line

> Handover: landed 0f28a9e — yolo and auto-push override tables are keyed by wrap-up section (E2E coverage, Quality receipt, Commit and push, closure-actions.md Deployment verification, Terminal PR assertion — unattended); the Apply Gate and MUST-FIX commit-gate rows are gone, their `gated_auto` rule lives in the Quality receipt row; auto-push no longer claims "4 parallel passes"; both cite § *Worktree integration* instead of Step 7.5
> Do not re-derive: test-doc-conventions M2 still needs `gated_auto` in both callers — keep it in the Quality receipt row. The caller loop in test-routine-wrapup resolves every cited § against wrap-up's headings, so a renamed wrap-up section fails there first
> Surface: none

### Slice 6/7 — Repoint remaining step citations
- [x] Repoint remaining step citations <!-- task-id: plan.specs-wrap-up-phases-md.repoint-remaining-step-citations --> — Slice 6/7 of specs/wrap-up-phases.md: every other wrap-up step-number reference becomes a § citation ([#200](https://github.com/Joaovsales/jplugin-agentic-development/issues/200)) (blocked-by: plan.specs-wrap-up-phases-md.rewrite-skill-md-into-five-phases)
  [x] TDD: doc-conventions greps .agents, .claude, README, AGENTS.md for `wrap-up… Step N` / `§ 5.1` and finds nothing; test-citations resolves each new § (AC 6) -> rewrite build, quality-gate, tidy, memory-maintain, verify-evidence, sync, system-design-planning, closure.py docstring, pre-push comment, test-closure label

> Handover: landed d186ef1 — build, quality-gate, tidy, memory-maintain, verify-evidence, system-design-planning, the closure.py docstring, the pre-push comment, the test-closure label and AGENTS.md now cite `/wrap-up-session` § *Name*; system-design-planning's Apply Gate cite points at `.agents/skills/quality-gate/SKILL.md` § *Apply Gate*, where the gate now lives
> Do not re-derive: test-doc-conventions' last block flattens every tracked file under .agents, .claude/agents, README.md and AGENTS.md, fails on `wrap-up… (Step N` / `§ 5.1` across line breaks, and resolves each `/wrap-up-session` § citation against the SKILL.md and references headings (non-vacuous at ≥8). sync/SKILL.md needed no edit
> Surface: [SURFACE] +AGENTS.md | reason: its § Workflow cited `/wrap-up-session` Step 6 and the AC grep covers it; [SURFACE] +.agents/skills/verify-deployment/SKILL.md | reason: its push-failure citation pointed at Step 7 — slice 7 rewrites the table itself

### Slice 7/7 — Fix behavioral drift in callers
- [x] Fix behavioral drift in callers <!-- task-id: plan.specs-wrap-up-phases-md.fix-behavioral-drift-in-callers --> — Slice 7/7 of specs/wrap-up-phases.md: verify-deployment merges, persona and lane wording corrected, spec diagram updated ([#201](https://github.com/Joaovsales/jplugin-agentic-development/issues/201)) (blocked-by: plan.specs-wrap-up-phases-md.repoint-remaining-step-citations)
  [x] TDD: doc-conventions forbids `pull --rebase` in verify-deployment (AC 8) -> its push-failure table merges per § Conflict repair
  [x] TDD: agents test forbids "dispatched by /wrap-up-session" in both code-reviewer copies (AC 9) -> edit both descriptions
  [x] TDD: doc-conventions extends the "review passes" ban from routines.md to task-registry/lanes/*.md and README (AC 10) -> reword lanes, README flow line, quality-receipt-closure step diagram

> Handover: landed 498f26a — verify-deployment's non-fast-forward row merges `origin/<branch>` (never rebase, never force) citing closure-actions.md § *Conflict repair*; both code-reviewer copies name only /quality-gate; the seven lane files and README say wrap-up checks the quality receipt; the quality-receipt-closure spec's interaction diagram, contract rows and implementation paths name wrap-up sections
> Do not re-derive: the wrap-up description changed too (it claimed code review), so README's rendered skills table was re-run with scripts/render-skills-table.py. The README flow still lists /security-scan as a step before wrap-up although the gate's phase 3 owns it now — outside this spec, left alone
> Surface: [SURFACE] +.agents/skills/wrap-up-session/SKILL.md | reason: its frontmatter description is the source README's table renders from

## Session Summary — 2026-09-28 [8ae3346..c1c3133]
- Completed: wrap-up-phases slices 1–7 (specs/wrap-up-phases.md); quality-gate fixes (1b116e8, c1c3133); spec reconciliation of 4 specs that cited wrap-up by step number
- Pending: none in this plan
- Carry-forward: README's flow still lists /security-scan as its own step before wrap-up, although /quality-gate phase 3 now runs it; specs outside the reconciliation candidates (lightpanda-browser-adoption, omc-practices-adoption, workflow-insights-improvements, wrap-up-gate-and-tdd-fold) still cite old wrap-up step numbers in historical context

## Plan: codex-scout-routing
> Spec: specs/codex-scout-routing.md
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/158

### Slice 1/6 — Policy contract and resolver
- [x] Policy contract and resolver <!-- task-id: plan.specs-codex-scout-routing-md.policy-contract-and-resolver --> — Slice 1/6 of #158: Versioned #157 policy foundation resolves Codex lanes and roles and explains unsupported mappings ([#224](https://github.com/Joaovsales/jplugin-agentic-development/issues/224))
  [x] TDD: policy fixtures reject unknown schema versions, duplicate role routes, unsupported model/effort pairs, and ambiguous lanes; known Codex roles resolve to semantic tiers with a complete explanation (AC 1) -> add `config/agent-policy.toml`, parser/resolver, and `scripts/agent-policy explain`

> Handover: landed uncommitted from b2b5634 — versioned Codex policy, pure resolver, explain CLI; 54 policy assertions and 20 affected test files pass.
> Do not re-derive: `load_policy` and `resolve` in `scripts/agent_policy/policy.py` own role, lane, floor, model, effort, permission and child-limit resolution; `explorer` and `scout` are Scout profiles.
> Surface: `slice.py check` reports all patterns untouched because it examines committed `base..HEAD` only; working-tree paths are within the declared surface.

### Slice 2/6 — Managed Codex role rendering
- [x] Managed Codex role rendering <!-- task-id: plan.specs-codex-scout-routing-md.managed-codex-role-rendering --> — Slice 2/6 of #158: Native TOML covers canonical roles plus Scout, with correct Ceiling and floor outcomes ([#225](https://github.com/Joaovsales/jplugin-agentic-development/issues/225)) (blocked-by: plan.specs-codex-scout-routing-md.policy-contract-and-resolver)
  [x] TDD: rendered Codex TOML pins `explorer` to Scout `gpt-6-luna` and emits every canonical workflow role with intended effort and permissions (AC 2) -> add Codex emitter behind the policy façade and keep `render-codex.py` as compatibility entry
  [x] TDD: effective-route fixtures prove Ceiling inherits without a global model default and documented floors escalate only when needed (AC 3) -> resolve Codex precedence before rendering or dispatch

> Handover: landed uncommitted from b2b5634 — policy-backed Codex TOML for canonical roles, explorer, scout, and debug-escalation; 58 policy and 23 install assertions pass, with 22 affected test files green.
> Do not re-derive: `debug-escalation` needs its separate model-free profile because `code-debugger.toml` pins Builder and wins over spawn values; inherited Ceiling routes refuse a global default. Slice 3 must preflight Python 3.11 before copying files.
> Surface: `slice.py check` reports all patterns untouched because it examines committed `base..HEAD` only; working-tree changes match the slice surface.

### Slice 3/6 — Safe Codex install and migration
- [x] Safe Codex install and migration <!-- task-id: plan.specs-codex-scout-routing-md.safe-codex-install-and-migration --> — Slice 3/6 of #158: Concurrency default, previewed legacy adoption, backups, and repeatable install ([#226](https://github.com/Joaovsales/jplugin-agentic-development/issues/226)) (blocked-by: plan.specs-codex-scout-routing-md.managed-codex-role-rendering)
  [x] TDD: isolated Codex config gains a three-child concurrency default while a user override and unrelated keys survive; missing or excess caps are diagnosed (AC 6) -> merge the native `[agents]` setting through the Codex adapter
  [x] TDD: exact old generated shape previews and migrates with backup only on opt-in; personal and invalid TOML stay byte-identical; a second install changes nothing (AC 7) -> add classification, preview, safe apply, and installer handoff

> Handover: landed uncommitted from b2b5634 — read-only preview, exact legacy adoption with backup, native three-child cap, personal conflict refusal, Python 3.11 preflight; 49 installer assertions and 27 affected test files pass.
> Do not re-derive: `scripts/agent_policy/install.py` plans and applies changes; `--adopt-legacy` is required for an exact old shape, and both native and legacy cap keys preserve personal overrides. A global subagent default conflicts with Ceiling inheritance.
> Surface: `slice.py check` reports all patterns untouched because it examines committed `base..HEAD` only; working-tree changes match the slice surface.

### Slice 4/6 — How and why Scout dispatch
- [x] How and why Scout dispatch <!-- task-id: plan.specs-codex-scout-routing-md.how-and-why-scout-dispatch --> — Slice 4/6 of #158: `/how` uses managed explorer; `/why` uses an MCP-capable Scout investigator ([#227](https://github.com/Joaovsales/jplugin-agentic-development/issues/227)) (blocked-by: plan.specs-codex-scout-routing-md.managed-codex-role-rendering)
  [x] TDD: static and fixture checks distinguish Codex `/how` explorer from `/why` MCP investigator, retain Claude/Pi wording, and find no concrete Codex model ID in skill prose (AC 4) -> update both skills and the shared routing reference

> Handover: landed uncommitted from b2b5634 — `/how` names managed read-only `explorer` and Ceiling explainer; `/why` names MCP-capable `scout` and Ceiling synthesizer; 59 how/why and 76 model-tier assertions pass, with 27 affected test files green.
> Do not re-derive: the routing reference owns Codex dispatch guidance and points concrete provider mapping to `config/agent-policy.toml`; preserve its fixed `##` headings, keeping Codex detail under `### Codex dispatch`.
> Surface: `slice.py check` reports all patterns untouched because it examines committed `base..HEAD` only; working-tree changes match the slice surface.

### Slice 5/6 — Other Scout dispatch and guidance
- [x] Other Scout dispatch and guidance <!-- task-id: plan.specs-codex-scout-routing-md.other-scout-dispatch-and-guidance --> — Slice 5/6 of #158: Remaining Scout skills and Codex floor dispatch name the effective roles; the install guide shows ro… ([#228](https://github.com/Joaovsales/jplugin-agentic-development/issues/228)) (blocked-by: plan.specs-codex-scout-routing-md.how-and-why-scout-dispatch)
  [x] TDD: plan, build, prd, grilling, and system-design-planning dispatch text follows the shared Codex Scout and floor rules; README shows install, preview, and explain without changing Claude/Pi contracts (AC 5) -> update dispatch guidance and docs

> Handover: landed uncommitted from b2b5634 — Scout dispatch guidance in five skills, strict debugger floor instructions, and README install/preview/adopt/explain/doctor commands; 92 model-tier and 810 doc-convention assertions pass, with 35 affected test files green.
> Do not re-derive: `debug-escalation` is the model-free Codex profile; request Planner on Builder-or-weaker parents and inherit above Builder. `config/agent-policy.toml` owns concrete Codex model IDs; doctor is documented but implemented in slice 6.
> Surface: `slice.py check` reports all patterns untouched because it examines committed `base..HEAD` only; working-tree changes match the slice surface.

### Slice 6/6 — Codex doctor and conformance
- [x] Codex doctor and conformance <!-- task-id: plan.specs-codex-scout-routing-md.codex-doctor-and-conformance --> — Slice 6/6 of #158: Read-only doctor reports effective routes, inherited expense, and missing caps with fixture-backed t… ([#229](https://github.com/Joaovsales/jplugin-agentic-development/issues/229)) (blocked-by: plan.specs-codex-scout-routing-md.safe-codex-install-and-migration, plan.specs-codex-scout-routing-md.other-scout-dispatch-and-guidance)
  [x] TDD: `doctor --harness codex` identifies inherited expensive roles and missing caps with the winning config layer or project agent file, or reports unknown provenance; fixtures cover project agent shadows, project/profile/CLI precedence, render, migration, drift, repeat install, and personal preservation (AC 8) -> add layered installed-config inspection and conformance matrix

> Handover: landed uncommitted from b2b5634 — read-only doctor with layered model/cap provenance, project agent shadows, drift, inherited cost and unknown-layer reporting; 100 policy assertions and 35 affected test files pass.
> Do not re-derive: trusted closest project config beats selected profile and user config; doctor derives visible parent model only when higher layers are known, shows a global child default as the actual Ceiling source, and reports unknown project trust when agent files alone may shadow.
> Surface: `slice.py check` reports all patterns untouched because it examines committed `base..HEAD` only; working-tree changes match the slice surface.

## Session Summary — 2026-09-30 [b2b5634..b2b5634]
- Completed: six `codex-scout-routing` slices (#224–#229), policy-backed Codex Scout rendering, safe install migration, dispatch guidance, and doctor.
- Pending: push, pull request, and CI closure after verification.
- Carry-forward: Claude/Pi emitters and usage receipts remain #159/#164.

## Plan: make-it-simpler
> Spec: specs/make-it-simpler.md

### Slice 1/9 — Rank the seven signals
- [x] Rank the seven signals <!-- task-id: plan.specs-make-it-simpler-md.rank-the-seven-signals --> — Slice 1/9: `signals.py rank` emits the seven signals over a temporary fixture repository, scored and sorted, determinis… ([#212](https://github.com/Joaovsales/jplugin-agentic-development/issues/212))
  [x] TDD: seven-signal fixture repo; assert seven candidates with path, line, verbatim evidence, score formula, sort order (AC 1) -> signals.py rank, one detector per signal
  [x] TDD: rank twice and diff; git status unchanged; empty repo prints candidates [] exit 0 (AC 2) -> sorted, pure output
> Handover: landed 5c60fd1 — `signals.py rank` with seven detectors, `W = 5`, one candidate per (signal, path), fixture repo `tests/fixtures/make-it-simpler/seven/`
> Do not re-derive: the expected order in the test is the score formula by hand; a mutation W=1 fails 2 assertions; byte-identical mirror files count as one home for `duplicate-rule`

### Slice 2/9 — Signal boundaries
- [x] Signal boundaries <!-- task-id: plan.specs-make-it-simpler-md.signal-boundaries --> — Slice 2/9: `--path` matching nothing exits 2; `tests/fixtures/` and `/tidy`-owned findings never surface ([#213](https://github.com/Joaovsales/jplugin-agentic-development/issues/213)) (blocked-by: plan.specs-make-it-simpler-md.rank-the-seven-signals)
  [x] TDD: rank --path matching nothing exits 2 naming it; nothing under tests/fixtures/ ranks (AC 3) -> ls-files check and exclusion
  [x] TDD: unresolved backticked path and retired-skill reference yield no candidate (AC 4) -> exclude /tidy-owned patterns
> Handover: landed 6d06af0 — `--path` refusal, `tests/fixtures/` exclusion and the /tidy skips were built in slice 1's detectors; slice 2 added fixture `docs/f.md` and a nested `tests/fixtures/dup/` plus their pins
> Do not re-derive: mutations (empty EXCLUDED_PREFIXES; an unresolved citation resolved) each fail AC 1 and AC 3 pins
> Surface: every path lies in a declared slice surface; `slice.py check` against the shared base 76d1f97 lists only other slices' files

### Slice 3/9 — Lens references
- [x] Lens references <!-- task-id: plan.specs-make-it-simpler-md.lens-references --> — Slice 3/9: `references/lens.md` (signals, `W`, exclusions) and `references/safe-moves.md` (five practices) ([#214](https://github.com/Joaovsales/jplugin-agentic-development/issues/214)) (blocked-by: plan.specs-make-it-simpler-md.signal-boundaries)
  [x] TDD: lens.md names seven signals, W, the fixtures exclusion and nine /tidy checks (AC 5) -> write references/lens.md
  [x] TDD: safe-moves.md states the five practices (AC 6) -> write references/safe-moves.md
> Handover: landed 6d06af0 — `references/lens.md` (signals table, score, `W`, exclusions) and `references/safe-moves.md` (five numbered practices)
> Do not re-derive: the lens test reads `SIGNALS` from signals.py by AST, so a new signal fails until lens.md defines it
> Surface: every path lies in a declared slice surface; `slice.py check` against the shared base 76d1f97 lists only other slices' files

### Slice 4/9 — Skill body
- [x] Skill body <!-- task-id: plan.specs-make-it-simpler-md.skill-body --> — Slice 4/9: `SKILL.md`: grammar, top-3 fields, significance citation, grilling seeds, safe-moves seeding, unattended seq… ([#215](https://github.com/Joaovsales/jplugin-agentic-development/issues/215)) (blocked-by: plan.specs-make-it-simpler-md.lens-references)
  [x] TDD: frontmatter, <=150 lines, section order; README row (AC 7) -> write SKILL.md, render-skills-table
  [x] TDD: cites the /system-design-planning bar, no restated list (AC 8) -> citation line
  [x] TDD: grammar, top-3 fields, none-today, four seeds, safe-moves seeding (AC 9) -> interactive process
  [x] TDD: unattended sequence, three ends, scope stop (AC 10) -> unattended process
> Handover: landed 6d06af0 — SKILL.md (131 lines with slice 5's section), README row via render-skills-table.py, a ≤150 pin in test-instruction-budget.sh
> Do not re-derive: citations into routines.md use the full `.agents/skills/wrap-up-session/references/routines.md` path so test-citations resolves them
> Surface: every path lies in a declared slice surface; `slice.py check` against the shared base 76d1f97 lists only other slices' files

### Slice 5/9 — Pipeline overrides
- [x] Pipeline overrides <!-- task-id: plan.specs-make-it-simpler-md.pipeline-overrides --> — Slice 5/9: `SKILL.md` owns the `/plan` Step 1, Step 6 and `/build` pre-flight filing overrides; `AGENTS.md` names the t… ([#216](https://github.com/Joaovsales/jplugin-agentic-development/issues/216)) (blocked-by: plan.specs-make-it-simpler-md.skill-body)
  [x] TDD: override table rows for /plan Step 1, Step 6 and /build pre-flight filing; fresh-session rule named; AGENTS.md names /make-it-simpler (AC 11) -> overrides + AGENTS.md sentence
  [x] TDD: yolo, auto-push, task-registry.py and upsert.py unchanged against master (AC 12) -> surface check
> Handover: landed 53fe5d8 — `### 7. Overrides` table in SKILL.md; AGENTS.md step 3 names three exceptions; pins in test-doc-conventions.sh § pipelines
> Do not re-derive: `git diff --quiet master` over yolo, auto-push, task-registry.py and upsert.py is clean
> Surface: every path lies in a declared slice surface; `slice.py check` against the shared base 76d1f97 lists only other slices' files

### Slice 6/9 — Register the simplify routine
- [x] Register the simplify routine <!-- task-id: plan.specs-make-it-simpler-md.register-the-simplify-routine --> — Slice 6/9: Lane file; `kind_precedence`, selector and chain in `config.py`, the template and `docs/task-tracking.md`; t… ([#217](https://github.com/Joaovsales/jplugin-agentic-development/issues/217)) (blocked-by: plan.specs-make-it-simpler-md.skill-body)
  [x] TDD: task-registry lanes simplify: consumer, selects simplify, chain, step 5 PR-body text; catalogue counts (AC 13) -> lanes/simplify.md
  [x] TDD: precedence, selector, chain in config.py, template, docs and routines.md block; selector test pins (AC 14) -> config edits
  [x] TDD: routines.md table row, CONTRACT_ROUTINES, format/parse routine/simplify/12-trim-agents (AC 15) -> routine_branch.py + table row
> Handover: landed 4b785c5 — lanes/simplify.md; `simplify` ranked after design-decision in config.py, docs, template (with the upgrade note) and routines.md; CONTRACT_ROUTINES; the routines table row
> Do not re-derive: test-routine-selectors and test-task-registry fail the same 60 and 39 names as baseline on Windows (gh mock, #129) — the label-fixture pins need Linux CI
> Surface: every path lies in a declared slice surface; `slice.py check` against the shared base 76d1f97 lists only other slices' files
> Open: `task-registry selectors` upstream check names `simplify` missing on GitHub — the operator creates the label

### Slice 7/9 — Routine wrap-up rules
- [x] Routine wrap-up rules <!-- task-id: plan.specs-make-it-simpler-md.routine-wrap-up-rules --> — Slice 7/9: `routines.md` gains the `simplify` steps section, the two branch rows, and the scope stop in § *Fix-escalati… ([#218](https://github.com/Joaovsales/jplugin-agentic-development/issues/218)) (blocked-by: plan.specs-make-it-simpler-md.register-the-simplify-routine)
  [x] TDD: simplify steps section with pre-spine discovery; two branch rows (AC 16) -> routines.md sections
  [x] TDD: Fix-escalation terminal names the simplify scope stop (AC 17) -> routines.md sentence
> Handover: landed 4b785c5 (with slice 6 — shared routines.md hunks) — `### simplify — steps`, two branch rows, the scope stop under § Fix-escalation terminal
> Do not re-derive: the branch rows live in § Draft and linkage, the table under § What the branch tells you (see the [AMBIGUITY] line)
> Surface: every path lies in a declared slice surface; `slice.py check` against the shared base 76d1f97 lists only other slices' files

### Slice 8/9 — Selection precedence
- [x] Selection precedence <!-- task-id: plan.specs-make-it-simpler-md.selection-precedence --> — Slice 8/9: Pins: `simplify`+`tech-debt` → `simplify`; `design-decision`+`simplify` → `plan` ([#219](https://github.com/Joaovsales/jplugin-agentic-development/issues/219)) (blocked-by: plan.specs-make-it-simpler-md.register-the-simplify-routine)
  [x] TDD: simplify+tech-debt selects simplify; design-decision+simplify selects plan (AC 18) -> selector test cases
> Handover: landed 4b785c5 (with slice 6 — shared test file) — `simplify-beats-debt=simplify`, `decision-beats-simplify=plan` in select_routine cases
> Do not re-derive: those two cases are pure Python and pass on Windows
> Surface: every path lies in a declared slice surface; `slice.py check` against the shared base 76d1f97 lists only other slices' files

### Slice 9/9 — Go routing
- [x] Go routing <!-- task-id: plan.specs-make-it-simpler-md.go-routing --> — Slice 9/9: `/go` states `fix` > `perf` > `simplify` > `refactor`, pinned ([#220](https://github.com/Joaovsales/jplugin-agentic-development/issues/220)) (blocked-by: plan.specs-make-it-simpler-md.register-the-simplify-routine)
  [x] TDD: go precedence sentence fix > perf > simplify > refactor pinned (AC 19) -> go/SKILL.md sentence
> Handover: landed ebf3826 — /go precedence sentence `fix` > `perf` > `simplify` > `refactor`, pinned in test-go-lanes.sh
> Do not re-derive: the pin is a static doc test; routing itself is not claimed
> Surface: every path lies in a declared slice surface; `slice.py check` against the shared base 76d1f97 lists only other slices' files

## Session Summary — 2026-09-29 [76d1f97..bcd2562]
- Completed: `/make-it-simpler` built from specs/make-it-simpler.md, all nine slices (#212–#220): signals.py rank, lens and safe-moves references, SKILL.md with its overrides, the `simplify` consumer routine (lane, precedence, selector, chain, branch rows, scope stop), and /go precedence.
- Pending: the GitHub `simplify` label (the operator creates it; `task-registry selectors` names it missing); the HOLD receipt f8a98438 needs a human approval before push.
- Carry-forward: four advisory SHOULD-FIX items in the receipt: the `orphan-or-overlap` name before the first filing, a release note for downstream `kind_precedence` configs, no callee pointer in /plan and /build to named exceptions, and code-red-flag cues dominating the ranking on this repository (D24).

## Plan: visual-e2e-evidence
> Spec: specs/visual-e2e-evidence.md

### Slice 1/5 — Playwright CLI backend
- [x] Playwright CLI backend <!-- task-id: plan.specs-visual-e2e-evidence-md.playwright-cli-backend --> — Slice 1/5: the Playwright CLI runbook, backend order Playwright CLI → Chrome MCP → Lightpanda, and the Chrome-only VISU… ([#205](https://github.com/Joaovsales/jplugin-agentic-development/issues/205))
  [x] TDD: tests/test-e2e-classifier.sh § resolution order — Playwright CLI is order 1 detected by `command -v playwright-cli`, Chrome MCP 2, Lightpanda 3 -> rewrite verify-evidence § Backend resolution (AC 1)
  [x] TDD: tests/test-browser-runbook.sh — loops every `.claude/browsers/*.md`; playwright-cli declares name, fidelity full, screenshot file, detect_command, pinned version, platforms, and the command crib -> write `.claude/browsers/playwright-cli.md` (AC 2)
  [x] TDD: tests/test-e2e-classifier.sh § outcome matrix — row "Chrome MCP only | VISUAL | BLOCKED" and never PASS -> add the matrix row and Failure Handling line (AC 3)
> Handover: landed da65d47 — `.claude/browsers/playwright-cli.md` (pinned 0.1.22, `screenshot: file`, crib smoke-tested headless 2026-09-29); verify-evidence § Backend resolution is Playwright CLI → Chrome MCP → Lightpanda → none with Detected-by and Screenshot columns; matrix row and Failure Handling line for Chrome-only VISUAL → `BLOCKED`
> Do not re-derive: every runbook now declares `screenshot: file|session|none` (lightpanda is `none`); the crib's screenshot is `playwright-cli screenshot --filename=tasks/e2e-artifacts/<short-sha>/<AC-id>.png`; `playwright-cli` writes `.playwright-cli/` in the CWD on every command; Playwright MCP is gone from the order, not demoted
> Surface: undeclared `.claude/browsers/lightpanda.md` (stale "behind Chrome MCP and Playwright MCP" prose + the new `screenshot: none` key the shared contract requires)

### Slice 2/5 — Screenshot evidence check
- [x] Screenshot evidence check <!-- task-id: plan.specs-visual-e2e-evidence-md.screenshot-evidence-check --> — Slice 2/5: the Screenshot: line and "no file, no PASS" in Evidence Format and Iron Law 5, e2e_evidence.py check, and th… ([#206](https://github.com/Joaovsales/jplugin-agentic-development/issues/206)) (blocked-by: plan.specs-visual-e2e-evidence-md.playwright-cli-backend)
  [x] TDD: tests/test-e2e-evidence.sh § prose — Evidence Format carries `Screenshot: tasks/e2e-artifacts/<short-sha>/<AC-id>.png` and Iron Law 5 names "without its PNG" -> edit verify-evidence § Evidence Format and Iron Laws (AC 4)
  [x] TDD: tests/test-e2e-evidence.sh § check — fixture logs: all present → exit 0 silently; missing line / missing file → non-zero naming entry + AC; DOM-FUNCTIONAL and BLOCKED ignored -> `scripts/e2e_evidence.py check [--log]` (AC 5)
  [x] TDD: tests/test-e2e-evidence.sh § gitignore — both .gitignore files carry `tasks/e2e-artifacts/` and `.playwright-cli/` -> add the entries (AC 12)
> Handover: landed b1bec22 — `verify-evidence/scripts/e2e_evidence.py check [--log PATH] [--sha SHORT ...]`; Evidence Format gains the VISUAL PASS example with `Screenshot:`; Iron Law 5 extended; both .gitignore files ignore `tasks/e2e-artifacts/` and `.playwright-cli/`
> Do not re-derive: exit 0 silent / 1 one stderr line per entry (`<log>:<line>: <entry heading> — <AC>: <reason>`) / 2 missing log; paths resolve from CWD (run from repo root); `--sha` matches the trailing short-sha of the `## ` heading — pass it at wrap-up, because older VISUAL PASS entries predate screenshots; the real log passes unscoped today
> Surface: none (per-commit); the base-relative `check` lists other slices' files

### Slice 3/5 — Evidence branch publisher
- [x] Evidence branch publisher <!-- task-id: plan.specs-visual-e2e-evidence-md.evidence-branch-publisher --> — Slice 3/5: publish_evidence.py pushes PNGs to the orphan e2e-evidence branch and prints the PR section, with opt-out, n… ([#207](https://github.com/Joaovsales/jplugin-agentic-development/issues/207))
  [x] TDD: tests/test-publish-evidence.sh § publish — bare-repo remote: first run creates the orphan branch, a second run adds a child commit, no force-push, feature HEAD and tree untouched, one commit-pinned `?raw=true` image per PNG -> `publish_evidence.py` via a temporary GIT_INDEX_FILE + commit-tree + push (AC 7)
  [x] TDD: tests/test-publish-evidence.sh § skip paths — no PNGs → no output, no push; `E2E evidence: local` or a non-GitHub origin → local paths only, no push -> config and remote parsing (AC 8)
  [x] TDD: tests/test-publish-evidence.sh § race — remote advanced between fetch and push → one rebuild + retry succeeds; a second rejection → non-zero exit and `evidence: publish failed` -> retry-once loop (AC 9)
> Handover: landed 244d83b — `wrap-up-session/scripts/publish_evidence.py [--repo DIR] [--sha SHORT ...]` (default HEAD short-sha); stdout = PR-body section only (`## Visual evidence` / `## Visual evidence (local only)` / empty); stderr = one `evidence:` line (`published <n> to <o/r>[ — public repo]`, `local <n>`, `none`, `publish failed (<git error>)`); exit 1 only on publish failed
> Do not re-derive: plumbing via temp GIT_INDEX_FILE, never touches the feature branch; retry once from a fresh fetch; no force-push anywhere; public marker from `gh api repos/<o/r> --jq .private`
> Surface: none
> Open: [AMBIGUITY] publishes every PNG under tasks/e2e-artifacts/<sha>/ for --sha, not every Screenshot: path in the log (picked A — the log is append-only across sessions)

### Slice 4/5 — Wrap-up wiring
- [x] Wrap-up wiring <!-- task-id: plan.specs-visual-e2e-evidence-md.wrap-up-wiring --> — Slice 4/5: § E2E coverage runs the check; § The Pull Request embeds the evidence section and reports evidence: ([#208](https://github.com/Joaovsales/jplugin-agentic-development/issues/208)) (blocked-by: plan.specs-visual-e2e-evidence-md.screenshot-evidence-check, plan.specs-visual-e2e-evidence-md.evidence-branch-publisher)
  [x] TDD: tests/test-e2e-evidence.sh § wrap-up — § E2E coverage names `e2e_evidence.py check` and routes a failure to the run/acknowledge prompt -> edit wrap-up § E2E coverage (AC 6)
  [x] TDD: tests/test-publish-evidence.sh § wrap-up — § The Pull Request runs the publisher before `gh pr create` and on re-sync, and the report has an `evidence:` line with a public-repo marker -> edit wrap-up § The Pull Request and the report template (AC 10)
  [x] Verify: affected tests green at the slice checkpoint; the full suite (AC 13) is `/wrap-up-session` § *Full suite*, never re-run here
> Handover: landed f678ff6 — § E2E coverage step 1 runs `e2e_evidence.py check --sha <short-sha>` and a named entry counts as missing (existing run/acknowledge prompt); § The Pull Request puts `publish_evidence.py` stdout in the body before the PR is created and on every re-sync, a publish failure never blocks the PR; the Report gains `- Evidence:`
> Do not re-derive: wrap-up SKILL.md sits at its 300-line budget (test-instruction-budget) — the `gh pr create` fence was inlined to pay for the additions, and `gh pr create` must still appear exactly once (test-routine-wrapup AC7); `references/closure-actions.md` § PR re-sync was not edited
> Surface: [SURFACE] +tests/test-e2e-evidence.sh, +tests/test-publish-evidence.sh | reason: the slice's own TDD rows pin AC 6 and AC 10 there; AC 13's full suite belongs to /wrap-up-session § Full suite

### Slice 5/5 — Optional Playwright install
- [x] Optional Playwright install <!-- task-id: plan.specs-visual-e2e-evidence-md.optional-playwright-install --> — Slice 5/5: install.sh installs the pinned @playwright/cli and Chromium, or prints a NOTE when npm is missing ([#209](https://github.com/Joaovsales/jplugin-agentic-development/issues/209))
  [x] TDD: tests/test-install-sh.sh § playwright — stubbed npm on PATH: installs the pinned @playwright/cli, then runs install-browser chromium; no npm → NOTE and exit 0 -> new optional install.sh step (AC 11)
> Handover: landed 91098b8 — install.sh step 6b installs `@playwright/cli@0.1.22` then `playwright-cli install-browser chromium`; no npm / npm failure / browser failure → NOTE, exit 0
> Do not re-derive: `PLAYWRIGHT_CLI_VERSION` in install.sh and `pinned_version` in the runbook must move together; tests/test-install-sh.sh `SAFE_PATH` is now a symlink farm excluding npm/npx/node/playwright-cli because `/usr/bin/npm` exists on this machine — any new functional case inherits that guard
> Surface: none


## Session Summary — 2026-09-29 [b2b5634..51045d1]
- Completed: 5 slices / 14 TDD rows of `## Plan: visual-e2e-evidence` (#205–#209); design-review fixes 05c7234, 204992e, 51045d1
- Pending: none in this plan
- Carry-forward: receipt 964a2096 GO with two NITPICKs (END_MARKER duplicated from session-start.sh; visibility_marker mixes query and punctuation). No real VISUAL walkthrough with playwright-cli yet — the smoke test covered the crib, not a spec AC.

## Plan: plugin-staleness-check
> Spec: specs/plugin-staleness-check.md

### Slice 1/2 — Stale plugin banner block
- [x] Stale plugin banner block <!-- task-id: plan.specs-plugin-staleness-check-md.stale-plugin-banner-block --> — Slice 1/2: the banner prints the update commands for every stale relevant record, silent otherwise ([#210](https://github.com/Joaovsales/jplugin-agentic-development/issues/210))
  [x] TDD: Stale plugin: user record behind the marketplace clone prints headline, marketplace update and plugin update once each -> record parser + clone-HEAD comparison (AC 1)
  [x] TDD: Stale plugin: project record for this path prints --scope project; another path's record prints nothing -> projectPath normalisation (AC 2)
  [x] TDD: Stale plugin: clone current but matching remote ref ahead prints the block -> remote-ref ancestry check (AC 3)
  [x] TDD: Stale plugin: current, sha-less, missing, malformed, non-adopting all silent and banner completes -> guards (AC 4, 5)
  [x] TDD: Stale plugin: same version at the newer template prints the not-bumped note and user reinstall, no update line -> version comparison (AC 6)
  [x] TDD: Stale plugin: the block adds no fetch/ls-remote/curl -> structural assertion (AC 7)

> Handover: landed 83954b1..378f169 — `# ── Stale Plugin Install Check` block in .agents/hooks/session-start.sh (before Code Graph Check) + 36 fixture assertions in tests/test-session-start.sh; 172/172 pass
> Do not re-derive: records are parsed in ONE awk pass (`relevant_records`) because per-field sed cost ~8 s of banner on Windows (7 worktree records in the real file); the block now adds ~2 s here. `git show <ref>:<path>` needs `MSYS_NO_PATHCONV=1` under Git Bash or the version reads empty. When several templates are ahead the highest `version` is named
> Surface: none (slice.py check rc 0)
> Open: this clone's `origin` is the pre-rename slug `coding-agent-workflow`, so per the spec's input rule only the marketplace clone is consulted here until `git remote set-url` (README already says to)

### Slice 2/2 — Plugin version bump guard
- [x] Plugin version bump guard <!-- task-id: plan.specs-plugin-staleness-check-md.plugin-version-bump-guard --> — Slice 2/2: the suite fails a payload change without a version bump; README states the measured rule ([#211](https://github.com/Joaovsales/jplugin-agentic-development/issues/211))
  [x] TDD: Version guard: payload diff without an increase fails, with an increase passes, no base skips -> base resolution + semver compare in test-plugin-manifest.sh; bump plugin.json (AC 8)
  [x] TDD: Version guard: README § Releasing skills names the measured no-op and the enforced bump -> README edit (AC 9)

> Handover: landed 378f169..a7c2f10 — § 10 version guard in tests/test-plugin-manifest.sh (7 fixture cases + this tree + 3 README prose checks, 38/38), plugin.json 1.1.0 -> 1.2.0, README § Releasing skills
> Do not re-derive: base = $PLUGIN_VERSION_BASE, else HEAD^1 when HEAD is on origin/master, else merge-base; CI has fetch-depth 0 so origin/master exists there. Mutation probe (version back to 1.1.0) makes the real-tree assertion fail — the guard bites. Every future payload PR must bump
> Surface: none (slice.py check rc 0)

## Session Summary — 2026-09-29 [b2b5634..bfeed2b]
- Completed: plugin-staleness-check slices 1–2 (#210 stale-plugin banner block, #211 version bump guard + 1.2.0); quality-gate fixes 0cd8495 (hex-only sha), bfeed2b (.agents/references in the payload, one marketplace name, drift branch reused)
- Pending: none in this plan
- Carry-forward: this clone's `origin` still uses the pre-rename slug `coding-agent-workflow`, so the banner's remote-ref check does not fire here until `git remote set-url origin https://github.com/Joaovsales/jplugin-agentic-development.git`; unresolved SHOULD-FIX: the stale block's helpers talk through STALE_* globals (session-start.sh newest_behind/note_stale_record); payload coverage scan does not yet include plugin.json-declared paths
- [x] duplicate-rule in .agents/skills/tidy/SKILL.md <!-- task-id: simplify.agents-skills-tidy-skill-md.duplicate-rule-in-agents-skills-tidy-skill-md --> ([#231](https://github.com/Joaovsales/jplugin-agentic-development/issues/231))

## Plan: simplify-duplicate-rule-in-agents-skills-tidy-skill-md
> Spec: specs/simplify-duplicate-rule-in-agents-skills-tidy-skill-md.md
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/231

### Slice 1/1 — tidy cites sweep dedupe set
- [x] tidy cites sweep dedupe set <!-- task-id: plan.specs-simplify-duplicate-rule-in-agents-skills-tidy-skill-md-md.tidy-cites-sweep-dedupe-set --> — `/tidy` cites `/sweep` § *2. Read the backlog* instead of restating it
  [x] TDD: the escalation-label sentence appears in exactly one skill, and tidy/SKILL.md cites `/sweep` § *2. Read the backlog* -> replace tidy's dedupe paragraph with the citation (AC 1, 2)
  [x] TDD: `bash tests/test-citations.sh` and `bash tests/affected.sh --run origin/master` match the before-proof -> no further edit (AC 3)
> Handover: landed 6313da7 — `/tidy` § *Filing a Tier 2 finding* cites `.agents/skills/sweep/SKILL.md` § *2. Read the backlog* for the dedupe set; the escalation sentence has one home (sweep:73). Before/after proofs identical: citations 6/6; affected 8/40 red on Windows, the same 152 assertion names.
> Do not re-derive: tidy § *Outputs*' six record sections are pinned by order in tests/test-doc-conventions.sh (tidy AC-11) and stay; sweep § 2 still says "at step 5" and "sweep record" (advisory, out of scope).
> Surface: none

## Session Summary — 2026-09-30 [a849698..6313da7]
- Completed: first `/make-it-simpler` run (interactive): #231, `/tidy` cites `/sweep` § *2. Read the backlog* for the dedupe-set rule (-4 lines, behavior changes: none). Created the GitHub `simplify` label.
- Pending: GitHub labels `design-decision`, `in-progress`, `needs-investigation`, `tech-debt` are missing, so `select`/`claim`/`workflow` refuse on this repo (claim of #231 skipped); installed jplugin 1.1.0 has no `/make-it-simpler`; no `routine-prompts/simplify.md`.
- Carry-forward: ranking is dominated by `code-red-flag` (evidence is just line 501), and `tasks/` logs and specs quoting their skill produce false duplicate-rule/citation-drift hits; `/make-it-simpler` § *Offer the top 3* documents `claim` without the required `--routine`; the `/sweep` § *File* citation in tidy is not checked by either citation checker.
- [x] closure loop cannot leave ci when the base moves after CI passed <!-- task-id: tech-debt.agents-skills-wrap-up-session-scripts-closure-py.closure-loop-cannot-leave-ci-when-the-base-moves-after-ci-passed --> — Once closure.py reaches watch-ci, a late merge conflict (master moved after CI went green) has no transition: {"mergeab… ([#234](https://github.com/Joaovsales/jplugin-agentic-development/issues/234))
- [ ] skill-form citations are never resolved <!-- task-id: tech-debt.tests-test-citations-sh.skill-form-citations-are-never-resolved --> — tests/test-citations.sh resolves only `<path>.md` § *Heading* citations. A `/skill` § *Heading* citation is never check… ([#235](https://github.com/Joaovsales/jplugin-agentic-development/issues/235))

## Session Summary — 2026-10-01 [94d9c99..94d9c99]
- Completed: #232 re-merged with master (#230), plugin 1.3.1; GitHub labels design-decision, in-progress, needs-investigation, tech-debt created; #231 claimed. Follow-ups on `claude/simplify-followups`: signals.py size hits become 1-line cues outside always-loaded files, `tasks/` excluded, `specs/` never a duplicate home (D27); the `claim` command gains `--routine simplify`; `routine-prompts/simplify.md` and its README row (consumer, Planner, daily); plugin 1.3.2.
- Pending: #234 (closure.py cannot leave phase ci on a late base move), #235 (`/skill` § citations unresolved); the app's pinned origin is the repository's old name (the operator re-pins it in the app).
- Carry-forward: sweep § 2 says "at step 5" and "sweep record" though /tidy now cites it (advisory from #232).

## Session Summary — [2026-10-01] [1d7c57a..c2426f5]
- Completed: nine UI design stack slices (#237–#245), their tests, handovers, and independent design review.
- Pending: main repository PR and checks; the private fixture PR CI run and artifact proof passed.
- Carry-forward: downstream UI projects commit their own visual script and generated workflow before their PR publication gate can pass.

## Session Summary — [2026-10-02] [9f192dd..7e9cb22]
- Completed: sanitized and committed three standalone visual-plan design studies; six Playwright browser checks, privacy review, and the full suite passed.
- Pending: PR #248 CI and merge.
- Carry-forward: the studies are comparison artifacts; production visual-plan rendering remains unchanged.

## Plan: lane-plan-handover
> Spec: specs/lane-plan-handover.md

### Slice 1/5 — Rule home in routines
- [x] Rule home in routines <!-- task-id: plan.specs-lane-plan-handover-md.rule-home-in-routines --> — Slice 1/5: § Crossing the plan handover in routines.md maps every crossing; the improve routine prompt cites it ([#250](https://github.com/Joaovsales/jplugin-agentic-development/issues/250))
  [x] TDD: test-routines-contract pins the section naming /auto-push, /yolo, /make-it-simpler as owners and simplify through § Overrides; the ownerless lanes improve/refactor/babysit; the unattended override (no prompt, /build in place, --file without --approve, /system-design-planning too); the interactive handover line; the /build fresh-context citation (AC 1) -> write § Crossing the plan handover next to § The shared spine
  [x] TDD: test-routines-contract pins routine-prompts/improve.md citing the section and not saying "confirm the plan yourself" (AC 2) -> rewrite its step 3 to cite the section

> Handover: landed 1753538 — `### Crossing the plan handover` in routines.md (after § The shared spine) maps all crossings; routine-prompts/improve.md step 3 cites it; 20 AC1/AC2 pins in test-routines-contract.sh
> Do not re-derive: routines.md lives under a `/go`-free host root (test-go-lanes.sh § AC3 host sweep) — name it "the `go` skill", never `/go`; citations must use the full `.agents/skills/wrap-up-session/references/routines.md` path or test-citations.sh cannot resolve them
> Surface: per-commit inside the surface; `check` against base lists the other parallel slices' files

### Slice 2/5 — Go honours the handover
- [x] Go honours the handover <!-- task-id: plan.specs-lane-plan-handover-md.go-honours-the-handover --> — Slice 2/5: /go cites the rule, appends ' — handed over: build prompt', replies before the prompt ([#251](https://github.com/Joaovsales/jplugin-agentic-development/issues/251))
  [x] TDD: test-go-lanes pins go/SKILL.md citing § Crossing the plan handover, the handed-over append, reply-before-prompt, and no "Confirm with 'y'"; AC7 comment names the build prompt (AC 3) -> edit § Overview, § 2 Record, § 3 Run the chain, § 4 Reply

> Handover: landed b5b1264 — go/SKILL.md cites the section in § Overview and § 3, names ` — handed over: build prompt` as the second block edit, § 4 reply precedes the build prompt; "Confirm with 'y'" gone
> Do not re-derive: test-go-lanes.sh AC3 (lane-plan-handover) block loops `$TREES` with `assert_prose_contains`; the AC7 comment now names the build prompt as /plan's gate
> Surface: per-commit inside the surface (the test-go-lanes.sh pins landed with slice 3's commit)

### Slice 3/5 — Lane planner steps cite the rule
- [x] Lane planner steps cite the rule <!-- task-id: plan.specs-lane-plan-handover-md.lane-planner-steps-cite-the-rule --> — Slice 3/5: improve, refactor, babysit planner steps cite the rule ([#252](https://github.com/Joaovsales/jplugin-agentic-development/issues/252)) (blocked-by: plan.specs-lane-plan-handover-md.go-honours-the-handover)
  [x] TDD: test-go-lanes pins each of improve/refactor/babysit citing § Crossing the plan handover and none saying "where the human is asked before code changes" (AC 4) -> edit each planner step; test-lane-catalogue chains unchanged

> Handover: landed 6212e45 — improve/refactor/babysit planner steps cite § *Crossing the plan handover* (full path); "where the human is asked" wording gone; chains unchanged (test-lane-catalogue.sh 247 ok)
> Do not re-derive: lanes.py reads only each step's leading `/skill` token, so step tails are free prose; the citation must not restate the rule (parentheticals were cut per D3)
> Surface: per-commit inside the surface

### Slice 4/5 — Fourth named exception
- [x] Fourth named exception <!-- task-id: plan.specs-lane-plan-handover-md.fourth-named-exception --> — Slice 4/5: AGENTS.md step 3 names four exceptions; the make-it-simpler pin follows the new sentence ([#253](https://github.com/Joaovsales/jplugin-agentic-development/issues/253))
  [x] TDD: test-doc-conventions § pipelines pins AGENTS.md step 3 naming /auto-push, /yolo, /make-it-simpler and an unattended lane run citing the section (AC 5) -> rewrite the named-exceptions sentence; update the existing make-it-simpler pin; instruction budget stays green
  [x] TDD: git diff --quiet master -- .agents/skills/plan .agents/skills/yolo .agents/skills/auto-push .agents/skills/make-it-simpler (AC 7) -> no edit

> Handover: landed 09d56d1 — AGENTS.md step 3 names four exceptions, the fourth an unattended lane run citing the section; AGENTS.md 14856/16384 bytes
> Do not re-derive: the make-it-simpler named-exceptions pin in test-doc-conventions.sh § pipelines matches the new sentence from `/yolo` onward, plus a five-token loop; AC7 holds (`git diff --quiet` on plan/yolo/auto-push/make-it-simpler)
> Surface: per-commit inside the surface (its pins landed with slice 5's commit, which shares the file)

### Slice 5/5 — In-place build dispatches every slice
- [x] In-place build dispatches every slice <!-- task-id: plan.specs-lane-plan-handover-md.in-place-build-dispatches-every-slice --> — Slice 5/5: /build dispatches every slice to a sub-agent when built in the planning session; /build and /slice name the… ([#254](https://github.com/Joaovsales/jplugin-agentic-development/issues/254)) (blocked-by: plan.specs-lane-plan-handover-md.fourth-named-exception)
  [x] TDD: test-doc-conventions § pipelines pins build/SKILL.md pre-flight and slice/SKILL.md § Integration naming an unattended lane run alongside /yolo (AC 6) -> one clause each
  [x] TDD: test-doc-conventions § build pins § Parallel Dispatch Assessment: built in the planning session, every slice (lone or serialized) dispatches to a sub-agent, verification stays central, no sub-agents means inline plus one line; build-prompt sessions unchanged (AC 8) -> one paragraph before the "Otherwise" branch
> Handover: landed fbce2a9 — build/SKILL.md pre-flight and slice/SKILL.md § Integration name an unattended lane run alongside `/yolo` as omitting `--approve`; § Parallel Dispatch Assessment gains the "Built in the session that planned it" paragraph before **Otherwise**
> Do not re-derive: the plugin payload changed, so `.claude-plugin/plugin.json` went 1.4.1 -> 1.4.2 (test-plugin-manifest.sh version guard); slice/SKILL.md § File still says only "`/yolo` omits it" — out of AC6's scope
> Surface: [SURFACE] +.claude-plugin/plugin.json | reason: the version guard fails any payload change without a bump

## Session Summary — [2026-10-06] [2509fa2..984b263]
- Completed: lane-plan-handover, 5/5 slices (#250–#254) with handovers. The quality gate dispatched Phase 4 (verdict GO), and receipt a08fce98 is GO on a WSL affected run of 37/37.
- Pending: the PR's Linux CI run. Reported, not applied: the ownerless-lane list is repeated in go/SKILL.md and AGENTS.md step 3 (SHOULD-FIX, manual), and the AC1 pins in test-routines-contract.sh are scoped to the section, not the bullet (NITPICK, advisory).
- Carry-forward: routine-prompts/plan.md still says "confirm the plan yourself", and slice/SKILL.md § File still names only `/yolo` as omitting `--approve`. Both are outside this spec's ACs.

## Plan: readable-visual-plans
> Spec: specs/readable-visual-plans.md
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/233

### Slice 1/13 — Renderer core
- [x] Renderer core <!-- task-id: plan.specs-readable-visual-plans-md.renderer-core --> — Slice 1/13 of #233: A stdlib markdown-subset renderer that turns any spec into a self-contained page with generic secti… ([#256](https://github.com/Joaovsales/jplugin-agentic-development/issues/256))
  [x] TDD: tests/test-plan-render.sh § failures — a malformed Decisions row, Risks value, duplicate ID and bad diagram line each exit 1 with `<spec>:<line>: <reason>` and write no file -> parser with section validators (AC 2)
  [x] TDD: tests/test-plan-render.sh § tables — fixture tables render as `<table>` with `<th>`, wide tables sit in a scroll container -> markdown table renderer (AC 14)
  [x] TDD: tests/test-plan-render.sh § legacy — a pre-change fixture spec (no IDs, no Summary, ASCII diagram) renders with auto IDs, summary fallback and a collapsed text diagram -> generic section and fallback rules (AC 21)
> Handover: landed b8dec43..c304218 — `plan_render.py` CLI over `plan_md.py` (block parser + inline + generic render), `plan_sections.py` (typed parsers: decisions in both shapes, criteria, build order + prompt, risks, questions), `plan_diagrams.py` (strict flow/sequence parsers, no SVG yet), `plan_model.py` (`analyse` → `Plan`), `plan_page.py` (page assembly, `TYPED` section registry, minimal BASE_CSS); 59 assertions in tests/test-plan-render.sh.
> Do not re-derive: every known section is parsed and validated in slice 1 — later slices only render from `Plan`; `Plan.diagrams` is keyed by fence line; the renderer reconfigures stdout/stderr to UTF-8 (cp1252 consoles); 46/47 existing specs render, and `specs/claude-plugin-manifest.md:477` fails on a genuinely ragged Decisions row (D11), accepted legacy dialects are `AC-1.1`, `AC-2 —`, `1–7` ranges and `settled (<note>)`.
> Surface: none

### Slice 2/13 — Plan theme
- [x] Plan theme <!-- task-id: plan.specs-readable-visual-plans-md.plan-theme --> — Slice 2/13 of #233: The jplugin plan theme, authored with Taste and Impeccable from the minimalist prototype, recorded… ([#257](https://github.com/Joaovsales/jplugin-agentic-development/issues/257)) (blocked-by: plan.specs-readable-visual-plans-md.renderer-core)
  [x] TDD: tests/test-plan-render.sh § theme — the page inlines `design/plan-theme` CSS with light and dark tokens and reads no design-stack path or project DESIGN.md; `design/plan-theme/DESIGN.md` has palette, typography, layout, motion, accessibility and component vocabulary sections -> author the theme with Taste and Impeccable, inline at render (AC 20)
> Handover: landed c304218..eff78db — `design/plan-theme/plan.css` (light/dark/print tokens and the whole component vocabulary) and `DESIGN.md` (palette, typography, layout, motion, accessibility, vocabulary, authoring record); `plan_page.theme_css()` inlines it from `<plugin root>/design/plan-theme/plan.css` and fails loudly when absent.
> Do not re-derive: later slices cannot edit `design/plan-theme/**` until slice 12, so build against the class names already in plan.css — `.card .card-<type>` with `.card-head > .card-icon[aria-hidden] .card-label .card-id .chip`, `details.card-more > dl`, `.chosen`, `.callout-wrong`, `.lvl-H/M/L`, `.cards`, `.ac-list`, `.strip > a.stat`, `.blockers`, `.shell > nav.toc > details.toc-menu`, `.controls .btn[aria-pressed]`, `figure.diagram > .diagram-scroll > svg` (`.node/.node-new/.node-changed/.node-blocked`, `.edge`, `.lane`, `.lifeline`, `.msg/.msg-reply`, `.frame`), `.card-prompt.not-ready`, `.review`, `body.only-blockers` with `.has-blockers`/`.is-blocker`; every hue clears 4.5:1 on every background in both themes (calculated).
> Surface: undeclared tasks/todo.md — the slice-1 close commit, plan bookkeeping only
> Open: Taste/Impeccable were not installed here, so no fresh detector pass ran ([AMBIGUITY] logged); the owner's screenshot review is the gate.

### Slice 3/13 — Decision and criteria cards
- [x] Decision and criteria cards <!-- task-id: plan.specs-readable-visual-plans-md.decision-and-criteria-cards --> — Slice 3/13 of #233: Decision cards in both table shapes, the AC checklist with slice coverage, the lead summary, the su… ([#258](https://github.com/Joaovsales/jplugin-agentic-development/issues/258)) (blocked-by: plan.specs-readable-visual-plans-md.plan-theme)
  [x] TDD: tests/test-plan-render.sh § decisions — both Decisions shapes render cards with ID, status chip and chosen option visible and the body in a disclosure; no-ID tables auto-number as settled -> decision parser and card (AC 4)
  [x] TDD: tests/test-plan-render.sh § criteria — each AC shows its covering slices; an unnamed AC carries `uncovered` -> AC parser joined with the Build Order ACs column (AC 5)
  [x] TDD: tests/test-plan-render.sh § blockers — Blockers lists exactly open decisions, blocking questions, uncovered ACs and unmitigated high risks; strip counts link to sections -> computed panel (AC 8)
> Handover: landed b6a41a5..5b027b1 — `plan_cards.py` (the `COMPONENTS` icon/label registry, `head`/`chip`, decision and criterion cards, lead, strip, Blockers); `plan_model.py` gains `Blocker`, `anchor()`, `coverage()`, `blockers()`; `plan_page.py` assigns section ids once (`section_slugs`, `RESERVED`) and renders `## Summary` only as the lead; fixtures `full.md` (every component type) and `plan-shape.md`.
> Do not re-derive: card ids come from `anchor(id)` (`D2`→`d2`, `AC1.1`→`ac1-1`); slice cards must use `id="slice-<n>"` because AC coverage already links there; `full.md` Blockers are exactly D2, Q1, AC3, R2; an unsliced spec (no Build Order) marks no AC uncovered and says it has not been sliced; open items = open decisions + all live questions; assertions on class names must match the card markup, not the bare class, since the inlined CSS names every class too.
> Surface: none

### Slice 4/13 — Diagrams
- [x] Diagrams <!-- task-id: plan.specs-readable-visual-plans-md.diagrams --> — Slice 4/13 of #233: Inline SVG for the Build Order dependency DAG and for `flow` and `sequence` fences, with strict DSL… ([#259](https://github.com/Joaovsales/jplugin-agentic-development/issues/259)) (blocked-by: plan.specs-readable-visual-plans-md.decision-and-criteria-cards)
  [x] TDD: tests/test-plan-render.sh § dag — Build Order renders an SVG with one linked, named node per slice in dependency layers -> layered DAG generator (AC 9)
  [x] TDD: tests/test-plan-render.sh § flow-sequence — flow and sequence fixtures render SVG with caption, title, desc, new/changed styling and alt frames, source in a collapsed disclosure, no script src -> DSL parsers and SVG emitters (AC 10)
> Handover: landed 41e58bd..6546beb — `plan_svg.py` (layered DAG, flow with lanes and new/changed nodes, sequence with lifelines and alt/else frames; `<title>`/`<desc>` on every SVG), `plan_figures.py` (`figure`, `dsl_figure`, `dag_figure`, `diagram_hook`), `plan_build.py` (Build Order section: intro, DAG, `article.card-slice#slice-<n>` cards with a collapsed `Slice details` body, prompt still a plain `<pre>`); `render_blocks(blocks, hook)` lets a hook claim a fence.
> Do not re-derive: slice cards were not assigned to any slice, so they landed here with the DAG; `plan_build.blocked_slices()` and the `blocked` argument of `dag_svg` already exist for slice 5 (blocked nodes get `node-blocked` plus a `blocked` text label, cards get `is-blocked is-blocker` and a chip); slice 7 replaces the `<pre>` prompt in `render_build_order`; the flow gap between layers widens to fit edge labels; the DAG svg is `role="group"` (its nodes are links), flow and sequence are `role="img"`.
> Surface: none

### Slice 5/13 — Risk and question cards
- [x] Risk and question cards <!-- task-id: plan.specs-readable-visual-plans-md.risk-and-question-cards --> — Slice 5/13 of #233: `## Risks` and `## Open questions` cards, their Blockers entries and blocked-slice marks in the DAG. ([#260](https://github.com/Joaovsales/jplugin-agentic-development/issues/260)) (blocked-by: plan.specs-readable-visual-plans-md.diagrams)
  [x] TDD: tests/test-plan-render.sh § risks — risks sort by impact then likelihood with text labels; an unmitigated high risk is in Blockers; `None identified` renders one line -> risk section and card (AC 6)
  [x] TDD: tests/test-plan-render.sh § questions — a blocking question marks its slices in the DAG and appears in Blockers -> question section and DAG mark (AC 7)
> Handover: landed 0ef0b67..d769c2d — `plan_cards.render_risks` (sorted by impact then likelihood, `Likelihood X` / `Impact X` text labels, `No mitigation yet`, slice links, `p.risks-none` single line) and `render_questions` (ringed `?`, `Blocks slice n` / `Blocks nothing` and `Needed from` tags, `blocking` chip); both registered in `plan_page.TYPED`; `full.md` risks now sit in reverse source order so the sort is exercised.
> Do not re-derive: the DAG and slice-card blocked marks already came from slice 4's `blocked_slices`; every blocker card carries `is-blocker` (decisions, ACs, risks, questions, slices) — slice 6's Show only blockers keys on that class plus a section-level `has-blockers`; tag spans use `.meta` styling (no `.tag` rule exists in plan.css).
> Surface: none

### Slice 6/13 — Disclosure and navigation
- [x] Disclosure and navigation <!-- task-id: plan.specs-readable-visual-plans-md.disclosure-and-navigation --> — Slice 6/13 of #233: Open and collapsed defaults, Expand all, Collapse all, Show only blockers, deep links into collapse… ([#261](https://github.com/Joaovsales/jplugin-agentic-development/issues/261)) (blocked-by: plan.specs-readable-visual-plans-md.risk-and-question-cards)
  [x] TDD: tests/test-plan-render.sh § disclosure — approval content has `open`, reference content does not; controls are buttons with accessible names -> disclosure defaults and controls script (AC 12)
  [x] TDD: tests/test-plan-render.sh § deep-links — the page script opens collapsed ancestors on hash and closes the mobile menu on selection -> hash handler and nav script (AC 13)
> Handover: landed befbe6e..d8e4da9 — `plan_page.js` (inlined page script: `openTo` deep links on load/hashchange/same-link click, mobile menu fit and dismissal at 767 px, IntersectionObserver scrollspy with `aria-current`, Expand/Collapse all, Show only blockers, print opens all, `window.planCopy` + `button.copy[data-copy-from]`); `plan_reference.py` (constraint cards with `verify` for inferred sources, contract cards with new/changed chips and copy buttons, data-model cards, reference items); `plan_page.py` rewritten around `body_sections`, `render_toc`, `render_controls`, `COLLAPSED`, `has-blockers`.
> Do not re-derive: constraints, contracts, data models and references were assigned to no slice, so they landed here with their collapsed defaults; Constraints stays tolerant of ragged rows (not a strict AC2 section); copy buttons read `textContent` of the element named by `data-copy-from`, so slice 7's prompt panel only needs `<pre><code id=…>` plus that button; browser spot-check: a `#contract-exporter` deep link opens its collapsed section, controls work, no console errors, no page overflow.
> Surface: untouched tests/fixtures/plan-render/** — full.md from slice 3 already carried every section this slice renders

### Slice 7/13 — Build prompt panel
- [x] Build prompt panel <!-- task-id: plan.specs-readable-visual-plans-md.build-prompt-panel --> — Slice 7/13 of #233: A first-screen build-prompt panel with exact copy, and the source line naming the spec and its hash. ([#262](https://github.com/Joaovsales/jplugin-agentic-development/issues/262)) (blocked-by: plan.specs-readable-visual-plans-md.disclosure-and-navigation)
  [x] TDD: tests/test-plan-render.sh § prompt — the panel is linked from the first screen and the TOC and its copy payload equals the Build Order prompt bytes -> prompt extraction and panel (AC 15)
  [x] TDD: tests/test-plan-render.sh § source — the header links the spec by relative path with its SHA-256 prefix, the page holds no embedded markdown copy, and no src or href attribute names an external URL -> source line (AC 17)
> Handover: landed 789fb28..0b086e2 — `plan_build.prompt_panel` (`section.card-prompt#build-prompt` with `<code id="build-prompt-text">` and `Copy build prompt` over its exact text); `plan_page.render_masthead` (folio with the `#build-prompt` first-screen link, `Source: <a href=relpath>spec</a> · sha256 <code>prefix</code>`); TOC entry for the panel; `plan_model.spec_sha256` and `plan_render.py --hash <spec>` (12-char prefix).
> Do not re-derive: the hash covers the spec text with line endings normalised to LF ([AMBIGUITY] logged) — `/plan` must call `plan_render.py --hash`, never hash the file itself; the copy payload is `textContent` of `#build-prompt-text`, byte-equal to the Build Order fence (tested); external anchors in spec text stay, while every resource-loading attribute or API is forbidden ([AMBIGUITY] logged); slice 8 disables the button and swaps the panel to `.not-ready`.
> Surface: untouched tests/fixtures/plan-render/** — full.md already carried a prompt with characters that need escaping

### Slice 8/13 — Readiness gate
- [x] Readiness gate <!-- task-id: plan.specs-readable-visual-plans-md.readiness-gate --> — Slice 8/13 of #233: `/slice` refuses a build prompt while a decision is open or a question blocks a slice, and the page… ([#263](https://github.com/Joaovsales/jplugin-agentic-development/issues/263)) (blocked-by: plan.specs-readable-visual-plans-md.build-prompt-panel)
  [x] TDD: tests/test-slice.sh § readiness and tests/test-plan-render.sh § not-ready — an open decision or blocking question makes `slice.py` print `not ready: <ids>` and exit non-zero and the page show `Not ready: <ids>` with copy disabled; a non-blocking question passes -> slice.py readiness check, SKILL and build-prompt reference update, panel state (AC 16)
> Handover: landed 28a3ec6..bcbb765 — `slice.py readiness --spec` (silent exit 0; `not ready: <ids>` exit 1; `slice: spec:line: reason` exit 2) reusing the visual-plan parser via `_use_visual_plan_parser`; `/slice` step 5 refuses the prompt while ids exist and build-prompt line 3 now reads "every row is settled"; the page's prompt panel gains `.not-ready is-blocker`, a linked `Not ready:` list, the stale prompt in collapsed `details.prompt-stale` and a `disabled` copy button; the masthead folio says `Not ready: <ids>`.
> Do not re-derive: `plan_model.not_ready_ids` is the single readiness rule (open decisions, then questions whose Blocks names a slice) shared by `/slice` and the page — uncovered ACs and unmitigated risks are blockers on the page but do not refuse the prompt; the build-prompt template stays byte-identical across `slice/SKILL.md` and `references/build-prompt.md` (test-doc-conventions pins it, 837 green).
> Surface: none

### Slice 9/13 — Review export
- [x] Review export <!-- task-id: plan.specs-readable-visual-plans-md.review-export --> — Slice 9/13 of #233: Hash-keyed review state on every card, the export block, and `/plan`'s change-request path that app… ([#264](https://github.com/Joaovsales/jplugin-agentic-development/issues/264)) (blocked-by: plan.specs-readable-visual-plans-md.readiness-gate)
  [x] TDD: tests/test-plan-render.sh § review — cards carry review controls, the storage key includes the spec hash, the export matches the Behavior block format, a throwing storage path is handled -> review-state script (AC 18)
  [x] TDD: tests/test-plan-render.sh § plan-consumer — `/plan` SKILL.md applies an export block (answers, picks, questioned), refuses a hash mismatch naming both hashes, then re-runs `/slice` -> change-request path text (AC 19)
> Handover: landed bdfcfd6..191e8b4 — `plan_review.py` (`review_controls` on AC, decision, risk, question and slice cards: ok / questioned + note, an answer field on questions, a lettered `select` picker on open decisions; `render_review_panel` `section#review` with `data-spec`/`data-sha`, status line, Export review); `plan_page.js` `planReview` pure helpers (`key`, `openStore` that never throws, `line`, `format`, exported to node) plus DOM wiring; `/plan` SKILL.md applies an export after comparing `plan_render.py --hash`.
> Do not re-derive: the storage key is `jplugin-plan-review:<sha12>:<spec>`; picks are letters in the order the Options cell lists them (`option_labels`: lettered `A)` markers, else split on , ; or vs); one export line per item, pick > answer > mark, whitespace flattened; the node check in test-plan-render.sh SKIPs loudly without node; tests were written after the code in this slice, so three mutations of plan_page.js were run and caught; browser spot-check confirmed persistence across reload and no overflow.
> Surface: none

### Slice 10/13 — Fidelity checks
- [x] Fidelity checks <!-- task-id: plan.specs-readable-visual-plans-md.fidelity-checks --> — Slice 10/13 of #233: Fixture checks that every component type is visually distinct and that every AC sentence, decision… ([#265](https://github.com/Joaovsales/jplugin-agentic-development/issues/265)) (blocked-by: plan.specs-readable-visual-plans-md.review-export)
  [x] TDD: tests/test-plan-render.sh § distinct — every component type appears in the full fixture and no two share icon and label -> component registry check (AC 3)
  [x] TDD: tests/test-plan-render.sh § preservation — every AC sentence, decision row, signature, numeric limit and table row of each fixture appears in its HTML -> source-to-render checker (AC 22)
> Handover: landed 8ee230b..cef73f6 — § distinct (every `COMPONENTS` kind renders as `card-<kind>` with its own icon + label, no icon or label shared) and § preservation (AC sentences, table cells, code lines, numeric limits of all six fixtures found in the page text, typed sections compared through their parsers); fixes they forced: the strip carries its icon/label, text diagrams are `card-text-diagram` with the registry icon (`plan_md.TEXT_DIAGRAM` is the single source), a decision's status note (`settled (operator pick)`) shows in its chip, and `plain()` no longer strips `_`/`*` inside code spans (`team_id`, `src/**` were mangled).
> Do not re-derive: the preservation checker strips <style>/<script>, squeezes whitespace on both sides, skips typed-table header rows, and reads Build Order blocked-by/AC cells as the slice card's links (S<n>, AC ids); 46/47 repo specs still render, claude-plugin-manifest.md:477 stays a genuine failure.
> Surface: untouched tests/fixtures/plan-render/** — the existing six fixtures already exercised every component

### Slice 11/13 — Planner wiring
- [x] Planner wiring <!-- task-id: plan.specs-readable-visual-plans-md.planner-wiring --> — Slice 11/13 of #233: `/visual-plan` and `/system-design-planning` call the new renderer; the system-design template and… ([#266](https://github.com/Joaovsales/jplugin-agentic-development/issues/266)) (blocked-by: plan.specs-readable-visual-plans-md.fidelity-checks)
  [x] TDD: tests/test-plan-render.sh § wiring — both skills invoke `plan_render.py`; `content-model.json` and the text-fence rule are gone -> SKILL.md edits and template removal (AC 1)
  [x] TDD: tests/test-plan-render.sh § template — the system-design template has ID and Status columns, Summary, Risks, Open questions and the flow and sequence requirement -> template and step text (AC 11)
  [x] TDD: tests/test-doc-conventions.sh § editorial — `/plan` and `/system-design-planning` carry the editorial guidance -> guidance paragraph (AC 24)
> Handover: landed e3de15c..84a7529 — `/visual-plan` and `/system-design-planning` Step 6 run `plan_render.py specs/<feature>.md -o specs/<feature>.plan.html`; `content-model.json` and the text-fence rule are gone; the architecture template has Summary, a `flow` interaction diagram, a `sequence` contract diagram, Risks, ID/Status Decisions and Open questions, `AC1:` ids; `/plan`'s template offers optional Summary/Risks/Open questions with `AC1:` ids; both planners carry the "write it to be read" editorial paragraph; an empty `## Build order` renders as not sliced yet.
> Do not re-derive: the template renders as-is once its HTML comments are stripped (tested), so a template edit that breaks the renderer fails test-plan-render.sh; the editorial pin lives in test-plan-render.sh, not test-doc-conventions.sh ([AMBIGUITY] logged); `Chain: build/wrap-up maintains before e2e` failures in test-skill-invocation-chain.sh pre-date this branch (present at b8dec43).
> Surface: undeclared: plan_build.py, plan_model.py, tests/test-doc-conventions.sh, tests/test-skill-invocation-chain.sh, tests/test-visual-render.sh, README.md — each a [SURFACE] line (retired pins moved, empty Build order fix, stale README row)

### Slice 12/13 — Browser proof
- [x] Browser proof <!-- task-id: plan.specs-readable-visual-plans-md.browser-proof --> — Slice 12/13 of #233: A Playwright check over every fixture page at 1440 and 390 px in both themes, with screenshots for… ([#267](https://github.com/Joaovsales/jplugin-agentic-development/issues/267)) (blocked-by: plan.specs-readable-visual-plans-md.planner-wiring)
  [x] TDD: tests/test-plan-page.sh — disclosures, keyboard, deep links, menu dismissal, prompt copy bytes, source link, review export, no console errors and no overflow at 1440 and 390 px in light and dark; screenshots written; a loud SKIP without Playwright unless REQUIRE_BROWSER=1 -> check_plan_page.py (AC 23)
> Handover: landed 232c5f3..a42502d — `check_plan_page.py` (serves a dir on loopback, drives every `*.plan.html` at 1440/390 × light/dark: one h1, no overflow, Expand/Collapse all, Tab→skip link, Enter toggles a summary, deep link opens ancestors, mobile menu closes on choice, prompt copy hands `writeText` the exact `#build-prompt-text`, source link resolves, review export + storage, no console errors; screenshot per view; exit 3 without playwright); `tests/test-plan-page.sh` (renders every non-fail fixture plus a ready variant, loud SKIP unless REQUIRE_BROWSER=1, three sabotages prove overflow, console errors and copy drift are caught); plan.css `.strip-label` spans the strip row and `.review label` is styled; 8 owner-review screenshots (full + ready) in `design/plan-theme/screenshots/`.
> Do not re-derive: on this machine run it with `PLAN_PAGE_PYTHON=<venv with playwright> PLAN_PAGE_CHANNEL=msedge` — pip playwright 1.63 needs a newer bundled Chromium than the installed one; the copy check records `writeText`'s argument because Windows reads the clipboard back with CRLF; the test server answers `/favicon.ico` with 204 (a disk-opened page never asks); visual approval is still the owner's screenshot review in the PR, nothing here declares it.
> Surface: none

### Slice 13/13 — Dogfood comparison
- [x] Dogfood comparison <!-- task-id: plan.specs-readable-visual-plans-md.dogfood-comparison --> — Slice 13/13 of #233: The upgraded snow-mcp OAuth plan re-rendered outside the repo, with before and after screenshots k… ([#268](https://github.com/Joaovsales/jplugin-agentic-development/issues/268)) (blocked-by: plan.specs-readable-visual-plans-md.browser-proof)
  [x] Verify: the upgraded snow-mcp `oauth-identity-source` spec renders without error and before and after screenshots sit in `design/plan-theme/dogfood/` for the owner's review (AC 25)
> Handover: landed 70765a5..64dd681 — snow-mcp `oauth-identity-source` upgraded on a scratch copy (Summary, D1–D18 with ID/Status, R1–R4, a `flow` and a `sequence` diagram, AC1–AC16) renders without error and passes every browser check; before/after captures, both pages, the upgraded spec and the upgrade script sit git-ignored in `design/plan-theme/dogfood/` for the owner's review; the dogfood found and fixed a 390 px overflow (`.chosen` was flex, so each inline code span was a non-wrapping item), pinned by the generic `long-choice.md` fixture (fails on the old CSS, passes now).
> Do not re-derive: the original snow-mcp spec does NOT render with the new renderer — its `decided`/`open` Decisions rows have 3 cells under a 4-column header (`:432`), a genuine D11 refusal; the upgraded copy reports `not ready: D18` (`PUBLIC_URL` per environment is genuinely open); the snow-mcp working tree was not touched and the repo is public, so no capture is committed.
> Surface: undeclared: tests/fixtures/plan-render/long-choice.md ([SURFACE] logged)

## Session Summary — [2026-10-08] [b8dec43..76bedc8]
- Completed: readable-visual-plans, 13/13 slices (#256–#268), each with a handover. Quality gate: Phases 1–3 inline, Phase 4 dispatched (HOLD). Four fixes applied in 76bedc8: one Blocked by grammar shared with /slice, empty flow node refused with spec:line, shared slice links, prompt label dropped in the parser. Plugin bumped to 1.5.0. Receipt c743aa3e is STOP on the Windows affected run (9/38, all baseline). WSL at the same tree passed 38/38 with the gh wrapper. The owner overrode STOP to push.
- Pending: the owner's screenshot review (AC23) and the before/after dogfood comparison (AC25) in the PR, then the PR's Linux CI run. Reported, not applied (5 SHOULD-FIX, manual): pick text in the review export, has-blockers substring check, blocker predicates restated per card, no single section registry, ids not de-duplicated across modules.
- Carry-forward: design-stack setup needs DESIGN_STACK_NPX=npx.cmd on Windows (bug doc open, follow-up suggested). The snow-mcp spec itself still fails the new renderer at :432.

## Plan: Review load and failure cases
> Spec: specs/review-load-and-failure-cases.md

### Slice 1/8 — Failure line
- [x] Failure line <!-- task-id: plan.specs-review-load-and-failure-cases-md.failure-line --> — Slice 1/8: failure: in the emission format with its confidence cap, and the version bump ([#273](https://github.com/Joaovsales/jplugin-agentic-development/issues/273))
  [x] TDD: tests/test-review-context.sh § failure — finding-model.md shows `failure:` under `evidence:` and caps a finding without it at `50` -> emission format and § Gates edit; plugin.json minor bump (AC 1)
> Handover: landed 232c173 — finding-model.md § Emission format carries `failure:` under `evidence:` with a paragraph on what it holds per finding kind; § Gates caps a finding with no `failure:` at `50`; plugin.json 1.5.1 -> 1.6.0
> Do not re-derive: the cap mirrors the evidence demotion exactly (reported, never auto-applied, never dropped); every receipt minted before this goes stale once (policy hash, R1)
> Surface: none

### Slice 2/8 — Deferrals and load home
- [x] Deferrals and load home <!-- task-id: plan.specs-review-load-and-failure-cases-md.deferrals-and-load-home --> — Slice 2/8: § Deferrals and § Expected load, cited by the dispatch contract and three personas ([#274](https://github.com/Joaovsales/jplugin-agentic-development/issues/274)) (blocked-by: plan.specs-review-load-and-failure-cases-md.failure-line)
  [x] TDD: tests/test-agents.sh § deferrals — the combined shortcut rule names both exceptions, lives in one file, and critic, security-reviewer, software-design-expert-review (both trees) and dispatch item 5 cite it -> § Deferrals plus citations (AC 2)
  [x] TDD: tests/test-agents.sh § load — § Expected load defines `Load assumed:`, lookup order, no-source default and six scale patterns; the three personas reference it and the skill's dispatch instruction asks for `failure:` -> § Expected load plus references (AC 3)
> Handover: landed 674b4a5, c75a3ad — finding-model.md § Expected load (Load assumed: line, lookup order, no-source default, six patterns) and § Deferrals (the one shortcut rule, exceptions (a) load and (b) never-cut list) plus a ponytail provenance line; dispatch contract item 5 cites § Deferrals, item 7 adds `failure:`; critic, security-reviewer, software-design-expert-review (both trees) and the sder skill cite both sections and show `failure:`
> Do not re-derive: 'load already crosses' must stay in finding-model.md alone — tests/test-agents.sh § 6 counts files; security-reviewer writes `**failure**:` in its template, so its rule sentence carries the literal `failure:`
> Surface: undeclared: tests/test-citations.sh — its fixed ## heading list for finding-model.md now names Expected load and Deferrals

### Slice 3/8 — Code reviewer rewrite
- [x] Code reviewer rewrite <!-- task-id: plan.specs-review-load-and-failure-cases-md.code-reviewer-rewrite --> — Slice 3/8: the human layer and the bans in code-reviewer ([#275](https://github.com/Joaovsales/jplugin-agentic-development/issues/275)) (blocked-by: plan.specs-review-load-and-failure-cases-md.deferrals-and-load-home)
  [x] TDD: tests/test-agents.sh § code-reviewer — no Strengths, persona prose or Recommendations; template has `What this change does:`, `Load assumed:`, numbered findings with `failure:`, `Verdict:`, `Lean:`, `Not checked:`; bans "consider"; both trees byte-identical -> rewrite code-reviewer.md (AC 4)
> Handover: landed 5e48ef3 — code-reviewer.md rewritten (both trees, byte-identical): Context Intake kept, What you check (correctness, security, scale, design, lean), What you never emit, human-layer Output with numbered findings, `failure:`, Verdict/Lean/Not checked
> Do not re-derive: Verdict: names MUST-FIX numbers and decides nothing (D15); `What this tree does:` for repo surveys; the template's four example findings are the A/B's 'updated' arm
> Surface: none

### Slice 4/8 — Gate load lens
- [x] Gate load lens <!-- task-id: plan.specs-review-load-and-failure-cases-md.gate-load-lens --> — Slice 4/8: Phase 3 Security and Load and the human-layer § Output ([#276](https://github.com/Joaovsales/jplugin-agentic-development/issues/276)) (blocked-by: plan.specs-review-load-and-failure-cases-md.deferrals-and-load-home)
  [x] TDD: tests/test-doc-conventions.sh § gate load — `## Phase 3 — Security and Load`, lens `security-scan+load`, Output opens with `What this change does:` and `Load assumed:`, numbered `Reported, not applied` with `failure:`, ends with `Lean:` and `Not checked:`; test-quality-receipt.sh green -> quality-gate SKILL.md edit (AC 5)
> Handover: landed 0e1075c — /quality-gate `## Phase 3 — Security and Load`, lens `security-scan+load`, Output opens What this change does: / Load assumed:, numbered Reported-not-applied with failure:, then Receipt, Verdict (restated), Lean, Not checked
> Do not re-derive: the old test prefix `## Phase 3 — Security` still matches; test-quality-receipt.sh's fixture lens `security-scan` is free text in receipt.py and stays valid
> Surface: none

### Slice 5/8 — Split by job
- [x] Split by job <!-- task-id: plan.specs-review-load-and-failure-cases-md.split-by-job --> — Slice 5/8: the function-size rule in AGENTS.md and Phase 1.2 ([#277](https://github.com/Joaovsales/jplugin-agentic-development/issues/277)) (blocked-by: plan.specs-review-load-and-failure-cases-md.gate-load-lens)
  [x] TDD: tests/test-doc-conventions.sh § split by job — AGENTS.md and Phase 1.2 say "split by job" and "never by line count", no "20 LOC"; budget and managed-block tests green -> two rule edits (AC 6)
> Handover: landed b3f6651 — AGENTS.md § Core Principles and /quality-gate Phase 1.2 say split by job, never by line count, never into shorten-only helpers; ≤3 parameters kept
> Do not re-derive: AGENTS.md is 14963 bytes of the 16 KiB budget; the managed-block test needs no change
> Surface: none

### Slice 6/8 — Shortcut ledger on demand
- [x] Shortcut ledger on demand <!-- task-id: plan.specs-review-load-and-failure-cases-md.shortcut-ledger-on-demand --> — Slice 6/8: the wider ledger pattern and /tidy --check shortcuts ([#278](https://github.com/Joaovsales/jplugin-agentic-development/issues/278)) (blocked-by: plan.specs-review-load-and-failure-cases-md.split-by-job)
  [x] TDD: tests/test-doc-conventions.sh § shortcuts — the wrap-up ledger pattern matches C-block and HTML comment prefixes with wrap-up still 300 lines; /tidy lists check `shortcuts` citing § Shortcut ledger, `no-trigger` Tier 1 -> pattern edit and tidy check row (AC 7)
> Handover: landed 0acd572 — wrap-up § Shortcut ledger pattern is `(#|//|--|/\*|<!--) ?TODO\(shortcut\):` in place (still 300 lines); /tidy gains a `shortcuts` table row citing that section, `no-trigger` as Tier 1, never filed; heading 1–10
> Do not re-derive: /tidy cites the command and never restates the grep (pinned)
> Surface: none
> Open: make-it-simpler/references/lens.md still says /tidy has nine checks (outside this surface; follow-up)

### Slice 7/8 — Seeded review fixtures
- [x] Seeded review fixtures <!-- task-id: plan.specs-review-load-and-failure-cases-md.seeded-review-fixtures --> — Slice 7/8: four seeded diffs and their answer key ([#279](https://github.com/Joaovsales/jplugin-agentic-development/issues/279))
  [x] Verify: tests/fixtures/review-eval/ holds a race, an N+1 call, a time-zone off-by-one and a harmless decoy, each a diff, plus an answer key; no name hints at an eval (AC 8)
> Handover: landed d27d85b — four Python diffs under tests/fixtures/review-eval/ (invite-redeem race, order-summary N+1, billing-cutoff UTC-vs-local off-by-one, settings-merge decoy with no defect) and `expected.md`, the key with diff-line anchors, failure cases, severities and a Grading section
> Do not re-derive: the A/B hands candidates the four `.diff` files only, copied into a neutrally named sandbox — never `expected.md` and never the `review-eval` directory name (/eval blinding bans `eval` in anything a candidate sees); recall = location plus class, any finding on the decoy line or an unlisted MUST/SHOULD-FIX is a false positive
> Surface: none (only `tests/fixtures/review-eval/**` touched)

### Slice 8/8 — Reviewer A/B
- [ ] Reviewer A/B <!-- task-id: plan.specs-review-load-and-failure-cases-md.reviewer-a-b --> — Slice 8/8: the Mode B /eval report, linked from the PR body ([#280](https://github.com/Joaovsales/jplugin-agentic-development/issues/280)) (blocked-by: plan.specs-review-load-and-failure-cases-md.code-reviewer-rewrite, plan.specs-review-load-and-failure-cases-md.seeded-review-fixtures)
  [ ] Verify: `/eval` Mode B, N >= 2 per arm, current vs updated code-reviewer vs ponytail-review on the seeded diffs: recall and false positives against the key, readability by a blinded Ceiling judge, cost; report path in the PR body — manual gate (AC 9)

## Session Summary — [2026-10-09] [3e71e95..882927f]
- Completed: review-load-and-failure-cases slices 1–7 (#273–#279), each with a handover. The quality gate ran Phase 4 dispatched (HOLD, then GO after 6 fixes). Receipt f6760ca5 is STOP on the Windows affected run, where all 199 failing assertions are also failing at the base. The spec's § Behavior was reconciled for the narrower-real-limit clause.
- Pending: slice 8 (#280), the Mode B /eval A/B of current code-reviewer vs updated vs ponytail-review over tests/fixtures/review-eval/. It is manual, needs the pushed branch and ponytail's prompt, and its report path goes in the PR body. Reported, not applied: critic's AC-failing-deferral exception is critic-only (add (c) to § Deferrals?); no lookup source states this repo's concurrent-session load (a [NON-FUNCTIONAL] line in tasks/project-context.md); `Verdict:` carries three meanings across personas (AC4 fixes the label).
- Carry-forward: make-it-simpler/references/lens.md still says /tidy has nine checks; it now has ten, with `shortcuts`.

## Lane: fix — #168
1. `/debug #168` — root cause before code; the prelude stops before any edit until a candidate is confirmed, and a constraint in the goal ("don't change code yet", "repro first") is part of its problem statement. Reproduced and progressable work continues; an inconclusive or blocked investigation is held and reported by the canonical escalation owner
2. `/build` — TDD against the reproduced failure; no fix ships without a failing test that now passes — **non-skippable**
3. `/quality-gate` — structural, anti-pattern, and APOSD passes (runs inside the build's Phase 3; the row records where it ran) — **non-skippable**
4. `/wrap-up-session` — checks the quality receipt, tests, commit, push, and the pull request — **non-skippable**

## Fix: #168 — /learn overlap dimensions are bug-track shaped
- [x] TDD: tests/test-solutions-schema.sh § overlap dimensions — `/learn` Step 4 carries a `| bug |` and a `| knowledge |` dimension row; `tasks/solutions/README.md` and `project-template/tasks/solutions/README.md` carry the same two rows byte for byte -> per-track dimension table in `learn/SKILL.md` Step 4 and in both READMEs' Writing rules (AC 1)
- [x] TDD: tests/test-grilling-adoption.sh § AC 5 — `domain-modeling.md` scores an architecture decision with the knowledge-track set -> name the set in domain-modeling § Offer an architecture decision sparingly (AC 1)

## Session Summary — [2026-10-14] [e461b5a..5178b2a]
- Completed: #168 through the fix lane. The /debug prelude picked the issue's proposed fix after disconfirming two alternatives. 2 TDD rows: red at 237bedd, 13 assertions failing; green at 4264aa8. Plugin bumped to 1.6.2. The quality gate ran Phases 1–3 inline and Phase 4 dispatched (GO; both SHOULD-FIX fixed and re-verified). Receipt d032d845 is GO from a WSL clean clone at the same tree (22/22). On Windows, 104 assertions failed, all also failing at base e461b5a.
- Pending: none for #168.
- Carry-forward: `/memory-maintain`'s merge test (`memory-maintain/SKILL.md:98`, "same problem, same root cause") is still bug-shaped. A separate session was started for it. `/quality-gate` Phase 6 still names one shared `outcome.json` (`quality-gate/SKILL.md:291`); see process/name-the-gate-outcome-file-per-session-in-the-shared-receipt-store.md.
- [ ] Reconcile specs/compound-engineering-adoption.md with current learning-store, review and guard behavior <!-- task-id: spec-reconciliation.specs-compound-engineering-adoption-md --> — The legacy spec was updated for per-track overlap scoring (#168), which triggers its migration (implementation_paths, I… ([spec-reconciliation.specs-compound-engineering-adoption-md](tasks/details/spec-reconciliation.specs-compound-engineering-adoption-md.md))

## Lane: fix — /memory-maintain duplicate-merge criterion is bug-track shaped (stacked on #168)
1. `/debug /memory-maintain duplicate-merge criterion is bug-track shaped (stacked on #168)` — root cause before code; the prelude stops before any edit until a candidate is confirmed, and a constraint in the goal ("don't change code yet", "repro first") is part of its problem statement. Reproduced and progressable work continues; an inconclusive or blocked investigation is held and reported by the canonical escalation owner
2. `/build` — TDD against the reproduced failure; no fix ships without a failing test that now passes — **non-skippable**
3. `/quality-gate` — structural, anti-pattern, and APOSD passes (runs inside the build's Phase 3; the row records where it ran) — **non-skippable**
4. `/wrap-up-session` — checks the quality receipt, tests, commit, push, and the pull request — **non-skippable**

## Fix: /memory-maintain duplicate-merge criterion is bug-track shaped
- [x] TDD: tests/test-memory-maintain-doc.sh § merge test — `memory-maintain/SKILL.md` no longer carries "same root cause" or "semantic overlap"; Phase 2 scores a pair on `/learn` Step 4 (§ 4. Score Overlap Before Writing) and merges only on a High score (4–5 of the track's five dimensions, the >70% threshold restated); the light pass applies the Phase 2 merge test; a cross-track pair never merges -> Phase 2 and the light pass reference `/learn` Step 4 instead of restating a bug-track test
- [x] TDD: none (store doc) -> `tasks/solutions/bugs/learn-overlap-dimensions-only-fit-the-bug-track.md` drops its "Not changed: `/memory-maintain`'s merge test" line and records this fix and its pin (High overlap with #168's document: same problem, root cause, solution and prevention rule)
- [x] TDD: tests/test-plugin-manifest.sh § 10 version guard — the payload change carries a bump -> `.claude-plugin/plugin.json` 1.6.2 -> 1.6.3 (master carries #286's 1.6.2)
- [x] TDD: tests/test-memory-maintain-doc.sh § merge test — the High band and each track's dimension count are read from `/learn` Step 4's tables, so changing the band or the scale fails the pin -> Phase 2 restates the band verbatim (`High is 4–5 of the five dimensions`) instead of `4 or 5` (review finding 1, and the dimension-count finding the re-review raised)
- [x] TDD: tests/test-memory-maintain-doc.sh § merge test — Phase 2 carries no category boundary of its own, so Step 4's cross-track cap governs both passes -> Phase 2's `same category` pair filter is dropped and the cross-track sentence states Step 4's cap, pinned with its other copies in `tests/test-solutions-schema.sh` § Overlap dimensions (review finding 2; the re-review showed the category condition diverged from `/learn`'s write-time rule)

## Session Summary — [2026-10-14] [a7a6723..a7bfc3f]
- Completed: `/memory-maintain` scores a duplicate pair through `/learn` Step 4 and merges only on High, in both the light pass and Phase 2. High is 4–5 of five, which restates the >70% threshold. Step 4's cross-track cap is the only merge boundary, so a pair on different tracks never merges. `tests/test-memory-maintain-doc.sh` § Merge test reads Step 4's heading, High band and per-track dimension count from `/learn` itself (17/17 GREEN; master's wording fails 7). Both PR #287 review findings were fixed: the band, the dimension count and the cross-track cap are no longer unpinned copies, and Phase 2's same-category filter, which made the cross-track sentence unreachable, is gone. Plugin bumped to 1.6.3.
- Pending: none.
- Carry-forward: the light pass's merge procedure is a shorter copy of Phase 2's (no `[merged from <slug>]`, no delete-after-absorb, no cross-link fix); pre-existing, reported by the re-review, not changed. The `/memory-maintain` heavy pass the session banner reported due was not run; `/memory-maintain --force` in its own session runs it.

## Lane: fix — #146
1. `/debug #146` — root cause before code; the prelude stops before any edit until a candidate is confirmed, and a constraint in the goal ("don't change code yet", "repro first") is part of its problem statement. Reproduced and progressable work continues; an inconclusive or blocked investigation is held and reported by the canonical escalation owner
2. `/build` — TDD against the reproduced failure; no fix ships without a failing test that now passes — **non-skippable**
3. `/quality-gate` — structural, anti-pattern, and APOSD passes (runs inside the build's Phase 3; the row records where it ran) — **non-skippable**
4. `/wrap-up-session` — checks the quality receipt, tests, commit, push, and the pull request — **non-skippable**

## Fix: #146 — Verify issue closure after a PR merged by the GitHub Actions app
> Root cause (debug prelude, 2026-10-13): GitHub does not fire closing keywords for a `GITHUB_TOKEN` merge, and `issues: write` does not restore it — 0/47 bot-merged links closed by their PR vs 102/103 human-merged; pix #532 (token had `issues: write`) still open 4 s after merge. Bug doc: tasks/solutions/bugs/bot-merged-pr-leaves-linked-issue-open.md

- [x] Verify: the merger-identity hypothesis is confirmed with recorded evidence — the natural experiment (0/47 vs 102/103 across three repos) and the pix #532 permission test are in the bug doc; the user chose recorded evidence over a new controlled merge (AC 1)
- [x] TDD: tests/test-task-closes.sh § provider — `GitHubProvider.closing_references('#141')` sends `gh pr view --repo R --json state,closingIssuesReferences -- 141` and returns this repository's references; refuses a PR that is not MERGED, a reference that is not a number (before any gh call), and a closing reference in another repository; the local provider refuses -> `closing_references` on TrackerProvider (default refusal) and GitHubProvider (AC 2)
- [x] TDD: tests/test-task-closes.sh § command — `closes '#141' --apply --approve` closes each still-open linked issue through `close_task` and leaves closed ones alone, one line per closed issue; every reference already closed prints `nothing to do` and exits 0; a failed close names the issue, still attempts the rest, and exits 1; a dry run exits 1 naming each open issue and calls no `issue close`; no reference is a usage error (2) -> registry/closure.py + `closes` in COMMANDS and `_dispatch` (AC 2). The CLI runs in-process with `GitHubProvider._run` stubbed — the bash gh mock is unreachable from Python on Windows
- [x] TDD: tests/test-routines-contract.sh § closure — routines.md § Issue closure happens on merge says a `GITHUB_TOKEN` merge does not fire closing keywords and names `task-registry closes` after the merge call with `issues: write`, still without `gh issue`; task-registry SKILL.md lists `closes` in the argument hint, the command table and its own section -> doc edits (AC 2)
- [x] Verify: live, read-only — `task-registry closes '#189'` (dry run) against Joaovsales/image-video-generation-pipeline names #155 and #156 and exits 1; `closes '#141'` exits 0 with nothing to do (AC 2)
- [x] TDD: tests/test-task-closes.sh § select — an open issue whose closing PR merged (no other PR in flight, not REOPENED) is never a candidate and gets a `stranded:` line with `task-registry closes '#<pr>' --apply --approve`; a closed-unmerged PR no longer holds its issue; an unreadable PR state counts as in flight; a failed lookup exits 1 -> `_linked_pr_states` (one `gh api graphql` nodes(ids:) read per 100 PRs — gh lists closing PRs without their state) + `merged_linked_pr` in `_linked_pr_state`, `stranded` in routines.py, the line in `_select` (design review MUST-FIX, user-approved 2026-10-13). Live read: ivgp stranded #94 #101 #155 #156, pkb #86
- [x] Fix: the design review of 8975c8a (HOLD — 2 MUST-FIX, 3 SHOULD-FIX) is applied in 7756cee. (1) The PR-state lookup runs only on `select`'s read (`list_tasks_with_linked_prs`, base default `list_tasks()`), not on `get_task` or plain `list_tasks`. (2) `_issue_json` drops each rejected optional field in turn, and the exclusion is unavailable without either field. (3) Only a same-repo merged PR strands an issue, and `stranded()` returns (task, pr). (4) The states and facts are computed in one method, with one `_is_open`. (5) Routing goes through `_node_repo`. Pinned in tests/test-task-closes.sh § command and § select, and tests/test-task-registry.sh § old gh
- [x] Verify: the provider-coupling guards in tests/test-doc-conventions.sh and tests/test-routines-contract.sh still pass — no skill outside /task-registry calls `gh issue` (AC 3). On tree b126845e test-doc-conventions passed 866/866 and test-routines-contract 124/124
- [x] Follow-up: file one issue each in image-video-generation-pipeline and private-knowledge-base to run `task-registry closes '#<pr>' --apply --approve` after the auto-merge call and grant `issues: write` (user-approved 2026-10-13); list their stranded open issues. Filed through `task-registry upsert` as Joaovsales/image-video-generation-pipeline [#191](https://github.com/Joaovsales/image-video-generation-pipeline/issues/191) (stranded #94 #101 #155 #156) and [Joaovsales/private-knowledge-base#146](https://github.com/Joaovsales/private-knowledge-base/issues/146) (stranded #86). The image-video index has 70 legacy rows the registry refuses, so its issue was filed from a scratch clone with a fresh index

## Session Summary — [2026-10-13] [e461b5a..d5eee1b]
- Completed: #146 fix lane — `task-registry closes '#<pr>'`, the routines.md post-merge contract, and the `select` stranded backstop with its GraphQL PR-state read. Two design-review rounds (HOLD → GO). AC1 by recorded evidence, AC2 and AC3 met in this repository. Receipt aa5f1c97 is STOP from the Windows baseline (104 failing assertions, 0 new); WSL ran 25/25 affected files at the same tree.
- Pending: the follow-up issues in image-video-generation-pipeline and private-knowledge-base, to run `closes` after auto-merge, grant `issues: write`, and close the stranded #94, #101, #155, #156 and #86. Reported, not applied: (1) a merged closing PR in another repository leaves its issue selectable, because `closes` cannot reach it; (2) `select_candidates` and `stranded` are correct only on `list_tasks_with_linked_prs()`, so a plain `list_tasks()` caller would fail open.
- Carry-forward: none.

## Session Summary — [2026-10-16] [080484d..02c761a] — closure repair 1
- Completed: `/yolo` iteration — the factory-board mod (`specs/factory-board.md`) and HyperFrames as a fifth `/design-stack` source (`specs/design-stack-hyperframes.md`, four slices, all `[x]`); quality receipt GO 481e85d3; PR #289. CI round 1 failed the plugin version guard (payload changed since 080484d without a bump); this repair bumps `.claude-plugin/plugin.json` to 1.6.5.
- Pending: none.
- Carry-forward: the gate's unresolved SHOULD-FIX — `cli_version(release)` makes the caller know the design-stack store layout (`hyperframes.py:30`); a validator for TDD-row test files outside their slice Surface runs as a separate session (chip).

## Session Summary — [2026-10-19] [77cd01a..9065640]
- Completed: the session-viz mod (`specs/session-viz-mod.md`, #299–#303) — all five slices built from the build prompt, slices 2–5 in parallel from per-slice scratchpad copies and merged centrally; `claude plugin validate` and `claude plugin test` (16 tests) green on 2.1.303; AC1–AC12 walked through in tasks/e2e-log.md; the quality gate applied nine fixes (shared SPEC_PATH/EVERY/SEVERITIES/GATES_KEPT in state.ts, a guarded agent sync, a once-only STOP toast) with the design review at GO.
- Pending: the quality receipt ac52a67b is STOP because the Windows-local affected run exits 1 on the same 111 pre-existing assertions as the pre-build baseline (gh mock, symlinks); nothing was pushed — the push and the Linux CI run are the owner's call. The wrap-up's gate re-entry (receipt bdeeb22c, design HOLD with five SHOULD-FIX refactors, tests exit 1 on the same 111) applied one gated fix (dispatch issue text stored bare, prefix added in `raise`) that is uncommitted with this bookkeeping.
- Carry-forward: the two unresolved gate findings — move the `dropped` overflow count into the Footprint contract (agents.tsx `Tracked`), and a parity test between receipt.py's layout and gates.tsx's reader; the README should say that `skill.prompt` hooks do not run under an organization-managed Claude Code; the spec's D13 now reads "initials in state.ts, atoms declared per file".

## Plan: design-stack-hyperframes
> Spec: specs/design-stack-hyperframes.md

### Slice 1/4 — HyperFrames source and catalog
- [x] HyperFrames source and catalog <!-- task-id: plan.specs-design-stack-hyperframes-md.hyperframes-source-and-catalog --> — Slice 1/4: The fifth source is staged shallow, its skills are catalog tools and never a direction or reference ([plan.specs-design-stack-hyperframes-md.hyperframes-source-and-catalog](tasks/details/plan.specs-design-stack-hyperframes-md.hyperframes-source-and-catalog.md))
  [x] TDD: tests/test-design-stack-install.sh § hyperframes — setup from five local fixture repositories records a `hyperframes` revision in the manifest and `sources/hyperframes` in the release; the clone log shows `--depth 1` under `GIT_LFS_SKIP_SMUDGE=1` for hyperframes only -> `SOURCES["hyperframes"]`, a shallow-clone rule in `stage_release` (AC 1)
  [x] TDD: tests/test-design-stack-catalog.sh § hyperframes — fixture skills `hyperframes` and `motion-graphics` list as `hyperframes:<name>` tools with frontmatter title and fit; a third fixture skill adds exactly one entry -> `hyperframes_entries` in catalog.py, optional fifth source path in `source_paths` (AC 2)
  [x] TDD: tests/test-design-stack-catalog.sh § hyperframes-select and tests/test-design-stack-brief.sh § hyperframes — `select` refuses a `hyperframes:` primary and a `hyperframes:` reference with `SelectionRejected`; `validated_choice` rejects a `hyperframes:` direction -> `hyperframes:` in brief.py's rejected-primary prefixes (AC 3)
> Handover: landed 59e1d4c..9916099 — `SOURCES["hyperframes"]` (default `https://github.com/heygen-com/hyperframes.git`, env `DESIGN_STACK_HYPERFRAMES_URL`), `SHALLOW_NO_LFS_SOURCES = ("hyperframes",)` cloned `--depth 1` under `GIT_LFS_SKIP_SMUDGE=1`; `catalog.source_paths(release, installed)` takes the installed source names (the manifest's `sources` or the staged `revisions`) and returns a 5-tuple whose fifth item is the sorted list of `sources/hyperframes/skills/*/SKILL.md` (empty when `hyperframes` is not installed; the router skill is required through `safe_file` when it is); `validate(release, installed)` passes the names through; `skill_entry(path, prefix, kind, revision, release)` is the one per-SKILL.md entry builder (title = frontmatter `name`, fallback dirname; fit = `description`, fallback empty) that `taste_entries` and `hyperframes_entries` share; `brief.validated_choice` accepts only `spatial`, `custom` or a `taste:` direction (an allow-list, so a `hyperframes:` ID is refused); (facts revised by the quality gate in 8502d78) `select_direction` needed no change (a `tool` kind is already refused as direction and reference).
> Do not re-derive: `build_catalog` reads `revisions["hyperframes"]` only when entries exist, so a four-source `revisions` dict already works against a release without `sources/hyperframes` — slice 3's remaining work is `current_manifest` (still raises on the missing key) and the `status` line. The install test proves `--depth 1` through `GIT_TRACE` (a local-path clone ignores depth on disk) and the LFS flag through a `GIT_TEMPLATE_DIR` `post-checkout` hook writing to `DESIGN_STACK_CLONE_LOG`; the catalog growth assertion is now `len(entries) + 4` (fixture `bare-skill` has no frontmatter). The install, catalog and brief tests cannot run natively on Windows (the fake `npx` fails with WinError 193, pre-existing); verify on a CR-stripped copy under WSL Ubuntu.
> Surface: none for the slice's own commit (9916099 touches only the six declared files); `slice.py check` against base..HEAD lists slice 2's two files as undeclared because both slices landed on the same range.

### Slice 2/4 — Video guard
- [x] Video guard <!-- task-id: plan.specs-design-stack-hyperframes-md.video-guard --> — Slice 2/4: Opt-in, production-label and pinned-CLI-version answers for video tasks ([plan.specs-design-stack-hyperframes-md.video-guard](tasks/details/plan.specs-design-stack-hyperframes-md.video-guard.md))
  [x] TDD: tests/test-design-stack-video.sh § guard — `should_run_hyperframes` is true for an explicit video request, false for a UI easing rule and for "remove the video"; `production_status` labels `prototype` until `check` and `render` are both true; `cli_version` reads a fixture `packages/cli/package.json` -> new `scripts/hyperframes.py` shaped like `three.py` (AC 5)
> Handover: landed 59e1d4c..3336618 — `.agents/skills/design-stack/scripts/hyperframes.py` (stdlib only, never runs the CLI or touches the network): `should_run_hyperframes(task, brief_motion) -> bool` opts in on `video|mp4|motion graphics|explainer (video|clip|animation)|hyperframes` (word-boundary, case-insensitive) in the task unless `remove|disable|avoid|no|without|drop` appears within 20 characters before the term, and on a Motion rule only when it names `hyperframes` (a bare `render` or `explainer` never opts in — revised by the quality gate in 8502d78, spec D10); `production_status(gates)` requires `("check", "render")` and returns `{"label", "open_gates"}` like the 3D guard; `cli_version(release)` returns `version` from `<release>/sources/hyperframes/packages/cli/package.json` and raises `ValueError` (message names hyperframes) on a missing or unreadable file, invalid JSON, or a missing/empty version.
> Do not re-derive: `tests/test-design-stack-video.sh` is executable (`100755` set with `update-index --chmod=+x`), sources `tests/lib.sh`, sets `$tmp` with an EXIT trap, and is laid out as `§ guard` (built), then comment-only placeholders `§ stale-manifest` and `§ docs` reading "(appended by a later slice)", then `finish`. Slices 3 and 4 fill those placeholders above `finish`; `tests/run.sh` discovers the file by glob, so no runner edit is needed.
> Surface: none for the slice's own commit (3336618 touches only the two declared files); the base..HEAD check lists slice 1's six files for the same reason as above.

### Slice 3/4 — Stale-manifest compatibility
- [x] Stale-manifest compatibility <!-- task-id: plan.specs-design-stack-hyperframes-md.stale-manifest-compatibility --> — Slice 3/4: A four-source manifest keeps working offline and status names what update adds ([plan.specs-design-stack-hyperframes-md.stale-manifest-compatibility](tasks/details/plan.specs-design-stack-hyperframes-md.stale-manifest-compatibility.md)) (blocked-by: plan.specs-design-stack-hyperframes-md.hyperframes-source-and-catalog, plan.specs-design-stack-hyperframes-md.video-guard)
  [x] TDD: tests/test-design-stack-video.sh § stale-manifest — a four-source manifest over a four-source release answers `status` with `Ready <id> (offline; update adds: hyperframes)` and `catalog` with no `hyperframes:` entry, exit 0; a manifest naming an unknown source still fails -> `current_manifest` checks only the manifest's known sources, `build_catalog` skips an absent source (AC 4)
> Handover: landed 7d7d1c6..f0e3f24 — `current_manifest` raises `ValueError("unsupported design-stack manifest source: <sorted names>")` for a source `SOURCES` does not know (before validation) and verifies revisions only for the sources the manifest lists; `status` on a manifest missing known sources prints `Ready <id> (offline; update adds: <names in SOURCES order>)` and exits 0, `Ready <id> (offline)` when nothing is missing. `catalog.py` needed no change (slice 1 already made `sources/hyperframes` optional) and `update` needed none (`install_command` compares `previous["sources"] == revisions`, false for a four-key manifest, so a five-revision release is produced).
> Do not re-derive: `tests/test-design-stack-video.sh` § stale-manifest (lines ~41–99) builds a four-source fixture under `$tmp/stale/home` (git-init'd `taste`, `impeccable`, `references`, `three`, two installed `SKILL.md` entrypoints, no `npx`) with helpers `write_manifest four|unknown`, `$home`, `$release_id`, `$CLI`, and exports `DESIGN_STACK_HOME` and `DESIGN_STACK_RELEASE_ID` that later sections inherit; the `# ---- § docs` placeholder follows it, above `finish`. The video test runs natively on Windows (8 assertions); install and catalog still need WSL. From Git Bash, call WSL with `MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*'` or `/var/tmp/...` is rewritten to a `C:/Program Files/Git/` path.
> Surface: `untouched: .agents/skills/design-stack/scripts/catalog.py` (declared, needed no edit); nothing undeclared.

### Slice 4/4 — Skill text and table
- [x] Skill text and table <!-- task-id: plan.specs-design-stack-hyperframes-md.skill-text-and-table --> — Slice 4/4: The skill, the build phase and the README row describe the new source and guard ([plan.specs-design-stack-hyperframes-md.skill-text-and-table](tasks/details/plan.specs-design-stack-hyperframes-md.skill-text-and-table.md)) (blocked-by: plan.specs-design-stack-hyperframes-md.hyperframes-source-and-catalog, plan.specs-design-stack-hyperframes-md.video-guard, plan.specs-design-stack-hyperframes-md.stale-manifest-compatibility)
  [x] TDD: tests/test-design-stack-video.sh § docs — design-stack SKILL.md names `sources/hyperframes/skills/*/SKILL.md`, the `hyperframes:` tool rule, `npx hyperframes@`, `hyperframes check` and `prototype`; build SKILL.md names the video guard beside the 3D guard; `python3 scripts/render-skills-table.py --check` is silent -> SKILL.md sections, build Phase 2 paragraph, regenerated README row (AC 6)
  [x] Verify: `bash tests/test-design-stack-install.sh`, `test-design-stack-catalog.sh`, `test-design-stack-brief.sh`, `test-design-stack-3d.sh` and `test-design-stack-video.sh` all pass on the final tree (AC 7)
> Handover: landed f26a13b..c1570c5 — `design-stack/SKILL.md` names HyperFrames in its description and source list (clone URL, `DESIGN_STACK_HYPERFRAMES_URL`, shallow with LFS skipped, no installer), the offline `status` wording and the "only `update` adds it" rule, the `hyperframes:<skill>` tool rule (router `hyperframes:hyperframes`, refused by `select` and `brief`) and a new `## Opt-in video` section (opt-in terms and negations, `npx hyperframes@<version>` from `cli_version`, gates `check` and `render`, `prototype` until both); `build/SKILL.md` Phase 2 gains one paragraph naming the design-stack video guard beside the 3D guard; the README `/design-stack` row was regenerated by `scripts/render-skills-table.py`.
> Do not re-derive: `tests/test-design-stack-video.sh` § docs asserts the needles `sources/hyperframes/skills/*/SKILL.md`, ``A `hyperframes:` ID is a tool``, `npx hyperframes@`, `hyperframes check`, `prototype` in the design-stack skill, `design-stack video guard` and `design-stack 3D guard` in the build skill, and `render-skills-table.py --repo "$repo" --check` exit 0 (16 assertions in all). AC7 verified centrally on the final tree: install 54, catalog 17, brief 2, 3D 3, video 16 assertions passed under WSL Ubuntu; video, skills-table (79) and doc-conventions (866) pass natively.
> Surface: none undeclared, none untouched (`slice.py check --slice 4 --base f26a13b` exit 0).

## Plan: aposd-first-build
> Spec: specs/aposd-first-build.md

### Slice 1/14 — Plan block of slice headers
- [x] Plan block of slice headers <!-- task-id: plan.specs-aposd-first-build-md.plan-block-of-slice-headers --> — Slice 1/14: `/slice` writes slice headers with no task id, no blocker marker and no `TDD:` child, plus one `> Issue:` l… ([#311](https://github.com/Joaovsales/jplugin-agentic-development/issues/311))
  [x] TDD: tests/test-slice.sh § header-plan — a fixture block of bare `### Slice` headers under one feature row readies slice 2 once slice 1 is `[x]`; a block with both `> Issue:` and a feature row fails `validate` with `<path>:<line>:`; a fresh `/slice` example holds no `task-id` on slice rows and no `TDD:` -> grammar in plan-block.md and slice/SKILL.md Step 4 (one dry-run id), `validate` feature-link rule; test-doc-conventions.sh:883 pin updated (AC 1)
  [x] TDD: tests/test-slice.sh § legacy-plan — the existing task-id fixtures still validate and ready unchanged through the index path -> no new done-state branch; plugin.json minor bump (AC 2)
> Handover: landed df6b7f8..6d0bfd7 — new plan-block grammar (one `> Issue:` line or one feature row `- [ ] <feature> <!-- task-id: plan.<spec-id> -->`, then bare `- [ ] <name> — <delivers>` slice headers); `slice.py validate` refuses two feature links via `_feature_link_problems`; `ready` unchanged (index already reads id-less rows); plugin 1.7.0 → 1.8.0
> Do not re-derive: a feature link is a `> Issue:` line or a `- [ ]` row above the first `### Slice` heading; flat legacy plans with no slice headings skip the check; fixtures live in `tests/fixtures/slice/validate-two-links/` and `ready/todo-header-*.md`; slice/SKILL.md `--file` section carries a note that it files only legacy blocks — slice 3 rewrites it
> Surface: none (check exit 0)

### Slice 2/14 — Interfaces section and mode
- [x] Interfaces section and mode <!-- task-id: plan.specs-aposd-first-build-md.interfaces-section-and-mode --> — Slice 2/14: both spec templates carry `## Interfaces`; `slice.py ready` prints `mode=design` or `mode=tdd`; `validate`… ([#312](https://github.com/Joaovsales/jplugin-agentic-development/issues/312)) (blocked-by: plan.specs-aposd-first-build-md.plan-block-of-slice-headers)
  [x] TDD: tests/test-slice.sh § mode — a new block whose spec § Interfaces `Path:` matches slice 1 prints `ready: 1 <name> mode=design`, slice 2 `mode=tdd`, every legacy slice `mode=tdd`; an entry with no `Path:` fails `validate` -> interfaces parser and mode in `ready` (AC 3)
  [x] TDD: tests/test-doc-conventions.sh § templates — both templates carry `## Interfaces` with the five fields, and the architecture heading list at :146-149 includes it -> template sections (AC 9)
> Handover: landed 72b9aa3..1e9380c — `slice.py` gains `parse_interfaces`, `_interfaces_problems`, `_slice_mode`, `_block_is_legacy`; `ready` prints `ready: <n> <name> mode=<design|tdd>`; `validate` exits 1 on an § Interfaces entry with no `Path:`; both spec templates carry an optional `## Interfaces` with the five fields (plan template before `## Risks`, architecture template between Data models and Risks)
> Do not re-derive: a block is legacy when any slice header row carries `task-id:` → always `mode=tdd`; a Path is matched literally against Surface globs via the existing `match_path`; no spec § Interfaces → every slice tdd; no strict parser of the `ready:` line exists (tests match substrings); fixtures in `tests/fixtures/slice/mode/`
> Surface: none (check exit 0)

### Slice 3/14 — Feature issue in build
- [x] Feature issue in build <!-- task-id: plan.specs-aposd-first-build-md.feature-issue-in-build --> — Slice 3/14: `/slice --file` is gone; `/build` pre-flight upserts the feature row once; every slice is dispatched to a s… ([#313](https://github.com/Joaovsales/jplugin-agentic-development/issues/313)) (blocked-by: plan.specs-aposd-first-build-md.interfaces-section-and-mode)
  [x] TDD: tests/test-doc-conventions.sh § one-issue — slice/SKILL.md has no `--file` mode; build-prompt.md instruction 1 names no `/slice --file` and stays byte-identical to slice/SKILL.md; build/SKILL.md pre-flight names one `upsert --derive-id plan` with `--apply`, gated on an unlinked feature row, continuing on `local-pending`; the delegation prompt carries Delivers and ACs; every slice dispatches, a lone one included, and the "Main context directly" row and the separate in-place rule are gone; no per-slice claim; system-design-planning § Hand off and AGENTS.md step 4 rewritten -> skill and reference text (AC 4)
> Handover: landed 668d282..986f933 — `/slice --file` and its section are gone; build-prompt instruction 1 is "`/build`'s pre-flight links the feature issue: one upsert, only when the plan's feature row has no link" (byte-identical in slice/SKILL.md and references/build-prompt.md); `/build` § Pre-Flight: Link the Feature Issue runs one `upsert --derive-id plan --spec … --title "<feature>" --apply [--approve]`, prints `feature issue pending:` / `feature issue not filed:` and continues; a legacy block files nothing new; one dispatch rule for every slice (inline only on a harness with no sub-agents); the delegation prompt carries Delivers and ACs; AGENTS.md steps 3–4 and system-design-planning § Hand off rewritten
> Do not re-derive: the "Main context directly" row became `backend-developer`; the per-slice "Claim it" sentence is gone; README's skills-table row for /slice mirrors slice/SKILL.md's description (pinned by test-design-stack-video.sh); test-doc-conventions.sh still pins yolo's and make-it-simpler's `--file` text — slice 4 replaces those pins; `upsert.py:223` docstring still names `/slice --file` — slice 5
> Surface: `[SURFACE] +README.md` (description mirror); check vs 668d282 otherwise clean

### Slice 4/14 — Callers of the old filing
- [x] Callers of the old filing <!-- task-id: plan.specs-aposd-first-build-md.callers-of-the-old-filing --> — Slice 4/14: routines use their claimed issue; wrap-up closes one feature issue and keeps the legacy per-row path; `/yol… ([#314](https://github.com/Joaovsales/jplugin-agentic-development/issues/314)) (blocked-by: plan.specs-aposd-first-build-md.feature-issue-in-build)
  [x] TDD: tests/test-doc-conventions.sh § filing-callers — routines.md § Crossing the plan handover writes the claimed issue as `> Issue:` and files nothing; closure-actions.md writes one `Closes #N` for a new block and keeps `Closes #A, closes #B` for legacy rows; yolo resumes an open slice header or a legacy `TDD:` row; no `/slice --file` under .agents -> reference and skill text (AC 5)
> Handover: landed f52fa7c..ccd2b14 — routines.md § Crossing the plan handover writes the routine's claimed issue as the block's `> Issue:` line and the pre-flight files nothing; closure-actions.md § Issue linkage writes one `Closes #N` for a new block's feature issue and keeps per-row `Closes #A, closes #B` for legacy blocks; /yolo resumes an open slice header or a legacy `TDD:` row, pre-flight without `--approve`; make-it-simpler and task-registry/SKILL.md name no `/slice --file`
> Do not re-derive: the only `slice.*--file` left under .agents is `upsert.py:223` (slice 5); 13 "filing-callers" pins in test-doc-conventions.sh; test-routines-contract.sh's crossing-section pins now check `> Issue:` and "files nothing"
> Surface: `[SURFACE] +tests/test-routines-contract.sh` (pinned the old crossing text)
> Open: test-routine-escalation-handoff.sh and the baseline-failing routine/registry files were not compared by the agent — the next central affected run covers them

### Slice 5/14 — Remove orphaned parent links
- [x] Remove orphaned parent links <!-- task-id: plan.specs-aposd-first-build-md.remove-orphaned-parent-links --> — Slice 5/14: `upsert --parent` and `_seeded_from_row` are deleted with their tests and backlog items; a pre-written feat… ([#315](https://github.com/Joaovsales/jplugin-agentic-development/issues/315)) (blocked-by: plan.specs-aposd-first-build-md.callers-of-the-old-filing)
  [x] TDD: tests/test-task-registry.sh — `upsert --parent` is an unknown argument, `_seeded_from_row` is gone, the § parent section is removed, and a pre-written `- [ ] <feature> <!-- task-id: plan.x -->` row is refreshed in place by `upsert --apply`, never duplicated -> delete `--parent`, `_link_parent_line`, `_seeded_from_row`, the flag row and the From-#106 pending-link items (AC 6)
> Handover: landed 6601ec3..30024ba — `upsert.py` loses `_seeded_from_row`, `_preview_parent_line`, `_link_parent_line` and the `parent_ref` plumbing; `task-registry.py` loses the `--parent` flag (exits 2, "unrecognized arguments"); task-registry/SKILL.md loses the `--parent` paragraph; three From-#106 pending-link backlog items removed; a pre-written feature row is refreshed in place by `upsert --apply` (local provider, created then updated, one row)
> Do not re-derive: provider `link_parent` (base/github/local) stays as a contract method pinned by test-task-registry.sh, now with no production caller; `escalation._authoritative_parent` is still used by escalation; the #106 plan's Slice 3/7 `--parent` rows are marked superseded in tasks/todo.md
> Surface: `[SURFACE] +.agents/skills/task-registry/scripts/task-registry.py` (defined the flag)
> Open: test-task-registry.sh ran only as an extract here (the full file takes >2 h on this host); the central affected run and Linux CI must prove the rest

### Slice 6/14 — One home for TDD
- [x] One home for TDD <!-- task-id: plan.specs-aposd-first-build-md.one-home-for-tdd --> — Slice 6/14: `/tdd` holds red-green-refactor and Prove-It; `/build` calls it and loses § TDD Discipline; the retirement… ([#316](https://github.com/Joaovsales/jplugin-agentic-development/issues/316)) (blocked-by: plan.specs-aposd-first-build-md.callers-of-the-old-filing)
  [x] TDD: tests/test-tdd-retirement.sh rewritten — tdd/SKILL.md holds the loop, Prove-It, the anti-pattern reference and the excuse table; no other skill restates them; build/SKILL.md has no § TDD Discipline and invokes `/tdd`; `or at minimum` appears nowhere; sync/SKILL.md :391 and :557 updated; test-install-sh.sh fixture moved off `tdd`; README skills row -> new skill, build delegation (AC 7)
> Handover: landed cec4451 — `.agents/skills/tdd/SKILL.md` (Iron Law, loop per criterion, Prove-It, red flags, rationalizations; argument `<criteria> [surface]`); `testing-anti-patterns.md` moved from build/references to tdd/references; build/SKILL.md lost § TDD Discipline and its dispatch instruction now says "run each acceptance criterion — and a legacy block's `TDD:` rows — through `/tdd`"; sync/SKILL.md uses `deslop` as its retired example; test-install-sh.sh fixtures use `deslop`; test-tdd-retirement.sh is now the invariant test.
> Do not re-derive: install.sh's retired-name NOTE skips any name present in the repo, so the revived `tdd` is never reported or removed; `/debug` must call `/tdd` by that name (slice 7).
> Surface: undeclared: .agents/skills/tdd/references/testing-anti-patterns.md ([SURFACE] the anti-pattern reference AC7 names had to move with the rules); untouched: tests/test-doc-conventions.sh

### Slice 7/14 — Writers stop emitting TDD rows
- [x] Writers stop emitting TDD rows <!-- task-id: plan.specs-aposd-first-build-md.writers-stop-emitting-tdd-rows --> — Slice 7/14: `/debug` writes plain criterion rows and runs them through `/tdd`; the lanes, routine prompts and `planner`… ([#317](https://github.com/Joaovsales/jplugin-agentic-development/issues/317)) (blocked-by: plan.specs-aposd-first-build-md.one-home-for-tdd)
  [x] TDD: tests/test-tdd-retirement.sh § debug and tests/test-sweep-routines.sh — debug/SKILL.md writes `## Fix: #N — <title>` with plain `- [ ] <criterion>` rows and invokes `/tdd`; lanes, routine prompts and both planner copies contain no `TDD:` and say `/debug` runs the fix through `/tdd`; test-sweep-routines.sh:136 asserts the plain-row form; agent parity green -> text edits (AC 8)
> Handover: landed 00db657..a595979 — `/debug` writes `## Fix: #N — <title>` with plain `- [ ] <criterion>` rows and runs them through `/tdd` (Prove-It) itself; lanes fix/refactor/simplify, routine prompts fix/improve/plan and both planner.md copies name no `TDD:` row; test-sweep-routines.sh pins the plain-row form; test-tdd-retirement.sh pins `/debug` → `/tdd` and scopes its historic-copy check to copies up to the retirement commit 7148020 (32/32).
> Do not re-derive: the fix lane kept its `/build` step here; the pre-push review removed it (a538aeb: `/debug` owns the fix end to end, chain `/debug -> /quality-gate -> /wrap-up-session`); remaining `TDD:` mentions (build/SKILL.md legacy headers, slice.py, plan-block.md, yolo, index.py, README, fixtures) are legacy readers, not writers (D10).
> Surface: untouched: tests/test-agents.sh, tests/test-doc-conventions.sh

### Slice 8/14 — Thinner build
- [x] Thinner build <!-- task-id: plan.specs-aposd-first-build-md.thinner-build --> — Slice 8/14: the design-stack gates and harness dispatch notes move to `build/references/`; a budget pins `build/SKILL.m… ([#318](https://github.com/Joaovsales/jplugin-agentic-development/issues/318)) (blocked-by: plan.specs-aposd-first-build-md.writers-stop-emitting-tdd-rows)
  [x] TDD: tests/test-doc-conventions.sh § build-budget and tests/test-design-stack-*.sh — `build/SKILL.md` is at most 600 lines; the 3D and video guard needles are read from `build/references/`; the Ceiling-tier sentence stays in SKILL.md so test-model-tiers.sh stays green -> move sections, leave a one-line pointer each (AC 12)
> Handover: landed f776fcd — build/SKILL.md 624→579 lines; new build/references/design-stack-gates.md (DESIGN.md/concept-approval pre-flight bullets, 3D and video gates, frontend delegation context) and build/references/harness-dispatch.md (Codex debug-escalation, Pi+OpenRouter note, Pi and Codex Dispatch sections), each with a one-line pointer left in SKILL.md; test-doc-conventions.sh pins ≤600 lines and both pointers; design-stack 3d/video/workflow tests read the reference file.
> Do not re-derive: only 21 lines of headroom remain under 600 — slice 11's design-mode loop must put its detail in build/references/ and leave a short section plus pointer in SKILL.md; the Ceiling-tier sentence and Claude Code Task Dispatch stay in SKILL.md (test-model-tiers.sh pins them).
> Surface: undeclared: tests/test-model-tiers.sh ([SURFACE] its seven Codex-dispatch assertions now read references/harness-dispatch.md)
> Open: new assertions were written before the move but their red run was not recorded; red is implied (624 > 600, pointers absent before the move).

### Slice 9/14 — Test freeze check
- [x] Test freeze check <!-- task-id: plan.specs-aposd-first-build-md.test-freeze-check --> — Slice 9/14: `slice.py check --index` reads `> Frozen:` and `> Test amended:` and exits 3 on `frozen-edited:`, `amended-… ([#319](https://github.com/Joaovsales/jplugin-agentic-development/issues/319)) (blocked-by: plan.specs-aposd-first-build-md.interfaces-section-and-mode)
  [x] TDD: tests/test-slice.sh § freeze — in a fixture repo with `> Frozen: S..F`: a test from `S..F` edited after `F` prints `frozen-edited:` and exits 3; with `> Test amended: <path> — <reason>` it exits 0; a new file after `F` beside a contract test is `frozen-edited:`; an amendment naming another file prints `amended-unknown:`, exit 3; no `> Frozen:` on a design-mode slice prints `missing freeze commit`, exit 3; a `tasks/` file is never a contract test; surface drift alone exits 1 -> `--index` freeze rule in `check` (AC 10)
> Handover: landed 6c8c401..aeb5c08 — `slice.py check --index tasks/todo.md` on a design-mode slice reads `> Frozen: <S>..<F> …` and `> Test amended: <path> — <reason>` under the slice heading; prints `frozen-edited: <path>`, `amended-unknown: <path>` or `missing freeze commit` and exits 3; surface drift alone 1; clean 0; bad input (missing index, block not naming the spec) 2; without `--index` or on a tdd-mode slice `check` is unchanged
> Do not re-derive: contract tests = files changed in `S..F` outside `tasks/`; a new file after `F` in a contract test's directory is `frozen-edited` and an amendment may name it (AMBIGUITY picked B); freeze lines are still printed alongside `undeclared:`/`untouched:`; fixture `tests/fixtures/slice/freeze/spec.md`; the live-plan assertion in test-slice.sh only requires every `ready:` line to be `mode=tdd`
> Surface: none (check exit 0)
> Open: `--index` is undocumented in /slice and /build — slice 11 documents it in the design-mode loop

### Slice 10/14 — Test-engineer persona
- [x] Test-engineer persona <!-- task-id: plan.specs-aposd-first-build-md.test-engineer-persona --> — Slice 10/14: the persona exists in both trees with its Write and Review jobs and is registered everywhere agents are li… ([#320](https://github.com/Joaovsales/jplugin-agentic-development/issues/320)) (blocked-by: plan.specs-aposd-first-build-md.thinner-build)
  [x] TDD: tests/test-agents.sh and tests/test-model-tiers.sh — test-engineer.md exists in both trees, byte-identical, no `model:`, with a Write job (Builder) and a Review job (Reviewer); listed in model-routing.md § Agents, agent-policy.toml, the README agent table, PI_SETUP.md and .claude/AGENTS.md; in the four-axis list -> persona file and registrations (AC 13)
> Handover: landed 55a2e99 — `.agents/agents/test-engineer.md` and `.claude/agents/test-engineer.md`, byte-identical, no `model:`; Write job (Builder; spec sections + stub paths in, interface-only test files plus `context: fresh | forked | inline` out) and Review job (Reviewer, model per dispatch; diff, spec, tests, `> Frozen:`/`> Test amended:` lines in, four-axis findings out); registered in model-routing.md, agent-policy.toml (one Builder role, workspace-write), README, PI_SETUP.md (+ Pi agentOverrides pin), .claude/AGENTS.md; test-agents.sh §9 and test-model-tiers.sh §13 pin it.
> Do not re-derive: the Write and Review dispatch rules live in the persona — slice 11 dispatches Write with model `sonnet` and records its `context:` on `> Frozen:`; slice 12 dispatches Review with model `sonnet` in quality-gate Phase 5, adds the persona to receipt.py POLICY_FILES (receipts go stale) and to tests/test-review-context.sh REVIEW_PERSONAS; AGENTS.md § Agents does not yet name test-engineer (slice 11 owns AGENTS.md).
> Surface: none

### Slice 11/14 — Design-mode loop
- [x] Design-mode loop <!-- task-id: plan.specs-aposd-first-build-md.design-mode-loop --> — Slice 11/14: `/build` runs design-mode slices one at a time in the main tree: stubs, Write dispatch, red tests and `> F… ([#321](https://github.com/Joaovsales/jplugin-agentic-development/issues/321)) (blocked-by: plan.specs-aposd-first-build-md.thinner-build, plan.specs-aposd-first-build-md.test-freeze-check, plan.specs-aposd-first-build-md.test-engineer-persona)
  [x] TDD: tests/test-doc-conventions.sh § design-mode — build/SKILL.md names, in order, no worktree isolation for design slices, stubs of new or changed entry points committed, a `test-engineer` Write dispatch carrying only § Acceptance Criteria, § Interfaces, § Edge Cases (or § Component contracts and § Data models) and stub paths, tests committed and run red, `> Frozen:` written with `context: fresh`, `forked` or `inline` (Codex `forked` until Q1 says fresh, in build/references/), implementation, depth pass, `check --index` stopping on exit 3, `> Interface:` handover; the build budget still holds; concepts.md gains design mode and test freeze -> loop text (AC 11)
> Handover: landed 84ee610 — new build/references/design-mode.md: the eight-step loop (stubs commit S → test-engineer Write, only AC/Interfaces/Edge Cases or Component contracts/Data models plus stub paths → tests commit F run red → `> Frozen: <S>..<F> — red: … — context: …` → implement, changes only via `> Test amended:` → depth pass → `check --index` stop on 3 → handover with `> Interface: <path> — <entry points>`), resume and duplicate rules; build/SKILL.md (591 lines) keeps a short design-mode paragraph in Parallel Dispatch Assessment and Slice Close passes `--index tasks/todo.md`; harness-dispatch.md records `context:` per harness (Codex `forked` until Q1); concepts.md gains "design mode" and "test freeze"; AGENTS.md step 4 and § Agents name the loop and test-engineer; test-doc-conventions.sh 952/952.
> Do not re-derive: build/SKILL.md has 9 lines of headroom under 600 — slice 12/13 text goes to quality-gate, not build; the `> Frozen:`/`> Test amended:` formats Phase 5 must read are the ones in design-mode.md steps 4–5.
> Surface: none (check exit 0)

### Slice 12/14 — Test adequacy review
- [x] Test adequacy review <!-- task-id: plan.specs-aposd-first-build-md.test-adequacy-review --> — Slice 12/14: `/quality-gate` Phase 5 dispatches the `test-engineer` Review job with the freeze lines; findings count to… ([#322](https://github.com/Joaovsales/jplugin-agentic-development/issues/322)) (blocked-by: plan.specs-aposd-first-build-md.design-mode-loop)
  [x] TDD: tests/test-quality-receipt.sh and tests/test-doc-conventions.sh — Phase 5 dispatches `test-engineer` (Review) after the affected tests pass, passing every `> Frozen:` and `> Test amended:` line, or `no spec — <reason>`; a receipt with a phase-5 reviewer entry validates; unresolved SHOULD-FIX counts toward HOLD; POLICY_FILES lists the persona -> gate text, receipt policy list, dispatch-contract entry (AC 14)
> Handover: landed 0eb4967 — quality-gate Phase 5 § 5.1 dispatches the test-engineer Review job (model `sonnet`) after the affected tests pass, with the seven items plus every `> Frozen:`/`> Test amended:` line; a non-`fresh` or missing `context:` raises past-interface tests to ≥ SHOULD-FIX; `no spec — <reason>`; report-only; each unresolved SHOULD-FIX counts toward HOLD; a phase-5 reviewer entry is recorded (receipt.py already accepted it — no validator change); POLICY_FILES includes `.agents/agents/test-engineer.md`; review-dispatch-contract.md names the Review job; test-quality-receipt.sh 74/74.
> Do not re-derive: test-engineer is not in tests/test-review-context.sh REVIEW_PERSONAS because the persona lacks `## Context Intake` and `**Out of scope**` (fix-up after slice 12); two test-citations.sh failures come from this build — test-engineer.md:89 bare `finding-model.md` § *Deferrals*, build/SKILL.md:83 cites a missing § *Pre-Flight* in design-stack-gates.md (fix-up after slice 12).
> Surface: none (check exit 0)
> Open: test-doc-conventions.sh not re-run in full after the last Phase 5 rewording — slice 13's final run covers it.

### Slice 13/14 — Gate fixes
- [x] Gate fixes <!-- task-id: plan.specs-aposd-first-build-md.gate-fixes --> — Slice 13/14: deslop keeps decision comments and flags contradicting ones; the parameter rule names shallow interfaces;… ([#323](https://github.com/Joaovsales/jplugin-agentic-development/issues/323)) (blocked-by: plan.specs-aposd-first-build-md.test-adequacy-review)
  [x] TDD: tests/test-doc-conventions.sh § gate-fixes — quality-gate Phase 2 keeps interface and decision comments and flags a comment contradicting its code; Phase 1 has no `options object` and names a long parameter list as a shallow-interface signal; AGENTS.md matches D17 -> gate and AGENTS.md text (AC 15)
  [x] TDD: tests/test-agents.sh § design-severity — finding-model.md § Gates says a boundary-moving fix is never `gated_auto`; both software-design-expert-review.md copies rate R2 SHOULD-FIX and define R10 as conjoined methods -> reference and persona text (AC 16)
> Handover: landed 6c530f4..8b3c56f — quality-gate Phase 1.2 says a long parameter list signals a shallow interface (fix the interface, not the call site); Phase 2 keeps interface, decision and hidden-assumption comments and flags a contradicting one; finding-model.md § Gates: a boundary-moving fix is never `gated_auto`; both software-design-expert-review.md copies rate R2 SHOULD-FIX and define R10 as conjoined methods (order protocols → R8); AGENTS.md matches D17 and names Phase 1 and Phase 4; test-agents.sh 274/274, test-doc-conventions.sh 979/979 (covers slice 12's Phase 5 wording). Fix-up 6c530f4 (slices 8/10): test-engineer gained `## Context Intake`/`**Out of scope**` and joined test-review-context.sh REVIEW_PERSONAS (130/130); three citations repaired (test-citations.sh 6/6).
> Do not re-derive: every gate wording change of AC15/AC16 is pinned in test-doc-conventions.sh and test-agents.sh; slice 14 is the manual /eval Mode B, which edits only tests/fixtures/build-eval/**.
> Surface: undeclared: .agents/agents/test-engineer.md, .claude/agents/test-engineer.md, .agents/skills/build/SKILL.md, tests/test-review-context.sh — all from fix-up 6c530f4, not slice 13

### Slice 14/14 — Build A/B eval
- [x] Build A/B eval <!-- task-id: plan.specs-aposd-first-build-md.build-a-b-eval --> — Slice 14/14: two seeded features with an answer key; a Mode B `/eval` compares master `/build` with design-mode `/build… ([#324](https://github.com/Joaovsales/jplugin-agentic-development/issues/324)) (blocked-by: plan.specs-aposd-first-build-md.gate-fixes)
  [x] TDD: manual — tests/fixtures/build-eval/ holds two seeded features and an answer key; `/eval` Mode B, N ≥ 2 per arm, arm A master `/build` on a legacy plan, arm B design-mode `/build`; scores AC coverage, freeze violations, design findings and cost; reports the keep-or-revert rule result; report path in the PR body -> fixtures and eval run (AC 17)
> Handover: landed 630838f..1833af2 — `tests/fixtures/build-eval/` seeds, runbook and answer key; 8 Mode B runs (2 per arm per feature) and one blind Opus judge pass; report `tasks/eval-aposd-first-build.md`: the rule says revert slices 9 and 11 (AC coverage A 1.000 vs B 0.833; transcript design findings A 2.0 vs B 4.0; cost A 0.63 vs B 1.09, 1.74×, holds).
> Do not re-derive: each run dir needs its arm's `.agents/` and `.claude/agents/` (`git archive`), or `/build` runs inline with no `slice.py` and the arms cannot differ; arm A is the merge-base 4c2f3c2, arm B b2504fe; probes, freeze check, judge inputs and scores live in the session scratchpad and `~/work-logs/`.
> Surface: none outside the fixtures (runbook fix `1833af2`).
> Open: none — round 2 (after routing fix e95d17f) met equal AC coverage at 3.09× cost with no fewer design findings; the owner chose revert, landed in 66dba11 (spec D23)

## Session Summary — [2026-10-21] [4c2f3c2..19bb9af]
- Completed: aposd-first-build slices 1–14 (#311–#324); AC17 eval in two rounds (`tasks/eval-aposd-first-build.md`); design mode reverted by the owner's call (66dba11, spec D23); master merged (19bb9af); tech debt filed as #328–#331.
- Pending: none in this plan. #331 (design mode untested on Codex and Pi) is moot after the revert.
- Pre-push review (2026-10-22): the owner asked for every gate finding to be fixed and the receipt turned GO; six design-review rounds (f626495..24a22d6) ended GO, the test-engineer review ran at Phase 5.1, and the affected tests were run on Linux (WSL clean clone) because the Windows failures below are platform-only.
- Carry-forward: pre-existing Windows-only failures accepted by the owner (#328, #129, #203, #269); `link_parent` has no production caller (#329); two test gaps (#330).

## Plan: session-viz-mod
> Spec: specs/session-viz-mod.md

### Slice 1/5 — Shell, phase and status line
- [x] Shell, phase and status line <!-- task-id: plan.specs-session-viz-mod-md.shell-phase-and-status-line --> — Slice 1/5: The manifest, the $.state contract, the pane shell composing five section slots, the phase and [ROUTE] reade… ([#299](https://github.com/Joaovsales/jplugin-agentic-development/issues/299))
  [x] TDD: mods/session-viz/hooks/register.test.ts § shell — `claude plugin validate` and `claude plugin test` pass on 2.1.299 or later; `session.start` and `/session-viz` open the pane `session-viz`; the tree mounts on `terminal` and `desktop` with one empty line per section; a `tool.call` result passes through the mod unchanged -> plugin.json, hooks.json, register.tsx, state.ts, types/index.d.ts, the four section stubs, README.md (AC 1)
  [x] TDD: mods/session-viz/hooks/register.test.ts § phase — a `skill.prompt` for `jplugin:build` reads `BUILD · build`; a main-loop `turn.step` answer carrying `[ROUTE] lane=fix | chain=debug, quality-gate | reason: a defect` sets lane and chain; a `prompt.submit` naming `specs/x.md` records the spec -> phase.tsx: the skill-to-phase map (D8), the `[ROUTE]` parser, the generator `turn.step` hook, `PhaseSection` (AC 2)
  [x] TDD: mods/session-viz/hooks/register.test.ts § status line — a `session.measure` with percent 42 and usd 1.2345 sets `viz · BUILD · build · ctx 42% · $1.23`, unknown fields left out -> the status-line builder in register.tsx over the phase, plan, measure and agents atoms (AC 3)
> Handover: landed fa5670c..19e974d — the manifest, hooks.json, the types/index.d.ts contract, hooks/state.ts (helpers, INITIAL_* values, statusLine and refreshStatus), hooks/register.tsx (session.start, /session-viz, session.measure, the Pane render composing PhaseSection, PlanSection, AgentsSection, GatesSection, DispatchIssues and DrillDown), hooks/phase.tsx (the D8 map, the [ROUTE] and spec parsers), the four section stubs and register.test.ts (3 tests green on 2.1.303)
> Do not re-derive: claude plugin validate refuses `$` inside an object literal and refuses read/update on an atom imported from another file, so every module declares `atom({ plugin: 'session-viz', key } as const, INITIAL_X)` locally with the initial from state.ts; a section render takes `(d: Draw, …)` with `Draw = { t: Table; width; view? }` and `$` only as a leading positional argument (AgentsSection, DrillDown); a turn.step hook is `async function*` with `yield* next(e)`; register.test.ts § world() holds a test bottom for every `$` op the mod calls
> Surface: undeclared: tasks/todo.md (the plan index, rows marked [x]); untouched: none

### Slice 2/5 — Agents tree and drill-down
- [x] Agents tree and drill-down <!-- task-id: plan.specs-session-viz-mod-md.agents-tree-and-drill-down --> — Slice 2/5: The sub-agent tree with stage glyphs and statuses, per-agent footprints from tool calls and steps, and the p… ([#300](https://github.com/Joaovsales/jplugin-agentic-development/issues/300)) (blocked-by: plan.specs-session-viz-mod-md.shell-phase-and-status-line)
  [x] TDD: mods/session-viz/hooks/agents.test.ts § tree — a `code-reviewer` spawned under a running `general-purpose` draws indented with `◐` and stage `review`; after its `turn.complete` (answer, 12000 ms) it reads `✓ … 12s`; a `killed` agent only `$.agent.list()` knows draws `✗` as a root -> `agent.spawn`, `turn.complete`, the 5 s list merge, `AgentsSection` (AC 4)
  [x] TDD: mods/session-viz/hooks/agents.test.ts § footprint — Read `a.md`, Edit `b.ts`, Grep `foo` in `src`, Bash `npm test` and two `turn.step`s (index 0 and 1, messageCount 7) under agent X give read `[a.md]`, edited `[b.ts]`, grepped `[foo in src]`, commands `[npm test]`, 4 calls, 2 steps, 7 messages; a 41st read entry drops the oldest and the drill-down says `+1 more` -> the `tool.call` footprint hook on `String(e.tool)`, generator `turn.step` counts, 40-entry caps (AC 5, D16)
  [x] TDD: mods/session-viz/hooks/agents.test.ts § drill-down — pressing `agent:X` answers `{ element: 'agent:X' }`, scrolls to its `tool_use_id` and opens the brief and footprint; pressing again closes it; `$.session.messages` is never called -> the `selected` atom, `$.ui.scroll`, `DrillDown` with the 2000-character prompt cap (AC 6)
> Handover: landed 001a1a2 — hooks/agents.tsx (the agent tree with factory-board's stage derivation and glyphs, the footprint hooks, the 5 s `$.agent.list()` merge, the AskUserQuestion ⚑, the drill-down with the 2000-character prompt cap) and hooks/agents.test.ts (3 tests: tree, footprint, drill-down)
> Do not re-derive: the engine refuses a second matcher-less hook on one event across a plugin's files, so every section hook after register.tsx carries a matcher — `{ cwd: /^/ }` on session.start, `{ agentId: /./ }` on the sub-agent turn.step, turn.complete and tool.call; `$.ui.scroll` called from a mounted pane's onPress is not answered by a test bottom (the test asserts the `.catch` debug log line instead); the 40-entry overflow count rides on each row as an extra `dropped` field outside the contract, kept only by spreads; this file's turn.complete sets status, outcome and durationMs only — gates.tsx writes the parsed fields
> Surface: undeclared: none; untouched: none

### Slice 3/5 — Plan progress
- [x] Plan progress <!-- task-id: plan.specs-session-viz-mod-md.plan-progress --> — Slice 3/5: The tasks/todo.md plan-block parser, the active-block choice and the re-read triggers behind the Plan section ([#301](https://github.com/Joaovsales/jplugin-agentic-development/issues/301)) (blocked-by: plan.specs-session-viz-mod-md.shell-phase-and-status-line)
  [x] TDD: mods/session-viz/hooks/plan.test.ts § parse — two `## Plan:` blocks and a recorded spec matching the first read `slice 1/4 · rows 3/7`, one line per slice and `✓ handover` on the closed one; without a recorded spec the last block holding an open `[ ]` row is shown -> `parsePlan(text, spec?)` over `\r`-stripped text, the active-block choice (D9), `PlanSection` (AC 7)
  [x] TDD: mods/session-viz/hooks/plan.test.ts § re-read — an Edit or Write whose `file_path` ends with `tasks/todo.md` re-reads after the call and the section changes; a missing file reads `no plan block` and no hook fails -> the `tool.call` re-read trigger after `next(e)`, the `session.start` first read, a failed `fs.read` handled (AC 8)
> Handover: landed d995ece — hooks/plan.tsx (`parsePlan` over the `## Plan:` grammar with the D9 active-block choice, matched session.start / tool.call / prompt.submit re-read hooks, `PlanSection`) and hooks/plan.test.ts (4 tests: parse, grammar, re-read, missing file)
> Do not re-derive: the prompt.submit hook parses the spec from `e.text` itself because the phase atom does not yet hold it when this hook's `next` resolves; the tool.call matcher is `{ tool: /^(?:Edit|Write|MultiEdit)$/, file_path: /tasks[\\/]todo\.md$/ }` so a Read never re-parses; the parser was run over this repository's real tasks/todo.md (compiled to JS in the scratchpad) and read `session-viz-mod · slice 0/5 · rows 3/12`, which is how the misplaced slice-1 handover was found
> Surface: undeclared: none; untouched: none

### Slice 4/5 — Findings and receipt
- [x] Findings and receipt <!-- task-id: plan.specs-session-viz-mod-md.findings-and-receipt --> — Slice 4/5: Four-axis finding, ambiguity, surface and verdict parsing, the quality-receipt reader and the STOP toast beh… ([#302](https://github.com/Joaovsales/jplugin-agentic-development/issues/302)) (blocked-by: plan.specs-session-viz-mod-md.shell-phase-and-status-line)
  [x] TDD: mods/session-viz/hooks/gates.test.ts § findings — a reviewer answer with two `[MUST-FIX | …]` findings (one `1. `-prefixed), one `[NITPICK | …]`, one `[AMBIGUITY]` line and one `[SURFACE] +x.py | reason: y` line reads `MUST-FIX 2 · NITPICK 1`, lists the ambiguity with the agent's type and lists the surface report -> the finding, ambiguity and surface parsers on `turn.complete`, `GatesSection` (AC 9)
  [x] TDD: mods/session-viz/hooks/gates.test.ts § receipt — a `branch-<branch>.json` pointer to a `STOP` receipt toasts `session-viz: quality gate STOP (<fp8>)` once per fingerprint; a `HOLD` receipt is silent; a main-loop `Receipt: STOP <fp8> policy qg1-00000000` line toasts once per turn; Gates reads `receipt STOP <fp8> · tests exit 1 · unresolved N` -> the receipt reader over `$.session.repo().root` and `.git/HEAD` (D12), the `toasted` atom, the `Verdict:` and `Receipt:` line parser (AC 10, D7)
> Handover: landed 2a5a29e — hooks/gates.tsx (the finding, ambiguity, surface, Verdict and Receipt parsers, the D12 receipt reader through `$.session.repo().root` and `.git/HEAD`, the once-per-fingerprint and once-per-turn STOP toasts, matched session.start / turn.complete / Bash hooks, `GatesSection`) and hooks/gates.test.ts (4 tests)
> Do not re-derive: a main-loop `Verdict: … STOP` line carries no fp8, so its toast is `session-viz: quality gate STOP` with no parenthetical; a pointer whose fingerprint is not 64 hex characters reads `receipt unreadable`; a `Receipt:` line's fp8 is also recorded in `toasted.fingerprints` so the file re-read does not toast it again; a sub-agent answer writes `ambiguities`, `surfaces` and `findings` onto its AgentRow by spread and the Gates entry carries the row's type (falling back to the agent id when no row exists); `gates.dispatch` is never written here
> Surface: undeclared: none; untouched: none

### Slice 5/5 — Dispatch checks
- [x] Dispatch checks <!-- task-id: plan.specs-session-viz-mod-md.dispatch-checks --> — Slice 5/5: The off-tier and missing-contract-item checks on every agent.spawn, their toasts and their rows under Gates ([#303](https://github.com/Joaovsales/jplugin-agentic-development/issues/303)) (blocked-by: plan.specs-session-viz-mod-md.shell-phase-and-status-line)
  [x] TDD: mods/session-viz/hooks/dispatch.test.ts § tiers — `backend-developer` on `opus` toasts off-tier; `code-reviewer` on `sonnet` toasts; `critic` on `opus` under `claude-sonnet-5-5` is silent; `planner` on `opus` is silent; `general-purpose` on any model is silent; each toast is a row under Gates -> the tier table and off-tier rule (D11), `dispatchIssues` in the gates atom, the `DispatchIssues` render (AC 11)
  [x] TDD: mods/session-viz/hooks/dispatch.test.ts § contract — a `code-reviewer` prompt carrying all seven markers is silent; the same prompt without `deferrals: none` and the boundary words toasts `session-viz: code-reviewer dispatch missing contract item(s) 5, 6` once; a `general-purpose` spawn with no markers is silent -> the seven markers (D10) checked on reviewer types by the last `:` segment (AC 12)
> Handover: landed f8dc7bf — hooks/dispatch.tsx (the `ROUTING` persona table and `tierOf` for D11, the seven `ITEM_PRESENT` markers for D10, one matched agent.spawn hook `{ subagentType: /./ }`, `DispatchIssues`) and hooks/dispatch.test.ts (2 tests: tiers, contract)
> Do not re-derive: agents.tsx owns the matcher-less agent.spawn, so this hook needs its matcher to load; a critic spawn that fits the planner floor is silent and never lands in `gates.dispatch`; `$.agent.spawn` in a test must pass every required AgentSpawnInput field (parentModel included) or `tierOf` throws and the engine skips the hook; the test's `$` is `Engine` from 'claude-code/testing', not `EngineInterface`
> Surface: undeclared: none; untouched: none

## Plan: diagram-skill
> Spec: specs/diagram-skill.md

### Slice 1/7 — Skill core
- [x] Skill core <!-- task-id: plan.specs-diagram-skill-md.skill-core --> — Slice 1/7: `/diagram` skill page, README row, and the resolver script that checks the tool and Node, then resolves the… ([plan.specs-diagram-skill-md.skill-core](tasks/details/plan.specs-diagram-skill-md.skill-core.md))
  [x] TDD: tests/test-diagram-skill.sh § frontmatter — `name: diagram`, universal harness, description names diagram/draw/visualize/archify; test-skill-frontmatter.sh and render-skills-table.py --check pass -> SKILL.md frontmatter and regenerated README row (AC 1)
  [x] TDD: tests/test-diagram-skill.sh § resolver — empty ARCHIFY_HOME exits non-zero with exactly one install command; node shimmed to v16 exits non-zero naming Node ≥ 18; no HTML written -> resolver script's tool and Node checks (AC 2)
  [x] TDD: tests/test-diagram-skill.sh § browser — no browser on PATH but a playwright-cli browser dir exports ARCHIFY_CHROME to that Chromium; neither exports nothing and prints the without-browser-evidence marker -> resolver's browser resolution order (AC 3)
> Handover: landed f495857..c9bc4b0 (+ 1.7.0 bump) — `.agents/skills/diagram/SKILL.md` (frontmatter, Overview, Step 1 resolve, Output, Edge cases, Integration), `.agents/skills/diagram/scripts/archify.sh` (`resolve` | `install-command`; constants `ARCHIFY_REPO`, `ARCHIFY_TAG="v3.2.0"`; stdout is only `export ARCHIFY_HOME|ARCHIFY_BIN|ARCHIFY_SKILL[|ARCHIFY_CHROME]=` lines, notes on stderr prefixed `archify:`), the README row regenerated by `scripts/render-skills-table.py`, and `tests/test-diagram-skill.sh` §§ frontmatter/resolver/browser (33 assertions). `.claude-plugin/plugin.json` bumped 1.6.5 → 1.7.0: `tests/test-plugin-manifest.sh`'s version guard fails any `.agents/skills` change without a bump ([SURFACE] +.claude-plugin/plugin.json).
> Do not re-derive: the install command is `git clone --depth 1 --branch v3.2.0 --filter=blob:none --sparse https://github.com/tt-a1i/archify "<home>" && git -C "<home>" sparse-checkout set --no-cone /archify/ /LICENSE`, identical in install.sh step 6c (a sparse clone is 25 MB, holds `archify/` + `LICENSE`, and `finalize` passes every gate from it); the no-browser marker is `automated checks passed without browser evidence`; the Node token is `Node >= 18`; against v3.2.0, `finalize` without a browser exits 0 with `status: "skipped"`, validate/deliver/check `pass` and `browserCheck.ran: false`, so the skill never needs standalone gate commands; browser order is ARCHIFY_CHROME → PATH (google-chrome, google-chrome-stable, chromium, chromium-browser, chrome) → newest `chromium-*` under `$PLAYWRIGHT_BROWSERS_PATH`, `~/.cache/ms-playwright`, `~/Library/Caches/ms-playwright`, `$LOCALAPPDATA/ms-playwright`. Test harness: `run_resolver <home> <path> [ENV=VAL…]` sets `RES_STATUS`/`RES_OUT`/`RES_ERR` in the caller's shell (never call it inside `$(…)`); `make_node_stub` writes a stub whose shebang is the absolute bash because the fixture PATH holds nothing else; `make_fixture_install <home>` plants `archify/bin/archify.mjs` and `archify/SKILL.md`.
> Surface: `undeclared: tasks/todo.md, tasks/details/plan.specs-diagram-skill-md.*.md` (the filing commit) and `.claude-plugin/plugin.json` (the bump); nothing untouched.
### Slice 2/7 — Evidence and conventions
- [x] Evidence and conventions <!-- task-id: plan.specs-diagram-skill-md.evidence-and-conventions --> — Slice 2/7: Upstream SKILL.md read at run time, the four jplugin conventions, the pre-finalize evidence check, and `--re… ([plan.specs-diagram-skill-md.evidence-and-conventions](tasks/details/plan.specs-diagram-skill-md.evidence-and-conventions.md)) (blocked-by: plan.specs-diagram-skill-md.skill-core)
  [x] TDD: tests/test-diagram-skill.sh § upstream-read — SKILL.md names `$ARCHIFY_HOME/archify/SKILL.md` and the four conventions; no type-router, schema or finalize-repair headings restated -> thin SKILL.md over upstream's instructions (AC 4)
  [x] TDD: tests/test-diagram-skill.sh § evidence — SKILL.md requires meta.repository at HEAD, sources on every component and --repo-root; a fixture candidate without sources is rejected by the pre-finalize check -> evidence check in the resolver script (AC 5)
  [x] TDD: tests/test-diagram-skill.sh § refresh — SKILL.md documents `--refresh <path>` as the only regeneration path; wrap-up-session/SKILL.md diff is empty -> refresh section, no wrap-up change (AC 14)
> Handover: landed e912b48 — `.agents/skills/diagram/SKILL.md` gains Step 2 (read `$ARCHIFY_SKILL`, i.e. `$ARCHIFY_HOME/archify/SKILL.md`, and run `node "$ARCHIFY_BIN"` where upstream says `node bin/archify.mjs`), `## jplugin conventions` with `### Evidence`, `### Output location`, `### Browser`, `### Diagrams only`, Step 3 (pre-finalize check, then upstream's `finalize` with `--repo-root` for a codebase and `--out-dir .archify/<slug>/review-<n>` always), `## Refresh — /diagram --refresh <candidate.json | diagram.html>` as the only regeneration path, and three more edge-case rows; `scripts/check-candidate.mjs` (Node, stdlib only) is the evidence check, reached through `archify.sh check-candidate <candidate.json> --repo-root <dir>`; `tests/test-diagram-skill.sh` §§ upstream-read/evidence/refresh (63 assertions in the file now).
> Do not re-derive: the primary-element array per `diagram_type` is architecture→components, workflow/dataflow/tree→nodes, sequence→participants, lifecycle→states, erd→entities, class→types, timeline→events, waterfall→spans (upstream's § Evidence by diagram type); the check rejects a missing `meta.repository`, a `meta.repository.revision` other than `git -C <repo> rev-parse HEAD`, an empty primary array, and any primary element without a non-empty `sources` whose entries carry `path` — each problem on stderr prefixed `archify: `, exit 1, silent exit 0 otherwise, exit 2 for usage/unreadable input; Archify's `--out-dir` relocates every receipt except `<stem>.delivery.json`, which stays beside the HTML as the provenance `check` reads, so that file is committed with the diagram ([AMBIGUITY] below); `/wrap-up-session`'s page contains none of `archify`, `/diagram`, `--refresh`, which is how the test proves it untouched.
> Surface: none undeclared beyond the known filing/bump paths; none untouched (`slice.py check --slice 2 --base ed5d65f`).

### Slice 3/7 — Installer
- [x] Installer <!-- task-id: plan.specs-diagram-skill-md.installer --> — Slice 3/7: `install.sh` clones the pinned tag when Node ≥ 18 is present, reports present or a NOTE otherwise ([plan.specs-diagram-skill-md.installer](tasks/details/plan.specs-diagram-skill-md.installer.md))
  [x] TDD: tests/test-install-sh.sh § archify — isolated HOME with node ≥ 18 clones to ARCHIFY_HOME at 208acba8… and reports installed; second run reports present offline; no node prints a NOTE with the install command and exits 0 -> install.sh section after Playwright (AC 6)
> Handover: landed b6a69a3 — install.sh step 6c (after 6b, before 7; a `6c.` line in the header list): constants `ARCHIFY_REPO`, `ARCHIFY_TAG="v3.2.0"`, `ARCHIFY_COMMIT="208acba8d412335185b2056fedf54b3405df43fb"`, overrides `ARCHIFY_HOME` and `ARCHIFY_URL` (clone-source seam, the `DESIGN_STACK_*_URL` shape); clones into `$ARCHIFY_HOME.tmp.$$`, verifies HEAD == pin, moves into place → `Archify v3.2.0 installed → <home>`; an existing dir at the pin → `Archify v3.2.0 present (<home>)` with no network; another commit → NOTE `left untouched` plus `rm -rf "<home>" && <install cmd>`; no node, node < 18 (`Node >= 18`) or a failed clone → NOTE with the install command; the exit code never changes and nothing prompts. `tests/test-install-sh.sh` § archify: 31 assertions, cases (a)–(e); (e) installs from the real upstream, gated on `git ls-remote` reachability (a `note` line and skip offline), then proves `present` with a bogus `ARCHIFY_URL`.
> Do not re-derive: install.sh's `ok()` prints only its second argument, so "installed"/"present" live in the detail text; `make_node_stub <bin> <version>` already exists in that test; the `step "Installing Archify …"` header prints even when the result is "present".
> Surface: none undeclared beyond slice 1's paths and the filing commit's; none untouched.

### Slice 4/7 — Provenance
- [x] Provenance <!-- task-id: plan.specs-diagram-skill-md.provenance --> — Slice 4/7: `kind: installed` in the upstreams registry and its validator, the notices section, README § Sources and the… ([plan.specs-diagram-skill-md.provenance](tasks/details/plan.specs-diagram-skill-md.provenance.md)) (blocked-by: plan.specs-diagram-skill-md.skill-core)
  [x] TDD: tests/test-upstream-drift.sh § installed — the Archify entry (kind installed, refs/tags/v3.2.0, tag commit baseline) validates; the same entry with paths fails naming `paths` -> `kind` field in check-upstream-drift.py validation and drift report (AC 7)
  [x] TDD: tests/test-upstream-drift.sh § notices — .gitignore ignores .archify/; THIRD_PARTY_NOTICES.md has an Archify section with the MIT text; README § Sources names Archify -> ignore rule, notice section, Sources entry (AC 8)
> Handover: landed 415069d + 1398123 — `.github/upstreams.json` fifth source `archify` (`kind: "installed"`, url `https://github.com/tt-a1i/archify.git`, ref `refs/tags/v3.2.0`, baseline `208acba8d412335185b2056fedf54b3405df43fb`, no `paths`); `scripts/check-upstream-drift.py` gains `SOURCE_KINDS = ("vendored", "installed")`, `validate_kind` (missing `kind` = vendored, unchanged semantics; `sources[i].kind must be "vendored" or "installed"`; `sources[i].paths is not allowed when kind is "installed"`) and `--validate` (schema + notice files, exit 0 silent / exit 2 `invalid registry:`, no Git, no network); `THIRD_PARTY_NOTICES.md` § `## Archify (installed tool)` with the MIT text; README § Sources bullet; `.gitignore` rule `.archify/`; `tests/test-upstream-drift.sh` §§ installed/notices plus the three-home pin assertions (registry baseline == install.sh `ARCHIFY_COMMIT`; `v3.2.0` in install.sh and the resolver) — 94 assertions.
> Do not re-derive: an installed source drifts only when its tag moves (fixture: `git tag -f v3.2.0` on a new commit → `drift: tool`); the `tools` check compares `git -C "$ARCHIFY_HOME" rev-parse HEAD` with the registry's `archify` baseline; the pre-existing `process tree: the helper is dead once the checker returns` assertion is timing-flaky on this machine (passed in one run, failed in two) and predates this feature.
> Surface: none undeclared beyond the known paths; none untouched (`slice.py check --slice 4 --base ed5d65f`).

### Slice 5/7 — Consumer offers
- [x] Consumer offers <!-- task-id: plan.specs-diagram-skill-md.consumer-offers --> — Slice 5/7: One-line diagram offers in `/how` and `/plan`, the architecture diagram as a `/system-design-planning` deliv… ([plan.specs-diagram-skill-md.consumer-offers](tasks/details/plan.specs-diagram-skill-md.consumer-offers.md)) (blocked-by: plan.specs-diagram-skill-md.evidence-and-conventions)
  [x] TDD: tests/test-diagram-skill.sh § how — how/SKILL.md ends its output contract with the one-line offer; explainer-prompt.md no longer says mermaid or ASCII -> offer line and prompt edit (AC 10)
  [x] TDD: tests/test-diagram-skill.sh § plan — plan/SKILL.md § 4 Present carries the one-line offer for multi-component features -> offer line (AC 11)
  [x] TDD: tests/test-diagram-skill.sh § sdp — system-design-planning/SKILL.md names the architecture diagram beside the spec and the no-tool line (install command, continue) -> deliverable paragraph (AC 12)
> Handover: landed 92d33ed — `how/SKILL.md` § Output Format ends with the one-line offer (`/diagram <the subsystem or flow>`, "render nothing until the user says yes") and its § Provenance names the one adapted reference; `how/references/explainer-prompt.md` § How It Works now asks for prose precise enough to draw from and no diagram in the explanation; `plan/SKILL.md` § 4 Present offers `/diagram <feature>` when the feature spans more than one component; `system-design-planning/SKILL.md` § 6 Render produces `specs/<feature>.architecture.html` (candidate `.architecture.json`) through `/diagram` when the tool is installed, prints the install command as one line and continues to Step 7 when it is not, with `✓ Diagram written:` / `○ Diagram skipped:` output lines; `tests/test-diagram-skill.sh` §§ how/plan/sdp (73 assertions then).
> Do not re-derive: `tests/test-how-why-skills.sh` pins every how/why reference by git blob; the explainer prompt's pin moved from `3a36fb67…` to `97a0b3d33f02c361334fbf10597a9fcc42c4a62d` and the FIDELITY comment names the exception ([SURFACE] +tests/test-how-why-skills.sh — the only way to edit a pinned reference); the `pstack-how-why` drift entry still watches upstream's `pstack/skills/how`, unchanged.
> Surface: `undeclared: tests/test-how-why-skills.sh` (the re-pin); none untouched (`slice.py check --slice 5 --base ed5d65f`).

### Slice 6/7 — Tidy tools check
- [x] Tidy tools check <!-- task-id: plan.specs-diagram-skill-md.tidy-tools-check --> — Slice 6/7: The tenth `/tidy` check comparing the installed commit with the registry baseline ([plan.specs-diagram-skill-md.tidy-tools-check](tasks/details/plan.specs-diagram-skill-md.tidy-tools-check.md)) (blocked-by: plan.specs-diagram-skill-md.provenance)
  [x] TDD: tests/test-doc-conventions.sh and tests/test-skill-references.sh pass with the new `tools` row naming ARCHIFY_HOME, the inconclusive case and the Tier 1 remedy -> `tools` row in § The checks plus its edge cases (AC 13)
> Handover: landed 1d92898 — `tidy/SKILL.md` § The checks (heading now `1–11`) gains the `tools` row: `git -C "$ARCHIFY_HOME" rev-parse HEAD` against the `archify` baseline in `.github/upstreams.json`; another commit or a non-checkout → Tier 1 with `rm -rf "$ARCHIFY_HOME" && <install command>` printed, never applied (Law 7); no install → inconclusive with the note; no `archify` registry entry → skipped with the note. Two § Edge cases rows added. `tests/test-diagram-skill.sh` § tidy (7 assertions, 80 in the file now) pins the row's content ([SURFACE] +tests/test-diagram-skill.sh — slice 6 declared no test file, and the row needed one to fail first).
> Do not re-derive: `tests/test-doc-conventions.sh` (867) and `tests/test-skill-references.sh` (241) pass with the row; the skill's frontmatter description still says "Nine checks" — it was already one behind before this slice and changing it would regenerate the README row outside this surface, so it is left for a tidy pass.
> Surface: `undeclared: tests/test-diagram-skill.sh`; none untouched.

### Slice 7/7 — Triggerability eval
- [x] Triggerability eval <!-- task-id: plan.specs-diagram-skill-md.triggerability-eval --> — Slice 7/7: One `/eval` triggerability run over six organic prompts, its report linked, description wording adjusted ([plan.specs-diagram-skill-md.triggerability-eval](tasks/details/plan.specs-diagram-skill-md.triggerability-eval.md)) (blocked-by: plan.specs-diagram-skill-md.consumer-offers)
  [x] TDD: tests/test-diagram-skill.sh § frontmatter still passes after the description edit; the eval report path is linked from § Decisions row 10 or the PR description -> /eval triggerability run and description wording (AC 9)
> Handover: landed 2fd56f6 — `/eval` Mode A over six organic prompts × 2 reps as fresh `claude -p --model sonnet` sessions in `--shared` clones with a neutered origin (this session's sub-agents inherit the 1.6.5 plugin roster snapshotted at session start, so they cannot see `jplugin:diagram`; `claude plugin update jplugin@jplugin-agentic-development` refreshed the cache to 1.7.0 for fresh processes): 3/6 target prompts FIRED (`archify this` ×2, `draw the architecture` ×1), 0/6 neighbouring prompts loaded `/diagram`; report `tasks/eval-results/diagram-triggerability.md`, linked from the spec's § Decisions row 10; `diagram/SKILL.md` description rewritten to lead with intent, quote the missed phrasings and forbid ASCII/Mermaid/hand-drawn SVG; README row regenerated ([SURFACE] +README.md, +specs/diagram-skill.md, +tasks/eval-results/diagram-triggerability.md).
> Do not re-derive: the grader needs transcripts named `agent-<label>.jsonl` and matches the loaded skill name exactly as the Skill tool records it (`jplugin:diagram`, not `diagram`); `claude -p … --output-format stream-json --verbose` emits the tool-use blocks it parses; `--permission-mode bypassPermissions` is accepted non-interactively here; the rewrite was not re-measured (D10: information, not a gate); `/html-presentation` lost both of its organic prompts (hand-written HTML; Anthropic's `artifact-design`) — a separate finding, not this feature's.
> Surface: `undeclared: README.md, specs/diagram-skill.md, tasks/eval-results/diagram-triggerability.md`; none untouched.

## Session Summary — [2026-10-19] [ed5d65f..0db1820]
- Completed: `/build` of `specs/diagram-skill.md` — all seven slices (`/diagram` skill page and resolver, evidence check, installer step 6c, `kind: installed` provenance, consumer offers, `/tidy` tools check, triggerability eval); quality gate GO (receipt 583e5c9b) after three passes; branch merged with `origin/master` (#291) and pushed to PR #290.
- Pending: three reported SHOULD-FIX findings left to a later pass — the printed install command does not verify the commit the way install.sh does; the citation shape (path + line) is hardcoded in check-candidate.mjs; the Node floor and default root have no equality test across install.sh and archify.sh.
- Carry-forward: `/html-presentation` lost both of its organic prompts in the eval (hand-written HTML, Anthropic's artifact-design) — a description defect to file separately; `/tidy`'s frontmatter still says "Nine checks" for eleven rows.

## Plan: github-rest-in-sandboxes
> Spec: specs/github-rest-in-sandboxes.md

### Slice 1/7 — REST reads and reachability
- [x] REST reads and reachability <!-- task-id: plan.specs-github-rest-in-sandboxes-md.rest-reads-and-reachability --> — Slice 1/7: `discover()` and `config.gh_authenticated` probe `gh api user`; `_repo()` falls back to the parsed remote; `… ([#292](https://github.com/Joaovsales/jplugin-agentic-development/issues/292))
  [x] TDD: tests/test-task-registry.sh § doctor — the mock answers `api user` with exit 0 and has no `auth status` branch: `doctor` prints `reachable: yes — gh authenticated for <owner>/<repo>` and selection with no `provider =` line picks `github`; `GH_MOCK_UNAUTH` keeps the unreachable line and the `local-pending` write -> `discover()` and `config.gh_authenticated` run `gh api user`; `_repo()` reads `config.github_remote` (AC 1)
  [x] TDD: tests/test-task-registry.sh § normalization — an `issues.json` entry carrying a `pull_request` key yields no task -> `list_tasks` pages `GET repos/{r}/issues?state=all&per_page=100&page=N`, drops pull requests, `_to_task` maps `html_url`, `created_at`, `updated_at`, `labels[].name`, `assignees`, `state_reason` (AC 4)
  [x] TDD: tests/test-task-registry.sh § truncation — exactly `LIST_LIMIT` issues set `result_truncated` and `select` refuses with the existing message -> the paging loop stops at the cap and sets the flag (AC 5)
> Handover: landed 8001566 — `discover()` and `config.gh_authenticated` probe `gh api user` (failure line unchanged: "gh is unavailable or unauthenticated — run `gh auth login` (<last line>)"); `_repo()` reads `config.github_remote(root)` and refuses "github: no repository configured — set `repository = owner/name` …, or run inside a repo with a GitHub remote" with no `gh repo view` quotation; `_list_issues` pages `self._path("issues?state=all&per_page=100&page=N")` for N in 1..5, drops `pull_request` entries, returns on a short page, else sets `result_truncated` with the existing note; `get_task` reads `self._path("issues", n)`; `_to_task` maps `html_url`, `created_at`, `updated_at`, lower-case `state`, and copies `state_reason` into `task.extra`. Removed: `REQUIRED_ISSUE_FIELDS`, `UNKNOWN_FIELD_RE`, `_issue_fields`, `_issue_json`. Kept transitionally for slice 3: `OPTIONAL_ISSUE_FIELDS`, `_unsupported_fields`, `_linked_pr_state`, `_read_pr_states` (GraphQL), `list_tasks_with_linked_prs`, `linked_pr_exclusion_available()` (now always True); `update_task`'s `gh issue view` pre-read is slice 2's.
> Do not re-derive: the mock's `api` branch (`tests/fixtures/task-registry/gh`) is a Python dispatcher — one path, `--method|-X`, `--input -` only (`-f/-F/--field/--raw-field` exit 1), logs the argv line, stdin body in `GH_MOCK_BODY` (unused until slice 2); routes `user` (`GH_MOCK_UNAUTH` → `HTTP 401: Bad credentials`), `repos/fixture-owner/fixture-repo/...` (any other repository 404), GET `issues` (state filter, `per_page` ≤ 100, 1-based `page`), GET `issues/<n>` (`issue-<n>.json`, then `issues.json`), GET `labels` (paged); anything else "gh mock: unhandled api route". The `repo`/`label`/`issue` argv branches stay for the slice 2–3 writes. `tests/test-task-registry.sh` fixtures are REST-shaped (#45 carries `pull_request`); `F_PAGE` writes 500 issues for AC5. `tests/test-task-closes.sh`'s in-process seam answers `api repos/<r>/issues/<n>` and `api repos/<r>/issues?...` with REST keys plus the transitional `closedByPullRequestsReferences`/`stateReason`; its `not_contains "call: gh api"` pins became `"call: gh api graphql"`. Mock-backed assertions are proven under WSL (`/var/tmp/rest`, LF clone of the base; Windows cannot reach the mock from Python, #129): registry 425, closes 63, selectors 192, lane-catalogue 247.
> Surface: `undeclared: tests/test-routine-selectors.sh, tests/test-task-closes.sh` — [SURFACE] fallout: the closes seam moved to the REST issue routes, and the selectors' `F_OLDGH` `unknown-fields` refusal case was deleted (Decision 11; its REST equivalent is slice 3's over-cap refusal). Nothing untouched. The check also lists slice 5's and the filing commit's files because it diffs the whole base..HEAD range.

### Slice 2/7 — REST writes
- [x] REST writes <!-- task-id: plan.specs-github-rest-in-sandboxes-md.rest-writes --> — Slice 2/7: create, update, additive labels, close, comment, label creation and label listing on `gh api --method <M> <p… ([#293](https://github.com/Joaovsales/jplugin-agentic-development/issues/293)) (blocked-by: plan.specs-github-rest-in-sandboxes-md.rest-reads-and-reachability)
  [x] TDD: tests/test-task-registry.sh § create, close, comment, gated writes, degradation — every section-7 provider test passes with its argv assertions reading `api --method POST repos/<r>/issues`, `PATCH repos/<r>/issues/<n>` and the rest -> writes rebuilt on `gh api`; `_create_label` and `known_labels` on `/labels` with the paged cap (AC 3)
  [x] TDD: tests/test-task-registry.sh § stdin body — the `GH_MOCK_LOG` line carries the parsed body; a write naming a label absent from `labels.json` exits 1 and the test asserts the refusal -> the mock parses `--input -` and rejects unknown labels; the provider filters through `_writable_labels` before every write (AC 7)
  [x] TDD: tests/test-task-registry.sh § update order — a changed body plus a new label issues `PATCH /issues/{n}` then `POST /issues/{n}/labels`; `GH_MOCK_FAIL` on the second call alone yields an error naming the body as already written -> `update_task` sequences the two calls and wraps the second failure (AC 8)
> Handover: landed 96283b2 — every write is `self._write(method, path, payload)` = `gh api --method <M> <path> --input -` with `json.dumps(payload)` on stdin (`_run`/`_json` take `input=`): create `POST issues` {title, body, labels} reading `html_url` from the response; update `GET issues/{n}` then `PATCH issues/{n}` {body[, title]} then `_add_issue_labels` = `POST issues/{n}/labels` {labels} only for labels not already on the issue, a failure there raising "github: issue #N: body written, but adding label(s) X failed — <inner>"; `add_labels` → `_add_issue_labels`; close `PATCH issues/{n}` {state: closed, state_reason: completed|not_planned}; comment `POST issues/{n}/comments` {body}; `_create_label` `POST labels` {name}; `known_labels` and `_list_issues` share `_paged(route, cap, *params) -> (entries, complete)` (`per_page=100&page=N`, incomplete at the cap). `_run` error lines read "github: `gh api <METHOD> <path>` exited N — …" via module helper `_describe`; `_unprefixed(exc)` strips a nested `github: `. Remaining non-REST calls, both slice 3/4 work: `closing_references` (`gh pr view`) and `_read_pr_states` (`gh api graphql -f`, which the mock now refuses — no fixture reaches it).
> Do not re-derive: the mock logs an `api` call as the argv line plus the parsed stdin body re-serialized with sorted keys, e.g. `api --method POST repos/fixture-owner/fixture-repo/issues/42/labels --input - {"labels": ["in-progress"]}`; it writes the log line before dispatch, so refused routes are recorded too. Write routes: `POST issues` (needs title+body, validates labels, numbers from `next-number`, answers `{number, html_url, state}`), `PATCH issues/<n>`, `POST issues/<n>/labels` (validates), `POST issues/<n>/comments`, `POST labels` (appends to labels.json, 422 on a duplicate). A label absent from `labels.json` exits 1 with "label 'X' is not in labels.json -- the adapter must filter unknown labels before a write". `GH_MOCK_FAIL` fails every write with HTTP 403; `GH_MOCK_FAIL_ROUTE=issues/42/labels` fails only that route (the AC8 "second call only" knob — the spec's `GH_MOCK_FAIL` wording described the effect, not the knob). New registry blocks: `gh-slipped.log` (AC7, the mock called directly from bash), `gh-update.log` (AC8 order + wrapped error), `gh-life.log` (comment, cancelled close, AC2 grep for no `issue`/`label` subcommand on the write path); `RecordingGitHub` in `label_only` fakes `_run(command, check, input)` and inspects `(argv, body)`. Claim pins in `tests/test-routine-selectors.sh` read `issues/42/labels --input - {"labels": ["in-progress"]}` and "no write" as no `--method` line; the closes seam parses `--method` and the path from the argv, answers `PATCH issues/<n>` (403 for `fail` numbers) and `labels?` listings, and its `call:` lines carry the body. Proven under WSL: registry 439, selectors 192, closes 63, lane-catalogue 247.
> Surface: `undeclared: tests/test-routine-selectors.sh, tests/test-task-closes.sh` — [SURFACE] fallout, the write-argv pins and the in-process seam; nothing untouched.

### Slice 3/7 — Timeline linked-PR exclusion
- [x] Timeline linked-PR exclusion <!-- task-id: plan.specs-github-rest-in-sandboxes-md.timeline-linked-pr-exclusion --> — Slice 3/7: `linked_pr_state` hook (base `None`), the GitHub timeline read answering `unresolved_linked_pr` and `merged_… ([#294](https://github.com/Joaovsales/jplugin-agentic-development/issues/294)) (blocked-by: plan.specs-github-rest-in-sandboxes-md.rest-reads-and-reachability, plan.specs-github-rest-in-sandboxes-md.rest-writes)
  [x] TDD: tests/test-routine-selectors.sh § linked PR — a `timeline-<n>.json` with a cross-reference from an open PR excludes the candidate; merged or closed references keep it; a merged PR of this repository whose body closes the candidate, with nothing open and `state_reason` not `reopened`, prints the `stranded:` line; an over-cap timeline makes `select` refuse naming the issue; the output reports how many candidates were checked -> `linked_pr_state` on `base.py` (default `None`) and `github.py` (paged timeline, capped, PR-only sources, `source.issue` state, `merged_at`, `repository_url` and body), `select_candidates` and `stranded` call it after kind and claim filters, `linked_pr_exclusion_available()` answers `True`, the refusal text drops the `gh` version (AC 6)
  [x] TDD: tests/test-task-closes.sh § select — the backlog, `pr_states` and `graphql_fail` scenarios answer `api repos/<r>/issues/<n>/timeline` instead of `gh api graphql`, and a failing timeline read is named in the refusal -> the in-process `_run` seam answers the timeline route; `list_tasks_with_linked_prs` and `PR_STATE_QUERY` deleted (AC 6)
  [x] TDD: tests/test-task-registry.sh § lifecycle — `gh.log` holds only `api` lines, each on `user` or `repos/<owner>/<repo>/...`; the mock's `auth`, `issue`, `label` and `repo` branches and `unknown-fields` knob are gone -> `OPTIONAL_ISSUE_FIELDS`, `_issue_json` degradation and `closedByPullRequestsReferences` deleted from the provider (AC 2)
> Handover: landed a9400f4 — `base.py`: `linked_pr_state(task) -> Optional[Dict[str, str]]` (default `None`), `list_tasks_with_linked_prs` gone. `github.py`: `linked_pr_state` pages `issues/{n}/timeline` through `_paged(..., TIMELINE_LIMIT=300)`, returns `None` when incomplete, keeps `cross-referenced` events whose `source.issue` has a `pull_request` key, answers `{"unresolved_linked_pr": "true"}` when any such PR's `state` is not `closed` (missing state counts as open), else `"false"` plus `merged_linked_pr: "#N"` for the first PR with `pull_request.merged_at` whose `repository_url` ends in this repo and whose body closes `#n` per `closing_references_in(body)` — skipped when `task.extra["state_reason"] == "reopened"`; `linked_pr_exclusion_available()` is `True`. Module-level `CLOSING_KEYWORDS`, `CLOSING_REFERENCE_RE` (keyword, optional colon, ONE reference: `#N` | `owner/repo#N` | issue URL; code spans stripped by `CODE_SPAN_RE`) and `closing_references_in(body) -> [(repo_lower or "", number)]` are the shared parser slice 4's `closes` must reuse (Decision 13). `routines.py`: `routine_pool(tasks, config, routine)` (open + kind + claim filters), `with_linked_pr_state(pool, hook)` folding the hook's dict into `task.extra` and raising `LinkedPrStateUnknown(task)` on `None`; `select_candidates` reads `extra` off the pool. `task-registry.py` `_select`: `list_tasks()` → truncation refusal → `linked_pr_exclusion_available()` `False` refusal (text now without `closedByPullRequestsReferences`/gh version) → pool → hook when available → refusal "could not read the linked pull request state of #N this run" → `checked:       N candidate(s) for linked pull requests` line → `stranded(pool)` → `select_candidates(pool, …)`. Removed: `OPTIONAL_ISSUE_FIELDS`, `PR_STATE_QUERY/BATCH`, `_unsupported_fields`, `_linked_pr_state`, `_read_pr_states`, `_is_open`, the `linked_prs` parameter of `_to_task`.
> Do not re-derive: the mock is `gh api`-only — any other subcommand logs the argv and exits 1 — and answers GET `issues/<n>/timeline` from `timeline-<n>.json` (paged; missing file = `[]`). A timeline event fixture is `{"event":"cross-referenced","source":{"type":"issue","issue":{"number":N,"state":"open|closed","body":"Fixes #n","repository_url":"https://api.github.com/repos/<owner>/<repo>","pull_request":{"merged_at":null|"<ts>"}}}}`; an issue source has no `pull_request` key. Selector fixtures are REST-shaped (`html_url`, `created_at`, lower-case `state`, no `closedByPullRequestsReferences`); `F_SEL` #13 is excluded through `timeline-13.json`; `F_LINK` (#21 open-PR mention, #22 settled PRs, #23 stranded by #230, #24 reopened, #25 issue mention + merged elsewhere, #28 other routine, #29 claimed) and `F_CAP` (#26, 300 `labeled` events → refusal) pin AC6. `tests/test-task-closes.sh`: the seam's `timeline(issue, links, pr_states)` builds events from the `backlog` 3rd field (`pr_states` MERGED → closed + merged_at, CLOSED → closed, OPEN → open, absent → no `state`), `state_reason` is lower-cased, `timeline_fail` replaces `graphql_fail`, `BACKLOG` gained #180 (enhancement) to pin "read after the kind filter", and `checked: 6`. `tests/test-task-registry.sh` AC2 pin: every line of `$F_GH/gh-*.log` matches `^api (--method [A-Z]+ )?(user|repos/fixture-owner/fixture-repo[/?])`. Proven under WSL: selectors 210, closes 64, registry 439, lane-catalogue 247.
> Surface: none undeclared, none untouched (`slice.py check --slice 3 --base 65bf641` exit 0).

### Slice 4/7 — Post-merge closes over REST
- [x] Post-merge closes over REST <!-- task-id: plan.specs-github-rest-in-sandboxes-md.post-merge-closes-over-rest --> — Slice 4/7: `closing_references` on `GET /pulls/{n}` plus the shared closing-keyword parser; unmerged and out-of-reposit… ([#295](https://github.com/Joaovsales/jplugin-agentic-development/issues/295)) (blocked-by: plan.specs-github-rest-in-sandboxes-md.timeline-linked-pr-exclusion)
  [x] TDD: tests/test-task-closes.sh § closes — `task-registry closes '#141'` reads `api repos/<r>/pulls/141`, refuses an unmerged PR naming its state, reads and closes each open issue through `api repos/<r>/issues/<n>` and `api --method PATCH repos/<r>/issues/<n>`, refuses `owner/other#N` naming it with nothing closed, and one case per closing keyword form (`close`, `closes`, `closed`, `fix`, `fixes`, `fixed`, `resolve`, `resolves`, `resolved`, with and without a colon, `#N`, `owner/repo#N`, an issue URL) finds the issue -> `closing_references` over `GET /pulls/{n}` and the keyword parser shared with `linked_pr_state` (AC 13)
> Handover: landed 521ab73 — `github.py` `closing_references(raw)` reads `GET repos/{r}/pulls/{n}` through `_json(["gh", "api", self._path("pulls", number)])`, refuses when `merged` is false with `github: #N is not merged (state <REST state>) — run this after the merge` (REST's `state` is `closed` for a merged and an abandoned PR alike, so `merged` decides), takes its issues from `closing_references_in(body)` — the slice 3 parser, unchanged — keeping `(repo, issue)` pairs whose repo is empty or this repository (lower-cased) as `ExternalRef("github", issue, https://github.com/<repo>/issues/<issue>)`, de-duplicated in order, and refusing any other repo with `github: #N closes owner/other#M, outside <repo> — close those there; nothing was closed`. `_node_repo` (a GraphQL node reader) is deleted; `_is_this_repo` stays for `_url_reference`. `registry/closure.py` and `base.py` needed no change. `tests/test-task-closes.sh` (96 assertions under WSL): the seam answers `repos/HERE/pulls/<n>` from `prs[n]` as `{number, state: open|closed, merged, body, html_url}` where `body` is the scenario's verbatim `body` or the `closes` pairs rendered as `closes <ref>` clauses (`closes #91` here, `closes owner/other#5` elsewhere); pins `call: gh api repos/$HERE/pulls/141`, `not merged (state open|closed)`, `HTTP 404` for an unknown PR, all nine keywords plus `Closes`/`FIXED`, `Fixes: #91`, `Resolves owner/repo#91`, an issue URL, `Closes #91, closes #93` (both), `Closes #91, #93` (only #91), a repeated reference closed once, and a bare mention plus a code-span keyword closing nothing.
> Do not re-derive: a `gh pr view` call anywhere in the registry now fails the mock (api-only) and the closes seam (`AssertionError: unexpected gh call`); the PR read is GET `pulls/{n}`, never `issues/{n}` (an issue number answers there too, with no `merged` key — the refusal would read "not merged (state open)"). The spec's "one test per keyword form" is the `for keyword` and `for body` loops in the `# --- provider (AC13)` block.
> Surface: `slice.py check --slice 4 --base 57441ab` → `untouched: .agents/skills/task-registry/scripts/registry/providers/base.py` — its `closing_references` docstring ("a merged pull request links with a closing keyword … raises when `raw` is not a merged pull request") already describes the REST behavior, so no edit was warranted; undeclared none.

### Slice 5/7 — REST reachability in the docs
- [x] REST reachability in the docs <!-- task-id: plan.specs-github-rest-in-sandboxes-md.rest-reachability-in-the-docs --> — Slice 5/7: the environment requirement reads "`gh api user` succeeds" in the registry reference, its template, the proj… ([#296](https://github.com/Joaovsales/jplugin-agentic-development/issues/296))
  [x] TDD: tests/test-doc-conventions.sh § reachability wording — `configuration.md`, `templates/task-tracking.md`, `docs/task-tracking.md` and the routine-prompts README contain `gh api user` and no `gh auth status` -> one sentence rewritten in each document (AC 9)
> Handover: landed 830704d — `configuration.md` row 2 reads "GitHub remote **and** `gh api user` exits 0" and its two prose mentions name `gh api user` (the fix stays `gh auth login`); `templates/task-tracking.md` and `docs/task-tracking.md` § Credentials read "GitHub uses whatever credential `gh api user` succeeds with"; the routine-prompts README reads "`gh api user` must succeed in the routine's environment".
> Do not re-derive: `tests/test-doc-conventions.sh` block `# --- reachability wording` loops over the four documents with `assert_file_contains 'gh api user'` and `assert_file_not_matches 'gh auth status'`, names prefixed `reachability (AC9):`; 874 assertions pass under WSL and natively. Slice 7 edits the same README for its `gh pr` prose — keep the `gh api user` sentence.
> Surface: none undeclared of its own (the check lists slice 1's and the filing commit's files from the shared base..HEAD range); nothing untouched.

### Slice 6/7 — gh_pr.py REST PR helper
- [x] gh_pr.py REST PR helper <!-- task-id: plan.specs-github-rest-in-sandboxes-md.gh-pr-py-rest-pr-helper --> — Slice 6/7: `create`, `view`, `edit`, `ready`, `checks`, `mergeable` over `gh api`; `view` separates "no PR" (exit 1) fr… ([#297](https://github.com/Joaovsales/jplugin-agentic-development/issues/297)) (blocked-by: plan.specs-github-rest-in-sandboxes-md.timeline-linked-pr-exclusion)
  [x] TDD: tests/test-gh-pr.sh § subcommands — each of `create`, `view`, `edit`, `ready`, `checks`, `mergeable` hits the asserted method, path and body on the mock; `ready` falls back to `gh pr ready [--undo]` when the `ccr` route answers 404 and reports which path it took; `checks --required` watches all checks on `Branch not protected` -> `gh_pr.py` on the standard library plus `gh api`; the mock gains the PR routes (AC 10)
  [x] TDD: tests/test-gh-pr.sh § view exit codes — a branch with no PR exits 1 with `no pull request for <branch>`; a failing `gh` exits 2 with its stderr -> `view` tells an empty list or 404 apart from every other failure (AC 10)
> Handover: landed 541bdca — new `.agents/skills/wrap-up-session/scripts/gh_pr.py` (standard library + `gh api`; imports `GITHUB_URL_RE` from `publish_evidence.py` to read `owner/repo` off `remote.origin.url`): `create --base <b> --title <t> --body-file <f> [--draft]` → `POST pulls` `{title, head: <git branch --show-current>, base, body, draft}`, prints `html_url`; `view <n|branch> --json <fields> [-q .<field>]` → `GET pulls/{n}` (404 → exit 1 `no pull request #n`) or `GET pulls?head=<owner>:<branch>&state=all&per_page=1` (empty → exit 1 `no pull request for <branch>`), fields `number,url,body,mergeable,headSha` with `mergeable` rendered `MERGEABLE|CONFLICTING|UNKNOWN` from true/false/null, `-q` prints one bare value; `edit <n> --body-file <f>` → `PATCH pulls/{n}` `{body}`; `ready <n> [--undo]` → `POST pulls/{n}/ccr/ready_for_review|convert_to_draft`, on its 404 runs `gh pr ready <n> [--undo]` and prints `ready: #n marked ready|drafted through the ccr route` or `… through gh pr ready (no ccr route)`; `checks <n> [--watch] [--required]` → `GET pulls/{n}` for `head.sha`, `GET commits/{sha}/check-runs?per_page=100` + `GET commits/{sha}/status`, prints `<state>\t<name>` lines then `checks: pass — N check(s)` (0) | `checks: fail — <names>` (1) | `checks: pending|timeout — <names> still running` (1) | `checks: none` (0); `--required` reads `GET branches/{base}/protection/required_status_checks` (`contexts` ∪ `checks[].context`) and on 403/404 prints `checks: <base> declares no required checks (branch not protected) — watching all checks`; `mergeable <n>` prints `mergeable: clean` (0) | `mergeable: conflicting with <base>` (1) | `mergeable: unknown` (0) after up to 3 re-reads of a null. Every other failure exits 2 with `gh_pr.py: gh api <M> <path> failed — <gh stderr>`. Env knobs `GH_PR_POLL_SECONDS` (10) and `GH_PR_WATCH_SECONDS` (1800) exist so tests never sleep. The mock (`tests/fixtures/task-registry/gh`) gained `pulls.json` (entries `{number, html_url, state, merged, draft, title, body, head{ref,sha}, base{ref}, mergeable}`) behind GET `pulls[?head=o:b&state=…]`, GET/PATCH `pulls/<n>`, POST `pulls` (shared `next-number` counter, sha = zero-padded number), POST `pulls/<n>/ccr/*` (persists `draft`), GET `commits/<sha>/check-runs` (`check-runs-<sha>.json`), GET `commits/<sha>/status` (`status-<sha>.json`), GET `branches/<b>/protection/required_status_checks` (`protection-<b>.json`, absent → 404 `Branch not protected`), and knobs `GH_MOCK_FAIL_READS` (every repo read 502) and `GH_MOCK_NO_CCR` (ccr routes 404). `tests/test-gh-pr.sh`: 67 assertions under WSL; registry 439, selectors 210 and doc-conventions 874 still green with the new mock.
> Do not re-derive: slice 7's prose should cite exactly these forms — `gh_pr.py create --base <base> --title <title> --body-file <draft> [--draft]`, `gh_pr.py view "$(git branch --show-current)" --json number,url -q .url`, `gh_pr.py view <n> --json body -q .body`, `gh_pr.py edit <n> --body-file <redrafted body>`, `gh_pr.py ready <n> --undo`, `gh_pr.py checks <n> --watch --required` (and `gh_pr.py checks <n> --watch` for "no required checks"), `gh_pr.py mergeable <n>` — the terminal assertion's "no PR" row is exit 1 and its UNKNOWN row is exit 2 (stderr quoted). The script's docstring names `gh_pr.py create` once; the AC11 one-place pin counts occurrences in `SKILL.md` (and zero in `closure-actions.md`), not in scripts. The mock is Python-dispatched, so on Windows every mock-backed assertion in `tests/test-gh-pr.sh` fails (#129) — Linux CI is the proof, as for the registry tests.
> Surface: none undeclared, none untouched (`slice.py check --slice 6 --base 521ab73` exit 0).

### Slice 7/7 — Wrap-up prose cites gh_pr.py
- [ ] Wrap-up prose cites gh_pr.py <!-- task-id: plan.specs-github-rest-in-sandboxes-md.wrap-up-prose-cites-gh-pr-py --> — Slice 7/7: `SKILL.md`, `closure-actions.md`, `routines.md`, the routine-prompts README and the `pr_linkage.py` docstrin… ([#298](https://github.com/Joaovsales/jplugin-agentic-development/issues/298)) (blocked-by: plan.specs-github-rest-in-sandboxes-md.rest-reachability-in-the-docs, plan.specs-github-rest-in-sandboxes-md.gh-pr-py-rest-pr-helper)
  [x] TDD: tests/test-routine-wrapup.sh § one place — `gh_pr.py create` appears exactly once across the wrap-up skill and `gh pr` nowhere in the four documents; the terminal PR assertion cites `gh_pr.py view` and still distinguishes "could not ask"; tests/test-doc-conventions.sh pins `gh_pr.py mergeable` and `gh_pr.py checks --watch --required` where it pinned the `gh pr` forms; `routines.md` names no `gh` 2.73 floor and no GraphQL read -> the prose and the `pr_linkage.py` docstring cite the subcommands (AC 11)
  [ ] TDD: CI — `bash tests/run.sh` is green on the pull request's Linux run; the Windows receipt is compared against the base with `comm`, never by count -> no code beyond the slices above (AC 12)
> Handover: landed d82571f — `SKILL.md` (still exactly 300 lines): § *The Pull Request* creates with `python3 .agents/skills/wrap-up-session/scripts/gh_pr.py create --base <base> --title <title> --body-file <draft>` (plus `--draft`) — the one `gh_pr.py create` in the file; § *Terminal PR assertion* runs `gh_pr.py view "$(git branch --show-current)" --json number,url -q .url`, its table rows read `No pull request (exit 1)` and `` `gh` itself failed (exit 2) ``, and the paragraph below says `` `gh_pr.py view` exits 1 for "no such pull request" and 2 for "could not ask" ``. `closure-actions.md`: PR re-sync reads the body with `gh_pr.py view <n> --json body -q .body` (piped into `pr_linkage.py check`), § *Mergeability* is `gh_pr.py mergeable <n>` (`mergeable: clean` | `mergeable: conflicting with <base>` exit 1 | `mergeable: unknown` after 3 re-reads of a null; "behind its base" is REST `mergeable` true), § *CI watch and repair* is `gh_pr.py checks <n> --watch --required` with the no-required-checks fallback phrased as "the script says so and watches all of them, the same as `gh_pr.py checks <n> --watch`" and the 30-minute budget as the script's own, § *Recording the closure* runs `gh_pr.py edit <n> --body-file <redrafted body>`, § *Marking a partial PR draft* runs `gh_pr.py ready <n> --undo`. `routines.md`: the refusal sentence names "a candidate's timeline it could not read or page to the end" (no `gh` 2.73.0, no `closedByPullRequestsReferences`), the stranded paragraph says the registry reads each candidate's cross-referencing pull requests off its REST timeline after the kind and claim filters, the two `gh pr merge` mentions became "merging as the `github-actions` app" and "auto-merge armed, nothing merged yet", and the edge-case row is `GitHub unreachable over REST (\`gh api user\` fails)`. Routine-prompts README: tidy's check "proves a merge by listing the merged pull requests". `pr_linkage.py` docstring: "before `gh_pr.py create`". Pins: `tests/test-routine-wrapup.sh` (78) counts `gh_pr.py create` once in SKILL.md and zero in closure-actions.md, pins `gh_pr.py view` and the exit-code sentence in the terminal section, forbids `gh pr([^a-z_]|$)` in the four documents and requires `gh_pr.py create` in pr_linkage.py; `tests/test-doc-conventions.sh` (876) pins `gh_pr.py mergeable <n>`, `gh_pr.py checks <n> --watch --required`, `gh_pr.py checks <n> --watch`, `gh_pr.py edit <n> --body-file`, `gh_pr.py ready <n> --undo`, and routines.md free of `closedByPullRequestsReferences|2\.73|GraphQL` with "REST timeline" present. Guards green under WSL: routines-contract 124, sweep-routines 141, task-closes 96, closure 135, instruction-budget 31, citations 6.
> Do not re-derive: AC11's "exactly once across the skill" is the SKILL.md count (closure-actions zero) — `pr_linkage.py` and `gh_pr.py` docstrings also say `gh_pr.py create` by the spec's own implementation path, so a repo-wide count is wrong. The `gh pr` ban is on the four documents only; `tests/test-doc-conventions.sh`'s own comments still say `gh pr view`, and `tidy`'s SKILL.md keeps `gh pr list --state merged` (outside this spec).
> unfinished: the CI row (AC12 — `bash tests/run.sh` green on the pull request's Linux run) stays `[ ]` until `/wrap-up-session` opens the PR; the Windows receipt is compared against `tasks/baseline-c1de22e.log` per test file with `comm`, and every new failure so far is a mock-backed assertion the Python-called mock cannot reach on Windows (#129).
> Surface: none undeclared, none untouched (`slice.py check --slice 7 --base acfd07f` exit 0); then `[SURFACE] +tests/test-publish-evidence.sh | reason: it pinned the publisher's position relative to the PR-creation command by the `gh pr create` token (a40e562, found by the quality gate's Phase 5 run). Quality gate after the slices: ff6c733 (gh_pr.py validates the number and quotes the branch), 9146d4f and 6023aef (review follow-ups: `pr_number` as the argparse type, `as_pr_number`, `GH_AUTH_PROBE` shared by selection and `discover()`, `select_candidates(pool, …)`, `note()` to stderr); receipt GO 7b3f8c4e, five findings carried to `tasks/backlog.md` § *From github-rest-in-sandboxes*.

## Session Summary — 2026-10-19 [c1de22e..4e83d54]
- Completed: github-rest-in-sandboxes slices 1–7 (specs/github-rest-in-sandboxes.md, #292–#298): REST reads, writes and reachability in the GitHub provider; timeline-based linked-PR exclusion; `closes` over `GET /pulls/{n}`; `gh_pr.py` and the wrap-up prose; quality gate GO (ff6c733, 9146d4f, 6023aef, a40e562); five specs reconciled
- Pending: slice 7's CI row (AC12 — `bash tests/run.sh` green on the pull request's Linux run); it closes when the PR's CI reports
- Carry-forward: five quality-gate findings in `tasks/backlog.md` § *From github-rest-in-sandboxes* (two SHOULD-FIX on `base.py`'s linked-PR contract, three nits); the Windows host still cannot prove the mock-backed GitHub assertions (#129); origin/master gained #291 (TDD rows outside a slice's Surface are refused) after this branch's base

## Plan: helix-checkpoint-loop
> Spec: specs/helix-checkpoint-loop.md
> Review units: U1 1–3 → U2 4–7 → U3 8–13 → U4 14–17 → U5 18–19

### Slice 1/19 — Evidence kernel
- [ ] Evidence kernel <!-- task-id: plan.specs-helix-checkpoint-loop-md.evidence-kernel --> — Versioned evidence validates Surface manifests, historical commit identity, barrier records, gate order, staleness and idempotence without enabling a route.
  [ ] TDD: tests/test-helix-gates.sh § schema — malformed, missing, stale, wrong-slice and unknown-version records refuse; identical input is idempotent; bookkeeping edits do not stale Surface evidence and old receipts verify against their historical commit -> versioned evidence validator and activation ledger (AC 4)

### Slice 2/19 — Prototype reference
- [ ] Prototype reference <!-- task-id: plan.specs-helix-checkpoint-loop-md.prototype-reference --> — A design-grounded clickable HTML reference exposes named, reachable UI states. (blocked-by: plan.specs-helix-checkpoint-loop-md.evidence-kernel)
  [ ] TDD: tests/test-helix-prototype.sh § interaction — offline HTML reaches each declared state by an actual control and follows approved design inputs -> prototype skill and state manifest (AC 7)

### Slice 3/19 — Readiness and unit gate
- [ ] Readiness and unit gate <!-- task-id: plan.specs-helix-checkpoint-loop-md.readiness-verifier --> — Readiness requires committed proof; the existing quality gate can review a completed unit against its parent base and retain a receipt while later units remain pending. (blocked-by: plan.specs-helix-checkpoint-loop-md.evidence-kernel)
  [ ] TDD: tests/test-slice.sh § helix-ready — a done blocker without committed receipt or exact-set combined-tree barrier refuses; valid proof releases dependents; legacy fixtures stay green -> readiness verifier (AC 5)
  [ ] TDD: tests/test-helix-unit-gate.sh § unit-base — a completed unit with later slices pending runs all six existing quality phases against one parent base and retains a keyed receipt; changed head/base invalidates it -> unit-scoped gate and receipt write --base (AC 23)

### Slice 4/19 — Behavior and UI gates
- [ ] Behavior and UI gates <!-- task-id: plan.specs-helix-checkpoint-loop-md.behavior-and-ui-gates --> — Fresh test planning proves behavior first; matched-state visual review records PASS, FAIL or INVALID. (blocked-by: plan.specs-helix-checkpoint-loop-md.prototype-reference, plan.specs-helix-checkpoint-loop-md.readiness-verifier)
  [ ] TDD: tests/test-helix-behavior.sh § red-green — separate test-planning and implementation contexts produce a meaningful failure then a tree-bound green affected run -> behavior gate (AC 6)
  [ ] TDD: tests/test-helix-ui.sh § state-match — matching state/viewport captures report located differences, mismatch reports INVALID, non-UI skip carries a reason -> UI gate (AC 9)

### Slice 5/19 — Review and human gates
- [ ] Review and human gates <!-- task-id: plan.specs-helix-checkpoint-loop-md.review-and-human-gates --> — Independent reviewers use the existing receipt policy; host-role-checked exact-scope grants and bounded retries control advancement. (blocked-by: plan.specs-helix-checkpoint-loop-md.behavior-and-ui-gates)
  [ ] TDD: tests/test-helix-review.sh § dual-verdict — isolated reviewers use seven-item dispatch and existing GO/HOLD/STOP policy; a code fix stales affected evidence -> review gate (AC 10)
  [ ] TDD: tests/test-helix-human.sh § grant — only a host role-tagged owner turn issues an exact next-N grant; agent-authored or unverifiable resumed records refuse; named slices record delegated, never owner-approved -> human gate (AC 11)
  [ ] TDD: tests/test-helix-human.sh § retry — exhausted attempts block the slice and descendants while unrelated ready slices continue -> bounded repair (AC 12)

### Slice 6/19 — Build checkpoints
- [ ] Build checkpoints <!-- task-id: plan.specs-helix-checkpoint-loop-md.build-checkpoints --> — `/build` serializes shared writes and one commit per proved slice, merges disjoint source work, records the exact combined-tree barrier and passes feedback forward. (blocked-by: plan.specs-helix-checkpoint-loop-md.readiness-verifier, plan.specs-helix-checkpoint-loop-md.review-and-human-gates)
  [ ] TDD: tests/test-helix-build.sh § close-commit — source, receipt, handover and done header land in one slice commit; commit failure leaves dependents blocked -> build integration (AC 13)
  [ ] TDD: tests/test-helix-parallel.sh § merge-barrier — two disjoint workers never edit shared status; central integration serializes commits, tests and quality, then commits an exact-set barrier before descendants release -> integration barrier (AC 14)
  [ ] TDD: tests/test-helix-build.sh § feedback — human correction reaches typed learning and next handover/context without flat memory -> learning flow (AC 15)

### Slice 7/19 — Single-PR closure
- [ ] Single-PR closure <!-- task-id: plan.specs-helix-checkpoint-loop-md.single-pr-closure --> — Wrap-up requires final human acceptance, checks every slice receipt, publishes captures and keeps the final suite and one PR. (blocked-by: plan.specs-helix-checkpoint-loop-md.build-checkpoints)
  [ ] TDD: tests/test-helix-wrapup.sh § closure — final human acceptance and pre-existing slice commits precede receipt checks, full suite, capture publication and one PR; ordinary build remains green -> wrap-up integration (AC 18)

### Slice 8/19 — Helix plan marker
- [ ] Helix plan marker <!-- task-id: plan.specs-helix-checkpoint-loop-md.helix-plan-marker --> — Helix planning records the workflow marker, reference and checkpoint gate contract. (blocked-by: plan.specs-helix-checkpoint-loop-md.prototype-reference, plan.specs-helix-checkpoint-loop-md.single-pr-closure)
  [ ] TDD: tests/test-helix-plan.sh § marker — Helix planning writes workflow: helix/1 and checkpoint reference/gate/done criteria into the spec and prompt -> plan contract (AC 3)

### Slice 9/19 — Prototype digest prompt
- [ ] Prototype digest prompt <!-- task-id: plan.specs-helix-checkpoint-loop-md.prototype-digest-prompt --> — The fresh build prompt carries the approved prototype digest and invalidates stale visual authority. (blocked-by: plan.specs-helix-checkpoint-loop-md.prototype-reference, plan.specs-helix-checkpoint-loop-md.helix-plan-marker)
  [ ] TDD: tests/test-helix-plan.sh § prototype-digest — prompt carries approved prototype bytes; changed bytes invalidate UI evidence and grants -> digest propagation (AC 8)

### Slice 10/19 — Checkpoint viewer
- [ ] Checkpoint viewer <!-- task-id: plan.specs-helix-checkpoint-loop-md.checkpoint-viewer --> — An HTML view reads the canonical plan and evidence to show order, statuses and review links. (blocked-by: plan.specs-helix-checkpoint-loop-md.prototype-digest-prompt)
  [ ] TDD: tests/test-helix-view.sh § view — rendered checkpoint order, status and evidence links match canonical spec/todo/receipts -> read-only viewer (AC 16)

### Slice 11/19 — Stop reminder
- [ ] Stop reminder <!-- task-id: plan.specs-helix-checkpoint-loop-md.stop-reminder --> — The existing Claude Stop hook reports open gates but permits human waits and blocked exits. (blocked-by: plan.specs-helix-checkpoint-loop-md.build-checkpoints)
  [ ] TDD: tests/test-helix-stop.sh § stop — Claude reports active open gates but permits waiting_human/blocked; advancement CLI remains cross-harness -> Stop reminder (AC 17)

### Slice 12/19 — Helix lane
- [ ] Helix lane <!-- task-id: plan.specs-helix-checkpoint-loop-md.helix-lane --> — The lane catalogue registers an explicit Helix route without changing ordinary cues. (blocked-by: plan.specs-helix-checkpoint-loop-md.single-pr-closure, plan.specs-helix-checkpoint-loop-md.prototype-digest-prompt, plan.specs-helix-checkpoint-loop-md.checkpoint-viewer, plan.specs-helix-checkpoint-loop-md.stop-reminder)
  [ ] TDD: tests/test-lane-catalogue.sh § helix-lane — explicit Helix cues register as a separate lane without changing ordinary lane selection -> lane declaration (AC 1)

### Slice 13/19 — Route selection
- [ ] Route selection <!-- task-id: plan.specs-helix-checkpoint-loop-md.route-selection --> — `/go` chooses the Helix lane only on an explicit build request. (blocked-by: plan.specs-helix-checkpoint-loop-md.helix-lane)
  [ ] TDD: tests/test-go-lanes.sh § helix-route — explicit Helix build request selects the lane; ordinary build and investigate requests keep their current route -> /go selection (AC 2)

### Slice 14/19 — Review-unit plan contract
- [ ] Review-unit plan contract <!-- task-id: plan.specs-helix-checkpoint-loop-md.review-unit-plan-contract --> — The planner validates exact ordered slice coverage and records optional review units without changing single-PR plans. (blocked-by: plan.specs-helix-checkpoint-loop-md.single-pr-closure, plan.specs-helix-checkpoint-loop-md.prototype-digest-prompt, plan.specs-helix-checkpoint-loop-md.route-selection)
  [ ] TDD: tests/test-helix-stack-plan.sh § review-units — contiguous units cover every slice once; published ID/range/base freeze, reopened slices retain IDs, new scope appends a tail unit and only an unpublished suffix may shift; absent units keep one PR -> unit grammar and `/slice` validation (AC 19)

### Slice 15/19 — Stack branch lifecycle
- [ ] Stack branch lifecycle <!-- task-id: plan.specs-helix-checkpoint-loop-md.stack-branch-lifecycle --> — Stable unit branches and PRs track explicit parent bases, preserved commits, remote outcomes and stale parents. (blocked-by: plan.specs-helix-checkpoint-loop-md.review-unit-plan-contract)
  [ ] TDD: tests/test-helix-stack-branch.sh § remote-state — branch/PR head-base lookup is idempotent; timeout is unknown; parent updates merge without rebase; wrong base, duplicate PR and rewritten SHA refuse -> stack inspect and branch contract (AC 20)

### Slice 16/19 — Build unit boundaries
- [ ] Build unit boundaries <!-- task-id: plan.specs-helix-checkpoint-loop-md.build-unit-boundaries --> — `/build` publishes a proved unit, creates the next branch from its head and carries handovers and barriers across the boundary. (blocked-by: plan.specs-helix-checkpoint-loop-md.stack-branch-lifecycle)
  [ ] TDD: tests/test-helix-stack-build.sh § boundary — a unit opens only after all slice commits and its barrier; the next unit starts on its declared parent head; blocked/stale ancestors keep descendants draft -> `/build` review-unit transition (AC 21)

### Slice 17/19 — Stacked closure
- [ ] Stacked closure <!-- task-id: plan.specs-helix-checkpoint-loop-md.stacked-closure --> — Wrap-up checks each unit's receipt, suite, CI, merge ancestry and retargeted diff; final PR waits for integrated owner acceptance. (blocked-by: plan.specs-helix-checkpoint-loop-md.build-unit-boundaries)
  [ ] TDD: tests/test-helix-stack-wrapup.sh § closure — each PR has a retained unit receipt/suite/CI/evidence; intermediate uses Refs, final uses Closes; merge commit preserves slice SHAs; retarget and final acceptance recheck integrated tree; single-PR and ordinary modes stay green -> stacked wrap-up (AC 22)

### Slice 18/19 — Worker backend selector
- [ ] Worker backend selector <!-- task-id: plan.specs-helix-checkpoint-loop-md.worker-backend-selector --> — `/build` chooses verified Orca or capable native dispatch from `--worker-backend`, recording each attempt without changing Helix gates. (blocked-by: plan.specs-helix-checkpoint-loop-md.stacked-closure)
  [ ] TDD: tests/test-helix-worker-selector.sh § selection — auto prefers verified matching Orca then capable native; forced Orca refuses when unavailable; no capable backend blocks; selection records an attempt and ordinary build stays unchanged -> runtime-neutral backend selector (AC 24)

### Slice 19/19 — Orca supervised worker
- [ ] Orca supervised worker <!-- task-id: plan.specs-helix-checkpoint-loop-md.orca-supervised-worker --> — The optional Orca adapter runs slices in child worktrees and supervises Dispatch IDs, retries and cleanup. (blocked-by: plan.specs-helix-checkpoint-loop-md.worker-backend-selector)
  [ ] TDD: tests/test-helix-orca-worker.sh § lifecycle — child worktree HEAD is verified before worker dispatch; exact base and Surface are checked on return; unknown liveness blocks retry/native fallback; positive stop, private-change inspection and release permit a new attempt; cross-host resume without original record refuses -> Orca worker adapter (AC 25)
- [ ] Five more test files fail only on Windows hosts (routine selectors, diagram, invocation chain, gh-pr) <!-- task-id: debt.windows-test-failures-5 --> — On Windows Git Bash, tests/run.sh fails 5 files that Linux CI passes at the same sha (master 4c2f3c2 CI green) and that… ([#328](https://github.com/Joaovsales/jplugin-agentic-development/issues/328))
- [ ] Provider link_parent methods have no production caller after upsert --parent was removed <!-- task-id: debt.link-parent-dead-code --> — aposd-first-build slice 5 removed upsert --parent and _seeded_from_row (D16). The github and local providers still impl… ([#329](https://github.com/Joaovsales/jplugin-agentic-development/issues/329))
- [ ] Two aposd-first-build assertions are vacuous or missing (receipt phase-5 entry, AC6 backlog removal) <!-- task-id: debt.aposd-first-build-test-gaps --> — The /quality-gate test-adequacy review of aposd-first-build left two NITPICKs unresolved on receipt 1ddbc55b. ([#330](https://github.com/Joaovsales/jplugin-agentic-development/issues/330))
- [ ] Design-mode /build is untested on Codex and Pi <!-- task-id: debt.design-mode-codex-pi-untested --> — aposd-first-build was verified on Claude Code only (owner's call: Codex and Pi out of scope for that build). build/refe… ([#331](https://github.com/Joaovsales/jplugin-agentic-development/issues/331))
- [x] citation-drift in .agents/skills/brainstorm/SKILL.md <!-- task-id: simplify.agents-skills-brainstorm-skill-md.citation-drift-in-agents-skills-brainstorm-skill-md --> ([#326](https://github.com/Joaovsales/jplugin-agentic-development/issues/326))

## Plan: simplify-citation-drift-in-agents-skills-brainstorm-skill-md

> Routine: `simplify` #326 · branch `routine/simplify/326-citation-drift-in-agents-skills-brainstorm-skill-md` · spec `specs/simplify-citation-drift-in-agents-skills-brainstorm-skill-md.md`

### Slice 1/1 — brainstorm cites plan by its heading
[x] TDD: `signals.py rank --path .agents/skills/brainstorm` reports `citation-drift` before and none after; `bash tests/test-citations.sh` green both times -> cite `/plan` § *2. Write the Spec (MUST persist to disk)* (AC 1, 2, 3)

> Handover: one citation corrected at `.agents/skills/brainstorm/SKILL.md:142`; `/plan` untouched. Line count 187 -> 187.

Step ledger (routine `simplify`):
- [x] 1. `task-registry select --routine simplify` — #326 (filed this run by `/make-it-simpler --unattended` discovery)
- [x] 2. `task-registry claim 326 --routine simplify --apply --approve`
- [x] 3. branch `routine/simplify/326-citation-drift-in-agents-skills-brainstorm-skill-md`
- [x] 4.1 `/make-it-simpler #326` — before-proof recorded, scope re-checked (minor, 1 slice, reproduces), spec with safe-moves § Decisions
- [x] 4.2 `/plan <spec>` — under `/make-it-simpler` § *Overrides*: § Decisions carried, nothing asked, no build prompt
- [x] 4.3 `/build` — the one TDD row above, in place
- [x] 4.4 `/quality-gate` — Phases 1–4 inline, no findings; receipt GO 235a124a policy qg1-b8f4dc32
- [x] 5. `/wrap-up-session`

## Session Summary — [2026-10-20] [2da4eab..63c9812]
- Completed: #326 — `/brainstorm` cites `/plan` § *2. Write the Spec (MUST persist to disk)* by its real heading (simplify routine).
- Pending: none from this run.
- Carry-forward: the top-ranked `enforced-prose` and `duplicate-rule` cues are test pins, dropped at deep review (tasks/solutions/process/an-enforced-prose-cue-on-a-test-pinned-line-is-a-pin-not-bulk.md).

# Fix: pre-push wrap-up gate never matches a multi-commit covered range
> No issue, no spec — bug brief from a downstream project (`Joaovsales/personal-website`, 2026-10-20); learning in `tasks/solutions/bugs/pre-push-wrap-up-gate-never-matches-a-multi-commit-range.md`.

- [x] TDD: tests/test-pre-push-gate.sh § Covered range of several commits — three code commits under one `## Session Summary — <date> [a..b]` range: exit 0, no stderr, no ledger (fails on the previous hook: `WRAP-UP GAP`, ledger written) -> word-split the covered list in the membership test (`.agents/git-hooks/pre-push:141`); the `case` pattern over the whole list never field-split `git rev-list`'s newlines
- [x] TDD: tests/test-pre-push-gate.sh § Bracketed date in the heading is not a fingerprint — `## Session Summary — [YYYY-MM-DD] [a..b]`, the form `/wrap-up-session` documents: neither `unparseable session fingerprint` nor a gap -> skip a bracket group that is a date before validation (`.agents/git-hooks/pre-push:118`)
- [x] Quality gate: Phases 1–3 inline, no findings; Phase 4 dispatched GO with 3 SHOULD-FIX applied (consumer-side membership test, `assert_no_ledger`, `commit_wrapup`) and 1 NITPICK reported (the heading grammar now lives in four places — pick one canonical form when the heading is next touched); receipt 01d33db6 GO policy qg1-b803d96b; affected tests 55/55

## Session Summary — 2026-10-21 [2da4eab..37e11f4]
- Completed: 3 rows — the regression tests, the hook fix, the quality gate
- Pending: none for this fix. `/memory-maintain` was due (40 sessions) and not run here: a store sweep is its own task, not part of a one-hook bug fix
- Carry-forward: the Session Summary heading grammar is written in four places (`wrap-up-session/SKILL.md:57` bracketed date, `closure-actions.md:149` bare date with trailing text, the hook header, the live `tasks/todo.md` bare) — the next change to the heading should pick one and have the hook extract only the `[hex..hex]` group

## Plan: test-suite-aposd
> Spec: specs/test-suite-aposd.md

### Slice 1/12 — Deep lib
- [x] Deep lib <!-- task-id: plan.specs-test-suite-aposd-md.deep-lib --> — Slice 1/12: the new primitives, `file:line` and actual-value failures, zero-assertion `finish`, `skip`, `pass`/`fail`,… ([#336](https://github.com/Joaovsales/jplugin-agentic-development/issues/336))
  [x] TDD: tests/test-lib.sh § finish — a file with zero assertions and no skip exits non-zero; skip prints SKIP and counts; under REQUIRE_ALL=1 a skipped file fails; the trailer prints passed, failed, xfail and skipped -> finish, skip and the counted trailer (AC 1)
  [x] TDD: tests/test-run-sh.sh § trailer — run.sh sums passed, failed, xfail and skipped across files in its summary -> run.sh summary (AC 1)
  [x] TDD: tests/test-lib.sh § failure-output — every assert_* failure prints BASH_SOURCE:LINENO and up to 20 lines of the actual value with a truncation pointer; assert_file_contains matches with builtins on a file read once -> failure printer and builtin match (AC 2)
  [x] TDD: tests/test-lib.sh § primitives — fixture_dir, fixture_repo, fixture_copy, run, assert_exit, assert_refused (a fragment under 6 characters fails), assert_true, assert_false, assert_file_exists, assert_file_absent, assert_sweep_empty, under_test (a missing path fails at source), py_module, pass and fail each behave as documented -> the deep interface (AC 2)
  [x] TDD: tests/test-lib.sh § environment — LC_ALL=C and PYTHONDONTWRITEBYTECODE=1 are exported beside PYTHONUTF8=1; assert_precedes reports offsets without the ordered/ordered emulation; _TESTS and _FAILS change only through pass and fail -> exports and single-writer counters (AC 3)
> Handover: landed a2c7a1c..dc92115 — `tests/lib.sh` is the deep interface (`pass`/`fail` the only counter writers; `fixture_dir`/`fixture_repo`/`fixture_copy` under one pid-named root with library-owned EXIT cleanup; `run`, `assert_exit`, `assert_refused`, `assert_true`/`assert_false`, `assert_file_exists`/`assert_file_absent`, `assert_sweep_empty`, `under_test`, `py_module`, `skip`; `finish` fails zero assertions and `REQUIRE_ALL=1` skips; `LC_ALL=C` and `PYTHONDONTWRITEBYTECODE=1` exported), `run.sh` prints `ASSERTIONS: P passed, F failed, X xfail, S skipped`, `tests/test-lib.sh` (92 assertions) and `test-run-sh.sh` (44) pin it; `test-plan-page.sh` now calls `skip`. Linux full run: 77 files, 7001 passed.
> Do not re-derive: a setup primitive inside `$(…)` stops the file with `kill -TERM $$` (exit 143, cleanup runs); fixture roots are `${TMPDIR:-/tmp}/jplugin-test-<pid>`; `assert_sweep_empty` reads options, the pattern (positional or `-e`), then roots, and accepts a leading `grep` word; `assert_refused`'s message is optional before `--`; the trailer is `  -> P passed, F failed, X xfail, S skipped` and `run.sh`'s tally also reads the older `N assertions passed` form the two in-process Python files print; `fail <msg> [actual] [label] [detail]` prints `at file:line` from the first non-library frame; `assert_eq` on a wrong value prints `expected:` then `actual:`.
> Surface: undeclared: specs/test-suite-aposd.md, specs/test-suite-aposd.plan.html, tasks/todo.md (plan artifacts), tests/test-plan-page.sh ([SURFACE] +tests/test-plan-page.sh | reason: the zero-assertion finish turned its hand-rolled SKIP into a failure on every host without playwright); untouched: none.
> Open: `tests/test-solutions-schema.sh` flakes under `TEST_JOBS=6` on Linux — `printf '%s\n' "$fm" | grep -Eq` under `set -o pipefail` loses the SIGPIPE race and reports `missing title` / `malformed date` on valid documents; pre-existing, fix in slice 6 (its area) by matching without a pipe. The Windows baseline (`tasks/baseline-14f1cf9.log`) was still running at close.

### Slice 2/12 — Selection by declaration
- [x] Selection by declaration <!-- task-id: plan.specs-test-suite-aposd-md.selection-by-declaration --> — Slice 2/12: `affected.sh` prefix-matches `under_test` literals beside verbatim inference ([#337](https://github.com/Joaovsales/jplugin-agentic-development/issues/337)) (blocked-by: plan.specs-test-suite-aposd-md.deep-lib)
  [x] TDD: tests/test-affected.sh § under-test — a fixture test naming under_test .agents/skills/x/scripts/ is selected by a change to .agents/skills/x/scripts/y.py; verbatim inference still selects; a runner change still selects every file -> prefix match in affected.sh (AC 4)
> Handover: landed ea5c24b — `tests/affected.sh` gains `declared_matches`: every `under_test <path>` / `py_module <dir>` literal in `tests/test-*.sh` (first token after the word, quotes stripped) selects the file when a changed path equals it or lies under it (`literal/` prefix, trailing slash optional; a sibling such as `scripts-old/` does not match `scripts/`); the result is a union with the verbatim grep and the runner rule, both unchanged. `tests/test-affected.sh` pins the directory literal, the `py_module` literal, the union and the runner rule (25 assertions).
> Do not re-derive: a migrated test file is selected by its `under_test` argument alone, so area slices (5–9) prove selection by running `bash tests/affected.sh <base>` after the migration commit and never add `# covers:` headers (D1); literals inside comments are scanned too and match nothing; each `affected.sh` call now spawns a grep/sed/awk trio, which on this Windows host puts `test-affected.sh` at ~12 minutes under load.
> Surface: `slice.py check --slice 2 --base cbee60d` lists only slice 10's loader commit (AGENTS.md, tests/expected-failures.txt, tests/lib.sh, tests/test-lib.sh) as undeclared — interleaved history, not this slice; untouched: none.

### Slice 3/12 — Vacuity closures
- [x] Vacuity closures <!-- task-id: plan.specs-test-suite-aposd-md.vacuity-closures --> — Slice 3/12: `assert_refused` at every refusal site, `assert_sweep_empty` at every sweep, the mock log created on start,… ([#338](https://github.com/Joaovsales/jplugin-agentic-development/issues/338)) (blocked-by: plan.specs-test-suite-aposd-md.deep-lib)
  [x] TDD: tests/test-sync-retirement.sh § invalid-pattern — each assert_invalid_pattern row names its reason fragment through assert_refused, so removing the absolute-path guard in sync-retire.py fails the absolute and drive-letter rows -> reason-pinned refusals (AC 5)
  [x] TDD: tests/test-task-registry.sh § provider-log — the malformed-index GitHub case asserts the refusal message and reads a log the mock created on start, never cat 2>/dev/null -> mock log on start and message pin (AC 5)
  [x] TDD: tests/test-doc-conventions.sh § sweeps — every absence sweep runs through assert_sweep_empty with a positive control that must match -> guarded sweeps in doc-conventions, model-tiers and tdd-retirement (AC 5)
  [x] TDD: tests/test-diagram-skill.sh § needles — the uncited-component rejection is pinned as "b" has no sources, never the letter b; no needle under 3 characters remains in tests/ -> load-bearing needles (AC 6)
  [x] TDD: tests/test-doc-conventions.sh § contract-pins — sentence pins that are not contracts per D3 are replaced by marker or heading pins and the replaced count is recorded in the PR body -> marker pins (AC 6)
> Handover: landed f8c89fc..2a3ef3e — `assert_invalid_pattern` in `test-sync-retirement.sh` takes the reason fragment and goes through `assert_refused` (mutation probe: commenting out `sync-retire.py:125-126` fails exactly the "absolute" and "windows drive letter" rows); the `assert_eq "" "$(cat … 2>/dev/null)"` absences in `test-task-registry.sh` and `test-diagram-skill.sh` are now a control call proving the mock creates its log on start plus `assert_file_absent` on the refusal run; `tests/fixtures/task-registry/gh` does `: >> "$GH_MOCK_LOG"` first (appends, never truncates); the sweeps in `test-model-tiers.sh`, `test-tdd-retirement.sh` and `test-doc-conventions.sh` go through `assert_sweep_empty` with a positive control; `test-diagram-skill.sh` pins `"b" has no sources`, `test-e2e-classifier.sh` pins the sentence; every needle under 3 characters is gone except emoji glyphs (⚠ in test-session-start.sh, ➡️ in test-grilling-adoption.sh, mojibake probes in test-html-presentation.sh). D3: 16 sentence pins in `test-doc-conventions.sh` replaced by marker or heading pins — this number goes in the PR body.
> Do not re-derive: `test-task-registry.sh` redefines `run()`, shadowing lib's `run`, so `assert_refused` cannot be used there until slice 5 migrates it; the two routine-selectors needles `candidate:     11 —` / `candidate:     14 —` and `task-registry: 31 is ` are unverified on Windows (gh mock, #129) — Linux CI proves them; a patch tool that writes with the Windows default codepage turns an em dash into a lone 0x97 byte, so write UTF-8 explicitly.
> Surface: undeclared beyond interleaved history: tests/test-hooks-json.sh ([SURFACE] the 1-character needle " " became `assert_true` on a space test of the root path), tests/test-routine-selectors.sh ([SURFACE] needles "11", "14", "31", "''" became full-line pins), tests/test-sweep-routines.sh ([SURFACE] the needle "gh" became 'authenticated `gh`' at two sites) — all three are AC 6 sweep hits that live in slice 5/7 surfaces and landed here so AC 6 can be stated once; untouched: none.
> Open: [AMBIGUITY] "nothing was called" proven how, when an uninvoked mock never creates its log | options: A) pre-create the log and assert it is empty B) control call proves the mock creates its log on start, then assert_file_absent on the refusal run | picked: B | reason: only B distinguishes "mock never ran" from "mock ran and wrote nothing".

### Slice 4/12 — Runtime
- [x] Runtime <!-- task-id: plan.specs-test-suite-aposd-md.runtime --> — Slice 4/12: `TEST_JOBS=4` and `REQUIRE_ALL=1` in CI, the per-file timeout, the cached-suite key, the `playwright` insta… ([#339](https://github.com/Joaovsales/jplugin-agentic-development/issues/339)) (blocked-by: plan.specs-test-suite-aposd-md.deep-lib)
  [x] TDD: tests/test-run-sh.sh § timeout — a file that exceeds TEST_FILE_TIMEOUT (default 300 s) is reported as FAIL … timed out after N s and counted as failed -> per-file timeout in run_file (AC 7)
  [x] TDD: tests/test-cached-suite.sh § key — the record key includes uname -s, the interpreter version and gh presence, so a green record from another platform is not reused -> environment in the cache key (AC 7)
  [x] TDD: tests/test-plan-page.sh § skip — without playwright the file prints SKIP and, under REQUIRE_ALL=1, exits non-zero; tests.yml sets REQUIRE_ALL=1, REQUIRE_BROWSER=1 and TEST_JOBS=4 and installs playwright with chromium -> skip protocol and CI settings (AC 8)
> Handover: landed 543e7b0 — `run.sh` wraps every file in coreutils `timeout "${TEST_FILE_TIMEOUT:-300}"` (exit 124 appends `  FAIL <file> timed out after N s`, counted as failed; a non-integer value or a missing `timeout` exits 2); `cached-suite.sh` hashes `uname -s`, the `${TEST_PYTHON:-python3} --version` line (`none` when absent) and `gh present`/`gh absent` ahead of the command, so the key moves per platform and toolchain; `tests.yml` adds setup-python 3.12, a cached `playwright==1.48.0` + chromium install and `TEST_JOBS=4`, `REQUIRE_ALL=1`, `REQUIRE_BROWSER=1` on the verbatim `bash tests/run.sh` step. `test-run-sh.sh` 70 assertions, `test-cached-suite.sh` 46.
> Do not re-derive: the skip protocol row needed no edit to `test-plan-page.sh` — lib.sh `skip`/`finish` already print SKIP and fail under `REQUIRE_ALL=1`; its pins (with and without `REQUIRE_ALL`) and the tests.yml pins live in `test-run-sh.sh`. The timeout fixtures use `TEST_FILE_TIMEOUT=4` with a `sleep 60` file because a lib.sh-sourcing file takes over a second to start on Windows. The `gh` half of the key is pinned by grepping the script for `command -v gh` — a test cannot remove a `gh` already on PATH. Every cached-suite record minted before this commit is stale by construction (new key).
> Surface: undeclared: none beyond other slices' paths (2, 10, 11 share the base); untouched: tests/test-plan-page.sh (see above). CI itself not run — the first push of this branch is its proof.

### Slice 5/12 — Registry area
- [x] Registry area <!-- task-id: plan.specs-test-suite-aposd-md.registry-area --> — Slice 5/12: the twelve registry-area tests on the lib primitives, shared seed under `tests/fixtures/task-registry/`, se… ([#340](https://github.com/Joaovsales/jplugin-agentic-development/issues/340)) (blocked-by: plan.specs-test-suite-aposd-md.selection-by-declaration, plan.specs-test-suite-aposd-md.vacuity-closures)
  [x] TDD: tests/test-task-registry.sh § primitives — the registry-area files keep no private cleanup, new_fixture, new_repo, pyreg or global-setting run_* wrapper, no counter arithmetic, no present/gone encoding, no export PATH= and no per-file PYTHONDONTWRITEBYTECODE; tasks/todo.md, docs/task-tracking.md, labels.json and issues.json come from tests/fixtures/task-registry/ through fixture_copy; bash tests/affected.sh on a registry/model.py change selects all twelve -> registry-area migration (AC 9)
> Handover: landed 748eec4..331e7a1 — the twelve registry-area tests sit on the lib primitives; `test-task-registry.sh` § 14 sweeps all twelve through `assert_sweep_empty` (no private cleanup/new_fixture/new_repo/new_dir/pyreg/run_cli, no counters, no present/gone, no `export PATH=`, no per-file Python env exports, no `mktemp -d`, no hand-made `git init`; against 5fd6560 the same patterns hit 21/4/27/5/15/11/1 lines) and asserts each file declares an `under_test`/`py_module` path containing `registry/model.py`; the shared seed lives in `tests/fixtures/task-registry/` (`todo.md`, `task-tracking.md` github base, `task-tracking-local.md`, `labels.json`, `issues.json`, `issue-42.json`, `issues-empty.json`, `next-number`, `todo-placeholder.md`, beside the `gh` mock) and is reached through `fixture_copy`; an uncommitted edit to `.agents/skills/task-registry/scripts/registry/model.py` makes `bash tests/affected.sh HEAD` select exactly the twelve. D3: 0 pins. No assertion message in these files changed (two `(offenders: …)` suffixes dropped, neither a baseline row).
> Do not re-derive: the `run` shadow in `test-task-registry.sh` became a plain `reg()` CLI wrapper (no global, call sites still `$(reg …)` + `$?`); exit-code-plus-reason pairs stay two assertions because `tests/expected-failures.txt` keys on both messages — collapsing them into `assert_refused` is slice 12's or a later cleanup's call, after the Windows reconcile; the thin cd+env wrappers in `test-routine-selectors.sh` (`run_selectors`, `run_select`, `run_claim`, `run_workflow`) and `closes`/`registry()` set no global and stay; the dead `gh_env()` is gone; `sed -i` strips every CR from these worktree files — patch with Python and restore CRLF. Windows: on this host `gh auth status` is now logged in, so the real `gh.exe` that Python reaches is authenticated and four baseline rows XPASS ("Selection: a GitHub remote plus authenticated gh selects github", "Selection: github selection states its reason", "Selection (AC1): doctor reports the remote-resolved repository reachable", routine-selectors "workflow: '#11' and '11' are the same issue…") while three unlisted assertions fail ("Selection: a GitHub remote with unauthenticated gh falls back to local", "Selection: the unauthenticated fallback names the cause", "GitHub (AC5): a read of exactly LIST_LIMIT issues makes select refuse") — host state, not this slice; the wrap-up Windows run reconciles the rows under whatever `gh` state it finds, and the cause comment must say the rows depend on it.
> Surface: `slice.py check --slice 5 --base cbee60d` — untouched: `tests/fixtures/closure/**` (no closure seed needed moving; `test-closure.sh` reads its fixtures in place).
> Open: [AMBIGUITY] `test-closure.sh` drives closure.py, which never touches the registry, yet AC 9 requires a `registry/model.py` change to select it | options: A) also declare the registry skill directory B) declare only closure.py and report the clause unmeetable | picked: A | reason: the AC and its Verify command require all twelve. [AMBIGUITY] the doc-reading files (go-lanes, sweep-routines, closure) have no Python of their own | options: A) a bare `under_test .agents/skills/task-registry` whose output is discarded B) declare the lanes directory only | picked: A | reason: B would not select on model.py.

### Slice 6/12 — Sync and install area
- [x] Sync and install area <!-- task-id: plan.specs-test-suite-aposd-md.sync-and-install-area --> — Slice 6/12: the nine sync-and-install tests on the lib primitives, the Syncable Paths seed under `tests/fixtures/sync/`… ([#341](https://github.com/Joaovsales/jplugin-agentic-development/issues/341)) (blocked-by: plan.specs-test-suite-aposd-md.selection-by-declaration, plan.specs-test-suite-aposd-md.vacuity-closures)
  [x] TDD: tests/test-sync-retirement.sh § template — make_project and make_template build one template at file start and copy it per scenario; the Syncable Paths table comes from tests/fixtures/sync/ through fixture_copy; the file's Windows wall time is at least 2 minutes under the #179 baseline; affected.sh on a sync-retire.py change selects it -> sync-area migration and template copy (AC 10)
> Handover: landed ee6695c — the nine sync-and-install tests sit on the lib primitives; `test-sync-retirement.sh` builds one template and one project at file start and `make_template`/`make_project` copy them per scenario, the Syncable Paths table comes from `tests/fixtures/sync/syncable-paths.md` (+ `syncable-paths-retired.md`) through `fixture_copy`, the template-with-history fixtures take their `.git` from one empty `fixture_repo` via `git_here <dir>`, `run_retire` is a thin call to lib `run` (365 assertion names and verdicts identical before and after); an uncommitted edit to `.agents/skills/sync/scripts/sync-retire.py` makes `bash tests/affected.sh HEAD` select `test-sync-retirement.sh` (and `test-syncable-paths.sh`); the `test-solutions-schema.sh` SIGPIPE flake is fixed (`grep -Eq … <<<"$fm"`, no pipe). Wall time of `test-sync-retirement.sh` on the loaded Windows host: 2484 s before → 2014 s after (−7.8 min, noisy; #179 has no per-file figure — the final run re-measures). Windows: sync-retirement 46, codex-install 5, install-sh 7 rows XFAIL under unchanged messages; no XPASS. D3: 0 pins.
> Do not re-derive: `test-install-sh.sh` keeps `git init` at the two scaffold fixtures whose paths contain spaces (the path shape is the subject) and `test-codex-install.sh` keeps `git init -q "$PROJECT"` after the installer run (scaffold-from-checkout is the subject); the unreachable-upstream and shallow-checkout cases in `test-install-sh.sh` now go through lib `skip` (CI has fetch-depth 0 and network, so `REQUIRE_ALL=1` is unaffected there); fixture repos in sync-retirement carry `autocrlf=false` from `fixture_repo`; `install.sh` itself has a `claude plugin marketplace list | grep -qE` SIGPIPE race ("second run: no second marketplace add" flaked once under load) — outside this surface, not fixed; `test-install-sh.sh` never completed in one 60-minute run on this host (8020 s solo at the base), so the final Windows run needs a long per-file timeout for it.
> Surface: `slice.py check --slice 6 --base cbee60d` lists only other slices' paths; untouched: none.
> Open: [AMBIGUITY] `run_retire` wrote `RUN_OUTPUT`/`RUN_STATUS` globals with stdout-then-stderr ordering | options: A) keep it B) thin call to lib `run`, `$output`/`$status`, `assert_exit` | picked: B | reason: nothing asserted depends on the ordering. [AMBIGUITY] template-with-history fixtures need a git repo inside an existing scenario-chosen directory | options: A) `git init` + identity per site B) one empty `fixture_repo` at file start, `git_here <dir>` copies its `.git` | picked: B | reason: no per-scenario git init/config spawn and no `git init` left in the file.

### Slice 7/12 — Hooks and wrap-up area
- [x] Hooks and wrap-up area <!-- task-id: plan.specs-test-suite-aposd-md.hooks-and-wrap-up-area --> — Slice 7/12: the eight hook and wrap-up tests on the lib primitives; the SessionStart hook always run in a fixture repo ([#342](https://github.com/Joaovsales/jplugin-agentic-development/issues/342)) (blocked-by: plan.specs-test-suite-aposd-md.selection-by-declaration)
  [x] TDD: tests/test-session-start.sh § fixture-repo — every hook invocation runs in a fixture_repo, never the live checkout, and the file keeps no private helper, counter arithmetic or present/gone encoding -> hooks-area migration (AC 11)
> Handover: landed 7e08de2 — the eight hook and wrap-up tests sit on the lib primitives; each declares one literal `under_test` (`.agents/hooks/session-start.sh`, `.agents/hooks/pre-compact.sh`, `hooks/hooks.json`, `.claude-plugin`, `scripts/check-upstream-drift.py`, `.agents/skills/quality-gate/scripts/receipt.py`, `.agents/skills/wrap-up-session/scripts/publish_evidence.py`, `.agents/skills/wrap-up-session/scripts/gh_pr.py`) and `bash tests/affected.sh HEAD~1` after the commit selects exactly the eight; `test-session-start.sh` routes every hook call through `hook_in` → `fixture_only`, which fails the assertion and runs nothing when the directory is inside the live checkout or has no `.git`; the three stale-plugin sweeps are `assert_sweep_empty` with a synthetic control. D3: 3 README sentence pins in `test-plugin-manifest.sh` became token pins inside `section_body README.md '**Releasing skills' '^$'`. Windows: `test-gh-pr.sh` (53) and `test-publish-evidence.sh` (11) fail exactly the baseline names, messages unchanged; the two session-start `Drift:` rows likewise.
> Do not re-derive: `run` merges stderr into `output`, so `test-upstream-drift.sh`'s `check` and `test-publish-evidence.sh`'s `publish` capture stdout in `output` and stderr in a file; `evidence_fixture` keeps `"$REAL_GIT" init -q --bare` on purpose (a test of git publishing); `read -r WORK BARE OTHER SHA RACE_MARK < <(evidence_fixture)` replaced `new_fixture`; the session-start guard block calls the hook from the main shell with a redirected file because the PPID check depends on it. `test-plugin-manifest.sh` "version guard: this tree's payload changes carry a version bump" fails on this branch on Windows before and after the migration (payload files such as `cached-suite.sh` changed with no version bump) while the Linux clone passes it — settle at wrap-up (bump or confirm the guard's reference). The ~12 `*_silent_stale` messages in `test-session-start.sh` and the merged refusal messages in `test-quality-receipt.sh`/`test-publish-evidence.sh` changed; none is a baseline row.
> Surface: `slice.py check --slice 7 --base cbee60d` lists only other slices' paths; untouched: none. Slice 3's `test-hooks-json.sh` edit and this migration merged without conflict (both present: `under_test hooks/hooks.json`, the `assert_true` space-path check).

### Slice 8/12 — Doc guard area
- [x] Doc guard area <!-- task-id: plan.specs-test-suite-aposd-md.doc-guard-area --> — Slice 8/12: the eight doc-guard tests on the lib primitives; `section_body` replaces the private extractors; the assert… ([#343](https://github.com/Joaovsales/jplugin-agentic-development/issues/343)) (blocked-by: plan.specs-test-suite-aposd-md.selection-by-declaration, plan.specs-test-suite-aposd-md.vacuity-closures)
  [x] TDD: tests/test-doc-conventions.sh § section-body — build_section, wrap_section, wrap_sub, ca_section and qg_section are gone and every caller uses section_body, including the heading-line cases -> one heading extractor (AC 12)
  [x] TDD: tests/test-agents.sh § floor — the hand-rolled assertion floor is removed and no _TESTS or _FAILS arithmetic remains in the doc-guard files -> doc-guard migration (AC 12)
> Handover: landed 14a67d5 — the eight doc-guard tests sit on the lib primitives; `test-doc-conventions.sh`'s five private extractors (`build_section`, `wrap_section`, `wrap_sub`, `ca_section`, `qg_section`) and two same-shape awk extractors are gone, every caller uses `section_body` (780 assertions, was 763); `test-agents.sh`'s hand-rolled `_TESTS`/`_FAILS` floor is gone and its table-drift content check survives as one `assert_true`; `test-skill-references.sh` no longer shadows lib's `fail`, `test-agents.sh` no longer replaces lib's EXIT trap; each file declares `under_test` on the directory or file it guards, and an uncommitted edit to `.agents/agents/README.md`, `.agents/references/model-routing.md`, `scripts/render-skills-table.py`, `AGENTS.md` and `.agents/skills/yolo/SKILL.md` makes `bash tests/affected.sh HEAD` select all eight. Fully green on Windows (no baseline rows for this area). D3: 0 further pins (slice 3's 16 stand).
> Do not re-derive: `section_body` excludes the heading line and no caller depended on the heading; an awk stop pattern containing `\.` makes `awk -v` warn on stderr — write `[.]`; the order chains in `test-doc-conventions.sh` are now one `assert_precedes` per consecutive pair with a "(A before B)" suffix, so the quality-receipt phase loop yields 6 pair assertions where it yielded 7; `test-skills-table.sh` messages that merged an exit-code check with a reason now read "exits N and …".
> Surface: `slice.py check --slice 8 --base cbee60d` lists only other slices' paths; untouched: none.
> Open: [AMBIGUITY] the test-agents.sh assertion floor guards table drift and AC 1's `finish` only catches a file that asserts nothing | options: A) delete the check B) keep the content check as one `assert_true`, drop only the counter arithmetic | picked: B | reason: a drifted heading would otherwise leave the per-agent loop empty with no failure, and a migration must not remove what a test checks.

### Slice 9/12 — Skill script area
- [x] Skill script area <!-- task-id: plan.specs-test-suite-aposd-md.skill-script-area --> — Slice 9/12: the fourteen skill-script tests on the lib primitives; the review-eval orphan resolved ([#344](https://github.com/Joaovsales/jplugin-agentic-development/issues/344)) (blocked-by: plan.specs-test-suite-aposd-md.selection-by-declaration, plan.specs-test-suite-aposd-md.vacuity-closures)
  [x] TDD: tests/test-slice.sh § primitives — the skill-script files keep no private helper, counter arithmetic, present/gone encoding or export PATH=; tests/fixtures/review-eval/ is used by a test or removed with a note in specs/review-load-and-failure-cases.md; affected.sh on a visual-plan plan_*.py change selects tests/test-plan-render.sh -> skill-script migration (AC 13)
> Handover: landed 84d245c (+ the two retargeted baseline rows) — the fourteen skill-script tests sit on the lib primitives; `test-slice.sh` § primitives sweeps all fourteen through `assert_sweep_empty` (no private mktemp/trap/git init/cleanup/run wrapper, no counters, no `export PATH=`, no per-file Python env exports, no present/gone, no covers header; control files built from split strings) and asserts each names its artefact through `under_test` or `py_module`; `tests/fixtures/review-eval/` is kept and consumed by `test-eval-skill.sh` § 5 (13 assertions pinning the answer key to the diffs); an uncommitted edit to `.agents/skills/visual-plan/scripts/plan_build.py` makes `bash tests/affected.sh HEAD` select `test-plan-render.sh` (and `test-slice.sh`). Windows: e2e-evidence 2, diagram-skill 3, design-stack-install 30 XFAIL under unchanged messages; the catalog and evidence rows were retargeted from the old whole-stderr messages to `catalog and selection: build_catalog and select_direction contract` and `design-stack evidence: visual check, workflow install and e2e log contract` — both files now exit 0 with one XFAIL. D3: 10 pins (7 test-make-it-simpler.sh, 2 test-eval-skill.sh, 1 test-e2e-evidence.sh).
> Do not re-derive: `run` closes stdin and does not nest — a helper called through `run`/`assert_refused` must not call `run` itself; a heredoc that must reach stdin goes in a function judged with `run fn`, or `assert_true msg -- cmd <<PY`; a nested git source repo is `cp -a "$(fixture_repo)/.git" <dir>/` then add+commit; `fixture_copy "make-it-simpler/seven/." "$SEVEN"` copies contents into an existing dir; `test-design-stack-install.sh` keeps `assert_exit 1` + `assert_contains 'UpdateRejected'` apart because on Windows the setup fails first and a merged `assert_refused` would create new unlisted failures; the sweep array is `SKILL_SCRIPT_FILES` because `_[T]ESTS` would match `_TESTS`.
> Surface: `slice.py check --slice 9 --base cbee60d` — untouched: `tests/fixtures/review-eval/**`, `specs/review-load-and-failure-cases.md` (the fixture was kept, not removed, so neither needed a change — see Open).
> Open: [AMBIGUITY] AC 13 offers "used by a test or removed with a note" and the fixture feeds the still-pending manual A/B (specs/review-load-and-failure-cases.md slice 8, #280) | options: A) remove it and add the note B) keep it and add a test that uses it | picked: B | reason: removing it would delete the input of the open A/B slice, while a test pinning the answer key to the diffs gives the fixture a real consumer.

### Slice 10/12 — Windows baseline
- [x] Windows baseline <!-- task-id: plan.specs-test-suite-aposd-md.windows-baseline --> — Slice 10/12: `tests/expected-failures.txt` from a clean-HEAD run, `XFAIL`/`XPASS` in lib.sh, the AGENTS.md pointer ([#345](https://github.com/Joaovsales/jplugin-agentic-development/issues/345)) (blocked-by: plan.specs-test-suite-aposd-md.deep-lib)
  [x] TDD: tests/test-lib.sh § xfail — a listed failure on the matching platform prints XFAIL and is not counted as failed; an XPASS fails the file; on a non-matching platform no row loads and the output is byte-identical; AGENTS.md names the file below the end marker -> expected-failures loader (AC 14)
> Handover: landed aa13e37 + the rows commit — `tests/lib.sh` loads `tests/expected-failures.txt` (`<file> <platform-glob> <message-glob>`, rows kept when the basename is `$0` and the platform glob matches `${TEST_PLATFORM:-$OSTYPE}`; `TEST_EXPECTED_FAILURES` points elsewhere), `fail` on a listed message prints `XFAIL` and counts it in the `xfail` column, `pass` on a listed message prints `XPASS … remove its row` and counts a failure; `AGENTS.md` carries `Expected failures: tests/expected-failures.txt` below the end marker; 291 `msys*` rows across 17 files, each group headed by `# <file>: <reason> — #129|#203|#269`, generated from `tasks/baseline-14f1cf9.log` by the scratch script `baseline_rows.py` (no message both passes and fails in one file, so every row is safe from XPASS on a sibling). `test-lib.sh` 108 green; `test-verification-skill-integration.sh` on this host prints two `XFAIL` lines and exits 0.
> Do not re-derive: a row matches literally first, then as a `case` glob — a message that is a multi-line traceback is keyed on its first line plus `*` (`test-design-stack-catalog.sh`, `test-design-stack-evidence.sh`), and a backslash in a glob row would be eaten by `case`, so paths in those rows are `'*'`; rows are keyed on the message text, so an area migration (slices 5–9) or the slice-12 split that renames a message or moves it to another file orphans its row silently (no XFAIL, no XPASS) and a new Windows-only failure needs a new row — the list is provisional until the wrap-up Windows full run, which is AC 14's proof (`exit 0` with `XFAIL` lines) and the moment to reconcile: drop rows the run reports as `XPASS`, add rows for new `FAIL` lines, keeping each under its cause comment. Load phantoms were not fully separated: `tasks/baseline-solo.log` (serial re-run of 13 suspect files at 14f1cf9) was still running at close; the install-sh `archify:` rows, the session-start `Drift:` rows and the diagram-skill `browser:`/`finalize:` rows are the ones no issue lists.
> Surface: `slice.py check --slice 10 --base cbee60d` lists the other slices' paths (interleaved history) and nothing untouched. Linux CI byte-identity holds by construction: no row's platform glob matches `linux-gnu`.

### Slice 11/12 — Hook coverage
- [x] Hook coverage <!-- task-id: plan.specs-test-suite-aposd-md.hook-coverage --> — Slice 11/12: behavioural tests for session-stop, cron-quiet-hours, bootstrap-worktree and the pre-push exit branches ([#346](https://github.com/Joaovsales/jplugin-agentic-development/issues/346)) (blocked-by: plan.specs-test-suite-aposd-md.deep-lib)
  [x] TDD: tests/test-session-stop.sh § sentinel — the Stop hook removes the sentinel and warns on unpushed commits -> session-stop behavioural test (AC 15)
  [x] TDD: tests/test-cron-quiet-hours.sh § window — cron_should_suppress answers on both sides of the quiet window and record_metric writes the documented line -> cron-quiet-hours behavioural test (AC 15)
  [x] TDD: tests/test-bootstrap-worktree.sh § fixture — the script runs in a fixture repo and leaves the documented layout -> bootstrap-worktree behavioural test (AC 15)
  [x] TDD: tests/test-pre-push-gate.sh § exit-branches — the hook's typecheck and lint failures each exit 1 -> blocking-branch coverage (AC 15)
> Handover: landed 3415e2f (cherry-picked) — three new files `tests/test-session-stop.sh` (23), `tests/test-cron-quiet-hours.sh` (22), `tests/test-bootstrap-worktree.sh` (37) and a § exit-branches section in `tests/test-pre-push-gate.sh` (69), every hook run inside a `fixture_repo` with `CLAUDE_SESSION_SENTINEL` and `CLAUDE_METRICS_DIR` pointed into the fixture; neither hook changed.
> Do not re-derive: `cron-quiet-hours.sh`'s "quiet window" is the active-session sentinel's lifetime (`CRON_QUIET_OVERRIDE=1` lifts it), not a clock range, and its writer is `report_failure_only` appending `<UTC ISO>\tFAIL\t<msg>` to `$CLAUDE_METRICS_DIR/cron.tsv` — the spec's `record_metric` and "window" wording describe this ([AMBIGUITY] picked: test the script as written, D7); the pre-push hook hard-codes `/tmp/prepush-<script>.log`, so its exit-branch cases leave two files in /tmp; those cases `skip` without `jq` and `npm`, which CI has.
> Surface: `check --slice 11 --base cbee60d` reports `untouched: .agents/hooks/session-stop.sh, .agents/hooks/cron-quiet-hours.sh` (no testability change was needed) and lists only other slices' interleaved commits as undeclared.
> Open: the new files characterise existing behaviour, so there was no red-first run and no mutation probe against the hooks.

### Slice 12/12 — Case boundaries
- [x] Case boundaries <!-- task-id: plan.specs-test-suite-aposd-md.case-boundaries --> — Slice 12/12: `begin_case`/`end_case` with `TEST_CASE` filtering; the two 2,000-line files split at their seams; the sui… ([#347](https://github.com/Joaovsales/jplugin-agentic-development/issues/347)) (blocked-by: plan.specs-test-suite-aposd-md.registry-area, plan.specs-test-suite-aposd-md.sync-and-install-area, plan.specs-test-suite-aposd-md.hooks-and-wrap-up-area, plan.specs-test-suite-aposd-md.doc-guard-area, plan.specs-test-suite-aposd-md.skill-script-area, plan.specs-test-suite-aposd-md.windows-baseline)
  [x] TDD: tests/test-lib.sh § cases — begin_case prints a header and counts per case; TEST_CASE=<glob> skips the others; test-task-registry.sh and test-sync-retirement.sh are split at their section seams into files affected.sh selects on the same artefact paths -> case primitives and the split (AC 16)
  [x] TDD: tests/test-lib.sh § invariants — across tests/test-*.sh no counter arithmetic, present/gone encoding, literal assert_eq pair, mktemp -d outside lib.sh or git init outside a test of git remains; the Linux suite is green and a Windows run shows no failure outside tests/expected-failures.txt -> suite-wide sweep (AC 17)
> Handover: landed 16b6096 — `tests/lib.sh` gains `begin_case <name>`/`end_case` (case lines `  == case: <name>` and `  == <name>: P passed, F failed[, X xfail][, S skipped]`, never `  -> `, so `run.sh`'s tally reads only the real trailer; a FAIL inside a case prints `at file:line  [case: name]`) and `TEST_CASE=<glob>` (a non-matching case's verdicts and `skip` are muted and `begin_case` returns 1 so a piece wraps its body in `if begin_case "n"; then …; fi` then `end_case`; a glob matching no case prints `TEST_CASE=<glob> matched no case in this file` and exits 0; without `TEST_CASE` zero assertions still fail); `pass`/`fail` remain the only counter writers (awk pin green). `test-task-registry.sh` → 7 pieces (`-model` §1–2, `-config` §3–4, `-providers` §5–7, `-cli` §10–11, `-regressions` §12 model/index/config/local, `-regressions-github` §12 github/migrate/CLI, `-structure` §13–14; 473 → 485 ok lines, identical except the Primitives rows now listing the pieces) and `test-sync-retirement.sh` → 6 pieces (`-patterns` §1–4, `-apply` §5–10, `-guards` §11–16, `-defects` §17–19, `-records` §20–22, `-security` §23–24; 365 ok lines identical); every piece declares the parent's `under_test` so an edit to `registry/model.py` selects all 7 and to `sync-retire.py` all 6; `tests/expected-failures.txt`: 53 + 46 rows re-keyed to the piece holding the message, none added or removed. `test-lib.sh` § invariants sweeps `tests/test-*.sh` for counter arithmetic, present/gone (`&& echo X || echo Y`), literal `assert_eq "x" "x"` pairs, `mktemp -d` and `git init` outside the four tests OF git (`test-codex-install`, `test-install-sh`, `test-publish-evidence`, `test-session-stop`, each asserted to still contain one) — 12 files outside the surface took the minimal fix ([SURFACE] lines in the Phase 4.5 batch). `test-lib.sh` 138. Windows pieces run 16–250 s each (the parents took ~45 and ~35 min).
> Do not re-derive: the sync pieces each carry 25–65 lines of their own fixture builders (`_f`, `write_skill_md`, `make_template`, `make_project`, `git_here`, `run_retire`, `write_keep`) by choice — no second library (D5); the registry pieces rebuild `F_GH` in a 9-line preamble where needed; the "every gh-*.log under $F_GH" sweep now sees only its own piece's logs (one weakening); `-structure`'s `AREA_NAMES` lists the seven pieces and its count assertion reads "eighteen files"; `.agents/skills/verify-task-registry/features/external-reference-fallback.md:23` still names `tests/test-task-registry.sh` — skill text, D7, left for the wrap-up/PR body; `assert_eq "yes" "$(… && echo yes)"` encodings remain in test-citations, test-review-context, test-skill-frontmatter, test-pre-push-gate (q_parses) and test-run-sh — outside AC 17's patterns. Windows `-config` piece: 7 FAIL + 3 XPASS in "4. Provider selection precedence" from the host's logged-in `gh` (two more than slice 5 listed: "Selection (#124): select on a remote-resolved github provider exits 0 without a repository line", "Selection (#124): select reached the candidate pool"); the original § 4 fails the same 8 at 35eacbf — the wrap-up Windows run reconciles.
> Surface: `slice.py check --slice 12 --base cbee60d` — untouched: none; [SURFACE] +test-affected, +test-cached-suite, +test-run-sh, +test-plan-page, +test-pre-push-gate (mktemp/git init/trap/present-absent → fixture_dir/fixture_repo/assert_file_absent), +test-browser-runbook, +test-routine-wrapup, +test-skill-invocation-chain, +test-sweep-routines (literal pairs → pass/fail), +test-refresh-skill, +test-tdd-retirement, +test-verification-skill-integration (present/absent → assert_file_exists/absent/assert_true); messages unchanged.
> Open: [AMBIGUITY] sync fixture builders needed by every piece | A) duplicate per piece B) second helper file C) into lib.sh | picked A. [AMBIGUITY] a filtered case's body cannot be skipped by the library alone | A) mute verdicts only B) `begin_case` returns 1 for an `if` wrap | picked both. [AMBIGUITY] `TEST_CASE` matching no case | A) fail on zero assertions B) print the no-match line, exit 0 | picked B (so `TEST_CASE=x bash tests/run.sh` fails no other file).
## Session Summary — 2026-10-21 [cd420d2..ec4e547]
- Completed: the visual-plan render moved into `/slice`'s propose phase (Step 6, after the readiness gate); `/plan` Step 3 reduced to the `/slice` call; wiring pins moved to `/slice` in `tests/test-plan-render.sh`; `specs/readable-visual-plans.md` D5 and `specs/plan-slices-and-handover.md` D2 revised; plugin 1.7.2.
- Pending: the PR's Linux CI run of the full suite (the local Windows run carries the pre-existing baseline failures).
- Carry-forward: the installed jplugin on this machine is at 1.6.2; update it after this merges so sessions pick up the new wiring.

## Session Summary — 2026-10-23 [4db24ba..13368f9]
- Completed: the HOLD receipt d0e54862 was not approved; its five recorded SHOULD-FIX were fixed by two forked sub-agents (parser and grader in one, `fixture_gen` in the other) — the parser owns the shunt log's shape (`ShuntDecision`, `read_shunt_log`, `find_shunt_log`; `arrange` copies `tasks/.shunt/<session>.jsonl` beside the transcript), a tool use is classified when its result arrives and `ToolResult` keeps size and error only, the file frame (`own_*`) and the session frame (`subagent_reads()` / `counted_subagent_reads()`, `SessionReads.counted_subagent_reads`) are named apart, sub-agent tokens are a true `0` with no dispatch, and `fixture_gen.Promise` holds a `Bound(min, max)` per quantity. The tenth full-scope gate pass (Phases 1–3 inline, Phase 4 dispatched) returned HOLD with four SHOULD-FIX, all applied — a result logged before its use is held in `_pending` and classified when the use arrives, `SessionReads.subagent_totals()` pairs each Agent call with the transcript its `agentId` names, `find_shunt_log` matches the two directory names, `Bound.broken_side` returns the side and bound — and a scoped re-check by the same reviewer returned GO with two cosmetic NITPICKs, applied. `read-incidence.py` over the real root (304 sessions) gives the same row for every session before and after the parser changes.
- Pending: receipt 004334e8 GO (policy qg1-b803d96b) on tree 3f287c0c — eight NITPICK recorded, affected 48/48 green under WSL, full suite 79/79 green serially (TEST_JOBS=1, 382 s) after two six-job runs each failed only tests/test-solutions-schema.sh on an untouched document with a different violation — the load flake, recorded in memory; the branch is pushed and the PR opened by this wrap-up. Nothing open on the spec: the gate decision in specs/read-shunt.md waits on the baseline verdict as before.
- Carry-forward: specs/read-shunt.md's gate still waits on the baseline verdict (not worth gating); the shell-read channel is the one to measure next; `evals/read-shunt` large cases cannot run on Windows (no `Bash` grant); the spec-reconciliation record (`spec-reconciliation.specs-read-shunt-baseline-md`) marks the five findings resolved and records the tenth round's advisory residue.

## Session Summary — 2026-10-22 [63dd565..63a5b2b]
- Completed: the read-shunt baseline's HOLD receipt (96f14a60, six SHOULD-FIX) resolved by fixing the findings instead of approving it — eight Sonnet builder rounds, each followed by a full-scope quality-gate pass (nine passes in all): `arrange-plugin-eval-results.py` makes the results-arranging step real and resolves each run's kept temp home by identity; `read_transcript.py` owns every tool shape (Read, ShellRead, GrepCall, AgentCall, `parent_tool_uses`), `Thresholds`, the results layout (`TRANSCRIPT_FILE`, `OUTCOME_FILE`, `write_outcome`/`read_outcome`) and a per-command shell option grammar (`cat -n f` is a shell read); one Row / RunRow declaration drives the columns and sums; `fixture_gen.py` carries each case's size promise; the parser keeps an inline sidechain turn's context and compaction off the parent's figures, scopes its accessors to the file's own context (`own_*`) and absorbs a tool-use id and its result once — `api-request-blob` copies and re-logged records repeated one tool use in ten over the real root; the baseline gains a 2026-10-22 revision (shell channel 29.0% → 30.1%) and a second one with repeats dropped (reads 1259 → 1041, whole-file large 60 → 54, share 5.1% → 4.7%); the go rule's inputs and verdict are unchanged by both. Quality receipt: d0e54862 HOLD (policy qg1-b803d96b), minted on tree 26850a55 after the solo WSL run (affected 48/48, full 79/79); by count it derives HOLD — five SHOULD-FIX recorded, design verdict GO — and waits on the approve-hold decision.
- Pending: the ninth gate pass returned GO with two further SHOULD-FIX on code earlier passes had not flagged (the grader's `None` for sub-agent tokens, the fixture promise grammar), so iteration stopped there; those two plus the three recorded by design make five unresolved SHOULD-FIX, one over the receipt's HOLD line, and the approve-hold step is the user's. The Linux suite under WSL then failed one assertion the Windows run could not: `iter_sessions` descended into project directories in listing order, which Linux leaves unsorted, so the report's session order differed between two copies of one root — fixed after the ninth review (63a5b2b, one `dirnames.sort()`), re-run green.
- Carry-forward: specs/read-shunt.md's gate still waits on the baseline verdict (not worth gating); the shell-read channel is the one to measure next; `evals/read-shunt` large cases cannot run on Windows (no `Bash` grant); the deferred spec-reconciliation record (`spec-reconciliation.specs-read-shunt-baseline-md`) now also covers the Agent-drift and keep-temp decisions.

## Session Summary — 2026-10-21 [cdc4a1a..e8fa9ec]
- Completed: the read-shunt baseline (specs/read-shunt-baseline.md, 8/8 slices): `read_transcript.py` as the one session-JSONL parser, `read-incidence.py` and the committed baseline over 296 sessions (median share 0.0%, verdict not worth gating; bare shell reads carry 28.9% of parent tool-result bytes), `grade-read-shunt.py` with paired per-task means, the eleven-case `claude plugin eval` suite from `fixture_gen.py`, /eval Mode C, PR #128 closed as superseded with its three learnings ported, the one-run smoke report; quality gate GO on design with three dispatched findings applied.
- Pending: the receipt's test record — the Windows affected run fails 13/46 files, every name also failing on the base commit; re-run under WSL on the identical tree for the receipt. Six SHOULD-FIX design findings reported, not applied (the unscripted results-arranging step first among them).
- Carry-forward: specs/read-shunt.md's gate waits on this baseline's verdict (not worth gating by D11); the shell-read channel is the one to measure next; `evals/read-shunt` large cases cannot run on Windows (no `Bash` grant).

## Session Summary — 2026-10-23 [5b19905..merge] — closure repair 1
- Completed: `origin/master` (c9f429a, the test-suite-aposd PR #356 and its closure repair) merged into `claude/read-shunt-baseline-build-27c746` after PR #361 reported `mergeable: conflicting`; the four conflicts were register appends (`tasks/checkpoint.md`, `tasks/history.md`, `tasks/todo.md`, the four-unresolved-SHOULD-FIX learning) resolved as the union of both sides, checkpoint taken from this branch.
- Pending: none — the merged tree failed `tests/test-lib.sh` § invariants on this branch's three eval test files (rules master added in #356); they now use the library primitives (f202176). Delta receipt c9ff20b4 GO (policy qg1-b803d96b, parent 004334e8) on tree b01ff72f over the four changed test files: Phases 1–3 inline, Phase 4 the resumed reviewer's scoped re-checks (GO, one NITPICK applied on `tests/test-eval-skill.sh`; GO with no findings on the three); Linux serial affected 56/56 and full 94/94 green. Pushed; PR #361 re-synced.
- Carry-forward: unchanged from the summary above.

## Session Summary — 2026-10-21 [e7c14eb..ae30a30]
- Completed: `specs/test-suite-aposd.md` built end to end — 12/12 slices (#336–#347) closed with handovers; `tests/lib.sh` deep module, `affected.sh` declaration selection, runtime (timeout, `ASSERTIONS:`, cached-suite environment key, `tests.yml` jobs/REQUIRE_ALL/playwright), five area migrations, the Windows baseline (289 rows), hook coverage, `begin_case`/`end_case` with the two 2,000-line files split; `origin/master` merged; plugin 1.7.3; quality gate run (receipt aeaef114 HOLD by count, policy qg1-b803d96b); Windows run on the final tree 91 files, 0 failed, 289 xfail.
- Pending: the HOLD decision — resolved on 2026-10-22 by fixing (see the next summary).
- Carry-forward: see the 2026-10-22 summary.

## Session Summary — 2026-10-22 [ae30a30..8fb5bf9]
- Completed: the agent-owned design findings of receipt aeaef114 fixed by a `sonnet` builder (21dafea): one supported case form with nothing muted, one trailer grammar (a trailer-less exit 0 is a named failure; the Python-driven files fold unittest verdicts through `pass`/`fail`), `py_module` prints or assigns, the declaration grammar once in `tests/affected.sh` (`--declared`/`--covering`), the AC-17 sweeps once in `tests/test-lib.sh`, `fail <message> [<actual>]` over one recorder, `assert_sweep_empty` with an explicit `--` before its roots, seed variants instead of `sed -i '$d'`. Host-state rows: the config test probes for the gh mock and skips its github rows (8fb5bf9); baseline 289 → 281. Full-scope re-gate: receipt 032af75c GO (policy qg1-b803d96b).
- Pending: push and PR — done (PR #356); CI's first `test` run went red, see the closure-repair summary.
- Carry-forward: `run` leaving `stdout`/`stderr` apart so three private captures go (test-publish-evidence, test-session-start, test-upstream-drift); `fixture_dir`/`fixture_repo` in the `py_module <dir> <var>` shape so builders need no `|| exit 143` idiom; the per-piece fixture-builder preambles (owner human: an area fixture file under `tests/fixtures/<area>/` sourced through one lib primitive, or record the choice in D5); the unittest fold duplicated in the two Python-driven files; the seed bodies duplicated across the `.md`/`.ini` seeds; `under_test <path> >/dev/null` in 13 declaration-only files and five `py_module` lines; the declaration grammar matching prose mentions; `assert_refused`'s optional message position; `.agents/skills/verify-task-registry/features/external-reference-fallback.md:23` still names the removed `tests/test-task-registry.sh` (D7); `install.sh` marketplace-list SIGPIPE race.

## Session Summary — 2026-10-22 [d2f6bd7..closure-repair-1] — closure repair 1
- Completed: PR #356's first `test` run failed three assertions (7220 passed) because CI exports `REQUIRE_ALL=1` and three fixture sub-runs in `tests/test-lib.sh` and `tests/test-run-sh.sh` asserted the unset behaviour with the variable inherited — green on every developer host, red only in CI. The repair makes the environment contract one helper's job: `run_case [VAR=value]... <name> <lines>` and a new `run_box [VAR=value]... <command>` unset the library's CI knobs (`REQUIRE_ALL`, `REQUIRE_BROWSER`) for every fixture sub-run (19 sites), and the two cases that want the CI setting ask for it through the helper (`run_case REQUIRE_ALL=1 …`, `run_box REQUIRE_ALL=1 …`). Both files are green with `REQUIRE_ALL=1 REQUIRE_BROWSER=1` exported locally. Delta receipt 1e5819b9 GO (policy qg1-b803d96b, parent 032af75c); Phase 4 dispatched: GO, its one SHOULD-FIX (the per-site `env -u` spellings) applied, its NITPICK (`REQUIRE_ALL=0` encoding `finish`'s comparison) dissolved by the same change.
- Pending: CI's second `test` run; the app's PR monitor is watching PR #356.
- Carry-forward: unchanged from the previous summary.
- [x] duplicate-rule in .agents/skills/how/SKILL.md <!-- task-id: simplify.agents-skills-how-skill-md.duplicate-rule-in-agents-skills-how-skill-md --> ([#363](https://github.com/Joaovsales/jplugin-agentic-development/issues/363))

## Plan: simplify-duplicate-rule-in-agents-skills-how-skill-md
> Spec: specs/simplify-duplicate-rule-in-agents-skills-how-skill-md.md
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/363

### Slice 1/1 — how and why cite Codex dispatch
- [x] how and why cite Codex dispatch <!-- task-id: plan.specs-simplify-duplicate-rule-in-agents-skills-how-skill-md-md.how-and-why-cite-codex-dispatch --> — `/how` and `/why` cite `model-routing.md` § *Codex dispatch* instead of restating it
  [x] TDD: the "On Codex, use the named roles" sentence appears in no skill, both skills cite `.agents/references/model-routing.md` § *Codex dispatch*, and signals.py reports no duplicate-rule on those lines -> replace the three lines in each skill with a one-line citation naming its role (AC 1, 2)
  [x] TDD: `bash tests/test-citations.sh` and `bash tests/affected.sh --run master` match the before-proof -> no further edit (AC 3)
> Handover: landed on routine/simplify/363-how-why-codex-dispatch — each skill names its managed role (`explorer` for `/how`, `scout` for `/why`) and cites `.agents/references/model-routing.md` § *Codex dispatch*; -4 lines. Before/after: citations 6/6 both; affected 26/26 before, 30/30 after (the set grew by the four files covering how/why).
> Do not re-derive: the citation lines differ on purpose; one shared line would be a new duplicate-rule hit. The other `how/SKILL.md` duplicate-rule hit (line 68, § *Provenance*) is a different rule.
> Surface: none

## Session Summary — 2026-10-25 [c9f429a..HEAD]
- Completed: `simplify` routine run: #363, `/how` and `/why` cite `model-routing.md` § *Codex dispatch* for the Codex role rule (-4 lines, behavior changes: none).
- Pending: none in this plan
- Carry-forward: unchanged from the previous summary.


## Session Summary — 2026-10-25 [ba11f75..77e257b]
- Completed: the model fleet was repointed from OpenAI to DeepSeek on Pi and the Ceiling tier was migrated to the `"model": "inherit"` directive. `~/.pi/agent/settings.json` and `presets.json` now route the session default and scout/context roles to `deepseek-v4.1-flash` (cheapest input), builders and the debugger to `deepseek-v4-flash` with a `deepseek-v4-pro` fallback, and planner/oracle/critic to `deepseek-v4-pro`; the three plain-Ceiling reviewers carry `"model": "inherit"`. `critic` keeps a concrete pin because a directive cannot express its planner floor. `PI_SETUP.md` (settings block, Ceiling section, tier and model tables, cost estimate), `.agents/references/model-routing.md` § Ceiling/§ Rules and the user-level `~/.pi/agent/AGENTS.md` were rewritten to match; `tests/test-model-tiers.sh` § 11 was replaced with assertions for the directive, the `critic` counter-pin and an absence sweep under `.agents/`. `specs/model-tier-ceiling-gaps.md` reconciled (`updated`), `specs/codex-scout-routing.md` and `specs/single-instruction-file.md` `unchanged`. Cost estimate per build ~$0.74 → ~$0.16. `.agents/references/model-routing.md` is plugin payload, so `.claude-plugin/plugin.json` went 1.7.3 → 1.7.4 in the same commit — the version guard compares against the merge base, so it passed while the change was uncommitted and failed once committed. Receipt 6988ef57 GO (policy qg1-b8f4dc32, delta `.claude-plugin/plugin.json`, parent 2e57f465); Phase 4 inline, Phases 1–3 inline, no promotion. Full suite and affected tests both 91 files, 7226 passed, 0 failed. Repair round: PR #366 conflicted when master advanced to #364 (one file, `tasks/todo.md`, both sides appending a Session Summary — both kept, merged not rebased); `~/.pi/agent/settings.json` used the removed `fallbackModels` field, which throws inside `discoverAgents` and disabled every subagent, so the three overrides name one model each and the four documentation sites are corrected; the debugger's second rung on Pi is now documented as a per-run `model`. Merge receipt 2d8dc9d5 GO (parent 0f32acb5), affected 49 files 4758 passed, full suite 91 files 7230 passed, CI green on `e37efca` with `mergeStateStatus=CLEAN`.
- Pending: the PR's merge decision. The branch had no upstream and no PR, but it is **not** an integration PR: against `origin/master` it carries 10 commits and 15 files, +455/−98. An earlier note in this session claimed 184 commits; that was measured against a local `master` 192 commits behind `origin/master`.
- Carry-forward: `config/agent-policy.toml` deliberately still maps Codex onto `gpt-6-luna`/`gpt-6.1-sol`/`gpt-6-astra` — OpenRouter IDs do not exist in Codex's registry and `policy.py` raises on a model without a `rank`, so the two harnesses now disagree on purpose; the fleet is single-family, so the review gate is independent by role only (one `code-reviewer` entry on `openai/gpt-5.6-sol` buys the cross-family property back); 43 top-level unchecked rows in older plan blocks plus the specs that carry no `implementation_paths` metadata are unfiled.
## Session Summary — 2026-10-27 [1ee0538..9785250]
- Completed: the stale-base defect behind this session's wrong commit count, found by asking what the PR's "other 184 commits" were. PR #366 carries 10 commits and 15 files (+455/−98); the count came from measuring against a local `master` 192 commits behind `origin/master`. `resolve_base()` in `.agents/git-hooks/pre-push` and the `<base-branch>` definition in `wrap-up-session/SKILL.md` § No-change exit now try `refs/remotes/origin/<base>` before `refs/heads/<base>`, matching `receipt.py`'s `DEFAULT_BASE_CANDIDATES`, which was already remote-first; the skill says to `git fetch` first and the hook still performs no network I/O. `tests/test-pre-push-gate.sh` gains a fixture whose local `master` sits at the base while `origin/master` already carries the pushed commit — it fails 2 assertions against the old resolver and passes after. The record was corrected too: `tasks/todo.md`'s first summary no longer claims 184 commits, the learning that blamed a "long-lived branch" is deleted in favour of `bugs/a-stale-local-base-branch-inflates-every-range-the-harness-derives.md`, and the two ledger rows this defect produced are voided in place. Receipt 3090d211 GO (policy qg1-b8f4dc32, parent 2d8dc9d5); affected 54 files 5005 passed, full suite 91 files 7233 passed.
- Pending: the PR's CI run and its merge decision. PR #366 is `MERGEABLE`/`CLEAN` and is small: 10 commits, 5 harness files, 1 spec, 6 learnings, 4 bookkeeping files.
- Carry-forward: the installed `.git/hooks/pre-push` was updated to the fixed resolver on 2026-10-27 (backup `pre-push.bak-20261027`) — other clones of this repository still run the old one until `/sync` reinstalls it; `config/agent-policy.toml` deliberately still maps Codex onto `gpt-6-*`; the fleet is single-family, so the review gate is independent by role only.
- [x] citation-drift in .agents/skills/build/references/harness-dispatch.md <!-- task-id: simplify.agents-skills-build-references-harness-dispatch-md.citation-drift-in-agents-skills-build-references-harness-dispatch-md --> ([#378](https://github.com/Joaovsales/jplugin-agentic-development/issues/378))

## Plan: simplify-citation-drift-in-agents-skills-build-references-harness-dispatch-md

> Routine: `simplify` #378 · branch `routine/simplify/378-citation-drift-in-harness-dispatch` · spec `specs/simplify-citation-drift-in-agents-skills-build-references-harness-dispatch-md.md`

### Slice 1/1 — harness-dispatch cites the ladder by a resolvable name
[x] TDD: `signals.py rank --path .agents/skills/build` reports `citation-drift` before and none after; `bash tests/test-citations.sh` green both times and red when the label's colon is restored (mutation check) -> label `**Escalation ladder for test regressions.**`, citation in the checked `<path>.md` § form (AC 1, 2, 3)

> Handover: `.agents/skills/build/SKILL.md:29` label colon -> period; `harness-dispatch.md:32` citation moved to the path form and lost its parenthetical. Line counts 592 -> 592 and unchanged. The design reviewer noted two more colon-ended bold labels in `build/SKILL.md` (lines 47, 545) that nothing cites today — not drift, not touched.

Step ledger (routine `simplify`):
- [x] 1. `task-registry select --routine simplify` — #378 (filed this run by `/make-it-simpler --unattended` discovery; #357 and #309 skipped as in flight on open PRs #360 and #310)
- [x] 2. `task-registry claim 378 --routine simplify --apply --approve`
- [x] 3. branch `routine/simplify/378-citation-drift-in-harness-dispatch`
- [x] 4.1 `/make-it-simpler #378` — before-proof recorded, scope re-checked (minor, 1 slice, reproduces), spec with safe-moves § Decisions
- [x] 4.2 `/plan <spec>` — under `/make-it-simpler` § *Overrides*: § Decisions carried, nothing asked, no build prompt
- [x] 4.3 `/build` — the one TDD row above, in place, inline (a two-line edit; no builder dispatch)
- [x] 4.4 `/quality-gate` — Phases 1–3 inline, Phase 4 and the test-engineer dispatched, both GO; 1 advisory NITPICK reported; receipt GO 22f58ae2 policy qg1-27cce9ed
- [x] 5. `/wrap-up-session`

## Session Summary — [2026-11-02] [3c49472..ddee472]
- Completed: #378 — `harness-dispatch.md` cites `/build`'s escalation ladder by a name both citation resolvers find, in the form `tests/test-citations.sh` checks (simplify routine).
- Pending: none from this run.
- Carry-forward: earlier simplify PRs #360 and #310 are still open, along with three record PRs (#369, #373, #376); #357 and #309 stay in flight until they merge.
## Session Summary — 2026-10-30 [3c49472..3c49472]
- Completed: `/build` writes every `[AMBIGUITY]` line a returning dispatch reports into `tasks/todo.md` under the slice heading it served (below the `> Handover:` lines, outside their four-line cap), and Phase 4.5 greps this build's plan block rather than agent output in context, which idle compaction can summarise away while a turn waits on a background suite. Six assertions in `tests/test-doc-conventions.sh` pin it (red 886/6 before, green 892/0 after); `build/SKILL.md` is 598 lines against its 600-line budget.
- Pending: none in this session.
- Carry-forward: `.agents/hooks/pre-compact.sh`'s header still says auto-compaction fires "at ~75% utilisation" and does not mention idle compaction; `tests/test-install-sh.sh` needs more than the default 300 s `TEST_FILE_TIMEOUT` on this host (passed at 1500 s).


## Session Summary — 2026-11-03 [f899d3a..1013744] — closure repair 2
- Completed: PR #361 reported `conflicting` against master at 91e7bbf; merged in with one `tasks/todo.md` conflict taken as the union (aeba7dd). CI on f899d3a had failed the plugin version guard (the eval scripts change the plugin payload) — version 1.8.3 (c839de7); the merged tree failed `tests/test-doc-conventions.sh` on the spec's build prompt naming the removed `/slice --file` — it names the feature-issue upsert (4f966b2). Master's policy change (finding-model, gate skill, receipt.py → qg1-0d3c344e) invalidated the receipt chain, so the whole diff was gated again: Phase 4 HOLD (two SHOULD-FIX, six NITPICK) and the new Phase 5.1 test-engineer review (three SHOULD-FIX) fixed by two sonnet builders (5f5fcb7: `Promise.arm`, `_TranscriptBuilder.finish()`, both sub-agent columns `None`, `is_large(th)`, `aggregate` refuses no sessions, `DERIVED` registry; boundary tests for Grep routing-around, the go rule's median clause, promise-level assertions instead of field lists), scoped re-checks GO after one vacuous assertion and one pass-through were fixed (1013744). Receipt 9a82ff84 GO (full scope, policy qg1-0d3c344e) on tree 038a40fc; Linux serial affected 57/57 and full 95/95 green.
- Pending: CI on the re-pushed head; the app's PR monitor watches PR #361.
- Carry-forward: three advisory NITPICK on the receipt — the parser module's five jobs under D12 (split `shell_reads.py` / `results_layout.py` when the hook build lands), the column registry implemented twice (lift when a third table appears), the payload walk's bytes/slots reach; `tasks/details/spec-reconciliation.specs-read-shunt-baseline-md.md` § Added 2026-11-03 records them.

## Plan: read-shunt-baseline
> Spec: specs/read-shunt-baseline.md

### Slice 1/8 — Transcript parser
- [x] Transcript parser <!-- task-id: plan.specs-read-shunt-baseline-md.transcript-parser --> — Slice 1/8: One parser reads a session JSONL's tool uses, results, usage, sidechain and sub-agent markers, classifies re… ([#348](https://github.com/Joaovsales/jplugin-agentic-development/issues/348))
  [x] TDD: tests/test-read-incidence.sh § parser — fixtures: whole-file large, ranged large, truncated (numLines < totalLines, no limit), non-text result, sidechain line, subagents/ transcript -> read_transcript.py classifies each read (whole-file, ranged, truncated, excluded, sub-agent) from tool_use input plus toolUseResult.file (AC2)
  [x] TDD: tests/test-read-incidence.sh § drift — an empty root exits 2 naming it; a Read block with an unknown shape exits 2 naming file and line; a malformed line is skipped and counted under malformed -> explicit shape checks with exit 2, never a silent zero (AC4)
> Handover: landed cdc4a1a — `read_transcript.py` (`iter_sessions`, `parse_transcript`, `classify_read`, `run`) with fixtures under `tests/fixtures/transcripts/{root,drift,drift-input}` and `tests/test-read-incidence.sh` § parser, § drift (28 assertions)
> Do not re-derive: a Read result is `toolUseResult {type: text, file: {content, numLines, startLine, totalLines[, truncatedByTokenCap]}}`; types image/pdf/notebook/file_unchanged/directory and string results are excluded, any other type or a Read input without `file_path` is `TranscriptDrift` (exit 2 through `rt.run`); sub-agent files sit at `<session>/subagents/agent-*.jsonl` with `isSidechain: true` and `agentId`, older transcripts put such lines inline in the parent file; final context = input + cache_creation + cache_read of the last assistant usage; MSYS rewrites a `/tmp` argv path before Python sees it, so a test matches the directory name
> Surface: check clean (undeclared: none, untouched: none)

### Slice 2/8 — Incidence report
- [x] Incidence report <!-- task-id: plan.specs-read-shunt-baseline-md.incidence-report --> — Slice 2/8: The baseline report over a transcript root, Markdown or JSON, with shell reads counted and paths hidden by d… ([#349](https://github.com/Joaovsales/jplugin-agentic-development/issues/349)) (blocked-by: plan.specs-read-shunt-baseline-md.transcript-parser)
  [x] TDD: tests/test-read-incidence.sh § report — over the fixture root the Markdown table carries per-session and aggregate reads, whole-file large reads, bytes and share, shell reads, largest result, re-reads, final context size and sub-agent reads; --json carries the same keys; basenames unless --paths -> read-incidence.py over read_transcript.py, --root/--bytes/--lines/--json/--paths (AC1)
  [x] TDD: tests/test-read-incidence.sh § shell — cat f, head f, tail f, sed -n '1,$p' f and cat a; cat b counted with result bytes; cat f | grep x and cat f > g not counted -> bare-read classifier over every file in a chained Bash command (AC3)
> Handover: landed 7f22861 — read-incidence.py (`--root/--bytes/--lines/--json/--paths`; per-session and aggregate tables, `Sessions: n · median share · quarter share` and the D11 `Verdict:` line) plus `bare_shell_reads()` in `read_transcript.py`; `tests/test-read-incidence.sh` § shell, § report (72 assertions in the file)
> Do not re-derive: share = whole-file large read bytes / text bytes of every parent `tool_result` block; a chained shell read counts one per file but its bytes once per command; re-reads count Read and bare shell paths in transcript order after `normalize_path`; quarter share = sorted shares[n - ceil(n/4)], gate when median >= 10% or quarter >= 25%; sidechain reads in the parent file go to the sub-agent columns; JSON keys equal the `Row` dataclass fields plus `share`, the aggregate adds `sessions`, `median_share`, `quarter_share`, `verdict`
> Surface: undeclared: .agents/skills/eval/scripts/read_transcript.py — [SURFACE] +.agents/skills/eval/scripts/read_transcript.py | reason: the bare-read classifier is shared with the grader, so it lives in the parser module (AC6); the check diffs e7c14eb..HEAD cumulatively, so it also lists slice 1's surface and the pre-flight spec, plan page and todo

### Slice 3/8 — Baseline report
- [x] Baseline report <!-- task-id: plan.specs-read-shunt-baseline-md.baseline-report --> — Slice 3/8: The committed baseline over the real transcript root with the go rule's verdict in one line. ([#350](https://github.com/Joaovsales/jplugin-agentic-development/issues/350)) (blocked-by: plan.specs-read-shunt-baseline-md.incidence-report)
  [x] TDD: tasks/eval-results/read-shunt/baseline-<date>.md exists with the aggregate table and one verdict line applying the go rule (10% median share or 25% in a quarter of sessions) -> run read-incidence.py --root ~/.claude/projects, commit the report (AC5)
> Handover: landed 7a0c2a1 — `tasks/eval-results/read-shunt/baseline-2026-10-21.md`: 296 sessions, median share 0.0%, quarter share 0.0%, verdict **not worth gating**; 58 whole-file large reads (2.6 MB, 5.2% of parent tool-result bytes) against 5515 bare shell reads delivering 14.4 MB (28.9%), and 160 large sub-agent reads
> Do not re-derive: the real root needed three parser fixes before it ran clean (57c4265 and ed62041 — null `toolUseResult` Reads classified from numbered text, reminder prefixes, unchanged/empty/PDF/image notes excluded, `__unparsedToolInput` excluded); the per-session table is deliberately not committed (other projects' file basenames), the two commands in the report reproduce it in ~3 minutes; the gate's tiers stay unbuilt (D9), and the number that would move the bar is the shell-read share, not the `Read` share
> Surface: check clean for this slice's path (the cumulative e7c14eb..HEAD diff also lists earlier slices' files)

### Slice 4/8 — Read-shunt grader
- [x] Read-shunt grader <!-- task-id: plan.specs-read-shunt-baseline-md.read-shunt-grader --> — Slice 4/8: Per-run metrics and paired per-task means over an eval results directory, through the shared parser. ([#351](https://github.com/Joaovsales/jplugin-agentic-development/issues/351)) (blocked-by: plan.specs-read-shunt-baseline-md.transcript-parser, plan.specs-read-shunt-baseline-md.incidence-report)
  [x] TDD: tests/test-read-shunt-grader.sh § rows — over a fixture results dir with two arms, one row per run with parent bulk reads, routing-around, bytes into parent, largest result, final context, compactions, sub-agent tokens, wall time, re-read rate and outcome; paired per-task means per arm; one arm prints rows and no means; a shunt log beside a transcript adds the hook-decision and repeated-deny columns -> grade-read-shunt.py over read_transcript.py (AC7)
  [x] TDD: tests/test-read-shunt-grader.sh § shared parser — both CLIs import read_transcript.py and neither re-extracts Read, Bash, Agent or usage blocks -> grep-pinned import and no second extractor (AC6)
> Handover: landed 6076606 — `grade-read-shunt.py <results> [--bytes N] [--lines N] [--json]` over `<results>/<arm>/<task>/<run>/{*.jsonl, subagents/agent-*.jsonl, shunt.jsonl?, outcome.json}` prints one row per run (parent whole-file large, routing-around, bytes into parent, largest result, final context, compactions, sub-agent tokens and tool uses from the `Agent` result, wall s, re-read rate, outcome) plus hook decisions and repeated denies when any run has a `shunt.jsonl`, then paired per-task means per arm when two or more arms exist; fixture `tests/fixtures/transcripts/results/` (control × 3 runs, shunt × 2 runs); `tests/test-read-shunt-grader.sh` (49 assertions) pins the rows, the one-arm case, `--json`, thresholds, exit 2 on an empty root / a drifting transcript / a shunt-log entry without a decision, and that both CLIs import `read_transcript` and never touch `toolUseResult`, `"tool_use"`, `"tool_result"`, `"usage"`, `isSidechain`, `compact_boundary` or `"message"` themselves
> Do not re-derive: routing-around "on a large file" = a bare shell read or `Grep -C ≥ 50 / head_limit: 0` whose result is ≥ the bytes threshold or whose path a large read (parent or sub-agent) already named in the run; `outcome.json` is `{"score": 0..1}` or `{"pass": bool}`, anything else is drift; a path token's `:line` or `:from-to` suffix is dropped before re-read matching and basenames match full paths; the layout is runner-neutral — slice 8 must arrange `claude plugin eval`'s per-run transcripts into it (their on-disk location is unconfirmed; probe with `--keep-temp`)
> Surface: check clean for this slice's paths (the cumulative e7c14eb..HEAD diff also lists earlier slices' files)

### Slice 5/8 — Eval suite cases
- [x] Eval suite cases <!-- task-id: plan.specs-read-shunt-baseline-md.eval-suite-cases --> — Slice 5/8: Eleven cases with prompts, seeded scaffold generators, graders and the judge rubric, with a test that checks… ([#352](https://github.com/Joaovsales/jplugin-agentic-development/issues/352))
  [x] TDD: tests/test-read-shunt-evals.sh — eleven cases under evals/read-shunt/; every prompt, case name and scaffold path free of the /eval blinding words; each scaffold run into a temp dir yields a fixture over 32 KB for the eight large cases and under for the three controls; the judge rubric file exists -> cases authored from `claude plugin eval init --bare`, seeded generators, rubric.md (AC8)
> Handover: landed 72b67d7 — `evals/read-shunt/` holds eleven cases (eight large: billing-client-zero-total, nightly-pipeline-failure, catalog-currency-field, orders-extract-tax, pipeline-checks-intermittent, settings-loader-port, load-record-callers, changelog-release-notes; three controls: readme-typo, timeparse-coverage, ratelimit-clock-skew), each `prompt.md` + `case.yaml` (`schema_version: "1.1"`, `context.scaffold_script: fixture.sh`) + `graders/{outcome,judge}.md`, large cases also `graders/parent-read.md`; `fixture_gen.py` generates every fixture from seeds 11–21; `rubric.md` and `README.md` carry the judge rubric and the run command; `tests/test-read-shunt-evals.sh` (237 assertions) greps prompts, case names and scaffold paths for the blinding words and runs every scaffold into a temp dir to check the promised sizes
> Do not re-derive: scaffolds run with cwd = the empty case workspace and only PATH/HOME/TMPDIR/TERM, so `fixture.sh` calls `python3 "$(dirname "$0")/../fixture_gen.py" <case> --out .`; the run needs `--scaffold` and an `--allow-tools Bash Edit Write` list; `graders/parent-read.md` is `tool_used Read, min 0 max 0, arm: both` and the runner may reject `arm: both` on a tool_used grader — slice 8's smoke run tells; `evals/read-shunt/results/` is where the runner writes and is not gitignored
> Surface: check clean for this slice's paths (the cumulative e7c14eb..HEAD diff also lists earlier slices' files)

### Slice 6/8 — Eval Mode C docs
- [x] Eval Mode C docs <!-- task-id: plan.specs-read-shunt-baseline-md.eval-mode-c-docs --> — Slice 6/8: /eval documents Mode C: the two scripts, the metrics table and the thresholds; the test pins the section and… ([#353](https://github.com/Joaovsales/jplugin-agentic-development/issues/353)) (blocked-by: plan.specs-read-shunt-baseline-md.incidence-report, plan.specs-read-shunt-baseline-md.read-shunt-grader)
  [x] TDD: tests/test-eval-skill.sh § mode C — SKILL.md carries "Mode C — behavioural lift with cost", names read-incidence.py and grade-read-shunt.py, the metrics table and the thresholds; the "What is measurable here" table gains the row; both scripts exist -> edit .agents/skills/eval/SKILL.md (AC9)
> Handover: landed c87e3c6 — `.agents/skills/eval/SKILL.md` carries § *Mode C — behavioural lift with cost* (baseline first via `read-incidence.py`, then two arms through `claude plugin eval … --max-cost-usd` graded by `grade-read-shunt.py`, the results-directory layout, the nine-row metrics table and the thresholds of `specs/read-shunt.md` § Success thresholds); the scope table gains the Mode C row and the frontmatter description says three runnable modes; `tests/test-eval-skill.sh` (46 assertions) pins the section, the row, the three script names, the metrics table, the thresholds, the cost ceiling and the three scripts on disk
> Do not re-derive: there is no `.claude/skills/` mirror in this tree, so SKILL.md has no parity twin; the description is 727 characters, under the 1024 cap; the only `.agents`-tree loop in the test is `for tree in .agents`
> Surface: check clean for this slice's paths (the cumulative e7c14eb..HEAD diff also lists earlier slices' files)

### Slice 7/8 — Supersede PR 128
- [x] Supersede PR 128 <!-- task-id: plan.specs-read-shunt-baseline-md.supersede-pr-128 --> — Slice 7/8: PR #128's three learnings ported, its protocol, results, prompts and blind grades copied under prior-128, th… ([#354](https://github.com/Joaovsales/jplugin-agentic-development/issues/354))
  [x] TDD: the three learning documents exist under tasks/solutions/ with this tree's frontmatter; tasks/eval-results/read-shunt/prior-128/ holds protocol.md, results.md, prompts.json and blind-grades.json; `gh pr view 128` reports CLOSED with a comment linking specs/read-shunt-baseline.md and specs/read-shunt.md; origin/worktree-bulk-read-gate and .claude/worktrees/bulk-read-gate unchanged -> git show from origin/worktree-bulk-read-gate, gh pr comment, gh pr close (AC10)
> Handover: landed a8b6220 — PR #128 closed with the superseding comment (https://github.com/Joaovsales/jplugin-agentic-development/pull/128#issuecomment-6323466905); its protocol, results, prompts and blind grades sit under `tasks/eval-results/read-shunt/prior-128/`; the three learnings are `patterns/cross-harness-hook-by-input-shape-not-tool-name.md`, `process/bash-and-sub-agents-read-the-shared-checkout.md` (problem_type process, per the spec's path) and the PR 128 section appended to `architecture/subagents-for-research.md`
> Do not re-derive: `origin/worktree-bulk-read-gate` stays at 31dd68e and `.claude/worktrees/bulk-read-gate` at 5015f3d with a clean status — untouched; the branch's own learning files were `patterns/admit-a-cross-harness-hook-...` and `tooling/worktree-sessions-refuse-compound-bash-...`, renamed to the spec's paths with references to the never-merged gate files replaced by PR and prior-128 pointers
> Surface: check clean for this slice's paths (the cumulative e7c14eb..HEAD diff also lists earlier slices' files)

### Slice 8/8 — Suite smoke run
- [x] Suite smoke run <!-- task-id: plan.specs-read-shunt-baseline-md.suite-smoke-run --> — Slice 8/8: One control case run through claude plugin eval under a cost ceiling, its transcripts graded into one row. ([#355](https://github.com/Joaovsales/jplugin-agentic-development/issues/355)) (blocked-by: plan.specs-read-shunt-baseline-md.read-shunt-grader, plan.specs-read-shunt-baseline-md.eval-suite-cases)
  [x] TDD: `claude plugin eval evals/read-shunt --case <control> --runs 1 --max-cost-usd 1 --json` completes and grade-read-shunt.py parses the run's transcripts into one row, recorded in tasks/eval-results/read-shunt/smoke-<date>.md -> the smoke run (AC11)
> Handover: landed d05e14c (+ fff99df `.gitignore`, 8af236c README run command, skills table, plugin 1.7.3, citation) — `tasks/eval-results/read-shunt/smoke-2026-10-21.md`: attempt 1 refused on Windows (a `Bash` grant needs a sandbox backend the platform lacks; $0.0005, 0 turns), attempt 2 without the shell grant passed (score 1, 3 turns, $0.1559, 446 s); the session transcript from the kept temp home graded into one row — 0 whole-file large, 0 routing-around, 2217 bytes into the parent, largest 2033, final context 17789, no sub-agent, outcome 1
> Do not re-derive: with `--keep-temp` the runner leaves `<TEMP>/claude-eval-<id>/out/trace.jsonl` (stream-json, `tracePath` in its JSON) and `config/projects/<encoded cwd>/<session>.jsonl` (the ordinary session shape the parser pins) — copy the latter into `<results>/<arm>/<task>/run-<n>/transcript.jsonl` with `outcome.json` from the per-run `score`, then remove the temp home; `--ablation none` keeps one paid run; `--trust-plugin` is needed from a session; `evals/*/results/` is gitignored; on Windows drop `Bash` from `--allow-tools` or the large cases' shell routing-around cannot show
> Surface: `[SURFACE] +.gitignore | reason: the runner writes evals/read-shunt/results/ on every run` · `[SURFACE] +evals/read-shunt/README.md | reason: its run command carried the Bash grant the Windows runner refuses` (slice 5's surface)
- [ ] Reconcile specs/read-shunt-baseline.md with the build's [AMBIGUITY] decisions <!-- task-id: spec-reconciliation.specs-read-shunt-baseline-md --> — The excluded column now also counts null-result Read notes (unchanged-file, empty-file, image, PDF); D14 sizes a shell/… ([spec-reconciliation.specs-read-shunt-baseline-md](tasks/details/spec-reconciliation.specs-read-shunt-baseline-md.md))
- [ ] duplicate-rule in .agents/skills/system-design-planning/SKILL.md <!-- task-id: simplify.agents-skills-system-design-planning-skill-md.duplicate-rule-in-agents-skills-system-design-planning-skill-md --> ([#384](https://github.com/Joaovsales/jplugin-agentic-development/issues/384))
- [ ] duplicate-rule in .agents/skills/learn/SKILL.md <!-- task-id: simplify.agents-skills-learn-skill-md.duplicate-rule-in-agents-skills-learn-skill-md --> ([#387](https://github.com/Joaovsales/jplugin-agentic-development/issues/387))

## Plan: simplify-duplicate-rule-in-agents-skills-system-design-planning-skill-md

> Routine: `simplify` #384 · branch `routine/simplify/384-sdp-render-cites-visual-plan` · spec `specs/simplify-duplicate-rule-in-agents-skills-system-design-planning-skill-md.md`

### Slice 1/1 — system-design-planning cites visual-plan's Process
[x] TDD: `signals.py rank --path .agents/skills/system-design-planning` reports the renderer-list `duplicate-rule` before and none after; a broken `/visual-plan` § *Process* pointer raises `citation-drift` (mutation check); the covering tests, `tests/test-plan-render.sh`, `tests/test-skill-invocation-chain.sh` and `tests/test-citations.sh` match the before-proof -> replace the renderer and commit paragraphs of § *6. Render* with one paragraph citing `/visual-plan` § *Process* (AC 1, 2, 3)

> Handover: `system-design-planning/SKILL.md` § *6. Render* 341 -> 336 lines; it keeps the command, its own fix-and-re-render rule, the commit rule and the Required output, and cites `/visual-plan` § *Process* for the typed sections and the refusal format. Before/after are identical: doc-conventions 898, grilling-adoption 97, skill-frontmatter 180, skill-references 268, plan-render 352, invocation-chain 46, citations 6, all with 0 failed.
> Do not re-derive: `tests/test-citations.sh` doesn't check `/<skill>` § citations; `signals.py` citation-drift does, which the mutation check showed.
> Surface: check clean (undeclared: none, untouched: none)

Step ledger (routine `simplify`):
- [x] 1. `task-registry select --routine simplify` — #384 (filed this run by `/make-it-simpler --unattended` discovery)
- [x] 2. `task-registry claim 384 --routine simplify --apply --approve`
- [x] 3. branch `routine/simplify/384-sdp-render-cites-visual-plan`
- [x] 4.1 `/make-it-simpler #384` — before-proof recorded, scope re-checked (minor, 1 slice, reproduces), spec with safe-moves § Decisions
- [x] 4.2 `/plan <spec>` — under `/make-it-simpler` § *Overrides*: § Decisions carried, nothing asked, no build prompt
- [x] 4.3 `/build` — the one TDD row above, in place, inline (a five-line edit; no builder dispatch)
- [x] 4.4 `/quality-gate` — Phases 1–3 inline (no findings), Phase 4 and the test-engineer dispatched, both GO; receipt GO 589ad0f1 policy qg1-694ecceb
- [x] 5. `/wrap-up-session` — `/learn`: one bullet added to an existing process doc; `/memory-maintain` skip: due (75 sessions), but a store sweep would put unrelated churn into a one-simplification PR

## Session Summary — [2026-11-07] [4abdf40..b31f5a1]
- Completed: #384 — `/system-design-planning` § *6. Render* cites `/visual-plan` § *Process* for the renderer's typed sections and refusal format (341 → 336 lines, behavior changes: none; simplify routine). Spec reconciliation: 11 candidates, all `unchanged` (aposd-first-build, codex-scout-routing, diagram-skill, plan-slices-and-handover, readable-visual-plans, simplify-duplicate-rule-in-agents-skills-system-design-planning-skill-md, single-instruction-file, system-design-planning, ui-design-stack, upsert-depends-on, wrap-up-phases).
- Pending: none from this run.
- Carry-forward: `/memory-maintain` is overdue (75 sessions) and was skipped here to keep the PR to one simplification; `tests/test-citations.sh` does not check `/<skill>` § citations (only `signals.py` citation-drift does).

## Tidy: 2026-11-09

> Record: `tasks/sweeps/2026-11-09-tidy.md`, swept at `4abdf40` on
> `routine/tidy/20261109-sweep`. Outcome: **findings** (Tier 1 only). Tier 0
> applied: **0** — nothing mechanical found. Tier 2 filed: **0**.

- [x] `suite` — clean (95/95 test files)
- [x] `inventory` — clean (README table ↔ `.agents/skills/`, render `--check` exit 0)
- [x] `retired` — clean (clone unshallowed first; 8 retired names, none named as live)
- [x] `installed` — inconclusive (cloud container; `~/.claude/` is the runtime's, `~/.agents/` absent)
- [x] `refs` — clean (unresolved tokens all expected-to-be-created or external; see Unverified)
- [x] `worktrees` — clean (one worktree, branches `master` + this sweep)
- [x] `strays` — clean (no untracked or ignored files)
- [x] `graph` — skipped (no `graphify` on this machine; no graph by design)
- [x] `registers` — 2 findings, Tier 1 (38 closed plan blocks; checkpoint 2026-10-21 older than newest summary 2026-11-03)
- [x] `shortcuts` — clean (4 markers, 0 `no-trigger`)
- [x] `tools` — inconclusive (archify not installed)

Routine `tidy` — step ledger:

- [x] 1. `task-registry doctor` — provider `github`, reachable, write approval not required
- [x] 2. branch `routine/tidy/20261109-sweep` created (new today)
- [x] 3. `/tidy` — record `tasks/sweeps/2026-11-09-tidy.md`; Tier 0: 0; filed: none new (evidence appended to #143)
- [x] 4. `/wrap-up-session` — suite green, ready PR

## Session Summary — 2026-11-09 [4abdf40..49bfc88]

- Completed: scheduled `tidy` sweep at `4abdf40` — suite green (95/95), 11 checks run inline; no Tier 0 drift; Tier 1 `registers` (38 closed plan blocks, stale checkpoint) re-evidenced on #143.
- Pending: `installed` and `tools` inconclusive in the cloud container; archive the closed plan blocks (#143).
- Carry-forward: none.
- [ ] Move subagent-resilience.md into .agents/references/ so every dispatching skill can cite it <!-- task-id: tech-debt.agents-skills-build-references-subagent-resilience-md --> — Four skills restate the sub-agent dispatch checklist because its home sits under /build's references/, a path that does… ([#391](https://github.com/Joaovsales/jplugin-agentic-development/issues/391))
- [ ] Thin reviewer personas that preload one shared review skill <!-- task-id: design.agents-agents-code-reviewer-md --> — Reviewer personas restate the dispatch contract and the finding model, and the copies drift (#375). Keep thin personas… ([#392](https://github.com/Joaovsales/jplugin-agentic-development/issues/392))
- [ ] duplicate-rule in .agents/skills/quality-gate/SKILL.md <!-- task-id: simplify.agents-skills-quality-gate-skill-md.duplicate-rule-in-agents-skills-quality-gate-skill-md --> ([#372](https://github.com/Joaovsales/jplugin-agentic-development/issues/372))
- [ ] duplicate-rule in .agents/skills/build/SKILL.md <!-- task-id: simplify.agents-skills-build-skill-md.duplicate-rule-in-agents-skills-build-skill-md --> ([#368](https://github.com/Joaovsales/jplugin-agentic-development/issues/368))
- [ ] duplicate-rule in .agents/skills/auto-push/SKILL.md <!-- task-id: simplify.agents-skills-auto-push-skill-md.duplicate-rule-in-agents-skills-auto-push-skill-md --> ([#358](https://github.com/Joaovsales/jplugin-agentic-development/issues/358))
- [ ] duplicate-rule in .agents/agents/code-reviewer.md <!-- task-id: simplify.agents-agents-code-reviewer-md.duplicate-rule-in-agents-agents-code-reviewer-md --> ([#375](https://github.com/Joaovsales/jplugin-agentic-development/issues/375))

## Session Summary — [2026-11-12] [114a437..6055ff6]

- Completed:
  - `simplify` routine retune (#390, spec `specs/simplify-routine-retune.md`, AC1–AC4).
  - #368 refusal-rule alignment.
  - Decisions recorded on #387, #372, #368, #358 and #375; #372 and #387 re-kinded to task.
  - Filed #391 and #392.
- Pending:
  - Merge #390. #382 and #360 now sit below master's version and need a re-bump before they merge.
  - Close #368 once #390 lands.
  - #391 (closes #358) and #392 (spike first; closes #375).
- Carry-forward:
  - #321, #319 and #331 look moot; closing them was denied in this session.
  - #310 is out of date: close it and drop `in-progress` from #308.
- [ ] test-pre-push-gate.sh gitenv fixture fails on Windows: npm runs its script through cmd.exe <!-- task-id: bug.tests-test-pre-push-gate-sh --> — The 'Pushing repo's git env' case writes a POSIX script (env | grep ... && exit 1 || exit 0) into package.json; on Wind… ([#393](https://github.com/Joaovsales/jplugin-agentic-development/issues/393))

## Plan: simplify-duplicate-rule-in-agents-skills-quality-gate-skill-md

> Routine: `simplify` #372 · branch `routine/simplify/372-dedupe-finding-model-in-quality-gate` · spec `specs/simplify-duplicate-rule-in-agents-skills-quality-gate-skill-md.md`
> Issue: #372

### Slice 1/1 — quality-gate cites the finding model
[x] TDD: M2 pins the gate's § *Four axes* / § *Emission format* / § *Confidence anchors* / § *Gates* citations, the home path, `before Phase 1` and `confidence >= 75`; the verbatim overlaps between the gate and finding-model.md go from 5 to 0; the covering tests and `tests/test-citations.sh` match the before-proof -> replace § *Finding Model*'s restated tables and gate bullets with citations of `.agents/references/finding-model.md`, keep the gate-specific Apply Gate rules (AC 1, 2, 3)

> Handover: `quality-gate/SKILL.md` § *Finding Model* is now 26 lines (was 54) and the file 372 (was 400). It cites finding-model.md § *Four axes* / *Emission format* / *Confidence anchors* / *Gates*, reads the home before Phase 1, and stops with Item 7's refusal when the home resolves nowhere. Apply Gate keeps `gated_auto` **and** `confidence >= 75` as a floor, plus the two gate-only `MUST-FIX` rules. Verbatim overlaps with the home: 5 → 0. M2 repointed: 16 pins fail against the pre-change text. Before → after: doc-conventions 900 → 904 (−16 token pins, +20 citation, absence and stop pins); citations 6, review-context 130, invocation-chain 46, routine-wrapup 78 and agents 275 unchanged; all 0 failed.
> Do not re-derive: the finding-model.md lookup order stays in *Claude Code Enhancements* (Item 7). That paragraph is pinned word for word in four dispatch skills by `tests/test-review-context.sh`, so consolidating it is a cross-skill change. The remaining `duplicate-rule` hit on quality-gate (line 235) is that paragraph.
> Surface: check clean (undeclared: none, untouched: none)

Step ledger (routine `simplify`):
- [x] 1. `task-registry select --routine simplify` — #372 (already filed; this run's discovery filed nothing new — every new cue dropped in deep review)
- [x] 2. `task-registry claim 372 --routine simplify --apply --approve`
- [x] 3. branch `routine/simplify/372-dedupe-finding-model-in-quality-gate`
- [x] 4.1 `/make-it-simpler #372` — before-proof recorded; scope re-checked (minor, 1 slice, one skill + its test, reproduces: 5 verbatim overlaps); spec with safe-moves § Decisions
- [x] 4.2 `/plan <spec>` — under `/make-it-simpler` § *Overrides*: § Decisions carried, nothing asked, no build prompt
- [x] 4.3 `/build` — the one TDD row above, in place, inline (a one-section edit; no builder dispatch)
- [x] 4.4 `/quality-gate` — Phases 1–3 inline (no findings); Phase 4 dispatched HOLD → GO; test-engineer dispatched twice, findings applied, one NITPICK open; receipt GO 5fbe3a17 policy qg1-9478b51c (re-minted once after `git fetch` corrected a stale merge-base)
- [x] 5. `/wrap-up-session` — `/learn`: paragraph added to an existing pattern doc; `/memory-maintain` skip: a store sweep would put unrelated churn into a one-simplification PR

## Session Summary — [2026-11-12] [17a7a15..17a7a15]
- Completed: #372 — `/quality-gate` § *Finding Model* cites `.agents/references/finding-model.md` instead of restating its anchors and gates (400 → 372 lines; minor behavior changes declared in the spec's D3; simplify routine). Spec reconciliation: 19 candidates. 1 updated: simplify-duplicate-rule-in-agents-skills-quality-gate-skill-md (new). 18 unchanged: aposd-first-build, codex-scout-routing, context-memory-management, fewer-full-suite-runs, github-rest-in-sandboxes, go-front-door, helix-checkpoint-loop, lane-plan-handover, make-it-simpler, plan-slices-and-handover, quality-receipt-closure, review-context-contract, review-load-and-failure-cases, single-instruction-file, system-design-planning, test-suite-aposd, upsert-depends-on, wrap-up-phases.
- Pending: none from this run.
- Carry-forward: the finding-model.md lookup-and-refusal paragraph (Item 7) is still restated in four dispatch skills, which is the cross-skill half of this dedupe. `/memory-maintain` is still overdue.
- [ ] test-session-start.sh drift case flakes on Windows: the hook's 5 s fetch can time out against a local fixture <!-- task-id: bug.tests-test-session-start-sh --> — The 'a template commit changing the block' case expects TEMPLATE DRIFT, but session-start.sh only computes drift when '… ([#395](https://github.com/Joaovsales/jplugin-agentic-development/issues/395))

## Plan: simplify-duplicate-rule-in-agents-skills-learn-skill-md

> Routine: `simplify` #387 · branch `routine/simplify/387-dedupe-overlap-scoring-in-store-readmes` · spec `specs/simplify-duplicate-rule-in-agents-skills-learn-skill-md.md`
> Issue: #387

### Slice 1/1 — store READMEs cite /learn's overlap scoring
[x] TDD: § Overlap dimensions pins `/learn`'s two dimension rows, cap, track phrase and `### 4. Score Overlap Before Writing` heading; on both store READMEs it pins the `/learn` § *4. Score Overlap Before Writing* citation and the slug-collision rule, and the absence of dimension rows, score table, cap and "Step 4 defines" (8 fail against the old text); the before-proof commands match -> replace § *Writing rules (`/learn`)*'s restated tables in both READMEs with the § citation (AC 1, 2, 3)

> Handover: both store READMEs' § *Writing rules (`/learn`)* is now 5 lines (was 22); each README 122 → 105, still byte-identical. `/learn/SKILL.md` untouched. Before → after: solutions-schema 44 → 47 (8 new pins fail on the old text), citations 6, memory-maintain-doc 17, grilling-adoption 97 unchanged; affected set 472 passed, 0 failed.
> Do not re-derive: `/memory-maintain` still states the cross-track cap as its own merge reason, pinned separately on purpose — out of scope.
> Surface: check clean (undeclared: none, untouched: none)

Step ledger (routine `simplify`):
- [x] 1. `task-registry doctor` — github, reachable, write approval not required
- [x] 2. rank + deep review — every new cue dropped (`enforced-prose` hits are same-file test pins; agent-persona `duplicate-rule` copies are out of scope); nothing new filed
- [x] 3. `task-registry select --routine simplify` — #387 (owner-decided deduplicate, PR #390)
- [x] 4. `task-registry claim 387 --routine simplify --apply --approve`
- [x] 5. branch `routine/simplify/387-dedupe-overlap-scoring-in-store-readmes`
- [x] 6.1 `/make-it-simpler #387` — before-proof recorded; scope re-checked (minor, 1 slice, one area under safe-moves § Cross-area deduplication, reproduces); spec with safe-moves § Decisions
- [x] 6.2 `/plan <spec>` — under `/make-it-simpler` § *Overrides*: § Decisions carried, nothing asked, no build prompt
- [x] 6.3 `/build` — the one TDD row above, in place, inline (two README sections and one test block; no builder dispatch)
- [x] 6.4 `/quality-gate` — Phases 1–3 inline (no findings); Phase 4 dispatched GO (1 SHOULD-FIX advisory, owner human); test-engineer dispatched (2 NITPICK); receipt GO 6153328f policy qg1-9478b51c
- [x] 7. `/wrap-up-session` — `/learn`: 1 new process doc; `/memory-maintain` skip: a store sweep would put unrelated churn into a one-simplification PR

## Session Summary — [2026-11-13] [01e7cba..ba9cfd3]
- Completed: #387: both store READMEs cite `/learn` § *4. Score Overlap Before Writing* instead of restating the dimension rows, cap and score table. 122 → 105 lines each, behavior changes none, simplify routine. Spec reconciliation covered 5 candidates. 1 updated: simplify-duplicate-rule-in-agents-skills-learn-skill-md (new). 4 unchanged: compound-engineering-adoption, context-memory-management, helix-checkpoint-loop, test-suite-aposd.
- Pending: none from this run.
- Carry-forward: `/learn`'s step headings carry numbers (`### 4. …`), which safe-moves practice 1 forbids. Renaming them to plain names and repointing `/memory-maintain`, both READMEs and their tests is its own change (Phase 4 SHOULD-FIX, owner human). `/memory-maintain` is still overdue.
- [ ] duplicate-rule in .agents/skills/slice/SKILL.md <!-- task-id: simplify.agents-skills-slice-skill-md.duplicate-rule-in-agents-skills-slice-skill-md --> ([#308](https://github.com/Joaovsales/jplugin-agentic-development/issues/308))
- [ ] citation-drift in .agents/skills/tidy/SKILL.md <!-- task-id: simplify.agents-skills-tidy-skill-md.citation-drift-in-agents-skills-tidy-skill-md --> ([#309](https://github.com/Joaovsales/jplugin-agentic-development/issues/309))

## Plan: simplify-duplicate-rule-in-agents-skills-slice-skill-md
> Spec: specs/simplify-duplicate-rule-in-agents-skills-slice-skill-md.md
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/308

### Slice 1/1 — slice cites plan-block grammar
- [x] slice cites plan-block grammar <!-- task-id: plan.specs-simplify-duplicate-rule-in-agents-skills-slice-skill-md-md.slice-cites-plan-block-grammar --> — `/slice` Step 4 cites `references/plan-block.md` instead of restating it
  [x] TDD: tests/test-doc-conventions.sh § slice — the three grammar pins read `references/plan-block.md`; `SKILL.md` no longer carries "`> Issue:` is written when" and cites the reference -> trim the four bullets to a citation (AC 1, 2)
  [x] TDD: before/after proof — `bash tests/affected.sh --run origin/master` and `bash tests/test-citations.sh` give the same result -> no code beyond the row above (AC 3)

> Handover: SKILL.md Step 4 cites references/plan-block.md for the grammar; the three pins in tests/test-doc-conventions.sh now read plan-block.md. Affected set before and after: identical failure set (install-sh 4, task-registry 2, both pre-existing as root).

## Session Summary — 2026-11-15 [4abdf40..b772a01]
- Completed: `PI_SETUP.md` repointed from the September `deepseek-v4.1-flash` build to the 2026-10-17 `-1017` checkpoint for the session default, `subagents.defaultModel`, the `search` preset and the four read-heavy roles; every price in the file replaced with the *routed* price verified by a one-token `usage.include` call, plus a new § *Pin the dated snapshot* and § *Quote the routed price* explaining why the bare ID is not a floating alias and why the catalog headline inverted the decision; learning captured in `tasks/solutions/tooling/an-openrouter-model-id-is-a-dated-snapshot-not-a-floating-alias.md`.
- Completed: the live user config (`~/.pi/agent/settings.json`, `presets.json`, `AGENTS.md`) repointed to match, backed up as `*.bak-20261115-1017`. Recorded traffic (2 137 turns, 94.4% cache-reads) reprices at a 50% cost cut.
- Pending: `planner`/`oracle`/`critic` stay on `deepseek-v4-pro` (0423). `deepseek-v4-pro-0813` scores +45% on the coding index (38.7 → 56.1) but its routed cache-read is 5.6× dearer ($0.097 vs $0.01722), ~4× more per turn on a cache-heavy session — a deliberate trade left to the operator, documented in the alternatives table.
- Carry-forward: `deepseek-v4.1-pro` is announced but unreleased (named in benchmark configs 2026-11-01, no card, price or date); `deepseek-v5` is a 2027 Huawei-Ascend story. Re-check the pinned snapshot when either ships — the bare-ID trap means nothing will warn.

## Plan: Code-graph adoption, gated by a measured A/B
> Spec: specs/code-graph-adoption.md
- [x] Code-graph adoption, gated by a measured A/B <!-- task-id: plan.specs-code-graph-adoption-md --> ([#401](https://github.com/Joaovsales/jplugin-agentic-development/issues/401))

### Slice 1/9 — graphify install policy
- [x] graphify install policy — pin file, `graphifyy` name, interactive y/N offer, stock hook stripped, budgeted rules text, ledger created

> Handover: landed c6aebd3 and 998b58b — graphifyy 0.9.109 pin, person-only install offer, stock hook removal, budgeted rules, source-resolved sync pin and ledger; affected tests: 65 files, 6481 passed.
> Do not re-derive: pinned CLI has --version and hook-guard read/search; old 0.4.23 lacks --version; source notes live in sync Step 7. No paid runs or package installs.
> Surface: initial per-commit check clean; final joint-range check lists only slice 3 plus the required .claude-plugin/plugin.json release bump to 1.8.10.


### Slice 2/9 — graph status reporting
- [x] graph status reporting — `AGENTS.md` § Code Graph matches the tree; the banner prints one line per broken state

> Handover: landed cd372bc and 0f31434 — bounded health/version probes, graph parsing, HEAD/tracked-code freshness, truthful repository description and copied-hook pin contract; affected tests before the copy repair: 67 files, 6522 passed.
> Do not re-derive: the pin resolves from the template root or adjacent graphify.pin; absent/empty pin is broken, never silently healthy. Slice 6 must provision that adjacent pin. CLI probes are bounded by 5 seconds; failures exit 0.
> Surface: check against 1167cf2 clean; copy-repair changes remain in the same surface; targeted session-start test 209 passed.


> [AMBIGUITY] The copied Codex banner needs the canonical pin before the installer surface is reached in slice 6 | options: A) add an adjacent-pin contract now and provision it in slice 6 B) expand Phase A into the Codex installer | picked: A | reason: explicit missing-resource reporting removes the silent failure while preserving the declared slice surfaces.

### Slice 3/9 — code-graph grader
- [x] code-graph grader — `grade-code-graph.py` with tool classification, paired means and the six-rule verdict

> Handover: landed 68ed02b and 506c1eb — shared-parser grader, metadata contract, paired means, six frozen rules, exact N=3 and shell invocation classification; affected tests: 65 files, 6481 passed.
> Do not re-derive: metadata.json records kind, integer seed, completed/errored status and cost_usd; retries stay outside run-*; parent plus delegated tokens count. Availability probes do not count as adoption. Classification tests use public CLI transcript fixtures, not private helper imports.
> Surface: initial per-commit check clean; final joint-range check lists only slice 1 plus the required plugin manifest release bump.


### Slice 4/9 — localization suite
- [x] localization suite — the runner spike in the suite README, seeded fixtures, 10+ cases, the arm-D stub, graders, rubric, one smoke run

> Handover: landed da5bb18 — ten seeded mixed-language cases, 150+ files/20000+ lines each, deterministic graders and four degraded modes; affected tests: 67 files, 6522 passed.
> Do not re-derive: sandbox probe succeeded on Linux/Claude Code 2.1.325; C is excluded because Serena in the runner workspace remains unproven. Paid smoke is deferred until the protocol is committed and PR 1 merged; installed graphify 0.4.23 fails the 0.9.109 runtime prerequisite without an agent upgrade.
> Surface: check against cd372bc clean. Suite tests enumerate public case manifests with independent expected targets, not the generator private dictionary.

> [AMBIGUITY] Slice 4 requests a paid smoke run before slice 8 commits the protocol | options: A) defer the paid smoke until the protocol is committed B) run the smoke before protocol freeze | picked: A | reason: AC4 requires a committed protocol before every paid run.

### Slice 5/9 — routing rule and hint hook
- [x] routing rule and hint hook — `code-navigation.md` with the ladder and fallback contract; a fail-open, working-tree-aware hint registered in the plugin

> Handover: landed c2c4826 — routing ladder, strict navigation fallback and file-only PreToolUse hints; affected tests:34 files,3489 assertions passed.
> Do not re-derive: hook output is one Claude-style PreToolUse JSON context line, only for normalized Grep/Glob. It never executes graphify. Codex must translate native search events, preserve this shell hook and provide its installed package reference; the adjacent banner pin also remains a slice6 obligation.
> Surface: initial check against c7360e4 clean. Parent integration additionally updated tests/test-hooks-json.sh for the fourth event and release metadata1.8.11.

> [AMBIGUITY] AC7 asks a file-only hook to detect a CLI hang without executing the CLI | options: A) keep file-only hints and prove the hook never waits for the hanging stub B) add a CLI health probe to every hint | picked: A | reason: the explicit no-CLI hook contract preserves bounded overhead and leaves CLI health to the banner and navigation fallback.

### Slice 6/9 — Codex hint adapter
- [x] Codex hint adapter — a probe of Codex PreToolUse support; the adapter registered only when it is supported

> Handover: landed 66f597d — schema-gated idempotent native Bash search adapter, context-only output, unsupported cleanup, copied banner pin and shared resources; affected55files/5331assertions green.
> Do not re-derive: codex-cli0.166.0 schema exposes preToolUse and typed matcher; native rg/grep/find normalize to shared Grep/Glob. Unsupported reruns retire only the installed Python callback and preserve personal hooks/path mentions. No global user configuration was changed.
> Surface: source check against f2bec3f clean; targeted 59 assertions passed.
> Open: no-go results retain only the independent adjacent-pin copy; public installer fresh/stale-pin regressions are 54 passed, 0 failed. Adapter and hint wiring stay unmerged.


### Slice 7/9 — skill wiring
- [x] skill wiring — one routing step with the `Grep` fallback in each of the `/how` explorer, `/debug`, `/plan` and `/quality-gate`; a bounded graph refresh at `/build` handover

> Handover: landed 1655f58 plus same-surface prose-budget repair — routing at four requested stages and guarded120-second handover refresh; affected55files/5331assertions green.
> Do not re-derive: project reference then plugin package fallback; missing capability/reference uses Grep; quality review confirms graph negatives with Grep. Build failure emits one fourth-line warning instead of Open; graph refresh skipped when no graph exists.
> Surface: source check against 66f597d clean; build remains 600 lines and all workflow pins pass; extracted snippet covers five stub states.


### Slice 8/9 — eval run and verdict
- [x] eval run and verdict — frozen protocol committed first; A/B/D at N=3, C excluded by spike; 90 complete selected runs graded; results.md records the measured no-go and harness scope

> Handover: landed registered A/B/D cohort: 90 completed selected runs, 91 paid attempts including the preserved original smoke; Verdict: no-go — rules 2, 4 and 6. Selected nominal $12.45952240; total nominal $12.60879440; accounted upper $20.58969660. Results and evidence index: tasks/eval-results/code-graph/2026-11-16/.
> Do not re-derive: all outcomes were 100%, B localization median tokens were 1.230145× A with 0/21 graph adoption, D tokens 1.270499× A. No rule-only retry applies. Keep protocol/manifest/prior attempts frozen; no further paid run is authorized by this result.
> Surface: slice worker edited only tasks/eval-results/code-graph/** and tasks/code-graph-run.md. Unchanged grader exited 0 with 90 complete inputs, rules 1/3/5 pass and 2/4/6 fail; each verdict input has a run-directory hash receipt.


### Slice 9/9 — outcome
- [x] outcome — go: PR 2 merged, downstream `/sync` PRs opened, Codex replication backlogged; no-go: PR 2 closed and PR 3 merged; the ledger reaches a terminal state

> Handover: landed no-go — treatment PR420 closed unmerged; results PR421 merged at c505dfa with valid GO edbae8e0, full98files/8246assertions and green Ubuntu CI43804890181. Optional wording, numerical/decoder learnings and independent pin transport are recorded; ledger ends NO-GO-RECORDED.
> Do not re-derive: all90selectedruns completed; failed smoke/retry preserved in91attempts, nominal$12.60879440/accounted$20.58969660. No rule-only retry, treatment promotion or downstream sync applies. Frozen protocol, manifests, source IDs and prior evidence stay unchanged.
> Surface: slice9 worker edited only AGENTS.md, tasks/solutions/**/code-graph-*.md and tasks/code-graph-run.md; pin-only carry-forward stayed within slice6 installer/test Surface. Parent-only todo/checkpoint/receipt bookkeeping is separate. Required affected command: env -u TASK_REGISTRY_TRUSTED_CONFIG bash tests/run.sh </dev/null (98files/8246assertions, exit0).

## Session Summary — [2026-11-16] [4883c06..0ac317a]
- Completed: frozen cohort and literal no-go report; treatmentPR420 closed unmerged; optional graph wording; numerical/root-cause learnings; independent adjacent-pin delivery and real CLI fresh/stale/idempotence walkthrough.
- Pending: actual results release quality receipt, full suite, LinuxCI and merge; terminal ledger follows its verified merge.
- Carry-forward: nominal$12.60879440, accounted upper$20.58969660, no extra paid runs, no optional treatment hook or skill wiring in this branch.

## Session Summary — [2026-11-16] [2532e56..c505dfa]
- Completed: closed the nine-slice code-graph plan and persisted the verified no-go terminal ledger with retained evidence and handovers.
- Pending: final post-outcome bookkeeping publication only; product behavior and measured evidence are unchanged.
- Carry-forward: no additional paid runs, no treatment promotion, no downstream sync; follow the terminal ledger.

## Session Summary — [2026-11-16] [c7360e4..ed4b671]
- Completed: #409 #410 #411 #419 #424 #425 #426 #427 #430 #432 merged; issues #358 #391 #400 #402 #403 #404 #405 #406 #407 #408 #412 closed; debt ledger reconciled with no per-commit issues filed; six learnings written.
- Pending: #417 (refs only, via #419), #381 (todo.md index conflicts).
- Carry-forward: install.sh `cp -r` leaves the pre-#430 copy at ~/.agents/skills/build/references/ on installed machines. Local reviewer personas stay off (eval no-go).
## Session Summary — [2026-11-13] [317a717..5ef58e1]
- Completed: #192 — `select` holds back a task whose `depends-on:` blocker is open or unresolvable, and a task whose prose names an open dependency, and reports each. Tests in `tests/test-routine-selectors.sh` (local provider plus the PKB #91 GitHub-mock fixture). Receipt a1b3c731 GO.
- Pending: the six GitHub-mock #192 assertions are XFAIL on Windows (#129). Linux CI is their authority.
- Carry-forward: native `blockedBy` (#97) should feed `Task.depends_on` so `select_candidates` applies the same rule. `claim` does not re-check blockers for a human-named issue. `/memory-maintain` is still overdue (not run in this side session).

## Session Summary — [2026-11-13] [317a717..4ddd067]
- Completed: #234 — closure.py phase `ci` accepts `mergeable: conflicting` (→ merge-base, bound by conflict_rounds; a resolved merge returns to receipt) and `mergeable: unknown` (→ mark-draft); conflict rows require `base`; watch-ci re-reads mergeability before any non-fail result.
- Pending: none.
- Carry-forward: `gh_pr.py mergeable` falls back to the base name "the base branch" when the base ref is missing, which the new `base` guard still accepts (pre-existing, gh_pr.py).

- [ ] task-registry claim is check-then-act: two routine runs can both claim one issue <!-- task-id: find-implicit-state-machines.agents-skills-task-registry-scripts-task-registry-py.task-registry-claim-is-check-then-act-two-routine-runs-can-both-claim-one-issue --> — Implicit state machine 'Routine issue claim', hidden transition claimed -> claimed by two runs. `claim` reads the issue… ([#413](https://github.com/Joaovsales/jplugin-agentic-development/issues/413))
- [ ] Routine claim label is never released: a dead run or a hold-only re-triage strands the issue <!-- task-id: find-implicit-state-machines.agents-skills-task-registry-scripts-registry-routines-py.routine-claim-label-is-never-released-a-dead-run-or-a-hold-only-re-triage-strands-the-issue --> — Implicit state machine 'Routine issue claim', hidden transitions claimed -> orphaned claim and escalated -> orphaned cl… ([#414](https://github.com/Joaovsales/jplugin-agentic-development/issues/414))
- [x] cached-suite.sh: two runs reclaiming one stale lock can both take it <!-- task-id: find-implicit-state-machines.agents-skills-build-scripts-cached-suite-sh.cached-suite-sh-two-runs-reclaiming-one-stale-lock-can-both-take-it --> — Implicit state machine 'Cached-suite lock' (free / claimed / held / stale), hidden transitions claimed -> free and held… ([#415](https://github.com/Joaovsales/jplugin-agentic-development/issues/415))
  - Fixed by removing the guess, not by supervising it: the claim stays the atomic `mkdir` directory, and `take_lock` no longer reclaims anything. Every claim refusal starts with `cached-suite: a suite is already running` — the line `slice_outcome.py` reads as "nothing ran", so a build checkpoint records NOT_VERIFIED rather than a failed verification — with the detail below it: a live claim (a positive pid that is still running) asks the caller to wait and never invites cleanup; an abandoned claim (owner gone, owner record without a positive pid, no owner line yet, or not a directory) prints its exact path as data, the recovery conditions — pause new starts in every worktree sharing the clone, confirm every suite process has stopped, keep them paused until the claim is gone — and one quoted `rm -rf`. A `mkdir` that failed while nothing is on the path cannot be told apart from a holder that released normally, so it is a refusal too (exit 3) with the mkdir diagnostic and no cleanup command; only early setup errors stay exit 2. Cleanup still removes only the claim the invocation created. `tests/test-cached-suite.sh` drives live contention (a background suite confirmed running), a live claim held by the fixture itself, two runs in turn, simultaneous acquisition judged on the guarantee (gated starts, recorded intervals, no overlap), dead/ownerless/aged/pid-0/unreadable/non-directory and dangling claims left intact, the quoted single-operand rendering in a checkout whose path holds a space, owner-only cleanup and the cache behavior; `tests/test-slice-outcome.sh` drives a real abandoned claim through the build checkpoint and the contrast with a command that really exits 3.

## Session Summary — [2026-11-15] [42eb935..42eb935]

- Completed: `/find-implicit-state-machines` skill — SKILL.md (Phases 1–4), `scripts/state_machines.py` (`scan` / `check` / `tla`), `references/signals.md`, `references/formal-bridge.md`; `tests/test-find-implicit-state-machines.sh` (43 assertions) with fixtures; README skills table regenerated.
- Completed: self-scan validation in `.jplugin/state-machines/findings.json` — 3 machines (routine issue claim, cached-suite lock, session-viz phase), 2 dismissed; the cached-suite skeleton was checked with TLC 1.5.7 and reports the hidden path.
- Completed: the hidden transitions were filed, not fixed (the skill is read-only): #413 claim check-then-act race, #414 claim label never released, #415 cached-suite stale-lock reclaim race.
- Completed: reworded a prose `->` in the closed #372 row (line 2800) that made every `task-registry upsert` refuse the index.
- Pending: #413, #414, #415 (labelled `bug`, so the fix routine can pick them up). #415 is suspected from reading the code and a model, not yet reproduced against the real script.
- Carry-forward: TLA+ tools ≥ 1.6 need Java 11+; this machine has Java 8, so Phase 4 checks here use tla2tools v1.5.7.

## Session Summary — [2026-11-17] [aac81ca..02b4c48]

- Completed:
  - #389: the publisher path; legacy route-lane rows are skipped only between
    ordered, paired markers; the `/memory-maintain` migration step.
  - #202: the tidy check list.
  - #371: the Pi per-call exception.
  - #203: the bump-helper and Pi-drift host fixes, and #434's XFAIL rows
    removed.
  - Plugin version 1.8.19.
- Pending: none in this PR.
- Carry-forward:
  - The stale "Nine checks" in `tidy/SKILL.md:3`, `make-it-simpler/SKILL.md:125`
    and `make-it-simpler/references/lens.md:62`.
  - `/build` pre-flight counts rows in un-migrated legacy blocks.
  - Four test-review NITPICKs: no two-block fixture; a narrow count-word
    pattern; non-overlapping 12b windows; no `packages` fixture without
    `pi-subagents`.
  - The code-graph timing bounds in `test-session-start.sh` fail on a loaded
    Windows host.

## Plan: slice-three-outcomes
> Spec: specs/slice-three-outcomes.md
> Issue: #441

### Slice 1/2 — Slice outcome at Slice Close
- [x] Slice outcome at Slice Close — slice_outcome.py derives the three outcomes from the orchestrator's own run; Slice Close closes only on SUCCEEDED and writes > Outcome:

> Handover: landed 887e959..8eab3ec — `.agents/skills/build/scripts/slice_outcome.py` derives agent_result / verification_result / slice_result; `/build` § Slice Close runs it, closes only on exit 0 and writes `> Outcome:`; Phase 6 lists one outcome per slice; the PR Handovers section carries `> Outcome:`.
> Do not re-derive: the outcome line's `key=value` names (`agent_result`, `verification_result`, `slice_result`) and labels (`SUCCEEDED`, `VERIFICATION_FAILED`, `AGENT_FAILED`, `NOT_VERIFIED`, `AGENT_UNKNOWN`) are the contract #442/#445 read; exit 3 means Unknown; `build/SKILL.md` is at its 600-line cap.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared specs/slice-three-outcomes.md, specs/slice-three-outcomes.plan.html, tasks/todo.md — plan artifacts committed with the slice (`slice.py check --slice 1 --base 887e959`).

### Slice 2/2 — Not checked is never clean
- [x] Not checked is never clean — the receipt requires a reason on a lost review and prints not checked; /verify-evidence and /quality-gate state the wording rule

> Handover: landed 8eab3ec..51ad7ae — `receipt.py write` refuses `lost` without a non-empty `reason`; `write` and `check` print `receipt: not checked phase <n> <lens> — <reason>` per lost entry; `/verify-evidence` and `/quality-gate` state the `not checked: <check> — <reason>` rule.
> Do not re-derive: the verdict rule is unchanged (`lost` is disclosed, not weighed — #429 owns receipt soundness); a stored receipt with a reason-less `lost` still verifies and reads `no reason recorded`; editing `receipt.py` changes the policy hash, so earlier receipts go `stale policy-changed`.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none (`slice.py check --slice 2 --base 8eab3ec` exit 0).

## Session Summary — [2026-11-18] [887e959..42e41a1]

- Completed:
  - #441 slices 1 and 2: three outcomes at Slice Close; a lost review carries a
    reason and prints `not checked`.
  - Plugin version 1.8.20.
- Pending: none in this PR.
- Carry-forward:
  - #439: the gate-integrity check joins `verification_result` as a second
    input when it lands (spec D3).
  - #442 / #445 read the `> Outcome:` `key=value` fields named in
    `specs/slice-three-outcomes.md` § Outputs.

## Session Summary — [2026-11-18] [7da69f9..ddd3676] — closure repair 1

- Completed: PR #448 independent-review fixes — a delta receipt discloses lost reviews inherited from its parent chain (MUST-FIX); the slice outcome starts a fresh line and the last `slice-outcome: agent_result=` line is authoritative; undecodable stderr no longer loses the outcome.
- Pending: none in this PR.
- Carry-forward: field names and labels unchanged for the stacked #442 PR.

## Session Summary — [2026-11-19] [875778f..875778f] — closure repair 2

- Completed: PR #448's residual output-boundary fixes; the diagnostic precedes the final summary, and an explicit newline follows both raw replayed streams.
- Verification: six new assertions fail before the fix; all 46 slice-outcome assertions pass after it. Affected/full-suite results and the refreshed receipt are recorded in PR #448's Review fixes section.
- Carry-forward: field names and labels remain unchanged for stacked #442; the fix is included in this wrap-up commit, with no earlier implementation commit in this session.

## Plan: run-ledger
> Spec: specs/run-ledger.md
> Issue: #442

### Slice 1/2 — Run ledger script
- [x] Run ledger script — run_ledger.py records runs, decides human results, finds a branch's last run and prints the derived totals
- [x] TDD: tests/test-run-ledger.sh § stats — first_pass_rate, attempts_per_merged_pr and cost_per_merged_pr come from the records; removing one changes the report -> run_ledger.py stats (AC1)
- [x] TDD: tests/test-run-ledger.sh § idempotent — the same record call twice leaves the file byte-identical and every count unchanged -> run_ledger.py record (AC2)
- [x] TDD: tests/test-run-ledger.sh § human decision — merged/closed are final; a later record keeps them; record has no human option -> run_ledger.py decide (AC3)
- [x] TDD: tests/test-run-ledger.sh § unknown — missing tokens and cost store "unknown" and stats prints unknown with a count -> run_ledger.py (AC4)

> Handover: landed 7da69f9..49f0a1f — `.agents/skills/build/scripts/run_ledger.py` (`record`, `decide`, `last`, `stats`) writes `tasks/runs/<run-id>.json` under schema `run-ledger/1`; `tests/test-run-ledger.sh` pins AC1–AC4.
> Do not re-derive: the default run id is `<branch slug>-<base[:12]>`; `--slice` takes `<id> attempts=<n>` plus the `> Outcome:` line verbatim and checks it against `slice_outcome.derive`; `record` has no human-result option; `stats` lines start `run-ledger:`.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared specs/run-ledger.md, specs/run-ledger.plan.html, tasks/todo.md — plan artifacts committed with the slice (`slice.py check --slice 1 --base 7da69f9`).

### Slice 2/2 — Runs record themselves
- [x] Runs record themselves — /build Phase 6 records the run; /receive-review records a rework with its parent; the reference names every caller
- [x] TDD: tests/test-doc-conventions.sh § run ledger — Phase 6 calls run_ledger.py record; /receive-review decides changes_requested and records --parent; the reference names the merger's decide -> wiring (AC5)

> Handover: landed 49f0a1f..63f1ed4 — `/build` Phase 6 step 5 records the run; `/receive-review` § *Record the rework run* decides the parent `changes_requested` and records `--parent`; `.agents/skills/build/references/run-ledger.md` names every caller, the merger's `decide` included; `tests/test-doc-conventions.sh` § run ledger pins AC5.
> Do not re-derive: a skill naming another skill's reference uses the full `.agents/skills/<skill>/references/…` path (test-skill-references RefInt); merged #448 fixes at 875778f change no field or label `run_ledger.py` reads.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared tasks/todo.md (the plan block) plus the eight #448 files the merge a049285 brought in (`slice.py check --slice 2 --base 49f0a1f`); no slice-2 edit outside its Surface.

## Session Summary — [2026-11-19] [7da69f9..81fb364]

- Completed: #442 run ledger — `run_ledger.py` (`record`, `decide`, `last`, `stats`) writes one `tasks/runs/<run-id>.json` per run; `/build` Phase 6, `/receive-review` and `references/run-ledger.md` name every caller; quality-gate fix for a crashed write's temp file; plugin 1.8.21.
- Pending: none in this PR.
- Carry-forward: nobody records `merged` automatically yet (spec D7, R1); `stats` shows undecided PRs as `open`. Stacked on #448 — merge #448 first.
- [ ] Record merged/closed in the run ledger automatically when a PR is merged or closed <!-- task-id: run-ledger-merge-decision.specs-run-ledger-md --> — From #442 (PR #456), spec Decision D7 and Risk R1: run_ledger.py decide is the only writer of a run's human result, and… ([#457](https://github.com/Joaovsales/jplugin-agentic-development/issues/457))

## Session Summary — [2026-11-19] [8b6b806..8b6b806]

- Completed: PR #456 review fixes — serialized ledger transactions, validated persisted decisions and telemetry, and made receive-review distinguish absence from ledger failures; deterministic two-process and executable caller regressions pass.
- Verification: affected tests — all 58 files, 5807 assertions; full suite — all 101 files, 8641 assertions, 0 failures; quality receipt `4a792b03` is GO (independent test review unavailable under this dispatch).
- Pending: none in this review round.
- Carry-forward: the spec's timestamp tie-break and automatic merge/close observation (#457) remain unchanged; Windows runtime and live agent wiring were not checked in this worker task.

## Plan: parallel-candidates
> Spec: specs/parallel-candidates.md
> Issue: #445

### Slice 1/2 — Candidate ranker
- [x] Candidate ranker — candidates.py opens, ranks and discards candidate worktrees; run_ledger.add_candidates records the ranking
- [x] TDD: tests/test-candidates.sh § deterministic — the same measurements in any order rank the same; two rank runs over identical worktrees print identical lines -> candidates.py rank (AC1)
- [x] TDD: tests/test-candidates.sh § eligibility — a failed or unknown check is never selected even with the smallest diff; no eligible candidate exits 1 and changes nothing -> candidates.py rank (AC2)
- [x] TDD: tests/test-candidates.sh § cleanup — worktrees are removed on success, on no winner, on SIGTERM mid-verification, and by discard -> candidates.py (AC3)
- [x] TDD: tests/test-candidates.sh § ledger — the run record holds one entry per candidate with rank, selected, outcomes, measurements and reason -> run_ledger.add_candidates (AC4)

> Handover: landed 288ccec..8258176 — `.agents/skills/build/scripts/candidates.py` (`open`, `rank`, `discard`) and `run_ledger.add_candidates`; `tests/test-candidates.sh` pins AC1–AC4 (37 assertions).
> Do not re-derive: worktrees live at `<toplevel>/../<repo>-slice-<n>-c<k>`, detached, made by `bootstrap-worktree.sh --detach-head`; each candidate's git dir holds `jplugin-candidate.json` (base commit, bootstrap-copied paths unstaged before measuring); `rank` prints `candidates: c<k> rank=… selected|discarded …` then `candidates: applied c<k>`; the ledger field is `candidates.<slice>` in the `run-ledger/1` record.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none (`slice.py check --slice 1 --base 288ccec`)

### Slice 2/2 — Build runs candidates
- [x] Build runs candidates — /build names the opt-in and the flow; the references document the commands and the ledger field
- [x] TDD: tests/test-doc-conventions.sh § candidates — /build names `> Candidates:`, open, rank and discard; references/candidates.md and run-ledger.md document the commands and the candidates field -> wiring (AC5)

> Handover: landed 8258176..0c39b79 — `/build` Phase 1 names `> Candidates: <N>` and the `open` → dispatch → `rank` / `discard` flow; `.agents/skills/build/references/candidates.md` documents the commands and exits; `references/run-ledger.md` § *Candidates* documents the field; `tests/test-doc-conventions.sh` § candidates pins AC5.
> Do not re-derive: build/SKILL.md stays at exactly 600 lines — the paragraph was reflowed, not grown; a `> Candidates:` line under a slice heading leaves `slice.py ready` and `link` unchanged (checked on a scratch copy).
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared tasks/todo.md — the plan block's slice-1 handover (`slice.py check --slice 2 --base 8258176`)

## Session Summary — [2026-11-19] [8b6b806..fb663f6]

- Completed: #445 parallel candidates — `candidates.py` (`open`, `rank`, `discard`) builds an opted-in slice N ways in detached worktrees, ranks by eligibility, checks passed, diff lines, outside-Surface paths and candidate number, applies the winner, records every candidate in the run ledger and removes every worktree, cancellation included; `/build` and the references name the flow.
- Pending: none in this PR.
- Carry-forward: stacked on #456 (→ #448) — merge those first; the plugin version was not bumped (the guard compares against master at 1.8.19) and needs a bump once #456 lands at 1.8.21.

## Session Summary — [2026-11-19] [46326c8..46326c8] — #456 review fixes merged

- Completed: merged `origin/Joaovsales/esf-442-run-ledger` (e468d95); `run_ledger.add_candidates` now runs under `run_lock` and `load_record`'s validation, `load_record` refuses a non-object `candidates` field, and `candidates.py` uses the public `run_id_arg`/`sha_arg` instead of the private `_run_id`/`_sha`.
- Pending: none in this PR.
- Carry-forward: plugin version bump on top of #456's 1.8.21 when the stack lands, if the guard requires it.

## Session Summary — [2026-11-19] [a09aaae..a09aaae] — PR #458 review fixes

- Completed: independent review of #458 (CHANGES-REQUIRED) — `_verify` trusts the outcome only when the wrapper's exit status, the supplied agent claim and `derive` agree; `open` is a transaction (targets owned before bootstrap, TERM/HUP/INT around the whole call, the bootstrap's process group settled before its worktree is removed, an existing path refused and kept); removal goes through git only and reports a kept (locked) candidate with exit 1; concurrent `add_candidates` writers and a `decide` during a candidate write are pinned.
- Pending: none in this PR.
- Carry-forward: plugin version bump on top of #456's 1.8.21 when the stack lands, if the guard requires it.

## Session Summary — [2026-11-19] [a62d4b3..a62d4b3] — PR #458 re-review fixes

- Completed: re-review N1 — `_bootstrap` enters its settling `try` before the signal unmask, so a cancellation pending at the unmask still settles the just-started bootstrap; N2 — `_settle` TERMs the bootstrap's whole process group, waits up to `SETTLE_SECONDS` (2 s), then always KILLs the group, so a TERM-ignoring hook cannot recreate a removed candidate.
- Pending: none in this PR.
- Carry-forward: plugin version bump on top of #456's 1.8.21 when the stack lands, if the guard requires it.

## Plan: Gate integrity
> Spec: specs/gate-integrity.md
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/439

### Slice 1/3 — Content-hash tamper check
- [x] Content-hash tamper check — The script resolves the protected set, hashes each candidate against its base blob and classifies changes against the Surface
> Handover: landed 3c962ca..9b3651a — `gate-integrity.py --base <rev> [--spec [--slice]]` hashes every protected candidate (base `ls-tree` ∪ `ls-files -c -o --exclude-standard`) against its base blob; GATE_TAMPERED exits 1, GATE_CHANGED exits 0; 28/28 in tests/test-gate-integrity.sh
> Do not re-derive: `Report.add` counts every kind other than GATE_TAMPERED/NOT_CHECKED as a finding, so slice 2 only adds lines; `NotChecked` from `check()` already becomes `not checked —` exit 3 in `main`; `gi_repo` in the test builds the shared fixture (expected-failures row `tests/test-old.sh linux* old message`, `tests/test-a.sh` with two assert_eq lines)
> Surface: none (slice.py check --slice 1 --base 3c962ca); gate-integrity: clean

### Slice 2/3 — Weakening findings
- [x] Weakening findings — Added expected-failure rows, new skip markers, deleted assertions and the not-checked outcome
> Handover: landed 9b3651a..2ce9301 — EXPECTED_FAILURE_ADDED (multiset, reorder-proof), SKIP_ADDED and ASSERTION_DELETED (an assertion line whose count dropped) for test files present at the base, NOT_CHECKED per file and `not checked — base <rev> does not resolve to a commit`; 59/59, affected 31 files green
> Do not re-derive: SKIP_ADDED/ASSERTION_DELETED are regex candidates — dogfooding on 9b3651a flagged the marker strings inside this test's printf fixtures, so /quality-gate must verify each before it is a finding (spec Decision 5); exit precedence is tampered 1 > not checked 3 > 0
> Surface: none (slice.py check --slice 2 --base 9b3651a); gate-integrity: findings (7), all SKIP_ADDED test data in tests/test-gate-integrity.sh plus its one real `skip` for the chmod case

### Slice 3/3 — Skill wiring
- [x] Skill wiring — `/build` Slice Close stops on `GATE_TAMPERED`, `/quality-gate` Phase 0 maps results to findings, `AGENTS.md` declares this repository's runners
> Handover: landed 2ce9301..f538420 — `/build` § Slice Close runs `gate-integrity.py --base <sha> --spec <spec> --slice <n>` after `slice.py check` and stops on exit 1; `/quality-gate` § Phase 0 maps each result line to a four-axis finding; `AGENTS.md` declares `Protected paths: tests/run.sh tests/affected.sh tests/lib.sh`; doc-conventions 959/959
> Do not re-derive: spec Decision 5 was refined in this slice (SKIP_ADDED/ASSERTION_DELETED start at confidence 50 and need one verification read); the version guard needs `scripts/bump-plugin-version.sh` (1.8.20) before push
> Surface: undeclared specs/gate-integrity.md (Decision 5 reconciliation), tasks/todo.md (bookkeeping) (slice.py check --slice 3 --base 2ce9301); gate-integrity: clean

## Session Summary — 2026-11-18 [887e959..61af185]
- Completed: #439 gate integrity in three slices. `gate-integrity.py` does a
  content-hash tamper check and reports weakening findings. `/build` Slice
  Close and `/quality-gate` Phase 0 run it, and `AGENTS.md` declares the
  protected runners. A symlink false positive was fixed during the quality gate.
- Pending: none in this PR.
- Carry-forward: two NITPICKs in `gate-integrity.py` — `rev-parse` has no
  `--end-of-options`, and one symlink hash failure aborts the whole run. The
  test-engineer adequacy review did not run (lost in an Orca worker with no
  sub-agent tool).

## Session Summary — 2026-11-19 [a131d30..128ad38]
- Completed: PR #447 review fixes for #439: retain historical gate policy,
  hash raw bytes, inspect symlink referents, classify unreadable policy as
  not checked, and compare slices against per-dispatch snapshots. Both
  revision-option and partial-symlink-error nits are covered by regressions.
- Validation: gate integrity 113 assertions and 95% statement coverage;
  affected tests all 56 files, 5708 assertions; full suite all 100 files,
  8614 assertions. Quality receipt GO 59a9ce80, policy qg1-a6dee920.
- Pending: none of the independent review findings remain open.
- Carry-forward: review phases ran inline; the separate test-engineer review
  was recorded lost because this task explicitly prohibited helper agents.

## Session Summary — 2026-11-19 [c364ffb..f3c4ce8]
- Completed: PR #447 re-review fixes N1–N3: shared bounded link resolution
  retains historical AGENTS policy; baseline patterns preserve Surface
  precision; snapshots retain recorded gitlink IDs, including deinitialized
  submodules, while refusing unsupported filesystem entries.
- Validation: red regressions 121 passed/15 failed before the fixes; green
  gate tests 138 assertions, 96% scanner statement coverage; affected tests
  all 56 files/5733 assertions; full suite all 100 files/8639 assertions.
  Quality receipt GO b837af41, policy qg1-a6dee920.
- Pending: none of the three re-review findings remain open.
- Carry-forward: reviews ran inline; phase 5's separate test-engineer review
  is recorded lost because this task explicitly prohibited helper agents.

## Plan: blocked-exit
> Spec: specs/blocked-exit.md
> Issue: #440

### Slice 1/2 — ready-skips-blocked
- [x] ready-skips-blocked — `slice.py ready` names blocked slices and the slices waiting on them instead of listing them ready
> Handover: landed 887e959..ffe6439 — `PlanBlock.blocked_slices(done)` reads `> Blocked:` per slice span (fences blanked, `[x]` ignored); `cmd_ready` prints `blocked: <n> <name>` and `waits: <n> <name> on blocked <m>` after the ready set and keeps both out of it
> Do not re-derive: the span walk is the shared `PlanBlock._slice_lines` (stops at the next `##`), also used by `tdd_surface_problems`; a waiting slice names the lowest-numbered blocked slice its chain reaches
> Surface: none

### Slice 2/2 — build-blocked-exit
- [x] build-blocked-exit — `/build`'s dispatch contract carries the `[BLOCKED]` exit, persists it, stops retrying and reports it in Phase 6
> Handover: landed ffe6439..4ed289a — `harness-dispatch.md` § *Blocked exit* defines the line; `build/SKILL.md` carries it in the delegation list, persists it as `> Blocked:`, stops the slice, marks its ACs `⛔` in Phase 4 and reports `Blocked slices:` under `Ambiguities:` in Phase 6
> Do not re-derive: `build/SKILL.md` is at 597 of its 600-line budget; the line format lives only in `harness-dispatch.md`
> Surface: none

## Session Summary — 2026-11-18 [887e959..9335e0e]
- Completed: #440 blocked exit — `slice.py ready` names `blocked:` / `waits:` slices; `/build` carries the `[BLOCKED]` dispatch exit, persists `> Blocked:`, never retries the slice, reports `Blocked slices:` in Phase 6.
- Pending: none.
- Carry-forward: Helix's blocked state is out of scope (spec Decision 5) — a later Helix reader consumes the `> Blocked:` line.

## Session Summary — [2026-11-19] [805dc2c..0c394e9]
- Completed: PR #455 review fixes for #440 — partial-build validation, blocked AC classification before e2e, implicit blocked-state persistence and malformed-marker refusal, with failing-first regressions; all 99 full-suite files passed.
- Pending: none from the three review findings.
- Carry-forward: no live agent-driven blocked build was run; phase flow is checked as a prose contract. Existing cycle validation, historical fingerprint warnings and unrelated AirLLM debt are unchanged.

## Plan: Variant-lift holdout and two-baseline promotion
> Spec: specs/eval-holdout.md
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/443

### Slice 1/1 — variant-lift holdout
- [x] variant-lift holdout — `variant-holdout.py` split and verdict, and § Mode B steps that use them

> Handover: `variant-holdout.py` (split / verdict, refusals exit 2 through `read_transcript.run`) and § Mode B steps 2–5 landed in c38c166; `bash tests/test-eval-variant-holdout.sh` 40 passed, 0 failed. Surface check: only the three Surface files changed. No later slice.

## Session Summary — 2026-11-18 [887e959..c38c166]
- Completed: #443 — `variant-holdout.py` split/verdict and § Mode B steps (slice 1/1); plugin 1.8.20.
- Pending: none in this PR.
- Carry-forward:
  - The quality gate's test-engineer review was lost in this worker session.

## Session Summary — [2026-11-19] [5668a31..5668a31]
- Completed: PR #449 review fixes — `verdict` bound to a `split --manifest` (growth and deletion refuse, AC6); unequal-run-count weighting fixture (AC7); learning corrected.
- Pending: none in this PR.
- Carry-forward: the manifest is a file the author keeps; nothing outside the run pins it before tuning.


## Session Summary — [2026-11-19] [b11feb3..b11feb3]
- Completed: PR #449 remaining MUST-FIX — required externally retained `--expect` fingerprint; regenerated, replaced and unlink-and-regenerated manifests refuse; original manifests verify; 72 CLI assertions and a seven-failure guard mutation.
- Pending: none in the requested implementation; final release verification is recorded in the PR.
- Carry-forward: the orchestrator must retain the original fingerprint honestly outside the tuning loop; rewriting its own recorded anchor is outside the agreed boundary. No paid evaluation or live candidate spawning was performed.

## Plan: Unattended scan
> Spec: specs/unattended-scan.md
> Issue: #444

### Slice 1/2 — Scanner and ruleset
- [x] Scanner and ruleset — The stdlib scanner, the built-in rules with fixtures and gaps, the add-only project merge
> Handover: landed 2adb4c1 — `unattended_scan.py scan|selftest` (exit 0/1/2), 20 built-in rules with fixtures and gaps; `tests/test-unattended-scan.sh` 84/84. The scanner resolves its base from origin/master|main|develop and runs from the repo root; `--transcript auto` reads `CLAUDE_CODE_SESSION_ID`, so a test must clear it.

### Slice 2/2 — Push gate wiring
- [x] Push gate wiring — The pre-push hook blocks an unattended push on a high hit; wrap-up files the finding
> Handover: the hook reads stdin once into `PUSH_REFS`, scans `routine/` refs and `UNATTENDED_SCAN=1` pushes before `SKIP_PREPUSH`, base = the remote sha when this clone holds it; wrap-up SKILL.md stays at its 300-line budget, the detail lives in routines.md § *Unattended scan*. `tests/test-pre-push-gate.sh` 96/96; affected 40/40 files green.

## Session Summary — [2026-11-18] [887e959..6ffdc4f]

- Completed:
  - #444: the unattended scan; slices 1/2 and 2/2 of `## Plan: Unattended scan`.
- Pending: none in this PR.
- Carry-forward:
  - `/yolo` and `/auto-push` do not yet export `UNATTENDED_SCAN=1` themselves;
    they reach the scan through `/wrap-up-session`'s unattended push.
  - The Phase 5.1 test-engineer review was lost (no Agent tool in the worker).

## Session Summary — [2026-11-19] [295bd59..295bd59]

- Completed:
  - PR #450 / #444: all six independent review fixes, preserving the prior worker's fixtures; trusted scanner snapshots, binary and hunk framing, multiline pipelines, quoted reconnaissance and separate transcript coverage.
  - Real scratch push and local refusal-to-registry walkthroughs; corrected one-line evidence arguments in the wrap-up recipe.
- Carry-forward:
  - #452: the existing pre-push force guard remains outside this PR.
  - Initial unattended-scan bootstrap requires scanner/rules in the trusted remote baseline.
  - Phase 4 review was inline; phase 5 test-engineer review was lost because this worker dispatch prohibits helpers.

## Session Summary — [2026-11-19] [c5bc4c6..c5bc4c6]

- Completed:
  - PR #450 / #444 N1: server-authoritative anchor for scanner/rules and diff range; no local-ref fallback; real installed-hook trust, lookup and object regressions.
- Carry-forward:
  - Installed .git/hooks/pre-push edits and --no-verify remain outside what a local hook can prevent.
  - #452 remains outside this PR; the separate test-engineer review is unavailable in this worker dispatch.

## Session Summary — [2026-11-19] [6ff10a3..6ff10a3]

- Completed:
  - PR #450 / #444 N2: fork-point range for new refs with policy still anchored to the server; four stale-base actual-push cases and both doc nits.
- Carry-forward:
  - #452 and the documented local-hook environment boundary remain outside this PR.
  - Separate test-engineer review is unavailable because this worker dispatch prohibits helpers.

## Plan: perf lane — Audit mode and Debug mode
> Spec: specs/perf-audit-and-debug.md
> Issue: #484

### Slice 1/7 — Noise control
- [x] Noise control — `measure.py run`, `summarize` and `compare` with the five-run floor and the noise-band verdict
> Handover: `measure.py` — `summary()` is the one JSON shape (`command, unit, runs, warmup, samples, min, median, max, spread, spread_pct`); `check_summary()` recomputes from samples and refuses mismatches; `MIN_RUNS = 5`. Reuse both from audit.py by import, never restate.
> Do not re-derive: mutation `after.median < baseline.median` fails 3 compare pins.

### Slice 2/7 — Waste scanner
- [x] Waste scanner — `scan.py` finds the planted N+1, await-in-loop and await waterfall in the Python and JavaScript fixture
> Handover: `scan.py` — Python via `ast` (`_LoopVisitor`, `_waterfalls_in`), JS via `_mask` + bracket-matched regions; output `{candidates:[{file,line,pattern,evidence,why}], skipped}`; `--format findings` prints confidence-50 four-axis lines. Fixture `tests/fixtures/perf/shop/` (`shop.py` runnable: `orders`, `orders-joined`, `dashboard`, `cart`) marks each planted line with a `# planted:` / `// planted:` comment the test reads.
> Do not re-derive: mutations (no masking; waterfall ignores dependencies, Python and JS) each fail 2–4 pins.

### Slice 3/7 — Audit report
- [x] Audit report — `audit.py validate`, `render` and `file` over the `perf-audit/1` schema
> Handover: `audit.py` imports `Refused`/`check_summary` from measure.py; `ranked()` = impact × confidence ÷ 100 ÷ effort, ties by gap then file:line; `file` shells to task-registry `upsert --derive-id perf --kind task --label performance --label now|next` (dry run unless `--apply`), `--repo` is both the registry root and the tree file:line is checked against. Fixture `tests/fixtures/perf/audit/shop-audit.json` (numbers from `measure.summary`).
> Do not re-derive: mutations (score ignores effort; lab `data` unchecked) each fail one pin; `measure.summary` now rounds samples first so `spread == max - min` exactly.

### Slice 4/7 — Skill body
- [x] Skill body — `/perf` SKILL.md with both modes and its three references; README row
> Handover: `/perf` SKILL.md (Audit and Debug sections, noise rule, scripts) plus four references — `estimate.md`, `non-pessimization.md`, `web-lab.md`, `audit-schema.md` (the schema's runtime copy; the skill cites it, never the spec, because downstream projects do not ship this repo's specs). README row rendered by `scripts/render-skills-table.py`.
> Do not re-derive: `[AMBIGUITY] the skill body needs the schema at run time | options: A) cite the spec B) a skill reference | picked: B | reason: specs/ is not synced downstream`.

### Slice 5/7 — Two-mode lane and routing
- [x] Two-mode lane and routing — `lanes/perf.md` with step 1 picking the mode, `/go`'s audit-versus-investigate precedence, the spec rows and their pins
> Handover: `lanes/perf.md` — step 1 picks Audit or Debug, step 2 `/perf <mode> <ref>`, Debug-only steps carry ` — skip: audit mode` in Audit; chain `/perf -> /debug -> /build -> /quality-gate -> /wrap-up-session`. `/go` and `specs/go-front-door.md` state that a how-fast or audit goal is `perf`, not `investigate`; `specs/lane-catalogue.md` row updated.
> Do not re-derive: routing is cue-matched by the model, so the pins are on the lane's cues, step 1 and `/go`'s precedence sentence (tests/test-lane-catalogue.sh § perf modes, tests/test-go-lanes.sh § perf modes).

### Slice 6/7 — Quality-gate scan
- [x] Quality-gate scan — `/quality-gate` Phase 3 runs `scan.py` on the gate's file list
> Handover: Phase 3 runs `scan.py --format findings` after the load check; each candidate is a confidence-50 scale finding raised to 75 only on a path the stated load reaches; the phase record (`security-scan+load`) is unchanged because tests/test-doc-conventions.sh pins it.

### Slice 7/7 — Fixture audit end to end
- [x] Fixture audit end to end — A web page beside the shop fixture and a full Audit-mode walkthrough logged in `tasks/e2e-log.md`
> Handover: `tests/fixtures/perf/web/index.html` plants a 120 ms start-up long task, a late layout-shifting banner and a 150 ms click handler; the walkthrough in `tasks/e2e-log.md` ran Audit (five findings, five local tasks, idempotent re-file) and Debug (fix `improved`, no-op and identical runs `within-noise`) on real measurements.
> Do not re-derive: the walkthrough found the median-based noise rule let drift through; the fix commit tightened it to disjoint ranges and updated the spec's D5 and AC3.

## Plan: Project-owned visual validator (#490)

### Slice 1/1

| Task | Acceptance | Surface |
| --- | --- | --- |
| [x] Add opt-in project validation | The generic route still reads the manifest. The project validator receives the same arguments and invalid declarations fail. | Verify evidence skill, CLI, tests, plugin manifest |

## Session Summary — [2026-11-25] [517d172..517d172]

- Completed: Added the project visual-validator declaration and CLI tests.
- Pending: Hosted CI and downstream sync.
- Carry-forward: #492 retains the reusable workflow change and its regression test.

## Session Summary — [2026-11-26] [521d4e2..faa9af4]

- Completed: Added and tested a read-only template comparison for batching project syncs.
- Pending: Upstream pull request verification.
- Carry-forward: Use each project's CI dependencies when evaluating a sync diff.

## Session Summary — [2026-11-30] [d993313..ac975a5]

- Completed: Integrated the stale sync caller retirement, quality receipt and Git hook fixes, fixture repairs, Mode B guidance, and citation checks in PR #499.
- Pending: Final combined-tree checks and PR closure.
- Carry-forward: #393 requires Windows evidence. #330, #437, and #453 retain separate work.

## Session Summary — [2026-11-30] [023d2b2..d993313]

- Completed: Carried forward the upstream changes already merged by PRs #505 and #508. The combined verification included both upstream changes.

## Session Summary — [2026-11-30] [73a1325..b0ac7c9]

- Completed: #497 existing task update fix, CLI walkthrough, and independent quality gate.
- Pending: pull request checks and review.
- Carry-forward: refresh preflight mirrors the local provider's default-kind rule.

## Session Summary — [2026-11-30] [73a1325..e64b845] — closure repair 1

- Completed: #497 GitHub fixtures explicitly approve only the intended external writes.
- Pending: revised-head CI checks.

## Plan: GitHub claim status
> Spec: specs/github-claim-status.md
- [x] GitHub claim status <!-- task-id: plan.specs-github-claim-status-md -->

### Slice 1/1 — GitHub claim write
- [x] GitHub claim write — Native status, safe retry, optional Actions comment, focused fake-CLI evidence and contract note

> Handover: opt-in revision adds `[routines] mirror_claim_status` (absent/off skips status API calls); labels and optional attribution remain independent. Explicit on retains unsupported/null handling, closed-state and ownership guards, approved retry repair, canonical GitHub.com/ASCII run validation, and authenticated run-scoped attribution. Follow-up fixes bind attribution calls to the provider host, skip unknown or GHES targets, clarify silent malformed-context behavior, and cover local claims, failed labels, repository mismatches, malformed status responses, null marker authors, every attribution host flag, malformed comment pages/entries, and invalid issue references confined to optional attribution. Focused fake CLI passes 497 assertions; affected and full suites passed through `cached-suite.sh`. The GET-to-PATCH status race, concurrent same-run comment race, and Actions `GITHUB_TOKEN` `/user` limitation remain documented. No real issue was mutated; the independent review left one advisory fixture-helper refactor unchanged.

## Session Summary — [2026-12-03] [99bd798..608efe7]
- Completed: GitHub claim status synchronization, retry/partial-failure handling and Actions run comments; focused fake-CLI regression (269 assertions).
- Pending: independent coordinator review, full suite and upstream PR checks.
- Carry-forward: native issue status is a public preview and is verified from the API response.

## Session Summary — [2026-12-03] [e005ac4..71f45a1]
- Completed: addressed Claude Opus 5.5 and Sol 6.2 review findings; fake-CLI regression (296 assertions), Python compilation, slice validation/readiness and diff check passed.
- Pending: independent re-review and explicit review clearance; quality receipt, classification, full suite, E2E evidence and PR remain gated on clearance.
- Carry-forward: GitHub's REST API does not support conditional headers on PATCH; the fresh GET narrows, but cannot eliminate, a concurrent close/status-change race.

## Session Summary — [2026-12-03] GitHub claim status opt-in revision
- Completed: repository opt-in switch, separate optional attribution, docs/spec updates and fake-CLI proof (303 assertions); Python compilation and diff check passed.
- Pending: coordinator review clearance before quality receipt, classification, full suite, E2E evidence and PR.
- Carry-forward: no conditional PATCH guard exists; the fresh GET narrows but cannot eliminate the concurrent state-change race.

## Session Summary — [2026-12-03] [1ba6a9c..73e7bd6]
- Completed: fixed receipt review findings on canonical run URLs, ASCII IDs, closed-state attribution, failed status-GET coverage and run-scoped dedupe coverage; documented the concurrent comment race.
- Pending: nonce-bound receipt review, full suite, PR classification, push, PR checks and review resolution.
- Carry-forward: native GitHub behavior is covered through the real CLI and fake `gh`; genuine issue mutation is forbidden for tests.

## Session Summary — [2026-12-03] GitHub claim status host-binding follow-up
- Completed: bound optional attribution to the verified issue host, added GHES/local/failed-label/repository-mismatch CLI regressions, clarified warning behavior, and raised the plugin payload version to 1.8.38.
- Verification: focused fake-CLI suite 335 passed; full suite 110 files / 10,083 assertions passed with one existing skip.
- Pending: fresh nonce-bound receipt review before PR; no genuine GitHub issue changed.

## Session Summary — [2026-12-03] GitHub claim status malformed-response follow-up
- Completed: malformed issue/status API data and unverifiable matching-comment authors now follow the existing partial-success or warning-skip paths; provider-origin validation has one owner and fake-gh enforces explicit host binding on each attribution endpoint.
- Verification: focused fake-CLI suite 347 passed; full suite 110 files / 10,095 assertions passed with one skip.
- Pending: fresh nonce-bound receipt review before PR; no genuine GitHub issue changed.

## Session Summary — [2026-12-03] GitHub claim status comment-page boundary follow-up
- Completed: paged GitHub responses now reject non-array pages and non-object entries; claim attribution skips malformed comment JSON/pages/entries with a warning while keeping label/status results. The malformed label-vocabulary fixture path also fails closed, and the failed-label regression proves the label POST was reached before follow-ups are checked.
- Verification: focused fake-CLI suite 386 passed; full suite 110 files / 10,134 assertions passed with one skip.
- Pending: fresh nonce-bound receipt review before PR; no genuine GitHub issue changed.

## Session Summary — [2026-12-04] [99bd798..94e8c4c]
- Completed: full-scope GitHub claim status and attribution work, including warning-and-skip handling for invalid issue references confined to optional attribution.
- Verification: focused fake-CLI suites passed (497 selector, 54 provider, 48 GitHub regression assertions); affected and full suites passed; quality receipt GO at `3b98486d`.
- Pending: PR checks and independent review follow-up; coordinator merge.
- Carry-forward: native status writes and same-run attribution can race; the Actions `GITHUB_TOKEN` may not authorize `GET /user`.
- [ ] Wrap-up coverage gap for github-issue-active 4bb31ab..94e8c4c <!-- task-id: wrap-up-debt.joaovsales-github-issue-active-4bb31ab-94e8c4c --> — The push of Joaovsales/github-issue-active from 4bb31ab to 94e8c4c carried 16 code commits without a matching Session S… ([#519](https://github.com/Joaovsales/jplugin-agentic-development/issues/519))

## Plan: Queue test runs across worktrees
> Spec: specs/suite-admission-queue.md
- [x] Queue test runs across worktrees <!-- task-id: plan.specs-suite-admission-queue-md --> ([#521](https://github.com/Joaovsales/jplugin-agentic-development/issues/521))

### Slice 1/1 — Admission queue
- [x] Admission queue — Clone-wide slots, bounded waiting, evidence and caller guidance
  [x] TDD: tests/test-cached-suite.sh § admission — queued handoff, memory gate, timeout, claim safety, and green evidence (AC 1–4)
  [x] TDD: tests/test-doc-conventions.sh § cached suite — skills wait on their own test task and recognize exit 3 (AC 5)
> Handover: Queueing, memory admission, claim recovery, and background test guidance landed in this slice.
> Surface: wrapper, workflow, specs, test fixtures and plugin manifest.

## Session Summary — [2026-12-04] [3ab9d31..3ab9d31]
- Completed: Suite admission queue, memory-gated Linux concurrency, and workflow guidance.
- Pending: Pull request checks and merge.
- Carry-forward: Design and build a coordinator-owned suite for worker batches after the queue lands.

## Plan: Run the full suite once for a worker batch
> Spec: specs/suite-batch.md
- [x] Run the full suite once for a worker batch <!-- task-id: plan.specs-suite-batch-md --> ([#523](https://github.com/Joaovsales/jplugin-agentic-development/issues/523))

### Slice 1/1 — Batch suite policy
- [x] Batch suite policy — Worker suite selection and tested coordinator close
  [x] TDD: tests/test-suite-batch.sh § batch — solo and worker modes, green, red and stale integration, and check-only probes (AC 1–3)
  [x] TDD: tests/test-suite-batch.sh § workflows — worker draft, coordinator closure and red-run diagnosis instructions (AC 4)

> Handover: Worker suite policy, draft publication, and coordinator verification with red-run diagnosis landed in this slice.
> Surface: build and wrap-up guidance, the coordinator command, PR adapter, specs, test fixtures and plugin manifest.

## Session Summary — [2026-12-04] [dc6dc6c..dc6dc6c]
- Completed: Shared integration-suite workflow, worker affected-suite mode, and draft PR handling.
- Pending: Pull request checks and merge.
- Carry-forward: Downstream projects can adopt both suite changes through /sync.
- [ ] Resume a grilling interview from an existing planning draft <!-- task-id: grilling-resume.agents-skills-grilling-skill-md --> — Allow explicit /grilling sessions to resume decisions in an identified existing planning draft and save settled decisio… ([#526](https://github.com/Joaovsales/jplugin-agentic-development/issues/526))

## Session Summary — [2026-12-07] [0ec8d2d..6b656b6]
- Completed: #526 explicit `/grilling` resume and save/handoff guidance for identified existing planning drafts, including decision provenance, dependency ordering, compatibility checks, and the `/plan` boundary.
- Pending: PR checks and review; final merge is owned by the coordinator.
- Carry-forward: generic natural-language save discovery without explicit `/grilling` remains outside the supported scope.

## Session Summary — [2026-12-08] [acac8f1..00a7c55]
- Completed: Added and documented the optional routine exclusion list, with CLI regression cases and a local-provider walkthrough.
- Pending: Independent review of the draft pull request.
- Carry-forward: Consuming projects opt in under `[routines]` in their task-tracking configuration.

## Session Summary — [2026-12-08] [acac8f1..594422e]
- Completed: Fixed literal percent handling and rechecked exclusions on the GitHub pre-write read after review of draft PR #528.
- Pending: Independent review of the updated draft.

## Session Summary — [2026-12-08] [acac8f1..f06b44f]
- Completed: Restored the stdout and report contract for excluded claims at lookup and on the GitHub pre-write read.
- Pending: Independent review of the updated draft.

## Session Summary — [2026-12-09] [5bfd7b4..986c31c]
- Completed: Prompt audit for current models and the owner's five decisions, with the quality gate's follow-ups; version 1.8.43.
- Pending: Independent review of the draft pull request; the owner merges.
- Carry-forward: Pi users drop the retired agent overrides once every project has synced.

## Session Summary — 2026-12-09 [72fdedf..eed1cf2]

PR #529 delta review tightened batch bug-closure evidence, known-fix ordering, builder migration auto-merge, Codex retirement notices, session-viz escalations, role-policy validation, the rsync fixture and the two-attempt rule. The migration uses a separate PR branch to avoid inheriting routine auto-merge. Batch close requires the original status and evidence that the named regression ran on the exact target. The three existing session-viz receipt-test failures are outside this review.

## Session Summary — 2026-12-09 [5faf319..3e7e636]

PR #529 final review makes the reusable sync detect the builder migration from the shipped build routing table and identify project-local builder replacements in the manual PR. Debug issue intake ranks the issue proposal ahead of a different learned fix, with both behind the failing regression test.

## Session Summary — [2026-12-11] [776b518..4ef1638]
- Completed: Architecture spec and four-slice plan for `/session-recap`, revised through two critic passes and three quality-gate passes.
- Pending: Build in a fresh session with the build prompt in the spec's § Build Order; the owner reviews draft PR #549.
- Carry-forward: No valid quality receipt for the spec, by the owner's choice; the build's gate reviews the code. OpenTelemetry for cloud sessions is a later addition.

## Plan: spec-review
> Spec: specs/spec-review.md
- [ ] spec-review <!-- task-id: plan.specs-spec-review-md --> ([#555](https://github.com/Joaovsales/jplugin-agentic-development/issues/555))

### Slice 1/7 — Lens set argument
- [x] Lens set argument — `review_evidence.py` checks the output contract for any lens set and reports each finding's number, four axes and lens; `/quality-gate` behaves as before.

> Dispatched: attempt 1 · gate base 826d5052cfadf594acdfc2669527c65749a29b45 · 2026-12-11T15:10Z · returned 2026-12-11T15:46Z

> Handover: landed 0848c88..03acdbb — `review_evidence.py` takes the lens set as an argument: `verify_review(review, nonce, unresolved, lenses=LENSES)` and the new `review_findings(text, lenses)`, which returns `{number, severity, confidence, autofix_class, owner, lens}` per finding
> Do not re-derive: the lens-line and lens-tag patterns are built per lens set by `_lens_patterns` (cached); `_review_contract` now returns `(counts, [(number, lens, first line)])`; a finding tagged with a lens outside the set is refused as untagged; `receipt.py` is untouched and calls `verify_review` with the five-lens default; on this Windows host `tests/test-quality-receipt.sh` fails 75 cases identically on the unmodified base (`output: no such file` fixture paths), so its green verdict comes from a fresh WSL Linux clone of the commit
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: only sibling slices' files (slices 2 and 3 commit on the same base); untouched: none; gate integrity: clean

### Slice 2/7 — Record script
- [x] Record script — `spec_review.py` numbers a run, mints its nonce pair, checks a review and writes the record and the `> Review:` line, and the skill file shows the record's layout.

> Dispatched: attempt 1 · gate base 826d5052cfadf594acdfc2669527c65749a29b45 · 2026-12-11T15:12Z · returned 2026-12-11T15:46Z

> Handover: landed 03acdbb..2889c4c — `.agents/skills/spec-review/scripts/spec_review.py` (`begin`, `findings`, `record`), a first `SKILL.md` (frontmatter, § The script, § Review record), the README row and `tests/test-spec-review.sh` (both § Decisions shapes, one fixture per illegal state)
> Do not re-derive: state lives at `<git common dir>/spec-reviews/<branch>-<sha256(normcase(abspath spec))[:16]>.json`; `record` refuses unless the skill wrote the `RV<run>-<n>`/`RV<run>` rows after `begin` (a row written before `begin` raises the run number); refusal messages all start `spec-review refused:`; the summary pluralises `finding`; a `|` in a declined basis is escaped `\|`; the spec's line endings are preserved
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: only sibling slices' files; untouched: none; gate integrity: clean

### Slice 3/7 — Record exclusion
- [x] Record exclusion — Spec reconciliation never collects a review record as a spec.

> Dispatched: attempt 1 · gate base 826d5052cfadf594acdfc2669527c65749a29b45 · 2026-12-11T15:20Z · returned 2026-12-11T15:45Z

> Handover: landed 0848c88..63b0c06 — `spec-reconcile.py` `_spec_files` skips `*.review.md`; the discovery fixture carries `specs/alpha.review.md` whose report quotes a Files Likely Involved section
> Do not re-derive: the exclusion is by file-name suffix in `_spec_files`, the one collector every discovery path reads
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: only sibling slices' files; untouched: none; gate integrity: clean

### Slice 4/7 — Lenses and review skill
- [x] Lenses and review skill — The four lens files exist and `/spec-review` dispatches `critic` once, answers every finding and records the run.

> Dispatched: attempt 1 · gate base 826d5052cfadf594acdfc2669527c65749a29b45 · 2026-12-11T19:10Z · returned 2026-12-11T19:40Z

> Handover: landed 2889c4c..dcd98c3 — four lens files under `.agents/skills/spec-review/references/` (adapted from upstream's comprehension, zoom_out and implementation_readiness agents and its two document standards; design is local, built on `review-card.md`) and the full `SKILL.md`: § Order (eight numbered steps), § Closing lines, § The reviewer prompt, § The output contract, § The outcome file, § Answering a finding, § A review that did not run, § Gate rows, § The script, § Review record
> Do not re-derive: the overview already calls the reviewer a **goldfish** (AC14's use); `tests/test-spec-review.sh` pins the skill's wording by flattened prose (`assert_contains "$SK"`), so a reflow is safe but a reword is not; `skills/spec-review/SKILL.md` is now in `DISPATCH_SITE_FILES` (`tests/test-review-context.sh`) and `spec-review` in test-model-tiers § 8 and § 10; slice 2's commit named `quality-gate/scripts/review_evidence.py` without its `.agents/skills/` prefix, which `tests/test-skill-references.sh` refuses — fixed here
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none; gate integrity: clean

### Slice 5/7 — Planner wiring
- [x] Planner wiring — `/plan` Step 3.5 and `/system-design-planning` Step 5 invoke the skill and re-run `/slice`, and the build session's live run on a copy of this spec is logged.

> Handover: landed 86a9b1d..2a6566f — `/plan` § 3.5 Review the Spec and `/system-design-planning` § 5 Spec review invoke `/spec-review` on every spec and re-run `/slice` (Step 3 / Step 3.5); a refusal ends the step, a `not ready:` line replaces the build prompt and the user names option A or B, a settled `RV` row is a change request read from the record's report, one review per planning session; the design skill dispatches no reviewer itself and keeps its Review status line for the human review; `tests/test-doc-conventions.sh` § /spec-review wiring (AC9, AC10); `skills/system-design-planning/SKILL.md` left `DISPATCH_SITE_FILES`; AC11 walkthrough in `tasks/e2e-log.md`
> Do not re-derive: AC11 ran on `<scratchpad>/ac11/specs/spec-review.md` (run 1, 8 findings — 4 applied, 3 declined, 1 open, `not ready: RV1-1`, paraphrase matches); `/slice` was not re-run on the copy because it would write a second plan block into this `tasks/todo.md`; findings 3 (not ready shown in Steps 4/6 and 7) and 4 (a spec outside `specs/` adds its record's path to the boundary) were applied to the real skills too; the open finding 1 (D7 and § Summary say a finding put to the user blocks, D7's row says only MUST-FIX) and the declined 5 and 6 go to the owner in the PR body
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: `.agents/skills/spec-review/SKILL.md` and `tests/test-spec-review.sh` (finding 4's boundary sentence and its pin), `tasks/e2e-log.md` (AC11 requires the walkthrough there) — `[SURFACE] +tasks/e2e-log.md`; untouched: none; gate integrity: clean

### Slice 6/7 — Unattended callers
- [x] Unattended callers — No caller crosses a `not ready:` line, and the three callers that build in place say so.

> Handover: landed 2a6566f..d1de174 — `routines.md` § Crossing the plan handover gains **No caller crosses a `not ready:` line.** (attended runs put the rows to the user, unattended ones build nothing and report the line, no override answers an `RV` row); `/yolo` Step 1 never answers an `RV` row and a new Step 3.5 row halts the loop with `## HALT — not ready: <ids>`; `/auto-push` asks no `y` while `/slice` prints `not ready:`; `/make-it-simpler`'s Step 6 override builds nothing on it; pins in `tests/test-doc-conventions.sh` § spec-review: unattended callers (AC12)
> Do not re-derive: the ownerless lane runs (`improve`, `refactor`, `babysit`) carry no override of their own, so the routines.md sentence is their whole rule; each skill points at `.agents/skills/wrap-up-session/references/routines.md` § *Crossing the plan handover* by its full path
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: none; untouched: none; gate integrity: clean

### Slice 7/7 — Attribution
- [x] Attribution — The upstream revision, the adapted files and the Apache-2.0 notice are recorded, and the glossary defines the two new terms.

> Dispatched: attempt 1 · gate base 826d5052cfadf594acdfc2669527c65749a29b45 · 2026-12-11T19:55Z · returned 2026-12-11T20:20Z

> Handover: landed dcd98c3..86a9b1d — `THIRD_PARTY_NOTICES.md` § Elephant-Goldfish Model (six source links at 70406c4, "modified", the Apache-2.0 notice), the `elephant-goldfish-model` source in `.github/upstreams.json` (five adapted paths plus `LICENSE`), `SKILL.md` § Provenance (**Upstream's:** / **Local:**), and the **goldfish** and **review record** entries in `tasks/concepts.md` § Project vocabulary
> Do not re-derive: upstream has no NOTICE file, so the notice carries the Apache-2.0 licence statement; the upstream `main` tip has moved past the baseline (68238d8 on 2026-12-11), which `tests/test-upstream-drift.sh` reports as drift only in its network mode; the glossary order check in `tests/test-spec-review.sh` is `sort -f` under the `LC_ALL=C` that `tests/lib.sh` exports (a per-file `LC_ALL` trips the suite-wide invariant in `tests/test-lib.sh`; fixed in 201c81f); a skill path must be repository-qualified (`.agents/skills/...`) or `tests/test-skill-references.sh` refuses it
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none; gate integrity: clean
