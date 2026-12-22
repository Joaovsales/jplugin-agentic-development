# Parallel dispatch in /build

Read this when `slice.py ready` names two or more disjoint slices, or when building
a slice in the main session would crowd out the context the rest of the build needs
(`<this skill>/SKILL.md` § *Who implements a slice*). A build that meets neither
condition never opens it.

## Parallel Dispatch Assessment

Disjoint slices dispatch in parallel: multiple Agent tool calls in one message, each with its tier's model
(`<this skill>/../../references/model-routing.md` § *Tiers*). On Pi and Codex, see `<this skill>/references/harness-dispatch.md`
§ *Pi Dispatch* and § *Codex Dispatch*.

**If 2+ ready slices are disjoint**:
1. Dispatch one sub-agent per slice, passing
   `isolation: "worktree"` on each `Agent` call **when the slice writes files**.
   Independence assessed at plan time is a prediction; worktree isolation makes
   it structurally true, so a mis-grouping surfaces as a merge conflict you can
   see rather than two agents silently overwriting each other.
2. Before dispatching, give every sub-agent an explicit "stop and write partial
   work" escape hatch, and arm a stall monitor. A hung agent
   returns nothing, so null-check fallbacks never fire and the batch never finishes.
   See `<this skill>/../../references/subagent-resilience.md`.
3. Take each result as it lands. When one fails in a way that makes the others' work moot (the
   spec or a shared assumption is wrong, the base is broken, `GATE_TAMPERED`), stop the rest of
   the batch (`TaskStop` on Claude Code) before any cleanup. Leave their headers `[ ]` and give
   each `> Blocked: moot — slice <n> <reason> | tried: attempt <k>, stopped | needs: <the fix>`,
   so `ready` does not dispatch them again on the same wrong premise. A failure local to its own
   slice lets the others finish (resilience Rule 2). Check for file conflicts once every agent
   has returned or stopped.
4. Run the affected-test command **centrally, once** — never instruct the sub-agents to
   run it themselves. Fanning verification out to every agent multiplies context
   for no added signal and is a known way to lose a whole fleet to autocompact
   thrashing. Isolate the *edits*, centralise the *verification*.

A delegated slice runs at Builder tier. Its prompt names `<this skill>/references/delegated-slice.md` as the brief
to read first and the work type: `backend` (API, database, auth, business logic, or cross-cutting), `frontend`
(UI components, styling, client state) or `debug`.

## Delegation prompt must include

(a delegated slice only)

- The slice's Delivers (§ Build Order) and the acceptance criteria its row
  lists, copied from the spec
- The relevant spec section from `specs/`
- Paths to related source files
- The slice's `Test first` cell from § Build Order (`—` or absent: none marked) and the instruction: "Every acceptance criterion needs a test that passes when you return; you choose whether the test or the code comes first. Run the criteria the slice's `Test first` cell lists through `/tdd`: failing test first, then minimal implementation, then refactor"
- The slice's Surface from § Build Order, with the rule: edit only inside
  it; a file you must touch outside it is reported as
  `[SURFACE] +<path> | reason: <one sentence>` and the work continues
- The `> Handover:` blockquote (every `>` line) of each slice this one is blocked by, verbatim
- For frontend implementation: the context in
  `<this skill>/references/design-stack-gates.md` § *Delegation context*
- The escape hatch from `<this skill>/../../references/subagent-resilience.md` Rule
  1, and the instruction to list unfinished acceptance criteria under
  `## Not finished`
- The blocked exit, `<this skill>/references/harness-dispatch.md` § *Blocked exit*:
  `[BLOCKED] <reason> | tried: <…> | needs: <…>` — BLOCKED is an acceptable result; a deleted or weakened test is not

## Role-based context injection

From `tasks/project-context.md`, if it exists:

| Work type | Sections to include |
|-------|---------------------|
| `backend` | `[ARCHITECTURE]` + `[PROTECTION]` + relevant functional requirements |
| `frontend` | `[ARCHITECTURE]` + `[PROTECTION]` + relevant requirements |
| `debug` | Failing test + relevant code only |

Do not pass the full project-context to every agent — extract only relevant sections. For bulk artifacts (logs, long
command output), follow `AGENTS.md` § *Large-Artifact Handoff* — truncate-with-pointer, never inline.

## Sub-Agent Failure (hangs, silent stops, compaction conflicts)

A sub-agent that **hangs** returns nothing, so no null-check fallback fires and a parallel phase stalls (`<this skill>/../../references/subagent-resilience.md`
§ *The failure that matters: a hang is not an error*, § *Conflicts with compaction and compression layers*). Before any dispatch, apply its § *Dispatch checklist*.
