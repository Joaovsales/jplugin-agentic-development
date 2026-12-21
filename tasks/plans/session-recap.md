## Plan: Session recap
> Spec: specs/session-recap.md
- [x] Session recap <!-- task-id: plan.specs-session-recap-md -->

### Slice 1/7 — Records
- [x] Records — window and ingest: the config, the window, light-line validation, the scrub and the pending file

> Dispatched: attempt 1 · gate base 7aeff90882717f557cd6728a08ed2f5ebf794eba · 2026-12-21T14:05Z · returned 2026-12-21T14:32Z

> Handover: landed 95ce760..750f7cd — `session_recap.py` with `window`, `ingest`, the scrub, the remote-branch `Store`, window cost (`observations`/`previous`/`window_cost`) and `route()`; a frontmatter-only `SKILL.md` and its README row
> Do not re-derive: every store read goes through `fetch_store` (remote branch only); pending state is `Pending` (`run.json` holds from/to/tz/kind and the refused and invalid counts); lanes come from `runnable_lanes()` (none and deferred `build` left out); no `jplugin:` literal may appear under `.agents/skills` (tests/test-plugin-manifest.sh)
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: tasks/plans/session-recap.md, .agents/skills/session-recap/SKILL.md, README.md — the skill directory fails test-agents' frontmatter check without a SKILL.md, so its frontmatter and the README row moved up from slice 7

### Slice 2/7 — Deep counts
- [x] Deep counts — deep: event counting in the window and the route

> Dispatched: attempt 1 · gate base 1deecd1b967a61e988b8b258639e45a199f8781c · 2026-12-21T14:33Z · returned 2026-12-21T14:45Z

> Handover: landed 750f7cd..a4944a3 — `deep` reads saved event pages (`page_events`, `event_message`, `count_events`) into `deep-<session>.json` with skills, sub-agent types, tool calls and the route
> Do not re-derive: the page shape is `{"ccr": {"data": [event...]}}`, an assistant event's message sits at `assistant.internal_anthropic_catchall.message` and its time is `created_at`; a page saved as `[{"type": "text", "text": ...}]` is unwrapped; `Counts` is the one tally (`skill()`, `tool_use()`, `fields(go_lane)`) for `local` to reuse
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: tasks/plans/session-recap.md (plan bookkeeping), SKILL.md and README.md carried from slice 1

### Slice 3/7 — Local reader
- [x] Local reader — local: transcripts to full lines and packets, the [ROUTE] line, estimated cost, and ingest setting labels on them; read_transcript.py returning prompts, assistant text and slash commands

> Dispatched: attempt 1 · gate base d8ddcacc64da30810be6db9ddf292fc7eeb5ddb2 · 2026-12-21T14:46Z · returned 2026-12-21T15:05Z

> Handover: landed a4944a3..ceb357a — `local` writes full lines and packets from `read_transcript.iter_sessions`; `read_transcript.Transcript` gains `prompts`, `assistant_texts`, `slash_commands` (`Utterance`) and `session_git_branch`; `ingest` already sets label lines on local lines (slice 1)
> Do not re-derive: `estimated_cost(files)` and `parse_files(session)` are the cost and parse helpers `publish --root` reuses; a local line carries `cost_basis` estimate or unpriced and its deep fields, so publish marks it deep; `thread_title` is the first prompt cut to 80 characters
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: tasks/plans/session-recap.md (plan bookkeeping), SKILL.md and README.md carried from slice 1

### Slice 4/7 — Recap
- [x] Recap — the renderer over every snapshot: window cost, sources, coverage and code spans

> Dispatched: attempt 1 · gate base 21175a7ecdcd8e5027a61086f35d0f88851b2e60 · 2026-12-21T15:06Z · returned 2026-12-21T15:25Z

