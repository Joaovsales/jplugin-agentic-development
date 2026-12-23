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

Claude Code follows the `@AGENTS.md` import; Pi and Codex read `AGENTS.md` natively. There is no `.claude/project.md` any more. A project still carrying one keeps working — its pointer and its Deployment Targets are read after `AGENTS.md`, with a one-line notice — until a later `/sync` step moves that content below the end marker and deletes the file (`specs/single-instruction-file.md`).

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

Steps 6.4 to 6.7 still delete and migrate files, so the commit comes last, in
Step 6.8. Report these here:

1. If `CLAUDE.md: written` replaced a full rules file with the pointer, say so: Claude Code now reads the block through `AGENTS.md`. A project that still has `.claude/project.md` is no longer importing it — Step 6.6 moves that file's content below the end marker in this same run; until it has run, the pointer and Deployment Targets there are still read (with a notice) and any other team text is loaded by nothing
2. On the sync that first removes vendored copies (Step 6.4), say where the harness runs from now: Claude Code from the plugin, Codex and Pi from `~/.agents`, which one run of `scripts/install-codex.sh` from a template checkout fills. Nothing in the project is needed for either. A project allow rule written for a vendored path, such as `Bash(python3 .agents/skills/*)`, matches nothing any more; the user rewrites it for the install path or drops it.

### Step 6.4 — Vendored Copy Removal

Earlier syncs checked the harness files out into the project. They run from the
install now, so a project's copy is dead weight: nothing calls it, Codex loads a
vendored skill beside the installed one, and the copy still carries whatever
rule a later release changed. This step lists the copies and, on the user's
confirmation in Step 4, deletes them.

Which paths are removed is **recorded, not judged**. Every directory in
§ Syncable Paths is a `RETIRED` root, scanned and never checked out, and a file
under one is removed only when its bytes match something the template once
shipped at that path, so nothing is removed that `git checkout` could not bring
back. Three kinds of file stay:

- **the project's own** — a skill or persona at a path the template never used,
  such as a `verify-<app>` skill `/create-verification-skill` wrote; it never
  matches template history, with or without a `sync-keep` entry
- **an edited copy** — the edit makes it the project's, and it may not even be
  committed yet. It no longer runs: the installed skill calls its own sibling.
  Move the change into a project-owned skill or file (`specs/plugin-resolved-payload.md`
  D5), then delete the copy; until then the session banner names it
- **a `.claude/sync-keep` match** — the paths the project registered as its own

Nothing under a retired root enters the plan while the project's
`.claude/settings.json` does not enable `jplugin@jplugin-agentic-development`:
until it does, on Claude Code those copies are the only skills the project has.
The report says so in one `retired roots:` line naming the file and Step 5. In
the Step 3 preview that is the expected state for a project that never enabled
the plugin — Step 5 has not run yet; here it means the settings write was
skipped, so run it and re-run. A retired root never counts toward the
one-empty-root budget, so the template having nothing under it is not the
"incomplete source" refusal. The running session cached its plugins at startup,
so once the copies are gone the skills return on the next session start, not in
this one.

Apply it. This is the same command Step 3 already ran as a dry run, plus
`--apply`:

```bash
python3 "<this skill>/scripts/sync-retire.py" --from-ref "workflow/$WORKFLOW_BRANCH" --apply
```

In manual-diff mode pass `--from-dir "$WORKFLOW_CLONE"`; the two modes produce
the same set for the same template content. The same-command variable rule from
Step 3 applies here unchanged — more so, because this run deletes. Report every
line the script prints — the retire list is the record of what was destroyed,
so it is never abbreviated.

**Re-read the list here, do not rely on the Step 3 preview.** Step 5 wrote the
plugin declaration in between, so a project that did not enable the plugin at
Step 3 has its copies in the plan only now. The list printed here is the
authoritative one, and it is printed before anything is deleted.

**Pattern syntax.** Each non-blank, non-`#` line in `.claude/sync-keep` is one
glob, matched against the whole path, case-sensitively:

```
*   any run of characters except /       .claude/hooks/*.sh
?   exactly one character except /       .claude/hooks/ru?.sh
**  any run of characters including /    .agents/skills/sync/**
```

Those three tokens are the whole language. Character classes, brace expansion
and negation are rejected, as are absolute paths, `..`, and backslashes. A
pattern must name a path under a syncable root.

