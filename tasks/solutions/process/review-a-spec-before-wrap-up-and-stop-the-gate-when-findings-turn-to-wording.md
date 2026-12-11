---
title: Review a spec before wrap-up, and stop the gate when findings turn to wording
date: 2026-12-11
problem_type: process
module: /plan, /system-design-planning, /quality-gate on spec-only diffs
tags: [planning, critic, quality-gate, spec-review, convergence]
applies_when: a planning session is about to hand over a spec, or a spec-only diff has been through the quality gate more than once and each pass still finds something
---

On 2026-12-11 the `/session-recap` spec (PR #549) was pushed before any review.
The owner's question "did you have a review and wrap up?" exposed the skip. The
first critic pass then returned REVISE with a critical privacy defect and found
that the change met the `/system-design-planning` bar the draft had waved off.
A planning session runs the critic, or the design step's Step 5 adversarial pass,
before it pushes, not after the owner asks.

The second lesson concerns convergence. Three quality-gate passes over the
spec-only diff each found a new must-fix. The findings narrowed from privacy and
contracts to internal contradictions between sections. A reviewer reading
prose always finds another inconsistency, so the gate never mints a valid
receipt on a large spec. Once a pass's findings are only contradictions and
wording, apply them and ask the owner to stop. The build session's gate then
reviews code against the spec, where findings are cheaper and checkable.
