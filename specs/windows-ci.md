---
implementation_paths:
  - .github/workflows/tests-windows.yml
  - tests/expected-failures.txt
  - tests/test-run-sh.sh
  - tests/test-docs-only-line.sh
---

# Spec: Windows CI

Issue: #130. Failures it records are diagnosed under #129; Windows suite speed is #179.

## Behavior

A second workflow, `tests-windows`, runs `bash tests/run.sh` on the standard
`windows-latest` runner under Git Bash with a native Python from
`actions/setup-python`, on every pull request and every push to `master`.
No path is ignored since #684: this repository declares no `Docs only:` line,
so the workflow carries no `paths-ignore` and a docs-only change runs here.
Linux CI (`tests.yml`) is unchanged. Known Windows
failures are rows of `tests/expected-failures.txt`, so the job is red only on
a failure the list does not name, or on a listed failure that now passes.

## Inputs

- The repository at the PR's merge ref (or the pushed `master` commit), checked
  out with `core.autocrlf false` and full history.
- `tests/expected-failures.txt`, selected with `TEST_PLATFORM=msys-ci`.

## Outputs

- One check, `test`, in the `tests-windows` workflow; not required.
- The tool versions in the job log, and the full suite log as the
  `windows-suite-log` artifact, kept 30 days whatever the outcome.

## Edge Cases

- The runner answers `docker info` (Windows containers), so `tests/run.sh`
  would move the run into a Linux container; `TEST_IN_DOCKER=0` keeps it native.
- Git for Windows' bash 5.3 reports `OSTYPE=cygwin`, which no row names;
  `TEST_PLATFORM=msys-ci` matches the `msys*` and `msys-ci` rows.
- A failure the dev host shows and the runner does not (its admin account can
  make symlinks, and LF checkouts avoid the CRLF notice mismatch) keeps an
  `msys` row, which matches the dev host only, instead of turning XPASS on CI.
  A failure seen on the runner and not yet confirmed on the dev host gets an
  `msys-ci` row, so it cannot turn XPASS on a dev host that passes it.
- Windows cannot run some checks (symlinks, `chmod 000`, a PTY, POSIX signals,
  Linux containers): they print SKIP, so `REQUIRE_ALL` is not set here; Linux
  CI still sets it.
- A newer push to the same PR cancels the running Windows job; a run is killed
  at 45 minutes, and each file at 900 s.

## Decisions

- D1: Its own workflow rather than a job in `tests.yml`, so a `paths-ignore`
  list can skip docs-only changes for Windows alone. The ignore list is
  AGENTS.md's `Docs only:` line, and `tests/test-run-sh.sh` keeps the two
  equal: either both name the same globs or neither names any. This
  repository declares none (#684), so nothing is skipped here; a project that
  declares a line gets the skip for exactly those globs.
- D2: Standard hosted runners are free on public repositories, so the job adds
  no Actions cost here; larger runners would be billed and are not used.
- D3: Not a required check until it is green on the baseline; making it
  required is a repository-settings change recorded on #130.
- D4: The first CI run's failures are recorded as they are, under #129, rather
  than diagnosed here: this change adds the coverage, #129 shrinks the list.

## Acceptance Criteria

- AC1: PRs and `master` pushes run the suite on Linux and Windows; the paths
  Windows ignores are exactly the globs AGENTS.md's `Docs only:` line declares,
  and none while it declares none (#684).
- AC2: Windows runs under Git Bash with a native Python; the tool versions and
  the full log are retained.
- AC3: No `continue-on-error`, no skipped test file; the Windows job is green
  with every failure it shows listed.
- AC4: The workflow's contract is pinned by `tests/test-run-sh.sh`.

## Implementation Paths

- `.github/workflows/tests-windows.yml` — the Windows job.
- `tests/expected-failures.txt` — the Windows CI rows: `msys*`, `msys` and `msys-ci`.
- `tests/test-run-sh.sh` — assertions on the workflow's contract.
- `tests/test-docs-only-line.sh` — the guard that no path a test reads is routed
  docs-only (#684), pinned against this repository's own `Docs only:` line.
