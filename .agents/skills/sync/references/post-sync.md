# Post-Sync

The detailed post-sync workflow lives here so native skill loading can deliver the complete steps within its body limit. `<this skill>` still means the loaded `/sync` skill directory.

### Step 6 — Post-Sync

Steps 6.4 to 6.7 still delete and migrate files, so the commit comes last, in
Step 6.8. Report these here:

1. If `CLAUDE.md: written` replaced a full rules file with the pointer, say so: Claude Code now reads the block through `AGENTS.md`. A project that still has `.claude/project.md` is no longer importing it — Step 6.6 moves that file's content below the end marker in this same run; until it has run, the pointer and Deployment Targets there are still read (with a notice) and any other team text is loaded by nothing
2. On the sync that first removes vendored copies (Step 6.4), say where the harness runs from now: Claude Code from the plugin, Codex and Pi from `~/.agents`, which one run of `scripts/install-codex.sh` from a template checkout fills. Nothing in the project is needed for either. A project allow rule written for a vendored path, such as `Bash(python3 .agents/skills/*)`, matches nothing any more; the user rewrites it for the install path or drops it.
3. Antigravity reads `AGENTS.md` natively. Its explicit workspace snapshot lives under `.agents/plugins/jplugin/`; project-owned `.agents/plugins.json`, `.agents/skills.json` and `.agents/hooks.json` are outside the retired roots and stay untouched. `/sync` updates only the managed instruction block and does not install or enable the native plugin.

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
`deslop` → `/quality-gate` Phase 1 and Phase 2; `verify-e2e` → `/verify-evidence --scope e2e`; `route` → `/go`
and `/wrap-up-session` § *The Pull Request*.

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
