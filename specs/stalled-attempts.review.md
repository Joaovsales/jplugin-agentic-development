# Review record: specs/stalled-attempts.md
> Run: 1 · general-purpose · dispatch aec4f0723ea76080c · spec 824568793633

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | design | MUST-FIX | 100 | manual | agent | applied | — |
| 2 | readiness | MUST-FIX | 75 | manual | agent | applied | — |
| 3 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 4 | readiness | MUST-FIX | 75 | manual | agent | applied | — |
| 5 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 6 | readiness | SHOULD-FIX | 75 | manual | agent | applied | — |
| 7 | design | SHOULD-FIX | 75 | manual | agent | applied | — |
| 8 | comprehension | NITPICK | 50 | manual | agent | applied | — |

## Report

~~~
review-nonce: b941d52f1e5d369709d8bf7b9267e37b
What this proposes: The spec replaces `/build`'s count-based "When a fix fails twice" rule with an evidence-based rule, "When the evidence stops changing". An attempt is a hypothesis, a change and the smallest direct proof. An attempt that shows new evidence is progress however often it fails. An attempt that shows nothing new is a stall: it gets one named change of strategy, and a second stall ends the work with a `> Blocked:` line. Each failed attempt leaves a `> Tried:` line in the plan file, and each failure has one of four owners that decides the next move. A delegated slice returns `stalled:` at its first stall, and every caller, the docs and the session-viz mod are renamed to match.
How the existing system works, per this spec: Today `/build`, `/debug` and their callers count failures. When a fix fails twice, the agent states what it tried and either escalates one tier to a stronger model (never the one that failed) or asks the user. A delegated slice returns `fix failed twice:`, and the escalated dispatch's brief opens with that line, which the session-viz mod treats as the escalation marker. `/refresh`, `/yolo`, `/auto-push`, model-routing, harness-dispatch, PI_SETUP.md and README.md all cite that rule.
comprehension: 1 finding
zoom-out: none
readiness: 5 findings
design: 2 findings

1. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/stalled-attempts.md:66 — The rule "the model that stalled never runs the reset" contradicts the spec's own reset options and edge case. Those options run on the session's own model. (lens: design)
  evidence: `tiers, floors and approvals (.agents/references/model-routing.md), and the model that stalled never runs the reset.` (spec:66-67) against `The new strategy follows the evidence: a hypothesis in another component, a narrower proof, a fresh context (/refresh)` (spec:62-64) and `A session that stalled above Builder tier: the builder floor resolves to that same model, so the reset changes the approach or the context instead of the model.` (spec:113-115); AC4 (spec:134) limits "never on the model that stalled" to a brought-in reviewer or builder.
  failure: A builder who follows line 66 forbids an in-session narrower proof or `/refresh` reset, and a session above Builder tier then has no allowed reset at all. A builder who follows lines 62-64 and 113-115 writes text that breaks line 66. The test pinning the rule's sentence pins one reading and breaks the other.
