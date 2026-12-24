"""The Pi model map: plugin defaults with the operator's overrides layered on top.

One file holds the plugin's default Pi model IDs (`config/pi-models.toml`), and an
operator changes them without editing it. Precedence, highest first:

  1. environment — `JPLUGIN_PI_MODEL` (the default model), `JPLUGIN_PI_MODEL_<AGENT>`
     (one agent), `JPLUGIN_PI_MODELS_FILE` (another file instead of the local one);
  2. the operator's local file, `${XDG_CONFIG_HOME:-$HOME/.config}/jplugin/pi-models.toml`;
  3. the plugin default.

`effective()` resolves one key at a time and records which layer answered, so
`show` can print the provenance and a stale override is visible rather than guessed.
"""

from __future__ import annotations

import os
from pathlib import Path

try:
    import tomllib
except ModuleNotFoundError as exc:  # pragma: no cover - Python 3.11 is the floor
    raise SystemExit("pi-models: Python 3.11 or newer is required") from exc

DEFAULT_MAP = Path(__file__).resolve().parents[2] / "config/pi-models.toml"
LIMIT_KEYS = ("globalConcurrencyLimit", "maxSubagentDepth", "maxSubagentSpawnsPerSession")
# `inherit` resolves the parent session model, the Pi spelling of the Ceiling
# tier; `disabled` removes the builtin. Neither is a provider-qualified id.
LITERAL_MODELS = ("inherit", "disabled")


class ConfigError(ValueError):
    """The model map cannot be read or names a value that cannot be dispatched."""


def env_name(agent: str) -> str:
    """The environment variable that overrides one agent's model."""
    return "JPLUGIN_PI_MODEL_" + agent.upper().replace("-", "_")


def default_local_path(environ: dict | None = None) -> Path:
    """The operator's local map: `$JPLUGIN_PI_MODELS_FILE`, else the XDG config dir."""
    environ = os.environ if environ is None else environ
    configured = environ.get("JPLUGIN_PI_MODELS_FILE")
    if configured:
        return Path(configured)
    config_home = environ.get("XDG_CONFIG_HOME") or str(Path.home() / ".config")
    return Path(config_home) / "jplugin" / "pi-models.toml"


def _read(path: Path) -> dict:
    try:
        with Path(path).open("rb") as stream:
            return tomllib.load(stream)
    except (OSError, tomllib.TOMLDecodeError) as exc:
        raise ConfigError(f"cannot read model map {path}: {exc}") from exc


def _check_model(value: object, where: str) -> str:
    if not isinstance(value, str) or not value.strip():
        raise ConfigError(f"{where}: model must be non-empty text")
    model = value.strip()
    if model in LITERAL_MODELS or "/" in model:
        return model
    raise ConfigError(
        f"{where}: model {model!r} is neither {LITERAL_MODELS[0]!r}, "
        f"{LITERAL_MODELS[1]!r}, nor a provider-qualified id (provider/model)"
    )


def _check_agent(name: str, entry: object) -> dict:
    where = f"subagents.agents.{name}"
    if not isinstance(entry, dict):
        raise ConfigError(f"{where} must be a table")
    checked: dict = {}
    if entry.get("disabled") is True:
        checked["disabled"] = True
    if "disabled" in entry and entry["disabled"] is not True:
        raise ConfigError(f"{where}.disabled must be true when present")
    if "model" in entry:
        checked["model"] = _check_model(entry["model"], f"{where}.model")
    if "thinking" in entry:
        thinking = entry["thinking"]
        if not isinstance(thinking, str) or not thinking.strip():
            raise ConfigError(f"{where}.thinking must be non-empty text")
        checked["thinking"] = thinking.strip()
    if not checked:
        raise ConfigError(f"{where} names nothing: set model, thinking or disabled")
    if checked.get("disabled") and len(checked) > 1:
        raise ConfigError(f"{where}: a disabled agent takes no model or thinking")
    return checked


