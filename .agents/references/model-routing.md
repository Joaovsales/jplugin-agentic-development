# Model Routing

Which tier every sub-agent runs on, what Ceiling and a floor mean, which agent each
harness dispatches for a tier, and the dispatch rules per harness. Concrete provider model IDs
live in `config/pi-models.toml` for Pi (whose map `PI_SETUP.md` § Sub-Agent Routing prints) and
`config/agent-policy.toml` for Codex, never here.

## Tiers

Canonical tiers. Concrete provider model IDs are deliberately **not** repeated here — `config/pi-models.toml` owns Pi's mapping and `config/agent-policy.toml` owns Codex's mapping:

| Tier | Used for | Claude Code |
|------|----------|-------------|
| Ceiling | correctness, security, design, and adversarial review — the highest-stakes judgment | *inherit* |
| Planner | `/plan`, architecture, a second opinion | `opus` |
| Builder | `/build` coding and fixing | `sonnet` |
| Reviewer | bounded reviews, such as test adequacy | `sonnet` |
| Scout | search, recon, context building | `haiku` |

Tiers are a cost policy: run each job on the cheapest tier that does it well, and pay for a
stronger one only when the cheaper one has shown it cannot.

### Second axis: tool-call intensity and context size

The tiers rank cost and capability. A **local model** does not sort along that
axis, so place it on a second one: how many tool calls the role makes, and how
much context it carries into each launch.

- **Strong at single-shot reasoning over a bounded context** — one brief in, one
  answer out.
- **Weak at multi-turn tool loops.** Sub-4-bit quantization regresses hardest
  there: the vendor reports BFCL v3 74.92 for Bonsai 2 27B against 76.74 at FP16.
- **Every launch pays full prefill.** A sub-agent starts on a fresh context, and
  at the 336–973 tok/s pp512 measured for the two resident models below, a
  32K-token brief costs about 35–100 seconds before the first token.
- **The economics invert.** The cheapest routed tier is under 0.02 USD per million
  input tokens (`PI_SETUP.md` owns the prices), so a local model substituted on a
  recon saves about 0.001 USD and pays that prefill on every launch.

Placement rules for a local tier:

- **Never route a local model to the Builder tier**, nor to any role that loops on
  tools — `/build` coding and debugging are exactly the multi-turn tool loop it is
  weakest at.
- **Never substitute it for Scout on cost grounds.** Recon is tool-call heavy and
  already the cheapest tier; the saving is a tenth of a cent.
- **Place it only on low-tool-call work over a bounded context** — the context
  arrives in the brief and the answer comes back in one turn.
- **Only a model that fits entirely in VRAM qualifies.** At least 10 tok/s requires
  full residency; partial offload collapses rather than degrading gently.
  Measured on an RTX 3050 6 GB, 5804 MiB (5.67 GiB) of device memory
  (`docs/bonsai-2-27b/README.md`):

  | Model | Model size (GiB, llama-bench) | Resident | Server generation at 32K (tok/s) |
  |-------|------------------------------:|----------|---------------------------------:|
  | Bonsai 2 27B Q2_0 | 7.09 | no — partial offload | 5.19 |
  | Bonsai 27B v1 Q1_0 | 3.53 | fully | 20.01 |
  | Bonsai 2 9B Q2_0 | 2.37 | fully | 42.94 |

A per-call model param does not select the local model for one dispatch: on
Pi the only sanctioned per-call `model` is the planner model, in the two exceptions in
*Rules* below, so a local model is placed per agent through
`subagents.agentOverrides`.

## Ceiling

**`Ceiling` means: omit the model override entirely so the sub-agent inherits the
session model.** It is not a model name and must never be written as one. If the
user is running Opus, a ceiling-tier reviewer runs on Opus.

Two harnesses cannot express Ceiling by omission and spell it as a directive
instead — the directive is the tier, and `inherit` is not a model name either:
Pi uses `"model": "inherit"` in `subagents.agentOverrides`, and Codex sets
`inherit_model = true` on its `Ceiling` tier. Never resolve a Ceiling role to a
concrete model to satisfy either of them.

Ceiling exists because pinning a tier to a concrete model *caps* it. A rule that
says "always pass `model` explicitly" silently downgrades the highest-stakes
review to the pinned tier for exactly the users who chose a stronger session
model — the reviewers most worth running at full capability. Inheriting is also
the correct cross-harness fallback: where a harness cannot select a model per
agent, omit the override rather than guessing a name, because a working review on
the parent model beats a failed dispatch on an unrecognized one.

