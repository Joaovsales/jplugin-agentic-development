---
title: A host git template changes every fixture repo a test creates
date: 2026-12-22
problem_type: tooling
module: tests/test-session-start.sh (pre-push refresh case)
tags: [git, init.templateDir, fixtures, false-red, local-only]
applies_when: a hook test fails on one machine, on an untouched master too, and passes in CI
---

`git init` copies the directory `init.templateDir` names into every new repository,
fixture repositories included. On a host where `install.sh` filled that template with
`hooks/jplugin`, the assertion that a project's own hook "gets no scanner copy"
(`tests/test-session-start.sh:692`) fails, because the copy came from the template and
not from the hook under test.

To tell it apart from a regression, run the file with a neutral template:
`mkdir -p /tmp/tpl/hooks && GIT_TEMPLATE_DIR=/tmp/tpl bash tests/run.sh tests/test-session-start.sh`.
Keep the empty `hooks/` directory: with no `hooks/` at all, five other assertions of that
file fail, because the fixtures write into it.
