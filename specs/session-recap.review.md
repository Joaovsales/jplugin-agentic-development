# Review record: specs/session-recap.md
> Run: 1 · general-purpose · dispatch aff5b531837af0eea · spec 52eb25031113

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 2 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 3 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 4 | design | MUST-FIX | 100 | manual | agent | applied | — |
| 5 | readiness | SHOULD-FIX | 100 | manual | agent | applied | — |
| 6 | readiness | SHOULD-FIX | 100 | gated_auto | agent | applied | — |
| 7 | design | SHOULD-FIX | 100 | gated_auto | agent | applied | — |
| 8 | design | SHOULD-FIX | 100 | manual | agent | applied | — |
| 9 | zoom-out | SHOULD-FIX | 100 | manual | agent | applied | — |
| 10 | zoom-out | SHOULD-FIX | 50 | advisory | human | applied | — |

## Report

~~~
review-nonce: ca1a6c45e8ad700ad6f75c565fb07e9a
What this proposes: A new `/session-recap` skill and a stdlib `session_recap.py` script. Three kinds of source each run once a week: a scheduled task in each cloud project, a job on each laptop, and one personal cloud task. Each run reads the sessions since its last run, has Scout-tier sub-agents label them, and has the script count, validate, scrub and append one per-source snapshot of cumulative values to a private git data repository. Every publish then re-renders every weekly markdown recap from all snapshots. A separate weekly analysis run on the strongest model reads four weeks of recaps plus the harness and writes at most three recommendations, which the script checks before committing. Nothing files issues.
How the existing system works, per this spec: Session data sits in three places nobody can see together: project tools (threads, session records, event logs, project chat), the account's cloud session list, and laptop transcripts under `~/.claude/projects`. The only harness-issue path is the existing `workflow` producer, which reads local transcripts only. The repository already has the pieces the script will reuse: a transcript reader (`read_transcript.py`), a price table (`token_cost.py`), the registry's `Redactor` and the lane catalogue from `task-registry lanes`. Nothing of the recap exists yet, so nothing migrates.
Load assumed: one operator, a handful of sources (one per project, per laptop, plus one cloud task), one run each per week (source: specs/session-recap.md § Summary, § Constraints)
comprehension: none
zoom-out: 2 findings
readiness: 5 findings
design: 3 findings

1. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/session-recap.md:152 — `local` is specified as reading transcripts "with `read_transcript.py`", but that reader keeps no user prompt text, no assistant text (where the `[ROUTE]` line lives) and no typed slash commands. The slice 3 Surface excludes `.agents/skills/eval/scripts/`, so the builder has to choose between editing the shared reader outside the Surface and parsing the JSONL a second time in `session_recap.py`. (lens: readiness)
  evidence: spec: "Reads the transcripts under `--root` with `read_transcript.py` … a typed slash command counting as a skill use … a packet … the scrubbed user prompts in the window" (specs/session-recap.md:152), plus line 340 "build synthetic transcripts in the shape `read_transcript.py` pins". Repo: the `Transcript` fields are `tool_uses, results, … first_timestamp, last_timestamp, total_tokens, usage_by_model` and nothing more (.agents/skills/eval/scripts/read_transcript.py:254-275). `_absorb` keeps only `tool_use`/`tool_result` blocks and usage (read_transcript.py:665-735). The module calls itself "the one reader of Claude Code's on-disk session JSONL" (read_transcript.py:2). No fixture under tests/fixtures/transcripts/ holds a `[ROUTE]` line or a slash-command record.
  failure: slice 3 cannot produce packets, the `go` route or the "typed `/jplugin:build` counted as `build`" result of AC10 from the reader's API. The builder either edits outside its Surface or writes a second JSONL parser, which breaks the single-reader pin, and invents the slash-command record shape because no fixture pins one.

2. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/session-recap.md:150 — "the light fields" and "a missing or malformed computed field" are never listed. § Snapshots has no column saying which fields are computed, judged or deep, or which are required. (lens: readiness)
  evidence: "keeps only the light fields and drops any other key … It refuses, and names, a line with a missing or malformed computed field" (specs/session-recap.md:150); "the computed fields copied from the session record" (specs/session-recap.md:176); the field table at lines 192-208 mixes `repo`/`branch` ("str or null", "copied"), `prs`, `role` and `cost_basis` without saying which are required or who sets them
  failure: the builder decides alone whether a missing `repo`, `branch`, `prs`, `role` or `thread_title` refuses the line or defaults it, and whether `ingest` forces `cost_basis: list` or accepts a model-written `estimate`/`unpriced` with a null cost. That choice decides how many real lines AC2 refuses.

3. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/session-recap.md:210 — window cost is taken against "the newest earlier line … in any source's snapshot", but no ordering key defines "earlier". Two sources' snapshots for the same week share the same `to`. (lens: readiness)
  evidence: "its `cost_usd` minus its `cost_usd` on the newest earlier line for the same session id with the same `cost_basis`, in any source's snapshot" (specs/session-recap.md:210-211); AC5 "A session held in one week by a light project line and a deep cloud line counts once, from the deep line, and its window cost is taken against its newest earlier line" (specs/session-recap.md:383)
  failure: a session at 5 last week, then at 7 in this week's project line and 8 in this week's cloud line, gets a window cost of 3 if same-week lines are not "earlier" and 1 if they are ordered by read time or commit. The builder picks one, and the AC5 test pins whichever was picked.

4. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/session-recap.md:141 — `window` adds a new source's kind to `config.json`, but `config.json` is tracked once any source has published. So the next new source's `publish` either refuses on "the tracked tree is dirty" or throws the change away when it resets to the remote. Only the very first publish is said to commit `config.json`. (lens: design)
  evidence: "`window` adds a new source's kind, and the other subcommands read it from there … `publish` commits both with the first snapshot" (specs/session-recap.md:141-145) against "Exits 2 when … the tracked tree is dirty … Then: fetch, reset to the remote branch" (specs/session-recap.md:153); AC7 "It exits 2 before writing when … the tracked tree is dirty" and "The first publish also commits `config.json` and `.gitignore`" (specs/session-recap.md:385)
  failure: the second source joining an existing data repository can never publish (exit 2, dirty tree). If the dirty check is skipped, the reset reverts its kind entry, so the "Two sources editing the same file" guarantee (line 276) fails for `config.json`, and AC10's kind-mismatch refusal never fires for that source.

5. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/session-recap.md:149 — the formats of `from`/`to`, the run line's `week`, the `<to>` in the snapshot filename, `recaps/<Monday>.md` and the analysis `week` are never given: a date, or an ISO instant with or without an offset. (lens: readiness)
  evidence: "`to` is the most recent local Monday 00:00 … Summary: `{"from", "to", "empty"}`" (specs/session-recap.md:149); "`snapshots/<source>/<to>.jsonl`" (specs/session-recap.md:188); "`week` is a Monday that has a recap" (specs/session-recap.md:154)
  failure: the builder picks a filename shape. An ISO instant such as `2026-12-14T00:00:00-03:00` puts `:` in a filename, which fails on a Windows laptop clone (this repository tests Windows, tests/run.sh:21-23). The analysis-object `week` and the recap name may also end up in different formats.

