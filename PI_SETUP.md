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

**Cost rationale:** the session is the seat that is overwhelmingly *input* — reading files, tool results and context — and barely writes, so the input rate dominates its cost. Planning work moves the session to `v4-pro` through the `plan` preset rather than through this default. `deepseek-v4.1-flash-1214` is the newest Flash build and the one the build and scout roles run on; at the 2026-12-24 routed measurement it costs $0.09 in / $0.24 out per million. It is **not** the cheapest DeepSeek this page has measured on input — `v4-flash` was, at $0.0147 on 2026-11-15 — so measure before assuming it is the cheapest seat.

**Pin the dated snapshot, not the bare ID.** OpenRouter lists `deepseek/deepseek-v4.1-flash` (the
2026-09-10 build), `deepseek/deepseek-v4.1-flash-1017` (the 2026-10-17 build) and
`deepseek/deepseek-v4.1-flash-1214` (the 2026-12-14 build) as **separate models**. The bare ID is
not a floating alias and will not follow DeepSeek's `deepseek-flash` endpoint forward, so a config
left on it silently stays a release behind — and a config left on 1017 silently stays two behind.

**Every Pi id in this page is a default from `config/pi-models.toml`.** That file holds three
tables — `[subagents]` (the `settings.json` block § *Settings* prints), `[session]` (this section's
`defaultModel` and `defaultThinkingLevel`) and `[presets]` (§ 3's per-preset `model` and
`thinkingLevel`). `tests/test-pi-models.sh` compares every *machine-read* copy of those ids: the
three JSON blocks, the five `AGENTS.md` example lines, and the three tables — § 3's *Model Options
by Tier*, § *Tier rationale* and § *How Build Skill Sub-Agent Routing Works*'s role table. Prose
that restates an id in a sentence is not compared; when it and the map disagree, the map is right.
The operator overrides them without editing the plugin (§ Settings).

**Quote the routed price, not the catalog headline, and date it.** OpenRouter's model list shows
the *cheapest* endpoint, which is frequently not the provider your traffic lands on. A one-token
call carrying `"usage": {"include": true}` returns the `provider` that served it and the exact
cost; that is the number to put in a cost table, with the day it was measured. Every row below
names its provider and its date, and the `listed` rows are the provider's catalog price rather
than a routed measurement:

| Model | Provider | $/M in | $/M cache-read | $/M out | Measured |
|-------|----------|--------|----------------|---------|----------|
| `deepseek/deepseek-v4.1-flash-1214` (default) | Sail Research | $0.09 | $0.0006 | $0.24 | 2026-12-24, routed call |
| `deepseek/deepseek-v4.1-flash-1017` | Wafer | $0.066 | $0.0065 | $0.50 | 2026-11-15, routed call |
| `deepseek/deepseek-v4.1-flash` (Sept) | Wafer | $0.19 | $0.012 | $0.65 | 2026-11-15, routed call |
| `deepseek/deepseek-v4-pro` | Baidu | $0.2079 | $0.01722 | $0.4157 | 2026-11-15, routed call |
| `deepseek/deepseek-v4-pro` | Baidu | $1.69 | — | $3.38 | 2026-12-24, listed |
| `deepseek/deepseek-v4-pro-0813` | Wafer | $0.111 | $0.097 | $4.44 | 2026-11-15, routed call |
| `deepseek/deepseek-v4-flash` | Baidu | $0.0147 | $0.00294 | $0.0294 | 2026-11-15, routed call |
| `deepseek/deepseek-v4-flash` | Baidu | $0.14 | — | $0.28 | 2026-12-24, listed |

The 1214 row is the one that matters for the default, and it is also the rule's best example:
on 2026-12-24 the same id was listed on PrimaLabs' mxfp4 endpoint at $0.02/$0.10 while the routed
call landed on Sail Research at $0.09/$0.24. Budget with the routed number until a re-measured call
lands somewhere else — the planner rows show how far a provider's own price can move (Baidu's
listed `v4-pro` is 8× the routed measurement from five weeks earlier).

