---
title: A tool_used grader with arm both counts toward the plugin eval score, so an indicator there fails both arms
date: 2026-12-14
problem_type: tooling
module: claude plugin eval (Claude Code 2.1.346); evals/read-shunt; evals/core
tags: [eval, claude-plugin-eval, graders, scoring, ablation]
applies_when: writing a grader that should only report, not score, in a `claude plugin eval` suite
---

## What happened

`evals/read-shunt` gave each large case a `parent-read` grader (`type: tool_used`,
`tool: Read`, `max: 0`, `arm: both`) described as "indicator only, not a pass
criterion". The runner scored it like any other grader (`scored: true` in the
result JSON), so 7 of 11 cases failed in both arms whenever the parent read the
large file, even when the fix was right (run of 2026-12-14 on plugin 1.8.53).

## The rule

Under the default `--ablation with-without`, the only unscored graders are the
with-only ones: `tool_used: Skill` is with-only by default and is reported as
`[with-only, not scored]`. Any other grader, `arm: both` included, counts, and
`weight: 0` is rejected. So a measurement that should not move the score does
not belong in a grader: take it from the transcripts (`grade-read-shunt.py`
does this for parent reads), or keep it to a `tool_used: Skill` indicator.
`tests/test-read-shunt-evals.sh` and `tests/test-core-evals.sh` refuse any other
`tool_used` grader in those suites.
