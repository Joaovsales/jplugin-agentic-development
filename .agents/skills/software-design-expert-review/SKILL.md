---
name: software-design-expert-review
description: Run a focused APOSD design review on recently changed files. Scans for the 10 red flags from 'A Philosophy of Software Design' plus Error Design (R11), emits four-axis findings (severity, confidence, autofix_class, owner), and produces a GO / HOLD / STOP verdict. A standalone design review; /quality-gate's design lens holds the same red-flag catalogue.
compatibility: >
  Requires a git repository. Works with any language. No external dependencies.
  When invoked manually: scopes to uncommitted / recently touched files by default.
  Supports --file and --scope flags for narrowing.
---

# /software-design-expert-review — APOSD Design Quality Gate

Run a focused structural review based on *A Philosophy of Software Design* by John Ousterhout. This skill is **not** a general code review — it hunts specifically for depth, abstraction, coupling, and hidden-complexity red flags.

**When to run:**
- Manually: `/skill:software-design-expert-review` after you want a design-only sanity check (`/quality-gate`'s design lens
  reads the same catalogue inside the post-build gate)
- After refactors: when you've restructured modules and want to verify you didn't create shallow abstractions

**How to run:**
```
/skill:software-design-expert-review              # Review all changed files in current branch
/skill:software-design-expert-review --file path  # Scope to one file
/skill:software-design-expert-review --scope auth # Scope to functional area (grep + diff)
/skill:software-design-expert-review --scope tree # Every source file, not a diff (the `architect` sweep)
```

`--scope tree` reviews the codebase as it stands rather than a change: every
source file, excluding tests and vendored paths, batched by directory. It is
what `/sweep --routine architect` runs; there the boundary item is
`no diff — tree review`, every finding is a candidate for a `tech-debt` task,
and the reviewer is told so.

---

## Phase 1 — Gather Evidence

1. Determine changed files:
   - If `--file` provided: use that file only.
   - If `--scope tree`: `git ls-files` minus test paths (`test`, `tests`, `spec`,
     `__tests__`, `*_test.*`, `*.test.*`) and vendored paths (`vendor`,
     `node_modules`, `third_party`, anything gitignored), grouped by directory
     into batches.
   - If any other `--scope` provided: `git diff --name-only <base>..HEAD | grep -i <scope>`.
   - Default: `git diff --name-only <base>..HEAD`.
2. For each file, capture approximate size and nature (new / modified / deleted).
3. Note any new file with **no public interface tests** — flag as `SHOULD-FIX` immediately.

**Base branch detection** (same rules as `/wrap-up-session`):
- `main` → `master` → `develop` → `git merge-base HEAD origin/HEAD`
- Store as `<base-branch>` for all subsequent steps.

---

## Phase 2 — Dispatch APOSD Reviewer Agent

For each changed file (or grouped batch if <5 files), dispatch the `software-design-expert-review` agent (Ceiling tier — pass no `model` at all, so it inherits the session model; see `<this skill>/../../references/model-routing.md`) in a single tool call. Pass the seven items in `<this skill>/../../references/review-dispatch-contract.md`, which for this gate means:
- The git diff for the file(s)
- Absolute paths of the files
- Every spec relevant to this session: each one's path and its acceptance criteria
  verbatim, or `no spec — <reason>`
- The `tasks/todo.md` entries closed this run
- The `[AMBIGUITY]` lines and any `TODO(shortcut):` markers in these files, or `deferrals: none` — an accepted trade-off is not a red flag, and R1–R11 have no way to tell the difference from the diff alone; the cases where a marker is itself the finding are `<this skill>/../../references/finding-model.md` § *Deferrals*
- The boundary: review issues **introduced** by this diff; pre-existing structure inside a changed file is out of scope
- The instruction: "Review ONLY these changed files. Emit every finding in the canonical four-axis format `[SEVERITY | confidence | autofix_class | owner] file:line — description`, with an `evidence:` line quoting the motivating source line for any finding at anchor `75` or `100`, and a `failure:` line on every finding naming the change or read the defect makes harder. Open with `Load assumed:` per `<this skill>/../../references/finding-model.md` § *Expected load*."

**Item 7 is read, not remembered.** Before dispatching, resolve `finding-model.md` in
order — the project's `.agents/references/`, then `${CLAUDE_PLUGIN_ROOT}/.agents/references/`
on Claude Code (the skill body and the reference then come from the same plugin version),
then `~/.agents/references/` on Pi and Codex — and paste its § *Emission format* into the
prompt verbatim. When all three are missing, stop before dispatch:
`review dispatch refused: finding-model.md not found in .agents/references/, ${CLAUDE_PLUGIN_ROOT}/.agents/references/, ~/.agents/references/ — run /sync`. Never dispatch a reviewer with no output format.

Withhold conclusions — no prior findings, no builder rationale: a reviewer handed
an opinion returns it as an echo.