A trailing `/` is refused: a directory name matches no file and would protect
nothing, so write the `**` form above rather than `.agents/skills/sync/`. A
pattern that matches nothing in a given run is reported as `unmatched:` — not an
error, but usually a stale entry that has stopped protecting what it names.

**A non-zero exit means one of three different things.** They need different
responses, so read the message rather than the code:

| Exit | Meaning | Response |
|------|---------|----------|
| `2` | usage — no source, both sources, or an empty one | fix the invocation; nothing was read |
| `1` + `sync-keep line N:` | the allowlist has an unusable pattern | fix that line; nothing was deleted |
| `1` + `refusing to retire a root` | the template source is wrong, or a declared root is genuinely empty upstream | check the ref before anything else |
| `1` + `FAILED:`/`UNPRUNED:` | deletion ran and part of it did not land | the `deleted:` lines are the record; re-run after fixing permissions |

Only the last one has deleted anything. **Do not treat a non-zero exit as
permission to skip the step** — copies left in place are the state this step
exists to end.

If the template's history cannot be read, the script says
`provenance: unavailable (<reason>)` and retires nothing at all, rather than
treating "I cannot tell" as "project-specific". **Read the reason**: a truncated
clone, a ref that does not resolve, and an unreadable object are different
problems, and only the first is fixed by deepening the clone — the advice is
attached to the reason that warrants it, not to all of them. Step 1's
`--filter=blob:none` is what keeps that from being the normal case.

Truncation is detected at **any** depth, by whether the revision's root commit
records a parent git does not have. A `--depth 5` clone is as unreadable as a
`--depth 1` one for this purpose, and reporting only the latter meant the same
template commit could yield two different retirement sets.

The depth that matters is the **template revision's**, not the project's. A
project that is itself a `--depth 1` checkout — what CI does by default — still
gets full provenance, as long as the ref it syncs from carries its history.

The script scans only what the § Syncable Paths block above declares, reading it
from the template rather than the project so a stale branch cannot narrow the
scan. It still supports a live root, one the template checks out, with a
bootstrap `.claude/sync-keep.candidate` for paths of unknown origin, but the
block declares none. It never deletes an untracked file, and it fails loudly — deleting
nothing — on an invalid `sync-keep` pattern or a syncable root the template
cannot vouch for.

Retired content was folded into surviving skills, not dropped: `simplify` and
`deslop` → `/quality-gate` Phase 1 and Phase 2; `verify-e2e` → `/verify-evidence --scope e2e`; `route` → the routine contract
at `<this skill>/../wrap-up-session/references/routines.md`, plus
`task-registry select`/`claim` and `/wrap-up-session` § *The Pull Request*.

### Step 6.5 — Unmigrated Learning Store Check

The installed skills update with every release, so a project can end up with new
skills pointing at `tasks/solutions/` while its learnings still sit in the old
monolithic store. Detect and tell the user — never migrate for them:

```bash
for f in memory lessons bugs; do [ -f "tasks/$f.md" ] && echo "unmigrated: tasks/$f.md"; done
```

(The paths are constructed, not written literally, so the template repo's
retired-reference sweep stays strict.)

If any hit **and** `tasks/solutions/` does not exist:

> ⚠ This project still uses the retired monolithic learning store. The synced
> skills read `tasks/solutions/` instead. Run the converter from your
> jplugin-agentic-development clone —
> `python3 <template-clone>/scripts/migrate-learning-store.py --repo .`
> (dry-run by default; `--apply` to convert; originals are archived, never
> deleted). Where `python3` is not on PATH (Windows, notably), substitute
> `python` or `py` — the script is plain stdlib and runs on any of the three.

If `tasks/solutions/` exists alongside old files, name the leftover files and
suggest re-running the migration or archiving them manually. Silent when there
is nothing to flag.

### Step 6.5.1 — Old Task-File Layout Check

The synced skills keep each plan in `tasks/plans/<feature>.md`, and the
migration moves old session summaries to `tasks/sessions/`. A `tasks/todo.md` that still holds `## Plan:` blocks
or `## Session Summary` headings is the old layout. Detect it and print the one
command; never run it, as Step 6.5 never migrates the learning store for the user:

