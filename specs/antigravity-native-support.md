---
implementation_paths:
  - antigravity/plugin.json
  - antigravity/hooks.json
  - scripts/install-antigravity.py
  - .agents/hooks/antigravity.py
  - .agents/hooks/session-start.sh
  - .agents/skills/sync/SKILL.md
  - .agents/skills/sync/references/post-sync.md
  - .agents/references/model-routing.md
  - .agents/skills/build/references/harness-dispatch.md
  - .agents/skills/build/references/run-ledger.md
  - AGENTS.md
  - project-template/AGENTS.md
  - README.md
  - tests/test-antigravity-payload.sh
  - tests/test-antigravity-hooks.sh
  - tests/test-antigravity-install.sh
  - tests/test-antigravity-workspace.sh
  - tests/test-antigravity-routing.sh
  - tests/test-antigravity-e2e.sh
  - tests/test-syncable-paths.sh
  - tests/test-doc-conventions.sh
  - tasks/e2e-log.md
---

# Spec: Native Antigravity support

> Origin: prompt · Designed 2027-01-01 · Review status: **draft**
> Visual: specs/antigravity-native-support.plan.html

## Summary

Antigravity (`agy`) discovers jplugin through a native plugin built from the canonical `.agents/` tree. An explicit installer targets either the current user's plugin directory or a project's `.agents/plugins/jplugin/`, keeping the same skill-relative runtime layout in both places. Plugin-scoped hooks translate Antigravity's strict JSON contract into the existing shared shell hooks; shared hook registries and other harness installs stay untouched. D8 leaves simultaneous enablement of both Antigravity scopes for owner review.

## Problem

Antigravity users need project and user-scope access to jplugin's workflows without relying on Claude Code extension import. The current plugin is not natively loadable by `agy`, and its hook format and working-directory assumptions differ. This change adds the adapter and its verification; it does not implement the broader native-feature cleanup proposed in issue #667.

## Constraints

| Constraint | Value | Source | Detected by |
|---|---|---|---|
| Canonical source | One authored skill tree, `.agents/`; no Antigravity fork or persona catalogue | user | Payload byte comparisons in `tests/test-antigravity-payload.sh` |
| Runtime layout | Every installed skill reaches `../../references`, `../../hooks` and `../../git-hooks` inside its own plugin | user | Installed `/slice` and renderer executions |
| Native contract | Baseline `agy` 1.6.6; generated bundle passes `agy plugin validate --strict --json` with zero errors and warnings | user | Native validation in payload and live walkthrough checks |
| Skill completeness | Every canonical skill is present and each skill body is at most 24,000 UTF-8 bytes; no truncation or excluded skills | inferred | Native validator plus independent byte-limit assertions |
| Existing harnesses | Claude Code, Codex and Pi keep their discovery, routing, hook registration and installation defaults | user | Existing plugin, install, routing, sync and hook tests |
| Configuration ownership | Zero writes to shared `hooks.json`, `skills.json`, `plugins.json`, `config.json`, authentication or permission settings | user | Before/after fixture snapshots, including a named third-party hook |
| Workspace portability | Workspace plugin has no external symlinks or absolute runtime paths; a moved checkout still works | inferred | Relocation and nested-CWD fixture |
| Install authorization | Separate opt-in command; `install.sh`, `/sync` and scaffold do not silently install or enable Antigravity | inferred | Preview and non-Antigravity scaffold regression tests |
| Hook budget | Child shell command timeout 10 seconds, declared host hook timeout 20 seconds | inferred | Timeout fixture and manifest check |
| Public artifacts | No personal paths, emails, credentials, internal IDE identifiers, transcript content, tokens or cost figures | user | Public-output inspection and e2e evidence check |

## System design

### Current state

Pre-flight uses `af54ab01` (release 1.8.113), with zero commits behind freshly fetched `origin/master`. The last 20 merged PRs include #693, the user-scope Codex/Pi walkthroughs, #691, Pi role-map simplification, #679, operator-owned model selection, and #676, harness-owned scheduling. Open work includes #667 and PRs #699, #690 and #677; none implements native Antigravity packaging. The checkout has no `docs/conventions.md`.

