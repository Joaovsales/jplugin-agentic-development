#!/usr/bin/env python3
"""Validate celestial manifests and resolve Star Map inventory (specs/solar-system-viewer.md)."""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path
from typing import Any
from urllib.parse import urlparse

CELESTIAL_REL = "docs/map/celestial.json"
CATALOG_REL = "docs/map/moon-catalog.json"

ID_RE = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")
WORLD_KINDS = frozenset({"star", "planet", "dwarf_planet", "asteroid"})
ORBIT_KINDS = frozenset({"phase", "belt", "auxiliary"})
CANONICAL_PHASES = frozenset({"ideation", "plan", "build", "gate", "wrap"})
CANONICAL_GROUPS = frozenset({
    "core", "ideation", "plan", "build", "gate", "wrap", "routines", "investigate", "toolkit"
})
REQUIRED_PLANETS = (
    "mercury", "venus", "earth", "mars", "jupiter", "saturn", "uranus", "neptune"
)
REQUIRED_ORBITS = REQUIRED_PLANETS + ("belt", "auxiliary")

WORLD_KEYS = frozenset({"name", "kind", "group", "orbit", "rationale", "source_url"})
ORBIT_KEYS = frozenset({"name", "kind", "phase", "rationale"})
ALIAS_KEYS = frozenset({"name", "kind", "host", "target", "rationale", "source_url"})
ROLE_KEYS = frozenset({"host", "description", "tags"})
PARENT_KEYS = frozenset({"name", "kind", "source_url"})
MOON_KEYS = frozenset({"name", "parent", "source_url", "fact", "priority", "analogies"})
SEED_KEYS = frozenset({"role", "moon", "rationale"})
RETIRED_KEYS = frozenset({"moon", "released", "reason"})
REPLACEMENT_KEYS = frozenset({"new_id", "reason"})

PRIVATE_MARKERS = (
    "/home/", "/users/", "c:\\", "assetslibrary", "solar_system_assets_dir",
    "credits.md", "tasks/runs/", "tasks/sessions/", "tasks/solutions/",
)


class InventoryError(ValueError):
    """Raised when celestial or moon-catalog manifests or references fail validation."""


def _is_int(value: Any) -> bool:
    return isinstance(value, int) and not isinstance(value, bool)


def _reject_duplicate_keys(pairs: list[tuple[str, Any]]) -> dict[str, Any]:
    obj: dict[str, Any] = {}
    for key, val in pairs:
        if key in obj:
            raise InventoryError(f"Duplicate JSON key: {key!r}")
        obj[key] = val
    return obj


def _load_strict_json(path: Path) -> Any:
    if path.is_symlink() or not path.is_file():
        raise InventoryError(f"{path}: missing or symlinked manifest")
    try:
        raw = path.read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError) as exc:
        raise InventoryError(f"{path}: unreadable UTF-8 JSON: {exc}") from exc
    try:
        return json.loads(raw, object_pairs_hook=_reject_duplicate_keys)
    except (json.JSONDecodeError, InventoryError) as exc:
        raise InventoryError(f"{path}: malformed JSON: {exc}") from exc


def _req_str(value: Any, ctx: str) -> str:
    if not isinstance(value, str) or not value.strip():
        raise InventoryError(f"{ctx}: must be a nonempty string")
    low = value.lower()
    for marker in PRIVATE_MARKERS:
        if marker in low:
            raise InventoryError(f"{ctx}: prohibited private marker {marker!r}")
    return value


def _req_https(value: Any, ctx: str) -> str:
    text = _req_str(value, ctx)
    parsed = urlparse(text)
    if parsed.scheme != "https" or not parsed.netloc:
        raise InventoryError(f"{ctx}: expected https URL, got {text!r}")
    return text


def _req_slug(value: Any, ctx: str) -> str:
    text = _req_str(value, ctx)
    if not ID_RE.fullmatch(text):
        raise InventoryError(f"{ctx}: invalid slug ID {text!r}")
    return text


