## Session Summary — [2026-12-15] [e719d2b..37c9736]

Completed:
- Audit findings 1, 2, 3, 5, 7 and 9: parallel suite by default, Docker on Windows, one-lock cached-suite; gate rounds; "wrap up" naming; docs-only light path; /memory-maintain off session start; stale todo rows closed; one re-read in task-registry select.

Pending:
- Protect tests/docker.sh once it is on master (a protected path new in the same change reads as GATE_TAMPERED).
- Decide whether Windows-only test branches need a native Windows run, since Docker moves the suite to Linux and CI is ubuntu-only.

Carry-forward:
- Spec decision 14 in specs/fewer-full-suite-runs.md is marked assumed until the owner confirms it.
