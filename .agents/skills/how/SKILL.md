---
name: how
description: "Use for \"how does X work\", code walkthroughs before changing something, and placement / ownership / layering questions (\"where should this live\", \"which package owns this\", \"is this the right layer\"). Explains subsystem architecture, runtime flow, onboarding mental models. Use why for motivation."
disable-model-invocation: false
harness: universal
---

# How

Explore the codebase to answer "how does X work?" questions.

If the scope is ambiguous, state your interpretation and explore. The user can redirect.

## 1. Explain

Spawn one read-only sub-agent that explores and explains in one pass. It runs at Ceiling tier (`<this skill>/../../references/model-routing.md`): the `general-purpose` agent on Claude Code, and pass no `model`. On Codex, spawn the managed `code-reviewer` role as the Ceiling explainer. On Pi, never pass per-call model params for routine routing; `subagents.agentOverrides` resolves them (exceptions: `<this skill>/../../references/model-routing.md` § *Rules*). Give it the user's question and this brief:

> You are writing an architectural explanation for a senior engineer. Explore the codebase and write an explanation that a senior engineer unfamiliar with this area could read and walk away with a solid mental model. They should understand the architecture well enough to start working in it confidently. You have read-only access to the codebase.

## 2. Present

Present the subagent's output. Light edits for clarity or context from the conversation are fine. Do not substantially rewrite it.

## Output Format

End every answer with one line offering a diagram of the flow just explained — `/diagram <the subsystem or flow>` — and render nothing until the user says yes. The explanation itself carries no Mermaid or ASCII diagram; the standalone diagram is `/diagram`'s job.

## Provenance

Adapted from pstack's `how` skill — `pstack/skills/how/SKILL.md` in `cursor/plugins`,
revision `8b41f6814e682e6c9614ab8537724a0dc72bdc3a`. It changes only what this harness needs: the model-routing
tier replaces upstream's Cursor subagent settings,
`disable-model-invocation` is `false` so `/go`'s investigate lane can run it,
and every answer ends with the one-line diagram offer (specs/diagram-skill.md
D18). The upstream MIT notice is bundled as `LICENSE.pstack`; repository-level
provenance is in `THIRD_PARTY_NOTICES.md`.
