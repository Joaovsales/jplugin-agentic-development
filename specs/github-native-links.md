---
implementation_paths:
  - .agents/skills/task-registry/scripts/registry/providers/**
  - .agents/skills/task-registry/scripts/registry/config.py
  - .agents/skills/task-registry/scripts/task-registry.py
  - .agents/skills/task-registry/SKILL.md
  - .agents/skills/task-registry/templates/task-tracking.md
  - .agents/skills/wrap-up-session/references/routines.md
  - tests/fixtures/task-registry/gh
  - tests/test-task-registry-providers.sh
  - tests/test-task-registry-regressions-github.sh
  - tests/test-routine-selectors.sh
  - tests/test-routines-contract.sh
  - tests/test-task-registry-config.sh
---

# Spec: Read GitHub's native sub-issues and blocked-by links

> Origin: #97, #329

## Summary

GitHub issues now carry a native parent (sub-issues) and native blocked-by
links, and the REST issue object reports both: `parent_issue_url` and
`issue_dependencies_summary` on every issue in the listing. The GitHub provider
reads them, so a parent or a blocker a person set in GitHub's UI is the one the
registry reports and the routines honor. `link_parent` makes a real sub-issue,
for the caller the tracker-owned index plan (#550) adds; `add_dependency`, which
nothing calls, is deleted.

## Behavior

- **Parent.** An issue whose REST record names a `parent_issue_url` in this
  repository gets `parent: #<n>`. The native parent wins over a `parent:`
  metadata line; with no native parent the metadata line still counts.
- **Blockers.** When an issue's `issue_dependencies_summary` counts any
  blocker, the provider lists `issues/<n>/dependencies/blocked_by` and adds each
  **open** blocker to `depends_on` after the metadata entries: `#<m>` for one in
  this repository, its issue URL for one elsewhere. A closed blocker is left
  out, since it blocks nothing. An issue with no counted blocker costs no extra
  call.
- **Routines.** Nothing in the selector changes: a native blocker reaches the
  same `depends_on` the `depends-on:` metadata fills, so every routine already
  skips an issue with an open native blocker and names it (`blocked: #93 by
  #83`). An issue with a native blocker no longer counts as having only prose
  dependencies.
- **`show`.** `parent:` and `blocked-by:` print the native links.
- **Degradation.** A REST record without the two fields (an older GitHub
  Enterprise Server) reads metadata only, and the run notes once that native
  parent and blocker links were unavailable. A blocker list that cannot be read
  fails the read loudly; it is never taken as "no blockers".
- **Updates keep link metadata as written.** A body update writes the
  `parent:` and `depends-on:` lines the body already holds, never the native
  links a read added, so no native link is copied into metadata.
- **`link_parent` on GitHub.** It reads the child's REST `id` and posts it to
  `issues/<parent>/sub_issues`, returning `native=True`; a child already under
  that parent costs no write. A GitHub without sub-issues (404) gets a
  `parent:` metadata line instead, returned as `native=False` with a note. Any
  other refusal raises, so a child that already has another parent is left
  for a person.
- **Removed.** `add_dependency` (no caller), the `native_hierarchy` and
  `native_dependencies` capability flags, and the unread
  `dependency_strategy` config key. People set blockers in GitHub.

## Inputs

- REST issue objects from the existing listing and single-issue reads.
- `GET repos/<owner>/<repo>/issues/<n>/dependencies/blocked_by`, paged at 100.
- `POST repos/<owner>/<repo>/issues/<parent>/sub_issues` with `{"sub_issue_id": <child id>}`.

## Outputs

- `Task.parent` and `Task.depends_on` filled from native links.
- `doctor`'s `capabilities:` line without the two removed flags.

## Edge Cases

- Blocker in another repository: recorded as its issue URL. The selector holds
  the issue as `unresolvable`, which is the honest answer: this listing cannot
  see the blocker's tracker.
- More than 300 blockers: refused as an incomplete read, like a long timeline.
- A `depends-on:` metadata entry and a native link naming the same issue: both
  stay; each resolves to the same task.
- A leftover `dependency_strategy = …` line in an existing config: ignored like
  any other unknown key.

## Decisions

| id | Decision | Status |
|----|----------|--------|
| D1 | Read native links from the fields the REST listing already returns, not from a capability probe: a field present is the probe. | settled |
| D2 | Only open native blockers enter `depends_on`; a closed one blocks nothing. | settled |
| D3 | Keep `link_parent` and make it native on GitHub: the #550 plan calls it to file a deferral as a sub-issue of the feature issue. `/slice` gets no caller, since slices are not issues. Delete `add_dependency`, which nothing calls. | settled |
| D4 | Remove the `native_hierarchy` / `native_dependencies` flags and `dependency_strategy`: nothing reads them; each `LinkResult` already says whether its link is native. | settled |
| D5 | Metadata `parent:` and `depends-on:` stay readable on both providers; existing issues keep working. | settled |

## Acceptance Criteria

1. An issue with a native parent in this repository reads `parent: #<n>`, overriding a metadata `parent:`.
2. An issue whose summary counts blockers lists them; open ones join `depends_on` as `#<m>` (or the issue URL when in another repository), closed ones do not.
3. An issue with no counted blocker makes no `dependencies/blocked_by` call.
4. `select` holds an issue with an open native blocker and names the blocker; it selects the issue once the blocker is closed.
5. A REST record without the native fields reads metadata only and notes the degradation once.
6. `add_dependency`, the two capability flags and `dependency_strategy` are gone from code, template and tests; `tests/test-task-registry-*.sh` pass.
7. The routine contract no longer says the GitHub provider cannot supply `blockedBy`; `build` stays deferred on #98 alone.
8. GitHub `link_parent` posts the child's integer id to the parent's `sub_issues` and returns native; a child already linked costs no write; a 404 stores `parent:` metadata and returns inferred; any other refusal raises and writes nothing.
9. A body update never writes a native link into the metadata block.

## Build Order

Sizing: 2 slices. Ceiling: per `slice/references/sizing.md`. Over: none.

| # | Slice | Delivers | Surface | Blocked by | ACs | Test first | Verify | Size |
|---|-------|----------|---------|------------|-----|------------|--------|------|
| 1 | read-native-links | GitHub provider reads native parent and open blockers | `.agents/skills/task-registry/scripts/registry/providers/github.py`, `tests/fixtures/task-registry/gh`, `tests/test-task-registry-regressions-github.sh`, `tests/test-routine-selectors.sh` | — | 1, 2, 3, 4, 5, 9 | — | `bash tests/test-task-registry-regressions-github.sh && bash tests/test-routine-selectors.sh` | 4 files · 1 system · 5 ACs |
| 2 | drop-link-writes | `link_parent` makes native sub-issues; `add_dependency`, flags and the unread config key removed; docs updated | `.agents/skills/task-registry/scripts/registry/providers/**`, `.agents/skills/task-registry/scripts/registry/config.py`, `.agents/skills/task-registry/scripts/task-registry.py`, `.agents/skills/task-registry/SKILL.md`, `.agents/skills/task-registry/templates/task-tracking.md`, `.agents/skills/wrap-up-session/references/routines.md`, `tests/test-task-registry-providers.sh`, `tests/test-task-registry-regressions-github.sh`, `tests/test-routines-contract.sh`, `tests/test-task-registry-config.sh` | 1 | 6, 7, 8 | — | `bash tests/affected.sh --run origin/master` | 12 files · 1 system · 2 ACs |
