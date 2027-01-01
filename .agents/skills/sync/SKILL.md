---
name: sync
description: Write the jplugin managed block, CLAUDE.md pointer and plugin settings into a project, and remove its vendored copies of the harness files.
harness: universal
disable-model-invocation: true
---

# /sync — Sync Workflow Updates from Template Repo

Write what a project still receives from the `jplugin-agentic-development` template, the `AGENTS.md` managed block, the `CLAUDE.md` pointer and the plugin declaration in `.claude/settings.json`, and remove the project's vendored copies of the harness files.

Skills, references, hooks and git hooks run from the install, not the project (`specs/plugin-resolved-payload.md`): `<jplugin root>` is the plugin on Claude Code and `~/.agents` on Codex and Pi. A release reaches every project when the install updates; `/sync` is needed only when the managed block or the settings change, and once to remove the copies an earlier sync vendored.

## Layered Configuration Model

One instruction file per project, `AGENTS.md`, read by every harness. `/sync` rewrites only the text between its two markers, so the template's rules and the team's rules share a file without sharing an edit.

| Path | Scope | Committed? | Touched by /sync? |
|---|---|---|---|
| `AGENTS.md` — the managed block, `<!-- jplugin-agentic-development:begin -->` to `<!-- jplugin-agentic-development:end -->` | Shared rules: workflow, principles, review taxonomy, task tracking, code economy | Yes | **Yes — replaced wholesale by `scripts/sync-managed-block.py`** |
| `AGENTS.md` — below the end marker | Team-shared project rules, the `Task tracking instructions:` pointer, `## Deployment Targets` | Yes | **Never** |
| `CLAUDE.md` | The single line `@AGENTS.md` — Claude Code's import of the same file | Yes | **Rewritten whenever it differs** |
| `.agents/skills/`, `.agents/agents/`, `.agents/references/`, `.agents/hooks/`, `.agents/git-hooks/`, `.claude/agents/` | Vendored copies of the harness files an earlier sync checked out. They run from the install now | Yes, until removed | **Removed** — listed and deleted on confirmation (Step 6.4), except `.claude/sync-keep` paths and the project's own skills |
| `CLAUDE.local.md` | Personal per-project overrides (Claude Code, loaded natively) | No (gitignored) | **Never** |
| `~/.pi/agent/AGENTS.md` | Cross-project personal (Pi) | N/A (global) | **Never** |

Claude Code follows the `@AGENTS.md` import; Pi, Codex and Antigravity read `AGENTS.md` natively. Antigravity's native snapshot is installed explicitly at `.agents/plugins/jplugin/`; `/sync` does not install or enable it. Project-owned `.agents/plugins.json`, `.agents/skills.json`, `.agents/hooks.json` and `.agents/plugins/` live outside the retired roots and stay untouched. There is no `.claude/project.md` any more. A project still carrying one keeps working — its pointer and its Deployment Targets are read after `AGENTS.md`, with a one-line notice — until a later `/sync` step moves that content below the end marker and deletes the file (`specs/single-instruction-file.md`).

## Source Repo

- **GitHub**: `Joaovsales/jplugin-agentic-development`
- **Remote name convention**: `workflow`

## Automatic Drift Notification

The `session-start.sh` hook checks the `workflow` remote once per 24h and prints a
one-line `🔄 TEMPLATE DRIFT` notice at session start when the managed block, the
`CLAUDE.md` pointer or `.claude/settings.json` differ from
`workflow/<default-branch>`. The line names the version the project last synced
(`.agents/.jplugin-version`, written in Step 5) and the template's current one.
It does **not** modify files — it only nudges you to run `/sync`.

A second line, `📦 VENDORED HARNESS FILES`, names a project that still carries
copies of harness files that differ from the install it runs. The copies are
dead weight, and Codex loads a vendored skill beside the installed one; Step 6.4
removes them. The line needs no remote and prints nothing once they are gone.

**Where the hook is registered:** in the plugin's `hooks/hooks.json`, against
`<jplugin root>/hooks/session-start.sh` — once, for every project the plugin is enabled in,
together with `PreCompact` and `SessionEnd`. Neither `.claude/settings.json` nor `install.sh`
registers any of the three. Hooks from every source merge and all run, so a project
file that still carries an entry pointing at `.claude/hooks/<name>.sh` would fire the
same event twice; the Step 5 settings merge removes such entries (D16). Do not
"helpfully" add one back.

**Enable on a fresh project:**

```bash
git remote add workflow https://github.com/Joaovsales/jplugin-agentic-development.git
```

