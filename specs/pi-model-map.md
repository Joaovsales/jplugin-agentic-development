---
implementation_paths:
  - config/pi-models.toml
  - scripts/pi-models
  - scripts/pi_models/**
  - PI_SETUP.md
  - README.md
  - install.sh
  - .agents/references/model-routing.md
  - tests/test-pi-models.sh
  - tests/test-model-tiers.sh
  - tests/test-install-sh.sh
---

# Spec: Pi Model Map

## Problem

The plugin was the source of truth for which model every Pi role ran on: the IDs lived
only in `PI_SETUP.md`'s copy-paste JSON blocks, so changing a model meant editing the
plugin and opening a PR. Every operator who wanted a different model either forked the
page or hand-edited three copies of it (`settings.json`, `presets.json`, `AGENTS.md`),
and none of those copies could be checked.

The plugin now ships its defaults in one machine-readable file and reads the operator's
override over them. Codex is out of scope: `config/agent-policy.toml` plus
`scripts/agent-policy` already own Codex's map, and their schema is tier/rank-shaped
around Codex's own model IDs.

## Behavior

- `config/pi-models.toml` is the plugin's default `pi-subagents` model map: `default`
  (`subagents.defaultModel`), the three caps, and one entry per builtin carrying
  `model`, an optional `thinking` and `disabled`. It is the one home for the plugin's
  default Pi model IDs, in three tables — `[subagents]` for `settings.json`'s
  `subagents` block, `[session]` for that file's `defaultModel` and
  `defaultThinkingLevel`, and `[presets]` for `presets.json`'s per-preset `model` and
  `thinkingLevel`. `[subagents]` also holds `planner`, the planner model a dispatch passes
  as a per-run `model` (model-routing.md § *Rules*); `show` reports it, `render` omits it,
  and it is set in a file, never from the environment. The flash tier (default, `worker`, `scout`, `context-builder`,
  `researcher`, and the `code`/`search`/`worker` presets) is
  `openrouter/deepseek/deepseek-v4.1-flash-1214`.
- An operator overrides any key without editing the plugin, highest precedence first:
  environment (`JPLUGIN_PI_MODEL`, `JPLUGIN_PI_MODEL_<AGENT>` where `-` becomes `_`,
  `JPLUGIN_PI_MODELS_FILE`) > the local file
  `${XDG_CONFIG_HOME:-$HOME/.config}/jplugin/pi-models.toml` > the plugin default. The
  environment covers the sub-agents default and the agent models; `[session]` and
  `[presets]` are set in the file.
- The local file is **merged** into the default key by key, so it only needs the keys it
  changes: an agent, `[session]` or `[presets.<name>]` entry it names keeps the plugin's
  other keys. An entry the plugin's map does not name — the operator's own preset or
  builtin — must carry its own model.
- `python3 scripts/pi-models show` prints the effective map and the layer that answered
  each key; `python3 scripts/pi-models render` prints the `subagents` block for
  `~/.pi/agent/settings.json`.
- `PI_SETUP.md` § Settings documents the override in one paragraph and prints the
  rendered block; `README.md` names the file next to the Codex policy.

## Inputs

- `config/pi-models.toml` — the plugin default, `schema_version = 1`.
- An optional local file of the same shape, holding any subset of the keys.
- The environment variables named above.

## Outputs

- `show`: JSON — `default`, `limits`, `agents`, `session`, `presets`, `notes` (rows for an
  agent or preset the plugin's map does not name) and `sources` for the scalar keys. Each
  entry carries its keys plus `sources`, one per key, each `env:<VAR>` or `file:<path>`, so
  a key the local file did not name is not credited to it.
- `render`: JSON — the `subagents` block, in the order `PI_SETUP.md` prints it.
- Process exit `0` on success, `2` with one `pi-models: <reason>` line on refusal.

## Edge Cases

- No local file at the default path is the ordinary state and is not an error.
- A path the operator *named* (`--local`, `$JPLUGIN_PI_MODELS_FILE`) that is not there
  is refused, never silently replaced by the plugin default.
- A local `[subagents.agents.<name>]` entry is merged into the plugin's entry for that
  agent: `[subagents.agents.reviewer]` carrying only `thinking` keeps the `inherit` that
  makes it a Ceiling role, and a model-only `scout` entry keeps `thinking = "off"`.
  `disabled = true` in the local file drops the model; `disabled = false` plus a model
  re-enables an agent the plugin disables.
- An environment override replaces only the model and keeps the entry's other keys, and
  it refuses an entry the file disabled. A file entry naming a model or thinking level for
  an agent the *plugin* disables is refused the same way, with how to enable it
  (`disabled = false`); a single table naming `disabled = true` beside a model is refused
  too, because either half would silently win.
- An agent's `model` is a provider-qualified id or the literal `inherit`. `disabled` is
  the boolean on the entry, never a model name: pi-subagents reads `model` as a plain
  string and would dispatch `"disabled"`.
- An unknown key at any level (`defalt`, `thinkng`, `defaultt`, `modle`, an unknown cap),
  an agent entry that names no model and is not disabled, a preset the map does not name
  without a model, a `[session]` that resolves with no default, an unknown
  `schema_version`, a per-agent variable naming no agent, and a model that is not an id
  are each refused with exit 2 rather than ignored. `thinking` is not checked against a
  fixed list, because the DeepSeek families disagree on the map and a new one must not
  be refused.
- A local file that is not valid UTF-8 is a refusal with exit 2, not a traceback.

## Decisions

| Decision | Why | Alternative rejected |
|----------|-----|----------------------|
| A second file in `config/`, not a new config layer | `config/agent-policy.toml` + `scripts/agent-policy` already ARE the repo's config layer; Pi's map is the Pi side of it | Extending `agent-policy.toml`'s `[tiers.*]`/`[providers.codex.models.*]` schema with a second provider, which would rewrite the validator, the renderer and the doctor for one harness's sake |
| Precedence env > local file > plugin default | The environment is the shortest-lived, most explicit layer; a checked-in default must lose to both | Env-only, which cannot hold a per-agent map; a plugin-side default with no override, which is the bug |
| `render` prints, never writes `~/.pi/agent/settings.json` | That file holds unrelated user keys; a merge would have to own them | A `--write` that merges into the user's settings |
| The map owns the session default and the preset models too | An id the operator pastes from the page but the map does not hold is a second home, and the operator's override stops at the page | Leaving `[session]` and `[presets]` as page prose, which is what made the first draft's "single source" claim false |
| A local entry merges field by field, never replaces | Replace semantics let a one-key edit (`thinking` alone) silently drop `model: inherit` and demote a Ceiling reviewer to the flash default | Replace-whole, documented — a footgun that fails silent |
| Every machine-read id in `PI_SETUP.md` is pinned to the map by a test | A doc block or a table is a copy; the pin is what keeps the copy from going stale | Claiming the whole page is pinned, which the round-2 review showed it was not — the three id tables went unchecked while the page promised they were |
| `render` prints the `subagents` block; `show` reports session and preset overrides | One command printing three files' fragments would need a mode per file; `show` already answers "what is effective and who set it" | A `render --session`/`--presets` pair, and a page that leaves the operator to discover it — which it did until round 2 |
| The audit's fixed-by-architecture IDs stay fixed | `reviewer` must stay `inherit` (the Pi spelling of Ceiling); the planner floor is a per-run `model` taken from `subagents.planner`, never an agent pin that would cap a stronger session (#680); `config/agent-policy.toml`'s Codex IDs and `token_cost.py`'s price table are not routing decisions | Making every ID in the repo operator-configurable |

## Acceptance Criteria

- AC1: `config/pi-models.toml` declares the flash tier as
  `openrouter/deepseek/deepseek-v4.1-flash-1214` and keeps `reviewer` on `inherit`,
  `planner` as `openrouter/deepseek/deepseek-v4-pro` with no agent pinned to it;
  `python3 scripts/pi-models render` prints that map.
- AC2: with nothing configured (empty `XDG_CONFIG_HOME`, no variable) `render` and
  `show` exit 0 and return the plugin default, including the caps and `planner`.
- AC3: the local file overrides the plugin default, the environment overrides the local
  file — per agent too — `$JPLUGIN_PI_MODELS_FILE` is the file that is read, and each
  layer is named as the source.
- AC4: a local file naming only some keys leaves the others at the plugin default, and
  an agent entry it names keeps the plugin's other keys (`reviewer` keeps `inherit`).
- AC5: a missing path the operator named exits 2 with `model map not found`.
- AC6: every machine-read copy of an id in `PI_SETUP.md` — the three JSON blocks, the
  AGENTS.md example's four lines, and the three id tables (§ 3's *Model Options by Tier*,
  § *Tier rationale*, § *How Build Skill Sub-Agent Routing Works*) — equals what the map
  resolves to, and a drifted copy or a dropped table fails the check with what differs.
- AC6b: an unknown key, an agent entry with no model, `model = "disabled"`, a
  per-agent variable naming no agent, an override of a disabled agent (by variable or by
  file), and an undecodable local file are each refused with exit 2 and a reason.
- AC8: a local `[session]` or `[presets.<name>]` table merges into the plugin's entry —
  a thinking-only table keeps the plugin's model — and a session that resolves with no
  default is refused. Five mutations of that path (replace instead of merge, ignore a
  local session, ignore a local preset, accept a session with no default, accept an
  unknown key in either table) each fail the suite.
- AC9: `show` reports provenance per key, and lists an agent or preset the plugin's map
  does not name under `notes`.
- AC7: `PI_SETUP.md` § Settings states the precedence and the local-file shape;
  `README.md` names `config/pi-models.toml` beside the Codex policy.

## Implementation Paths

- `config/pi-models.toml` — the default map.
- `scripts/pi-models`, `scripts/pi_models/**` — `load_map`, `effective`, `render`, the CLI.
- `tests/test-pi-models.sh` — AC1–AC7; every path assertion goes through `arg_path` and a
  JSON escape, so the same assert holds on Git Bash's `C:\...` form and on Linux.
- `tests/test-model-tiers.sh` — the pin that `PI_SETUP.md` and `model-routing.md` name the map.
- `tests/test-install-sh.sh` — clears `PI_CODING_AGENT_DIR` beside `CODEX_HOME`, so the
  installer fixtures never read the runner's real `~/.pi/agent/agents`.
- `PI_SETUP.md`, `README.md` — the operator-facing paragraph and the drift-pinned ids.
- `install.sh`, `.agents/references/model-routing.md` — the owner pointer, which named
  `PI_SETUP.md` as the home of the ids before the map existed.
