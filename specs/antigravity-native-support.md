---
implementation_paths:
  - antigravity/antigravity.py
  - antigravity/hooks.json
  - scripts/install-antigravity.py
  - scripts/verify-antigravity.sh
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
  - tests/test-doc-conventions.sh
  - tests/test-sync-managed-block.sh
  - tests/test-task-files-migration.sh
  - tests/test-install-sh.sh
  - tests/test-instruction-budget.sh
  - tasks/e2e-log.md
---

# Spec: Native Antigravity support

> Origin: prompt · Designed 2027-01-01 · Review status: **draft**
> Visual: specs/antigravity-native-support.plan.html
> Review: run 1 · 13 findings — 13 applied, 0 declined, 0 open · spec 280de0759c72 · antigravity-native-support.review.md

## Summary

Antigravity (`agy`) discovers jplugin through a native plugin projected from the canonical `.agents/` runtime and existing release manifest. A separate installer targets either the user's plugin directory or a project's `.agents/plugins/jplugin/`, preserving the same skill-relative runtime layout. Antigravity-only adapter code stays under `antigravity/` and enters only the native bundle; shared hook registries and other harness installations stay untouched. The owner selects one active jplugin scope per session, user or workspace, without an extra deduplication layer (D8).

## Problem

Antigravity users need project and user-scope access to jplugin without Claude Code extension import. The current plugin is not natively loadable by `agy`, and native hook JSON and process CWD differ from the shared shell hooks' assumptions. This change adds the adapter and evidence; the broader native-feature cleanup in issue #667 remains separate work.

## Constraints

| Constraint | Value | Source | Detected by |
|---|---|---|---|
| Canonical source | One authored skill tree, `.agents/`; identity and release metadata remain in `.claude-plugin/plugin.json` | user | Payload and manifest projection comparisons |
| Harness separation | No Antigravity-only code is added to `.agents/hooks/`; existing Claude/Codex/Pi installers remain unchanged | user | Package assertions and existing install regressions |
| Runtime layout | A skill reaches `../../references`, `../../hooks` and `../../git-hooks` inside its own install | user | Relocated installed-script executions |
| Native contract | Baseline `agy` 1.6.6; real generated bundle passes strict validation with zero errors and warnings | user | Explicit live verification, separate from CI stubs |
| Skill completeness | Every current canonical skill is included; every skill body is at most 24,000 UTF-8 bytes | inferred | CI byte checks, byte comparisons and native release check |
| Registry ownership | No writes to shared `hooks.json`, `skills.json`, `plugins.json`, `config.json`, authentication or permission settings | user | Fixture snapshots before and after installer operations |
| CI independence | Every new `tests/test-*.sh` runs with `REQUIRE_ALL=1` without a real `agy` executable, login or network and without skips | inferred | Existing CI discovery plus deterministic PATH stubs |
| Scope choice | Installation is explicit; `install.sh`, scaffold and `/sync` never silently install or enable Antigravity | inferred | Bootstrap regressions and preview assertions |
| Hook budget | Child timeout 10 seconds, host event timeout 20 seconds | inferred | Timeout tests and declaration checks |
| Public artifacts | No personal paths, emails, private names, credentials, transcript bodies, tokens or cost figures | user | Artifact inspection and sanitized e2e evidence |

## System design

### Current state

The planning base is `af54ab01`, release 1.8.113, matching freshly fetched `origin/master` at initial pre-flight. Merged #693 supplies the user-scope Codex/Pi walkthrough precedent; #691 and #679 simplify model ownership, and #676 leaves scheduling to the harness. Open #667 covers broader native-feature cleanup; no existing native Antigravity adapter covers this change. The checkout has no `docs/conventions.md`.

```text
.agents/skills, references, hooks, git-hooks    canonical runtime
.claude-plugin/plugin.json:2-10                identity, version, Claude skill entry
hooks/hooks.json:3-5                           Claude lifecycle declarations
scripts/install-codex.sh:82-103                canonical copy plus separate Codex adapter and hook pin
codex/hooks/session_start.py:26-65             existing wire-format adapter pattern
scripts/scaffold-project.sh:25-37              copy only missing project-template files
.agents/skills/sync/SKILL.md:16-27              managed rules, retired project payload copies
scripts/agent_policy/policy.py:218-222          Codex-only policy resolver
scripts/release-plugin-version.sh:24            Claude payload paths exclude harness-specific adapters
```

Local CLI help confirms `agy --no-server`, print mode, session-level `--model` and `--effort`, `plugin list --json` and `plugin validate --strict --json`. The bundled `agy-customizations` skill's `docs/plugins.md`, `docs/hooks.md` and `docs/json_configs.md` establish native discovery and wire formats; these are external documentation paths, not files in this repository. Native plugins load root-level `hooks.json` directly. Workspace plugin declarations cannot reference paths outside the workspace.

The initial full-tree native probe finds 45 skills but warns that `/sync` has a 39,142-byte body and truncates after 24,000 bytes. Its pre-Step-6 body is 21,126 bytes, so Step 7 and Edge Cases cannot remain in full alongside new links. A second isolated native probe confirms that projecting `.claude-plugin/plugin.json` with only `skills` removed passes strict validation with exit 0, no errors and no warnings. `agy plugin list --json` returns an array whose entries expose `name`, `enabled`, `version` and `path`; it exposes no verified import-provenance discriminator.

### Ownership

| Component | Owns (source of truth for) | Reads |
|---|---|---|
| `.agents/` | Shared workflow text, runtime siblings and shell behavior | Selected project files |
| `.claude-plugin/plugin.json` | Plugin identity, description, author, repository, license and version | Existing release workflow |
| `antigravity/antigravity.py` (NEW) | Native JSON, project selection and ownership-to-environment translation | Hook payload and installed ownership record |
| `antigravity/hooks.json` (NEW) | Native event declarations | Relative installed adapter command |
| `scripts/install-antigravity.py` (NEW) | Native projection, exact ownership record and safe scoped installation | Canonical payload, release manifest and native adapter |
| Shared SessionStart hook | Adoption-dependent warnings and git-gate refresh | Explicit Antigravity adoption hints, or unchanged existing harness checks |
| Antigravity | Discovery, trust, enablement, naming and available tools | Native bundle, project rules and user settings |
| Project | Team instructions and project-owned skills, manifests and hooks | Installed workflow |