```bash
grep -qE '^#{1,2} +Plan:|^## +Session Summary' tasks/todo.md 2>/dev/null && echo "old layout: tasks/todo.md"
```

On a hit:

> ⚠ `tasks/todo.md` still holds plan blocks or session summaries. Commit any
> change to it, then run
> `python3 <this skill>/../slice/scripts/migrate_task_files.py` and commit the
> result as one commit. It moves every plan block to `tasks/plans/`, keeps every
> open row, and writes the pre-migration sha on the file's first line so
> `git show <sha>:tasks/todo.md` recovers what it deleted.

A project that declares `provider = github` keeps no `tasks/todo.md` at all
(the issues are its index). When it still has one, print the retirement command
the same way, and never run it:

```bash
python3 <this skill>/../task-registry/scripts/task-registry.py doctor 2>/dev/null | grep -q 'leftover index' && echo "leftover index: tasks/todo.md"
```

> ⚠ This project declares `provider = github`, so `tasks/todo.md` is a leftover
> index nothing writes. Commit any change to it, run
> `python3 <this skill>/../task-registry/scripts/task-registry.py retire-index`
> to read the report, then the same command with `--apply`, and commit the result
> as one commit. Every open row survives as an open issue or a
> `tasks/details/<id>.md` pending record.

Silent once the project is migrated.

### Step 6.6 — Project-File Migration

Before the single instruction file, a project's own rules lived in
`.claude/project.md`, imported by the old `CLAUDE.md`. The pointer written in
Step 5 imports nothing but `AGENTS.md`, so whatever is still in that file is
loaded by nothing — except the task-tracking pointer and the Deployment Targets
table, which their readers still find there with a one-line notice. Move it
once, inside the run the user approved in Step 4:

```bash
python3 "$SYNC_TMP/sync-managed-block.py" --source "$SYNC_TMP/AGENTS.md" \
  --target AGENTS.md --migrate .claude/project.md
```

