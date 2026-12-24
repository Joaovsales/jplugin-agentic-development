# Pi Setup Guide — Global Model Routing Configuration

This guide helps Pi users configure a multi-tier model routing strategy for cost-efficient code generation. Once set up, the routing applies **globally to all Pi projects**.

## Recommended Global Config

### 1. Default Orchestrator Model

**`~/.pi/agent/settings.json`**

Set the default session model to a capable reasoning model that can orchestrate sub-agents:

```json
{
  "defaultProvider": "openrouter",
  "defaultModel": "deepseek/deepseek-v4.1-flash-1214",
  "defaultThinkingLevel": "high",
  "skills": ["~/.agents/skills"]
}
```

**Cost rationale:** The orchestrator handles low-volume, high-value work (planning, architecture, dispatch). An orchestrator session is overwhelmingly *input* — reading files, tool results and context — and barely writes, so it is the one seat where the input rate dominates. `deepseek-v4.1-flash-1214` is the newest DeepSeek Flash build and the one the plan and build tiers both sit on, so it is the cheapest seat to leave a session parked on.

**Pin the dated snapshot, not the bare ID.** OpenRouter lists `deepseek/deepseek-v4.1-flash` (the
2026-09-10 build), `deepseek/deepseek-v4.1-flash-1017` (the 2026-10-17 build) and
`deepseek/deepseek-v4.1-flash-1214` (the 2026-12-14 build) as **separate models**. The bare ID is
not a floating alias and will not follow DeepSeek's `deepseek-flash` endpoint forward, so a config
left on it silently stays a release behind — and a config left on 1017 silently stays two behind.

**The ids here are defaults, not the operator's choice.** Every Pi id in this page comes from
`config/pi-models.toml`, and the operator overrides any of them without editing the plugin — see
§ Settings. The prices below were measured on 2026-11-15 for the ids that were then in the default
map; the 1214 build is the default and its routed price is **not** measured in this page, so
re-measure with the one-token call below before quoting it.

**Quote the routed price, not the catalog headline.** OpenRouter's model list shows the *cheapest*
endpoint, which is frequently not the provider your traffic lands on. A one-token call carrying
`"usage": {"include": true}` returns the `provider` that served it and the exact cost; that is the
number to put in a cost table. As of 2026-11-15 the routed prices are:

| Model | Routed provider | $/M in | $/M cache-read | $/M out |
|-------|-----------------|--------|----------------|---------|
| `deepseek/deepseek-v4.1-flash-1214` | *not measured here* | — | — | — |
| `deepseek/deepseek-v4.1-flash-1017` | Wafer | $0.066 | $0.0065 | $0.50 |
| `deepseek/deepseek-v4.1-flash` (Sept) | Wafer | $0.19 | $0.012 | $0.65 |
| `deepseek/deepseek-v4-pro` | Baidu | $0.2079 | $0.01722 | $0.4157 |
| `deepseek/deepseek-v4-pro-0813` | Wafer | $0.111 | $0.097 | $4.44 |
| `deepseek/deepseek-v4-flash` | Baidu | $0.0147 | $0.00294 | $0.0294 |

**Alternatives:**
| Model | $/M in → out | Trade-off |
|-------|--------------|-----------|
| `deepseek/deepseek-v4.1-flash-1214` | *unmeasured* | **Default.** Newest Flash build; sparse thinking map (`off`/`low`/`high`/`max`) |
| `deepseek/deepseek-v4.1-flash-1017` | $0.066 → $0.50 | The previous default. Cheapest input and cache-read of the builds measured here |
| `deepseek/deepseek-v4-pro` | $0.21 → $0.42 | 3× the input price, cheaper output — better once a session writes a lot |
| `deepseek/deepseek-v4-pro-0813` | $0.11 → $4.44 | +45% on the coding index over `v4-pro` (38.7 → 56.1), but 5.6× the cache-read price — a cache-heavy session costs ~4× more per turn |
| `~anthropic/claude-sonnet-latest` | $2.00 → $? | Better reasoning, far more expensive; breaks single-provider routing |
| `~anthropic/claude-opus-latest` | $5.00 → $? | Best reasoning, expensive — use as `deep-think` only |

