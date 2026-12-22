---
title: Pin word counts to LC_ALL=C, and give each headless eval run a fresh config dir and a neutral plugin path
date: 2026-12-22
problem_type: tooling
module: tests (word-limit pins), tests/fixtures/build-eval comparison runs
tags: [wc, locale, eval, claude-p, plugin-dir, blinding]
applies_when: a test asserts a word limit on a skill file, or a comparison drives child `claude -p` runs against two checkouts of the plugin
---

`wc -w` counts differently by locale: `/build`'s SKILL.md was 3,486 words under
`LC_ALL=C` and 3,533 under C.UTF-8, because the UTF-8 locale counts a
standalone `§`, `—` or `→` as a word and the C locale does not (`x§y` is one
word in both). A limit like "at most 3,500
words" therefore passes on one host and fails on another. Every word-limit pin
and every script that reports a word count runs `LC_ALL=C wc -w`, and the spec
names that measure.

Child `claude -p` runs in a cloud container also load the plugin that the
container's `~/.claude/settings.json` enables, beside `--plugin-dir`. Give each
child its own empty `CLAUDE_CONFIG_DIR`, since authentication comes from the
environment. A candidate reads skill files from the `--plugin-dir` path, so a
path such as `/tmp/eval/armB` tells it which arm it is in. Put the checkouts
at neutral paths, for example `/opt/src/toolkit-71e`.

Update the same day: `LC_ALL=C` alone was not enough. GitHub's `ubuntu-latest`
moved to Ubuntu 26.04, which ships uutils `wc`. It counts every
whitespace-separated token in any locale, so CI read 3,542 words against the
3,497 that GNU `wc` gives locally. The word-limit test now counts in Python with
GNU's C-locale rule: a token is a word when it holds a printable ASCII
character. Do not shell out to `wc` for a number that a test compares to a limit.
