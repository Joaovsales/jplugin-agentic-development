---
implementation_paths:
  - config/pi-models.toml
  - scripts/pi-models
  - scripts/pi_models/**
  - PI_SETUP.md
  - README.md
  - tests/test-pi-models.sh
  - tests/test-model-tiers.sh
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
  default Pi model IDs; the flash tier (default, `worker`, `scout`, `context-builder`,
  `researcher`) is `openrouter/deepseek/deepseek-v4.1-flash-1214`.
- An operator overrides any key without editing the plugin, highest precedence first:
  environment (`JPLUGIN_PI_MODEL`, `JPLUGIN_PI_MODEL_<AGENT>` where `-` becomes `_`,
  `JPLUGIN_PI_MODELS_FILE`) > the local file
  `${XDG_CONFIG_HOME:-$HOME/.config}/jplugin/pi-models.toml` > the plugin default.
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

- `show`: JSON — `default`, `limits`, and per agent its keys plus `source`, one of
  `env:<VAR>`, `file:<path>` or the plugin's own path.
- `render`: JSON — the `subagents` block, in the order `PI_SETUP.md` prints it.
- Process exit `0` on success, `2` with one `pi-models: <reason>` line on refusal.

## Edge Cases

- No local file at the default path is the ordinary state and is not an error.
- A path the operator *named* (`--local`, `$JPLUGIN_PI_MODELS_FILE`) that is not there
  is refused, never silently replaced by the plugin default.
- A local `[subagents.agents.<name>]` entry replaces the plugin's entry for that agent
  whole, so an operator can enable the disabled `advisor` by giving it a model.
- An environment override replaces only the model and keeps the entry's other keys
  (`scout` keeps `thinking = "off"`); it refuses an entry the file disabled.
- A `model` that is neither `inherit`, `disabled` nor a provider-qualified id is
  refused with exit 2 rather than dispatched. `thinking` is not checked against a fixed
  list, because the DeepSeek families disagree on the map and a new one must not be
  refused.
- An unknown `schema_version` or an unknown `subagents.limits` key is refused.

## Decisions

| Decision | Why | Alternative rejected |
|----------|-----|----------------------|
| A second file in `config/`, not a new config layer | `config/agent-policy.toml` + `scripts/agent-policy` already ARE the repo's config layer; Pi's map is the Pi side of it | Extending `agent-policy.toml`'s `[tiers.*]`/`[providers.codex.models.*]` schema with a second provider, which would rewrite the validator, the renderer and the doctor for one harness's sake |
| Precedence env > local file > plugin default | The environment is the shortest-lived, most explicit layer; a checked-in default must lose to both | Env-only, which cannot hold a per-agent map; a plugin-side default with no override, which is the bug |
| `render` prints, never writes `~/.pi/agent/settings.json` | That file holds unrelated user keys; a merge would have to own them | A `--write` that merges into the user's settings |
| Session presets stay in the operator's `presets.json` | A preset is the *session* model, not a role; `PI_SETUP.md` shows them as an example | Folding presets into the map, which would put the session's model under the plugin's default |
| `PI_SETUP.md`'s block is pinned to the render output by a test | A doc block is a copy; the pin is what keeps the copy from going stale | Leaving the page as the only home, which is what it was |
| The audit's fixed-by-architecture IDs stay fixed | `oracle` must stay on the planner model (a floor `inherit` cannot express) and `reviewer` must stay `inherit` (the Pi spelling of Ceiling); `config/agent-policy.toml`'s Codex IDs and `token_cost.py`'s price table are not routing decisions | Making every ID in the repo operator-configurable |

## Acceptance Criteria

- AC1: `config/pi-models.toml` declares the flash tier as
  `openrouter/deepseek/deepseek-v4.1-flash-1214` and keeps `reviewer` on `inherit`,
  `oracle` pinned to `openrouter/deepseek/deepseek-v4-pro`, and `advisor` disabled;
  `python3 scripts/pi-models render` prints that map.
- AC2: with nothing configured (empty `XDG_CONFIG_HOME`, no variable) `render` and
  `show` exit 0 and return the plugin default.
- AC3: the local file overrides the plugin default, the environment overrides the local
  file, and each layer is named as the source.
- AC4: a local file naming only some keys leaves the others at the plugin default.
- AC5: a missing path the operator named exits 2 with `model map not found`; a bare
  alias, an unknown `schema_version`, an unknown cap and a model on a disabled entry
  each exit 2 with their reason.
- AC6: `PI_SETUP.md`'s `subagents` JSON block equals `render`'s output, and a drifted
  copy fails the check.
- AC7: `PI_SETUP.md` § Settings states the precedence and the local-file shape;
  `README.md` names `config/pi-models.toml` beside the Codex policy.

## Implementation Paths

- `config/pi-models.toml` — the default map.
- `scripts/pi-models`, `scripts/pi_models/**` — `load_map`, `effective`, `render`, the CLI.
- `tests/test-pi-models.sh` — AC1–AC7.
- `tests/test-model-tiers.sh` — the pin that `PI_SETUP.md` names the map.
- `PI_SETUP.md`, `README.md` — the operator-facing paragraph and the drift-pinned block.