Once the remote exists, the hook takes over automatically. Fetch is capped at a
5-second timeout (offline sessions stay silent). Cache lives at
`.claude/.sync-check-cache` (gitignored).

**Silence the notification:**

```bash
touch .claude/sync-check-dismissed
```

**Force a re-check now** (bypass the 24h cache):

```bash
rm .claude/.sync-check-cache
```

## Syncable Paths

These are the files and directories the workflow template has ever placed in a
project. Only the three files at the top are still written; every directory is
`RETIRED`, because its contents run from the install.

> **This block is machine-parsed** — by `scripts/sync-retire.py`, which reads it
> for the roots it scans, and by `tests/test-syncable-paths.sh`, which pins the
> other hand copies of this list against it. Both parsers split each line on the
> arrow glyph, so keep the two-column shape, and keep the trailing slash on
> every directory: an entry without one is read as a file and excluded from
> retirement. Do not use that glyph in prose anywhere between this heading and
> the next one — the parsers are fence-unaware and would read the line as a root.
> A right-hand column that begins `RETIRED` marks a root the script scans for
> retirement but `/sync` never checks out; keep the marker first on that line.
> Every directory row is one: a vendored copy under it is removed in Step 6.4.
> One that begins `MANAGED` marks a file `/sync` writes through
> `scripts/sync-managed-block.py` instead of checking out: it is in no diff
> list, because the project's own text below the end marker differs by design.

```
AGENTS.md             → MANAGED — the block between the markers is replaced by scripts/sync-managed-block.py (Step 5); the project's text below the end marker is never touched
CLAUDE.md             → Pointer: the single line @AGENTS.md, written by the same script (Step 5), never checked out
.claude/settings.json → plugin declaration, merged by Step 5 (Claude Code only — registers no hook, see above)
.agents/skills/       → RETIRED — the skills run from the install (the plugin, or ~/.agents/skills); a project's own skill stays
.agents/agents/       → RETIRED — the personas were removed; skills dispatch general agents by tier
.agents/references/   → RETIRED — the protocol references are read from the install
.agents/hooks/        → RETIRED — the plugin's hooks/hooks.json runs the installed lifecycle scripts
.agents/git-hooks/    → RETIRED — the pre-push hook installs from the jplugin root (see below)
.claude/agents/       → RETIRED — the personas were removed; skills dispatch general agents by tier
.claude/browsers/     → RETIRED — the browser runbooks ship with the install
.claude/skills/       → RETIRED — the jplugin plugin reads its own skills; kept so /sync retires downstream copies
.claude/hooks/        → RETIRED — the scripts run from the plugin; kept so /sync retires downstream copies
```

**The pre-push hook is installed, not synced.** Git runs the copy under
`git rev-parse --git-path hooks`, and the hook runs without a model, so it reads
its scanner from a copy beside it (`<hooks>/jplugin/`). `install.sh` seeds the git
*template* dir, which applies only to repositories created afterwards, so an
already-cloned project gets the hook here, once:

```bash
bash "<this skill>/../../git-hooks/pre-push" --install "$(git rev-parse --path-format=absolute --git-path hooks)"
```

After that the session-start hook refreshes the copy whenever it differs from the
install, so a plugin update reaches it with no sync. `--git-path hooks` works
from a linked worktree (where `.git` is a file, so `.git/hooks/` does not exist)
and honours `core.hooksPath`. Idempotent, and one copy covers every worktree
since they share the hooks dir. Skipping it is how a gate ends up in the install
and wired nowhere.

**Never sync** (project-specific state):
- `AGENTS.md` below the end marker — project rules, the task-tracking pointer, Deployment Targets (only the block above it is written)
- `tasks/solutions/` and `tasks/history.md` — project-specific learnings and session log
- `CLAUDE.local.md` — personal per-project overrides (gitignored)
- `tasks/` — project-specific task state
- `specs/` — project-specific feature specs
- `.claude/sync-keep` — the paths the project owns: the vendored-harness line
  never names a match, and Step 6.4 never retires it. One glob list, one matcher
  (`sync-retire.py --keep-filter`) for both. It
  needs no exclusion mechanism of its own, and the reason is structural rather than a list
  to keep in step: every syncable root under `.claude/` is a *subdirectory*,
  while `sync-keep` is a file directly under `.claude/`, so it lies outside all
  of them by shape. Listed here anyway, because this is where people look.

## Procedure

### Step 1 — Detect Connection Method

Check if the `workflow` remote already exists:

