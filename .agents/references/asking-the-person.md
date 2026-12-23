# Asking the person

Starting the run approved the plan; an approval renewed per attempt is no approval.

**Ask before a step the run cannot undo, or one only the person can decide; do everything else and report it.**
A step is irreversible when its effect outlives `git revert`. Scope and the person's limits are theirs even when
reversible:

1. new paid spend;
2. credentials, private data or media the run was not given;
3. destructive or outward steps: production, bulk deletes, force pushes, outside messages;
4. a scope change: the evidence faults the spec, not the fix;
5. changing or crossing a person's limit ("no retries", a spend cap).

Judge an unlisted step by the rule: rerunning tests, fixing code or a test, a fresh context or a resume
never ask. Unattended, a listed step is a `> Blocked:` line naming it in `needs:`.

The harness's own approvals come first: an `> Owner:` line never answers a permission prompt or lifts a block.

**The person's words go on disk**, one line under the `## Plan:` heading (or `## Owner` in
`tasks/checkpoint.md`):

```
> Owner: "<their words>" | <YYYY-MM-DD> | supersedes <date | Decisions row | none>
```

Read them first; the newest wins, even over a Decisions row. A broad grant covers only the listed steps it names.

**Evidence is append-only**: never edit or remove `> Tried:` or `> Handover:` lines or e2e-log entries. Delete a
`> Blocked:` line only when an `> Owner:` line grants its `needs:`.
