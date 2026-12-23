---
title: grep --exclude also skips files named on the command line
date: 2026-12-23
problem_type: tooling
module: tests/lib.sh assert_sweep_empty, any negative grep sweep with a positive control
tags: [grep, tests, negative-sweep, positive-control]
applies_when: a negative grep sweep excludes some files with --exclude and checks the same pattern against one of those files as its positive control
---

# grep --exclude also skips files named on the command line

GNU grep applies `--exclude=GLOB` to files named on the command line, not only to
files found by `-r`. A sweep such as
`assert_sweep_empty <label> specs/x.md -- -rn --exclude='x*' <pattern> -- .agents specs`
therefore fails its positive control: the control file matches the excluded glob,
so `grep` reads nothing from it and reports no match.

When the sweep must leave out the files that quote the pattern on purpose, check
the control with a plain `grep -qF <pattern> <control>` and the sweep with
`grep -rnF --exclude=... <pattern> <roots>` separately (see `lane_wording_sweep` in
`tests/test-go-lanes.sh`). Test the sweep once against an injected hit before
trusting its empty result.
