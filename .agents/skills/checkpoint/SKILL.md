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

Create or overwrite `tasks/checkpoint.md`:

```markdown
# Checkpoint — [YYYY-MM-DD HH:MM]

## Overall Status
- Completed tasks: [X of Y]
- Blockers: [none / describe]

## Completed This Session
- [x] [task description]
- [x] [task description]

## Remaining Tasks
- [ ] [task description]
- [ ] [task description]

## Open Questions / Blockers
- [Any question or blocker that needs resolution]

## Files Modified
[paste git diff --stat output here]

## How to Resume
1. Read this file and the active plan file, then read open work as the tracker doc's § *Reading work* says
2. Grep `tasks/solutions/` frontmatter for learnings relevant to the active task
3. Continue from the active plan file's first open item, then the first open task § *Reading work* lists
```

### 3. Optional — Commit the Checkpoint

Ask the user: "Commit the checkpoint now? (y/n)"

If yes:
```bash
git add tasks/checkpoint.md tasks/plans/
git commit -m "checkpoint: [brief description of progress]"
```

### 4. Confirm

Reply: "Checkpoint saved to `tasks/checkpoint.md`."