### 2. Model Overrides (Optional)

**`~/.pi/agent/models.json`**

Only needed if you want entries for models not auto-discovered by Pi:

```json
{
  "providers": {
    "openrouter": {
      "modelOverrides": {
        "openrouter/free": {
          "name": "OpenRouter: Free Model Router",
          "reasoning": false,
          "input": ["text"],
          "contextWindow": 128000,
          "maxTokens": 8192,
          "cost": { "input": 0, "output": 0, "cacheRead": 0, "cacheWrite": 0 }
        }
      }
    }
  }
}
```

#### Optional: a local OpenAI-compatible provider (opt-in; no role uses it)

> **Nothing in this guide routes work to a local model.** This block only *registers* a localhost
> runtime, so a provider-qualified id such as `local/bonsai-27b-v1-q1_0` resolves if you choose to
> name it. Every preset, every agent override, `defaultProvider`, `defaultModel` and
> `subagents.defaultModel` in this guide stay on `openrouter`. Because the defaults stay
> cloud-pinned, a stopped or missing local runtime makes only an explicit `local/...` dispatch
> fail. It cannot reroute any other work. Routing any tier to a local model is
> [#405](https://github.com/Joaovsales/jplugin-agentic-development/issues/405). That issue is gated
> on an eval that has not been run.

Add a `local` key next to `openrouter` under `providers` in the same `~/.pi/agent/models.json`:

```json
{
  "providers": {
    "local": {
      "baseUrl": "http://127.0.0.1:18080/v1",
      "api": "openai-completions",
      "apiKey": "local-unchecked",
      "models": [
        {
          "id": "bonsai-27b-v1-q1_0",
          "name": "Local: Bonsai 27B v1 Q1_0",
          "reasoning": false,
          "input": ["text"],
          "contextWindow": 32768,
          "maxTokens": 8192,
          "cost": { "input": 0, "output": 0, "cacheRead": 0, "cacheWrite": 0 }
        },
        {
          "id": "bonsai-2-9b-q2_0",
          "name": "Local: Bonsai 2 9B Q2_0",
          "reasoning": false,
          "input": ["text"],
          "contextWindow": 32768,
          "maxTokens": 8192,
          "cost": { "input": 0, "output": 0, "cacheRead": 0, "cacheWrite": 0 }
        }
      ]
    }
  }
}
```

- **The `apiKey` is a placeholder and nothing checks it.** The local llama-server has no
  authentication. Pi needs a key to make the model available (Pi `docs/models.md` § *Configure a compatible endpoint*), so any string works. The only access control
  is the loopback-only port binding, and the container is the blast-radius boundary. Read
  [`docs/bonsai-2-27b/README.md`](docs/bonsai-2-27b/README.md) § *Container* for why hardening is
  mandatory.
- **Cost is zero** because no tokens are billed. The real cost is local GPU time and throughput.
- **One model per server.** The container loads a single GGUF, so the `id` you dispatch must match the
  model the container was started with. Model selection and the start/stop commands are in
  [`docs/bonsai-2-27b/container/`](docs/bonsai-2-27b/container/) (`compose.yaml`).
- **Only fully-resident models are registered.** The two models above are the ones that fit
  entirely in VRAM. The placement rule, with its measured sizes and throughput, lives in
  [`.agents/references/model-routing.md`](.agents/references/model-routing.md) § *Second axis:
  tool-call intensity and context size*. The hardware and tool-call harness results are in
  [`docs/bonsai-2-27b/README.md`](docs/bonsai-2-27b/README.md).

**Check the provider is reachable before you dispatch anything to it.** Each step proves one more
link, and a failure at any step means a `local/...` dispatch will fail too:

```bash
curl -s http://127.0.0.1:18080/health        # {"status":"ok"}: the server is up and the weights are loaded
curl -s http://127.0.0.1:18080/v1/models     # the OpenAI-compatible route Pi calls answers
curl -s http://127.0.0.1:18080/v1/chat/completions -H 'Content-Type: application/json' \
  -d '{"messages":[{"role":"user","content":"ping"}],"max_tokens":1}'   # one generation succeeds
pi --list-models local                       # Pi registered both local/<id> entries
```

> **Only the last step has been verified.** `pi --list-models local` was run and lists both
> `local/<id>` entries. The three `curl` steps have **not** been run against a live server on
> port 18080, so treat them as untested. If one fails, check the step itself before you blame the
> server.

`/health` alone is not enough, because it does not prove that a generation succeeds. The container
README explains why its healthcheck stops at `/health`.

The provider-qualified id is `local/<id>`. A single dispatch does not select it with a per-call
model param (exceptions: `.agents/references/model-routing.md` § *Rules*,
[#371](https://github.com/Joaovsales/jplugin-agentic-development/issues/371)); place it per agent
through `subagents.agentOverrides`. See also the *Settings* section below.

### 3. Presets — Model Routing Tiers

**`~/.pi/agent/presets.json`**

Define presets for each role in the routing hierarchy. Switch with `/preset <name>` or `Ctrl+Shift+U` to cycle.

```json
{
  "$schema": "./presets.schema.json",
  "_note": "Multi-tier model routing via OpenRouter, DeepSeek-only.",

  "plan": {
    "provider": "openrouter",
    "model": "deepseek/deepseek-v4-pro",
    "thinkingLevel": "high",
    "tools": ["read", "grep", "find", "ls"],
    "instructions": "You are in PLANNING / ARCHITECTURE mode... [read-only]"
  },

  "code": {
    "provider": "openrouter",
    "model": "deepseek/deepseek-v4.1-flash-1214",
    "thinkingLevel": "high",
    "tools": ["read", "bash", "edit", "write", "grep", "find", "ls"],
    "instructions": "You are in CODING / IMPLEMENTATION mode..."
  },

  "search": {
    "provider": "openrouter",
    "model": "deepseek/deepseek-v4.1-flash-1214",
    "thinkingLevel": "off",
    "tools": ["read", "grep", "find", "ls"],
    "instructions": "You are in SEARCH / EXPLORATION mode... [read-only]"
  },

  "worker": {
    "provider": "openrouter",
    "model": "deepseek/deepseek-v4.1-flash-1214",
    "thinkingLevel": "off",
    "tools": ["read", "bash", "edit", "write", "grep", "find", "ls"],
    "instructions": "You are a WORKER agent. Complete focused sub-tasks precisely."
  },

  "deep-think": {
    "provider": "openrouter",
    "model": "deepseek/deepseek-v4-pro",
    "thinkingLevel": "xhigh",
    "tools": ["read", "grep", "find", "ls"],
    "instructions": "Reserved for the hardest problems. Do NOT edit files."
  }
}
```

#### Model Options by Tier

| Tier | Role | Recommended | Cost/M in | Alternative |
|------|------|-------------|-----------|-------------|
| Orchestrator | Planning, dispatch | `deepseek/deepseek-v4.1-flash-1214` | *unmeasured* | `deepseek/deepseek-v4-pro` ($0.21) |
| Worker | Implementation | `deepseek/deepseek-v4.1-flash-1214` | *unmeasured* | `deepseek/deepseek-v4-pro` ($0.21) |
| Explorer | Search, file reads | `deepseek/deepseek-v4.1-flash-1214` | *unmeasured* | `deepseek/deepseek-v4-flash` ($0.0147) |
| Deep-think | Circuit breaker | `deepseek/deepseek-v4-pro` | $0.21 | `~anthropic/claude-opus-latest` ($5) |

### 4. Global Agent Rules

**`~/.pi/agent/AGENTS.md`**

Document the delegation strategy so Pi applies it consistently:

```markdown
# Pi Global Agent Configuration

Multi-tier model routing strategy for cost-efficient code generation.

Orchestrator (default): deepseek/deepseek-v4.1-flash-1214 — planning, architecture, dispatch
Worker (sub-agents):    deepseek/deepseek-v4.1-flash-1214 — implementation, test writing
Explorer (search):      deepseek/deepseek-v4.1-flash-1214 — grep/read/lint
Deep-think (rare):      deepseek/deepseek-v4-pro     — hardest problems only

Presets: /plan, /code, /search, /worker, /deep-think

When a fix stalls (its proof shows nothing new), `/build` changes the strategy once —
one option is the escalated model — then reports a blocker
(`/build` § *When the evidence stops changing*).

skills: ["~/.agents/skills"]
```

### 5. Verify Installation

After configuring, verify Pi loads your settings:

```bash
# Check default model
pi -e "print default model"  # Should show your orchestrator model

# Test preset switching
pi --preset search -e "grep -r 'class.*Handler' src/ | head -3"

# Check presets are recognized
pi --preset plan -e "read specs/*.md"
```

## Sub-Agent Routing in Pi — pi-subagents Extension

Presets route the *parent session*. Routing *sub-agents* requires the [`pi-subagents`](https://github.com/nicobailon/pi-subagents) extension:

```bash
pi install npm:pi-subagents
```

### Agents: the extension's builtins, one per tier

The workflow defines no agents of its own. A skill dispatches one of the extension's
builtins by tier and names, in the task, the brief to follow
(`.agents/references/model-routing.md` § *Agents*):

| Builtin | Tier | Dispatched for |
|---------|------|----------------|
| `reviewer` | Ceiling | the `/quality-gate` reviewer, the design and security reviews, `/how` |
| `oracle` | Ceiling, planner floor | the adversarial review and the `/quality-gate` tie-break |
| `delegate` | Planner | planning work dispatched off the session |
| `worker` | Builder, Reviewer | a delegated slice or fix; a test adequacy review |
| `scout` | Scout | codebase recon |
| `context-builder`, `researcher` | Scout | context gathering; web and docs research (needs `pi install npm:pi-web-access`) |

A review's task says that the reviewer reports and edits no file. Persona files an earlier
`install-codex.sh` copied into `~/.pi/agent/agents/` (`planner.md`, `builder.md`,
`code-reviewer.md` and the rest) are no longer dispatched; `install.sh` names the unchanged
ones with a removal command.

### The install layout and the one-time migration

On Pi the jplugin root is `~/.agents`: `skills/`, `references/`, `hooks/` and `git-hooks/`, all filled by
`scripts/install-codex.sh` (run it again after every `git pull` of the template). A skill names its
files from the directory it was loaded from, `<this skill>/scripts/x.py`, and the shared references
as `<this skill>/../../references/…`, so nothing it runs comes from the project. A project that an
earlier `/sync` filled with `.agents/skills/`, `.agents/references/`, `.agents/hooks/` or
`.agents/agents/` copies migrates once: run `install-codex.sh`, then `/sync`, which lists the
vendored copies and removes them on confirmation (README § *Where the Harness Runs From*). Until
then Pi sees each vendored skill beside the installed one.

### Settings

Add a `subagents` block to `~/.pi/agent/settings.json` (agent name → model, plus hard caps against runaway fan-out):

> **`defaultModel` is an enforcement surface, not a convenience.** It applies to *every*
> agent without a model in frontmatter or an override. Point it at the cheapest routed
> tier (`deepseek-v4.1-flash-1214`), never the Builder model: a 2026-09-02 incident saw an
> autonomous `/build` spawn 22 coding agents whose long turns re-read ~132k
> context each time — 95% of a $25.45 burn was qwen cache-read tokens ($0.07/M) because
> the blanket default silently made qwen the fallback for unscoped agents.

A tier the overrides leave out falls through to `defaultModel`, the Scout tier, so keep an
entry for every builtin the table above names. A settings file written from an earlier version
of this page disabled `worker`, `reviewer` and `delegate`; those builtins now carry the tiers, so
replace their `{ "disabled": true }` entries with the ones below.

```json
"subagents": {
  "defaultModel": "openrouter/deepseek/deepseek-v4.1-flash-1214",
  "globalConcurrencyLimit": 6,
  "maxSubagentDepth": 2,
  "maxSubagentSpawnsPerSession": 30,
  "agentOverrides": {
    "reviewer":        { "model": "inherit", "thinking": "high" },
    "oracle":          { "model": "openrouter/deepseek/deepseek-v4-pro", "thinking": "high" },
    "delegate":        { "model": "openrouter/deepseek/deepseek-v4-pro", "thinking": "high" },
    "worker":          { "model": "openrouter/deepseek/deepseek-v4.1-flash-1214" },
    "scout":           { "model": "openrouter/deepseek/deepseek-v4.1-flash-1214", "thinking": "off" },
    "context-builder": { "model": "openrouter/deepseek/deepseek-v4.1-flash-1214" },
    "researcher":      { "model": "openrouter/deepseek/deepseek-v4.1-flash-1214" },
    "advisor":         { "disabled": true }
  }
}
```

That block is not a second copy of anything: it is what `python3 scripts/pi-models render` prints
from `config/pi-models.toml`, and `tests/test-pi-models.sh` fails when the two drift apart.

**Changing which model a role runs on is an operator edit, not a plugin edit.** The plugin's
defaults live in `config/pi-models.toml`; the operator overrides them without touching the
plugin. Precedence, highest first: an environment variable (`JPLUGIN_PI_MODEL` for `defaultModel`,
`JPLUGIN_PI_MODEL_<AGENT>` for one agent — `JPLUGIN_PI_MODEL_WORKER`, `JPLUGIN_PI_MODEL_SCOUT`,
and `context-builder` becomes `JPLUGIN_PI_MODEL_CONTEXT_BUILDER` — and `JPLUGIN_PI_MODELS_FILE` to
read the whole map from a file of your choosing instead), then the local file
`${XDG_CONFIG_HOME:-~/.config}/jplugin/pi-models.toml`, then the plugin default. The local file has
the same shape as `config/pi-models.toml` and only needs the keys you change:

```toml
# ~/.config/jplugin/pi-models.toml
schema_version = 1

[subagents]
default = "openrouter/deepseek/deepseek-v4.1-flash-1214"

[subagents.agents.worker]
model = "openrouter/deepseek/deepseek-v4.1-flash-1214"
```

Run `python3 scripts/pi-models render` from your clone to print the block above with your values
folded in, and `python3 scripts/pi-models show` to see which layer answered each one (it prints
`env:JPLUGIN_PI_MODEL_WORKER`, `file:/home/…/.config/jplugin/pi-models.toml` or the plugin's own
path per key, so a stale override is visible rather than guessed). Nothing configured is the
normal state: with no local file and no variable the defaults apply unchanged. `model` accepts a
provider-qualified id, the literal `inherit`, or `disabled`; anything else is refused with exit 2
rather than dispatched.

**Ceiling cannot be expressed by omission on Pi — `reviewer` keeps an explicit entry.** On
Claude Code, omitting `model` means the sub-agent inherits the session model; that is the whole
mechanism. On Pi, omitting an agent from `agentOverrides` falls through to `subagents.defaultModel`
above — a *fixed* model (`deepseek/deepseek-v4.1-flash-1214`), not the session model — so omission on Pi
*downgrades* rather than inherits. This is the one asymmetry between the two harnesses, and it is why
§ 11 of `tests/test-model-tiers.sh` fails on a deleted entry rather than on a pinned one.

**`"model": "inherit"` is how Pi says Ceiling.** `pi-subagents` 0.82.1 resolves that literal to the
parent session model, which is exactly what Claude Code gets by passing nothing. The
`reviewer` builtin uses it, so the Ceiling reviews run at whatever capability the session is paying for: start the
session on the `plan` preset and the design review runs on `deepseek-v4-pro`; leave it on the cheap
default and the review runs there. **That is the point of the tier, not a defect** — but it does mean
their cost and strength are the session's, not a number this table can state.

`oracle`, which runs the adversarial review, is the exception and stays **pinned to a concrete
model**, because that review carries a planner *floor* and `inherit` cannot express a conditional.
Inheriting would let it resolve below planner tier whenever the session is cheaper than `deepseek-v4-pro` — the precise downgrade the floor exists to
block. A floor is a dispatch rule, not a directive, so the pin is satisfied unconditionally; see
`.agents/references/model-routing.md` § *Floors*.

> **The fleet is single-family as of this revision.** Every role resolves to a DeepSeek model, so the
> cross-family property that used to make a reviewer catch the implementer's blind spots is **gone**.
> The gate's remaining independence comes only from role separation — a fresh context, a different
> brief and checklist — not from different model priors. See § *Tier rationale* for what was traded and how to
> restore it.

Dispatch is natural language ("Have worker implement this slice, reading <brief path> first") or the `subagent` tool. Do NOT pass per-call model params for routine routing — `agentOverrides` resolves each agent's model automatically (exceptions: `.agents/references/model-routing.md` § *Rules*).

**There is no fallback model, and the field that used to hold one is now a hard error.**
`fallbackModels` was removed from `pi-subagents`: `parseBuiltinOverrideEntry` throws on it, and because that
runs inside `discoverAgents` the throw takes the whole agent list down — every dispatch in the session
fails, not just the one override. A provider error (HTTP 429 included) is returned from the model that
resolved, and `pi-subagents` does not select another. Escalation is therefore always a *dispatch* decision;
see `.agents/skills/build/references/harness-dispatch.md` § *Pi + OpenRouter routing (Model Routing)* for the per-run override that runs an escalated
fix one tier up.

Valid override keys are `description`, `advertise`, `output`, `outputMode`, `model`, `fast`, `thinking`,
`systemPromptMode`, `inheritProjectContext`, `tools`, `defaultProvider`, `disabled` and `machine`.
`launcher` is rejected here too — it belongs in a user agent file.

### Tier rationale

| Tier | Model | $/M in → out | Why |
|------|-------|--------------|-----|
| Plan / oracle | `deepseek/deepseek-v4-pro` | $0.21 → $0.42 | 1M context, thinking off/high/xhigh, `xhigh` available — and 48× cheaper on input than the `openai/gpt-6-astra` it replaced |
| Build / debug | `deepseek/deepseek-v4.1-flash-1214` | *unmeasured* | Newest Flash build; one id for the flash tier, so the input/output split note below no longer splits anything |
| Review / escalation | *inherits the session model* | session | True Ceiling: runs at whatever the session pays for, exactly as on Claude Code |
| Adversarial gate (Ceiling, planner floor) | `deepseek/deepseek-v4-pro` | $0.21 → $0.42 | Same model as the planner, so the floor holds unconditionally — `inherit` cannot express a floor |
| Scout / context / docs | `deepseek/deepseek-v4.1-flash-1214` | *unmeasured* | Same id as Build: the flash tier, which reads heavily and writes little |

**No cross-family check remains.** The Ceiling reviews were on `openai/gpt-5.6-sol` precisely because
it was a different family from the Builder model, so a reviewer could not inherit the implementer's
priors. That is traded away here — 200× on input and 48× on output — leaving the review gate
independent by *role* only. Restoring it costs one entry: pointing `reviewer` back at
`openai/gpt-5.6-sol` (or at `moonshotai/kimi-k3`, $0.20 → $10.56).

**The flash tier is one id again, and that is a default to re-check, not a law.** The measured
builds split by direction: `deepseek-v4.1-flash-1017` has the lowest input ($0.066) and cache-read
($0.0065) prices, but a 17× higher output price than `deepseek-v4-flash` ($0.50 vs $0.0294), so
read-heavy roles (scout, context-builder, researcher) took the former and the write-heavy `worker`
took the latter. The default map now points both at `deepseek-v4.1-flash-1214`, whose routed price
this page has not measured (§ 1 says how). If the measured output price turns out to be the high
one, the split argument comes back — and it is a one-line change in `config/pi-models.toml` or in
the operator's own `~/.config/jplugin/pi-models.toml`, not an edit to a doc table. No role should be
on the bare `v4.1-flash` ID: the dated builds supersede it on all three dimensions.

Thinking levels are **not uniform across the DeepSeek family** and the maps are sparse:
`v4-pro` and `v4-flash` accept `off`/`high`/`xhigh` only; the dated `v4.1-flash` builds (1017 and
1214) accept `off`/`low`/`high`/`max`. Neither accepts `medium`. A preset or override asking for an
unmapped level has no defined behaviour.

## How Build Skill Sub-Agent Routing Works

**`config/pi-models.toml` is the single source of concrete model IDs.** `.agents/references/model-routing.md` and `/build` name tiers
only and point here, so a model release touches one file instead of three. If you find an
OpenRouter ID in either of those, delete it rather than updating it. The tables in this page are
what that file's default map resolves to — the operator's override never requires editing either.

Model ID per sub-agent role:

| Role | Agent | OpenRouter Model ID | $/M in → out |
|------|-------|--------------------|--------------|
| Planning / architecture | `delegate` | `deepseek/deepseek-v4-pro` | $0.21 → $0.42 |
| Second opinion | `oracle` | `deepseek/deepseek-v4-pro` | $0.21 → $0.42 |
| Coding and fixing; test adequacy review | `worker` | `deepseek/deepseek-v4.1-flash-1214` | *unmeasured* |
| Escalated fix (a stalled fix's reset) | `worker`, per-run `model` | `deepseek/deepseek-v4-pro` | $0.21 → $0.42 |
| Highest-stakes review (Ceiling) | `reviewer` | `"model": "inherit"` on Pi; *omit* on Claude Code; `inherit_model = true` on Codex | session |
| Adversarial gate (Ceiling, planner floor) | `oracle` | `deepseek/deepseek-v4-pro` on Pi; *inherit* on Claude Code | $0.21 → $0.42 |
| Search / recon | `scout` | `deepseek/deepseek-v4.1-flash-1214` | *unmeasured* |

On Claude Code these are passed to the Agent tool when dispatching sub-agents — **except Ceiling-tier
roles, which take no `model` at all** so they inherit the session model (see `.agents/references/model-routing.md`). On Pi they resolve from `subagents.agentOverrides` (see previous section), where Ceiling roles
stay explicitly pinned, because omission there falls through to `defaultModel` rather than to the
session model. Each sub-agent runs
independently with its own model and context.

Ceiling exists because pinning the highest-stakes reviewers *caps* them: an Opus session reviewed by a
cheaper model is a worse review than the session already paid for. The adversarial review is the one
job with a **floor** as well — never below planner tier, since it is the adversarial gate of last resort.

**Escalation:** When a fix stalls on the build-tier model (`deepseek-v4.1-flash-1214`) and its one reset is the escalated fix (`/build` § *When the evidence stops changing*), the escalated attempt runs on `deepseek-v4-pro` — a genuine rank increase, never the model that stalled. If that stalls too, `/build` ends the slice with a `> Blocked:` line naming what was tried.

## Cost Estimate

Tokens are per agent, in → out. Prices are the `$/M in → out` column of the table above, measured on
2026-11-15 for the ids that were then in the default map — the flash rows now point at
`deepseek-v4.1-flash-1214`, whose routed price this page has not measured, so re-measure before
quoting a total.

| Build phase | Model | Tokens | Cost |
|------------|-------|--------|------|
| 4 coding agents | the flash tier | 100K → 20K each | ~$0.008 at the Nov measurements |
| 1 delegate + 1 oracle | `deepseek-v4-pro` | 150K → 20K each | ~$0.08 |
| 5 search calls | the flash tier | 25K → 3K each | ~$0.016 at the Nov measurements |
| 2 code reviews | *session model* | 50K → 5K each | ~$0.012 |
| **Build total** | | | **~$0.12** |

The review line is now the only one that moves with the session: ~$0.012 on the cheap default
(the flash tier), ~$0.025 on the `plan` preset (`deepseek-v4-pro`), ~$1.20 if you deliberately
run the session on `openai/gpt-5.6-sol`. That variability is Ceiling working as intended — the
reviewer costs what the session costs.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---------|-------------|-----|
| Preset not found | Model ID doesn't exist on OpenRouter | Check `curl -s https://openrouter.ai/api/v1/models \| jq '.data[].id' \| grep <model-id>` |
| Sub-agent fails with "model not found" | Build skill references a model not in Pi's registry | Set the model in `models.json` as an override |
| High costs | Using Opus for everything | Switch default model to V4 Pro, only use deep-think preset for hard problems |
| Slow responses | Thinking level too high on cheap models | Lower thinkingLevel to "low" or "off" for worker/search presets |
