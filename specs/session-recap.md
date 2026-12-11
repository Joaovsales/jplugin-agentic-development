---
implementation_paths:
  - .agents/skills/session-recap/**
  - .agents/skills/eval/scripts/read_transcript.py
  - tests/test-session-recap.sh
  - tests/fixtures/session-recap/**
  - README.md
---

# Spec: Session Recap

## Summary

`/session-recap` turns a week of Claude Code sessions into labeled records, a
recap and at most three harness issues, so the harness can improve from how it
was actually used. A stdlib script reads the transcripts Claude Code already
writes to disk and computes every field code can compute; the model running the
skill judges the rest and writes to Notion through the session's Notion
connector. The repository holds no Notion code and no hook: nothing changes
inside the sessions being measured.

## Behavior

1. The operator, or a scheduled task on their machine, runs
   `/session-recap --notion-parent <page url>` from a checkout of this
   repository. With no `--week`, the week is the previous Monday 00:00 to
   Sunday 24:00 in the machine's local time zone.
2. The skill runs `session_recap.py` over the transcript roots. The script
   prints one JSON record per session whose last activity falls in the week.
3. For each record the model reads the judge packet and fills the judged fields
   against the rubric in the skill.
4. Through the Notion connector, the skill finds or creates a `Sessions`
   database under the parent page and upserts one row per session, keyed on
   session id. Computed and judged fields are row properties; the condensed
   trace and the judge packet are the page body.
5. It writes one recap page under the parent page, titled
   `Week of <Monday YYYY-MM-DD>`: totals, the five costliest and five longest
   sessions, lane mismatches, and recurring friction with the sessions that
   show it.
6. It files at most three harness issues through `/task-registry upsert`. Each
   names one change, cites at least one session id, and prefers removing a
   constraint, step or piece of scaffolding over adding one.
7. It prints the recap page link and one line per issue filed.

## Inputs

- `--notion-parent <url>` (required): the Notion page that holds the database
  and the recaps. A template repository cannot know it, so it is never a
  default.
- `--week <YYYY-MM-DD>` (optional): any date inside the week to recap.
- `--root <dir>` (repeatable): transcript roots. Default `~/.claude/projects`.
  A WSL install has its own root and is passed as a second `--root`.
- The transcripts: `<root>/<project>/<session>.jsonl` and
  `<root>/<project>/<session>/subagents/agent-<id>.jsonl`.

## Outputs

### `session_recap.py` record (one JSON object per line on stdout)

| Field | Meaning |
|---|---|
| `session_id`, `project`, `cwd`, `branch` | identity, from the file path and transcript metadata |
| `started_at`, `last_activity_at` | first and last record timestamps, ISO 8601 UTC |
| `wall_seconds` | `last_activity_at - started_at` |
| `active_seconds` | sum of gaps between consecutive records that are at most 600 s |
| `turns`, `user_messages`, `interruptions` | counted from user records and interrupt markers |
| `models` | each model with its input, output, cache-read and cache-write tokens |
| `estimated_cost_usd` | tokens times the script's price table; `null` when any model is unpriced |
| `unpriced_models` | models the table does not know |
| `subagents` | count, `subagent_type` counts, total tokens, maximum nesting depth |
| `skills` | skill names from `Skill` tool uses, in first-use order |
| `tools` | calls and errors per tool name; permission denials |
| `suite_runs` | each run of the declared suite commands or `cached-suite.sh`: command, seconds, backgrounded |
| `test_wait_seconds` | sum of `suite_runs` seconds over foreground runs |
| `compactions` | count of `compact_boundary` records |
| `prs_opened`, `pushes` | pull-request creations and `git push` commands |
| `route_source`, `lane_actual` | see § Decisions row 6 |
| `trace` | one line per tool call: offset, tool, seconds, ok or error, a 120-character subject; at most 300 lines, the middle elided with a count |
| `judge_packet` | user messages (each at most 2000 characters, 12000 in total), the last assistant text of each turn (at most 500 characters), and tool errors (tool name and the first 200 characters) |

### Judged fields (written by the skill)

`request` (one line), `goal_category`, `lane_inferred`, `outcome` (`done`,
`partial`, `abandoned`, `blocked`), `corrections` (what the user had to correct
and why), `friction` (where the harness slowed, misled or over-constrained the
agent), `labeled_at`.

### Notion and the tracker

The `Sessions` database, one recap page per week, and up to three tasks through
`/task-registry`.

## Edge Cases

- **A session spans two weeks.** It belongs to the week of its last activity.
  Resumed later, its row is updated in place by the same session-id key.
- **A re-run of the same week** updates the same rows, replaces the same recap
  page and re-upserts the same task ids; nothing is duplicated.
- **No session in the week.** The script prints nothing and exits 0; the skill
  writes a recap page that says so and files no issues.
- **A model missing from the price table.** `estimated_cost_usd` is `null` and
  the model is listed in `unpriced_models`; a partial cost is never reported as
  the total.
- **A transcript line the reader cannot parse.** Exit 2 naming
  `<file>:<line>`, as every caller of `read_transcript.py` does; the skill
  stops before writing anything.
- **A backgrounded suite run** is listed in `suite_runs` with
  `backgrounded: true` and left out of `test_wait_seconds`, because its result
  does not mark the end of a wait.
- **The Notion connector is unavailable.** The skill stops with that error
  before labeling, and files no issues.
- **The tracker refuses unattended external writes.** `upsert --apply` follows
  the project's write policy: the task lands in the local record, and the recap
  says where each one went.

## Interfaces

### `session_recap.py`

- **Path:** `.agents/skills/session-recap/scripts/session_recap.py`
- **Hides:** the transcript format, the week boundaries, the price table, and the
  caps on the trace and the judge packet.
- **Interface:** `session_recap.py [--root DIR]... --since ISO --until ISO` prints JSON Lines.
- **Alternative considered:** the skill reading transcripts with the model.
  That spends tokens on what code computes exactly, and the numbers drift
  between runs.
- **Depth:** one call turns a directory of raw transcripts into finished records.

### `/session-recap`

- **Path:** `.agents/skills/session-recap/SKILL.md`
- **Hides:** the labeling rubric, the Notion layout and the issue rules.
- **Interface:** `/session-recap --notion-parent <url> [--week <date>] [--root <dir>]...`
- **Alternative considered:** a Notion API client in the repository. It would
  need its own token handling, and the connector already holds the credential.
- **Depth:** one command goes from transcripts to a published recap and filed issues.

## Risks

| ID | Risk | Likelihood | Impact | Mitigation | Slice |
|---|---|---|---|---|---|
| R1 | The transcript format changes between Claude Code versions | M | M | One reader, fixture tests, and exit 2 with `<file>:<line>` on drift | 1 |
| R2 | The price table goes stale | H | L | Cost is labeled as an estimate, and an unknown model yields `null`, not zero | 1 |
| R3 | Labels are unreliable and issues become noise | M | M | At most 3 issues a run, each citing sessions; draft PRs wait until labels are trusted | 2 |

## Decisions

| # | Question | Decision | Source | Why |
|---|---|---|---|---|
| 1 | Which sessions? | Every local session under the given transcript roots, any repository, with or without this plugin | user | The recap is about all of the operator's Claude Code use |
| 2 | Where does session data come from? | The transcripts Claude Code already writes to disk, read weekly; OpenTelemetry is a later addition for cloud sessions and real cost | user | No hook and no change inside sessions; the files keep 30 days by default, so a weekly read backfills |
| 3 | What does the repository hold? | The stdlib script, the skill and this spec. Notion is reached only through the connector at run time | user | Keep the committed surface light |
| 4 | Cost | Estimated from tokens and a price table in the script, labeled as estimated | user | Transcripts carry tokens, not dollars |
| 5 | Which fields are judged? | Request, goal category, inferred lane, outcome, corrections, friction | user | Code computes the rest exactly |
| 6 | How is the lane recorded? | `route_source` is `go` when a `[ROUTE] lane=` line appears (its lane is `lane_actual`), `routine` for a scheduled lane run, `direct-skill` when the first skill is a lane chain's first skill (that lane), else `none`. The model also infers a lane for every session | user | A mismatch, or a `none` session doing a lane's work, is a routing signal |
| 7 | How far does the loop go? | A recap plus at most three filed issues per run; draft PRs come later | user | Earn trust in the labels first |
| 8 | Where does the transcript reader change? | `read_transcript.py` gains what the recap needs (timestamps, usage per model, user and assistant text) | assumed | Its docstring makes it the one reader of the format, so a second parser would split that knowledge |
| 9 | Is this `/system-design-planning`? | No. The repository gains no persisted model or external contract; the Notion layout lives in the skill's instructions | assumed | The design bar is crossing a component boundary or a contract, and neither is committed here |
| 10 | Where is the issue id derived from? | `recap.<slug of the change>`, so the same finding in a later week updates one task | assumed | `upsert` is idempotent by id |

## Open questions

| ID | Question | Blocks | Needed from |
|---|---|---|---|
| Q1 | Which time zone does the operator's Monday 9 AM schedule use? | none | the operator |

## Build Order

Sizing: 4 slices. Ceiling: per `slice/references/sizing.md`. Over: none.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Session records | The reader extension and `session_recap.py` printing the week's records with their counted fields | `.agents/skills/eval/scripts/read_transcript.py`, `.agents/skills/session-recap/scripts/**`, `tests/fixtures/session-recap/**`, `tests/test-session-recap.sh` | — | 1, 2, 10 | `bash tests/test-session-recap.sh` | 4 files · 3 systems (eval reader, session-recap, tests) · 3 ACs |
| 2 | Cost, lanes and test wait | Estimated cost, route source and lane, suite runs and test wait time on each record | `.agents/skills/session-recap/scripts/**`, `tests/fixtures/session-recap/**`, `tests/test-session-recap.sh` | 1 | 3, 4, 5 | `bash tests/test-session-recap.sh` | 3 files · 2 systems · 3 ACs |
| 3 | Trace and judge packet | The capped trace and judge packet, and exit 2 on drift or an empty root | `.agents/skills/session-recap/scripts/**`, `tests/fixtures/session-recap/**`, `tests/test-session-recap.sh` | 2 | 6, 7 | `bash tests/test-session-recap.sh` | 3 files · 2 systems · 2 ACs |
| 4 | Recap skill | `SKILL.md` with the week rule, rubric, Notion layout and issue rules, plus its README row | `.agents/skills/session-recap/SKILL.md`, `README.md`, `tests/test-session-recap.sh` | 3 | 8, 9 | `bash tests/test-session-recap.sh` | 3 files · 2 systems · 2 ACs |

Slice 1 counts three systems because the reader lives in the eval skill; it is one interface and its only new consumer, so splitting it would leave a reader change no test exercises.

Build prompt:

```
Invoke `/build` for `specs/session-recap.md`.
Plan: `## Plan: Session recap` in `tasks/todo.md`, 4 slices, ready set <1>.
Files: .agents/skills/session-recap/**, .agents/skills/eval/scripts/read_transcript.py, tests/test-session-recap.sh, tests/fixtures/session-recap/**, README.md.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: No Notion API code and no hook in the repository (D3); `read_transcript.py` stays the one transcript reader (D8); an unpriced model yields `null` cost, never zero (D4).
```

## Acceptance Criteria

- AC1: Given the fixture roots and a week, `session_recap.py` prints exactly one record for each session whose last activity is inside the week and none for the others.
- AC2: On the fixtures, the computed fields (`wall_seconds`, `active_seconds`, `turns`, `user_messages`, `interruptions`, `models` tokens, `subagents`, `skills`, `tools`, `compactions`, `prs_opened`, `pushes`) equal the values hand-counted in the test.
- AC3: `estimated_cost_usd` equals tokens times the table for priced models; with an unpriced model it is `null` and the model appears in `unpriced_models`.
- AC4: A fixture with a `[ROUTE] lane=fix` line yields `route_source: go` and `lane_actual: fix`; one that first loads `debug` yields `direct-skill` and `fix`; one with neither yields `none`.
- AC5: A foreground suite run of 90 s yields `test_wait_seconds: 90`; a backgrounded one is listed with `backgrounded: true` and adds nothing.
- AC6: The judge packet holds no tool output, and its caps (2000 per message, 12000 total, 500 per assistant turn, 200 per error) hold on an oversized fixture; the trace is at most 300 lines.
- AC7: An unparsable line exits 2 naming `<file>:<line>`; an empty root exits 2; neither prints a record.
- AC8: `SKILL.md` states the week rule, the rubric for every judged field, the Notion layout, the at-most-three issue rule with session citations and `recap.<slug>` ids, and the stop-before-writing rules for a missing connector and transcript drift.
- AC9: No file under `.agents/skills/session-recap/` calls the Notion API directly (`api.notion.com` appears nowhere), and the README skills table lists `/session-recap`.
- AC10: Existing callers of `read_transcript.py` pass their suites unchanged.

## Implementation Paths

- `.agents/skills/session-recap/SKILL.md` — the weekly procedure, rubric, Notion layout and issue rules.
- `.agents/skills/session-recap/scripts/session_recap.py` — transcripts to records.
- `.agents/skills/eval/scripts/read_transcript.py` — the one transcript reader, extended with what the records need.
- `tests/test-session-recap.sh` — the acceptance tests for the script and the skill text.
- `tests/fixtures/session-recap/**` — transcripts with hand-counted values.
- `README.md` — the skills table row.