> Handover: landed ceb357a..8b14d12 — `render_recaps(snapshots, analyses, tz)` returns `{recaps/<Monday>.md: text}` for every week a session line names: totals per scope, coordinators and unpriced apart, ten costliest, top friction, goals and outcomes, deep counts and lane mismatches, the recap's own cost, coverage
> Do not re-derive: `week_entries` is the one dedupe rule (labels from the deep line, cost from the greatest priced line against `previous()`); `run_costs` subtracts the same run session's previous run line; an analysis header's `run_cost_usd` key is what the recap reads; `code()` is the span helper the analysis renderer must reuse
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: tasks/plans/session-recap.md (plan bookkeeping); the rest is slice 1 and 3 carry-over (the report diffs from the session base)

### Slice 5/7 — Publish
- [x] Publish — the private check, the snapshot file, the commit, the push and its retry

> Dispatched: attempt 1 · gate base 54bd6a51460d5c90892ce37f41d7885209d56fda · 2026-12-21T15:26Z · returned 2026-12-21T15:50Z

> Handover: landed 8b14d12..dc43ac3 — `publish` measures the run cost (`--run-cost` list, `--root` estimate), checks the pending files, the tracked tree and privacy, then builds one commit in a scratch index on the remote branch and pushes, retrying from the fetch three times
> Do not re-derive: `push_with_retry(data, build, message)` takes a `build(store) -> files` callback and owns the dirty check, the private check, the commit and the retry; `store_files(store, tz, extra)` adds every recap, `config.json` and `.gitignore`; the private check reads the raw `remote.origin.url` (an `insteadOf` rewrite in tests keeps pushes local)
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: tasks/plans/session-recap.md (plan bookkeeping); the rest is slice 1 and 3 carry-over (the report diffs from the session base)

### Slice 6/7 — Analysis
- [x] Analysis — analysis: checking the recommendations' shape, rendering and publishing them

> Dispatched: attempt 1 · gate base cc16b2b826a19e8b3a6a3c2f1c7a9bf62212be44 · 2026-12-21T15:51Z · returned 2026-12-21T16:05Z

> Handover: landed dc43ac3..cbc9362 — `analysis --in FILE --run-session ID [--run-cost USD]` checks the object's shape, drops and names a broken recommendation or one past the third, renders `analyses/<Monday>.md` with a front-matter header the recap reads, and publishes through `push_with_retry`
> Do not re-derive: the analysis run writes `{"week", "recommendations", "notes"}` and passes it with `--in`; the header keys are `week`, `run_session_id`, `run_cost_usd`, `recommendations`, `dropped`; `eval` is held only to a non-empty string (the script checks shape, the operator judges the case)
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: tasks/plans/session-recap.md (plan bookkeeping); the rest is slice 1 and 3 carry-over (the report diffs from the session base)

### Slice 7/7 — Skill
- [x] Skill — SKILL.md with the run order per kind, reader and analysis briefs, rubric and setups, and its README row

> Dispatched: attempt 1 · gate base 4d6fd50da33c2e44768883412af3de6a3133618e · 2026-12-21T16:06Z · returned 2026-12-21T16:20Z

> Handover: landed cbc9362..6ebef9a — `SKILL.md` carries the arguments, the rules every run keeps, the order per kind (project, cloud, local, analysis), five reader briefs, the label rubric, the analysis lens and four setups; AC8 and AC9 are text checks in tests/test-session-recap.sh
> Do not re-derive: AC8's walkthrough is the operator's first real run, to be logged in tasks/e2e-log.md (D12); the skill names `list_threads`, `get_session`, `read_thread`, `read_project_chat`, `list_events` and `list_sessions` as the tools each brief reads
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: tasks/plans/session-recap.md (plan bookkeeping); the rest is earlier slices' work (the report diffs from the session base)
> [AMBIGUITY] The analysis order says a week lacking "a source that config.json lists" is noted, but config.json holds only the zone | options: A) note a source that published before and is missing from the week's coverage B) add a source list to config.json | picked: A | reason: the spec's own contract keeps config.json zone-only, and earlier snapshots already name every source