Do **not** ask the agent for the old single-axis `[MUST-FIX]`-only format. The
persona emits four axes; an instruction to strip them here silently discards the
`confidence` this gate needs, and every finding then degrades to anchor `50`.

### Inline fallback

When dispatch is unavailable — a routine prompt with no sub-agent capability, or
a harness that cannot spawn the reviewer — run the review **inline** in this
context over the same batches, with the same seven items in hand, and report it
as `inline — <reason>` in the *Review dispatch* line. Findings are still emitted
and still gated exactly as dispatched ones are.

### Agent Failure Handling
- If the agent errors or returns unparseable output: log the failure, label review status `degraded`, and proceed to Phase 3 with a warning.
- If the agent returns findings with no `confidence`, treat each as `50` /
  `autofix_class: manual` per `<this skill>/../../references/finding-model.md` — reported, never
  discarded. Do not re-dispatch to chase the format.

---

## Phase 3 — Severity Reconciliation

Parse agent output. Every finding must have:
- **`severity`**: `MUST-FIX`, `SHOULD-FIX`, or `NITPICK`
- **`confidence`**: `50`, `75`, or `100`
- **`autofix_class`**: `gated_auto`, `manual`, or `advisory`
- **`owner`**: `agent`, `human`, or `release`
- **Location**: `file:line`
- **Red Flag ID**: `R1`–`R11`
- **Impact**: one sentence
- **`evidence`**: the verbatim motivating line, required at `confidence` `75` or
  `100`. Missing evidence **demotes** the finding to `50`; it is never dropped.

Deduplicate identical findings (same file:line + same root cause):

- Keep the **highest** `severity`.
- Take the **more conservative** `autofix_class` (`advisory` > `manual` >
  `gated_auto`). Synthesis never widens.
- Keep the anchor the best `evidence` earns. Two batches naming the same
  `file:line` merge into one finding; agreement promotes nothing
  (`<this skill>/../../references/finding-model.md` § *Resolving an anchor-75 finding*).

---

## Phase 4 — Verdict & Gate Logic

The verdict counts **confirmed** findings — `confidence >= 75`, which by the
evidence gate means a quoted `file:line` proves them:

```
🟢 GO   — Zero confirmed MUST-FIX and SHOULD-FIX, or only NITPICKs.
🟡 HOLD — No confirmed MUST-FIX, but >0 and ≤3 confirmed SHOULD-FIX. Log as design debt and proceed.
🔴 STOP — Any confirmed MUST-FIX, or >3 confirmed SHOULD-FIX.
```

**A `MUST-FIX` at `confidence` `50` does not STOP.** Read the sites the
red flag depends on and resolve the anchor first:

- Evidence found → it is `75`+, counts as confirmed, and STOP applies.
- Refuted → drop it, and say so in the findings table.
- Cannot be resolved in this pass → log it as design debt and verdict `HOLD`.

An unproven structural claim halting work is the failure mode this split
exists to prevent: R1 Repetition inferred from shape rather than read across all
sites, or R9 Shallow Module judged without reading the callers, is exactly the
finding most likely to be wrong and most expensive to obey. Never raise an anchor
to force a STOP, and never lower one to avoid it.

**STOP behavior:** print the findings table and stop. The user decides whether to fix or proceed.

**HOLD behavior:**
- Print all SHOULD-FIX items under a `Design Debt:` section.
- Proceed to the next phase. No user prompt for ≤3 SHOULD-FIX.

---

## Output Format

When invoked manually, produce:

```markdown
# APOSD Design Review — <scope>

## Evidence
| File | Δ | Nature |
|------|---|--------|

## Findings
| # | Severity | Conf | Autofix | Owner | Flag | Location | Evidence | Impact | Suggestion |
|---|----------|------|---------|-------|------|----------|----------|--------|------------|

## Verdict
🟢 GO / 🟡 HOLD / 🔴 STOP

Review dispatch: [N batches dispatched / inline — <reason>]
Unconfirmed (anchor 50, excluded from the verdict): [N — list, or none]

## Design Debt (if HOLD or acknowledged STOP)
| File:Line | Flag | Conf | Issue |
|-----------|------|------|-------|
```

End with the count line:
```
APOSD GATE: [PASS / HOLD / STOP]
Confirmed (75+): [N MUST-FIX, N SHOULD-FIX, N NITPICK]
Unconfirmed (50): [N — reported, not gated]
```

The unconfirmed count is not optional. Findings the verdict excluded are the ones
most likely to be lost, and a gate that reports only what it counted reads as
though nothing else was found.

---

## References

- `<this skill>/../software-design-expert-learn/references/principles.md` — Full APOSD principles catalog
- `.claude/agents/software-design-expert-review.md` — The agent prompt and red flag definitions

## Confidence Note for Builders

> "The best module is one where the interface is so simple that the implementation could be completely rewritten without callers noticing."

This skill checks changed code against that standard.