```bash
git remote get-url workflow 2>/dev/null
```

- **If remote exists**: proceed to Step 2.
- **If no remote**: ask the user which connection method to use:

| Option | Action |
|--------|--------|
| **Add git remote** | `git remote add workflow https://github.com/Joaovsales/jplugin-agentic-development.git` |
| **Manual diff** | Skip git, do a file-by-file comparison using a local clone in `/tmp` |

If user chooses manual diff, clone to a **fresh private directory** and remember it:

```bash
WORKFLOW_CLONE="$(mktemp -d)"
git clone --filter=blob:none https://github.com/Joaovsales/jplugin-agentic-development.git "$WORKFLOW_CLONE"
```

`--filter=blob:none`, not `--depth 1`: Step 6.4 asks the template what it *used
to* carry, and a shallow clone's history is just its current state — under which
every retired skill looks project-specific and is kept forever. The filter keeps
the clone cheap (commits and trees only; file contents are fetched on demand)
while leaving that question answerable.

Do not reuse a fixed path such as `/tmp/jplugin-agentic-development`, and do not trust
one that already exists. Step 6.4 points a **file-deleting** tool at this
directory and reads the syncable-root list out of it, so anything that can
pre-create that path chooses what gets deleted.

### Step 2 — Detect Remote Default Branch & Fetch Latest

First, detect the remote's default branch (handles repos using `master` or `main`):

```bash
# Detect the remote HEAD branch
WORKFLOW_BRANCH=$(git ls-remote --symref workflow HEAD 2>/dev/null \
  | grep '^ref:' \
  | sed 's|^ref: refs/heads/||' \
  | awk '{print $1}')

# Fall back to 'main' if detection fails
WORKFLOW_BRANCH=${WORKFLOW_BRANCH:-main}

echo "Remote default branch: $WORKFLOW_BRANCH"
git fetch workflow "$WORKFLOW_BRANCH"
```

Store the detected branch name — use `workflow/$WORKFLOW_BRANCH` in all subsequent steps (Steps 3, 4, 5) instead of the hardcoded `workflow/main`.

If using manual diff mode, use the `"$WORKFLOW_CLONE"` checkout from Step 1 as the source.

### Step 3 — Show What Changed

Compare what `/sync` still writes between the current project and the template source.

**If git remote mode:**
```bash
# Note: use two-dot diff (not three-dot) — template and project have unrelated histories,
# so HEAD...workflow/$WORKFLOW_BRANCH fails with "no merge base"
git diff workflow/$WORKFLOW_BRANCH --stat -- .claude/settings.json CLAUDE.md
```

Then show the full diff:
```bash
git diff workflow/$WORKFLOW_BRANCH -- .claude/settings.json CLAUDE.md
```

**If manual diff mode:**
Compare the same two files with `diff` between the project and `"$WORKFLOW_CLONE"`.

**The scripts run from this skill's own directory.** `/sync` calls
`<this skill>/scripts/sync-managed-block.py` and `<this skill>/scripts/sync-retire.py`,
written as absolute paths, the copies that came with the skill text now running.
The template source supplies only data: its `AGENTS.md`, its `.claude/settings.json`
and the history Step 6.4 reads. So the preview and the apply always run one
version of each script, and a project with no `.agents/` runs them too.

**Managed block preview (both modes):** `AGENTS.md` is in neither list above —
the project's own text below its end marker differs from the template's by
design, so a whole-file diff is noise. Preview what Step 5 will write with the
script's `--dry-run`:

```bash
SYNC_TMP="$(mktemp -d)"
git show "workflow/$WORKFLOW_BRANCH:AGENTS.md" > "$SYNC_TMP/AGENTS.md"
git show "workflow/$WORKFLOW_BRANCH:.claude-plugin/plugin.json" > "$SYNC_TMP/plugin.json"
python3 "<this skill>/scripts/sync-managed-block.py" --source "$SYNC_TMP/AGENTS.md" \
  --target AGENTS.md --claude-md CLAUDE.md --migrate .claude/project.md --dry-run \
  --plugin-json "$SYNC_TMP/plugin.json" --commit "$(git rev-parse "workflow/$WORKFLOW_BRANCH")"
```

In manual-diff mode pass `--source "$WORKFLOW_CLONE/AGENTS.md"` instead, and the
Step 5 manual-diff `--plugin-json` and `--commit`. It
prints `would AGENTS.md: replaced|appended|unchanged`, `would CLAUDE.md:
written|unchanged`, `would .jplugin-version: written|unchanged` and `would
migration: moved <n> section(s), .claude/project.md deleted` or `would
migration: nothing to move`; show all four lines in the
summary — the migration line is how the user approves the deletion Step 6.6
performs.

