# Run the Codex and Pi harness walkthroughs for the plugin install

<!-- task-registry:begin -->
<!-- Managed by /task-registry. Edit the fields, not the markers. -->
task-id: spec-reconciliation.specs-plugin-resolved-payload-md
kind: task
spec: specs/plugin-resolved-payload.md
<!-- task-registry:end -->

- status: open
- updated: 2026-12-11

## Summary

AC3 of specs/plugin-resolved-payload.md: run /build, /quality-gate and /wrap-up-session from ~/.agents after install-codex.sh on Codex and on Pi, and record the walkthrough in tasks/e2e-log.md.

## Acceptance Criteria

- [ ] Codex runs the three skills from ~/.agents in a fixture with no .agents/, recorded in tasks/e2e-log.md
- [ ] Pi runs the three skills from ~/.agents in the same fixture, recorded in tasks/e2e-log.md