### Interaction

```flow
caption: A projected native bundle reuses shared behavior without another metadata source
operator -> installer (new) : (1) sync explicit local request
installer (new) -> canonical sources : (2) sync stage payload and project release manifest
installer (new) -> native validator : (3) sync strict validation
installer (new) -> native bundle : (4) sync promote one destination
native discovery -> native bundle : (5) sync trusted customization load
native discovery -> native adapter (new) : (6) sync camelCase event JSON
native adapter (new) -> shared shell hook : (7) sync normalized input, project CWD and adoption hints
native adapter (new) -> native discovery : (8) sync native result JSON
```

| Arrow | Mode | On failure or timeout | On duplicate |
|---|---|---|---|
| 1-4 | Synchronous local IO and subprocesses | Nonzero diagnostic; validator and inventory time out after 30 seconds; no promotion before validation | Identical installed tree is unchanged; package mode never replaces an existing path |
| 5 | Native discovery | Native host reports load errors; untrusted workspace hooks can remain inactive | Skill precedence is native; D8 supports one enabled jplugin source per session |
| 6-8 | Synchronous event, child limit 10 seconds | stderr diagnostic and nonzero status; host fails open | SessionStart translates the conversation ID into the existing guard; Stop is advisory and repeatable |

### Failure unit

One install owns one destination and its sibling staging and backup paths. Staging and validation precede promotion. A caught replacement error restores the old directory; a crash leaving the fixed backup makes the next invocation refuse with restore guidance rather than deleting recoverable data. Registry writes do not participate because there are none.

One hook owns one event. Invalid JSON, unresolved CWD, missing interpreter, timeout or child failure cannot become a successful empty result. Antigravity's fail-open behavior is explicit: this adapter is not an enforcement boundary, and advisory Stop cannot hold the loop open.

## Behavior

### Canonical sync split

All content from `### Step 6 — Post-Sync` through EOF, including every Step 6.x, **Step 7** and **Edge Cases**, moves to `.agents/skills/sync/references/post-sync.md`. The main skill keeps its existing Step 6, Step 6.x, Step 7 and Edge Cases headings as brief instructions to read the matching reference section. Its main Step 6 instruction says to load the reference before continuing; these stubs preserve section citations without duplicating command bodies. Steps 1-5, the machine-parsed Syncable Paths block and the Step 5 settings-merge heredoc remain in the main document. The complete main body, including stubs and native ownership guidance, stays at or below 24,000 UTF-8 bytes.

`<this skill>` in the reference continues to mean the directory of the loaded `/sync` skill, not its `references/` directory. Internal commands and payload paths therefore retain the existing install-relative semantics.

The existing tests change only their readers: `test-sync-managed-block.sh` reads post-sync bodies from the reference while still extracting Step 3 from the main skill; `test-task-files-migration.sh` reads Step 6.5.1's executable block and migration prose from the reference; `test-install-sh.sh` reads Step 7's graphify commands from the reference while retaining the main installer cases; `test-instruction-budget.sh` adds that exact reference to its narrow legacy-path allowlist. `test-doc-conventions.sh` checks main-only parsed tokens where they remain and post-sync tokens where they move. `test-syncable-paths.sh`, settings-merge and retirement-guards remain regression checks, with no behavior weakened to pass extraction.

### Native package

`python3 scripts/install-antigravity.py --package NEW_DIRECTORY` produces a new self-contained native bundle. `NEW_DIRECTORY` must not already exist, including an empty directory or dangling symlink, and its parent must already exist as a real directory. Package mode writes the same ownership record as scoped installs, but never replaces a prior package; reruns against an existing path exit 1 without mutation.

The bundle root `R` contains canonical `skills/`, `references/`, `hooks/`, `git-hooks/` and `graphify.pin`. It additionally contains `hooks/antigravity.py` copied from `antigravity/antigravity.py`, `hooks.json` copied from `antigravity/hooks.json`, and `plugin.json` projected from `.claude-plugin/plugin.json` with only the Claude `skills` key removed. There is **no checked-in `antigravity/plugin.json`**, no Antigravity adapter in the canonical hook directory, and no duplicated project rule file. Existing canonical skill bytes are unchanged by projection.

Strict validation invokes `agy plugin validate <staging-directory> --strict --json` with a 30-second timeout. Success requires exit 0 and a JSON report with a `findings` array containing no `error` or `warning`; malformed reports fail, and informational notes are allowed.

The packager also copies `.agents/graphify.pin` to `R/hooks/graphify.pin`, matching the established Codex hook-sibling layout. Both generated copies equal the canonical pin. The shared hook's current fallback at `.agents/hooks/session-start.sh:685-692` can therefore read it without a new graphify resolver or an Antigravity-specific shared branch. A relocated bundle with a correctly versioned graphify stub must not report `code graph: broken` merely because its pin is missing.

### Scoped installation, preview and conflicts

With no scope flag the installer selects `Path.home() / '.gemini/config/plugins/jplugin'`. `--workspace REPOSITORY` requires an existing real directory that resolves exactly to `git -C REPOSITORY rev-parse --show-toplevel`; a nested directory, non-Git directory, bare repository or path lacking a worktree fails with exit 1. A linked worktree whose `.git` is a file is valid. The workspace target is `REPOSITORY/.agents/plugins/jplugin`. Package and workspace modes are mutually exclusive; unknown flags or invalid combinations exit 2 before probes or writes.

`--preview` selects and inspects the same target, reports create, unchanged, update or refusal, and writes no files or temporary directories. Collision or recovery refusal exits 1; otherwise preview exits 0. It reports missing `agy` or Bash as unvalidated preview prerequisites and does not claim native validation. Actual package/install requires Python 3, Bash and `agy`; the invoking shell reports an unavailable `python3` before the script can start, while missing Bash or `agy` produces installer exit 1 before any staging or target change.

