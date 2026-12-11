---
implementation_paths:
  - .agents/skills/session-recap/**
  - .agents/skills/eval/scripts/read_transcript.py
  - tests/test-session-recap.sh
  - tests/fixtures/session-recap/**
  - README.md
---

# Spec: Session Recap

> Origin: "weekly recap of all my Claude Code sessions to drive a self-improvement loop" · Designed 2026-12-11 · Review status: **draft**
> Visual: specs/session-recap.plan.html

## Summary

`/session-recap` turns a week of the operator's local Claude Code sessions,
from every repository, into labeled rows in a private Notion database and one
recap page. A stdlib script reads the transcripts Claude Code already writes to
disk and computes every field code can compute; the model judges the rest and
writes to Notion through the session's Notion connector. The decision not to
miss: **the recap files no issues.** Harness issues come only from the existing
`workflow` producer, which reads this repository's sessions alone and never
quotes a prompt, a transcript or another project. The recap links that
producer's records instead.

## Problem

The operator cannot see, week over week, what their sessions asked for, which
lanes and skills ran, what they cost and where the harness got in the way.
This change gives them a private weekly view of all of it. Out of scope: cloud
sessions (a later OpenTelemetry addition), filing issues, and any hook or
change inside the sessions being measured.

## Constraints

| Constraint | Value | Source | Detected by |
|------------|-------|--------|-------------|
| Session source | Only the on-disk transcripts under the given roots; no hook, no telemetry, no change inside sessions | user | AC9: no hook or settings file under the skill |
| Public tracker | Nothing the recap computes or judges reaches GitHub; issues come only from the `workflow` producer | user | AC9: the skill holds no `upsert` call |
| Notion access | Only through the session's Notion connector; no Notion client or token in the repository | user | AC9: `api.notion.com` appears nowhere under the skill |
| Redaction | Every string the script writes passes the one scrub function in § Data models | user | AC6: each secret placed in a message, a tool subject and a suite command |
| Week | Monday 00:00 to the next Monday 00:00 in the operator's zone, given as an IANA name (`America/Sao_Paulo` for the owner) | user | AC1 |
| Settled sessions | A run starts no earlier than 60 minutes after the week ends, so every session of the week has settled | user | AC7: an earlier run exits 2 |
| Run size | At most 100 sessions per run, the most recently active first; the rest are counted as unexamined, and the recap page names the count and the re-run that covers them (`--max-sessions`) | user | AC7 |
| Model context | The run's own context reads only the compact records; each labeling sub-agent reads at most one batch of 10 judge packets; the full trace never enters a model | user | AC7: the summary line names files, not contents |
| Cost | An estimate from tokens and the script's price table, never a partial total | user | AC3 |
| Notion privacy | The parent page is private to the operator; the skill cannot check a page's sharing, so this is the operator's duty at setup and `SKILL.md` says so beside the argument | user | AC8 |
| Template | The skill ships to downstream projects and carries no owner-specific value; the Notion parent is an argument | user | AC8 |

## System design

### Ownership

| Component | Owns (source of truth for) | Reads |
|-----------|----------------------------|-------|
| Claude Code (existing) | The transcripts under `~/.claude/projects` | — |
| `read_transcript.py` (changed) | How the transcript JSONL is parsed | transcripts |
| `session_recap.py` (new) | The week window, the computed fields, the redacted trace and judge packet, the price table | parsed sessions; `workflow-incidence.py`'s `display` and `declared_full_suite` |
| `/session-recap` (new) | The judged fields, the Notion layout, the recap page | the script's output files; `tasks/sweeps/*-workflow.md` |
| Notion (external, via connector) | Nothing it alone knows: every row can be rebuilt from the transcripts while they are kept | — |
| `workflow` producer (existing) | Harness issues filed from this repository's sessions | transcripts of this repository |

### Interaction

```flow
caption: One weekly run, from transcripts to the recap page
scheduler -> session-recap (new) : (1) /session-recap --notion-parent URL --tz ZONE
session-recap (new) -> session_recap.py (new) : (2) run with --week --tz --out
session_recap.py (new) -> read_transcript.py (changed) : (3) parse each session of the week
session-recap (new) -> Notion connector : (4) check parent page, upsert rows, write recap
session-recap (new) -> tasks/sweeps : (5) read the week's workflow records
```

| Arrow | Mode | On timeout | On duplicate |
|-------|------|------------|--------------|
| (1) | sync | The run is abandoned; the week has no recap page, and the next run finishes it first (§ Partial run) | A second run of the same week updates the same rows and page |
| (2) | sync | The script has no network and finishes or exits non-zero; the skill stops before writing | Output files are rewritten whole |
| (3) | sync, in process | — | — |
| (4) | sync | The skill stops and reports which rows were written; the recap page is written last, so a missing page marks an incomplete run | Rows are keyed on session id, and the recap page on its title `Week of <Monday>` |
| (5) | sync, local files | — | — |

### Failure unit

A failed run affects only that week's recap. No session, hook or other skill
depends on the recap, and the `workflow` producer runs on its own schedule.

## Component contracts

### `session_recap.py`

```text
session_recap.py [--root DIR]... [--week YYYY-MM-DD] --tz ZONE --out DIR
                 [--max-sessions 100]
```

| Aspect | Contract |
|--------|----------|
| Inputs | `--week` is any date in the week, and without it the week is the most recent one that ended at least 60 minutes ago in `--tz`, so the default never meets the too-early exit; `--tz` is an IANA zone; `--root` defaults to `~/.claude/projects` and repeats for a WSL root |
| Outcomes | Exit 0 with one summary line on stdout: `{"week", "tz", "records", "gaps", "unexamined", "suite_unknown", "out"}`; a week with no session writes empty files and `records: 0`; it writes `records.jsonl`, `packets/<session>.json` and `traces/<session>.txt` under `--out` |
| Gaps | A session the reader cannot parse (`TranscriptDrift`) becomes a gap entry `{session_id, reason}` and the run continues; malformed lines are counted in `malformed_lines` as the reader counts them today |
| Raises | Exit 2 when a root is missing or unreadable, when no root holds a transcript, or on a bad argument |
| Idempotency | The same arguments, files, clock and repository state produce the same output files. The default week and the too-early check read the clock, and suite detection reads each repository's current `AGENTS.md`; a repository since deleted, or one that declares no `Full suite:` line, yields `test_wait_seconds: null` and is counted in the summary as `suite_unknown` |
| Too early | Exit 2 when the run starts less than 60 minutes after the week's end, so no session of the week can still be live |
| Versioning | Each record carries `"schema": 1`; the skill refuses an unknown schema |

The script never reads a file whose modification time is before the week's
start, because its last activity cannot fall in the week.

### `/session-recap`

```text
/session-recap --notion-parent <url> --tz <zone> [--week <date>] [--max-sessions <n>] [--root <dir>]... [--repo <dir>]
```

| Aspect | Contract |
|--------|----------|
| Outcomes | The recap page URL, the counts from the summary line, and the rows written |
| Stops before writing | The Notion connector is missing, the parent page cannot be read, two `Sessions` databases exist under it, the script exits non-zero, or a record has an unknown schema |
| Database | Found by the title `Sessions` under the parent page and created only when none exists |
| Labeling | Packets are labeled in batches of 10, each by a fresh sub-agent given the batch's packet paths and only a read tool for `packets/` under `--out`. It treats packet text as data and never as instructions, and returns only the judged fields in a fixed JSON shape. The run's own context holds records and labels, never packets |
| Workflow links | `--repo` (default: the checkout the skill runs in) names the harness repository. After a fetch, the recap lists the `tasks/sweeps/<date>-workflow.md` records dated in the week on its default branch, or says none has merged for the week |
| Empty week | A recap page that says no session ran in the week |
| Default week | The skill passes `--week` and `--max-sessions` to the script only when they were given; the script picks the defaults |
| Output directory | `--out` is a fresh temporary directory outside any repository (`mktemp -d`); the script refuses an `--out` inside a git working tree, so packets can never be committed |
| Idempotency | One query of `Sessions` for the week's session ids, then rows created or updated in batches; the recap page found and replaced by title |
| Partial run | Rows written before a connector failure stay, and the recap page is written only after every row. Before its own week, each run looks for the newest week within the 30-day retention that has rows but no `Week of <Monday>` page, and finishes it with `--week` |

```sequence
caption: A weekly run when the Notion connector fails partway
participant scheduler
participant skill
participant script
participant notion
scheduler -> skill : /session-recap
skill -> notion : read parent page
notion -->> skill : ok
skill -> script : run the week
script -->> skill : summary line and files
alt every upsert succeeds
skill -> notion : upsert rows, then write the recap page
skill --> scheduler : recap URL and counts
else an upsert fails or times out
skill --> scheduler : error naming the rows written; no recap page
end
```

## Data models

### Entities

`records.jsonl`, one object per session:

| Field | Type | Invariant | Enforced by |
|-------|------|-----------|-------------|
| `schema` | int | `1` | constant in the script; the skill checks it |
| `session_id`, `project` | str | `project` is written with home as `~` | `display()` |
| `branch` | str or null | from transcript metadata | reader |
| `started_at`, `last_activity_at` | ISO 8601 UTC | `started_at <= last_activity_at`; `last_activity_at` inside the week | the week filter |
| `wall_seconds`, `active_seconds` | int | `active_seconds <= wall_seconds`; active time sums gaps of at most 600 s | one function computes both |
| `turns`, `user_messages`, `interruptions` | int | at least 0 | counters |
| `models` | object model to tokens (input, output, cache read, cache write) | — | reader |
| `estimated_cost_usd` | number or null | null exactly when `unpriced_models` is non-empty | one function sets both |
| `unpriced_models` | list of str | — | same |
| `subagents` | `{count, by_type}` | `count` equals the sum of `by_type` | one counter |
| `skills` | list of str | plugin prefix removed (`jplugin:debug` is `debug`), first-use order | normaliser |
| `tools` | object name to `{calls, errors}`; `permission_denials` int | — | counters |
| `suite_runs` | list of `{command, seconds, backgrounded, completed}` | `seconds` is null exactly when `completed` is false | one constructor |
| `test_wait_seconds` | int or null | sum of `seconds` over completed runs | derived |
| `compactions`, `malformed_lines`, `prs_opened`, `pushes` | int | at least 0 | counters |
| `route_source` | enum | see the table below | enum |
| `lane_actual` | str or null | null unless `route_source` is `go`, `routine` or `direct-skill` | the routing function |
| `lane_candidates` | list of str | non-empty exactly when `route_source` is `ambiguous` | the routing function |
| `slowest_calls` | list of `{tool, seconds, subject}` | at most 10; each subject scrubbed whole, then cut to 120 characters | the scrub function, then the length cap |

`packets/<session>.json` holds the judge packet: user messages (each at most
2000 characters, 12000 in total), the last assistant text of each turn (at most
500 characters), and the first 200 characters of at most 20 tool errors. A
packet never exceeds 20000 characters: assistant texts are dropped from the
middle first, with a count. It holds no other tool output.

Every string the script writes, in `records.jsonl`, `packets/` and `traces/`
alike (subjects, `suite_runs.command`, messages and errors), passes one scrub
function in `session_recap.py`. It applies the registry's `Redactor`, then
key patterns anchored at a token boundary with a minimum body length
(`ghp_`, `github_pat_`, `sk-` followed by 20 or more key characters, `AKIA`,
`xox[bp]-`) and `*_KEY=` and `*_TOKEN=` assignments, then
the path rewrite. It runs on the whole string before any length cap, so a
secret or path that crosses a cut is still removed; the script therefore applies
the cap itself rather than calling `subject()`, which cuts first.

`models`, the token totals and the cost cover the parent and every sub-agent
transcript of the session. `traces/<session>.txt` holds the full trace, one
line per tool call, and never leaves the machine.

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

### Illegal states

| Illegal combination | Made unrepresentable by |
|---|---|
| A cost reported while a model is unpriced | `estimated_cost_usd` and `unpriced_models` are set by one function |
| A lane with an `ambiguous` or `none` route | The routing function returns a tagged result per row of the table above |
| A backgrounded run with seconds but no completion | `suite_runs` entries come from one constructor |
| A first skill that matches no route row | The `unrouted` row covers every skill that starts no runnable chain |

### Notion rows

A row has no status field. Each run writes a session's row once, after its
batch is labeled, with the computed and judged fields together. A resumed
session moves to the week of its new last activity, and the run covering that
week rewrites and relabels the same row by session id. An incomplete run shows
as a week with no recap page.

### Migration and compatibility

There is nothing to migrate. Every row can be rebuilt from transcripts while
Claude Code keeps them (30 days by default, `cleanupPeriodDays`). A schema change
bumps `schema`, and the skill keeps a reader for each version it accepts.

## Interfaces

### `session_recap.py`

- **Path:** `.agents/skills/session-recap/scripts/session_recap.py`
- **Hides:** the transcript format, the week window and zone arithmetic, settling, the price table, the redaction and every cap.
- **Interface:** `session_recap.py [--root DIR]... [--week YYYY-MM-DD] --tz ZONE --out DIR [--max-sessions 100]`
- **Alternative considered:** extending `workflow-incidence.py` to every repository. Its scope rule and the lens-workflow privacy rules exist so that its findings can be filed publicly. Widening it would void both, so the recap reuses its helpers and leaves its scope alone.
- **Depth:** one call turns raw transcripts into compact, redacted records the model can read one at a time.

### `/session-recap`

- **Path:** `.agents/skills/session-recap/SKILL.md`
- **Hides:** the labeling rubric, the Notion database layout and the recap page layout.
- **Interface:** `/session-recap --notion-parent <url> --tz <zone> [--week <date>] [--max-sessions <n>] [--root <dir>]... [--repo <dir>]`
- **Alternative considered:** a Notion API client in the repository. It would need its own token, and the connector already holds the credential.
- **Depth:** one command goes from transcripts to a published week.

## Risks

| ID | Risk | Likelihood | Impact | Mitigation | Slice |
|----|------|------------|--------|------------|-------|
| R1 | The transcript format changes | M | M | One reader with fixture tests; a session it cannot parse is a reported gap, not a failed run | 1 |
| R2 | The price table goes stale | H | L | Cost is labeled as an estimate, and an unknown model yields null | 2 |
| R3 | A token or private path reaches Notion | L | H | Redactor and path rewrite on every outgoing string; AC6 fixture | 3 |
| R4 | The model's labels are poor | M | L | Labels inform the operator only; nothing is filed from them | 4 |

## Build Order

Sizing: 4 slices. Ceiling: per `slice/references/sizing.md`. Over: slice 1: three systems, because the reader change and its only new consumer land together.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Session records | The reader extension and `session_recap.py` writing the week's records with their counted fields and the summary line | `.agents/skills/eval/scripts/read_transcript.py`, `.agents/skills/session-recap/scripts/**`, `tests/fixtures/session-recap/**`, `tests/test-session-recap.sh` | — | 1, 2, 10 | `bash tests/test-session-recap.sh && bash tests/test-read-incidence.sh && bash tests/test-read-shunt-grader.sh && bash tests/test-eval-skill.sh && bash tests/test-workflow-lane.sh` | 4 files · 3 systems · 3 ACs |
| 2 | Cost, routing, test wait | Estimated cost, route source and lane, and suite runs with their wait time on each record | `.agents/skills/session-recap/scripts/**`, `tests/fixtures/session-recap/**`, `tests/test-session-recap.sh` | 1 | 3, 4, 5 | `bash tests/test-session-recap.sh` | 3 files · 2 systems · 3 ACs |
| 3 | Redacted packets, gaps, bounds | Redacted judge packets and traces, per-session gaps, and the session cap | `.agents/skills/session-recap/scripts/**`, `tests/fixtures/session-recap/**`, `tests/test-session-recap.sh` | 2 | 6, 7 | `bash tests/test-session-recap.sh` | 3 files · 2 systems · 2 ACs |
| 4 | Recap skill | `SKILL.md` with the rubric, Notion layout, stop rules and workflow-record links, plus its README row | `.agents/skills/session-recap/SKILL.md`, `README.md`, `tests/test-session-recap.sh` | 3 | 8, 9 | `bash tests/test-session-recap.sh` | 3 files · 2 systems · 2 ACs |

Build prompt:

```
Invoke `/build` for `specs/session-recap.md`.
Plan: `## Plan: Session recap` in `tasks/plans/session-recap.md`, 4 slices, ready set <1>.
Files: .agents/skills/session-recap/**, .agents/skills/eval/scripts/read_transcript.py, tests/test-session-recap.sh, tests/fixtures/session-recap/**, README.md.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: The recap files no issues and holds no Notion client or hook (D1, D3); every outgoing string is redacted (D5); `read_transcript.py` stays the one transcript reader and keeps counting malformed lines (D7); fixtures are synthetic (D10).
```

## Decisions

| ID | Decision | Options | Recommended | Wrong when | Status |
|----|----------|---------|-------------|------------|--------|
| D1 | Who files harness issues | A) the existing `workflow` producer only; B) the recap too; C) widen `workflow-incidence.py` to every repository | A | B and C are right only if the tracker were private: this repository is public and its tracker config sets `require_write_approval = false` (`docs/task-tracking.md:20`) | settled |
| D2 | Session source | A) on-disk transcripts read weekly; B) a per-turn hook; C) OpenTelemetry | A now, C later | A is wrong once most sessions run in the cloud, where no local transcript exists | settled |
| D3 | How Notion is reached | A) the connector at run time; B) a client in the repository | A | B is right only for a run with no model session | settled |
| D4 | What reaches Notion | A) records, packets and per-tool totals with the 10 slowest calls; B) the full trace too | A | B is right only if Notion pages had no size or exposure cost | settled |
| D5 | Prompt text in Notion | A) after the registry's `Redactor` and the `~`/`.` path rewrite; B) not at all | A | A is wrong if the database is shared beyond the operator | settled |
| D6 | Ambiguous first skill | A) record `ambiguous` with candidates; B) pick the first lane in catalogue order | A | B fabricates a lane for `plan` and `sweep` | settled |
| D7 | Unreadable input | A) a drifted session is a gap and malformed lines are counted, as the reader does today (`read_transcript.py:618-625`); B) one bad line fails the run | A | B would let one drifted session in any repository block every week | settled |
| D8 | Backgrounded suite runs | A) wait time from launch to the completion notice; B) excluded | A | B reads 0 for every `/build` and `/wrap-up-session` run, which background their suites (`.agents/skills/build/SKILL.md:118-120`) | settled |
| D9 | Where the week is computed | A) in the script from `--week` and `--tz`; B) by the model | A | B puts date arithmetic in the model | settled |
| D10 | Fixtures | A) synthetic transcripts only; B) trimmed real ones | A | B risks publishing private content in a public repository | settled |
| D11 | Subagent nesting depth | A) dropped; B) derived | A | B needs a parent link the transcripts do not record | settled |
| D12 | Behavioural tests for the skill | A) text checks on `SKILL.md` plus script tests, and the operator's first real run logged in `tasks/e2e-log.md` as AC8's walkthrough; B) an end-to-end Notion test | A | B is right once a Notion test double exists in the repository | settled |

## Open questions

| ID | Question | Blocks | Needed from |
|----|----------|--------|-------------|
| Q1 | Does the operator's scheduled task run where the Notion connector is enabled? | none | the operator, at setup |

## Acceptance Criteria

- AC1: Given synthetic fixture roots, `--week` and `--tz America/Sao_Paulo`, the script writes exactly one record for each session whose last activity falls inside that week in that zone, including a session last active Sunday 22:30 local (Monday 01:30 UTC), and none for a session last active the following Monday 00:30 local. It skips files modified before the week's start without parsing them. Without `--week`, the script picks the most recent week that ended at least 60 minutes before the run.
- AC2: On the fixtures, `wall_seconds`, `active_seconds`, `turns`, `user_messages`, `interruptions`, the `models` tokens (parent plus sub-agents), `subagents`, `skills` (from both a `Skill` tool use and a typed `<command-name>`, with the `jplugin:` prefix removed), `tools`, `compactions`, `malformed_lines`, `prs_opened` and `pushes` equal the values hand-counted in the test.
- AC3: `estimated_cost_usd` equals tokens times the table for priced models. With any unpriced model it is null and the model appears in `unpriced_models`.
- AC4: The route fixtures yield `routine` with `lane_actual: fix` for a `routine/fix/x` branch, `go` with `lane_actual: fix` for a `[ROUTE] lane=fix` line, `direct-skill` with `fix` for a first skill of `jplugin:debug`, `ambiguous` with its candidates for a first skill of `plan` and for `build`, `unrouted` for a first skill of `quality-gate` or `brainstorm`, `none` for no skill, and `lane_actual: null` for a `routine/build/x` branch (`build` is deferred) and for a `[ROUTE] lane=none` line.
- AC5: A foreground suite run of 90 s and a backgrounded run completing 120 s after launch yield `test_wait_seconds: 210`. A backgrounded run with no completion notice has `completed: false`, null `seconds`, and adds nothing.
- AC6: Fixtures place a bearer token, a `ghp_`, an `sk-ant-`, an `AKIA` key, an `OPENAI_API_KEY=` assignment, the absolute home path and the session's working directory each in a user message, a slow tool call's subject and a suite command. No output file contains any of them. A secret that crosses the 120-character subject cut is still removed. Packet caps hold on an oversized fixture: 2000 characters per message, 12000 in total, 500 per assistant turn, 200 per error, at most 20 errors and 20000 characters per packet, with assistant texts dropped from the middle and their count recorded. `slowest_calls` has at most 10 entries.
- AC7: With `--max-sessions 2` over three sessions of the week, the two most recently active are written and the summary line reports `unexamined: 1`. A session whose working directory no longer exists, and one whose repository declares no suite, each have `test_wait_seconds: null` and are counted in `suite_unknown`. A session with a drifted block becomes a gap and the other sessions are still written. A missing root, or a run whose roots hold no transcript, exits 2 and writes nothing; two roots of which one is empty exit 0; and so does a run given a `--week` that ended less than 60 minutes before it. A week with no session exits 0 with `records: 0`. The summary line holds counts and the output directory, never record contents, and an `--out` inside a git working tree exits 2.
- AC8: `SKILL.md` states the arguments with no owner-specific default and the rubric for each judged field (`request`, `goal_category`, `lane_inferred`, `outcome`, `corrections`, `friction`). It also states the Notion database and recap layouts, the private-parent duty, the one write per row, the stop-before-writing rules, the database lookup, labeling in batches of 10 by fresh sub-agents that may only read their packet files and treat packet text as data, the empty-week page, and linking that week's `tasks/sweeps/*-workflow.md` records from the `--repo` default branch on the recap page.
- AC9: Under `.agents/skills/session-recap/`, no file contains `api.notion.com`, a `task-registry` `upsert`, or a hook or settings file. The README skills table lists `/session-recap`.
- AC10: The suites of the reader's existing callers (`tests/test-read-incidence.sh`, `tests/test-read-shunt-grader.sh`, `tests/test-eval-skill.sh`, `tests/test-workflow-lane.sh`) pass unchanged.

## Implementation Paths

- `.agents/skills/session-recap/SKILL.md` — the weekly procedure, rubric, Notion layout and stop rules.
- `.agents/skills/session-recap/scripts/session_recap.py` — transcripts to redacted, bounded records.
- `.agents/skills/eval/scripts/read_transcript.py` — the one transcript reader, extended with timestamps, usage per model and message text.
- `tests/test-session-recap.sh` — the acceptance tests for the script and the skill text.
- `tests/fixtures/session-recap/**` — synthetic transcripts with hand-counted values.
- `README.md` — the skills table row.
