"""The Pi model map: plugin defaults with the operator's overrides layered on top.

One file holds the plugin's default Pi model IDs (`config/pi-models.toml`), and an
operator changes them without editing it. Precedence, highest first:

  1. environment — `JPLUGIN_PI_MODEL` (the sub-agents default), `JPLUGIN_PI_MODEL_<AGENT>`
     (one agent's model), `JPLUGIN_PI_MODELS_FILE` (another file instead of the local one);
  2. the operator's local file, `${XDG_CONFIG_HOME:-$HOME/.config}/jplugin/pi-models.toml`,
     merged key by key over the plugin default;
  3. the plugin default.

`effective()` resolves one key at a time and records which layer answered, so `show`
prints the provenance and a stale override is visible rather than guessed. An entry
the layer does not name keeps the plugin's value: a local `[subagents.agents.reviewer]`
carrying only `thinking` leaves the `inherit` that makes it a Ceiling role.

The environment covers the sub-agents default and the agent models; `subagents.planner`
and the `[session]` and `[presets]` entries are set in the file only.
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
TOP_KEYS = ("schema_version", "subagents", "session", "presets")
SUBAGENTS_KEYS = ("default", "planner", "limits", "agents")
AGENT_KEYS = ("model", "thinking", "disabled")
SESSION_KEYS = ("default", "thinking")
PRESET_KEYS = ("model", "thinking")
# `inherit` resolves the parent session model — the Pi spelling of the Ceiling
# tier. It is the one non-id value accepted, and only as an agent's model: a
# session or preset model that is not an id cannot be dispatched at all.
INHERIT = "inherit"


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
    except (OSError, tomllib.TOMLDecodeError, UnicodeDecodeError) as exc:
        raise ConfigError(f"cannot read model map {path}: {exc}") from exc


def _refuse_unknown(keys, known, where: str, path: Path) -> None:
    for key in keys:
        if key not in known:
            raise ConfigError(
                f"{path}: unknown {where} key {key!r} (accepted: {', '.join(sorted(known))})")


def _check_id(value: object, where: str) -> str:
    """A provider-qualified model id: `provider/model`, every part non-empty."""
    if not isinstance(value, str) or not value.strip():
        raise ConfigError(f"{where}: model must be non-empty text")
    model = value.strip()
    if model == "disabled":
        raise ConfigError(
            f"{where}: {model!r} is not a model; disable the entry with `disabled = true`")
    if model == INHERIT:
        raise ConfigError(f"{where}: {INHERIT!r} is only valid as an agent's model")
    parts = model.split("/")
    if len(parts) < 2 or any(part == "" or any(ch.isspace() for ch in part) for part in parts):
        raise ConfigError(f"{where}: {model!r} is not a provider-qualified id (provider/model)")
    return model


def _check_agent_model(value: object, where: str) -> str:
    if isinstance(value, str) and value.strip() == INHERIT:
        return INHERIT
    return _check_id(value, where)


def _check_text(value: object, where: str, field: str) -> str:
    if not isinstance(value, str) or not value.strip():
        raise ConfigError(f"{where}.{field} must be non-empty text")
    return value.strip()


def _check_entry(name: str, entry: object, path: Path, kind: str) -> dict:
    """One `[subagents.agents.<name>]`, `[session]` or `[presets.<name>]` table."""
    where = f"{path}: {kind}.{name}" if name else f"{path}: {kind}"
    if not isinstance(entry, dict):
        raise ConfigError(f"{where} must be a table")
    if kind == "subagents.agents":
        _refuse_unknown(entry, AGENT_KEYS, f"subagents.agents.{name}", path)
        checked: dict = {}
        if "disabled" in entry:
            if not isinstance(entry["disabled"], bool):
                raise ConfigError(
                    f"{where}.disabled must be true or false, got {entry['disabled']!r}")
            checked["disabled"] = entry["disabled"]
        if "model" in entry:
            checked["model"] = _check_agent_model(entry["model"], f"{where}.model")
        if "thinking" in entry:
            checked["thinking"] = _check_text(entry["thinking"], where, "thinking")
        if not checked:
            raise ConfigError(f"{where} names nothing: set model, thinking or disabled")
        if checked.get("disabled") is True and len(checked) > 1:
            raise ConfigError(
                f"{where}: a disabled agent takes no model or thinking; drop them, or set "
                f"`disabled = false` to enable it")
        return checked
    known = SESSION_KEYS if kind == "session" else PRESET_KEYS
    _refuse_unknown(entry, known, kind if not name else f"{kind}.{name}", path)
    checked = {}
    if "default" in entry:
        checked["default"] = _check_id(entry["default"], f"{where}.default")
    if "model" in entry:
        checked["model"] = _check_id(entry["model"], f"{where}.model")
    if "thinking" in entry:
        checked["thinking"] = _check_text(entry["thinking"], where, "thinking")
    if not checked:
        # Name the keys this table accepts: `model` belongs to a preset, not to
        # `[session]`, which spells its model `default`.
        raise ConfigError(f"{where} names nothing: set {' or '.join(sorted(known))}")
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
    _refuse_unknown(raw, TOP_KEYS, "top-level", path)
    loaded: dict = {}

    subagents = raw.get("subagents")
    if subagents is not None:
        if not isinstance(subagents, dict):
            raise ConfigError(f"{path}: [subagents] must be a table")
        _refuse_unknown(subagents, SUBAGENTS_KEYS, "subagents", path)
        if "default" in subagents:
            loaded["default"] = _check_id(subagents["default"], f"{path}: subagents.default")
        if "planner" in subagents:
            loaded["planner"] = _check_id(subagents["planner"], f"{path}: subagents.planner")
        limits = subagents.get("limits", {})
        if not isinstance(limits, dict):
            raise ConfigError(f"{path}: [subagents.limits] must be a table")
        _refuse_unknown(limits, LIMIT_KEYS, "subagents.limits", path)
        for key, value in limits.items():
            if type(value) is not int or value <= 0:
                raise ConfigError(f"{path}: subagents.limits.{key} must be a positive integer")
        if limits:
            loaded["limits"] = dict(limits)
        agents = subagents.get("agents", {})
        if not isinstance(agents, dict):
            raise ConfigError(f"{path}: [subagents.agents] must be a table")
        for name, entry in agents.items():
            loaded.setdefault("agents", {})[name] = _check_entry(
                name, entry, path, "subagents.agents")

    if "session" in raw:
        loaded["session"] = _check_entry("", raw["session"], path, "session")

    presets = raw.get("presets")
    if presets is not None:
        if not isinstance(presets, dict):
            raise ConfigError(f"{path}: [presets] must be a table")
        for name, entry in presets.items():
            # No model required here: a preset the plugin's map already names is
            # merged, so a local `[presets.plan]` carrying only `thinking` keeps the
            # plugin's model. `effective` requires the *merged* entry to have one.
            loaded.setdefault("presets", {})[name] = _check_entry(name, entry, path, "presets")
    return loaded


def _refuse_unknown_env(environ: dict, agents: list[str]) -> None:
    """A variable naming no agent is a typo, not an override that did nothing."""
    known = {env_name(name) for name in agents}
    for key in sorted(environ):
        if key.startswith("JPLUGIN_PI_MODEL_") and key not in known and environ[key]:
            raise ConfigError(
                f"{key} overrides no agent (accepted: {', '.join(sorted(known))})")


def _merged_agent(name: str, base: dict, overlay: dict, local_path: Path,
                  defaults_path: Path) -> tuple[dict, dict]:
    """The plugin's entry with the local file's keys over it, and where each key came from."""
    # Disabled by the other file, and this one did not re-enable it (`disabled = false`).
    if base.get("disabled") is True and overlay.get("disabled") is not False:
        # A model or thinking level aimed at that agent would evaporate: the entry
        # renders as disabled either way. Say so instead of reporting the file as the
        # origin of a value nothing will dispatch.
        if set(overlay) - {"disabled"}:
            # Point at the operator's own file, never at the plugin's map: editing
            # that map is the thing this layer exists to spare them, and `disabled =
            # false` without a model there is refused as "names no model".
            raise ConfigError(
                f"subagents.agents.{name} is disabled in the plugin's map; add "
                f"`disabled = false` beside it in {local_path} to enable it")
    entry = {**base, **overlay}
    if entry.get("disabled") is True:
        return {"disabled": True}, {"disabled": f"file:{local_path if 'disabled' in overlay else defaults_path}"}
    entry.pop("disabled", None)
    if "model" not in entry:
        raise ConfigError(
            f"subagents.agents.{name} names no model: an entry needs one, or `disabled = true`")
    sources = {key: f"file:{local_path if key in overlay else defaults_path}" for key in entry}
    return entry, sources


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
        resolved["default"] = _check_id(default_env, "JPLUGIN_PI_MODEL")
        sources["default"] = "env:JPLUGIN_PI_MODEL"
    elif "default" in local:
        resolved["default"], sources["default"] = local["default"], f"file:{local_path}"
    elif "default" in defaults:
        resolved["default"], sources["default"] = defaults["default"], f"file:{defaults_path}"
    else:
        raise ConfigError(f"no default model: {defaults_path} names none and nothing overrides it")

    for candidate, path in ((local, local_path), (defaults, defaults_path)):
        if "planner" in candidate:
            resolved["planner"], sources["planner"] = candidate["planner"], f"file:{path}"
            break

    limits = {}
    for key in LIMIT_KEYS:
        for candidate, path in ((local, local_path), (defaults, defaults_path)):
            if key in candidate.get("limits", {}):
                limits[key] = candidate["limits"][key]
                sources[f"limits.{key}"] = f"file:{path}"
                break
    resolved["limits"] = limits

    names = list(dict.fromkeys([*defaults.get("agents", {}), *local.get("agents", {})]))
    _refuse_unknown_env(environ, names)
    agents = {}
    notes: list[str] = []
    for name in names:
        entry, key_sources = _merged_agent(
            name, defaults.get("agents", {}).get(name, {}), local.get("agents", {}).get(name, {}),
            local_path, defaults_path)
        from_env = environ.get(env_name(name))
        if from_env:
            if entry.get("disabled"):
                raise ConfigError(
                    f"{env_name(name)} names an agent the plugin's map disables; in "
                    f"{local_path} give {name} `disabled = false` and a `model` to enable it")
            entry = {**entry, "model": _check_agent_model(from_env, env_name(name))}
            key_sources["model"] = f"env:{env_name(name)}"
        if name not in defaults.get("agents", {}):
            notes.append(
                f"subagents.agents.{name} is not an agent the plugin's map names: it is added "
                f"to agentOverrides as given")
        agents[name] = {**entry, "sources": key_sources}
    resolved["agents"] = agents

    if "session" in defaults or "session" in local:
        session, key_sources = _merged(
            defaults.get("session", {}), local.get("session", {}), local_path, defaults_path)
        if "default" not in session:
            raise ConfigError(
                "[session] names no default model, and nothing else in the map names one")
        resolved["session"] = {**session, "sources": key_sources}
    if "presets" in defaults or "presets" in local:
        presets = {}
        for name in dict.fromkeys([*defaults.get("presets", {}), *local.get("presets", {})]):
            merged, key_sources = _merged(
                defaults.get("presets", {}).get(name, {}), local.get("presets", {}).get(name, {}),
                local_path, defaults_path)
            if "model" not in merged:
                raise ConfigError(
                    f"presets.{name} names no model: the map does not name this preset, "
                    f"so the file has to give it one")
            if name not in defaults.get("presets", {}):
                notes.append(
                    f"presets.{name} is not a preset the plugin's map names: it is reported "
                    f"here, and nothing in PI_SETUP.md ships it")
            presets[name] = {**merged, "sources": key_sources}
        resolved["presets"] = presets
    resolved["sources"] = sources
    resolved["notes"] = notes
    return resolved


def _merged(base: dict, overlay: dict, local_path: Path,
            defaults_path: Path) -> tuple[dict, dict]:
    """One `[session]` or `[presets.<name>]` entry: the file's keys over the plugin's,
    and where each key came from."""
    entry = {**base, **overlay}
    return entry, {key: f"file:{local_path if key in overlay else defaults_path}" for key in entry}


def render(resolved: dict) -> dict:
    """The `subagents` block for `~/.pi/agent/settings.json`, in the order the map lists agents."""
    block: dict = {"defaultModel": resolved["default"]}
    for key in LIMIT_KEYS:
        if key in resolved["limits"]:
            block[key] = resolved["limits"][key]
    block["agentOverrides"] = {
        name: {key: value for key, value in entry.items() if key != "sources"}
        for name, entry in resolved["agents"].items()
    }
    return block