def _check_exact_keys(obj: Any, expected: frozenset[str], ctx: str) -> dict[str, Any]:
    if not isinstance(obj, dict):
        raise InventoryError(f"{ctx}: must be a JSON object")
    missing = expected - set(obj)
    extra = set(obj) - expected
    if missing:
        raise InventoryError(f"{ctx}: missing fields {sorted(missing)}")
    if extra:
        raise InventoryError(f"{ctx}: unlisted fields {sorted(extra)}")
    return obj


def manifests_present(repo: Path, tracked: set[str]) -> bool:
    """Return True if both celestial manifests are present, False if neither; raise if partial."""
    has_cel = CELESTIAL_REL in tracked and (repo / CELESTIAL_REL).exists()
    has_cat = CATALOG_REL in tracked and (repo / CATALOG_REL).exists()
    # Also detect untracked/symlinked partial file on disk
    disk_cel = (repo / CELESTIAL_REL).exists() or (repo / CELESTIAL_REL).is_symlink()
    disk_cat = (repo / CATALOG_REL).exists() or (repo / CATALOG_REL).is_symlink()
    if has_cel and has_cat:
        return True
    if not disk_cel and not disk_cat:
        return False
    raise InventoryError(
        f"Both {CELESTIAL_REL} and {CATALOG_REL} must be tracked and present together"
    )


