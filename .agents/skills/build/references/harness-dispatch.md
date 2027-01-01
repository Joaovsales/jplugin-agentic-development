# Harness dispatch notes for /build

Per-harness dispatch rules (Codex, Pi, Pi + OpenRouter) moved from `SKILL.md`, plus the Pi debugger-escalation rule
and the harness-neutral § *Blocked exit*. Claude Code dispatch and the Ceiling-tier rule stay in `SKILL.md`.

## Blocked exit

Every slice — built in the session or dispatched at Builder tier for the work or
a fix — carries this exit, on every harness. When the slice
cannot be done as specified (a contradictory acceptance criterion, a missing
dependency or credential, a surface that cannot hold the change), the agent
stops and returns one line; BLOCKED is an acceptable result:

```
[BLOCKED] <reason> | tried: <what was attempted> | needs: <what would unblock it>
```

It replaces the moves that fake a green slice: deleting or weakening a test,
mocking the thing under test, or editing outside the Surface. `/build` records
the line as `> Blocked:` under the slice heading and dispatches nothing more for
that slice; `slice.py ready` then names it `blocked:` and its dependents
`waits:` (`<this skill>/../slice/references/plan-block.md`).

## Codex: escalated fix (Model Routing)

On Codex, an escalated fix (`/build` § *When the evidence stops changing*) dispatches the
managed `debug-escalation` role: the `builder` role's agent file pins Builder and
would win over a spawn override. Resolve the parent tier before dispatch. For a
Builder-or-weaker parent, request the policy's Planner model and effort so the
escalated attempt runs on a stronger model than the one that stalled. Inherit
only when the parent is above Builder. Confirm the effective route is stronger
before retrying; if it is not, reset in place or through `/refresh` instead.

## Pi + OpenRouter routing (Model Routing)

On Pi, an escalated fix dispatches `worker` with a **per-run `model`**, e.g.
`subagent({ agent: "worker", model: "<planner provider/id>", task: … })`, with the
planner id from `<this skill>/../../references/model-routing.md` § *Rules*.
The agent is pinned in `agentOverrides`, and a per-run override is the strongest
precedence level, so it wins over the pin and is the only way to escalate —
`pi-subagents` has no fallback field. This is one of the two sanctioned exceptions to
§ *Pi Dispatch*'s "no per-call model params"; the other is a planner-floor review. If the per-run model does not resolve, ask the user rather than repeating the
attempt on the same model.

> **For Pi + OpenRouter users:** Session-level routing goes in `~/.pi/agent/presets.json` (see `PI_SETUP.md`). **Sub-agent** routing requires the `pi-subagents` extension (`pi install npm:pi-subagents`) — set `subagents.agentOverrides` in `~/.pi/agent/settings.json` (agent name → model). There is no fallback field: `fallbackModels` was removed and now throws inside `discoverAgents`, which disables every subagent rather than just that override. The workflow defines no agents of its own: it dispatches the extension's builtins by tier (`<this skill>/../../references/model-routing.md` § *Agents*). See `PI_SETUP.md` § Sub-Agent Routing.

### Pi Dispatch

- Requires the `pi-subagents` extension (`pi install npm:pi-subagents`). Each tier dispatches one of its builtins: `worker` for a delegated slice, `reviewer` for a Ceiling review and for a planner-floor one, `scout` for recon (`<this skill>/../../references/model-routing.md` § *Agents*).
- Dispatch with natural language or the `subagent` tool, naming the brief in the task — e.g. `subagent({ agent: "worker", task: "Read <brief path> first. Work type: frontend. …" })`.
- Do NOT pass per-call model params on Pi for routine routing — it comes from `subagents.agentOverrides` in `~/.pi/agent/settings.json`. The two exceptions are in `<this skill>/../../references/model-routing.md` § *Rules*: the escalated fix (§ *Pi + OpenRouter routing (Model Routing)*) and a planner-floor review, below. There is no fallback field to do it for you: `fallbackModels` was removed and now throws, disabling every subagent in the session.
- A planner-floor review dispatches `reviewer` with a fresh context: `subagent({ agent: "reviewer", context: "fresh", task: "Read <brief path> first. …" })`, where the brief is the job's own row in `<this skill>/../../references/model-routing.md` § *Agents* (`adversarial-review.md` for the adversarial review and the tie-break, the lens files for `/spec-review`), adding `model: "<planner provider/id>"` only when the session is below planner tier. `reviewer` has no shell, so when the work under review is a change, write its diff to a file outside the worktree (`"$(git rev-parse --path-format=absolute --git-dir)/review.diff"`, which each worktree has to itself) and name that path in the task. The tie-break reads the code its disputed findings cite.
- For 2+ independent tasks: ask for a parallel run ("run worker in parallel for slices A and B") and respect `globalConcurrencyLimit`.
- If the extension is not installed, Phase 1 runs inline in the main context (single-agent).

### Codex Dispatch

Use the managed `explorer` role for read-only code reconnaissance. Use the
managed `scout` role when an investigation needs MCP access, and instruct it
to read without editing. Named roles obtain their model, effort, and permissions
from `config/agent-policy.toml`; do not set a global Scout model default because
it can cap Ceiling roles. Dispatch a delegated slice to the `builder` role and a
review to `ceiling`, naming the brief in the prompt. For the adversarial review's
`ceiling-planner-floor` role, resolve the parent tier against its planner floor and
request the policy's planner model and effort only when the parent falls below that
floor.

### Antigravity Dispatch

Use the native clean-context tool when the current session exposes it. Otherwise run a fresh CLI process with all required settings carried as arguments, for example `agy --no-server -p "$PROMPT" --mode plan --model "$MODEL" --effort "$EFFORT"`. Verify the effective model and effort from the active session settings before launching; a child process does not inherit them. Resolve the requested tier floor against a verified capability mapping. If a setting or permission is unavailable, or the floor cannot be proved, stop with `BLOCKED`; never substitute a guessed alias or unsupported child flag.

## Coordinator-owned batches

When separate workers will ship PRs that must pass one combined full suite,
give them the same `JPLUGIN_BATCH_ID` in their launch environment. If the
harness supplies a separate shell for each command, include the assignment in
the worker prompt and pass it to the build and wrap-up mode checks. Collect
each draft PR number and its final head SHA, and have workers pause pushes
until you finish the shared check. Run the close command in
`<this skill>/../wrap-up-session/references/batch-close.md`. Its red-run procedure
narrows the combination by branch and sends the evidence to the worker.