Same script and source as Step 5 (`$SYNC_TMP` from that step; in manual-diff
mode the clone's copy with `--source "$WORKFLOW_CLONE/AGENTS.md"`). The block was
written already, so the first line reads `AGENTS.md: unchanged`; report the
`migration:` line. What moves is **everything** below the file's own header —
its `# ` title, the `> ` blockquote describing the file, and the `---` that
closes them — in its original order with headings unchanged, except the four
generic sections the block owned when `project.md` was written (`### Code Economy`,
`### Surgical Changes` — now § *Changing Code* —, `### Ambiguity Protocol`, `### Large-Artifact Handoff`) and the `### Task
Tracking` prose that explained where the pointer lived. The pointer line itself
moves and is written first, directly below the end marker, so
`/task-registry` finds it in `AGENTS.md`. A `## Project-Specific Rules` heading
already below the end marker is reused rather than duplicated. `AGENTS.md` is
written first and `.claude/project.md` deleted last, so an interrupted run
leaves a redundant copy the next run removes — never a lost section.

| Outcome | Meaning |
|---------|---------|
| `migration: moved <n> section(s), .claude/project.md deleted` | done; `git diff` shows the sections below the end marker |
| `migration: nothing to move` | no `.claude/project.md` — already migrated, or the project never had one |
| exit 2, `'## Deployment Targets' is also below the end marker` | the table exists in both files; nothing was written and `project.md` is intact — merge the two tables by hand, then re-run this step |

The CI mirror (`sync-template.yml`) never runs this step: it adds and
overwrites but never deletes, and the migration ends in a delete. A project
synced only by CI migrates on its first hand-run `/sync`.

### Step 6.7 — Retire the Weekly Sync Caller

Projects keep in sync by running `/sync` (the session banner reports drift), so the
weekly CI caller that opened one sync PR per project is retired. A project that
still has `.github/workflows/sync-workflow.yml` whose `uses:` names
`sync-template.yml` is flagged here — callers written before the repository
rename still name the old repository, a path GitHub no longer
resolves for reusable workflows, so every weekly run ends `failure` with zero jobs.

```bash
grep -nE "^[[:blank:]]+(uses|'uses'|\"uses\")[[:blank:]]*:[[:blank:]]*['\"]?[^[:space:]#'\"]+/\.github/workflows/sync-template\.yml@[^[:space:]#'\"]+" .github/workflows/sync-workflow.yml 2>/dev/null
```

If the file exists, inspect the workflow even when the probe finds no match.
Confirm an active `jobs.<job_id>.uses` calls this template and the workflow is scheduled.
For a dedicated template caller, show the active line and ask before deleting
`.github/workflows/sync-workflow.yml` (`git rm`). Include an approved deletion
in the sync commit. Preserve customized workflows and their project-owned jobs.
If a caller stays, ask before updating only its stale reusable workflow reference to
`Joaovsales/jplugin-agentic-development/.github/workflows/sync-template.yml@master`.

### Step 6.8 — Commit the Sync

Every step that changes the project has run by now: Step 5's writes, Step 6.4's
deletions and any `.claude/sync-keep.candidate` it wrote, Step 6.6's migration
and Step 6.7's approved deletion. One commit covers them all, so a
`git checkout .` cannot bring the retired copies back and the next `/sync` does
not report the same retire list again.

1. Run `git status --short` and `git diff --stat` to confirm what changed,
   deletions included
2. Ask the user if they want to commit the sync, staging deletions with the rest
   (`git add -A` over the synced paths):
   - Suggested message: `chore: sync workflow updates from jplugin-agentic-development`
   - A `.claude/sync-keep.candidate` goes in the same commit rather than being
     left untracked beside it

### Step 7 — Optional: Re-wire graphify

Read the pinned version from the template source fetched in Step 2, rather than
assuming the downstream project has `.agents/graphify.pin`.

In git remote mode:

```bash
GRAPHIFY_PIN="$(git show "workflow/$WORKFLOW_BRANCH:.agents/graphify.pin")"
```

In manual diff mode:

```bash
GRAPHIFY_PIN="$(cat "$WORKFLOW_CLONE/.agents/graphify.pin")"
```

If the source pin cannot be read, report that failure and skip this optional step.
The package is `graphifyy`, from the canonical
`github.com/Graphify-Labs/graphify` repository. An agent never
installs or upgrades it: if absent or a different version, report the command
`pipx install --force graphifyy==<PIN>` with the pin substituted. A person can
run `install.sh` for its interactive y/N offer; never invoke that installer from
a skill. Missing graphify is optional and never blocks sync.

Do not run `graphify claude install`: it restores a stock PreToolUse hook that
requests the whole report. The person's `install.sh` run owns wiring, moves its
rules into `AGENTS.md`, strips that hook and bounds queries with
`timeout 20 graphify query "<question>" --budget 1500`.

When the CLI and graph exist, refresh the machine-local graph if stale:

```bash
if command -v graphify >/dev/null 2>&1 && [ -f graphify-out/graph.json ]; then
  timeout 120 graphify update . || echo "graphify refresh failed — use Grep"
fi
```

Report one outcome line and continue; every graph failure falls back to Grep.
The pin's upstream command forms remain `query --budget`, `explain`, `path`,
`update .`, `claude install` and `hook install` (PyPI graphifyy 0.9.109,
canonical repository's `v8` branch, checked 2026-11-15). This pin also ships
`graphify --version` and stock `graphify hook-guard read/search` PreToolUse
commands; the installer strips those guards as well as legacy report hooks.

## Edge Cases

- **`CLAUDE.md` is rewritten, never merged**: it holds the single line `@AGENTS.md`. A downstream `CLAUDE.md` that still carries the old inline rules is replaced by the pointer in the same Step 5 run that writes the block, so no session ever loads the pointer alone. `CLAUDE.local.md` is loaded by Claude Code natively and needs no import line.
- **`AGENTS.md` missing in the target project**: the script creates it with the block alone (`AGENTS.md: appended`); project rules go below the end marker afterwards.
- **settings.json merge**: If the project has custom hooks in `.claude/settings.json`, show both versions and help the user merge rather than overwrite. Syncing this file installs no hook — the three lifecycle events come from the plugin's `hooks/hooks.json` (see Automatic Drift Notification). The Step 5 merge removes only an entry whose command names `.claude/hooks/<name>.sh`; a project's own hooks stay.
- **A project with no `.agents/`**: nothing to remove; Step 6.4 prints `retire: (none)`. The project runs entirely from the install.
- **The template repository itself**: its `.agents/` *is* the install (`<jplugin root>` is the repo's `.agents`), so `/sync` is never run here.
