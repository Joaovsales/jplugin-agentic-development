## Plan: Session recap
> Spec: specs/session-recap.md
- [ ] Session recap <!-- task-id: plan.specs-session-recap-md -->

### Slice 1/7 — Records
- [x] Records — window and ingest: the config, the window, light-line validation, the scrub and the pending file

> Dispatched: attempt 1 · gate base 7aeff90882717f557cd6728a08ed2f5ebf794eba · 2026-12-21T14:05Z · returned 2026-12-21T14:32Z

> Handover: landed 95ce760..750f7cd — `session_recap.py` with `window`, `ingest`, the scrub, the remote-branch `Store`, window cost (`observations`/`previous`/`window_cost`) and `route()`; a frontmatter-only `SKILL.md` and its README row
> Do not re-derive: every store read goes through `fetch_store` (remote branch only); pending state is `Pending` (`run.json` holds from/to/tz/kind and the refused and invalid counts); lanes come from `runnable_lanes()` (none and deferred `build` left out); no `jplugin:` literal may appear under `.agents/skills` (tests/test-plugin-manifest.sh)
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: tasks/plans/session-recap.md, .agents/skills/session-recap/SKILL.md, README.md — the skill directory fails test-agents' frontmatter check without a SKILL.md, so its frontmatter and the README row moved up from slice 7

### Slice 2/7 — Deep counts
- [ ] Deep counts — deep: event counting in the window and the route

> Dispatched: attempt 1 · gate base 1deecd1b967a61e988b8b258639e45a199f8781c · 2026-12-21T14:33Z

### Slice 3/7 — Local reader
- [ ] Local reader — local: transcripts to full lines and packets, the [ROUTE] line, estimated cost, and ingest setting labels on them; read_transcript.py returning prompts, assistant text and slash commands

### Slice 4/7 — Recap
- [ ] Recap — the renderer over every snapshot: window cost, sources, coverage and code spans

### Slice 5/7 — Publish
- [ ] Publish — the private check, the snapshot file, the commit, the push and its retry

### Slice 6/7 — Analysis
- [ ] Analysis — analysis: checking the recommendations' shape, rendering and publishing them

### Slice 7/7 — Skill
- [ ] Skill — SKILL.md with the run order per kind, reader and analysis briefs, rubric and setups, and its README row
