# Resuming a crashed slice

Read this when an open slice header's last `> Dispatched:` line has no `returned`
(`<this skill>/SKILL.md` § *Phase 1 — Slice Execution (TDD Loop)*). A build that finds no such line never opens it.

**Resuming a crashed slice.** An open header (`[ ]`) whose last `> Dispatched:` line has no
`returned` was in flight when a session ended. Before starting it again, gather what landed:
`git diff --quiet <gate base> <new snapshot> -- . ':(exclude)tasks/'`, where the new snapshot is
a fresh `gate-integrity.py --snapshot` (`tasks/` holds this very line, so it always differs), plus
`git status --short` and the worktree its line names. No source change and no leftover worktree
mean nothing landed: read the slice's `> Tried:` lines, then start attempt `<k+1>` with a strategy none of them
names (resilience Rule 3); `Dispatched` lines record dispatches, not attempts. Anything
else means work landed: read it, run Slice Close's checks on it and finish from there instead of
redoing it. Before a push, PR or comment, re-read GitHub for one this run already made, and
before an issue upsert or claim, `/task-registry show <task-id>` (resilience Rule 6).