For an actual scoped install, a read-only `agy plugin list --json` probe precedes staging. Preview performs this probe only when `agy` is available. The result must be an array of objects with string `name` and `path` and boolean `enabled`; optional `version` is informational. A malformed result, failed command or 30-second timeout exits 1 without mutation. For each entry named `jplugin` outside the selected target that lacks this installer's recognized ownership record, stderr says `possible Claude-import or unmanaged jplugin at <path>; inspect agy plugin list and disable the unwanted copy before use`. This conservative warning is not proof of import provenance, does not remove or disable anything, and does not change a successful install's exit 0. An unowned selected target remains a collision and exits 1. Both scopes may be installed, but the user chooses one enabled jplugin source per session under D8; the installer does not read or rewrite host enablement state.

A scoped install creates an absent destination or replaces an owned unedited snapshot. The complete on-disk file set, bytes and record are checked before a repeat or update: added, missing, modified or symlinked payload files refuse replacement, and identical content writes nothing. No force-overwrite option, recursive personal-file pruning or ambient harness autodetection is added.

Staging uses a fresh sibling directory with prefix `.<target-name>.jplugin-stage-`. The fixed backup is the sibling `.<target-name>.jplugin-backup`, for example `.jplugin.jplugin-backup`. Any pre-existing backup causes refusal before writes, naming both backup and target and instructing the operator to preserve the target if present and restore the backup by rename before retrying. After validation, a replacement renames the old target to that backup, promotes staging, and removes the backup only after successful promotion. Caught promotion failures restore the backup; restoration failures leave both paths named in the error. A first install failure removes only its own staging. No recovery path discards an old backup automatically.

### Native hooks and project adoption

The adapter is invoked as `python3 hooks/antigravity.py` from the plugin root. It reads stdin once, validates consumed fields, tolerates additional host input keys, and accepts only `SessionStart` or `Stop`. A nonempty `conversationId` is required. It prefers a valid absolute existing `cwd`; only when `cwd` is absent may exactly one absolute existing directory in `workspacePaths` supply it. An invalid supplied `cwd` or ambiguous workspace list is an error, never a fallback guess. It resolves Git worktrees to their root; outside Git it retains the valid selected directory.

Each child runs the existing shared shell script in that project directory with `JPLUGIN_ROOT=R`, `JPLUGIN_HARNESS=antigravity` and `JPLUGIN_AGY_WORKSPACE_OWNED=0` or `1`. The adapter overrides ambient values of all three. It sets the ownership hint to `1` only when the selected project has `.agents/plugins/jplugin/plugin.json` naming `jplugin` and `.jplugin-install.json` passing the exact record's structure, schema, plugin identity, version-equality and safe-path checks below. This is an ownership check, not a runtime rehash of the whole payload. Missing or invalid records set the hint to `0`; malformed JSON is diagnosed on stderr, and host execution remains advisory. Installation integrity is the installer's full file-set and hash comparison.

At the shared hook's adoption block, the existing unconditional `.agents/skills` check is replaced by this explicit harness split; the existing `plugin_enabled_here` function and other-harness path remain intact:

```bash
ADOPTING=0
if [ "${JPLUGIN_HARNESS:-}" = "antigravity" ]; then
  if grep -qF -- "$BLOCK_BEGIN" AGENTS.md 2>/dev/null \
      || [ "${JPLUGIN_AGY_WORKSPACE_OWNED:-0}" = "1" ]; then
    ADOPTING=1
  fi
else
  [ -d .agents/skills ] && ADOPTING=1
  if [ "$ADOPTING" = "0" ] && plugin_enabled_here; then
    ADOPTING=1
  fi
fi
```

The adapter, not Bash, parses the record; Bash checks only the exact ownership hint and marker. In an Antigravity project, `.agents/skills/` by itself never proves adoption. A project with only personal native skills and no managed block or owned plugin gets no missing-managed-block warning or pre-push refresh. A managed block or a recognized workspace bundle enables existing adoption behavior. The separate template-self-check remains intact.

SessionStart passes normalized shared input `{"source":"startup","session_id":"<conversationId>"}`, so the existing conversation guard still applies, and serializes only the native injection result below. Stop calls shared `session-stop.sh`, sends advisory text to stderr and returns an empty native decision. It never returns `continue`, runs tests, pushes or fabricates compaction. Child failure or timeout emits stderr and exits nonzero with no successful JSON result. Antigravity has neither `PreCompact` nor `SessionEnd`; explicit checkpoint skills remain available.

### Bootstrap, routing and ledger anchors

Workspace bundle installation is an explicit snapshot under `.agents/plugins/jplugin`, not a revival of retired top-level `.agents/skills`, `.agents/references` or `.agents/hooks`. Updating it is an explicit installer rerun. Teams may deliberately commit a public snapshot; the installer neither stages files nor changes ignore rules. Project-owned skills and native manifest/hook files remain untouched.

Scaffold retains its current copy-only implementation. In `project-template/AGENTS.md`, the setup paragraph explains native `AGENTS.md` discovery and the separate installation command; existing `GEMINI.md` remains project-owned. In `/sync` the native ownership note is added to the existing Layered Configuration Model prose, outside its machine-parsed Syncable Paths block. Post-sync text explains that native `.agents/plugins`, `.agents/plugins.json`, `.agents/skills.json` and `.agents/hooks.json` are outside retirement roots. Sync changes only its managed `AGENTS.md` block, preserving the project suffix and existing native files; it does not promise that a requested `/sync` leaves the entire instruction file unchanged.

A **model-tier floor** is the minimum allowed model capability tier for a dispatch, such as Planner for spec review or Builder for an escalated fix; see `.agents/references/model-routing.md` § *Floors*. Ceiling means the parent's effective model without a fixed cap. A floor is unprovable when the session has no verified capability mapping showing its actual model meets that minimum and no verified stronger route; that dispatch returns BLOCKED rather than guessing an alias.

Document edits have exact anchors and preserve existing parsed shapes:

- `.agents/references/model-routing.md`: add `### Antigravity dispatch` under existing `## Agents`, after `### Codex dispatch` and before `## Rules`; add one Antigravity bullet within existing `## Rules`. Keep the fixed `##` set `Tiers`, `Ceiling`, `Floors`, `Agents`, `Rules`, and keep the existing four-column tier dispatch table unchanged, including its Pi row endings.
- `.agents/skills/build/references/harness-dispatch.md`: add `### Antigravity Dispatch` after `### Codex Dispatch`, before `## Coordinator-owned batches`.
- `.agents/skills/build/references/run-ledger.md`: add Antigravity's identity paragraph under existing `## The session`, before `## The callers`.
- `AGENTS.md`: edit the existing prose paragraph under managed `## Skills`; preserve every managed `##` heading, all parsed contract lines, the single literal namespace-mapping sentence and the 200-line/16-KiB limits. State that Antigravity uses the effective names shown by native `/skills`, including native disambiguation when a builtin has the same name; do not assert an unverified plugin slash alias. Add no duplicate `GEMINI.md` or below-marker harness instructions.
- README: add a native Antigravity setup subsection beside existing harness setup, with exact installer and live-check commands, trust/update/rollback guidance and the settled single-active-scope policy (D8).

Use native clean-context tools when the actual session exposes them, otherwise a fresh `agy --no-server -p ... --mode plan` process with known effective model/effort carried explicitly through session flags. A new process does not implicitly inherit its parent. Unknown model settings, an unprovable model-tier floor or unavailable permissions produce BLOCKED; no new agent catalogue, Codex provider extension, Pi map, guessed Gemini alias or unsupported per-child flag is introduced. The ledger records an actually exposed conversation ID or its existing UUID-on-first-write fallback, reused in build and wrap-up. A hook payload does not invent a shell environment export; no ledger schema or transcript parser changes.

### CI verification versus live release evidence

Every new `tests/test-antigravity-*.sh` is an ordinary CI-safe test with controlled PATH stubs for `agy`, graphify and optional executables. Stubs pin argv, JSON shape, success, warning, error and timeout outcomes; they do not claim native loader behavior. These tests execute real packaging, ownership, CWD, serializer and rollback logic, and never skip or require a live login. Slice 1's payload test checks canonical byte limits and reference delivery only; package and validator-invocation tests arrive after the producer exists.

Real native validation and model sessions live only in `scripts/verify-antigravity.sh`, outside `tests/test-*.sh` discovery. Its interface is `bash scripts/verify-antigravity.sh PREPARED_FIXTURE_ROOT`. The root contains two separate prepared/authenticated homes, `workspace-home` and `user-home`, plus Git fixtures `workspace-project` and `user-project`; no credentials are copied from or published out of the operator's real home. The driver sets HOME for each invocation, installs only the matching scope, runs actual strict package validation, starts sessions from root and nested CWD, tests a relocated workspace bundle and user scope with no project `.agents/`, and writes raw results only below `PREPARED_FIXTURE_ROOT/results`. Missing prerequisites or authentication exit nonzero with BLOCKED; there is no CI skip route.

AC6 deliberately covers filesystem layout, relocated script execution and preservation through CI fixtures, not proof of Antigravity discovery. AC10 separately requires real loader and session evidence, including effective skill names/paths, installed `/slice`, plan rendering, native SessionStart injection and Stop result, and a clean-context review or an explicitly blocked delegation capability. Missing actual discovery or hook delivery blocks AC10. Only sanitized results are added to `tasks/e2e-log.md`; a stub result is never labeled native evidence.

## Inputs

- Canonical runtime, existing release manifest, native adapter and event declarations.
- Explicit package or scope flags, selected project directory and ownership record.
- Native event metadata and `PLUGIN_ROOT`; `PLUGIN_DATA` is not required.
- Read-only plugin inventory for conservative unmanaged-copy diagnostics.

## Outputs

- One new package or installed owned snapshot with relative commands and public metadata.
- One strict event-specific JSON result on successful stdout; diagnostics on stderr and meaningful exit status.
- Updated harness guidance, CI-safe tests and separately obtained live evidence.

## Edge Cases

- Unicode and spaces use subprocess argv and UTF-8 JSON; payload values never become shell source.
- Empty package destination already exists, or an installed target is unowned, edited, has extra files or is a symlink: refuse without mutation.
- Unknown ownership schema, malformed hash map or unsafe path: refuse installed replacement; never infer ownership from plugin name alone.
- Matching old owned snapshots can lose retired files only through whole-snapshot replacement after verification of the complete old file set.
- Pending recovery backup, validator failure, promotion failure and restoration failure follow the exact transaction rules above.
- Missing `agy`/Bash prevents actual installation; preview reports unmet prerequisites without claiming validation; missing Python is a launch failure.
- A non-Git workspace or nested workspace argument refuses, while a linked worktree root is accepted.
- Untrusted native workspace hooks may stay inactive until native trust is granted; no installer grants trust or edits enablement.
- A possible imported/unmanaged copy warns conservatively without deletion; when both owned scopes are installed, the user enables only one jplugin source per session, with no deduplication layer.

## Component contracts

### Installer and projected metadata

```text
python3 scripts/install-antigravity.py [--preview] [--workspace REPOSITORY | --package NEW_DIRECTORY]
projected_plugin = json_load('.claude-plugin/plugin.json') minus the top-level 'skills' member
```

| Aspect | Contract |
|---|---|
| Success | 0 for package, install, unchanged or non-refusing preview |
| Expected failure | 1 for prerequisite, validation, inventory, ownership, directory or IO failure; 2 for CLI usage |
| Idempotency | Exact source bytes plus destination and complete recorded old file set; package mode always requires absence |
| Promotion | Fresh sibling staging, strict validate, fixed sibling backup, rollback; one destination is the failure unit |
| Compatibility | Existing manifest and all other harness installers unchanged; no second metadata template |

### Ownership record and adoption boundary

The complete JSON shape of `.jplugin-install.json` is:

```json
{
  "schema": "jplugin-antigravity/1",
  "plugin": "jplugin",
  "version": "1.8.113",
  "files": {
    "plugin.json": "<64 lowercase hexadecimal SHA-256 characters>",
    "hooks/antigravity.py": "<64 lowercase hexadecimal SHA-256 characters>"
  }
}
```

The version is the projected manifest's semver, not the example literal. `files` contains **every regular bundle payload file**, including native declarations and both graphify pins, but excludes the record itself. Keys are nonempty normalized repository-style relative POSIX paths: no absolute path, empty/dot/dot-dot component, backslash, duplicate or symlink. Hashes use `hashlib.sha256(file_bytes).hexdigest()`. Unknown top-level keys, wrong types, unknown schema/plugin, version mismatch, malformed hashes or a missing/extra/edited installed file refuse installer replacement. The adapter validates structure, identity, version equality and paths only, then exports the exact scalar ownership hint; no extra shell JSON parser or shared schema module is added.

```text
adapter -> shell env:
  JPLUGIN_ROOT=<resolved bundle root>
  JPLUGIN_HARNESS=antigravity
  JPLUGIN_AGY_WORKSPACE_OWNED=0 or 1
adapter -> SessionStart stdin:
  {"source":"startup","session_id":"<nonempty conversationId>"}
adapter -> Stop stdin:
  {}
```

### Native event declarations and adapter wire contract

`antigravity/hooks.json` has this exact structure, with no outer `hooks` wrapper:

```json
{
  "jplugin": {
    "SessionStart": [{"type":"command","command":"python3 hooks/antigravity.py","timeout":20}],
    "Stop": [{"type":"command","command":"python3 hooks/antigravity.py","timeout":20}]
  }
}
```

Input is a JSON object with required `hookEventName` in `{SessionStart, Stop}` and nonempty string `conversationId`. Optional `cwd` is an absolute directory string; optional `workspacePaths` is an array of absolute directory strings. The absent-CWD fallback requires exactly one such path. Optional `transcriptPath`, `artifactDirectoryPath` and `modelName` and unknown future input keys are ignored, not opened or echoed.

```text
SessionStart success:
  {"injectSteps":[{"systemMessage":{"systemMessage":"<shared banner>"}}]}
SessionStart success with no banner:
  {"injectSteps":[]}
Stop success:
  {"decision":""}
Error:
  no successful stdout result; actionable stderr; exit 1
```

Only those output fields are emitted; encoding is UTF-8. The adapter's entry point is `main() -> int`, with an internal validated event carrying the selected project directory and conversation ID before child invocation. Ordinary input validation is explicit, no payload value is shell-evaluated, child status is checked, and timeout is an error. The producer and consumers use the schemas above; no schema is inferred from test fixtures after the fact.

```sequence
caption: Ownership producer lands before hook adoption consumes its record
participant operator
participant installer
participant validator
participant adapter
participant shared
operator -> installer : explicit local package or scope
installer -> installer : project manifest and write exact ownership schema
installer -> validator : strict validation, bounded sync call
alt validation succeeds
validator --> installer : exit 0
installer --> operator : promoted or unchanged snapshot
operator -> adapter : native event JSON
adapter -> adapter : validate record, derive scalar adoption hint
adapter -> shared : project CWD, exact env, normalized stdin
shared --> adapter : banner or advisory text
adapter --> operator : strict native result
else validation or promotion fails
installer --> operator : nonzero and preserved old snapshot or named recovery backup
end
```

## Data models

There is no new task, routing or ledger entity. Metadata is a projection, the exact ownership record is the installer's source of installation provenance, and the hook's scalar ownership hint is a derived event-local value. No absolute clone path, credential or transcript identifier enters a bundle record.

| Observed installation state | Allowed transition | Guard |
|---|---|---|
| Absent target, no backup | Staged then installed | Complete payload and strict validation |
| Owned and unchanged | Unchanged or replaced | Exact known schema and matching full file set and hashes |
| Owned but edited or augmented | Refused | Added, removed or changed file reported |
| Unowned, unknown schema or symlink | Refused | Name alone is never ownership |
| Fixed backup present | Refused with restore instructions | Recovery data is never overwritten |

An unvalidated activation, silently truncated skill, lost personal file, wrong project CWD and mixed text/JSON stdout are invalid states prevented respectively by staging, byte checks, exact ownership checks, validated subprocess CWD and one native serializer. First-install rollback removes only the created snapshot; update rollback restores the old snapshot. Native disable/uninstall controls remain native; no shared registry migration is required.

## Risks

| ID | Risk | Likelihood | Impact | Mitigation | Slice |
|---|---|---|---|---|---|
| R1 | Sync truncation or broken moved test readers | H | H | Full tail extraction, explicit reader surface and main-body cap | 1 |
| R2 | Hook reads the plugin as the project | M | H | Native transport tests with nested paths and worktrees | 2 |
| R3 | Package passes a stub but native loader rejects it | M | H | Explicit real-validator and session release gate | 8 |
| R4 | Snapshot update loses edits or recovery data | M | H | Exact file-set ownership, fixed backup and rollback fixtures | 4 |
| R5 | Both enabled scopes cause duplicate hooks | M | H | Document the owner-selected single active scope per session; simultaneous enabled sources are unsupported, with no deduplication layer | 8 |
| R6 | Documentation breaks pinned shapes or invents model aliases | M | M | Exact anchors and existing citation, agent and tier tests | 6 |
| R7 | Personal native skills cause false adoption | M | H | Explicit harness branch and adapter-derived ownership hint | 4 |

## Build Order

Sizing: 8 slices. Ceiling: per `slice/references/sizing.md`. Over: slice 1 touches eight files across seven systems because one atomic tail extraction must update six independently pinned test readers without leaving the suite broken; slice 3 spans three systems because package construction needs installation and payload assertions; slice 4 spans five systems and exposes a CLI plus its hook consumer because the exact ownership producer already exists and installation/adoption need one coordinated integration checkpoint; slice 5 spans three systems for sync, seed instructions and workspace assertions; slice 6 spans three systems for shared routing, build references and their test; slice 7 spans three systems for shared instructions, README and the existing feature test; slice 8 spans three systems for the explicit live driver, installer preservation tests and public evidence. No slice exceeds eight files or three ACs. Slice 2 stays within the ceiling.