**Retirement preview (both modes):** the vendored copies Step 6.4 removes are
listed by the retirement pass, which is a dry run here so its output is part of
the summary the user approves — nothing is deleted until Step 6.4:

```bash
python3 "<this skill>/scripts/sync-retire.py" --from-ref "workflow/$WORKFLOW_BRANCH"
```

In manual-diff mode pass `--from-dir "$WORKFLOW_CLONE"` instead. Show every line
it prints; the retire list is never abbreviated. Before Step 5 has written the
plugin declaration, a project that does not enable the plugin yet shows a
`retired roots:` line instead of the list: until then its copies are the only
skills it has.

**Set the variables in the same command that uses them.** `$WORKFLOW_BRANCH` and
`$WORKFLOW_CLONE` are assigned in Step 1, and shell state does not survive
between separate tool calls — so re-derive or re-state them here rather than
assuming they are still set. The script rejects an empty `--from-dir` with exit 2.

### Step 4 — Present Changes to User

Summarize the changes in a clear table:

```
| File                              | Status   | Summary                          |
|-----------------------------------|----------|----------------------------------|
| AGENTS.md (managed block)         | MODIFIED | Block replaced by the script     |
| .claude/settings.json             | MODIFIED | Plugin declaration merged        |
| .agents/skills/build/ (9 files)   | REMOVE   | Vendored copy; runs from install |
```

Then ask the user:

> **What would you like to sync?**
> 1. **All changes** — apply everything
> 2. **Pick files** — choose which of the managed block, the pointer and the settings to write
> 3. **Preview only** — just show the diffs, don't apply anything
> 4. **Abort** — cancel sync

Retirement is **not** part of this menu. It applies in full for both *all
changes* and *pick files*, and not at all for *preview only* or *abort*. The
retirement set is defined by `.claude/sync-keep`, not by picking — a user who
wants to keep a path adds it to `sync-keep`, which is the entire point of the
mechanism.

### Step 5 — Apply Changes

`/sync` checks out no file. It writes four, each through its own path below:
the managed block, the pointer and the version stamp through the script, and the
settings through the merge. Neither `AGENTS.md`, `CLAUDE.md` nor `.claude/settings.json` is ever
copied over: each holds text that is the project's own.

**Write the managed block and the pointer.** The script is their only write
path — it replaces the text between the markers (appending a block when the
project has none, recognising the markers written before the repository was
renamed), copies every byte outside them unchanged, and rewrites `CLAUDE.md` to
the single line `@AGENTS.md` whenever it differs. Both land in the same run, so
no downstream session ever loads the pointer without the block:

```bash
SYNC_TMP="$(mktemp -d)"
git show "workflow/$WORKFLOW_BRANCH:AGENTS.md" > "$SYNC_TMP/AGENTS.md"
git show "workflow/$WORKFLOW_BRANCH:.claude-plugin/plugin.json" > "$SYNC_TMP/plugin.json"
python3 "<this skill>/scripts/sync-managed-block.py" --source "$SYNC_TMP/AGENTS.md" \
  --target AGENTS.md --claude-md CLAUDE.md \
  --plugin-json "$SYNC_TMP/plugin.json" --commit "$(git rev-parse "workflow/$WORKFLOW_BRANCH")"
```

In manual-diff mode point `--source` at `"$WORKFLOW_CLONE/AGENTS.md"`, `--plugin-json`
at `"$WORKFLOW_CLONE/.claude-plugin/plugin.json"` and `--commit` at
`"$(git -C "$WORKFLOW_CLONE" rev-parse HEAD)"`. Report its three outcome lines
(`AGENTS.md: replaced|appended|unchanged`, `CLAUDE.md: written|unchanged`,
`.jplugin-version: written|unchanged`). `.agents/.jplugin-version` records the
plugin version and template commit this sync landed; the drift line reads it,
and it is committed with the sync. Exit 2 means a malformed marker pair in the project's
`AGENTS.md` (unmatched or duplicated); nothing was written — show the message,
which names the file and line, and stop the sync there.

