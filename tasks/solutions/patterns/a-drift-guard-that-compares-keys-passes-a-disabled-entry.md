---
title: A drift guard that compares keys passes a disabled entry
date: 2026-12-14
problem_type: pattern
module: tests/test-pi-overrides-drift.sh, PI_SETUP.md
tags: [pi, agent-overrides, drift-guard, upgrade]
applies_when: a documented config block changes what an existing key means, or a guard checks that a live file "carries" a documented block
---

## The rule

A guard that checks a live settings file carries every documented key says
nothing about the key's value. When a release turns a key that used to be
`{ "disabled": true }` into the one a tier runs on, every machine set up from
the old page keeps the disabled entry, and the key-only guard reports green.

So when a change repurposes a key:

- the page says how to change the old value, beside the new block;
- the guard compares what matters about the value: here, a live entry that is
  disabled where the documented one is not counts as missing.

## Where it happened

Removing the personas (#548) routed Pi's tiers through the pi-subagents
builtins `reviewer`, `worker` and `delegate`, which the earlier PI_SETUP.md
told users to disable. The fresh-context review caught it; the guard now has a
`worker-off` fixture.