6. [SHOULD-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/session-recap.md:328 — slice 7 asks for a hand-written "README row", but the README skills table is generated from frontmatter and drift-checked. The slice's Verify runs only `tests/test-session-recap.sh`, not the test that pins the row. (lens: readiness)
  evidence: spec: "`SKILL.md` … and its README row | … | `bash tests/test-session-recap.sh`" (specs/session-recap.md:328) and "`README.md` — the skills table row" (specs/session-recap.md:396). Repo: "the README skills table is generated from the skill frontmatter by scripts/render-skills-table.py, and `--check` is the drift test … A row added or edited by hand fails here" (tests/test-skills-table.sh:2-4)
  failure: the builder writes the row by hand, slice 7's Verify stays green, and `tests/test-skills-table.sh` fails later in the full suite. The step should say to run `scripts/render-skills-table.py` and add that test to the slice's Verify.

7. [SHOULD-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/session-recap.md:306 — the § Risks "Slice" column still uses an older order (Skill as 6, Analysis as 7), which contradicts § Build Order. (lens: design)
  evidence: "R8 | The analysis recommends from thin or skewed data | … | 7" and "R3 | The model's labels are poor | … | 6", "R7 | … the cloud run stops with a message … | 6" (specs/session-recap.md:308-314) against "| 6 | Analysis |" and "| 7 | Skill | `SKILL.md` with the run order per kind, reader and analysis briefs, rubric" (specs/session-recap.md:327-328)
  failure: a builder using the Risks table to decide which slice carries a mitigation puts the labeling rubric, the reader briefs and the cloud stop (R3, R4, R7) into the Analysis slice, and the analysis checks (R8) into the Skill slice.

8. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/session-recap.md:157 — several behaviours the spec states have no acceptance criterion: the unknown-schema refusal, idempotency, "a second `deep` for a session replaces the first", and unpriced sessions "counted apart" in the recap. (lens: design)
  evidence: "Every line carries `"schema": 1`; the script refuses an unknown schema" (specs/session-recap.md:157); "The same pending files and remote produce the same tree" (specs/session-recap.md:156); "A second `deep` for a session replaces the first" (specs/session-recap.md:111); "Unpriced sessions are counted apart" (specs/session-recap.md:259). AC4, AC5 and AC7 (lines 382-385) name none of these.
  failure: they get built from prose and never pinned. A later change that double-counts a re-run `deep`, or folds an `unpriced` local session into a total as 0, passes the whole suite.

9. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/session-recap.md:203 — `prs` is collected by every light reader, validated and counted in `invalid_labels`, but no recap item or analysis input reads it. It is left over from the weekly PR step that D18 dropped. (lens: zoom-out)
  evidence: "`prs` | list of str | GitHub pull request URLs posted in the thread | `ingest` checks the shape" (specs/session-recap.md:203) and "a `prs` entry that is not a GitHub pull request URL is dropped" (specs/session-recap.md:150, AC2 line 380); § Recap (lines 256-266) and § Order (analysis) (line 173) never mention it; D18 picks "A) a CI job" over "B) a weekly `prs` step in the recap" (specs/session-recap.md:366)
  failure: the builder writes a URL validator, an `invalid_labels` path and AC2 tests for a field nothing consumes, and every Scout reader spends tokens copying URLs. Removing it later means editing `ingest`, the schema and AC2. (The `corrections`, `branch` and `model` fields are likewise never rendered.)

10. [SHOULD-FIX | confidence: 50 | autofix_class: advisory | owner: human] specs/session-recap.md:154 — the `analysis` subcommand validates each recommendation field by field: `kind` enum, `target` exists under `--harness`, session ids in four weeks of snapshots, `eval` names a core case. The output is read only by the operator and files nothing. Under the owner's "unhobbling" lens this is guardrail rather than safety; the scrub and the private check are the parts that protect anything. (lens: zoom-out)
  evidence: "`target` is a relative path without `..` that exists inside `--harness`; `sessions` names session ids that the snapshots of that week or of its three earlier weeks hold; `eval` names an `evals/core/` case … A recommendation with a broken field is dropped and named" (specs/session-recap.md:154); "neither the recap nor the analysis files issues" (specs/session-recap.md:38)
  failure: slice 6 builds and tests five drop rules (most of AC11) whose only effect is hiding a strongest-model recommendation from the operator who would judge it anyway. Each future field (a second target, a non-core eval suite) means another validator and another AC clause.

## Not verified
- The shape of event pages from the event-log tool (deferred to build instruction 4) and of project thread or chat tools. I read the remote-session tool schemas, and a session record does carry `usage.cost_usd`, token counts, `parent_session_id` and model fields, so the "computed fields from the session record" premise holds. Its repo appears as `owner/name` while `local` stores a base name, which I did not pursue.
- Whether `git reset` to the remote, as `publish` implements it, overwrites an untracked `config.json` during a first-publish race between two new sources. Finding 4 stands on the dirty-tree contradiction alone.
- `.agents/skills/wrap-up-session/SKILL.md:228` still says "the weekly recap counts a merged PR with no record as one that skipped wrap-up", which D18 contradicts. That file is owned by `specs/wrap-up-pr-check.md`, not this spec, so I did not file it, but someone should fix that sentence.
- Checked and consistent: the `task-registry lanes` output matches the § Route source examples (`debug`→`fix`; `plan` and `sweep` ambiguous; the `build` lane deferred so `/build` takes the special case; `brainstorm` and `quality-gate` unrouted). Also consistent: the Haiku 5.5 to Sonnet 5.5 rates in `token_cost.py` (20x, D16), `docs/task-tracking.md:20`, and that `evals/core/README.md`, `specs/wrap-up-pr-check.md` and `slice/references/sizing.md` all exist.
- Public-repo check: the spec text contains no personal name, private URL or project/thread id. America/Sao_Paulo appears only as a fixture zone.

Memory: none consulted; nothing new to store.
~~~