def _validate_celestial(repo: Path) -> dict[str, Any]:
    path = repo / CELESTIAL_REL
    raw = _check_exact_keys(
        _load_strict_json(path),
        frozenset({"schema_version", "worlds", "orbits", "aliases"}),
        CELESTIAL_REL,
    )
    if not _is_int(raw["schema_version"]) or raw["schema_version"] != 1:
        raise InventoryError(f"{CELESTIAL_REL}: schema_version must be integer 1")

    orbits_raw = raw["orbits"]
    if not isinstance(orbits_raw, dict):
        raise InventoryError(f"{CELESTIAL_REL}.orbits: must be an object")
    if set(orbits_raw) != set(REQUIRED_ORBITS):
        raise InventoryError(
            f"{CELESTIAL_REL}.orbits: expected keys {sorted(REQUIRED_ORBITS)}, got {sorted(orbits_raw)}"
        )
    orbits: dict[str, dict[str, Any]] = {}
    for oid, item in orbits_raw.items():
        _req_slug(oid, f"{CELESTIAL_REL}.orbits key")
        rec = _check_exact_keys(item, ORBIT_KEYS, f"{CELESTIAL_REL}.orbits.{oid}")
        kind = _req_str(rec["kind"], f"{CELESTIAL_REL}.orbits.{oid}.kind")
        if kind not in ORBIT_KINDS:
            raise InventoryError(f"{CELESTIAL_REL}.orbits.{oid}.kind: invalid {kind!r}")
        phase = rec["phase"]
        if kind == "phase":
            if phase not in CANONICAL_PHASES:
                raise InventoryError(f"{CELESTIAL_REL}.orbits.{oid}.phase: invalid {phase!r}")
        elif phase is not None:
            raise InventoryError(f"{CELESTIAL_REL}.orbits.{oid}.phase: must be null for {kind}")
        orbits[oid] = {
            "name": _req_str(rec["name"], f"{CELESTIAL_REL}.orbits.{oid}.name"),
            "kind": kind,
            "phase": phase,
            "rationale": _req_str(rec["rationale"], f"{CELESTIAL_REL}.orbits.{oid}.rationale"),
        }

    worlds_raw = raw["worlds"]
    if not isinstance(worlds_raw, dict):
        raise InventoryError(f"{CELESTIAL_REL}.worlds: must be an object")
    worlds: dict[str, dict[str, Any]] = {}
    planet_orbits: set[str] = set()
    for wid, item in worlds_raw.items():
        _req_slug(wid, f"{CELESTIAL_REL}.worlds key")
        rec = _check_exact_keys(item, WORLD_KEYS, f"{CELESTIAL_REL}.worlds.{wid}")
        kind = _req_str(rec["kind"], f"{CELESTIAL_REL}.worlds.{wid}.kind")
        if kind not in WORLD_KINDS:
            raise InventoryError(f"{CELESTIAL_REL}.worlds.{wid}.kind: invalid {kind!r}")
        group = _req_str(rec["group"], f"{CELESTIAL_REL}.worlds.{wid}.group")
        if group not in CANONICAL_GROUPS:
            raise InventoryError(f"{CELESTIAL_REL}.worlds.{wid}.group: invalid {group!r}")
        orbit = rec["orbit"]
        if wid == "sun":
            if orbit is not None:
                raise InventoryError(f"{CELESTIAL_REL}.worlds.sun.orbit: must be null")
        else:
            if not isinstance(orbit, str) or orbit not in orbits:
                raise InventoryError(f"{CELESTIAL_REL}.worlds.{wid}.orbit: unknown orbit {orbit!r}")
        if wid in REQUIRED_PLANETS:
            if kind != "planet":
                raise InventoryError(f"{CELESTIAL_REL}.worlds.{wid}: must have kind 'planet'")
            if orbit in planet_orbits:
                raise InventoryError(f"{CELESTIAL_REL}.worlds.{wid}: duplicate planet track {orbit!r}")
            planet_orbits.add(orbit)
        worlds[wid] = {
            "name": _req_str(rec["name"], f"{CELESTIAL_REL}.worlds.{wid}.name"),
            "kind": kind,
            "group": group,
            "orbit": orbit,
            "rationale": _req_str(rec["rationale"], f"{CELESTIAL_REL}.worlds.{wid}.rationale"),
            "source_url": _req_https(rec["source_url"], f"{CELESTIAL_REL}.worlds.{wid}.source_url"),
        }
    missing_planets = sorted(set(REQUIRED_PLANETS) - set(worlds))
    if missing_planets:
        raise InventoryError(f"{CELESTIAL_REL}.worlds: missing required planets {missing_planets}")
    if "sun" not in worlds:
        raise InventoryError(f"{CELESTIAL_REL}.worlds: missing sun")

    aliases_raw = raw["aliases"]
    if not isinstance(aliases_raw, dict):
        raise InventoryError(f"{CELESTIAL_REL}.aliases: must be an object")
    aliases: dict[str, dict[str, Any]] = {}
    for aid, item in aliases_raw.items():
        _req_slug(aid, f"{CELESTIAL_REL}.aliases key")
        rec = _check_exact_keys(item, ALIAS_KEYS, f"{CELESTIAL_REL}.aliases.{aid}")
        if rec["kind"] != "shortcut":
            raise InventoryError(f"{CELESTIAL_REL}.aliases.{aid}.kind: must be 'shortcut'")
        host = _req_slug(rec["host"], f"{CELESTIAL_REL}.aliases.{aid}.host")
        if host not in worlds:
            raise InventoryError(f"{CELESTIAL_REL}.aliases.{aid}.host: unknown world {host!r}")
        aliases[aid] = {
            "name": _req_str(rec["name"], f"{CELESTIAL_REL}.aliases.{aid}.name"),
            "kind": "shortcut",
            "host": host,
            "target": _req_slug(rec["target"], f"{CELESTIAL_REL}.aliases.{aid}.target"),
            "rationale": _req_str(rec["rationale"], f"{CELESTIAL_REL}.aliases.{aid}.rationale"),
            "source_url": _req_https(rec["source_url"], f"{CELESTIAL_REL}.aliases.{aid}.source_url"),
        }

    return {"schema_version": 1, "worlds": worlds, "orbits": orbits, "aliases": aliases}


