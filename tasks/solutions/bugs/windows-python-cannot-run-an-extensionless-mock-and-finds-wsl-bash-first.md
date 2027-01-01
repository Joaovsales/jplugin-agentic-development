---
title: Windows Python cannot run an extensionless mock and finds WSL bash first
date: 2026-12-23
problem_type: test-failure
module: tests/lib.sh (exe_shim, gh_mock, native_path, arg_path); scripts that spawn bash or a mock
tags: [windows, git-bash, msys, subprocess, ci]
symptoms: "On the windows-latest runner about 1,300 expected-failure rows (msys-ci) hid real failures: mocked gh calls reached the real gh.exe, `bash` calls ran WSL, zoneinfo lookups failed, and paths compared unequal"
root_cause: "Native Windows Python spawns with CreateProcess: it cannot execute an extensionless script on PATH, and it searches System32 (WSL's bash.exe) before PATH. Python has no tzdata on Windows. The runner's TEMP is the 8.3 form RUNNER~1 on drive C: while the checkout is on D:. MSYS converts argv and env paths for native programs but never paths a test writes into a file. Text-mode stdout writes CR LF. Git Bash's `cat > x` opens x.exe when x is missing."
resolution: "tests/lib.sh `exe_shim` writes a pip distlib launcher `<script>.exe` beside a mock (`gh_mock` wraps the gh fixture); scripts call `shutil.which('bash')`; CI installs tzdata and sets TMP/TEMP to runner.temp; tests write `native_path` (cygpath -m) into files and compare argv with `arg_path` (cygpath -w); readers strip CR. msys-ci rows went from 1,328 to 22 (PR 657, #129)"
---

**Status**: fixed — 2026-12-23 (#129)

To see what an expected-failure list hides, run the suite once with
`TEST_EXPECTED_FAILURES=/nonexistent` on the runner (a temporary
push-triggered workflow works), then keep only the rows a FAIL in that log
still matches. A mock a native program must run needs `exe_shim`; rewriting a
shimmed mock with `cat >` needs `rm -f <mock>.exe` first, or the rewrite lands
in the launcher. `os.path.relpath` raises ValueError across drives, so code
that relativises a temp path needs a fallback (plan_page `source_href` links
the file URI).

Related: git-show-ref-colon-path-is-rewritten-by-msys-in-git-bash-hooks.md,
design-stack-setup-cannot-launch-npx-on-windows.md.

The native Antigravity tests repeated these integration failures in PR #703.
The follow-up uses `exe_shim` for validator and graphify stubs, `native_path`
for event JSON, `TEST_PYTHON` for interpreter selection and `USERPROFILE`
for isolated native Windows homes. The adapter resolves Bash through PATH
(`antigravity/antigravity.py:117`) and uses a slash-form runtime root for shell
consumers. Fixture pin writes use bytes so Windows newline translation cannot
change ownership hashes. Prerequisite checks inject executable discovery instead
of relying on POSIX executable symlinks or copied binaries with missing DLLs.