```text
.agents/skills + references + hooks + git-hooks       canonical runtime root
  -> .claude-plugin/plugin.json:10                   Claude plugin skills path
  -> hooks/hooks.json:3-5                            Claude lifecycle registration
  -> scripts/install-codex.sh:95-111                  Codex/Pi install layout
  -> codex/hooks/session_start.py:26-65              Codex JSON wrapper
AGENTS.md -> .agents/skills/sync/SKILL.md:16-27        managed rules, no vendored payload
project-template -> scripts/scaffold-project.sh:25-37  copy only missing files
config/agent-policy.toml                             Codex provider policy
scripts/agent_policy/policy.py:218-222                refuses non-Codex harnesses
```

The [public CLI reference](https://antigravity.google/docs/cli/reference.md) confirms session model flags; the [features overview](https://antigravity.google/docs/features.md) describes clean-context delegation. Local `agy --help`, `agy plugin --help` and `agy plugin validate --help` confirm print mode, session-level `--model` and `--effort`, native plugin management, strict validation and JSON reports. The bundled customization guide's `docs/plugins.md`, `docs/json_configs.md` and `docs/hooks.md` establish the discovery and wire contracts below. Those paths are relative to the installed `agy-customizations` skill, not this repository. Workspace plugin manifests cannot escape the workspace, so pointing them at a user install is not a viable workspace-only solution.

A temporary copy of the complete canonical tree with a minimal native manifest produces 45 skills and one named hook in the native validator. Strict validation reports a missing version, two intentionally missing probe hook commands, and a real warning: `skills/sync/SKILL.md` has a 39,142-byte body and only its first 24,000 bytes load. Adding a version and the real adapter addresses the packaging warnings; extracting post-sync detail addresses the truncation. The probe changes no repository or user configuration. Before Step 6 the current main document is 21,348 UTF-8 bytes including frontmatter, leaving room for short heading links and the native ownership note below the host limit.

### Ownership

| Component | Owns (source of truth for) | Reads |
|---|---|---|
| `.agents/` | Authored skills, references, shared lifecycle behavior and git gates | Project files from the selected project CWD |
| `antigravity/plugin.json` (NEW) | Native identity and public repository metadata | Version supplied by the packager |
| `antigravity/hooks.json` (NEW) | Named Antigravity event declarations and timeout | Relative `hooks/antigravity.py` command |
| `scripts/install-antigravity.py` (NEW) | Bundle projection, explicit destination and installer ownership checks | Canonical root, native templates, release version |
| `.agents/hooks/antigravity.py` (NEW) | Payload validation, workspace selection and JSON serialization | Hook input, native environment, shared shell output |
| Antigravity | Discovery, enablement, trust, namespace and available agents | Native bundle, project rules and user settings |
| Project | `AGENTS.md` team rules and project-owned `.agents/skills`, manifests and hooks | Installed jplugin skills |

### Interaction

```flow
caption: Native installation and runtime use one canonical payload
operator -> installer (new) : (1) sync explicit scope or package request
installer (new) -> canonical .agents : (2) sync read source and stage bundle
installer (new) -> agy validator : (3) sync strict validation
installer (new) -> native plugin : (4) sync promote owned destination
agy discovery -> native plugin : (5) sync load trusted customization
agy discovery -> hook adapter (new) : (6) sync camelCase JSON
hook adapter (new) -> shared shell hooks : (7) sync project CWD and normalized input
hook adapter (new) -> agy discovery : (8) sync strict result JSON
```

| Arrow | Mode | On timeout or failure | On duplicate |
|---|---|---|---|
| 1-4 | Synchronous local command; validator subprocess has a 30-second bound | Nonzero with failing path; no activation before validation; preserve old install or report recoverable backup path | Identical source and destination are a no-op; an owned, unchanged old install is replaceable |
| 5 | Native discovery | Native loader reports failures; restricted workspaces may strip hooks until trusted | Native precedence resolves skill names; D8 governs two enabled jplugin roots |
| 6-8 | Synchronous hook; child timeout 10 seconds | Adapter emits diagnostics on stderr and exits nonzero; Antigravity fails open, so this is not an enforcement boundary | SessionStart translates `conversationId` into the shared guard's `session_id`; Stop is advisory and repeatable |

### Failure unit

One installer invocation owns one destination directory. It stages and validates before promotion; if replacing an install needs an old-directory rename, rollback restores that directory on a reported promotion failure. A crash between directory renames leaves an explicitly named backup that the next invocation refuses to overwrite and explains how to restore; there is no registry write to reconcile. No other plugin directory or harness installation participates.

One hook invocation owns one host event. A malformed input, missing interpreter, invalid project directory, timeout or child failure is visible, never translated into successful empty output. The host's fail-open policy remains explicit. Stop cannot hold the execution loop open.

## Behavior

### Native package and scope

`python3 scripts/install-antigravity.py --package <new-directory>` creates a self-contained native bundle. With no scope option, the same command installs it at `~/.gemini/config/plugins/jplugin`; `--workspace <repository>` selects `<repository>/.agents/plugins/jplugin`. `--preview` reports the selected scope, source version and proposed action without creating files, invoking install/enable commands or changing settings. Package mode and workspace mode are mutually exclusive; unknown flags and invalid combinations exit 2.

The generated plugin root is also the jplugin runtime root `R`: `skills/`, `references/`, `hooks/`, `git-hooks/` and `graphify.pin` come from `.agents/`; native `plugin.json` and `hooks.json` come from `antigravity/`. `plugin.json.version` is derived from `.claude-plugin/plugin.json` at package time, with no second hand-maintained version. Native `hooks.json` contains one `jplugin` key and flat `SessionStart` and `Stop` arrays, each calling `python3 hooks/antigravity.py`. No `rules/AGENTS.md` repeats the project's managed block. No native manifest is added at repository root, so Claude import behavior does not change.

All canonical skills, including scripts and referenced assets, are copied without rewriting their bodies for Antigravity. `/sync` uses progressive disclosure: its post-sync detail moves to `.agents/skills/sync/references/post-sync.md`, and its main document links that detail explicitly. Its machine-parsed Syncable Paths block and Step 5 merge heredoc stay in `SKILL.md`, and original post-sync headings remain as short links so existing section citations still resolve; extractors in `.github/workflows/sync-template.yml` continue working. Native strict validation and a byte-limit check prevent silent future truncation.

User scope needs no project `.agents/` at all. Workspace scope is an explicit local snapshot under the native plugin directory, not a revival of the retired top-level `.agents/skills`, `.agents/references` or `.agents/hooks` copies. Updating that snapshot is an explicit rerun of the installer. The bundle contains only public source content and relative paths; teams may commit it deliberately, but the installer does not stage files or modify ignore rules. Project-owned native skills retain the loader's higher-priority discovery and are never deleted.

### Hooks

The adapter reads stdin once and accepts `SessionStart` or `Stop` from `hookEventName`. It validates fields it consumes while tolerating additional host input fields. It requires a nonempty `conversationId`; it prefers a valid absolute `cwd`, or uses `workspacePaths` only when exactly one valid directory is supplied and `cwd` is absent. An invalid supplied `cwd` is an error. It resolves the repository root with `git -C <selected-directory> rev-parse --show-toplevel`, including worktrees; outside Git it retains the validated directory. Multiple workspace roots with no usable CWD are an error rather than a guessed project.

The hook process's own CWD is the plugin root. The adapter launches the existing `session-start.sh` or `session-stop.sh` with the selected project as subprocess CWD, passes `JPLUGIN_ROOT=R`, and translates `conversationId` to `session_id` for the shared banner guard. It sets an explicit Antigravity harness hint. The shared SessionStart adoption check recognizes a managed `AGENTS.md` block or an installer-owned workspace native plugin when that hint is present, so native projects get the existing pre-push refresh without relying on Claude settings. Other harness adoption checks stay unchanged.

Successful SessionStart serializes exactly `{"injectSteps":[{"systemMessage":{"systemMessage":"<shared banner>"}}]}`; an empty banner uses `{"injectSteps":[]}`. UTF-8 encoding preserves the existing banner. Successful Stop invokes the shared unpushed-commit check, sends any warning text to stderr, and returns exactly `{"decision":""}`. It does not return `continue`, run tests, push commits or infer a compaction event. Antigravity has neither `PreCompact` nor `SessionEnd`; existing explicit checkpoint skills continue to supply checkpoint behavior.

### Workspace bootstrap, routing and evidence

`AGENTS.md` remains the shared instruction file, read natively by Antigravity. Existing `GEMINI.md` files remain project-owned; scaffold and sync do not generate a duplicate or overwrite one. Scaffold keeps its current copy-only behavior: users scaffold, run `/sync` when they want the managed block, and separately choose the Antigravity installer. The project seed and README explain that sequence. Sync retirement leaves `.agents/plugins`, `.agents/plugins.json`, `.agents/skills.json` and `.agents/hooks.json` outside its retirement surface; no generic merge helper or second registry is introduced.

The harness references add Antigravity guidance without extending the Codex-only policy resolver or generating new persona files. Native clean-context delegation is used when its actual session tools expose it; unavailable tools do not trigger an invented role name. A fresh CLI review can use verified `agy --no-server -p ... --mode plan` and explicit session-level model/effort settings. A separate CLI process does not implicitly inherit the parent's model: Ceiling carries the known effective parent settings explicitly, and an unknown model or an unprovable floor returns BLOCKED. No Gemini model aliases or unsupported per-child flags are guessed. Review-dispatch briefs, fresh context and the existing blocked-exit contract still apply.

Run-ledger guidance uses a conversation ID only when the active session actually exposes it; hook payload access alone does not export an environment variable to tool shells. Otherwise it uses the existing UUID-on-first-write fallback and reuses that ID for build and wrap-up. No new ledger schema or telemetry collector is introduced. Transcript parsing and usage-store integration are outside scope.

## Inputs

- Canonical runtime directories, native metadata templates and the current public release version.
- Explicit installer scope, package destination or preview option; no ambient harness autodetection installs anything.
- Native hook camelCase metadata and `PLUGIN_ROOT`; `PLUGIN_DATA` is optional and unnecessary for this adapter.
- Project `AGENTS.md`, optional project-owned customizations and existing Git state, read by shared behavior.

## Outputs

- One validated native bundle at the selected destination, with relative commands and an ownership record containing public version and content hashes only.
- Strict native hook JSON on stdout, diagnostics and advisory warnings on stderr, and meaningful exit status.
- Updated harness documentation, contract tests and public e2e evidence for each scope.

## Edge Cases

- Paths contain spaces or Unicode: subprocess argv and UTF-8 JSON preserve them; no interpolated shell command contains payload values.
- A destination is an unowned directory, symlink, or an owned bundle with edited files: install refuses and names the collision, preserving all bytes. There is no force-overwrite flag.
- A previous owned install contains retired files: an unchanged owned snapshot is replaced as a unit, so retired jplugin files disappear without pruning another plugin or personal skill.
- `agy`, Python 3 or Bash is unavailable: the installer reports the missing prerequisite and changes no destination. Preview can describe a missing `agy` without claiming validation.
- Native validation warns or times out: package/install fails; old installation remains available. Validation notes do not fail strict mode.
- Workspaces are untrusted: documentation says hooks may remain inactive until native trust is granted; the installer grants no trust.
- An unrelated tool has named hooks in either shared registry: its files remain byte-identical because this feature writes neither registry.
- A user already imported jplugin through the Claude compatibility path: the installer reports that native and imported copies can conflict and gives native disable/uninstall guidance; it does not remove the imported plugin automatically.
- Both Antigravity scopes are enabled: D8 is the explicit unresolved contract; build cannot assume name precedence deduplicates hooks.

## Component contracts

### `scripts/install-antigravity.py` (NEW)

```text
python3 scripts/install-antigravity.py [--preview] [--workspace REPOSITORY | --package NEW_DIRECTORY]
```

| Aspect | Contract |
|---|---|
| Inputs | Explicit local paths, canonical checkout and release metadata; Python 3 standard library only |
| Outcomes | 0 installed, packaged, unchanged or previewed; 1 prerequisite, validation, ownership or IO failure; 2 invalid CLI usage |
| Idempotency | Source content plus resolved destination identify a repeat; unchanged repeats write nothing; updates reject local edits using recorded file hashes |
| Failure | Validate before promotion; preserve old content on failure and name any recovery backup; never install from network or mutate shared registries |
| Versioning | Generated native version matches the existing release manifest; ownership record is `jplugin-antigravity/1` and unknown ownership schemas refuse replacement |

```sequence
caption: A failed native validation never replaces an active installation
participant operator
participant installer
participant validator
participant destination
operator -> installer : explicit package or scope
installer -> destination : read ownership and existing hashes
installer -> installer : stage canonical snapshot
installer -> validator : sync validate --strict --json
alt validation succeeds
validator --> installer : exit 0
installer -> destination : promote validated snapshot
installer --> operator : installed or unchanged
else warnings, errors or timeout
validator --> installer : failure
installer --> operator : nonzero, old destination preserved
end
```

### `.agents/hooks/antigravity.py` (NEW)

```python
def main() -> int: ...  # stdin event JSON -> one native result on stdout
```

| Aspect | Contract |
|---|---|
| Inputs | Valid JSON object; known `hookEventName`; conversation ID; a resolvable project directory; native plugin root |
| Outcomes | 0 and strict event-specific result; 1 and stderr diagnostic for invalid payload, directory, missing executable, timeout or shared-hook failure |
| Idempotency | SessionStart reuses the shared conversation guard; Stop performs no mutation and never requests continuation |
| Failure | No broad swallowed exceptions; stdout never mixes text diagnostics with protojson; no transcript is opened |
| Versioning | Baseline camelCase `agy` 1.6.6 wire schema; new input keys tolerated, output keys restricted to the documented result |

```sequence
caption: Host hook CWD is never mistaken for the project
participant host
participant adapter
participant shared
host -> adapter : event JSON, process CWD = plugin
adapter -> adapter : validate cwd or sole workspace, resolve Git root
adapter -> shared : sync argv, project CWD, runtime root, normalized input
alt child succeeds
shared --> adapter : banner or advisory text
adapter --> host : injectSteps or empty Stop decision
else invalid input, timeout or child failure
adapter --> host : stderr plus nonzero exit, host fails open
end
```

## Data models

There is no new task, routing or ledger entity. Native plugin metadata has a name, generated semver version, public author and repository metadata. A bundle's `.jplugin-install.json` carries schema `jplugin-antigravity/1`, source version and a mapping of relative file paths to content hashes; it contains no clone path or transcript identifier. Paths with traversal or links outside the bundle are invalid. The ownership file does not hash itself.

Installation state is derived from files, not stored as a mutable status field:

| Observed state | Allowed transition | Guard |
|---|---|---|
| Absent | Staged then installed | New destination, complete payload, strict validation passes |
| Owned and unchanged | Unchanged or replaced | Known schema and every installed payload hash matches |
| Owned but edited | Refused | Report edited paths; no automatic overwrite |
| Unowned or symlink | Refused | Never infer ownership from a matching plugin name |
| Interrupted replacement with backup | Refused with restore guidance | Never delete the only recoverable old copy |

Illegal states are an activated unvalidated package, a silently truncated skill, a replaced personal file, a project hook run in the plugin directory and mixed text/JSON stdout. Staging-before-promotion, body-size validation, ownership checks, validated subprocess CWD and a single serializer respectively prevent them. Rollback removes a first install or restores the previous owned snapshot; disabling uses native Antigravity controls, with no configuration migration and no effect on Claude Code, Codex or Pi.

## Risks

| ID | Risk | Likelihood | Impact | Mitigation | Slice |
|---|---|---|---|---|---|
| R1 | Native loading ignores late `/sync` instructions | H | H | Extract post-sync detail and test complete bodies before packaging | 1 |
| R2 | Wrong hook CWD refreshes or inspects the wrong Git repository | M | H | Nested directories, worktrees, multi-root refusal and distinct plugin/project fixtures | 2 |
| R3 | Protojson rejects an apparently valid compatibility response | M | H | Exact output schema tests plus live native event evidence | 2 |
| R4 | Updating a snapshot removes user edits | M | H | Ownership hashes, staging, rollback and collision tests | 4 |
| R5 | Two enabled native scopes fire duplicate hooks | M | H | D8 blocks build until the owner chooses the scope contract | 4 |
| R6 | Published guidance assumes unavailable agent tools or model aliases | M | M | Conservative capability guidance and a fresh-context native review walkthrough | 6 |
| R7 | Local fixture success is mistaken for end-to-end discovery | M | H | Real `agy` sessions with isolated scopes, effective skill paths and actual hook delivery | 8 |

## Build Order

Sizing: 8 slices. Ceiling: per `slice/references/sizing.md`. Over: slice 1 spans four systems because the same extraction must retain two existing guards and add native completeness verification; slices 2 and 3 span three systems each because the adapter or package contract needs its native manifest and boundary test; slice 4 exposes a CLI and tests that CLI together to keep replacement failures reviewable; slice 5 spans three systems to cover sync, scaffold instructions and their integration test; slice 6 spans three systems to keep shared routing, build references and their boundary test coherent; slice 7 spans three systems for two instruction documents and their existing feature test; slice 8 spans three systems for live evidence, its driver and preservation assertions. No slice exceeds eight files or three ACs. These are explicit coupled-contract exceptions, not parallel edits to overlapping surfaces.

Planning handoff: a separate cross-family reviewer runs `/spec-review`; this session runs neither that review nor a build or publication step.

D8 blocks the build. The proposed surfaces use recommended option A; selecting B requires updating the hook contract, surfaces and tests and re-running `/slice` before build. The riskiest compatibility limit is resolved first. Slices with no dependency path between them have disjoint surfaces.

| # | Slice | Delivers | Surface | Blocked by | ACs | Test first | Verify | Size |
|---|-------|----------|---------|------------|-----|------------|--------|------|
| 1 | Complete native skill bodies | Exposes a canonical payload with a fully accessible sync workflow and unchanged parsed sections | `.agents/skills/sync/SKILL.md`, `.agents/skills/sync/references/post-sync.md`, `tests/test-antigravity-payload.sh`, `tests/test-syncable-paths.sh`, `tests/test-doc-conventions.sh` | — | 1 | 1 | `bash tests/test-antigravity-payload.sh`; `bash tests/test-syncable-paths.sh`; `bash tests/test-doc-conventions.sh` | 5 files · 4 systems · 1 AC |
| 2 | Native hook boundary | Exposes exact native event results while running shared logic in the right project | `.agents/hooks/antigravity.py`, `.agents/hooks/session-start.sh`, `antigravity/hooks.json`, `tests/test-antigravity-hooks.sh` | — | 2, 3 | 2, 3 | `bash tests/test-antigravity-hooks.sh`; `bash tests/test-session-start.sh`; `bash tests/test-session-stop.sh` | 4 files · 3 systems · 2 ACs |
| 3 | Relocatable native package | Exposes package mode with derived version, complete runtime siblings and strict native validation | `scripts/install-antigravity.py`, `antigravity/plugin.json`, `tests/test-antigravity-install.sh` | 1, 2 | 4 | 4 | `bash tests/test-antigravity-install.sh`; native validator on its generated fixture | 3 files · 3 systems · 1 AC |
| 4 | Safe scoped installation | Adds explicit user and workspace targets, preview, ownership-safe update and recovery to the package entry point | `scripts/install-antigravity.py`, `tests/test-antigravity-install.sh` | 3 | 5 | 5 | `bash tests/test-antigravity-install.sh` | 2 files · 2 systems · 1 AC |
| 5 | Workspace bootstrap | Integrates native instruction discovery with scaffold and sync while preserving project customizations | `.agents/skills/sync/SKILL.md`, `project-template/AGENTS.md`, `tests/test-antigravity-workspace.sh` | 1, 4 | 6, 7 | 6, 7 | `bash tests/test-antigravity-workspace.sh`; `bash tests/test-codex-install.sh`; `bash tests/test-sync-managed-block.sh`; `bash tests/test-syncable-paths.sh` | 3 files · 3 systems · 2 ACs |
| 6 | Conservative native dispatch | States executable clean-context routing and session identity without inventing a provider policy | `.agents/references/model-routing.md`, `.agents/skills/build/references/harness-dispatch.md`, `.agents/skills/build/references/run-ledger.md`, `tests/test-antigravity-routing.sh` | 4 | 8 | — | `bash tests/test-antigravity-routing.sh`; `bash tests/test-model-tiers.sh`; `bash tests/test-agent-policy.sh`; `bash tests/test-run-ledger.sh` | 4 files · 3 systems · 1 AC |
| 7 | Public native setup guide | Documents both scopes and the chosen coexistence contract in shared instructions with existing-harness regression evidence | `README.md`, `AGENTS.md`, `tests/test-antigravity-routing.sh` | 5, 6 | 9 | — | `bash tests/test-antigravity-routing.sh`; `bash tests/test-plugin-manifest.sh`; `bash tests/test-codex-install.sh`; `bash tests/test-install-sh.sh`; `bash tests/test-pi-models.sh`; `bash tests/test-instruction-budget.sh` | 3 files · 3 systems · 1 AC |
| 8 | Native walkthrough evidence | Proves both scopes on real agy sessions and preserves third-party registries, including the settled D8 behavior | `tests/test-antigravity-e2e.sh`, `tests/test-antigravity-install.sh`, `tasks/e2e-log.md` | 7 | 10, 11 | 11 | `bash tests/test-antigravity-e2e.sh`; `bash tests/test-antigravity-install.sh`; `/verify-evidence --scope e2e` using the skill's current interface | 3 files · 3 systems · 2 ACs |

Every slice uses the affected-test command through `cached-suite.sh`, as the repository declares, in addition to its targeted checks. Full-suite runs are reserved for the fresh build baseline and final wrap-up. Slice 8 records any missing authenticated native runtime as BLOCKED rather than reporting fixture validation as live evidence. The separate spec review precedes every build prompt.

## Decisions

| ID | Question | Decision | Why | Source | ADR |
|---|---|---|---|---|---|
| D1 | Which architecture skill applies? | `/system-design-planning` with mandatory `/grilling` decision pass | Installation, discovery and wire contracts cross component boundaries. The supplied request settles scope, native contract, privacy and the stop boundary; remaining assumptions are explicit below. | assumed | |
| D2 | Native bundle or Claude extension import? | Generate a native bundle from `.agents/` and small native metadata templates | Import retains incompatible hook assumptions and staging rules. A projection keeps one authored runtime tree, consistent with `tasks/solutions/architecture/claude-code-primary.md` and `specs/plugin-resolved-payload.md`; generated copies are installs, not new sources. | assumed | yes |
| D3 | Where do event registrations live? | Only plugin-root `hooks.json`; no shared hook-registry merge | Native discovery already scopes lifecycle registration. It preserves other named hooks by avoiding writes and removes a second configuration home. A native plugin cannot rely on Claude extension hook staging. | assumed | |
| D4 | How is workspace-only use installed? | Explicit self-contained snapshot in `.agents/plugins/jplugin`; default remains user scope | Workspace declarations reject paths outside the workspace. This keeps retired top-level payload roots retired and avoids symlink dependencies. It is less update-transparent than user scope, so rerun/update behavior is documented; `/sync` never manufactures another install. | assumed | yes |
| D5 | How is existing hook logic reused? | Thin JSON adapter calls shared shell scripts; Stop is advisory with an empty decision | A Stop event is not SessionEnd. Returning `continue` for an unpushed branch creates a repeated keep-going loop and changes existing warning semantics. No compaction event is fabricated. | assumed | |
| D6 | How does strict validation handle the oversized skill? | Extract post-sync detail from canonical `/sync` into a relative reference; keep parsed blocks in place | Native validation measures 39,142 bytes and truncates at 24,000. Dropping `/sync` or emitting a divergent Antigravity-only skill is incorrect. The runtime-asset ADR at `tasks/solutions/architecture/a-runtime-asset-lives-in-the-jplugin-root.md` requires the new reference to travel with the skill. | assumed | |
| D7 | How broad is model-routing support? | Document native delegation and explicit fresh CLI settings; leave Codex policy and Pi mapping unchanged | Verified session flags are not proof of per-child controls. Conservative inheritance and BLOCKED on unknown floors preserve policy without inventing a new provider map or model aliases. Extend this only with a verified native contract. | assumed | |
| D8 | Must user and workspace installs work when both are enabled in the same project? | A) Support each scope separately; document choosing one enabled jplugin source per session, with no new deduplication layer (recommended). B) Support both concurrently with one effective skill set and once-only hooks, requiring a native precedence probe and possibly shared event state. | The goal requires both scopes but does not settle simultaneous activation. Native hooks from different sources merge; name precedence alone does not prove deduplication. This changes the install, update and hook lifecycle contract and needs owner input before build. | open | yes |
| D9 | Does the general installer change? | Keep the adapter opt-in and document it from README; no new automatic `install.sh` branch | Mirrors the Codex adapter's explicit installation boundary and avoids changing other harnesses for a capability they do not use. Existing bootstrap composes with the new command. | assumed | |
| D10 | Who owns native scheduling, plugins and permissions? | Antigravity's own controls; jplugin ships no watcher, update daemon, permission grant or subagent extension | Follows the native-feature direction in #667 and merged #676. Wider cleanup belongs to that issue, not this adapter. | user | |
| D11 | Which ledger session identity is used? | Actual exposed conversation ID, otherwise the existing per-session UUID fallback | Hook metadata is not a verified shell environment contract. Keeping the existing ledger schema avoids transcript ingestion and private telemetry work. | assumed | |
| D12 | Where does planning stop? | Persist spec, slice plan and rendered page, run `review-trigger`, then hand off for separate review | The coordinator owns cross-family spec review, owner decisions, the fresh build and publication; this session files no issue and opens no PR. | user | |