2. [MUST-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/stalled-attempts.md:64 — The reset may use "a fresh-context reviewer" and AC4 says "a stronger reviewer", but model-routing defines no tier or floor for a stronger reviewer. The session-viz mod exempts only an escalated `delegated-slice` brief, so the builder must invent the reviewer's tier, brief and mod handling. (lens: readiness)
  evidence: `a stronger model one tier up, or a fresh-context reviewer of the Tried lines. A stronger model or reviewer is dispatched under the existing tiers, floors and approvals` (spec:64-66); `.agents/references/model-routing.md:101` defines only `An escalated fix — ceiling (builder floor)`; `mods/session-viz/hooks/dispatch.tsx:85` `const escalated = brief.label === 'delegated-slice' && tier === 'planner' && ...startsWith(ESCALATION_MARKER)`.
  failure: The builder has to pick a tier for a "stronger reviewer", which model-routing never states. If it picks Planner, the mod toasts every such reset as off-tier. If it picks Reviewer, the reviewer runs on `sonnet`, the same model that stalled on Claude Code, which AC4 forbids.
3. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/stalled-attempts.md:160 — Slice 3 owns AC6, but AC6 requires `/debug` and the delegated-slice brief to cite the new rule, and slice 3's Surface excludes both files. Slice 2, whose Surface has them, does not carry AC6. (lens: readiness)
  evidence: AC6 `/debug, the delegated-slice brief, model-routing, ... cite the new section or the stalled: line` (spec:136); slice 2 row `ACs | 4, 5` with Surface `... delegated-slice.md, .agents/skills/debug/SKILL.md ...` (spec:159); slice 3 Surface lists neither file (spec:160).
  failure: Slice 2 closes without AC6's check on `/debug` and the brief. If slice 3 finds either file still saying "fails twice", it must edit outside its Surface and log `[SURFACE]`, or leave AC6 red.
4. [MUST-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/stalled-attempts.md:136 — AC6's "No shipped file" has no defined scope, and files outside every Surface already carry the banned phrase. (lens: readiness)
  evidence: `AC6: No shipped file says "When a fix fails twice" or fix failed twice:` (spec:136); `docs/audits/2026-12-prompt-audit.md:134` `"When a fix fails twice, stop repeating it"`; `tests/test-model-tiers.sh:219-220` comment `when a fix fails twice`; the plugin payload paths cover only `.agents/skills`, `.agents/references`, `.agents/hooks` and `hooks`.
  failure: The builder writing AC6's sweep must pick its paths. Either the sweep fails on the historical audit and the test comments, which are outside every Surface, or it is narrowed silently and misses `PI_SETUP.md` and `README.md`, which AC6 names.
5. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/stalled-attempts.md:143 — `/debug` has its own `### When a fix fails twice` heading, and a test pins it in the heading order. The spec never names the new heading. (lens: readiness)
  evidence: `.agents/skills/debug/SKILL.md — /debug applies the rule and records Tried lines in the bug document.` (spec:143); `.agents/skills/debug/SKILL.md:176` `### When a fix fails twice`; `tests/test-doc-conventions.sh:2356-2357` pins `## Phase 2 — Fix|### Issue intake: the fix block comes first|### When a fix fails twice|## Phase 3 — Verify|`.
  failure: The builder must choose the heading's wording, and whether it stays a separate section, without guidance. The heading-order test then pins a title the spec never fixed, and a second builder could pick a different one.
6. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/stalled-attempts.md:68 — AC2 requires the `> Blocked:` line to name "its owner", but the format has no owner field. The format names only who owns the next decision, which is not the failure owner (`product|verifier|environment|external`), and `slice.py` accepts exactly three fields. (lens: readiness)
  evidence: `> Blocked: <blocker> | tried: <the Tried lines, by hypothesis> | needs: <the next decision and who owns it>` (spec:68-70) against AC2 `a > Blocked: line naming the blocker, its owner and the next decision` (spec:132); `.agents/skills/slice/scripts/slice.py:75` regex `Blocked:\s*(?P<reason>.*?)\s*\|\s*tried:...\|\s*needs:...`.
  failure: The builder must guess whether "owner" means the failure-owner enum or a person, and which field holds it. Adding a fourth `| owner` field would break `slice.py`'s parse of the line.
7. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/stalled-attempts.md:69 — Several stated behaviours have no acceptance criterion: asking the user instead of resetting when the evidence points at the spec or design, the unattended FAIL outcome, and a flaky proof owned by `verifier`. None is pinned by a test. (lens: design)
  evidence: `Where the evidence points at the spec or the design, the agent asks the user instead of resetting.` (spec:69-71); `Unattended (/yolo, /auto-push): ... is logged as the iteration's FAIL with the blocker line.` (spec:110-112); `A flaky proof ... its owner is verifier.` (spec:106-107); AC1-AC6 (spec:131-136) cover none of them.
  failure: These rules are built from prose and never checked. The existing test `because a fix failed twice and could not escalate` (`tests/test-doc-conventions.sh:2257`) has no stated replacement, so `/yolo` and `/auto-push` can lose their defined unattended outcome and the suite stays green.
8. [NITPICK | confidence: 50 | autofix_class: manual | owner: agent] specs/stalled-attempts.md:96 — The Inputs section lists a resumed slice's `Dispatched` lines (#547), but no Behavior paragraph says what the rule reads from them. A reader cannot tell how they bear on a stall or a reset. (lens: comprehension)
  evidence: `The proof output of each attempt, the slice's Tried lines, and on a resumed slice its Dispatched lines (#547).` (spec:96-97); Behavior (spec:36-92) mentions only `Tried` lines on resume (`A resumed slice reads its Tried lines before it picks a strategy`).
  failure: A fresh reader, and the builder writing the resume step, cannot tell whether `Dispatched` lines count as attempts, mark a reset already spent, or are only context. That leaves the resume step's text undecided.

## Not verified
- Whether `tests/run.sh` or `tests/affected.sh` sweep `docs/` or `tasks/solutions/` for retired phrases. This bears on how wide "shipped" in finding 4 has to be.
- The session-viz `briefOf` classification for reviewer briefs dispatched with a `stalled:` opening (finding 2). I read only `offTier`.
- The review card questions in `review-card.md`. The spec carries no Constraints, System design, Component contracts or Data models sections, so I checked only the build order.
~~~
