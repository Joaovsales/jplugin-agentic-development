---
title: The GitHub windows-latest runner is not a Windows dev host — set TEST_IN_DOCKER=0 and TEST_PLATFORM, and expect CRs in captured Python output
date: 2026-12-22
problem_type: tooling
module: .github/workflows/tests-windows.yml, tests/run.sh, tests/lib.sh, tests/expected-failures.txt
tags: [windows, ci, github-actions, expected-failures, git-bash]
applies_when: running or changing the Windows CI job, or adding expected-failure rows from a Windows CI log
---

## What the first runs showed (PR 610, 2026-12-22)

- **The runner answers `docker info`.** It runs a Windows-container daemon, so
  `tests/run.sh` (the `MINGW*|MSYS*|CYGWIN*` branch near its line 91) sends the
  suite to `tests/docker.sh`, which fails pulling a Linux image (exit 125).
  The workflow sets `TEST_IN_DOCKER=0`.
- **Git for Windows' bash 5.3 reports `OSTYPE=cygwin`** (git 2.56.1.windows.2,
  `uname` still says `MINGW64_NT`). No `msys*` row of `tests/expected-failures.txt`
  matches it. The workflow sets `TEST_PLATFORM=msys-ci`. A dev host on that Git
  will hit the same thing.
- **The runner passes some failures the dev host has.** Its admin account can
  make symlinks, and `core.autocrlf false` avoids the CRLF notice mismatch. Those
  rows are `msys` (dev host only). Rows seen only on CI are `msys-ci`, so a dev
  host that passes them doesn't XPASS.
- **A message can carry a CR.** In `tests/test-unattended-scan.sh`, a rule id
  read from Python output keeps its trailing `\r`, so the FAIL message is
  `fixtures: <id>\r hits from ...`. The GitHub log shows that as a line break.
  A row built from the first log line never matches; use `<id>* hits ...`.
- Under `REQUIRE_ALL=1`, a skip fails the file through `finish` (tests/lib.sh
  `finish`), not through `_expected_failure`, so no row can list it. Windows
  skips symlink, `chmod 000`, PTY, signal and Docker checks, so the Windows job
  leaves `REQUIRE_ALL` unset. Linux still enforces it.
- The suite takes about 10 minutes on 4 vCPUs, so `timeout-minutes: 45` leaves
  room. Standard hosted runners are free on a public repository.
