# Review record: specs/run-ledger-private-usage.md
> Run: 1 · general-purpose · dispatch a9593dcb97b8da5c2 · spec 356de188441a

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | zoom-out | MUST-FIX | 75 | manual | human | applied | — |
| 2 | zoom-out | SHOULD-FIX | 50 | manual | human | applied | — |
| 3 | readiness | MUST-FIX | 100 | manual | human | open | RV1-3 |
| 4 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 5 | readiness | MUST-FIX | 75 | manual | human | applied | — |
| 6 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 7 | design | SHOULD-FIX | 75 | manual | agent | applied | — |

## Report

~~~
review-nonce: 1481f8134f16b1775140cedba1a795c5
What this proposes: Stop committing token counts and dollar figures to the repository. A run record would list only the ids of its sessions, and `load_record` would refuse any record that still has a `tokens` or `cost_usd` field. Usage would come from the weekly session recap's private data repository instead: `stats --usage PATH` joins the recap's per-session snapshot lines to the ledger's merged PRs by normalized session id. The 25 committed records get stripped, and their known token counts are exported once to a file outside the repository. Callers pass the remote session id when there is one, so ids match what the recap keys on.
How the existing system works, per this spec: Today `record --session ID` reads the session's Claude Code transcript and stores per-model, per-class token counts on the session entry, and records also carry top-level `tokens` and `cost_usd` fields. `stats` adds up those tokens over each merged PR's chain of runs, prices them to get cost per merged PR, and prints "unknown" when any merged PR lacks usage. The CI wrap-up check reads only a record's `branch`. The weekly recap is described as already keeping cumulative per-session `cost_usd` and four-class `tokens` in a private data repository.
comprehension: none
zoom-out: 2 findings
readiness: 4 findings
design: 1 finding

1. [MUST-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/run-ledger-private-usage.md:25 — The usage store the join reads does not exist yet. The session recap is a draft spec with no code, so `stats --usage` and its validation are being built against a line format that nothing produces. (lens: zoom-out)
  evidence: spec:25-27 "The usage lives where the weekly session recap already keeps it, in the operator's private data repository (`specs/session-recap.md`)". The repository has no `.agents/skills/session-recap/` directory (`ls: cannot access '.agents/skills/session-recap'`), specs/session-recap.md:13 says "Review status: **draft**", and nothing outside the specs mentions `session_recap`. The privacy fix itself only needs AC1 and AC4 (D1 option C, or defer the join).
  failure: The builder writes a parser, a validator and an id normalizer for snapshot lines that no tool writes. When `/session-recap` is built and its schema moves (its own R1 expects field drift), `run_ledger.py` breaks silently or must be edited a second time. Until then the only input `--usage` ever gets is the hand-exported archive.
2. [SHOULD-FIX | confidence: 50 | autofix_class: manual | owner: human] specs/run-ledger-private-usage.md:55 — The join sums `list` and `estimate` costs into one figure labelled "(usage store)" and picks the greatest `cost_usd` regardless of `cost_basis`. That departs from the recap design it relies on, which marks estimates and compares cost only within the same basis. (lens: zoom-out)
  evidence: spec:55 "cost_per_merged_pr=<usd> (usage store)" and spec:68 "its line with the greatest `cost_usd` across every file read". specs/session-recap.md:229-230 "minus its `cost_usd` on the newest earlier line for the same session id with the same `cost_basis`", and :282 "an estimated cost is marked as such". The current run_ledger.py:475 prints "(estimate, prices of …)".
  failure: A PR whose sessions are local `estimate` lines prints a cost that looks like a list price. A reader comparing PRs cannot tell estimated spend from billed spend, which the current output and the recap both let them do.
3. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: human] specs/run-ledger-private-usage.md:92 — D1, the decision the whole design rests on (where usage lives), is still `open`, and its ID is not an RV row. The builder is left to settle it. (lens: readiness)
  evidence: spec:92 "| D1 | Where usage lives | A) only in the recap's private data repository … C) no usage at all | A | … | open |"
  failure: A `/build` session has to pick A, B or C itself. Picking C deletes `stats --usage` and AC2. Picking A builds the join. Either way it makes the design call the zero-decision rule forbids, and if the owner later picks differently, one slice is thrown away.
4. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/run-ledger-private-usage.md:39 — The archive is to be written "in the recap's session-line shape", but the spec never says how to map the records' data onto that shape. Records hold five billing classes per model; recap lines hold four classes with no model breakdown plus a required `cost_usd`/`cost_basis` and other required fields. (lens: readiness)
  evidence: spec:39-41 "Their known token counts are exported once, as session lines in the recap's shape". read_transcript.py:79 `BILLING_CLASSES = ("input", "cache_write_5m", "cache_write_1h", "cache_read", "output")`. specs/session-recap.md:221-222 "`cost_usd`, `cost_basis` | number or null; `list`, `estimate` or `unpriced` … `tokens` | `{input, output, cache_read, cache_write}`", and :216 "`session_id`, `thread_title` | str | non-empty".
  failure: The builder has to decide alone whether `cache_write` is 5m plus 1h, whether models are summed, and whether `cost_usd` is an estimate from `token_cost.py` or null with `unpriced`. If it writes null, spec:71-72 then reports every archived PR as "usage missing", so the archive that D4 keeps "for anyone comparing old cost" yields no cost at all.
5. [MUST-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/run-ledger-private-usage.md:85 — The edge case cites #457 as a PR that changes how merged PRs with known usage are averaged. In this repository, #457 is the automatic merge/close decision task, and the averaging rule actually in force (one missing PR makes the whole line unknown) is the one AC2 pins. Which rule "this change keeps" is ambiguous. (lens: readiness)
  evidence: spec:85-86 "The PR for #457 changes how `stats` averages over merged PRs whose usage is known. This change keeps that rule". tasks/todo.md:32 "Record merged/closed in the run ledger automatically when a PR is merged or closed … (#457)". run_ledger.py:464-467 `if missing: why = f"unknown — tokens missing on {missing} of {len(merged)} merged PRs"; return why, why`.
  failure: A builder who reads "keeps that rule" as averaging over the PRs with known usage prints a number when some PRs lack usage, and fails AC2's "prints `unknown — usage missing on <k> of <n> merged PRs`". A builder who keeps the current rule ignores the edge case. Either way one of the two lines is violated.
6. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/run-ledger-private-usage.md:141 — Slice 2's Surface cannot deliver its criteria. AC4's test lives in tests/test-run-ledger.sh and AC5's in tests/test-doc-conventions.sh, and neither is in the Surface. The archive itself sits outside the repository and outside every Surface. No script or command for the one-time export is named, and no repository test can check a file under /mnt/project-files. (lens: readiness)
  evidence: spec:141 Surface "`.agents/skills/build/references/run-ledger.md`, `.agents/skills/wrap-up-session/SKILL.md`, `specs/run-ledger.md`, `tasks/runs/**`" against Verify "`bash tests/run.sh tests/test-run-ledger.sh tests/test-doc-conventions.sh`". spec:131 "`tests/test-run-ledger.sh`, `tests/run-ledger-regressions.py` — AC1, AC2, AC4". spec:95 "exported once to `/mnt/project-files/run-ledger/usage-archive.jsonl`". The existing run-ledger doc checks are in tests/test-doc-conventions.sh:1387-1418.
  failure: The slice 2 builder must either edit two test files outside its Surface and report `[SURFACE]` overflows, or leave AC4 and AC5 untested. It must also invent how the export runs and how a CI test asserts "one session line for each session whose tokens a record knew" against a path that does not exist on a CI runner.
7. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/run-ledger-private-usage.md:80 — Several stated behaviours have no acceptance criterion: the exit 1 for a `--usage` path that does not exist, the `no merged PRs` reason, a single `.jsonl` file as a `--usage` argument, repeated `--usage` across files (where greatest-cost-wins spans files), and the token-class checks (a missing class, a negative or non-integer count). (lens: design)
  evidence: spec:80 "A `--usage` path that does not exist: exit 1 naming it". spec:46-47 "`stats --usage PATH`, repeatable: a directory … or one `.jsonl` file". spec:76-79 "whose `tokens` lacks one of the four classes or holds a negative or non-integer count: exit 1". AC2 (spec:104-111) names only "a malformed line exits 1 naming `<file>:<line>`" and the two other reasons.
  failure: These branches get built from prose, and no test fails if the missing-path refusal or the per-class validation is skipped. A later refactor of the loader can drop the "nothing is skipped silently" guarantee without any test catching it.

## Not verified
- Whether a cloud reader actually stores `session_X` ids and the project reader `cse_X` ids (spec:65-67, D2). specs/session-recap.md never states an id prefix. The session environment does show `CLAUDE_CODE_REMOTE_SESSION_ID=cse_01Wdhih…` next to a `session_01Wdhih…` URL, which fits the claim.
- How #457's open PR or branch is meant to change averaging. GitHub GraphQL is blocked here, and the REST PR list showed only #570 mentioning 457.
- I did not run the test suite.
~~~
