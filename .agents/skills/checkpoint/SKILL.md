---
name: checkpoint
description: Snapshot current session progress to tasks/checkpoint.md for handoff or pause.
disable-model-invocation: false
harness: universal
---

# /checkpoint — Session Checkpoint

Save a snapshot of current progress for handoff, pause, or context compaction.

## Steps

### 1. Gather Current State

Run these to understand where things stand:
```bash
git status
git diff --stat
git log --oneline -5
```

Read the task index (the tracker doc's § *Reading work*) and the active plan file (`python3 <this skill>/../slice/scripts/slice.py active`
prints its path, or nothing when no plan is open; exit 2 names a refusal, such as tied open plans,
which the checkpoint records as the refusal, never as no plan) to enumerate completed vs. remaining items.

### 2. Write Checkpoint

Create or overwrite `tasks/checkpoint.md`, keeping the `## Owner` section of the file it replaces unless that file names another branch:

```markdown
# Checkpoint — [YYYY-MM-DD HH:MM]

## Overall Status
- Branch: [git branch --show-current]
- Completed tasks: [X of Y]
- Blockers: [none / describe]

## Completed This Session
- [x] [task description]
- [x] [task description]

## Remaining Tasks
- [ ] [task description]
- [ ] [task description]

## Open Questions / Blockers
- [A question still unanswered, or a blocker]

## Files Modified
[paste git diff --stat output here]

## How to Resume
1. Read this file and the active plan file, then read open work as the tracker doc's § *Reading work* says
2. Grep `tasks/solutions/` frontmatter for learnings relevant to the active task
3. Continue from the active plan file's first open item, then the first open task § *Reading work* lists
4. Obey the plan's `> Owner:` lines and the `## Owner` section; do not ask them again
```

An instruction from the person that exists only in chat is written as an `> Owner:` line, under the active plan's
`## Plan:` heading or, with no plan, under a `## Owner` section here
(`<this skill>/../../references/asking-the-person.md`); Open Questions holds only what is still unanswered.

Commit it without asking, so it travels with the branch's next push:

```bash
git add tasks/checkpoint.md tasks/plans/ && git commit -m "checkpoint: [brief description of progress]" -- tasks/checkpoint.md tasks/plans/
```

### 3. Confirm

Reply: "Checkpoint saved to `tasks/checkpoint.md`."