def _validate_catalog(repo: Path, worlds: dict[str, dict[str, Any]]) -> dict[str, Any]:
    path = repo / CATALOG_REL
    expected_top = frozenset({
        "schema_version", "roles", "parents", "moons",
        "seed", "retired", "replacements", "command_aliases",
    })
    raw = _check_exact_keys(_load_strict_json(path), expected_top, CATALOG_REL)
    if not _is_int(raw["schema_version"]) or raw["schema_version"] != 1:
        raise InventoryError(f"{CATALOG_REL}: schema_version must be integer 1")

    roles_raw = raw["roles"]
    if not isinstance(roles_raw, dict):
        raise InventoryError(f"{CATALOG_REL}.roles: must be an object")
    role_ids = set(roles_raw)
    roles: dict[str, dict[str, Any]] = {}
    for rid, item in roles_raw.items():
        _req_slug(rid, f"{CATALOG_REL}.roles key")
        rec = _check_exact_keys(item, ROLE_KEYS, f"{CATALOG_REL}.roles.{rid}")
        host = _req_slug(rec["host"], f"{CATALOG_REL}.roles.{rid}.host")
        if host not in worlds:
            raise InventoryError(f"{CATALOG_REL}.roles.{rid}.host: unknown world {host!r}")
        tags = rec["tags"]
        if not isinstance(tags, list) or not tags or not all(isinstance(t, str) for t in tags):
            raise InventoryError(f"{CATALOG_REL}.roles.{rid}.tags: must be nonempty string list")
        for tag in tags:
            if tag not in role_ids:
                raise InventoryError(f"{CATALOG_REL}.roles.{rid}.tags: unknown role tag {tag!r}")
        roles[rid] = {
            "host": host,
            "description": _req_str(rec["description"], f"{CATALOG_REL}.roles.{rid}.description"),
            "tags": list(tags),
        }

    parents_raw = raw["parents"]
    if not isinstance(parents_raw, dict):
        raise InventoryError(f"{CATALOG_REL}.parents: must be an object")
    parents: dict[str, dict[str, Any]] = {}
    for pid, item in parents_raw.items():
        _req_slug(pid, f"{CATALOG_REL}.parents key")
        if pid in worlds:
            raise InventoryError(
                f"{CATALOG_REL}.parents.{pid}: parent ID collides with {CELESTIAL_REL}.worlds.{pid}"
            )
        rec = _check_exact_keys(item, PARENT_KEYS, f"{CATALOG_REL}.parents.{pid}")
        parents[pid] = {
            "name": _req_str(rec["name"], f"{CATALOG_REL}.parents.{pid}.name"),
            "kind": _req_str(rec["kind"], f"{CATALOG_REL}.parents.{pid}.kind"),
            "source_url": _req_https(rec["source_url"], f"{CATALOG_REL}.parents.{pid}.source_url"),
        }

    all_parents: dict[str, dict[str, Any]] = {
        wid: {"id": wid, "name": w["name"], "kind": w["kind"], "source_url": w["source_url"]}
        for wid, w in worlds.items()
    }
    for pid, p in parents.items():
        all_parents[pid] = {"id": pid, "name": p["name"], "kind": p["kind"], "source_url": p["source_url"]}

    moons_raw = raw["moons"]
    if not isinstance(moons_raw, dict):
        raise InventoryError(f"{CATALOG_REL}.moons: must be an object")
    moons: dict[str, dict[str, Any]] = {}
    for mid, item in moons_raw.items():
        _req_slug(mid, f"{CATALOG_REL}.moons key")
        rec = _check_exact_keys(item, MOON_KEYS, f"{CATALOG_REL}.moons.{mid}")
        pid = _req_slug(rec["parent"], f"{CATALOG_REL}.moons.{mid}.parent")
        if pid not in all_parents:
            raise InventoryError(f"{CATALOG_REL}.moons.{mid}.parent: unknown parent {pid!r}")
        if not _is_int(rec["priority"]) or rec["priority"] < 0:
            raise InventoryError(f"{CATALOG_REL}.moons.{mid}.priority: must be nonnegative int")
        analogies_raw = rec["analogies"]
        if not isinstance(analogies_raw, dict):
            raise InventoryError(f"{CATALOG_REL}.moons.{mid}.analogies: must be an object")
        analogies: dict[str, str] = {}
        for tag, txt in analogies_raw.items():
            if tag not in role_ids:
                raise InventoryError(f"{CATALOG_REL}.moons.{mid}.analogies: unknown tag {tag!r}")
            analogies[tag] = _req_str(txt, f"{CATALOG_REL}.moons.{mid}.analogies.{tag}")
        moons[mid] = {
            "name": _req_str(rec["name"], f"{CATALOG_REL}.moons.{mid}.name"),
            "parent": pid,
            "source_url": _req_https(rec["source_url"], f"{CATALOG_REL}.moons.{mid}.source_url"),
            "fact": _req_str(rec["fact"], f"{CATALOG_REL}.moons.{mid}.fact"),
            "priority": rec["priority"],
            "analogies": analogies,
        }

    retired_raw = raw["retired"]
    if not isinstance(retired_raw, dict):
        raise InventoryError(f"{CATALOG_REL}.retired: must be an object")
    retired: dict[str, dict[str, Any]] = {}
    reserved_moons: set[str] = set()
    for sid, item in retired_raw.items():
        _req_slug(sid, f"{CATALOG_REL}.retired key")
        rec = _check_exact_keys(item, RETIRED_KEYS, f"{CATALOG_REL}.retired.{sid}")
        rmoon = rec["moon"]
        if rmoon is not None:
            _req_slug(rmoon, f"{CATALOG_REL}.retired.{sid}.moon")
            if rmoon not in moons:
                raise InventoryError(f"{CATALOG_REL}.retired.{sid}.moon: unknown moon {rmoon!r}")
        if not isinstance(rec["released"], bool):
            raise InventoryError(f"{CATALOG_REL}.retired.{sid}.released: must be bool")
        if rmoon is not None and not rec["released"]:
            reserved_moons.add(rmoon)
        retired[sid] = {
            "moon": rmoon,
            "released": rec["released"],
            "reason": _req_str(rec["reason"], f"{CATALOG_REL}.retired.{sid}.reason"),
        }

    seed_raw = raw["seed"]
    if not isinstance(seed_raw, dict):
        raise InventoryError(f"{CATALOG_REL}.seed: must be an object")
    seed: dict[str, dict[str, Any]] = {}
    claimed_seed_moons: dict[str, str] = {}
    for sid, item in seed_raw.items():
        _req_slug(sid, f"{CATALOG_REL}.seed key")
        if sid in retired:
            raise InventoryError(f"{CATALOG_REL}.seed.{sid}: cannot be both seeded and retired")
        rec = _check_exact_keys(item, SEED_KEYS, f"{CATALOG_REL}.seed.{sid}")
        role_id = _req_slug(rec["role"], f"{CATALOG_REL}.seed.{sid}.role")
        if role_id not in roles:
            raise InventoryError(f"{CATALOG_REL}.seed.{sid}.role: unknown role {role_id!r}")
        mid = _req_slug(rec["moon"], f"{CATALOG_REL}.seed.{sid}.moon")
        if mid not in moons:
            raise InventoryError(f"{CATALOG_REL}.seed.{sid}.moon: unknown moon {mid!r}")
        if mid in reserved_moons:
            raise InventoryError(f"{CATALOG_REL}.seed.{sid}.moon: moon {mid!r} is retired and un-released")
        if mid in claimed_seed_moons:
            raise InventoryError(
                f"{CATALOG_REL}.seed.{sid}.moon: duplicate claim {mid!r} (already seeded by {claimed_seed_moons[mid]})"
            )
        claimed_seed_moons[mid] = sid
        seed[sid] = {
            "role": role_id,
            "moon": mid,
            "rationale": _req_str(rec["rationale"], f"{CATALOG_REL}.seed.{sid}.rationale"),
        }

    repl_raw = raw["replacements"]
    if not isinstance(repl_raw, dict):
        raise InventoryError(f"{CATALOG_REL}.replacements: must be an object")
    replacements: dict[str, dict[str, str]] = {}
    for old_id, item in repl_raw.items():
        _req_slug(old_id, f"{CATALOG_REL}.replacements key")
        rec = _check_exact_keys(item, REPLACEMENT_KEYS, f"{CATALOG_REL}.replacements.{old_id}")
        replacements[old_id] = {
            "new_id": _req_slug(rec["new_id"], f"{CATALOG_REL}.replacements.{old_id}.new_id"),
            "reason": _req_str(rec["reason"], f"{CATALOG_REL}.replacements.{old_id}.reason"),
        }

    cmd_aliases_raw = raw["command_aliases"]
    if not isinstance(cmd_aliases_raw, dict):
        raise InventoryError(f"{CATALOG_REL}.command_aliases: must be an object")
    command_aliases: dict[str, str] = {}
    for old_slug, target_id in cmd_aliases_raw.items():
        _req_slug(old_slug, f"{CATALOG_REL}.command_aliases key")
        command_aliases[old_slug] = _req_slug(
            target_id, f"{CATALOG_REL}.command_aliases.{old_slug}"
        )

    return {
        "roles": roles,
        "parents": parents,
        "all_parents": all_parents,
        "moons": moons,
        "seed": seed,
        "retired": retired,
        "replacements": replacements,
        "command_aliases": command_aliases,
        "reserved_moons": reserved_moons,
    }