D8 is settled on the owner's Option A: each scope is supported separately, and the user chooses one enabled jplugin source per session. The existing eight slices implement that contract without deduplication or an executable mixed-scope runtime promise.

Producer ordering is explicit: Slice 1 tests only canonical body completeness and delivered references, without a packager or native executable. Slice 2 adds wire transport and event declarations, with ownership hint zero in its fixtures; it does not implement ownership-record consumption or shared native adoption. Slice 3 writes the exact record schema in package mode before Slice 4 adds scoped replacement, record consumption and the shared Bash adoption branch. Real native validation and discovery occur only in Slice 8, outside suite auto-discovery.

| # | Slice | Delivers | Surface | Blocked by | ACs | Test first | Verify | Size |
|---|-------|----------|---------|------------|-----|------------|--------|------|
| 1 | Complete native skill bodies | Moves the complete sync tail into its reference, preserves parsed early blocks and updates every affected existing reader | `.agents/skills/sync/SKILL.md`, `.agents/skills/sync/references/post-sync.md`, `tests/test-antigravity-payload.sh`, `tests/test-doc-conventions.sh`, `tests/test-sync-managed-block.sh`, `tests/test-task-files-migration.sh`, `tests/test-install-sh.sh`, `tests/test-instruction-budget.sh` | — | 1 | 1 | `REQUIRE_ALL=1 bash tests/test-antigravity-payload.sh`; `bash tests/test-doc-conventions.sh`; `bash tests/test-sync-managed-block.sh`; `bash tests/test-task-files-migration.sh`; `bash tests/test-install-sh.sh`; `bash tests/test-instruction-budget.sh`; `bash tests/test-syncable-paths.sh`; `bash tests/test-sync-settings-merge.sh`; `bash tests/test-sync-retirement-guards.sh` | 8 files · 7 systems · 1 AC |
| 2 | Native hook transport | Exposes exact event JSON, validated project CWD and normalized shared input without consuming an ownership record | `antigravity/antigravity.py`, `antigravity/hooks.json`, `tests/test-antigravity-hooks.sh` | — | 2, 3 | 2, 3 | `REQUIRE_ALL=1 bash tests/test-antigravity-hooks.sh`; `bash tests/test-session-start.sh`; `bash tests/test-session-stop.sh` | 3 files · 2 systems · 2 ACs |
| 3 | Relocatable native package | Exposes package mode with projected metadata, exact ownership record, correct hook-sibling pin and stubbed validator contract | `scripts/install-antigravity.py`, `tests/test-antigravity-install.sh`, `tests/test-antigravity-payload.sh` | 1, 2 | 4 | 4 | `REQUIRE_ALL=1 bash tests/test-antigravity-install.sh`; `REQUIRE_ALL=1 bash tests/test-antigravity-payload.sh`; `bash tests/test-plugin-manifest.sh` | 3 files · 3 systems · 1 AC |
| 4 | Safe scoped adoption | Adds exact installation transactions, prerequisite/CLI/inventory errors and record-derived native adoption after its producer exists | `scripts/install-antigravity.py`, `antigravity/antigravity.py`, `.agents/hooks/session-start.sh`, `tests/test-antigravity-install.sh`, `tests/test-antigravity-hooks.sh` | 3 | 5, 12, 13 | 5, 12, 13 | `REQUIRE_ALL=1 bash tests/test-antigravity-install.sh`; `REQUIRE_ALL=1 bash tests/test-antigravity-hooks.sh`; `bash tests/test-session-start.sh`; `bash tests/test-codex-install.sh` | 5 files · 5 systems · 3 ACs |
| 5 | Workspace bootstrap | Proves structural runtime and ownership-preserving bootstrap without claiming native discovery | `.agents/skills/sync/SKILL.md`, `.agents/skills/sync/references/post-sync.md`, `project-template/AGENTS.md`, `tests/test-antigravity-workspace.sh` | 4 | 6, 7 | 6, 7 | `REQUIRE_ALL=1 bash tests/test-antigravity-workspace.sh`; `REQUIRE_ALL=1 bash tests/test-antigravity-payload.sh`; `bash tests/test-install-sh.sh`; `bash tests/test-codex-install.sh`; `bash tests/test-sync-managed-block.sh`; `bash tests/test-syncable-paths.sh`; `bash tests/test-sync-retirement-apply.sh`; `bash tests/test-sync-retirement-guards.sh` | 4 files · 3 systems · 2 ACs |
| 6 | Conservative native dispatch | Adds native guidance at exact existing heading anchors and preserves routing, citation and session contracts | `.agents/references/model-routing.md`, `.agents/skills/build/references/harness-dispatch.md`, `.agents/skills/build/references/run-ledger.md`, `tests/test-antigravity-routing.sh` | 4 | 8 | — | `REQUIRE_ALL=1 bash tests/test-antigravity-routing.sh`; `bash tests/test-model-tiers.sh`; `bash tests/test-citations.sh`; `bash tests/test-agents.sh`; `bash tests/test-agent-policy.sh`; `bash tests/test-run-ledger.sh` | 4 files · 3 systems · 1 AC |
| 7 | Public native setup guide | Documents native effective names, both scopes and the single-active-scope policy while retaining instruction budgets | `README.md`, `AGENTS.md`, `tests/test-antigravity-routing.sh` | 5, 6 | 9 | — | `REQUIRE_ALL=1 bash tests/test-antigravity-routing.sh`; `bash tests/test-plugin-manifest.sh`; `bash tests/test-codex-install.sh`; `bash tests/test-install-sh.sh`; `bash tests/test-pi-models.sh`; `bash tests/test-instruction-budget.sh`; `bash tests/test-citations.sh` | 3 files · 3 systems · 1 AC |
| 8 | Native release evidence | Runs the explicit real-harness gate separately from CI and records sanitized results plus shared-registry preservation assertions | `scripts/verify-antigravity.sh`, `tests/test-antigravity-install.sh`, `tasks/e2e-log.md` | 7 | 10, 11 | — | `REQUIRE_ALL=1 bash tests/test-antigravity-install.sh`; `bash scripts/verify-antigravity.sh "$AGY_FIXTURE_ROOT"`; `/verify-evidence --scope e2e` | 3 files · 3 systems · 2 ACs |

