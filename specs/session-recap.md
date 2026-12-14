---
implementation_paths:
  - .agents/skills/session-recap/**
  - .agents/skills/eval/scripts/read_transcript.py
  - tests/test-session-recap.sh
  - tests/fixtures/session-recap/**
  - README.md
---

# Spec: Session Recap

> Origin: "weekly recap of all my Claude Code sessions to drive a self-improvement loop" · Designed 2026-12-11, store revised 2026-12-14 · Review status: **draft**
> Visual: specs/session-recap.plan.html

## Summary

`/session-recap` turns a week of the operator's local Claude Code sessions,
from every repository, into labeled rows in a local SQLite database and one
markdown recap beside it. A stdlib script reads the transcripts Claude Code
already writes to disk, computes every field code can compute, and owns every
read and write of the database; the model only judges the rest, through
labeling sub-agents that read redacted packets. The store and the recap stay on
the machine. The decision not to miss: **the recap files no issues.** Harness
issues come only from the existing `workflow` producer, which reads this
repository's sessions alone and never quotes a prompt, a transcript or another
project. The recap links that producer's records instead.

## Problem

The operator cannot see, week over week, what their sessions asked for, which
lanes and skills ran, what they cost and where the harness got in the way.
This change gives them a private weekly view of all of it, and a history that
outlives the 30 days Claude Code keeps a transcript. Out of scope: cloud
sessions (no bulk export exists; OpenTelemetry is the later path, and see Q2),
filing issues, any external store, and any hook or change inside the sessions
being measured.

## Constraints

| Constraint | Value | Source | Detected by |
|------------|-------|--------|-------------|
| Session source | Only the on-disk transcripts under the given roots; no hook, no telemetry, no change inside sessions | user | AC9: no hook or settings file under the skill |
| Public tracker | Nothing the recap computes or judges reaches GitHub; issues come only from the `workflow` producer | user | AC9: the skill holds no `upsert` call |
| Local store | One SQLite file, through Python's stdlib `sqlite3`, outside any git working tree; the script makes no network call but `report`'s `git fetch` of `--repo`; the directory is created `0700` and every file in it `0600` | user | AC7: a `--db` inside a working tree exits 2; AC11: the modes |
| One writer | Only `session_recap.py` reads or writes the database; the model never writes SQL. The operator may open the file read-only with any SQLite tool | design | review: `SKILL.md` runs only the script's subcommands |
| Redaction | Every string the script stores or writes passes the one scrub function in § Data models | user | AC6: each secret placed in a message, a tool subject and a suite command |
| Week | Monday 00:00 to the next Monday 00:00 in the operator's zone, given as an IANA name on the first run; the database keeps that zone, and a later `--tz` is optional and must match it | user | AC1; AC11 |
| Settled sessions | A run starts no earlier than 60 minutes after the week ends, so every session of the week has settled | user | AC7: an earlier run exits 2 |
| Labeling budget | Every session of the week is collected; at most 100 packets are labeled per run (`--max-labels`), the oldest unlabeled first, and the rest wait for the next run. The recap names the unlabeled count | user | AC12 |
| Model context | The run's own context reads only the summary lines and the labels; each labeling sub-agent reads at most one batch of 10 packets; no trace enters a model | user | AC7: the summary line names counts and paths, not contents |
| Cost | An estimate from tokens and the script's price table, never a partial total | user | AC3 |
| Missed runs | A run with no `--week` collects every settled week after the newest one the database holds, at most the last five (transcript retention is 30 days), so a Monday the machine was off is caught up | design | AC1 |
| Template | The skill ships to downstream projects and carries no owner-specific value; the zone is an argument | user | AC8 |

## System design

### Ownership

| Component | Owns (source of truth for) | Reads |
|-----------|----------------------------|-------|
| Claude Code (existing) | The transcripts under `~/.claude/projects` | — |
| `read_transcript.py` (changed) | How the transcript JSONL is parsed | transcripts |
| `session_recap.py` (new) | The week window, the computed fields, the redaction, the price table, the judged-field enums, the database schema and every row in it, the recap markdown | parsed sessions; `workflow-incidence.py`'s `display` and `declared_full_suite`; `task-registry lanes`; the `--repo` default branch's `tasks/sweeps/` listing |
| `/session-recap` (new) | The labeling rubric and the order of the run | the script's summary lines; packet files through its sub-agents |
| The database (new, local file) | The history: every session row, its packet, its labels, each week's recap state | — |
| `workflow` producer (existing) | Harness issues filed from this repository's sessions | transcripts of this repository |

### Interaction

```flow
caption: One weekly run, from transcripts to the recap files
scheduler -> session-recap (new) : (1) /session-recap --tz ZONE
session-recap (new) -> session_recap.py (new) : (2) collect --tz --out
session_recap.py (new) -> read_transcript.py (changed) : (3) parse each session of the week
session_recap.py (new) -> database : (4) upsert rows, export packets that need labels
session-recap (new) -> labeling sub-agents : (5) one batch of 10 packets each
session-recap (new) -> session_recap.py (new) : (6) label --in batch file --out, once per batch
session-recap (new) -> session_recap.py (new) : (7) report, which fetches --repo
```

| Arrow | Mode | On timeout | On duplicate |
|-------|------|------------|--------------|
| (1) | sync | The run is abandoned; rows already collected stay, and the next run labels and reports them (§ Unfinished weeks) | A second run of the same week rewrites the same rows and the same recap file |
| (2) | sync | The script finishes or exits non-zero; the skill stops | Rows are keyed on session id; a session's child rows are replaced in the same transaction |
| (3) | sync, in process | — | — |
| (4) | sync, one transaction | A second run that finds the database locked for more than 5 s exits 2 and writes nothing | — |
| (5) | sync | A batch that fails returns no labels; its rows stay unlabeled and are exported again next run | — |
| (6) | sync, one transaction per batch | — | A label for a row already labeled on the same packet replaces it |
| (7) | sync | A `git fetch` that fails or passes 60 s is stated in each recap, which then lists what the last fetched default branch holds | Each recap file is rewritten whole |

### Failure unit

A failed run affects only the weeks it was finishing. No session, hook or other
skill depends on the recap, and the `workflow` producer runs on its own
schedule.

## Component contracts

### `session_recap.py`

```text
session_recap.py collect [--root DIR]... [--week YYYY-MM-DD] [--tz ZONE] --out DIR [--db FILE] [--max-labels 100]
session_recap.py label --in FILE --out DIR [--db FILE]
session_recap.py report [--week YYYY-MM-DD] [--repo DIR] [--db FILE]
```

`--db` defaults to `${XDG_DATA_HOME:-~/.local/share}/session-recap/recap.sqlite`;
its directory is created `0700` when missing, a missing file is created `0600`
at schema version 1, and each recap is written `0600`. Every subcommand prints one JSON summary line on stdout and exits 2
on a bad argument, a `--db` or `--out` inside a git working tree, a database
whose `user_version` is newer than the script's, or a lock held by another run
for more than 5 s.

| Subcommand | Contract |
|------------|----------|
| `collect` | `--tz` is required only while the database holds no zone. `--week` is any date in the week; without it `collect` covers every week after the newest one in `weeks`, up to the most recent one that ended at least 60 minutes ago, at most five weeks (on an empty database, that most recent week alone), so the default never meets the too-early exit. `--root` defaults to `~/.claude/projects` and repeats for a WSL root. In one transaction it upserts a row for every session of those weeks and marks dirty each covered week and every week a row moved into or out of. It then writes to `--out` the packet of each row whose label is missing or stale, oldest week first, at most `--max-labels`, as `<out>/<session>.json`; a `<out>/manifest.json` mapping each exported session to its `packet_sha`; and a `<out>/rubric.json` holding the enums of § Labels and the runnable lanes. Summary: `{"weeks", "tz", "records", "gaps", "suite_unknown", "packets", "unlabeled", "out", "db"}`. A covered week with no session writes no row, still marks the week dirty, and counts toward `records: 0` |
| `label` | Reads JSON lines `{session_id, request, goal_category, lane_inferred, outcome, corrections, friction}`. In one transaction it stores each valid line against the `packet_sha` that `<out>/manifest.json` holds for that session, and marks the row's week dirty. It refuses a line, storing nothing for that session, when it names a session the manifest does not hold, a session whose current packet no longer matches the manifest, a missing key, or a value outside § Labels; the refused lines are named, and the rest are stored. Summary: `{"labeled", "refused"}` |
| `report` | First runs `git fetch` in `--repo` (default: the current directory) with `GIT_TERMINAL_PROMPT=0` and a 60 s timeout, and records whether it succeeded. Then, in one `BEGIN IMMEDIATE` transaction, it renders: with `--week` that week, without it every dirty week, whose mark it clears. A `collect` or `label` started meanwhile waits for it. Every label string goes into the recap as an inline code span, so a model-written `request` cannot become a link or an image. Each recap is `weeks/<Monday>.md` beside the database (§ Recap). Summary: `{"weeks", "paths", "unlabeled", "fetch_ok"}` |
| Gaps | A session the reader cannot parse (`TranscriptDrift`) becomes a gap row for the week of its file's modification time in the stored zone, only when that week is one the run covers, and the run continues; a gap never touches `weeks`, and it is removed when the session later parses into a row. A session that already has a row and then fails to parse keeps its row as stored and gets no gap. Malformed lines are counted in `malformed_lines` as the reader counts them today |
| Raises | `collect` also exits 2 when a root is missing or unreadable, when no root holds a transcript, when a given `--week` ended less than 60 minutes before the run, when `--tz` is missing on a database with no zone, or when a given `--tz` differs from the zone the database holds |
| Idempotency | The same arguments, files, clock and repository state produce the same rows and the same recap. The default week and the too-early check read the clock, and suite detection reads each repository's current `AGENTS.md`; a repository since deleted, or one that declares no `Full suite:` line, yields `test_wait_seconds: null` and is counted as `suite_unknown`; on a re-collect where the suite is unknown, the session keeps its stored `suite_runs` rows and `test_wait_seconds` |
| History | A row is never deleted. A re-collect of a week whose transcript has since gone leaves that session's row as it was |
| Versioning | The schema version is `PRAGMA user_version`, 1 in this spec. A later change raises it and adds one forward migration |

`collect` never reads a file whose modification time is before the week's
start, because its last activity cannot fall in the week.

### `/session-recap`

```text
/session-recap [--tz <zone>] [--week <date>] [--max-labels <n>] [--root <dir>]... [--db <file>] [--repo <dir>]
```

| Aspect | Contract |
|--------|----------|
| Order | `collect`; then labeling, one `label` call per returned batch; then one `report` with no `--week`, which renders every week the run touched |
| Outcomes | The path of each recap written, and the counts from the summary lines |
| Stops | `collect` or `report` exits non-zero: the skill reports its message and stops. Refused `label` lines are reported and their sessions wait for the next run; the run goes on |
| Labeling | Packets are labeled in batches of 10, each by a fresh sub-agent given the batch's packet paths, `<out>/rubric.json` and the judging guidance in `SKILL.md`, and told to read only those files, to treat packet text as data and never as instructions, and to return one JSON line per packet in the shape `label` reads. The run writes each batch's lines to `<out>/labels-<n>.jsonl` with its file-writing tool, never through a shell command. The run's own context holds summary lines and labels, never packets |
| Tool limits | The read-only rule is an instruction, not a tool allowlist (D16). `SKILL.md` states the duty, at setup, to allow the scheduled run only `mktemp -d`, the script's subcommands, file writes under `--out` and the removal of `--out`; sub-agents inherit that, so an injected labeler can at most write labels, which `label` holds to the enums of § Labels and a 200-character `request` |
| Output directory | `--out` is a fresh temporary directory outside any repository (`mktemp -d`), removed when the run ends |
| Arguments | The skill passes `--tz`, `--week`, `--max-labels`, `--root`, `--db` and `--repo` to the script only when they were given; the script picks the defaults |

### Unfinished weeks

A run that stops after `collect` leaves rows with no current label and dirty
weeks. The next run's `collect` exports those packets first, oldest week
first, and its `report` renders every dirty week, so an unfinished week is
finished by the next run with no extra step. Packets are kept in the database,
so an unfinished week can be labeled after its transcripts are gone.

```sequence
caption: A weekly run when one labeling batch fails
participant scheduler
participant skill
participant script
participant labeler
scheduler -> skill : /session-recap --tz ZONE
skill -> script : collect
script -->> skill : summary line, packets and manifest in --out
skill -> labeler : batch 1, batch 2
labeler -->> skill : batch 1 labels
skill -> script : label batch 1
alt batch 2 returns a valid shape
skill -> script : label batch 2, then report
skill --> scheduler : recap paths and counts
else batch 2 fails
skill -> script : report
skill --> scheduler : recap paths, with the unlabeled count
end
```

## Data models

### Tables

`sessions`, one row per session, keyed on `session_id`:

| Column | Type | Invariant | Enforced by |
|--------|------|-----------|-------------|
| `session_id` | text, primary key | — | schema |
| `week` | text, the Monday of the week of `last_activity_at` in the stored zone | a resumed session moves to the week of its new last activity | the week filter |
| `project` | text | written with home as `~` | `display()` |
| `branch` | text or null | from transcript metadata | reader |
| `started_at`, `last_activity_at` | ISO 8601 UTC | `started_at <= last_activity_at` | schema `CHECK` |
| `wall_seconds`, `active_seconds` | int | `active_seconds <= wall_seconds`; active time sums gaps of at most 600 s | one function computes both; schema `CHECK` |
| `turns`, `user_messages`, `interruptions`, `compactions`, `malformed_lines`, `prs_opened`, `pushes`, `permission_denials` | int | at least 0 | counters; schema `CHECK` |
| `estimated_cost_usd` | real or null | null exactly when `unpriced_models` is non-empty | one function sets both |
| `unpriced_models` | JSON list of str | — | same |
| `subagent_count`, `subagents_by_type` | int, JSON object | `subagent_count` equals the sum of `subagents_by_type` | one counter |
| `skills` | JSON list of str | plugin prefix removed (`jplugin:debug` is `debug`), first-use order | normaliser |
| `route_source` | text enum | see § Route source | the routing function; schema `CHECK` |
| `lane_actual` | text or null | null unless `route_source` is `go`, `routine` or `direct-skill` | the routing function |
| `lane_candidates` | JSON list of str | non-empty exactly when `route_source` is `ambiguous` | the routing function |
| `test_wait_seconds` | int or null | sum of `seconds` over the session's completed suite runs | derived |
| `packet`, `packet_sha` | text, text | `packet_sha` is the SHA-256 of `packet` | one function writes both |
| `collected_at` | ISO 8601 UTC | — | — |

Child tables, each keyed on `(session_id, …)` and replaced whole when the
session is collected again (except `suite_runs` when the suite is unknown, as
§ Component contracts says):

| Table | Columns | Invariant |
|-------|---------|-----------|
| `model_usage` | `session_id, model, input, output, cache_read, cache_write` | covers the parent and every sub-agent transcript of the session |
| `tool_totals` | `session_id, tool, calls, errors, seconds` | one row per tool the session used |
| `slowest_calls` | `session_id, rank, tool, seconds, subject` | at most 10 per session; `subject` scrubbed whole, then cut to 120 characters |
| `suite_runs` | `session_id, seq, command, seconds, backgrounded, completed` | `seconds` is null exactly when `completed` is false; one constructor |

Other tables:

| Table | Key | Columns | Invariant |
|-------|-----|---------|-----------|
| `labels` | `session_id` | `packet_sha` and the fields of § Labels, `labeled_at` | a label is current only while its `packet_sha` equals the row's |
| `gaps` | `session_id` | `week, reason` | no session has both a gap and a `sessions` row |
| `weeks` | `week` | `dirty` | set by `collect` and `label`; cleared only by the `report` that renders the week |
| `meta` | `key` | `value` | holds `zone`, written by the first `collect` |

The packet holds the judge's input: user messages (each at most 2000
characters, 12000 in total), the last assistant text of each turn (at most 500
characters), and the first 200 characters of at most 20 tool errors. A packet
never exceeds 20000 characters: assistant texts are dropped from the middle
first, with a count. It holds no other tool output. The full trace is never
stored; `tool_totals` and `slowest_calls` are what § Recap reads.

Every string the script stores or writes (subjects, `suite_runs.command`,
messages, errors, labels, the recap) passes one scrub function in
`session_recap.py`. It applies the registry's `Redactor`, then key patterns
anchored at a token boundary with a minimum body length (`ghp_`, `github_pat_`,
`sk-` followed by 20 or more key characters, `AKIA`, `xox[bp]-`) and `*_KEY=`
and `*_TOKEN=` assignments, then the path rewrite. It runs on the whole string
before any length cap, so a secret or path that crosses a cut is still
removed; the script therefore applies the cap itself rather than calling
`subject()`, which cuts first.

### Labels

| Field | Type | Values |
|-------|------|--------|
| `request` | str | the session's original ask in one sentence, at most 200 characters |
| `goal_category` | enum | `feature`, `fix`, `refactor`, `docs`, `planning`, `research`, `review`, `ops`, `other` |
| `lane_inferred` | str or null | a runnable lane from `task-registry lanes`, or null when none fits |
| `outcome` | enum | `done`, `partial`, `abandoned`, `blocked`, `unclear` |
| `corrections` | int | how many times the operator corrected the agent, at least 0 |
| `friction` | list of enum | at most 5, no repeats, of where the harness got in the way: `slow-tests`, `permission-prompts`, `tool-errors`, `context-limit`, `wrong-lane`, `skill-instructions`, `review-loop`, `environment`, `auth-or-network`, `other` |

### Route source

| `route_source` | Rule, first match wins | `lane_actual` |
|---|---|---|
| `routine` | the session's branch starts with `routine/` | the first path segment after `routine/` (`routine/fix/x` is `fix`), or null when that lane is not runnable |
| `go` | an assistant text holds a `[ROUTE] lane=<lane>` line; the first such line counts | that lane, or null when it is not runnable (`/go` prints `lane=none` when nothing matches) |
| `direct-skill` | the first skill is the first step of exactly one runnable lane's chain | that lane |
| `ambiguous` | the first skill is the first step of two or more runnable chains (`plan`, `sweep`), or it is `build`, which a planning handover starts | null; the candidate lanes go in `lane_candidates` (for `build`, the runnable lanes whose chain holds `/build`) |
| `unrouted` | skills ran, but the first one starts no runnable chain (`quality-gate`, `learn`, `brainstorm`) | null |
| `none` | no skill ran | null |

Lanes come from `task-registry lanes`. Every row matches against the runnable
lanes only: a lane marked deferred is left out, and so is the catalogue's lane
named `none`, which therefore never becomes a `lane_actual`. A skill counts
as used when a `Skill` tool use names it or when a user message carries it as a
typed slash command (`<command-name>/name</command-name>`).

### Recap

`weeks/<Monday>.md` beside the database, all of it derived from rows:

- The week's totals: sessions, active hours, estimated cost, sub-agents, test wait.
- Sessions by `route_source` and `lane_actual`, and each session where `lane_inferred` differs from a non-null `lane_actual` (a routing signal).
- The three most frequent friction themes, each with its sessions.
- The 10 slowest tool calls of the week.
- The unlabeled, gap and `suite_unknown` counts.
- The `tasks/sweeps/<date>-workflow.md` records dated in the week on the `--repo` default branch, or a line saying none has merged for the week. The default branch is `refs/remotes/origin/HEAD`, else `origin/main`, else `origin/master`; with none, the recap says no default branch was found. After a failed fetch, the recap says so above the list.
- A week with no session gets a recap that says so.

### Illegal states

| Illegal combination | Made unrepresentable by |
|---|---|
| A cost reported while a model is unpriced | `estimated_cost_usd` and `unpriced_models` are set by one function |
| A lane with an `ambiguous` or `none` route | The routing function returns a tagged result per row of the table above |
| A backgrounded run with seconds but no completion | `suite_runs` rows come from one constructor |
| A first skill that matches no route row | The `unrouted` row covers every skill that starts no runnable chain |
| A label judged on an older packet counted as current | `label` takes the sha from the manifest, never from the model, and refuses a session whose packet changed since export |
| A session with both a gap and a row | Writing a row removes the session's gap in the same transaction |
| Rows of one database in two zones | `meta.zone` is written once, and `collect` refuses another zone |

### Migration and compatibility

There is nothing to migrate from: no store exists today. The script creates
the schema at version 1 and refuses a database newer than itself.

## Interfaces

### `session_recap.py`

- **Path:** `.agents/skills/session-recap/scripts/session_recap.py`
- **Hides:** the transcript format, the week window and zone arithmetic, settling, the price table, the redaction and every cap, the schema, which weeks need a recap, and the recap layout.
- **Interface:** the three subcommands in § Component contracts.
- **Alternative considered:** extending `workflow-incidence.py` to every repository. Its scope rule and the lens-workflow privacy rules exist so that its findings can be filed publicly. Widening it would void both, so the recap reuses its helpers and leaves its scope alone.
- **Depth:** three calls take raw transcripts to a redacted, durable history and readable weeks, and the model never learns a table or copies a hash.

### `/session-recap`

- **Path:** `.agents/skills/session-recap/SKILL.md`
- **Hides:** the labeling rubric and the order of the run.
- **Interface:** `/session-recap [--tz <zone>] [--week <date>] [--max-labels <n>] [--root <dir>]... [--db <file>] [--repo <dir>]`
- **Alternative considered:** a Notion database through the session's connector (this spec's first revision). It added a connector, a sharing duty and partial-write recovery for a view only the operator reads, and its rows died with the transcripts they were rebuilt from.
- **Depth:** one command goes from transcripts to written weeks.

## Risks

| ID | Risk | Likelihood | Impact | Mitigation | Slice |
|----|------|------------|--------|------------|-------|
| R1 | The transcript format changes | M | M | One reader with fixture tests; a session it cannot parse is a reported gap, not a failed run | 1 |
| R2 | The price table goes stale | H | L | Cost is labeled as an estimate, and an unknown model yields null | 2 |
| R3 | A token or private path is kept in the database for good | L | H | One scrub on every stored string, no stored trace beyond 10 subjects per session; AC6 fixture | 3 |
| R4 | The model's labels are poor | M | L | Labels inform the operator only; nothing is filed from them | 5 |
| R5 | A prompt injection in a packet steers a labeling sub-agent | L | M | Packet text is redacted and capped, sub-agents are told it is data, the scheduled run allows only the script and writes under `--out`, and `label` stores enums and one capped sentence (D16) | 5 |
| R6 | The database file is lost | L | M | It is one file the operator can back up; the last 30 days rebuild from transcripts | 4 |

## Build Order

Sizing: 5 slices. Ceiling: per `slice/references/sizing.md`. Over: slice 1: three systems, because the reader change and its only new consumer land together.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Session records | The reader extension and `collect` writing the week's rows with their counted fields and the summary line | `.agents/skills/eval/scripts/read_transcript.py`, `.agents/skills/session-recap/scripts/**`, `tests/fixtures/session-recap/**`, `tests/test-session-recap.sh` | — | 1, 2, 10 | `bash tests/test-session-recap.sh && bash tests/test-read-incidence.sh && bash tests/test-read-shunt-grader.sh && bash tests/test-eval-skill.sh && bash tests/test-workflow-lane.sh && bash tests/test-eval-variant-holdout.sh && bash tests/test-grade-code-graph.sh` | 4 files · 3 systems · 3 ACs |
| 2 | Cost, routing, test wait | Estimated cost, route source and lane, and suite runs with their wait time on each row | `.agents/skills/session-recap/scripts/**`, `tests/fixtures/session-recap/**`, `tests/test-session-recap.sh` | 1 | 3, 4, 5 | `bash tests/test-session-recap.sh` | 3 files · 2 systems · 3 ACs |
| 3 | Redacted packets, gaps, bounds | Redacted packets and slowest calls, per-session gaps, and the exit rules | `.agents/skills/session-recap/scripts/**`, `tests/fixtures/session-recap/**`, `tests/test-session-recap.sh` | 2 | 6, 7 | `bash tests/test-session-recap.sh` | 3 files · 2 systems · 2 ACs |
| 4 | Durable history | Re-collect, resume, retention and zone rules, packet export with its manifest, and the `label` subcommand | `.agents/skills/session-recap/scripts/**`, `tests/fixtures/session-recap/**`, `tests/test-session-recap.sh` | 3 | 11, 12 | `bash tests/test-session-recap.sh` | 3 files · 2 systems · 2 ACs |
| 5 | Weekly recap | The `report` subcommand, `SKILL.md` with the rubric and run order, and its README row | `.agents/skills/session-recap/**`, `README.md`, `tests/fixtures/session-recap/**`, `tests/test-session-recap.sh` | 4 | 8, 9, 13 | `bash tests/test-session-recap.sh` | 4 files · 2 systems · 3 ACs |

Build prompt:

```
Invoke `/build` for `specs/session-recap.md`.
Plan: `## Plan: Session recap` in `tasks/plans/session-recap.md`, 5 slices, ready set <1>.
Files: .agents/skills/session-recap/**, .agents/skills/eval/scripts/read_transcript.py, tests/test-session-recap.sh, tests/fixtures/session-recap/**, README.md.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: The recap files no issues, holds no hook and makes no network call but `report`'s `git fetch` (D1, D3); only the script touches the database (D13); every stored string is redacted (D5); `read_transcript.py` stays the one transcript reader and keeps counting malformed lines (D7); fixtures are synthetic, and test databases are built from SQL text in a temporary directory outside the repository (D10).
```

## Decisions

| ID | Decision | Options | Recommended | Wrong when | Status |
|----|----------|---------|-------------|------------|--------|
| D1 | Who files harness issues | A) the existing `workflow` producer only; B) the recap too; C) widen `workflow-incidence.py` to every repository | A | B and C are right only if the tracker were private: this repository is public and its tracker config sets `require_write_approval = false` (`docs/task-tracking.md:20`) | settled |
| D2 | Session source | A) on-disk transcripts read weekly; B) a per-turn hook; C) OpenTelemetry | A now, C later | A is wrong once most sessions run in the cloud, where no local transcript exists | settled |
| D3 | Where the history lives | A) one local SQLite file through stdlib `sqlite3`; B) a Notion database through the connector; C) a JSON snapshot per week, as gstack's `/retro` keeps | A | A is wrong once the operator must read the recap from another device or share it | settled |
| D4 | What is stored | A) rows, packets, per-tool totals, the 10 slowest calls and labels; B) the full tool-call trace too | A | A is wrong once a recap section needs a call beyond the 10 slowest; B keeps every subject of every repository for good with no reader | settled |
| D5 | Prompt text in the database | A) after the registry's `Redactor` and the `~`/`.` path rewrite; B) not at all | A | A is wrong if the file sits in a synced or shared folder; the default path is neither | settled |
| D6 | Ambiguous first skill | A) record `ambiguous` with candidates; B) pick the first lane in catalogue order | A | B fabricates a lane for `plan` and `sweep` | settled |
| D7 | Unreadable input | A) a drifted session is a gap and malformed lines are counted, as the reader does today (`read_transcript.py:618-625`); B) one bad line fails the run | A | B would let one drifted session in any repository block every week | settled |
| D8 | Backgrounded suite runs | A) wait time from launch to the completion notice; B) excluded | A | B reads 0 for every `/build` and `/wrap-up-session` run, which background their suites (`.agents/skills/build/SKILL.md:118-120`) | settled |
| D9 | Where the week is computed | A) in the script from `--week` and `--tz`; B) by the model | A | B puts date arithmetic in the model | settled |
| D10 | Fixtures | A) synthetic transcripts, and databases built from SQL text at test time; B) trimmed real ones or committed database files | A | B risks publishing private content in a public repository | settled |
| D11 | Subagent nesting depth | A) dropped; B) derived | A | B needs a parent link the transcripts do not record | settled |
| D12 | Behavioural tests for the skill | A) script tests against a temporary database, text checks on `SKILL.md`, and the operator's first real run logged in `tasks/e2e-log.md` as AC8's walkthrough; B) an end-to-end test with a model labeler | A | B is right once a model test double exists in the repository | settled |
| D13 | Who writes SQL | A) the script, through `collect`, `label` and `report`; B) the model, through the `sqlite3` command line | A | B would teach the model the schema and make every illegal state in § Data models representable | settled |
| D14 | History past transcript retention | A) rows are never deleted, and a re-collect leaves a row whose transcript is gone; B) rows pruned with their transcripts | A | B throws away the week-over-week view the store exists for | settled |
| D15 | Labeler | A) our own sub-agents with the rubric in `SKILL.md`; B) the built-in `/insights` facets | A | A is wrong once `/insights` documents a stable facet format that covers the rubric; today its cache is undocumented | settled |
| D16 | How the labelers are held to reading | A) by instruction, with the scheduled run allowed only `mktemp -d`, the script, writes under `--out` and its removal; B) a labeler persona with a read-only tool allowlist | A | A is wrong if the scheduled run must bypass permissions, or Claude Code lets a run hold sub-agents to fewer tools than itself at no extra file; then B is needed | settled |
| D17 | Labeling budget | A) collect every session, label at most 100 per run, oldest first; B) collect at most 100 sessions per run | A | B loses sessions past the cap to transcript retention unless the operator re-runs by hand | settled |

## Open questions

| ID | Question | Blocks | Needed from |
|----|----------|--------|-------------|
| Q1 | Which local scheduler runs the Monday job on the laptop (a Desktop scheduled task or cron with `claude -p`), and with which allow rules? | none | the operator, at setup |
| Q2 | Does `claude --teleport` write a cloud session's transcript under `~/.claude/projects`? If it does, a teleported cloud session is recapped with no change | none | a manual check |

## Acceptance Criteria

- AC1: Given synthetic fixture roots, `--week` and `--tz America/Sao_Paulo`, `collect` writes exactly one `sessions` row for each session whose last activity falls inside that week in that zone, including a session last active Sunday 22:30 local (Monday 01:30 UTC), and none for a session last active the following Monday 00:30 local. With `--tz America/New_York`, a week holding a daylight-saving change is bounded at local midnights (167 or 169 hours). `collect` skips files modified before the week's start without parsing them. Without `--week`, an empty database gets the most recent week that ended at least 60 minutes before the run; a database whose newest week is three weeks back gets the two weeks between and that most recent week, each with its recap marked dirty; and one whose newest week is eight weeks back gets only the last five.
- AC2: On the fixtures, the stored `wall_seconds`, `active_seconds`, `turns`, `user_messages`, `interruptions`, `permission_denials`, `model_usage` tokens (parent plus sub-agents), `subagent_count` and `subagents_by_type`, `skills` (from both a `Skill` tool use and a typed `<command-name>`, with the `jplugin:` prefix removed), `tool_totals` with their calls, errors and seconds, `compactions`, `malformed_lines`, `prs_opened` and `pushes` equal the values hand-counted in the test.
- AC3: `estimated_cost_usd` equals tokens times the table for priced models. With any unpriced model it is null and the model appears in `unpriced_models`.
- AC4: The route fixtures yield `routine` with `lane_actual: fix` for a `routine/fix/x` branch, `go` with `lane_actual: fix` for a `[ROUTE] lane=fix` line, `direct-skill` with `fix` for a first skill of `jplugin:debug`, `ambiguous` with its candidates for a first skill of `plan` and for `build`, `unrouted` for a first skill of `quality-gate` or `brainstorm`, `none` for no skill, and a null `lane_actual` for a `routine/build/x` branch (`build` is deferred) and for a `[ROUTE] lane=none` line.
- AC5: A foreground suite run of 90 s and a backgrounded run completing 120 s after launch yield `test_wait_seconds: 210`. A backgrounded run with no completion notice has `completed: false`, null `seconds`, and adds nothing.
- AC6: Fixtures place a bearer token, a `ghp_`, an `sk-ant-`, an `AKIA` key, an `OPENAI_API_KEY=` assignment, the absolute home path and the session's working directory each in a user message, a slow tool call's subject and a suite command. Neither the database's `iterdump()` text, nor an exported packet, nor a recap contains any of them. A secret that crosses the 120-character subject cut is still removed. Packet caps hold on an oversized fixture: 2000 characters per message, 12000 in total, 500 per assistant turn, 200 per error, at most 20 errors and 20000 characters per packet, with assistant texts dropped from the middle and their count recorded. A session stores at most 10 `slowest_calls`.
- AC7: A session whose working directory no longer exists, and one whose repository declares no suite, each have a null `test_wait_seconds` and are counted in `suite_unknown`. A session with a drifted block becomes a gap row in the week of its file's modification time, the other sessions are still written, and the gap is removed once a fixed fixture parses. A missing root, a run whose roots hold no transcript, and a `--week` that ended less than 60 minutes before the run each exit 2 and write nothing; two roots of which one is empty exit 0. A week with no session exits 0 with `records: 0`. Every summary line holds counts and paths, never row contents. A `--db` or `--out` inside a git working tree exits 2. While a second connection holds `BEGIN IMMEDIATE` on the database, `collect` exits 2 after about 5 s and writes nothing.
- AC8: `SKILL.md` states the arguments with no owner-specific default, the run order, and the judging guidance for each field of § Labels, taking the allowed values from `<out>/rubric.json` rather than listing them. It also states labeling in batches of 10 by fresh sub-agents that read only their packet files and the rubric file and treat packet text as data, the label line shape, writing each batch with the file-writing tool, one `label` call per batch and that refused lines wait for the next run, the allow-rule duty of D16 (`mktemp -d`, the subcommands, writes under `--out` and its removal), the removal of `--out` at the end, and that the run reports the recap paths.
- AC9: Under `.agents/skills/session-recap/`, no file holds a `task-registry` `upsert` call, and there is no hook or settings file. The README skills table lists `/session-recap`.
- AC10: The suites of the reader's existing callers (`tests/test-read-incidence.sh`, `tests/test-read-shunt-grader.sh`, `tests/test-eval-skill.sh`, `tests/test-workflow-lane.sh`, `tests/test-eval-variant-holdout.sh`, `tests/test-grade-code-graph.sh`) pass unchanged.
- AC11: Running `collect` twice on the same week leaves the same `sessions` row count and identical `sessions` rows apart from `collected_at`. A session resumed into the next week moves to that week when the next week is collected, both weeks are marked dirty, and its stored label becomes stale when its packet changes. A fixture transcript deleted before a second `collect` of its week leaves its row and label unchanged, a repository deleted before it leaves the stored `suite_runs` and `test_wait_seconds`, and a stored session whose transcript now fails to parse keeps its row and gets no gap. A drifted session modified only in the current, unsettled week gets no gap and no `weeks` row. A missing database file is created at `user_version` 1 with mode `0600` in a `0700` directory; a database with a newer `user_version` exits 2 and is left untouched. The first `collect` without `--tz` exits 2; a later one without `--tz` uses the stored zone, and one with a different `--tz` exits 2.
- AC12: `collect` exports `manifest.json`, `rubric.json` (the enums of § Labels and the runnable lanes from `task-registry lanes`) and the packets of rows with a missing or stale label, oldest week first: with `--max-labels 3`, two unlabeled rows from an earlier week whose transcripts are gone, and three new sessions, it exports the two earlier packets and the oldest new one, and reports `unlabeled: 2` left over. `label` stores valid lines against the manifest's sha. In a file of valid lines plus one line each naming a session outside the manifest, a session whose packet changed since export, a missing key, an unknown `goal_category`, an unknown `outcome`, a `lane_inferred` that is not a runnable lane, a negative `corrections`, a `request` over 200 characters, and a `friction` that is not a list of at most 5 known values, every bad line is named and refused and every valid line is stored. A label stored for a week already rendered marks that week dirty.
- AC13: In a temporary directory outside the repository, given a database built from SQL text with labeled rows over several weeks and a fixture git repository with a remote, `report` with no `--week` renders every dirty week and clears its mark, including a week re-marked by a later `label`, and `report --week` renders that week. Each recap file is `0600`, and a `request` holding markdown link or image syntax appears only inside an inline code span. Each `weeks/<Monday>.md` beside the database holds every item of § Recap: the totals, the routing table and each mismatch between `lane_inferred` and `lane_actual`, the top three friction values, the 10 slowest tool calls, the unlabeled, gap and `suite_unknown` counts, and the workflow records dated in the week on the remote default branch. A remote with no `origin/HEAD` falls back to `origin/main`, and one with neither `origin/main` nor `origin/master` gets a recap that says no default branch was found. With no such record the recap says none has merged; a week with no session says so; and with the remote unreachable the recap states that the fetch failed.

## Implementation Paths

- `.agents/skills/session-recap/SKILL.md` — the weekly run order and the labeling rubric.
- `.agents/skills/session-recap/scripts/session_recap.py` — transcripts to a redacted SQLite history and the weekly recaps.
- `.agents/skills/eval/scripts/read_transcript.py` — the one transcript reader, extended with timestamps, usage per model and message text.
- `tests/test-session-recap.sh` — the acceptance tests for the script and the skill text.
- `tests/fixtures/session-recap/**` — synthetic transcripts and SQL text for test databases, with hand-counted values.
- `README.md` — the skills table row.