def resolve_inventory(
    repo: Path,
    tracked: set[str],
    skills: dict[str, dict[str, Any]],
    lanes: list[dict[str, Any]],
    frontmatters: dict[str, dict[str, str]] | None = None,
) -> dict[str, Any]:
    """Validate manifests and resolve placements, moons, and aliases for build-map.py."""
    cel = _validate_celestial(repo)
    cat = _validate_catalog(repo, cel["worlds"])
    frontmatters = frontmatters or {}

    # Validate lane command references
    for lane in lanes:
        for cmd in lane["chain"]:
            if cmd not in skills:
                raise InventoryError(
                    f"{lane['file']}: lane {lane['name']!r} references absent skill /{cmd}"
                )

    # Resolve active skills -> stable_id, role, host, group, moon
    seen_ids: dict[str, str] = {}
    resolved_skills: dict[str, dict[str, Any]] = {}
    claimed_moons: dict[str, str] = {}

    for slug in sorted(skills):
        fm = frontmatters.get(slug, {})
        if "map_host" in fm or "map_group" in fm:
            raise InventoryError(
                f".agents/skills/{slug}/SKILL.md: authored map_host/map_group override is forbidden; use map_role"
            )
        stable_id = fm.get("map_id", slug)
        _req_slug(stable_id, f".agents/skills/{slug}/SKILL.md map_id")
        if stable_id in cat["retired"]:
            raise InventoryError(f".agents/skills/{slug}/SKILL.md: stable_id {stable_id!r} is retired")
        if stable_id in seen_ids:
            raise InventoryError(
                f"Duplicate stable ID {stable_id!r} in {seen_ids[stable_id]} and {slug}"
            )
        seen_ids[stable_id] = slug

        seed_entry = cat["seed"].get(stable_id)
        raw_role = fm.get("map_role")
        if raw_role is not None:
            _req_slug(raw_role, f".agents/skills/{slug}/SKILL.md map_role")
            if raw_role in cat["roles"]:
                role_id = raw_role
                role_unresolved = False
            else:
                role_id = "tooling"
                role_unresolved = True
        elif seed_entry is not None:
            role_id = seed_entry["role"]
            role_unresolved = False
        else:
            role_id = "tooling"
            role_unresolved = False

        role = cat["roles"][role_id]
        host_id = role["host"]
        group_id = cel["worlds"][host_id]["group"]

        fm_moon = fm.get("map_moon")
        if seed_entry is not None:
            if fm_moon is not None and fm_moon != seed_entry["moon"]:
                raise InventoryError(
                    f"Skill {stable_id}: frontmatter map_moon {fm_moon!r} conflicts with seed {seed_entry['moon']!r}"
                )
            moon_id = seed_entry["moon"]
            rationale = seed_entry["rationale"]
            status = "named"
        elif fm_moon is not None:
            _req_slug(fm_moon, f".agents/skills/{slug}/SKILL.md map_moon")
            if fm_moon not in cat["moons"]:
                raise InventoryError(f"Skill {stable_id}: unknown map_moon {fm_moon!r}")
            if fm_moon in cat["reserved_moons"]:
                raise InventoryError(f"Skill {stable_id}: map_moon {fm_moon!r} is retired")
            # Cannot claim a moon owned by another seed unless retired+released
            for other_sid, other_seed in cat["seed"].items():
                if other_seed["moon"] == fm_moon and other_sid != stable_id:
                    raise InventoryError(
                        f"Skill {stable_id}: map_moon {fm_moon!r} is already claimed by seed {other_sid}"
                    )
            moon_obj = cat["moons"][fm_moon]
            eligible = set(role["tags"])
            matching_tags = [t for t in role["tags"] if t in moon_obj["analogies"]]
            if not matching_tags or not eligible:
                raise InventoryError(
                    f"Skill {stable_id}: map_moon {fm_moon!r} has no approved analogy for role {role_id!r}"
                )
            moon_id = fm_moon
            rationale = moon_obj["analogies"][matching_tags[0]]
            status = "named"
        else:
            moon_id = None
            rationale = role["description"]
            status = "provisional"

        if moon_id is not None:
            if moon_id in claimed_moons:
                raise InventoryError(
                    f"Duplicate moon claim {moon_id!r} for {claimed_moons[moon_id]} and {stable_id}"
                )
            claimed_moons[moon_id] = stable_id

        resolved_skills[slug] = {
            "stable_id": stable_id,
            "slug": slug,
            "role": role_id,
            "role_unresolved": role_unresolved,
            "host": host_id,
            "group": group_id,
            "moon_id": moon_id,
            "status": status,
            "rationale": rationale,
        }

    # Check orphaned command_aliases
    active_ids = {v["stable_id"] for v in resolved_skills.values()}
    for old_slug, target_id in cat["command_aliases"].items():
        if old_slug in skills:
            raise InventoryError(f"{CATALOG_REL}.command_aliases.{old_slug}: shadows active skill")
        if target_id not in active_ids:
            raise InventoryError(
                f"{CATALOG_REL}.command_aliases.{old_slug}: orphaned alias to absent {target_id!r}"
            )

    # Emit stale-placement warnings for absent seeded skills
    for seeded_id in sorted(cat["seed"]):
        if seeded_id not in active_ids:
            print(
                f"build-map: /{seeded_id} is seeded in {CATALOG_REL} but no longer exists",
                file=sys.stderr,
            )

    # Validate aliases (shortcuts): unknown targets fail; absent known seed targets omit cleanly
    out_aliases: dict[str, dict[str, Any]] = {}
    for aid, a in sorted(cel["aliases"].items()):
        target = a["target"]
        if target not in active_ids:
            if target in cat["seed"]:
                continue
            raise InventoryError(f"{CELESTIAL_REL}.aliases.{aid}: unknown target {target!r}")
        out_aliases[aid] = dict(a)

    # Build projected celestial.moons keyed by stable_id
    out_moons: dict[str, dict[str, Any]] = {}
    groups: dict[str, list[str]] = {g: [] for g in CANONICAL_GROUPS}
    for slug in sorted(resolved_skills):
        info = resolved_skills[slug]
        sid = info["stable_id"]
        groups[info["group"]].append(slug)
        if info["status"] == "named":
            mobj = cat["moons"][info["moon_id"]]
            pobj = cat["all_parents"][mobj["parent"]]
            out_moons[sid] = {
                "name": mobj["name"],
                "host": info["host"],
                "parent": dict(pobj),
                "catalog_id": info["moon_id"],
                "status": "named",
                "rationale": info["rationale"],
                "source_url": mobj["source_url"],
            }
        else:
            out_moons[sid] = {
                "name": f"Provisional · /{slug}",
                "host": info["host"],
                "parent": None,
                "catalog_id": None,
                "status": "provisional",
                "rationale": info["rationale"],
                "source_url": None,
            }

    celestial_out = {
        "schema_version": 1,
        "worlds": cel["worlds"],
        "orbits": cel["orbits"],
        "moons": out_moons,
        "aliases": out_aliases,
    }
    return {
        "celestial": celestial_out,
        "groups": groups,
        "resolved_skills": resolved_skills,
        "catalog": cat,
    }