All test-suite commands use `cached-suite.sh` as declared by the repository. The full suite remains reserved for the fresh build baseline and final wrap-up. No suite installs Antigravity or invokes the live driver. The operator sets `AGY_FIXTURE_ROOT` to the prepared isolated fixture described above; missing authenticated native evidence blocks Slice 8. Slice 8's AC11 tests preservation and privacy only, with no first-failing mixed-scope test. Every AC appears in exactly one slice.

Build prompt:

```
Invoke `/build` for `specs/antigravity-native-support.md`.
Plan: `## Plan: Native Antigravity support` in `tasks/plans/antigravity-native-support.md`, 8 slices, ready set 1, 2.
Files: antigravity/antigravity.py, antigravity/hooks.json, scripts/install-antigravity.py, scripts/verify-antigravity.sh, .agents/hooks/session-start.sh, .agents/skills/sync/SKILL.md, .agents/skills/sync/references/post-sync.md, .agents/references/model-routing.md, .agents/skills/build/references/harness-dispatch.md, .agents/skills/build/references/run-ledger.md, AGENTS.md, project-template/AGENTS.md, README.md, tests/test-antigravity-payload.sh, tests/test-antigravity-hooks.sh, tests/test-antigravity-install.sh, tests/test-antigravity-workspace.sh, tests/test-antigravity-routing.sh, tests/test-doc-conventions.sh, tests/test-sync-managed-block.sh, tests/test-task-files-migration.sh, tests/test-install-sh.sh, tests/test-instruction-budget.sh, tasks/e2e-log.md.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: D2 — Project the canonical runtime and existing release manifest; keep Antigravity-only adapter code separate from shared hooks.
D3 — Register native events only in plugin-root hooks.json; preserve shared registries.
D4 — Support explicit workspace snapshots in .agents/plugins/jplugin and default user-scope installation.
D5 — Adapt existing shared hooks; Stop remains advisory and returns an empty decision.
D6 — Move the complete sync tail into its canonical reference, retaining short heading links and parsed early blocks.
D7 — Preserve existing routing shapes; use verified model settings and return BLOCKED for an unprovable model-tier floor.
D8 — Support each scope separately; choose one enabled jplugin source per session, with no new deduplication layer.
D9 — Keep installation opt-in; existing general installer and scaffold behavior stays unchanged.
D10 — Leave scheduling, plugin management and permission controls to Antigravity.
D11 — Record an actually exposed conversation ID or the existing reused per-session UUID fallback.
```

## Decisions

| ID | Question | Decision | Why | Source | ADR |
|---|---|---|---|---|---|
| D1 | Which architecture skill applies? | `/system-design-planning` with the supplied decisions carried through `/grilling` | Native event, install and discovery contracts cross component boundaries; assumptions and constraints remain explicit. | assumed | |
| D2 | Native bundle or Claude extension import? | Project the canonical runtime plus separate native adapter and event declarations into a native bundle | Reuses the shared-core ADR at `tasks/solutions/architecture/claude-code-primary.md` and keeps adapter fixes outside other harnesses' installed core; the release manifest alone owns all plugin metadata. | assumed | yes |
| D3 | Where do event registrations live? | Only native plugin-root `hooks.json` | Avoids shared registry merges and Claude extension staging assumptions; preserves other named hooks by writing neither shared registry. | assumed | |
| D4 | How is workspace-only use installed? | Explicit self-contained snapshot in `.agents/plugins/jplugin`; user scope remains default | Workspace references cannot escape the workspace. This preserves retired top-level roots and avoids external symlinks; updates are explicit installer reruns. | assumed | yes |
| D5 | How is existing hook behavior reused? | Separate native JSON adapter calls shared shell hooks; Stop is advisory with an empty decision | Stop is not SessionEnd; returning continue would create an unwanted persistence loop. The adapter supplies exact project and adoption inputs. | assumed | |
| D6 | How is oversized sync made native-compatible? | Move Step 6 through EOF, including Step 7 and Edge Cases, into one canonical reference; retain short heading links | The main skill must stay below 24,000 bytes without dropping workflow behavior. Parsed early blocks stay in place, moved-reader tests follow their actual source. | assumed | |
| D7 | How broad is native model routing? | Conservative capability guidance under existing document anchors, no new provider map or personas | Session model flags do not prove per-child controls. A minimum model-tier floor must be verified, otherwise return BLOCKED; keep Codex/Pi tables and policy unchanged. | assumed | |
| D8 | Must user and workspace installs work when both are enabled in the same project? | Support each scope separately; document choosing one enabled jplugin source per session, with no new deduplication layer | The owner chooses Option A: a single active scope per session, user or project, is simpler and needs no extra deduplication layer. Simultaneous enablement is outside the supported contract. | user | yes |
| D9 | Does the general installer change? | Keep the adapter opt-in; existing install and scaffold commands remain unchanged | Preserves current harness behavior and composes the explicit new command with bootstrap rather than adding autodetection. | assumed | |
| D10 | Who owns native scheduling, plugins and permissions? | Antigravity; no watcher, updater, permission grant or subagent extension is added | Follows #667 and merged #676; broader cleanup is separate work. | user | |
| D11 | Which ledger session identity is recorded? | An actually exposed conversation ID, otherwise the existing reused per-session UUID fallback | Hook context does not invent a shell environment API; no transcript ingestion or schema change is needed. | assumed | |
| D12 | Where does this revision stop? | Preserve the recorded review, apply the owner's D8 settlement, re-slice, render and commit locally, then hand off the fresh build prompt | The coordinator starts the fresh-context build and owns publication; this planning revision runs no build, push or PR. | user | |

## Acceptance Criteria

- AC1: Every current canonical skill body meets the native byte limit; the complete sync tail, including Step 7 and Edge Cases, is accessible through its relative reference, the main body stays at most 24,000 UTF-8 bytes, and existing parsed-roots, settings-merge, migration and retirement checks retain their behavior.
- AC2: The native transport runs shared hooks in the validated project CWD, handles nested directories and worktrees, serializes only the exact UTF-8 native SessionStart envelope, translates the conversation ID for the existing guard, and visibly rejects invalid, ambiguous or timed-out invocations.
- AC3: Stop runs the existing shared advisory check, routes warnings to stderr and returns exactly an empty decision; repeated Stops never request continuation, push or fabricate compaction, and child failures remain nonzero.
- AC4: Package mode produces the complete relocatable runtime, byte-preserves every canonical skill file and the projected manifest except for removal of `skills`, stages the separate adapter and native root event declarations, writes the specified ownership record, and supplies equal root and hook-sibling graphify pins; CI verifies actual packaging with a validator stub and shared graphify behavior with a CLI stub, while real strict validation belongs to AC10.
- AC5: Both scoped installs are repeatable, non-refusing preview writes nothing, unchanged reinstall writes nothing, and update replaces only an owned unedited full snapshot; extra/missing/edited files, symlinks, collisions, package-mode existing paths, pending backup, validation failure, promotion failure and restoration failure preserve data with the specified status and recovery path.
- AC6: CI fixtures prove root and nested workspace layout, relocated installed `/slice` and plan-renderer execution, user-scope runtime with no project `.agents/`, preservation of project-owned skills and native manifests/hooks, unchanged instruction files during installation, and no native trust or enablement writes; this is structural and executable filesystem evidence, not native discovery evidence.
- AC7: Scaffold keeps existing files; sync changes only its managed instruction block while retaining the project suffix and unrelated native files, never revives retired top-level payloads or installs a native bundle, and leaves the canonical main body within the native limit after its setup note is added.
- AC8: Native dispatch and ledger guidance uses the exact existing heading anchors, preserves fixed `##` headings and four-column routing rows, defines model-tier floors, carries known effective model/effort into a fresh CLI process explicitly and returns BLOCKED when the required minimum cannot be proved; existing ledger fallback, Codex policy and Pi map remain unchanged.
- AC9: README and managed instruction vocabulary document actual native effective skill names, both scopes, updates, relocation, trust, rollback, unsupported events and the single-active-scope policy (D8), within existing heading and budget limits; existing Claude/Codex/Pi regression tests pass without extra hook registrations or skill copies for them.
- AC10: The explicitly invoked live driver records real strict-validation exit 0 with zero errors and warnings and real isolated native discovery/execution for both scopes from root, nested CWD and a moved workspace, including installed `/slice`, plan rendering, SessionStart and Stop delivery, and a fresh-context review or an explicitly blocked delegation capability; absent loader/hook evidence is BLOCKED, never a stub pass.
- AC11: CI snapshots preserve shared registries and third-party named hooks across preview, install, reinstall and update, and public live evidence contains no private identifiers; the supported contract is one enabled jplugin source per session, so there is no mixed-scope runtime acceptance test, first-failing mixed-scope criterion or new deduplication layer.
- AC12: CI cases pin exit 2 for unknown/conflicting flags, exit 1 for invalid workspace arguments, unknown ownership schemas, missing runtime prerequisites and failed/malformed inventory, successful preview diagnostics for missing optional validation prerequisites, launch failure when Python is unavailable, and non-destructive successful-install warnings for possible imported/unmanaged jplugin copies.
- AC13: Under the exact Antigravity harness hint, managed instructions or a structurally valid owned workspace record enable existing adoption behavior; personal `.agents/skills` alone, invalid records and unknown schemas never trigger a false missing-managed-block warning or git-gate refresh, and the existing non-Antigravity adoption behavior remains unchanged.

