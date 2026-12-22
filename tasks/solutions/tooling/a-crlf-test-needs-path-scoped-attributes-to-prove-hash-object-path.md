---
title: A CRLF test needs path-scoped attributes to prove hash-object --path
date: 2026-12-22
problem_type: tooling
module: scripts/template-history.sh, tests/test-prune-superseded.sh
tags: [git, crlf, hash-object, gitattributes, testing]
applies_when: writing a test that a file outside the work tree hashes to a shipped blob through `git hash-object --path`
---

## The rule

`core.autocrlf=true`, or an unscoped `*.md text eol=crlf`, makes
`git hash-object FILE` convert a CRLF copy to the LF blob even without
`--path`, because both apply to any path (an unscoped pattern matches the
installed file's own basename). A test built that way passes with or without
`--path` and proves nothing. Scope the attribute to the repository path
(`.agents/** text eol=crlf`): the installed copy's own path then misses it, so
only `hash-object --path=<repo path>` hashes it to the shipped blob.

## How to apply

1. Put the eol attribute on a repository-relative directory the installed copy
   is not under.
2. Check the test fails with `--path` removed before trusting it (#553 did:
   both CRLF assertions failed without it).
