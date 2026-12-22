---
implementation_paths:
  - .agents/skills/build/scripts/run_ledger.py
  - tests/test-doc-conventions.sh
  - .agents/skills/build/references/run-ledger.md
  - .agents/skills/wrap-up-session/SKILL.md
  - specs/run-ledger.md
  - tasks/runs/**
  - evals/core/README.md
  - tests/test-run-ledger.sh
  - tests/run-ledger-regressions.py
  - tests/test-wrap-up-pr-check.sh
---

# Spec — keep run usage out of the repository

> Origin: #594 · Amends `specs/run-ledger.md` · Designed 2026-12-21 · D1 settled by the owner 2026-12-21 ("Join with the recap's private store")
> Review: run 1 · 7 findings — 6 applied, 0 declined, 1 open · spec 356de188441a · run-ledger-private-usage.review.md

## Behavior

A run record names the sessions that recorded it and nothing they cost.
`run_ledger.py record --session ID` stores `{"id": ID}` and reads no
transcript, so no file committed to the repository carries a token count or a
dollar figure. `load_record` refuses a record that does: a `tokens` or
`cost_usd` field, at the top or on a session entry.

The usage lives where the weekly session recap already keeps it, in the
operator's private data repository (`specs/session-recap.md`): one snapshot
line per session with its cumulative `cost_usd`, `cost_basis` and `tokens`.
`run_ledger.py stats --usage PATH` joins the two, reading only those four
fields of a line (`session_id`, `cost_usd`, `cost_basis`, `tokens`, as
`specs/session-recap.md` § Snapshots defines them), so a recap field added
later changes nothing here. The recap's script is being built on its own
branch; this change ships after it merges (§ Build Order), and its tests use
synthetic lines in that shape. Without `--usage`, `stats` still prints
every count and rate, and the two usage lines say why they are unknown.

The callers pass the session id the recap keys on:
`$CLAUDE_CODE_REMOTE_SESSION_ID` when it is set (a cloud or project session,
the `cse_…` id the project reader stores), else `$CLAUDE_CODE_SESSION_ID`
(a local session, the transcript id the local reader stores).

CI's wrap-up check is unchanged: it reads only a record's `branch`, which the
record keeps.

The 25 records in `tasks/runs/` lose their usage fields in the same PR. Their
known token counts are exported once, as session lines, to a file outside
this repository (§ Decisions D4). Each line is `{"session_id": <id>,
"cost_usd": <usd>, "cost_basis": "estimate", "tokens": {input, output,
cache_read, cache_write}}`: the session's five billing classes summed over its
models, `cache_write` being `cache_write_5m` plus `cache_write_1h`, and
`cost_usd` priced by `token_cost.estimate` over the per-model counts, or null
with `cost_basis: unpriced` when a model has no price. The export is a one-off
command run in the build session, written into the PR body, not a shipped
script.

## Inputs

- `record --session ID`: as today; `ID` matches `read_transcript.SESSION_ID_RE`.
- `stats --usage PATH`, repeatable: a directory, read as every `*.jsonl` file
  below it, or one `.jsonl` file. A line holding `session_id` is a session
  line; any other line (the recap's run line) is not one and is passed over.

## Outputs

`stats` keeps its five lines. The usage lines become:

```text
run-ledger: cost_per_merged_pr=<usd> (usage store, <e> of <s> sessions estimated) | unknown — <reason>
run-ledger: tokens_per_merged_pr=input:<n> output:<n> cache_read:<n> cache_write:<n> | unknown — <reason>
```

`<reason>` is one of `no usage store (pass --usage)`, `no merged PRs`,
`usage missing on <k> of <n> merged PRs`, or, for the cost when every PR that
has usage has an unpriced line, `unpriced on <k> of <n> merged PRs`. The token classes are the recap's
four, not the ledger's former five.

## The join

- A session id is normalized by dropping one leading `cse_` or `session_`, so
  the project reader's `cse_X` and a cloud reader's `session_X` are one
  session.
- A session's usage is its line with the greatest `cost_usd` across every
  file and every `--usage` path read: the recap's values are cumulative over
  the session's life. Its `cost_basis` (`list` or `estimate`) comes with it,
  and the cost line counts the sessions whose basis is `estimate`, so
  estimated spend is never shown as billed spend.
- A merged PR's usage is the sum over the distinct sessions of its chain's
  runs. It is missing when a run has no session or a session has no line. Its
  cost is missing too when a line's `cost_usd` is null (`cost_basis:
  unpriced`), while its tokens still count (#574: Codex models have no price).

## Edge Cases

- A line that is not JSON, or a session line whose `cost_usd` is neither null
  nor a finite number at least 0, or whose `tokens` lacks one of the four
  classes or holds a negative or non-integer count: exit 1 naming
  `<file>:<line>`. Nothing is skipped silently.
- A `--usage` path that does not exist: exit 1 naming it.
- A record with a `tokens` or `cost_usd` field anywhere: exit 1 naming the
  file, as for any malformed record.
- The same session in several runs of one PR counts once; in two PRs it
  counts in both, as today.
- Averaging rule: today one merged PR with missing usage makes both usage
  lines `unknown — usage missing on <k> of <n> merged PRs`, and AC2 pins
  that. The open PR for issue #457 (in another branch) averages over the
  merged PRs whose usage is known instead. If it reaches master before this
  builds, this change keeps master's averaging rule and wording for the
  partial case, swaps only the usage source, and AC2's partial-case
  expectation follows master's test; the `no usage store` and `no merged PRs`
  reasons stay as written.


Build prompt:

```
Invoke `/build` for `specs/run-ledger-private-usage.md`.
Plan: `## Plan: run-ledger-private-usage` in `tasks/plans/run-ledger-private-usage.md`, 2 slices, ready set <1>.
Files: .agents/skills/build/scripts/run_ledger.py, tests/test-doc-conventions.sh, .agents/skills/build/references/run-ledger.md, .agents/skills/wrap-up-session/SKILL.md, specs/run-ledger.md, tasks/runs/**, evals/core/README.md, tests/test-run-ledger.sh, tests/run-ledger-regressions.py, tests/test-wrap-up-pr-check.sh.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: usage lives only in the recap's data repository, joined by session id (D1); callers pass the remote session id first (D2); a record carrying usage is refused (D3); the old usage is archived outside the repository (D4); git history is untouched (D5); the eval baseline shows cost ratios, not dollars (D6).
```

## Decisions

| ID | Decision | Options | Recommended | Wrong when | Status |
|----|----------|---------|-------------|------------|--------|
| D1 | Where usage lives | A) only in the recap's private data repository, joined by session id; B) `run_ledger.py` writes its own usage file to the data repository; C) no usage at all | A | B is right if the recap did not store per-session cost; it does, and B adds a second writer to a repository whose one writer is `session_recap.py`, plus push access in every session that wraps up | settled |
| D2 | Which session id a caller passes | A) `$CLAUDE_CODE_REMOTE_SESSION_ID`, else `$CLAUDE_CODE_SESSION_ID`; B) the transcript id only | A | B is right if the recap keyed cloud sessions on transcript ids; it keys them on the `cse_` id `list_threads` and `get_session` return, which is the remote id | settled |
| D3 | A record that carries usage | A) refused on load; B) ignored | A | B is right if old records had to stay readable; the migration removes every usage field in the same PR, and a refusal is what keeps the next writer honest | settled |
| D4 | The 25 existing records' usage | A) exported once to `/mnt/project-files/run-ledger/usage-archive.jsonl` in the recap's session-line shape, for the operator to copy into the data repository's `archive/` once it exists; B) dropped | A | B is right if no one would ever compare old cost; `stats --usage` reads the archive file directly, so keeping it costs one file | settled |
| RV1-3 | D1, where usage lives, waits on the owner's answer | A) settle D1 on the owner's choice before the build, B) build with D1 as recommended | A | — | settled |
| D6 | Dollar figures in the eval baseline (`evals/core/README.md` § baseline table) | A) keep the scores and show each case's cost as the with/without ratio; B) leave the table; C) drop cost | A | B is right if eval spend revealed nothing; the owner chose A on 2026-12-21 | settled |
| D5 | Git history | A) left as it is; B) rewritten | A | B is right if the old counts must be unreadable; rewriting master's history is the owner's call and is not part of this change | settled |

## Acceptance Criteria

- AC1: `record --session S` writes `{"id": "S"}` in `sessions` and no
  `tokens` or `cost_usd` field anywhere in the record, without reading a
  transcript; `load_record` refuses a record with either field, top-level or
  on a session entry, naming the file.
- AC2: `stats --usage DIR` over synthetic snapshot lines reports
  `cost_per_merged_pr` and `tokens_per_merged_pr` from the joined sessions:
  the greatest `cost_usd` line per session wins, `cse_X` and `session_X` join
  one record session `cse_X`, a session in two runs of one PR counts once.
  A missing session, a run with no session, or a null cost prints
  `unknown — usage missing on <k> of <n> merged PRs`; no `--usage` prints
  `unknown — no usage store (pass --usage)`; no merged PR prints
  `unknown — no merged PRs`. A single `.jsonl` file works as `--usage`, and
  two `--usage` paths holding lines for one session take the greatest cost
  across both. The cost line counts the `estimate` sessions. Exit 1 naming
  `<file>:<line>` for: a line that is not JSON, a negative or non-finite
  `cost_usd`, `tokens` missing a class, and a negative or non-integer count;
  exit 1 naming the path for a `--usage` path that does not exist.
- AC3: `pr_wrapup_check.py` passes a PR whose diff adds a usage-free record
  for its branch with a `Quality receipt:` line, and reads no usage field.
- AC4: no file under `tasks/runs/` carries a `tokens` or `cost_usd` field
  and `stats` over `tasks/runs/` exits 0, pinned by a test that loads every
  committed record. The archive of D4 is checked once, by hand in the build
  session and reported in the PR body: it holds one line per session whose
  tokens a record knew, and `stats --usage <archive>` over the migrated
  `tasks/runs/` prints a cost.
- AC5: `.agents/skills/build/references/run-ledger.md` § *The session* and
  `/wrap-up-session`'s record call name
  `${CLAUDE_CODE_REMOTE_SESSION_ID:-$CLAUDE_CODE_SESSION_ID}` and say that
  usage lives in the recap's data repository, read through `stats --usage`.

- AC6: `evals/core/README.md` holds no dollar amount in its baseline: the
  table keeps both arms' scores and gives each case's cost as the `with` arm's
  cost divided by the `without` arm's (`1.48×`), and the line above it names
  no total spend. The ratios are computed from the table's current figures.

## Implementation Paths

- `.agents/skills/build/scripts/run_ledger.py` — usage-free records, the load
  refusal, `stats --usage` and the join.
- `.agents/skills/build/references/run-ledger.md` — § *The session* and the
  derived totals.
- `.agents/skills/wrap-up-session/SKILL.md` — the record call's session id.
- `specs/run-ledger.md` — the amendment note.
- `tasks/runs/**` — the migration.
- `evals/core/README.md` — the baseline as ratios (D6).
- `tests/test-run-ledger.sh`, `tests/run-ledger-regressions.py` — AC1, AC2, AC4.
- `tests/test-doc-conventions.sh` — AC5.
- `tests/test-wrap-up-pr-check.sh` — AC3.

## Build Order

Sizing: 2 slices, built after the session recap build and the PR for #457 (PR 596) merge. Ceiling: per `slice/references/sizing.md`. Over: slice 1: four systems (the script and three test files), because the three tests pin one script's record and stats contract; slice 2: 32 files and seven systems (the reference, wrap-up, the amended spec, 25 records, the eval baseline and the two tests that pin them), because the callers, their docs and the migrated records are one switch-over.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Usage-free records | `record` stores session ids only, `load_record` refuses usage, `stats --usage` joins the recap's session lines | `.agents/skills/build/scripts/run_ledger.py`, `tests/test-run-ledger.sh`, `tests/run-ledger-regressions.py`, `tests/test-wrap-up-pr-check.sh` | — | 1, 2, 3 | `bash tests/run.sh tests/test-run-ledger.sh tests/test-wrap-up-pr-check.sh` | 4 files · 4 systems · 3 ACs |
| 2 | Records migrated | the 25 records lose their usage, the archive holds it, the callers pass the recap's session id | `.agents/skills/build/references/run-ledger.md`, `.agents/skills/wrap-up-session/SKILL.md`, `specs/run-ledger.md`, `tasks/runs/**`, `evals/core/README.md`, `tests/test-run-ledger.sh`, `tests/test-doc-conventions.sh` | 1 | 4, 5, 6 | `bash tests/run.sh tests/test-run-ledger.sh tests/test-doc-conventions.sh` | 32 files · 7 systems · 3 ACs |