## Implementation Paths

```tree
antigravity/
  antigravity.py  + native-only transport and ownership-to-environment adapter
  hooks.json  + native flat event declarations
.claude-plugin/
  plugin.json
scripts/
  install-antigravity.py  + projected bundle and exact scoped install transaction
  verify-antigravity.sh  + explicit live gate outside CI test discovery
  scaffold-project.sh
.agents/hooks/
  session-start.sh  ~ exact native adoption branch, existing other-harness path preserved
  session-stop.sh
.agents/skills/sync/
  SKILL.md  ~ tail disclosure and brief native ownership note
  references/
    post-sync.md  + all Step 6-through-EOF detail including Step 7 and Edge Cases
.agents/references/
  model-routing.md  ~ anchored native dispatch subsection, existing table shape preserved
.agents/skills/build/references/
  harness-dispatch.md  ~ native subsection adjacent to existing Codex dispatch
  run-ledger.md  ~ native identity paragraph in The session
project-template/
  AGENTS.md  ~ native discovery and explicit setup paragraph
AGENTS.md  ~ native naming guidance within existing managed Skills prose
README.md  ~ scoped setup, native release check and rollback runbook
tests/
  test-antigravity-payload.sh  + CI-safe byte completeness and generated-payload checks
  test-antigravity-hooks.sh  + CI-safe wire, CWD, timeout and adoption fixtures
  test-antigravity-install.sh  + stubbed validator/inventory and real ownership/update behavior
  test-antigravity-workspace.sh  + structural runtime, bootstrap and preservation fixtures
  test-antigravity-routing.sh  + anchored guidance and session identity contract
  test-doc-conventions.sh  ~ token checks follow their main or extracted home
  test-sync-managed-block.sh  ~ post-sync readers move, Step 3 reader remains main
  test-task-files-migration.sh  ~ executable Step 6.5.1 source follows extraction
  test-install-sh.sh  ~ Step 7 reader follows extraction, install behavior unchanged
  test-instruction-budget.sh  ~ narrow allowlist for extracted legacy-migration prose
tasks/
  e2e-log.md  ~ sanitized actual native evidence
```
