---
title: A host git template changes every fixture repo a test creates
date: 2026-12-22
problem_type: tooling
module: tests/test-session-start.sh (pre-push refresh case)
tags: [git, init.templateDir, fixtures, false-red, local-only]
applies_when: a hook test fails on one machine, on an untouched master too, and passes in CI
---

`git init` copies the directory `init.templateDir` names into every new repository,
fixture repositories included. On a host where `install.sh` had filled that template
with `hooks/jplugin`, the assertion that a project's own hook "gets no scanner copy"
failed in `tests/test-session-start.sh`: the copy came from the template, not from the
hook under test. The two fixtures of that case now remove `hooks/jplugin` first.

Fix the fixture that asserts on a hook's absence, not the environment of the run. Setting
`GIT_TEMPLATE_DIR` to an empty template for the whole suite turned that file green and
made `tests/test-install-sh.sh` fail, because it tests the template itself.
