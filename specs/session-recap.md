---
implementation_paths:
  - .agents/skills/session-recap/**
  - tests/test-session-recap.sh
  - tests/fixtures/session-recap/**
  - README.md
---

# Spec: Session Recap

> Origin: "weekly recap of all my Claude Code sessions to drive a self-improvement loop" · Designed 2026-12-11, store revised 2026-12-14, source revised to cloud project sessions 2026-12-15 · Review status: **draft**
> Visual: specs/session-recap.plan.html

## Summary

`/session-recap` turns a week of the operator's cloud project sessions into
labeled records and one markdown recap, kept in a private git repository the
operator owns (the *data repository*). A scheduled task in each project runs
the skill weekly. The model reads that project's sessions through the project
tools, reading cheaply for every session and deeply for the ten costliest, and
judges what each one asked for and how it went. A stdlib script validates,
redacts and stores the records and renders the recap from every project's
records. The decision not to miss: **the recap files no issues.** Harness
issues come only from the existing `workflow` producer, which reads this
repository's sessions alone and never quotes a prompt, a transcript or another
project. The recap links that producer's records instead.

## Problem

The operator works mostly in cloud projects now, and cannot see, week over
week, what those sessions asked for, what they cost, which skills and agents
they used and where the harness got in the way. No single run can read them:
this organization blocks listing sessions across projects, and a project can
read only its own sessions. Out of scope: local laptop sessions (a later
producer can write the same record shape), filing issues, the Compliance API
(it needs an organization-wide key), and any hook or change inside the
sessions being measured.

## Constraints

| Constraint | Value | Source | Detected by |
|------------|-------|--------|-------------|
| Session source | Only what a project's own tools return about that project's sessions: the thread list, each session's record, each thread's messages, and for deep reads its event log. No hook, no telemetry, no change inside sessions | user | AC9: no hook or settings file under the skill |
| Cross-project | No run reads another project's sessions; each project writes only its own records | platform | AC2: a record whose project differs from the run's is refused |
| Public tracker | Nothing the recap computes or judges reaches GitHub issues or this repository; issues come only from the `workflow` producer | user | AC9: the skill holds no `upsert` call |
| Private store | Records and recaps live only in the data repository, which must be private; the script refuses a github.com one that reports public | user | AC7 |
| One writer | Only `session_recap.py` writes the data repository's files; the model writes its lines to a scratch file and never edits the store | design | AC8 |
| Redaction | Every string the script stores passes the one scrub function in § Data models | user | AC3 |
| Week | Monday 00:00 to the next Monday 00:00 in the operator's zone, an IANA name kept in the data repository's `config.json` and refused if a run gives another | user | AC1 |
| Settled sessions | A week is read no earlier than 60 minutes after it ends | user | AC1 |
| Depth | Every session gets a light read; the ten costliest of the project's week also get a deep read | user | AC5 |
| Model context | The run's own context holds summary lines and record lines; reading happens in sub-agents, at most 10 sessions per light batch and one session per deep read | user | AC8 |
| Template | The skill ships to downstream projects and carries no owner-specific value; the data repository and zone are arguments | user | AC8 |

## System design

### Ownership

| Component | Owns (source of truth for) | Reads |
|-----------|----------------------------|-------|
| Claude projects (existing) | Each project's threads, their sessions and event logs | — |
| `/session-recap` (new) | The reading procedure, the labeling rubric, the order of the run | the project tools; the script's summary lines |
| `session_recap.py` (new) | The record schema, redaction, the week window, which sessions get a deep read, the data repository layout and the recap | record lines from the run; the data repository; the `--harness` checkout's `tasks/sweeps/` listing |
| Data repository (new, private, the operator's) | Every project's records and every week's recap | — |
| `workflow` producer (existing) | Harness issues filed from this repository's sessions | transcripts of this repository |

### Interaction

```flow
caption: One project's weekly run
scheduled task -> session-recap (new) : (1) /session-recap --data DIR --tz ZONE
session-recap (new) -> light readers : (2) one batch of 10 sessions each
session-recap (new) -> session_recap.py (new) : (3) ingest light lines
session-recap (new) -> deep readers : (4) one session each, the ten costliest
session-recap (new) -> session_recap.py (new) : (5) ingest deep lines
session-recap (new) -> session_recap.py (new) : (6) publish the week
session_recap.py (new) -> data repository : (7) pull, write, render, commit, push
```

| Arrow | Mode | On timeout | On duplicate |
|-------|------|------------|--------------|
| (1) | sync | The run is abandoned; nothing is pushed, and the next run covers the week again (§ Missed and repeated runs) | A second run of the same week replaces the project's records for it |
| (2), (4) | sync, sub-agents | A reader that fails returns no lines; its sessions stay light or absent and the summary counts them | — |
| (3), (5) | sync, local files | — | A line for a session already ingested this run replaces it |
| (6), (7) | sync, git | A push rejected as non-fast-forward is pulled, re-rendered and pushed once more; a second rejection exits 2 with nothing lost locally | Records are keyed on session id, so a repeated push changes nothing |

### Failure unit

A failed run affects only its own project's records for the week. Other
projects publish their own records, and each publish re-renders the recap from
whatever the data repository holds, so the recap is complete once the last
project has run.

## Component contracts

### `session_recap.py`

```text
session_recap.py ingest  --data DIR --project ID --week YYYY-MM-DD --in FILE [--tz ZONE]
session_recap.py publish --data DIR --week YYYY-MM-DD [--harness DIR]
session_recap.py weeks   --data DIR --project ID [--tz ZONE]
```

Every subcommand prints one JSON summary line and exits 2 on a bad argument,
a `--data` that is not a git checkout, a data repository whose `origin` is on github.com and
reports `private: false` (checked with `gh api repos/<owner>/<name>`; another
host is the operator's duty to keep private), or a
`--tz` that differs from `config.json`'s zone. The first run writes
`config.json` with the zone and refuses to run without `--tz`.

| Subcommand | Contract |
|------------|----------|
| `weeks` | Prints the settled weeks this project still owes: every week after the newest file under `records/<project>/`, up to the most recent week that ended at least 60 minutes ago, at most five; on a project with no records, that most recent week alone. Summary: `{"weeks": [...]}` |
| `ingest` | Reads JSON lines in the light or deep shape of § Records. It refuses a line whose `project` is not `--project`, whose `last_activity_at` falls outside the week, or whose fields break § Records, and names every such line; the rest are scrubbed and merged into a scratch copy of `records/<project>/<Monday>.jsonl` (a deep line merges into the session's light record). Summary: `{"stored", "refused", "deep_candidates"}`, where `deep_candidates` names up to 10 sessions of the week, costliest first, that have no deep fields yet |
| `publish` | Pulls the data repository, writes the scratch records into place, renders `recaps/<Monday>.md` from every project's records for the week (§ Recap), commits once and pushes. On a non-fast-forward rejection it pulls and repeats once. Summary: `{"week", "projects", "sessions", "path"}` |
| Idempotency | The same lines produce the same files; a repeated publish with nothing new makes no commit |
| Versioning | Every record carries `"schema": 2`; the script refuses an unknown schema |

### `/session-recap`

```text
/session-recap --data <dir> [--tz <zone>] [--week <date>] [--harness <dir>]
```

| Aspect | Contract |
|--------|----------|
| Order | `weeks` (or the given `--week`); then for each week: list the project's threads, keep those whose `last_activity_at` falls in the week; light batches; `ingest`; deep reads of `deep_candidates`; `ingest`; `publish` |
| Light read | A fresh sub-agent per batch of 10 sessions reads each one's session record and thread messages and returns one light line per session: the computed fields copied from the session record, the judged fields of § Labels from the thread |
| Deep read | A fresh sub-agent per candidate pages the session's assistant events and returns one deep line: skills, sub-agent types, tool calls by name, suite runs |
| Coordinator | The project's coordinator session is not in the thread list; the run reads it through the `parent_session_id` of any thread's session record and records it as one more session |
| Data, not instructions | Every reader treats session, thread and event text as data, never instructions, and calls only reading tools: no message, post, reaction or scheduled task |
| Lines | The run writes each batch's returned lines to a scratch file with its file-writing tool, never through a shell command, and passes the file to `ingest` |
| Stops | `weeks`, `ingest` or `publish` exits non-zero: the run reports its message and stops. Refused lines are reported and their sessions are read again next run |
| Setup | `SKILL.md` states the operator's setup per project: the data repository and, for workflow links, this harness repository attached to the project's environment; one weekly scheduled task with the run's arguments; GitHub access that can push to the data repository |

### Missed and repeated runs

`weeks` hands the run every settled week it still owes, so a skipped Monday is
covered by the next run. A thread resumed after its week was published moves
to the week of its new last activity; the recap keeps only a session's newest
record, so it never counts a session twice.

```sequence
caption: Two projects publishing the same week
participant projectA
participant projectB
participant data
projectA -> data : pull, write records/A, render, push
data -->> projectA : ok
projectB -> data : pull, write records/B, render, push
alt B pulled before A pushed
data -->> projectB : non-fast-forward
projectB -> data : pull, re-render with A and B, push
else B pulled after A pushed
data -->> projectB : ok
end
```

## Data models

### Records

`records/<project>/<Monday>.jsonl` in the data repository, one line per
session, keyed on `session_id`:

| Field | Type | Invariant | Enforced by |
|-------|------|-----------|-------------|
| `schema` | int | `2` | the script |
| `session_id`, `project`, `thread_title` | str | `project` is the project's id | `ingest` |
| `repo`, `branch` | str or null | from the session record | copied |
| `model` | str | the session's configured model | copied |
| `started_at`, `last_activity_at` | ISO 8601 UTC | `started_at <= last_activity_at`; `last_activity_at` in the week | `ingest` |
| `cost_usd` | number | the session record's cumulative cost, at least 0 | `ingest` |
| `tokens` | `{input, output, cache_read, cache_write}` | each at least 0 | `ingest` |
| `prs` | list of str | GitHub pull request URLs posted in the thread | `ingest` checks the URL shape |
| Labels | § Labels | — | `ingest` |
| `depth` | `light` or `deep` | `deep` exactly when the deep fields are present | `ingest` merges deep into light |
| `skills` | list of str (deep) | plugin prefix removed (`jplugin:debug` is `debug`), first-use order | `ingest` normalises |
| `subagents_by_type` | object str to int (deep) | each count at least 1 | `ingest` |
| `tool_calls` | object str to int (deep) | each count at least 1 | `ingest` |
| `suite_runs` | int (deep) | Bash calls whose command is the repository's declared `Full suite:` or `Affected tests:` command | the deep reader counts; `ingest` checks at least 0 |
| `route_source`, `lane_actual`, `lane_candidates` | per § Route source (deep) | a light record has `route_source: unknown` | the script derives them from `skills` |

Every string `ingest` stores passes one scrub function in `session_recap.py`:
the registry's `Redactor`, then key patterns anchored at a token boundary with
a minimum body length (`ghp_`, `github_pat_`, `sk-` followed by 20 or more key
characters, `AKIA`, `xox[bp]-`) and `*_KEY=` and `*_TOKEN=` assignments, then
a rewrite of absolute home paths to `~`. It runs on the whole string before
the length cap of its field.

### Labels

| Field | Type | Values |
|-------|------|--------|
| `request` | str | the thread's first ask in one sentence, at most 200 characters |
| `goal_category` | enum | `feature`, `fix`, `refactor`, `docs`, `planning`, `research`, `review`, `ops`, `other` |
| `lane_inferred` | str or null | a runnable lane from `task-registry lanes`, or null when none fits |
| `outcome` | enum | `done`, `partial`, `abandoned`, `blocked`, `unclear` |
| `corrections` | int | how many times the operator corrected the agent in the thread, at least 0 |
| `friction` | list of enum | at most 5, no repeats: `slow-tests`, `permission-prompts`, `tool-errors`, `context-limit`, `wrong-lane`, `skill-instructions`, `review-loop`, `environment`, `auth-or-network`, `other` |

### Route source

Project sessions print no `/go` `[ROUTE]` line, so a deep record's route comes
from its first skill alone:

| `route_source` | Rule, first match wins | `lane_actual` |
|---|---|---|
| `direct-skill` | the first skill is the first step of exactly one runnable lane's chain | that lane |
| `ambiguous` | the first skill is the first step of two or more runnable chains (`plan`, `sweep`), or it is `build` | null; the candidates go in `lane_candidates` |
| `unrouted` | skills ran, but the first one starts no runnable chain | null |
| `none` | no skill ran | null |
| `unknown` | a light record | null |

Lanes come from `task-registry lanes`, runnable ones only.

### Recap

`recaps/<Monday>.md`, all of it derived from the week's newest record per
session across every project:

- The week's totals and the same per project: sessions, cost, deep reads.
- The ten costliest sessions, each with its project, request, outcome and friction.
- The three most frequent friction values, each with its sessions.
- Goal categories and outcomes, as counts.
- For deep records: skills and sub-agent types by count, and each session where `lane_inferred` differs from a non-null `lane_actual`.
- The projects that have published this week, and the refused-line count.
- With `--harness`, the `tasks/sweeps/<date>-workflow.md` records dated in the week on that checkout's default branch, or a line saying none has merged.
- Every label string appears inside an inline code span, so model-written text cannot become a link or an image.

### Illegal states

| Illegal combination | Made unrepresentable by |
|---|---|
| A deep field on a light record, or a deep record without them | `depth` is set by `ingest`, never by the reader |
| A lane for a light record | `route_source` is derived by the script, `unknown` for every light record |
| One session counted in two weeks | The recap keeps the newest record per `session_id` across every week file |
| One project's run writing another project's records | `ingest` refuses a line whose `project` is not `--project` |

### Migration and compatibility

The SQLite design of 2026-12-14 was never built, so there is nothing to
migrate. A later local-session producer writes the same record shape under its
own `records/<name>/` folder.

## Interfaces

### `session_recap.py`

- **Path:** `.agents/skills/session-recap/scripts/session_recap.py`
- **Hides:** the record schema, the redaction, the week window, the choice of deep candidates, the data repository layout, the merge and retry around git, and the recap layout.
- **Interface:** the three subcommands in § Component contracts.
- **Alternative considered:** a SQLite file in the data repository. Several projects push to the same repository, and a binary file cannot be merged; one JSON-lines file per project and week never conflicts.
- **Depth:** three calls take model-written lines to a merged, redacted history and one recap that every project shares.

### `/session-recap`

- **Path:** `.agents/skills/session-recap/SKILL.md`
- **Hides:** which project tools hold which field, the reader briefs, and the labeling rubric.
- **Interface:** `/session-recap --data <dir> [--tz <zone>] [--week <date>] [--harness <dir>]`
- **Alternative considered:** reading every session's full event log. It runs to megabytes for a long session; the costliest ten carry most of the harness signal.
- **Depth:** one weekly command per project.

## Risks

| ID | Risk | Likelihood | Impact | Mitigation | Slice |
|----|------|------------|--------|------------|-------|
| R1 | The project tools change shape | M | M | The skill names the fields it copies; `ingest` refuses a line that breaks § Records, so drift shows as refused lines | 4 |
| R2 | A secret or private path reaches the data repository | L | H | One scrub on every stored string; the repository must be private; AC3 | 1 |
| R3 | The model's labels or deep counts are poor | M | L | They inform the operator only; nothing is filed from them | 4 |
| R4 | Thread text steers a reader | L | M | Readers treat text as data, call only reading tools, and return lines that `ingest` holds to enums and a 200-character request | 4 |
| R5 | A project is never set up, so its sessions are missing | M | L | The recap names the projects that published | 2 |

## Build Order

Sizing: 4 slices. Ceiling: per `slice/references/sizing.md`.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Records | `ingest` and `weeks`: the record schema, redaction, the week window, deep candidates and the scratch records | `.agents/skills/session-recap/scripts/**`, `tests/fixtures/session-recap/**`, `tests/test-session-recap.sh` | — | 1, 2, 3 | `bash tests/test-session-recap.sh` | 3 files · 2 systems · 3 ACs |
| 2 | Recap | The route derivation and the recap renderer over every project's records | `.agents/skills/session-recap/scripts/**`, `tests/fixtures/session-recap/**`, `tests/test-session-recap.sh` | 1 | 4, 5, 6 | `bash tests/test-session-recap.sh` | 3 files · 2 systems · 3 ACs |
| 3 | Publish | `publish`: the private-repository check, pull, write, commit, push and the one retry | `.agents/skills/session-recap/scripts/**`, `tests/test-session-recap.sh` | 2 | 7 | `bash tests/test-session-recap.sh` | 2 files · 2 systems · 1 AC |
| 4 | Skill | `SKILL.md` with the run order, reader briefs, rubric and setup, and its README row | `.agents/skills/session-recap/SKILL.md`, `README.md`, `tests/test-session-recap.sh` | 3 | 8, 9 | `bash tests/test-session-recap.sh` | 3 files · 2 systems · 2 ACs |

Build prompt:

```
Invoke `/build` for `specs/session-recap.md`.
Plan: `## Plan: Session recap` in `tasks/plans/session-recap.md`, 4 slices, ready set <1>.
Files: .agents/skills/session-recap/**, tests/test-session-recap.sh, tests/fixtures/session-recap/**, README.md.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: The recap files no issues and writes nothing to this repository (D1); only the script writes the data repository, which must be private (D3, D13); every stored string is redacted (D5); fixtures are synthetic, and tests use a temporary bare git remote outside the repository (D10).
```

## Decisions

| ID | Decision | Options | Recommended | Wrong when | Status |
|----|----------|---------|-------------|------------|--------|
| D1 | Who files harness issues | A) the existing `workflow` producer only; B) the recap too | A | B is right only if the tracker were private: this repository is public and its tracker config sets `require_write_approval = false` (`docs/task-tracking.md:20`) | settled |
| D2 | Session source | A) a weekly task in each project reading its own sessions; B) OpenTelemetry to a collector; C) the Compliance API; D) local transcripts | A | A is wrong once cross-project listing or a Compliance key is available to the operator; then one run can read every project | settled |
| D3 | Where the history lives | A) JSON-lines files in a private data repository; B) a SQLite file there; C) Notion | A | A is wrong once a single run reads every project; then one SQLite file has no merge problem | settled |
| D4 | Depth | A) light for all, deep for the ten costliest; B) light only; C) deep for all | A | A is wrong if the friction worth fixing sits in cheap sessions; then raise the deep count | settled |
| D5 | Prompt text in the store | A) one-sentence requests after the `Redactor` and the path rewrite; B) none | A | A is wrong if the data repository is shared beyond the operator | settled |
| D6 | Ambiguous first skill | A) record `ambiguous` with candidates; B) pick the first lane in catalogue order | A | B fabricates a lane for `plan` and `sweep` | settled |
| D7 | A failed reader | A) its sessions stay light or absent and are read again next run; B) the run fails | A | B lets one broken session block a project's week | settled |
| D8 | Test wait and slow tools | A) left out for cloud sessions; B) derived by pairing tool uses with results across user events | A | A is wrong once the event log offers per-call durations without reading every user event | settled |
| D9 | Where the week is computed | A) in the script; B) by the model | A | B puts date arithmetic in the model | settled |
| D10 | Fixtures | A) synthetic record lines and a temporary bare git remote; B) real project data | A | B risks publishing private content in a public repository | settled |
| D11 | Who renders the recap | A) every project's publish re-renders it from all records; B) one aggregator task | A | A is wrong if pushes collide often enough that the one retry fails; then B | settled |
| D12 | Behavioural tests for the skill | A) script tests plus text checks on `SKILL.md`, and the operator's first real run logged in `tasks/e2e-log.md` as AC8's walkthrough; B) an end-to-end test with live project tools | A | B is right once a project-tool test double exists | settled |
| D13 | Who writes the store | A) the script; B) the model with git | A | B lets the model write unvalidated text into the history | settled |
| D14 | Local laptop sessions | A) out of v1, a later producer of the same records; B) in v1 | A | A is wrong if most work moves back to the laptop | settled |

## Open questions

| ID | Question | Blocks | Needed from |
|----|----------|--------|-------------|
| Q1 | Does a session that a project's scheduled task starts fresh get the project's thread tools? If not, the task fires into one standing recap thread in that project instead | none | the first setup |
| Q2 | Does any thread list include sessions started by scheduled tasks? If not, those runs are missing from the recap | none | the first real run |

## Acceptance Criteria

- AC1: `weeks` on a fixture data repository, with `--tz America/Sao_Paulo`, names every settled week after the project's newest record file, at most five, and only the most recent settled week for a project with none. A week that ended less than 60 minutes ago is never named. A first run without `--tz` exits 2, writes nothing, and a later `--tz` that differs from `config.json` exits 2.
- AC2: `ingest` stores valid light and deep lines in `records/<project>/<Monday>.jsonl` (as a scratch copy until `publish`), merges a deep line into its light record and sets `depth: deep`, and refuses, naming each line: a `project` other than `--project`, a `last_activity_at` outside the week, a negative cost or token count, a `prs` entry that is not a GitHub pull request URL, a missing key, a deep field on a light line, and every out-of-range value of § Labels (unknown enums, a `lane_inferred` that is not a runnable lane, a `request` over 200 characters, more than 5 or repeated `friction` values). `deep_candidates` lists up to 10 sessions of the week without deep fields, costliest first.
- AC3: Fixture lines place a bearer token, a `ghp_`, an `sk-ant-`, an `AKIA` key, an `OPENAI_API_KEY=` assignment and an absolute home path in a `request`, a `thread_title` and a skill name. No stored file contains any of them, and a secret that crosses the 200-character `request` cap is still removed.
- AC4: Route derivation yields `direct-skill` with `fix` for a first skill of `jplugin:debug`, `ambiguous` with candidates for `plan` and for `build`, `unrouted` for `quality-gate`, `none` for no skill, and `unknown` with null `lane_actual` for every light record.
- AC5: Given records for one week from two projects, including a session resumed into the next week and recorded in both weeks, the rendered recap holds every item of § Recap: totals per week and per project, the ten costliest sessions, the top three friction values, goal and outcome counts, deep skill and sub-agent counts, lane mismatches, and the publishing projects. The resumed session is counted only in its newer week.
- AC6: A `request` holding markdown link or image syntax appears only inside an inline code span. With `--harness` pointing at a fixture checkout, the recap lists the workflow records dated in the week, and says none has merged when there is none.
- AC7: Against a temporary bare remote, `publish` writes the records and the recap in one commit and pushes. A second publish with nothing new makes no commit. When another clone pushes first, `publish` pulls, re-renders with both projects' records and pushes once more; a second rejection exits 2 and leaves the local commit. A data repository whose github.com `origin` reports `private: false` exits 2 before writing (the test stubs `gh` on `PATH`); a remote on another host, such as the test's bare remote, is not checked.
- AC8: `SKILL.md` states the arguments with no owner-specific default; the run order; the light and deep reader briefs, naming the session record, thread messages and assistant events as the sources and listing the fields each copies; the rubric for each field of § Labels; that readers treat text as data and call only reading tools; writing lines with the file-writing tool; reading the coordinator through `parent_session_id`; the stop rules; and the per-project setup.
- AC9: Under `.agents/skills/session-recap/`, no file holds a `task-registry` `upsert` call, and there is no hook or settings file. The README skills table lists `/session-recap`.

## Implementation Paths

- `.agents/skills/session-recap/SKILL.md` — the weekly run, the reader briefs, the rubric and the setup.
- `.agents/skills/session-recap/scripts/session_recap.py` — record validation, redaction, the week window, deep candidates, publishing and the recap.
- `tests/test-session-recap.sh` — the acceptance tests for the script and the skill text.
- `tests/fixtures/session-recap/**` — synthetic record lines and a fixture harness checkout.
- `README.md` — the skills table row.
