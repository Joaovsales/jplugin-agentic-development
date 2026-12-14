## Session Summary — [2026-12-14] [edac03e..58c7ff3]
- Completed: #548 (closes #375) — the nine agent personas removed; skills dispatch a general agent at a tier whose prompt names a brief (model-routing.md § Agents); Codex renders tier roles, Pi uses the pi-subagents builtins per tier; install.sh and the Codex renderer name retired copies; the session-viz and factory-board mods read the brief and description instead of persona names. Two fresh-context quality-gate passes, findings applied; receipt GO.
- Pending: none.
- Carry-forward: the Codex `reviewer` role is the Reviewer tier while Pi's `reviewer` builtin carries Ceiling (a naming nitpick left for the owner). Codex and Pi dispatch were checked by static tests only. Rebase onto the contradictions PR (#564) when it opens.
