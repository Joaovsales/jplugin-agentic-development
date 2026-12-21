## Plan: Detect stalled attempts
> Spec: specs/stalled-attempts.md
> Issue: #588

### Slice 1/3 — Evidence rule
- [x] Evidence rule — `/build`'s rule judges progress by evidence, defines a stall, one reset, owners and waits

> Dispatched: attempt 1 · gate base 5d938bfa532d50b9e5c867361a032c39b97a5186 · 2026-12-21T14:22Z · returned 2026-12-21T14:40Z

> Handover: landed 8c51186..8c51186 — `/build` § *When the evidence stops changing* (a `##` section after § Model Routing) replaces § *When a fix fails twice*: attempt, progress, stall (incl. source-only verifier GO), one reset with three options (in place, `/refresh`, escalated fix), ask-the-user on design, the `> Blocked: … (owner …) | tried: … | needs: … — <who>` line, waits, four owners; build's own citations (Step 3, Phase 2 step 4, Error Handling, the cached-suite refusal) point at it.
> Do not re-derive: build/SKILL.md is at 599 of the 600-line budget (test-doc-conventions `build: SKILL.md is at most 600 lines`) — slice 2's additions must save lines elsewhere in the file. Step 3 still names the delegated `fix failed twice:` return (slice 2 renames it with delegated-slice.md). Three old model-tiers pins (After two failed attempts / a fix this session made itself / An escalated dispatch's brief starts with `fix failed twice:`) and doc-conventions' `when no stronger model exists` were removed in slice 1 and get their replacements in slice 2 (never on the stalled model, floor resolves to the stalled model, brief starts with `stalled:`). wrap-up-session keeps its own `never count it as a fix attempt` and `after 2 fix attempts` (outside this spec's paths).
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none; gate integrity: 8 ASSERTION_DELETED findings, each an old pin replaced by a new one (exit 0)

### Slice 2/3 — Tried record and reset
- [x] Tried record and reset — `Tried` lines, the resume read, the delegated `stalled:` return, `/debug`'s use, reviewer at the reset

> Dispatched: attempt 1 · gate base f008094aa2987e41b49f1d79e7ecb2e7a5d4a587 · 2026-12-21T14:42Z · returned 2026-12-21T14:58Z

> Handover: landed 4f14889..4f14889 — `/build` gains the `> Tried:` record, the fourth reset option (fresh-context `diagnose` dispatch at `ceiling (builder floor)`), the dispatched-reset rule (never the stalled model, brief starts with `stalled:`, floor-is-stalled-model → in place or `/refresh`), `reset: <what changed>` as the reset's record, review-never-stands-in-for-proof, the resume read of `Tried` lines, and Step 3's `stalled:` return; delegated-slice.md returns `stalled: <Tried lines> | owner <…>` at the first stall; `/debug` § *When the evidence stops changing* (same position) writes `Tried` lines into the bug document's investigation narrative.
> Do not re-derive: the escalation marker the mod must recognise is the literal `stalled:` at the start of the brief. No file under `.agents/skills/build` or `.agents/skills/debug` says "fails twice" any more except harness-dispatch.md (slice 3's). build/SKILL.md is at 597 of its 600-line budget after nine unchanged paragraphs were rewrapped at 118 columns.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none; gate integrity: 2 ASSERTION_DELETED findings, each an old pin replaced by a new one (exit 0)

### Slice 3/3 — Callers follow the rename
- [x] Callers follow the rename — every caller, the mod and the docs cite the new section and the `stalled:` marker

> Dispatched: attempt 1 · gate base b2dbe44586579c9146b9048b81ff6970b80f735a · 2026-12-21T15:00Z · returned 2026-12-21T15:20Z

> Handover: landed 0a6f3cb..0a6f3cb — harness-dispatch, model-routing (escalated-fix paragraph and Pi exception), subagent-resilience Rule 3, `/refresh` (description and backstop note), `/yolo`, `/auto-push` (Phase B and stop-and-report), PI_SETUP.md, README.md (Internal calls and the `/refresh` row) cite § *When the evidence stops changing*; `/yolo` and `/auto-push` fail the iteration with the `> Blocked:` line and push nothing for it; the session-viz mod's `ESCALATION_MARKER` is `stalled:` and its test fixtures use it; session-viz-mod.md D11 names it; model-tier-ceiling-gaps.md § 5 gains a note that #588 supersedes the count.
> Do not re-derive: `bun test` cannot run here (`claude-code/testing` is not installed); `offTier` was probed with a stubbed `claude-code` import and gives the test's expected results. verify-evidence's `**Auth fails twice**` is let through the sweep (a sign-in rule, outside the surface). wrap-up-session still says `after 2 fix attempts` (outside this spec).
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none; gate integrity: 3 ASSERTION_DELETED findings, each an old pin replaced by a new one (exit 0)
> [AMBIGUITY] AC7 says no file under `.agents/` says "fails twice", but verify-evidence's "Auth fails twice: STOP" is a sign-in rule outside the spec's paths | options: A) rewrite verify-evidence (outside the Surface) B) leave it and let the sweep except that one line | picked: B | reason: it is not a failing-fix count, and the slice edits only its Surface.