**Merge the plugin declaration.** The template's `.claude/settings.json`
declares the `jplugin-agentic-development` marketplace under
`extraKnownMarketplaces` and enables `jplugin@jplugin-agentic-development` under
`enabledPlugins`, and allows `Read` of the plugin's cache directory under
`permissions.allow`, so a skill reads its own references without a prompt for
each file outside the project. Step 5 merges those keys into the project's existing
`.claude/settings.json` rather than overwriting it — the project's own `env` block, its
own allow rules and any project-specific keys stay as they are. The one thing it removes is a
`SessionStart`, `PreCompact` or `Stop` entry whose command names
`.claude/hooks/<name>.sh`: those scripts now run from the plugin's
`hooks/hooks.json`, and an entry left beside that registration fires the same
event twice — the checkpoint flush has no guard against it (D16). The entry
goes whether or not the script still exists; Step 6.4 retires the script in the
same run. The merge below is the file's only write path: the file is
never in `<selected-files>`, the files picked in Step 4. It writes no `ref`: a
marketplace `ref` must be a branch or tag (a commit sha does not clone), so the
source floats on the template's default branch and the plugin's `version` in
`.claude-plugin/plugin.json` is the pin — `version` pins what Claude Code caches
for the project, and it refreshes that copy only when the template bumps it.
A skill and the scripts it calls come from that one cached copy, so a bump
reaches the project on its next open, with no sync.

The declaration itself is read from the template's copy, never restated here,
so the template's `.claude/settings.json` stays its single source.

```bash
python3 - "$(git show "workflow/$WORKFLOW_BRANCH:.claude/settings.json")" <<'PY'
import json, re, sys
template = json.loads(sys.argv[1])
path = ".claude/settings.json"
settings = json.load(open(path, encoding="utf-8"))
for key in ("extraKnownMarketplaces", "enabledPlugins"):
    settings.setdefault(key, {}).update(template.get(key, {}))
# Union, never replace: the project's own allow rules stay, in their order.
allow = template.get("permissions", {}).get("allow", [])
if allow:
    mine = settings.setdefault("permissions", {}).setdefault("allow", [])
    mine.extend(rule for rule in allow if rule not in mine)
# D16: hooks/hooks.json registers these three; a project entry still pointing at
# one of the three retired template scripts would fire the same event twice. A
# project's own .claude/hooks/<name>.sh is not retired (Step 6.4 keeps the file
# too), so it is matched by name, never by directory.
retired = re.compile(r"\.claude/hooks/(session-start|pre-compact|session-stop)\.sh")
hooks = settings.get("hooks", {})
for event in ("SessionStart", "PreCompact", "Stop"):
    groups = hooks.get(event, [])
    for group in groups:
        group["hooks"] = [h for h in group.get("hooks", []) if not retired.search(h.get("command", ""))]
    hooks[event] = [g for g in groups if g.get("hooks")]
    if not hooks[event]:
        hooks.pop(event)
if "hooks" in settings and not hooks:
    settings.pop("hooks")
with open(path, "w", encoding="utf-8") as handle:
    json.dump(settings, handle, indent=2, ensure_ascii=False)
    handle.write("\n")
PY
```

In manual-diff mode pass `$(cat "$WORKFLOW_CLONE/.claude/settings.json")` instead.
Run it on every sync so a renamed marketplace or plugin id lands in the project.
Beyond the retired hook entries the merge deletes nothing, an allow rule included: after a rename, remove
the old marketplace and plugin keys by hand, or every synced project keeps
enabling an id that no longer resolves.

### Step 6 — Post-Sync

Load `references/post-sync.md` before continuing. Follow its complete post-sync sequence and report the results there.

### Step 6.4 — Vendored Copy Removal

Follow [Step 6.4](references/post-sync.md#step-64--vendored-copy-removal).

### Step 6.5 — Unmigrated Learning Store Check

Follow [Step 6.5](references/post-sync.md#step-65--unmigrated-learning-store-check).

### Step 6.5.1 — Old Task-File Layout Check

Follow [Step 6.5.1](references/post-sync.md#step-651--old-task-file-layout-check).

### Step 6.6 — Project-File Migration

Follow [Step 6.6](references/post-sync.md#step-66--project-file-migration).

### Step 6.7 — Retire the Weekly Sync Caller

Follow [Step 6.7](references/post-sync.md#step-67--retire-the-weekly-sync-caller).

### Step 6.8 — Commit the Sync

Follow [Step 6.8](references/post-sync.md#step-68--commit-the-sync).

### Step 7 — Optional: Re-wire graphify

Follow [Step 7](references/post-sync.md#step-7--optional-re-wire-graphify).

## Edge Cases

Follow [Edge Cases](references/post-sync.md#edge-cases).