def load_map(path: Path, *, required: bool = True) -> dict:
    """Read and validate one model map. A missing optional file is an empty map."""
    path = Path(path)
    if not path.exists():
        if required:
            raise ConfigError(f"model map not found: {path}")
        return {}
    raw = _read(path)
    if raw.get("schema_version") != 1:
        raise ConfigError(f"unsupported schema version in {path}: {raw.get('schema_version')!r}")
    subagents = raw.get("subagents")
    if not isinstance(subagents, dict):
        raise ConfigError(f"{path}: [subagents] must be a table")
    loaded: dict = {}
    if "default" in subagents:
        loaded["default"] = _check_model(subagents["default"], f"{path}: subagents.default")
    limits = subagents.get("limits", {})
    if not isinstance(limits, dict):
        raise ConfigError(f"{path}: [subagents.limits] must be a table")
    for key, value in limits.items():
        if key not in LIMIT_KEYS:
            raise ConfigError(f"{path}: unknown subagents.limits key {key!r}")
        if type(value) is not int or value <= 0:
            raise ConfigError(f"{path}: subagents.limits.{key} must be a positive integer")
    if limits:
        loaded["limits"] = dict(limits)
    agents = subagents.get("agents", {})
    if not isinstance(agents, dict):
        raise ConfigError(f"{path}: [subagents.agents] must be a table")
    for name, entry in agents.items():
        loaded.setdefault("agents", {})[name] = _check_agent(name, entry)
    return loaded


def effective(environ: dict | None = None, local_path: Path | None = None,
              defaults_path: Path = DEFAULT_MAP) -> dict:
    """The merged map plus the layer that answered each key."""
    environ = os.environ if environ is None else environ
    # A missing default path is the ordinary case. A path the operator named —
    # `--local` or $JPLUGIN_PI_MODELS_FILE — that is not there is an error, never
    # a silent fall back to the plugin default.
    named = local_path is not None or bool(environ.get("JPLUGIN_PI_MODELS_FILE"))
    local_path = default_local_path(environ) if local_path is None else Path(local_path)
    defaults = load_map(defaults_path)
    local = load_map(local_path, required=named)

    sources: dict = {}
    resolved: dict = {}

    default_env = environ.get("JPLUGIN_PI_MODEL")
    if default_env:
        resolved["default"] = _check_model(default_env, "JPLUGIN_PI_MODEL")
        sources["default"] = "env:JPLUGIN_PI_MODEL"
    elif "default" in local:
        resolved["default"], sources["default"] = local["default"], f"file:{local_path}"
    elif "default" in defaults:
        resolved["default"], sources["default"] = defaults["default"], f"file:{defaults_path}"
    else:
        raise ConfigError(f"no default model: {defaults_path} names none and nothing overrides it")

    limits = {}
    for key in LIMIT_KEYS:
        for candidate, path in ((local, local_path), (defaults, defaults_path)):
            if key in candidate.get("limits", {}):
                limits[key] = candidate["limits"][key]
                sources[f"limits.{key}"] = f"file:{path}"
                break
    resolved["limits"] = limits

    names = list(dict.fromkeys([*defaults.get("agents", {}), *local.get("agents", {})]))
    agents = {}
    for name in names:
        if name in local.get("agents", {}):
            entry, where = dict(local["agents"][name]), f"file:{local_path}"
        else:
            entry, where = dict(defaults.get("agents", {}).get(name, {})), f"file:{defaults_path}"
        from_env = environ.get(env_name(name))
        if from_env:
            # An environment override replaces the model and keeps the entry's
            # other keys (an agent's thinking level, say).
            entry = {**_without_model(entry, name), "model": _check_model(from_env, env_name(name))}
            where = f"env:{env_name(name)}"
        agents[name] = {**entry, "source": where}
    resolved["agents"] = agents
    resolved["sources"] = sources
    return resolved


def _without_model(entry: dict, name: str) -> dict:
    """The entry minus its model, refusing one that the environment cannot override."""
    kept = {key: value for key, value in entry.items() if key != "model"}
    if kept.get("disabled"):
        raise ConfigError(f"{env_name(name)} overrides a disabled agent; enable it in the file instead")
    return kept


def render(resolved: dict) -> dict:
    """The `subagents` block for `~/.pi/agent/settings.json`, key order as PI_SETUP.md prints it."""
    block: dict = {"defaultModel": resolved["default"]}
    for key in LIMIT_KEYS:
        if key in resolved["limits"]:
            block[key] = resolved["limits"][key]
    overrides = {}
    for name, entry in resolved["agents"].items():
        overrides[name] = {key: value for key, value in entry.items() if key != "source"}
    block["agentOverrides"] = overrides
    return block