## Acceptance Criteria

- AC1: All 45 current canonical skills and their referenced files survive native packaging without rewritten skill bodies; `/sync` is fully accessible through a main body of at most 24,000 UTF-8 bytes plus its relative post-sync reference, and its parsed roots and settings merge still pass existing regression checks.
- AC2: SessionStart uses the supplied project directory rather than plugin CWD, handles nested paths and Git worktrees, emits only the exact camelCase injection envelope, preserves Unicode, and uses the existing conversation guard; invalid, ambiguous and timed-out invocations fail visibly. Native adoption refreshes the existing git gate only in an adopting project.
- AC3: Stop executes the shared unpushed-commit warning in project CWD, sends warnings to stderr and returns exactly an empty decision; repeated Stops never request continuation, trigger pushes or pretend to be compaction events, and child failures remain nonzero.
- AC4: Package mode creates a relocatable complete runtime root with native root-level hook declarations, a version derived from the release manifest and no repeated project rules; real `agy plugin validate --strict --json` reports zero errors and warnings for it.
- AC5: User-scope and explicit workspace installs are repeatable, preview writes nothing, an unchanged reinstall is a no-op, a validated update replaces only an owned unedited snapshot, collisions preserve files, and validation/promotion failures retain the old install or actionable recovery backup.
- AC6: Antigravity finds workspace skills and shared references from repository root, nested CWD and a moved checkout; user-scope skills work in a project without `.agents/`. Project-owned skills and `AGENTS.md`/`GEMINI.md` survive unchanged and native trust is never granted by the installer.
- AC7: Scaffold and `/sync` retain their current managed-file and retirement behavior, preserve unrelated native manifests and hook files, and explain the explicit Antigravity install sequence without automatically creating or enabling a bundle; no generated `GEMINI.md` duplicates instructions.
- AC8: Routing guidance uses actual available native tools or a fresh CLI process, states how known effective model settings are carried across that process, rejects unprovable floors and guessed aliases, and reuses the existing ledger session fallback without schema or Codex/Pi mapping changes.
- AC9: README and instruction vocabulary cover native validation, both scopes, updates, relocation, trust, rollback, unsupported lifecycle events and the settled D8 policy; existing Claude, Codex and Pi regression tests pass with no extra hook registration or skill copies added for those harnesses.
- AC10: Public e2e evidence records real `agy` discovery and skill execution in separate isolated workspace and user-scope sessions, including installed `/slice` and plan rendering, exact skill paths sanitized to placeholders, a native SessionStart injection and Stop result, and a fresh-context read-only review or an explicit blocked capability. Fixture-only results do not satisfy this criterion.
- AC11: Before/after tests preserve third-party named hooks and all shared registries byte-for-byte across install, preview, reinstall and update; D8's chosen mixed-scope behavior has an executable regression case, and public artifacts contain no private identifiers or personal paths.

