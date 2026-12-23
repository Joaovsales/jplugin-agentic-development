---
name: refresh
description: "Snapshot working state to disk and continue in a fresh context rebuilt from it. Use when the work continues but the context must be recycled ('this conversation is getting too long', 'you are losing track', 'start clean and keep going', 'context is full'), or when a /build fix has stalled and the reset wants a fresh context. /checkpoint saves and stops instead."
disable-model-invocation: false
---

# /refresh — Context Reset

Formalizes the full-context-reset pattern for long-running work: when the context
window is filling and compaction alone is not enough, snapshot all working state
to disk and rebuild from a clean slate. A reset costs one handoff artifact but
buys a fresh, focused context.

> **Backstop, not routine.** Capable models rarely need a manual reset — Claude
> Code's native auto-compact (~75% utilisation) plus the `PreCompact` flush hook
> cover most cases. Reach for `/refresh` on genuinely long builds, or when
> a `/build` fix has stalled and its one reset is a fresh context (`/build` § *When the evidence stops changing*).

## Steps

### 1. Snapshot working state

Run the shared flush to write the current snapshot to `tasks/checkpoint.md`:

```bash
bash <this skill>/../../hooks/pre-compact.sh </dev/null
```

This captures the git branch, working-tree status, in-progress (`[~]`) and
pending (`[ ]`) tasks, and the active spec — the same artifact the `PreCompact`
hook writes automatically. Verify the file exists before continuing.

### 2. Confirm durable state

A reset loses chat history, never disk. Before resetting, confirm everything
needed to resume lives on disk:
- `tasks/checkpoint.md` — just written (state + how-to-resume)
- `tasks/plans/<feature>.md` — the plan, with completion marks; the task index is read as the tracker doc's § *Reading work* says
- `tasks/solutions/` — typed learnings (grep frontmatter, load only what's relevant)
- `specs/<feature>.md` — the contract

If an instruction from the person exists only in chat, write it now as an `> Owner:`
line (`<this skill>/../../references/asking-the-person.md`), so the fresh context obeys
it instead of asking again. Only a question still unanswered goes under the
checkpoint's Open Questions / Blockers.

### 3. Hand off to a fresh context

Emit the minimal resume instruction, then start a clean context:

```
🔄 CONTEXT RESET — resume from disk
1. Read tasks/checkpoint.md (state + how-to-resume)
2. Read the active plan file; continue from its first [~] (else [ ]) item, then the open work the tracker doc's § *Reading work* lists
3. Grep tasks/solutions/ frontmatter for learnings relevant to the active task
4. Obey the plan's and the checkpoint's `> Owner:` lines; do not ask them again
Do NOT replay prior work — the checkpoint is the source of truth.
```

In Claude Code, run `/clear` (hard reset) or `/compact` (softer) once the
snapshot is on disk. The SessionStart hook detects `source=compact` and prints a
"RESUMING AFTER COMPACTION" pointer to the checkpoint.

### 4. Confirm

Reply: "Context reset — state snapshotted to `tasks/checkpoint.md`. Resume from disk."