**Alternatives:**
| Model | $/M in → out | Trade-off |
|-------|--------------|-----------|
| `deepseek/deepseek-v4.1-flash-1214` | $0.09 → $0.24 (Sail, 2026-12-24) | **Default.** Newest Flash build; sparse thinking map (`off`/`low`/`high`/`max`) |
| `deepseek/deepseek-v4.1-flash-1017` | $0.066 → $0.50 (Wafer, 2026-11-15) | The previous default. Cheapest input and cache-read of the builds measured here |
| `deepseek/deepseek-v4-pro` | $0.21 → $0.42 (Baidu, 2026-11-15) | 3× the flash tier's input price and nearly 2× its output — the planner tier, better once a session writes a lot |
| `deepseek/deepseek-v4-pro-0813` | $0.11 → $4.44 (Wafer, 2026-11-15) | +45% on the coding index over `v4-pro` (38.7 → 56.1), but 5.6× the cache-read price — a cache-heavy session costs ~4× more per turn |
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
| Orchestrator | Planning, dispatch | `deepseek/deepseek-v4.1-flash-1214` | $0.09 (Sail, 2026-12-24) | `deepseek/deepseek-v4-pro` ($0.21, 2026-11-15) |
| Worker | Implementation | `deepseek/deepseek-v4.1-flash-1214` | $0.09 (Sail, 2026-12-24) | `deepseek/deepseek-v4-pro` ($0.21, 2026-11-15) |
| Explorer | Search, file reads | `deepseek/deepseek-v4.1-flash-1214` | $0.09 (Sail, 2026-12-24) | `deepseek/deepseek-v4-flash` ($0.0147, 2026-11-15) |
| Deep-think | Circuit breaker | `deepseek/deepseek-v4-pro` | $0.21 (Baidu, 2026-11-15) | `~anthropic/claude-opus-latest` ($5) |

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
Planner (per-run):      openrouter/deepseek/deepseek-v4-pro — `model` for a planner-floor review below planner tier, and for an escalated fix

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
| `reviewer` | Ceiling, some with a planner floor | the `/quality-gate` reviewer and tie-break, the adversarial, spec, design and security reviews, `/how` |
| `worker` | Builder, Reviewer | a delegated slice or fix; a test adequacy review |
| `scout` | Scout | codebase recon |
| `context-builder`, `researcher` | Scout | context gathering; web and docs research (needs `pi install npm:pi-web-access`) |

No builtin is dispatched at Planner tier: no job runs there, so planner-tier work runs in the
session (the `plan` preset).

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
> agent without a model in frontmatter or an override, so it stays at the Scout tier and
> never goes above it. A blanket default *stronger* than the tier a role needs is how the
> 2026-09-02 incident happened: an autonomous `/build` spawned 22 coding agents whose long
> turns re-read ~132k context each time, and 95% of a $25.45 burn was cache-read tokens,
> because the default made an expensive model the fallback for every unscoped agent. Since
> the flash tier is one id again (§ *Tier rationale*), `defaultModel` and the `worker`
> entry carry the **same** model on purpose; what still must not happen is either of them
> rising above that tier.

A tier the overrides leave out falls through to `defaultModel`, the Scout tier, so keep an
entry for every builtin the table above names. A settings file written from an earlier version
of this page disabled `worker` and `reviewer`; those builtins now carry the tiers, so
replace their `{ "disabled": true }` entries with the ones below.

```json
"subagents": {
  "defaultModel": "openrouter/deepseek/deepseek-v4.1-flash-1214",
  "globalConcurrencyLimit": 6,
  "maxSubagentDepth": 2,
  "maxSubagentSpawnsPerSession": 30,
  "agentOverrides": {
    "reviewer":        { "model": "inherit", "thinking": "high" },
    "worker":          { "model": "openrouter/deepseek/deepseek-v4.1-flash-1214" },
    "scout":           { "model": "openrouter/deepseek/deepseek-v4.1-flash-1214", "thinking": "off" },
    "context-builder": { "model": "openrouter/deepseek/deepseek-v4.1-flash-1214" },
    "researcher":      { "model": "openrouter/deepseek/deepseek-v4.1-flash-1214" }
  }
}
```