## Floors

### Floors

`ceiling (<tier> floor)` means: inherit the session model, but never resolve
*below* `<tier>`. Omit the override when the session model is at `<tier>` or
above; pass `<tier>`'s alias when it is lower. A floor is always a **dispatch
rule, not a pin** — a fixed model would satisfy the floor on a weaker
session but *cap* the agent on a stronger one, the same defect Ceiling exists to
remove. Nothing mechanically enforces a floor; `tests/test-model-tiers.sh` pins
the rule's presence and the absence of a pin, which is as far as a static guard
reaches. Two jobs carry one:

**The adversarial review — `ceiling (planner floor)`, so it never resolves below
planner tier.** It is the gate of last resort (`adversarial-review.md`: the
`/quality-gate` tie-break and the plan and spec critiques), and a plain ceiling
would silently drop it beneath planner tier on a Builder- or Scout-tier session —
downgrading the one review whose job is catching what the others missed.
`/spec-review`'s reviewer carries the same floor. On Pi the floor is a per-run
`model` (§ *Rules*).

**An escalated fix — `ceiling (builder floor)`.** When a fix stalls and the
reset moves the work to a stronger builder (`/build` § *When the evidence stops
changing*), the work moves one tier up, and on Claude
Code there is no alias one tier up: **Reviewer and Builder both resolve to
`sonnet`**. When a Builder-tier agent made the failed attempt, the floor makes the
escalated one strictly stronger on every session — planner alias on a
Builder-or-weaker session, inherited model above that — without capping an
Opus-or-stronger session at a fixed alias. When the session itself stalled
above Builder tier, the floor resolves to that same model, so `/build` resets
in place or through `/refresh` instead. The fresh-context diagnosis reset runs
at the same floor. Pi escalates with a per-run `model` (see `PI_SETUP.md`).

## Agents

A dispatch is a general agent at a tier, and its prompt names
the skill to run or the brief file to follow, by absolute path under the jplugin root,
plus the dispatch's own context. The briefs:

| Job | Brief | Tier |
|-----|-------|------|
| `/quality-gate`'s reviewer | `<jplugin root>/skills/quality-gate/references/reviewer.md` | Ceiling |
| Adversarial review and the `/quality-gate` tie-break | `<jplugin root>/references/adversarial-review.md` | Ceiling (planner floor) |
| `/spec-review`'s reviewer | `<jplugin root>/skills/spec-review/references/lens-comprehension.md`, `<jplugin root>/skills/spec-review/references/lens-zoom-out.md`, `<jplugin root>/skills/spec-review/references/lens-readiness.md` and `<jplugin root>/skills/spec-review/references/lens-design.md`, with the output contract the prompt carries | Ceiling (planner floor) |
| APOSD design review | `<jplugin root>/skills/software-design-expert-review/references/red-flags.md` | Ceiling |
| Security review | `/security-scan` | Ceiling |
| Implementing, fixing or diagnosing a delegated slice | `<jplugin root>/skills/build/references/delegated-slice.md` | Builder |
| Test adequacy review | `<jplugin root>/skills/quality-gate/references/lens-tests.md` | Reviewer |

Which agent each harness dispatches for a tier:

| Tier | Claude Code | Codex role | Pi agent |
|------|-------------|------------|----------|
| Ceiling | `general-purpose`, no `model` | `ceiling` | `reviewer`, `"model": "inherit"` |
| Ceiling (planner floor) | `general-purpose`, the planner alias only when the session is below planner tier | `ceiling-planner-floor` | `reviewer`, fresh context; the planner model per run only below planner tier |
| Planner | `general-purpose`, `opus` | `planner` | none: no job in the briefs table runs at this tier, so planner-tier work runs in the session |
| Builder | `general-purpose`, `sonnet` | `builder` | `worker` |
| Reviewer | `general-purpose`, `sonnet` | `reviewer` | `worker` |
| Scout | `Explore` or `general-purpose`, `haiku` | `explorer`, or `scout` for MCP access | `scout` |