## Implementation Paths

```tree
antigravity/
  plugin.json  + native metadata source, generated version comes from the release manifest
  hooks.json  + native named event declarations
scripts/
  install-antigravity.py  + one standard-library package and scope installer
  scaffold-project.sh
.agents/hooks/
  antigravity.py  + JSON and project-directory adapter
  session-start.sh  ~ recognize adopting native projects under an explicit harness hint
  session-stop.sh
.agents/skills/sync/
  SKILL.md  ~ progressive disclosure and native ownership guidance
  references/
    post-sync.md  + extracted post-sync detail, delivered with the canonical skill
.agents/references/
  model-routing.md  ~ conservative native capability guidance
.agents/skills/build/references/
  harness-dispatch.md  ~ native clean-context dispatch fallback
  run-ledger.md  ~ Antigravity session identity and existing UUID fallback
project-template/
  AGENTS.md  ~ explain native instruction discovery and explicit setup
AGENTS.md  ~ harness vocabulary, one shared instruction file
README.md  ~ explicit native package, scope and lifecycle runbook
tests/
  test-antigravity-payload.sh  + completeness, native validator and body-size checks
  test-antigravity-hooks.sh  + strict envelopes, CWD, timeout and advisory Stop
  test-antigravity-install.sh  + package, ownership, preview, update and recovery
  test-antigravity-workspace.sh  + bootstrap, nested discovery and sync preservation
  test-antigravity-routing.sh  + capability boundaries, ledger identity and documented commands
  test-antigravity-e2e.sh  + isolated live-harness walkthrough driver
  test-syncable-paths.sh  ~ preserve guards around extracted sync references
  test-doc-conventions.sh  ~ follow relocated prose without weakening parsed-contract checks
tasks/
  e2e-log.md  ~ public live-harness evidence for both scopes
```