That block is not a second copy of anything: it is what `python3 scripts/pi-models render` prints
from `config/pi-models.toml`, and `tests/test-pi-models.sh` fails when the two drift apart. Paste
it **into** your existing `subagents` object rather than replacing the object: `render` prints only
the agents the map names, and an agent of your own (a `planner`, a `critic`) lives in your file
alone.

**Changing which model a role runs on is an operator edit, not a plugin edit.** The plugin's
defaults live in `config/pi-models.toml`; the operator overrides them without touching the
plugin. Precedence, highest first: an environment variable (`JPLUGIN_PI_MODEL` for `defaultModel`,
`JPLUGIN_PI_MODEL_<AGENT>` for one agent — `JPLUGIN_PI_MODEL_WORKER`, `JPLUGIN_PI_MODEL_SCOUT`,
and `context-builder` becomes `JPLUGIN_PI_MODEL_CONTEXT_BUILDER` — and `JPLUGIN_PI_MODELS_FILE` to
read the whole map from a file of your choosing instead), then the local file
`${XDG_CONFIG_HOME:-~/.config}/jplugin/pi-models.toml`, then the plugin default. The local file has
the same shape as `config/pi-models.toml` and is merged into it key by key, so it only needs the
keys you change: an entry you name keeps the plugin's other keys, which is why a
`[subagents.agents.reviewer]` carrying only `thinking` does **not** drop the `inherit` that makes
it a Ceiling role. `subagents.planner` and the `[session]` and `[presets]` tables are set in the
file (no variable reaches them):

```toml
# ~/.config/jplugin/pi-models.toml
schema_version = 1

[subagents]
default = "openrouter/deepseek/deepseek-v4.1-flash-1214"

[subagents.agents.worker]
model = "openrouter/deepseek/deepseek-v4.1-flash-1214"

[session]
default = "deepseek/deepseek-v4.1-flash-1214"

[presets.plan]
model = "deepseek/deepseek-v4-pro"
```

Run `python3 scripts/pi-models render` from your clone to print the block above with your values
folded in, and `python3 scripts/pi-models show` to see which layer answered each one (it prints
`env:JPLUGIN_PI_MODEL_WORKER`, `file:/home/…/.config/jplugin/pi-models.toml` or the plugin's own
path per key — each key of an entry carries its own — so a stale override is visible rather than
guessed). **`render` prints the `subagents` block only**: a `[session]` or `[presets]` override is
reported by `show` and has to be copied into the `defaultModel`/`presets.json` entry it belongs
to by hand. The same goes for `subagents.planner`: `render` omits it and dispatch reads the id from the
`Planner (per-run):` line of `~/.pi/agent/AGENTS.md`, so whoever overrides it in the local file must
update that line too. Nothing configured is the normal state: with no local file and no variable the
defaults apply unchanged.

An agent's `model` accepts a provider-qualified id or the literal `inherit`, and an agent is
disabled with `disabled = true` — there is no model name for it, and a `model = "disabled"` is
refused, because pi-subagents reads `model` as a plain string and would dispatch it. A model aimed
at an agent the map disables is refused too (set `disabled = false` and give it a model to enable
one), as are a model that is not an id, an unknown key (`defalt`, `thinkng`) and a
`JPLUGIN_PI_MODEL_<AGENT>` naming no agent: every one exits 2 with the reason rather than doing
nothing quietly. A `[presets.<name>]` or `[subagents.agents.<name>]` entry the map does not name is
accepted if it carries a model — it is your own preset or builtin — and `show` lists it under
`notes`, because nothing else would mention it.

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