A review dispatch says in its prompt that the reviewer reports and edits no file. On
Codex the read-only roles also run in a read-only sandbox (`config/agent-policy.toml`).
The Pi agents are `pi-subagents` builtins; `config/pi-models.toml` owns their
`agentOverrides`, which `PI_SETUP.md` § Sub-Agent Routing prints.

**Rule**: One focused task per subagent. Resolve each dispatch's model through the
tier in *Tiers* above — on Claude Code pass `model` explicitly for the
Planner, Builder, Reviewer, and Scout tiers, and pass **nothing** for Ceiling so it
inherits the session model; on Pi, never pass per-call model params
for routine routing (agentOverrides resolves them) — the two exceptions are in *Rules* below.

### Codex dispatch

The policy in `config/agent-policy.toml` maps lanes to named roles and resolves
their tier, model, effort, and permissions. Spawn the managed `explorer` role for
read-only code reconnaissance (`/how`), and the managed `scout` role for
MCP-backed investigation (`/why`). The latter receives read-only task instructions
while retaining MCP access. Use the policy's Ceiling role for explanation and
synthesis. Keep concrete Codex model IDs in the policy, not skill prose.

Named Scout roles carry their own model and effort. Do not set a global model default
or global reasoning-effort default to route them: it can silently cap a Ceiling role that should inherit
the parent model. Check the effective route and report project or personal
configuration that shadows a managed role before relying on its tier.

### Antigravity dispatch

Use native clean-context tools only when the current Antigravity session actually exposes them. Otherwise start a fresh process with the verified effective model and effort carried explicitly, for example `agy --no-server -p "$PROMPT" --mode plan --model "$MODEL" --effort "$EFFORT"`. A new process does not inherit its parent's model, effort or context. If those settings cannot be verified, permissions are unavailable, or the required model-tier floor cannot be proved from an actual capability mapping and route, return `BLOCKED` before dispatch. Do not guess a model alias or use an unverified per-child flag.

## Rules

- **Antigravity**: prefer a native clean-context tool only when the current session exposes it; otherwise pass the verified model and effort to a fresh `agy` process. Return `BLOCKED` when settings, permissions or a required model-tier floor cannot be proved.
- Never dispatch a Planner-tier agent for routine code writing; never use the scout tier for
  coding or planning. Two exceptions write code at Planner tier on purpose: `/build` building a
  slice in the session, which runs on whatever model the session runs (§ *Tiers* is about what
  it dispatches); and an escalated fix, whose `ceiling (builder floor)` resolves to the planner
  alias on a Builder-or-weaker session (§ *Floors*).
- Never route a local model to the Builder tier or to any multi-turn tool loop;
  place it by *Second axis: tool-call intensity and context size* above.
- **Claude Code**: pass `model` explicitly for the Planner, Builder, Reviewer, and
  Scout tiers. Pass **nothing** for Ceiling — an override there is the regression
  this tier exists to prevent. The adversarial review is the one exception, and
  only downward, per its floor above.
- **Pi**: never pass per-call model params for routine routing;
  `subagents.agentOverrides` resolves them. There are two exceptions, and both pass the
  planner model as a per-run `model`:
  - **An escalated fix**, which `<jplugin root>/skills/build/SKILL.md` § *When the evidence
    stops changing* runs one tier up.
  - **A planner-floor review** (the adversarial review, the `/quality-gate` tie-break and
    `/spec-review`'s reviewer) on a session below planner tier. It dispatches `reviewer`
    in a fresh context, which inherits the session model; on a session running the planner
    model or a stronger one, pass nothing.

  The planner model id has one home, `subagents.planner` in `config/pi-models.toml`; a Pi
  session reads it from the `Planner (per-run):` line of its `~/.pi/agent/AGENTS.md`
  (`PI_SETUP.md`). With no id, or one that does not resolve, ask the user rather than
  run below the floor. The mechanics are
  `<jplugin root>/skills/build/references/harness-dispatch.md` § *Pi + OpenRouter routing
  (Model Routing)*. Ceiling-tier agents carry `"model": "inherit"` — the Pi spelling of
  "pass nothing", which resolves the parent session model. Omitting an agent from
  `agentOverrides` falls through to `subagents.defaultModel` — a fixed builder-tier model,
  not the session model — so omission on Pi *downgrades* rather than inherits, and no
  Ceiling entry may be deleted. The Pi equivalent of this section lives in `PI_SETUP.md`
  § Sub-Agent Routing, whose ids come from `config/pi-models.toml`.
