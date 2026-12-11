---
status: draft
issue: 509
implementation_paths:
  - .agents/skills/**/SKILL.md
  - .agents/skills/**/references/**/*.md
  - .agents/skills/**/references/*.md
  - .agents/skills/**/templates/**
  - .agents/skills/task-registry/lanes/*.md
  - .agents/references/*.md
  - .agents/references/browsers/*.md
  - .claude/browsers/*.md
  - codex/hooks/session_start.py
  - tests/test-browser-runbook.sh
  - .agents/agents/*.md
  - .claude/agents/*.md
  - AGENTS.md
  - .agents/skills/sync/SKILL.md
  - .agents/skills/sync/scripts/sync-retire.py
  - .github/workflows/sync-template.yml
  - .agents/hooks/session-start.sh
  - .agents/git-hooks/pre-push
  - scripts/install-codex.sh
  - README.md
  - PI_SETUP.md
  - .agents/skills/**/scripts/*.py
  - .agents/skills/**/scripts/**/*.py
  - .agents/hooks/*.sh
  - .claude-plugin/plugin.json
  - install.sh
  - scripts/render-codex.py
  - specs/unattended-scan.md
  - tests/test-skill-paths.sh
  - tests/test-skill-references.sh
  - .claude/settings.json
  - hooks/hooks.json
  - tests/test-syncable-paths.sh
  - tests/test-plugin-manifest.sh
  - tests/test-session-start.sh
  - tests/test-sync-keep.sh
  - tests/test-sync-retirement-*.sh
  - tests/test-codex-install.sh
  - tests/test-install-sh.sh
  - tests/test-pre-push-gate.sh
  - tasks/e2e-log.md
  - scripts/sync-impact.py
  - tests/test-sync-impact.sh
  - tests/test-doc-conventions.sh
  - tests/test-citations.sh
  - tests/test-lane-catalogue.sh
  - tests/test-routine-skills.sh
  - tests/test-how-why-skills.sh
  - tests/test-perf.sh
  - tests/test-plan-render.sh
  - tests/test-publish-evidence.sh
  - tests/test-review-context.sh
  - tests/test-skill-invocation-chain.sh
  - tests/test-make-it-simpler.sh
  - tests/run-ledger-regressions.py
  - specs/plugin-resolved-payload.md
---

# Spec: Run harness files from the install, not from the project

## Behavior

A jplugin release reaches every project as soon as the user-scope install is updated. No
project needs a commit for it. The one exception is a release that changes the `AGENTS.md`
managed block.

Today every release needs one `/sync` pull request per downstream project, each with its own
CI run, even when the project changed nothing. The skill *text* already comes from the
user-scope install:

- Claude Code loads it from the plugin.
- Codex and Pi load it from `~/.agents/skills`, which `scripts/install-codex.sh` fills.

But the text reaches its scripts and references through paths relative to the project.
On 2026-12-11, the Markdown under `.agents/skills` held 327 of them across 62 files, and
`.agents/references` and `.agents/agents` held 31 more. By kind:

| Kind | Example |
|---|---|
| a skill's own file | `python3 .agents/skills/quality-gate/scripts/receipt.py` |
| another skill's file | `python3 .agents/skills/task-registry/scripts/task-registry.py`, and `wrap-up-session`, `build` and `slice` scripts |
| `.agents/references/` | `.agents/references/finding-model.md` |
| `.agents/hooks/`, `.agents/agents/` | |

Slice 1's allowlist is built from the real offenders, not from this count.

So new skill text calls files that the project's vendored copy does not have yet. In 1.8.33,
`quality-gate/scripts/review_evidence.py` was missing this way. The vendored copy is the only
thing that ties a project to a release.

After this change, a skill names its files relative to the directory it was loaded from. The
harness already tells the model that directory, so whichever copy of a skill runs also runs its
own scripts. The skill text and its scripts can no longer come from different releases.

### The install layout every harness shares

Every install has one **jplugin root**, `R`, with the same shape:

```
R/skills/<name>/SKILL.md, scripts/, references/, templates/
R/references/          finding-model.md, review-dispatch-contract.md, model-routing.md, …
R/hooks/               session-start.sh, pre-compact.sh, session-stop.sh
R/git-hooks/pre-push
```

| Harness | `R` |
|---|---|
| Claude Code | `${CLAUDE_PLUGIN_ROOT}/.agents` (already true: the plugin is the repo) |
| Codex, Pi | `~/.agents`. `install-codex.sh` copies `references/`, `hooks/` and `git-hooks/` next to `skills/`. Today it copies only `skills/`. |
| this template repo, and any project still vendoring | `<project>/.agents` |

From a skill's directory `S`:

- its own files are `S/…`,
- another skill's files are `S/../<other>/…`,
- the shared references are `S/../../references/…`.

These relative paths are the same in every row of the table above, so no resolver is needed.

## Inputs

- The skill directory the harness reports when it loads a skill:
  - Claude Code: "Base directory for this skill: …", plus `${CLAUDE_SKILL_DIR}` substitution in SKILL.md.
  - Codex and Pi: the SKILL.md path in their skill list.
- `.claude/sync-keep`. It is unchanged and still means "the project owns this path".
- The project's existing vendored `.agents/skills`, `.agents/references` and `.agents/hooks`, if any.

## Outputs

- Skill text, references and persona text with no project-relative path to a harness-owned file.
- `/sync` and `sync-template.yml`:
  - write only the `AGENTS.md` managed block, the `CLAUDE.md` pointer and `.claude/settings.json`;
  - report vendored harness copies as removable, except paths that `sync-keep` keeps.
- `install-codex.sh` installs the full layout under `~/.agents`.
- A session-start line when a project still vendors harness files that differ from the install.

## Edge Cases

- **A project customised a harness file** (a `sync-keep` entry, such as a project
  `visual_check.py`). The project copy no longer runs, because the installed skill uses its own
  sibling. The project moves its change to a project-owned skill or a documented hook point. See
  Decision 5.
- **Several copies of one skill.** Codex reads both a vendored project `.agents/skills` and
  `~/.agents/skills`, so a vendored copy shows up as a duplicate. Removing vendored copies fixes
  this. Until then, each copy runs its own siblings, so it stays consistent with itself.
- **The template repo itself.** `R` is the repo's `.agents`, so the template's own tests and
  sessions keep working unchanged. A plain session runs the session-start hook from the cached
  release, so the hook takes the checkout's `.agents` as `R` whenever `.claude-plugin/plugin.json`
  names this plugin: the edited tree is never called a vendored copy, and the release's
  pre-push hook never replaces the tree's.
- **A hook run from a copy.** Codex runs `session-start.sh` from `~/.codex/hooks`, where its own
  location does not name `R`. The installer records `R` beside the adapter
  (`~/.codex/hooks/jplugin-root`), and the adapter passes it as `JPLUGIN_ROOT`.
- **Browser runbooks.** The Playwright and Lightpanda runbooks move from `.claude/browsers/` to
  `R/references/browsers/`, so every harness's install carries them; `.claude/browsers/` is a
  retired root like the others.
- **The pre-push git hook** runs without a model, so it cannot interpret a relative path. It is
  installed from `R` together with the scanner and the rules it needs (Decision 4).
- **Scripts that read project files.** Scripts keep taking the project from the working
  directory. Two read a harness-owned file that way, and change:
  - `task-registry/scripts/registry/config.py`: `SKILL_ROOTS` checks a routine chain's skills,
    which may be the harness's or the project's own (Decision 3). It looks in the install
    root, found from `__file__`, and then in the project's `.agents/skills`.
  - `make-it-simpler/scripts/signals.py`: the `/<skill>` lookup (`.agents/skills/<name>/SKILL.md`)
    and the `.agents/hooks/session-start.sh` entry of `ALWAYS_LOADED` resolve from the install
    root. `AGENTS.md` and `CLAUDE.md` stay relative to the working directory.
  Three that look similar do not change. `design-stack/scripts/catalog.py` reads paths inside a
  verified release directory. `unattended_scan.py` already loads its built-in rules through
  `__file__`, and its other `.agents/…` constants are a project-owned rules file and the
  repository paths that diff targets are matched against.
- **A harness that reports no skill directory.** The model cannot resolve `S`, and skills fail
  in a project with no `.agents/`. This is a release gate, not a runtime check: slice 1 probes
  each harness (Decision 1), and a harness that fails the probe keeps the vendored layout until it
  passes. No banner reports it, because nothing at session start can see how a model resolves a
  path.
- **Pi personas.** Pi's `pi-subagents` discovers personas per project in `.agents/agents/`
  (PI_SETUP.md § *Sub-Agent Routing in Pi*). Slice 1 checks whether it also reads a user-scope
  directory. If it does, `install-codex.sh` installs the canonical personas there. If not, Pi
  projects keep `.agents/agents/` through `/sync`, the one vendored path left (Decision 6).

## Decisions

| # | Question | Decision | Source | Why |
|---|---|---|---|---|
| 1 | How does skill text name its own files? | Relative to the skill's directory, written as `<this skill>/scripts/x.py`. The model substitutes the directory it was given. There is no resolver script and no environment variable. | user (2026-12-11) | Removes the vendored copy without adding a mechanism. `${CLAUDE_SKILL_DIR}` works only on Claude Code and would expand to nothing in a Codex or Pi shell. Slice 1 checks on each harness that the model resolves the placeholder. |
| 2 | Does a script call carry the resolved path or a variable? | The resolved absolute path, as the model writes it in the command | user (2026-12-11) | `CLAUDE_PLUGIN_ROOT` is exported to hooks and MCP servers, not to the Bash tool (code.claude.com/docs/en/plugins/components). A variable would need a harness-specific setup. |
| 3 | What stays in the project? | The `AGENTS.md` managed block, the `CLAUDE.md` pointer, `.claude/settings.json`, project-owned skills and agents, and `sync-keep` entries | issue #509 | Only what is genuinely the project's. |
| 4 | Where does the pre-push hook get its scanner? | The install step copies `pre-push`, `unattended_scan.py` and its rules from `R` into `$(git rev-parse --git-path hooks)/jplugin/`, and `install.sh` seeds the same `jplugin/` copy into the git template directory, so a fresh clone has it. The hook reads them there, not from `git show <anchor>:…`. The session-start hook refreshes the copy whenever it differs from `R`, so a plugin update reaches it without `/sync`. | user (2026-12-11), accepting a weaker guarantee | This is weaker than today. The anchor-commit read gave a scanner the pusher could not change. The copy under the hooks directory is local, so an agent can overwrite it, just as it can already overwrite `.git/hooks/pre-push`. The owner accepted moving it into that same residual-gap class, and `specs/unattended-scan.md`'s known gaps say so. The hook's check-gate-edit check still flags a push that edits the scanner or its rules where they are in the repository (this template, a project still vendoring). A project with no vendored copy has nothing there to edit. |
| 5 | How does a project customise a harness file now? | It doesn't patch the harness copy. It ships a project-owned skill or file under a name the harness does not use. `sync-keep` keeps meaning "never delete or overwrite mine". | user (2026-12-11) | Patching a shared install per project would bring back the per-project copy. #493's project-owned validator is the pattern. |
| 6 | Do personas ship with the plugin? | Yes. `.claude/agents/` (the Claude Code copy, which keeps its model pins) is the plugin's agent directory, named in `plugin.json`. `.agents/agents/` stays the canonical, unpinned source: `render-codex.py` renders Codex agents from it, and Pi gets it as the Edge Cases say. Persona text names a shared reference as `<jplugin root>/references/<file>`, and every dispatch brief states the jplugin root (`S/../..` from the dispatching skill), so the same text works on every harness with no substitution. This holds until #548 folds the personas into skills. | user (2026-12-11); the source trees and the path form are assumed | Personas cite `.agents/references/…`, so they hit the same problem. Keeping them vendored keeps one sync PR per release. Folding them into skills is separate work, so its review-quality check does not ride on this refactor. |
| 7 | What becomes of the managed block? | It names no harness path. It says where the install lives and points to skills by name. It is the only per-project payload left. | issue #509 (point 5) | A block that rarely changes means a sync PR only when the rules change. |
| 8 | Who removes the vendored copies? | `/sync` lists them and removes them after the user confirms, keeping `sync-keep` paths. `sync-template.yml` never deletes (unchanged). Its PR body names the copies that `/sync` would remove. | assumed | Follows the workflow's never-delete rule (#492) and `/sync`'s existing retirement step. |
| 9 | How is the rule enforced? | `tests/test-skill-paths.sh` checks skill, reference, persona and managed-block text two ways. It fails on a project-relative path that names a file `R` ships, such as `.agents/skills/build/scripts/slice.py`; a mention of a directory (`/sync` listing vendored `.agents/skills/` copies) or of a project-owned file is not such a path. It also fails on a skill-relative or `<jplugin root>` path that does not resolve to a file in `R`, so a rewrite to a bare `scripts/x.py` cannot pass. The template's own `tests/` and `scripts/` are exempt. | assumed | Without the test, habit brings the old paths back, and a check that only looks for the old form passes a broken new one. |

## Acceptance Criteria

1. No skill, reference, persona or managed-block text names a harness-owned file by a
   project-relative path. `tests/test-skill-paths.sh` enforces this and reports the offending line.
2. A fixture project with no `.agents/` directory runs `/build`, `/quality-gate` and
   `/wrap-up-session` on Claude Code from the plugin. Any project-relative call would fail there,
   because the path does not exist, so a completed run shows that every script ran from the
   install. The walkthrough, with the commands it ran, is recorded in `tasks/e2e-log.md`.
3. On Codex and on Pi, `install-codex.sh` lays out the same jplugin root under `~/.agents`, and
   the copied session banner checks a project against it (`tests/test-codex-install.sh`). The
   model-side walkthrough, the fixture running the three skills from `~/.agents`, is deferred to
   `spec-reconciliation.specs-plugin-resolved-payload-md`: neither CLI could be driven where this
   was built, and the owner chose to merge before it ran.
4. Raising the plugin version and updating the install changes what the fixture runs, with no
   commit in the fixture.
5. `/sync` copies no harness-owned file. It lists the vendored copies and removes them on
   confirmation, and a `sync-keep` path survives. `sync-template.yml` copies only the managed
   block, the pointer and the settings.
6. `install-codex.sh` installs `references/`, `hooks/` and `git-hooks/` beside `skills/`.
7. The pre-push hook blocks an unattended push using the installed scanner, in a fixture with
   no `.agents/` directory.
8. The session banner names a project that still vendors harness files differing from the
   install, and prints nothing once they are gone.
9. README and PI_SETUP describe the layout and the one-time migration.

## Tests per criterion

| AC | Test |
|---|---|
| 1 | `tests/test-skill-paths.sh` (new) |
| 2, 3 | `tasks/e2e-log.md` walkthroughs; the fixture is a project with no `.agents/` |
| 4 | `tests/test-plugin-manifest.sh`: the fixture's skill text and the script it calls come from one plugin version, and raising it changes both |
| 5 | `tests/test-sync-keep.sh`, `tests/test-sync-retirement-*.sh`, `tests/test-syncable-paths.sh` |
| 6 | `tests/test-codex-install.sh` |
| 7 | `tests/test-pre-push-gate.sh`, `tests/test-install-sh.sh` (the template directory seed) |
| 8 | `tests/test-session-start.sh` |
| 9 | `tests/test-doc-conventions.sh` token checks |

## Implementation Paths

- Skill, reference and persona text: rewrite paths to the skill-relative form, mechanically
  where possible (a script, reviewed by hand).
- `registry/config.py` and `make-it-simpler/signals.py`: resolve harness-owned reads from the
  install root (Edge Cases).
- `.claude-plugin/plugin.json`: name `.claude/agents/` as the plugin's agents (Decision 6).
- `scripts/render-codex.py`: render the `<jplugin root>` form for Codex (Decision 6).
- `specs/unattended-scan.md`: add the hooks-directory copy to the known gaps (Decision 4).
- `scripts/install-codex.sh`: install the full `R` layout.
- `.agents/git-hooks/pre-push`, plus the `/sync` and `install.sh` hook install step: install the
  hook with its scanner (Decision 4).
- `/sync` SKILL.md, `sync-retire.py` and `sync-template.yml`: stop mirroring and report
  vendored copies.
- `.agents/hooks/session-start.sh`: replace the drift check over vendored skills with the
  "still vendoring" note.
- The `AGENTS.md` managed block (Decision 7).
- The tests in § *Tests per criterion*.

## Build Order

Sizing: 4 slices. Ceiling: per `slice/references/sizing.md`. Over: slice 1: about 70 text files across every skill, because the rewrite is one mechanical rule applied by a script and reviewed as one diff; splitting it by skill would leave mixed path forms between slices. Slice 3: more than two systems, because `/sync`, its CI mirror, the banner and the docs describe one change in what a project receives.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Skill-relative paths | Skill, reference, lane and persona text names harness files from `<this skill>` and `<jplugin root>`; the two scripts resolve from the install root; `tests/test-skill-paths.sh` enforces it | `.agents/skills/**/SKILL.md`, `.agents/skills/**/references/*.md`, `.agents/skills/**/references/**/*.md`, `.agents/skills/**/templates/**`, `.agents/skills/task-registry/lanes/*.md`, `.agents/references/*.md`, `.agents/agents/*.md`, `.claude/agents/*.md`, `.agents/skills/**/scripts/*.py`, `.agents/skills/**/scripts/**/*.py`, `AGENTS.md`, `tests/test-skill-paths.sh`, `tests/test-skill-references.sh`, `tests/test-citations.sh`, `tests/test-doc-conventions.sh`, `tests/test-lane-catalogue.sh`, `tests/test-routine-skills.sh`, `tests/test-how-why-skills.sh`, `tests/test-perf.sh`, `tests/test-plan-render.sh`, `tests/test-publish-evidence.sh`, `tests/test-review-context.sh`, `tests/test-skill-invocation-chain.sh`, `tests/test-make-it-simpler.sh`, `tests/run-ledger-regressions.py` | — | 1 | `bash tests/test-skill-paths.sh && bash tests/test-skill-references.sh` | ~75 files · 6 systems · 1 AC |
| 2 | Install layout | `install-codex.sh` installs the full layout and the personas, the plugin names its agents, the pre-push hook runs an installed scanner, and a version bump changes what a fixture runs | `scripts/install-codex.sh`, `scripts/render-codex.py`, `.claude-plugin/plugin.json`, `.agents/git-hooks/pre-push`, `install.sh`, `.agents/hooks/session-start.sh`, `specs/unattended-scan.md`, `tests/test-codex-install.sh`, `tests/test-pre-push-gate.sh`, `tests/test-install-sh.sh`, `tests/test-plugin-manifest.sh`, `tests/test-session-start.sh` | 1 | 4, 6, 7 | `bash tests/test-codex-install.sh && bash tests/test-pre-push-gate.sh && bash tests/test-install-sh.sh && bash tests/test-plugin-manifest.sh` | 11 files · 5 systems · 3 ACs |
| 3 | Stop vendoring | `/sync` and its CI mirror write only the managed block, pointer and settings and list vendored copies; the banner names a project still vendoring; the managed block and docs describe the layout | `.agents/skills/sync/SKILL.md`, `.agents/skills/sync/scripts/sync-retire.py`, `.github/workflows/sync-template.yml`, `AGENTS.md`, `.claude/settings.json`, `.agents/hooks/session-start.sh`, `README.md`, `PI_SETUP.md`, `scripts/sync-impact.py`, `.agents/git-hooks/pre-push`, `.agents/skills/verify-evidence/SKILL.md`, `.agents/skills/perf/references/web-lab.md`, `tests/test-sync-keep.sh`, `tests/test-sync-retirement-*.sh`, `tests/test-syncable-paths.sh`, `tests/test-session-start.sh`, `tests/test-sync-impact.sh`, `tests/test-doc-conventions.sh`, `tests/test-pre-push-gate.sh`, `tests/test-skill-paths.sh`, `tests/test-skill-references.sh`, `specs/plugin-resolved-payload.md` | 2 | 5, 8, 9 | `bash tests/test-sync-keep.sh && bash tests/test-syncable-paths.sh && bash tests/test-session-start.sh && for t in tests/test-sync-retirement-*.sh; do bash "$t" \|\| exit 1; done` | 12+ files · 6 systems · 3 ACs |
| 4 | Harness walkthroughs | A fixture with no `.agents/` runs `/build`, `/quality-gate` and `/wrap-up-session` from the install on Claude Code, Codex and Pi, recorded in the e2e log | `tasks/e2e-log.md` | 3 | 2, 3 | `python3 .agents/skills/verify-evidence/scripts/e2e_evidence.py --help` | 1 file · 1 system · 2 ACs |

Build prompt:

```
Invoke `/build` for `specs/plugin-resolved-payload.md`.
Plan: `## Plan: Run harness files from the install` in `tasks/todo.md`, 4 slices, ready set 1.
Files: .agents/skills/**/SKILL.md, .agents/skills/**/references/**/*.md, .agents/skills/**/templates/**, .agents/skills/task-registry/lanes/*.md, .agents/references/*.md, .agents/agents/*.md, .claude/agents/*.md, AGENTS.md, .agents/skills/sync/SKILL.md, .agents/skills/sync/scripts/sync-retire.py, .github/workflows/sync-template.yml, .agents/hooks/session-start.sh, .agents/git-hooks/pre-push, scripts/install-codex.sh, README.md, PI_SETUP.md, .agents/skills/**/scripts/*.py, .agents/skills/**/scripts/**/*.py, .agents/hooks/*.sh, .claude-plugin/plugin.json, install.sh, scripts/render-codex.py, specs/unattended-scan.md, tests/test-skill-paths.sh, tests/test-skill-references.sh, .claude/settings.json, hooks/hooks.json, tests/test-syncable-paths.sh, tests/test-plugin-manifest.sh, tests/test-session-start.sh, tests/test-sync-keep.sh, tests/test-sync-retirement-*.sh, tests/test-codex-install.sh, tests/test-install-sh.sh, tests/test-pre-push-gate.sh, tasks/e2e-log.md.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: skill text names its own files `<this skill>/…`, with no resolver script or environment variable (D1, D2); the pre-push scanner copy under the hooks directory is a recorded known gap (D4); a project customises through a project-owned file, never a patched harness copy (D5); personas cite `<jplugin root>/references/…` and every dispatch brief states the root (D6); `sync-template.yml` never deletes (D8).
```

## Proposed slicing (input to /slice, not a Build Order)

1. **Probe and convention.** Confirm Decision 1 on Claude Code, Codex and Pi with one skill
   that calls its own script and another skill's script, and check Pi's persona discovery. Write
   `tests/test-skill-paths.sh` with today's offenders as an allowlist that may only shrink.
2. **Rewrite the text.** Move skills, references and personas to the skill-relative and
   `<jplugin root>` forms, which empties the allowlist. Fix the two scripts.
3. **Install the layout.** Make `install-codex.sh` install the full layout, ship personas from
   the plugin, and install the pre-push hook with its scanner.
4. **Stop vendoring.** Change `/sync`, `sync-template.yml`, the managed block, the session
   banner and the docs.

Slices 1 and 2 are safe on their own: a vendored project keeps working, because `R` is its own
`.agents`. Slice 4 is the one that changes what downstream projects receive.