**A planner floor is a per-run `model`, not a pin.** The adversarial review, the `/quality-gate`
tie-break and `/spec-review`'s reviewer never run below planner tier. They dispatch `reviewer` in a
fresh context; when the session model is below planner tier the dispatch passes the planner model
(`subagents.planner` in `config/pi-models.toml`) as a per-run `model`, and otherwise it passes
nothing, so a stronger session is not capped. The session learns the id from the
`Planner (per-run):` line of its `~/.pi/agent/AGENTS.md` (§ *Global Agent Rules*), so add that
line to a file written from an earlier version of this page. An `agentOverrides` entry such a
settings file carries for a builtin the block above no longer names is not dispatched and can be
deleted. See `.agents/references/model-routing.md` § *Floors* and § *Rules*.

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
| Plan | `deepseek/deepseek-v4-pro` | $0.21 → $0.42 (Baidu, 2026-11-15) | 1M context, thinking off/high/xhigh, `xhigh` available — and 48× cheaper on input than the `openai/gpt-6-astra` it replaced at that measurement |
| Build / debug | `deepseek/deepseek-v4.1-flash-1214` | $0.09 → $0.24 (Sail, 2026-12-24) | Newest Flash build; one id for the flash tier, so the input/output split note below no longer splits anything |
| Review / escalation | *inherits the session model* | session | True Ceiling: runs at whatever the session pays for, exactly as on Claude Code |
| Adversarial gate (Ceiling, planner floor) | `deepseek/deepseek-v4-pro` | $0.21 → $0.42 | The floor: passed per run only when the session is below planner tier; a stronger session is inherited |
| Scout / context / docs | `deepseek/deepseek-v4.1-flash-1214` | $0.09 → $0.24 (Sail, 2026-12-24) | Same id as Build: the flash tier, which reads heavily and writes little |

**No cross-family check remains.** The Ceiling reviews were on `openai/gpt-5.6-sol` precisely because
it was a different family from the Builder model, so a reviewer could not inherit the implementer's
priors. That is traded away here — 200× on input and 48× on output — leaving the review gate
independent by *role* only. Restoring it costs one entry: pointing `reviewer` back at
`openai/gpt-5.6-sol` (or at `moonshotai/kimi-k3`, $0.20 → $10.56).

**The flash tier is one id again, and that is a default to re-check, not a law.** The measured
builds split by direction: `deepseek-v4.1-flash-1017` has the lowest input ($0.066) and cache-read
($0.0065) prices, but a 17× higher output price than `deepseek-v4-flash` ($0.50 vs $0.0294), so
read-heavy roles (scout, context-builder, researcher) took the former and the write-heavy `worker`
took the latter. The default map now points both at `deepseek-v4.1-flash-1214`, which at the
2026-12-24 routed measurement costs $0.09 in / $0.24 out — near the 1017 build's input price and
half its output price. That measurement covers one provider on one day (§ 1 shows the same id
listed at a fifth of the price on another endpoint), so if a re-measured call shows the high output
price, the split argument comes back — and it is a one-line change in `config/pi-models.toml` or in
the operator's own `~/.config/jplugin/pi-models.toml`, not an edit to a doc table. No role should
be on the bare `v4.1-flash` ID: the dated builds measured here supersede it on all three
dimensions.

Thinking levels are **not uniform across the DeepSeek family** and the maps are sparse:
`v4-pro` and `v4-flash` accept `off`/`high`/`xhigh` only; the dated `v4.1-flash` builds (1017 and
1214) accept `off`/`low`/`high`/`max`. Neither accepts `medium`. A preset or override asking for an
unmapped level has no defined behaviour.

## How Build Skill Sub-Agent Routing Works

**`config/pi-models.toml` is the single source of the Pi model IDs.** `.agents/references/model-routing.md` and `/build` name tiers
only and point here; this page is what that file resolves to — its `[subagents]` block, its
`[session]` default and its `[presets]` — so a model release touches one file instead of three,
and `tests/test-pi-models.sh` fails when a pinned copy drifts: the three JSON blocks, the
`AGENTS.md` example and the three id tables listed in § 1. A sentence elsewhere on this page that
quotes an id is commentary the test does not read. If you find an OpenRouter ID in
`model-routing.md` or `/build`, delete it rather than updating it. The operator's override never
requires editing either file.

Model ID per sub-agent role:

| Role | Agent | OpenRouter Model ID | $/M in → out |
|------|-------|--------------------|--------------|
| Planning / architecture | the session (`plan` preset) | `deepseek/deepseek-v4-pro` | $0.21 → $0.42 |
| Coding and fixing; test adequacy review | `worker` | `deepseek/deepseek-v4.1-flash-1214` | $0.09 → $0.24 (Sail, 2026-12-24) |
| Escalated fix (a stalled fix's reset) | `worker`, per-run `model` | `deepseek/deepseek-v4-pro` | $0.21 → $0.42 |
| Highest-stakes review (Ceiling) | `reviewer` | `"model": "inherit"` on Pi; *omit* on Claude Code; `inherit_model = true` on Codex | session |
| Adversarial gate (Ceiling, planner floor) | `reviewer`, per-run `model` below the floor | session; `deepseek/deepseek-v4-pro` below planner tier | session; $0.21 → $0.42 below planner tier |
| Search / recon | `scout` | `deepseek/deepseek-v4.1-flash-1214` | $0.09 → $0.24 (Sail, 2026-12-24) |

On Claude Code these are passed to the Agent tool when dispatching sub-agents — **except Ceiling-tier
roles, which take no `model` at all** so they inherit the session model (see `.agents/references/model-routing.md`). On Pi they resolve from `subagents.agentOverrides` (see previous section), where Ceiling roles
keep an explicit `inherit` entry, because omission there falls through to `defaultModel` rather than to the
session model. Each sub-agent runs
independently with its own model and context.

Ceiling exists because pinning the highest-stakes reviewers *caps* them: an Opus session reviewed by a
cheaper model is a worse review than the session already paid for. The adversarial review is the one
job with a **floor** as well — never below planner tier, since it is the adversarial gate of last resort.

**Escalation:** When a fix stalls on the build-tier model (`deepseek-v4.1-flash-1214`) and its one reset is the escalated fix (`/build` § *When the evidence stops changing*), the escalated attempt runs on `deepseek-v4-pro` — a genuine rank increase, never the model that stalled. If that stalls too, `/build` ends the slice with a `> Blocked:` line naming what was tried.

## Cost Estimate

Tokens are per agent, in → out. The flash rows use the only 1214 measurement this page has —
$0.09 in / $0.24 out per million, Sail Research, 2026-12-24 — which is **8.2× the output price**
the previous flash default carried in this table, so a total computed from the old rows understates
the builder. The planner rows are given both ways, because the provider's listed price on
2026-12-24 is 8× the routed measurement from five weeks earlier: re-measure with the one-token call
before quoting a total.

| Build phase | Model | Tokens | Cost |
|------------|-------|--------|------|
| 4 coding agents | the flash tier | 100K → 20K each | ~$0.055 |
| 2 planner-tier passes (plan; adversarial review on a flash session) | `deepseek-v4-pro` | 150K → 20K each | ~$0.08 routed (2026-11-15) · ~$0.64 listed (Baidu, 2026-12-24) |
| 5 search calls | the flash tier | 25K → 3K each | ~$0.015 |
| 2 code reviews | *session model* | 50K → 5K each | ~$0.011 on the flash default |
| **Build total** | | | **~$0.16** at the 2026-11-15 planner route · **~$0.72** at the listed Baidu price |

The review line is now the only one that moves with the session: ~$0.011 on the flash default,
~$0.025 on the `plan` preset at the 2026-11-15 routed planner price ($0.21/$0.42) — $0.20 at the
listed Baidu price of 2026-12-24 — and ~$1.20 if you deliberately run the session on
`openai/gpt-5.6-sol`. That variability is Ceiling working as intended — the reviewer costs what the
session costs.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---------|-------------|-----|
| Preset not found | Model ID doesn't exist on OpenRouter | Check `curl -s https://openrouter.ai/api/v1/models \| jq '.data[].id' \| grep <model-id>` |
| Sub-agent fails with "model not found" | Build skill references a model not in Pi's registry | Set the model in `models.json` as an override |
| High costs | Using Opus for everything | Switch default model to V4 Pro, only use deep-think preset for hard problems |
| Slow responses | Thinking level too high on cheap models | Lower thinkingLevel to "low" or "off" for worker/search presets |
