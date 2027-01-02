#!/usr/bin/env python3
"""Validate celestial manifests and resolve Star Map inventory (specs/solar-system-viewer.md)."""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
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
    warnings: list[dict[str, Any]] = []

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
        unresolved_reason: str | None = None
        if raw_role is not None:
            _req_slug(raw_role, f".agents/skills/{slug}/SKILL.md map_role")
            if raw_role in cat["roles"]:
                role_id = raw_role
            else:
                role_id = "tooling"
                unresolved_reason = f"Unknown map_role {raw_role!r}; defaulted to tooling."
        elif seed_entry is not None:
            role_id = seed_entry["role"]
        else:
            role_id = "tooling"
            unresolved_reason = "Omitted map_role in SKILL.md frontmatter; defaulted to tooling."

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
            "role_unresolved": unresolved_reason is not None,
            "unresolved_reason": unresolved_reason,
            "host": host_id,
            "group": group_id,
            "moon_id": moon_id,
            "status": status,
            "rationale": rationale,
        }

    taken_moons = set(claimed_moons) | set(cat["reserved_moons"]) | {
        s["moon"] for s in cat["seed"].values() if s["moon"]
    }
    for slug in sorted(resolved_skills):
        info = resolved_skills[slug]
        sid = info["stable_id"]
        src = f".agents/skills/{slug}/SKILL.md"
        if info["unresolved_reason"] is not None:
            warnings.append({
                "code": "map-role-unresolved",
                "skill_id": sid,
                "source": src,
                "message": info["unresolved_reason"],
            })
        elif info["moon_id"] is None:
            suggs = _rank_suggestions(info["role"], info["host"], cat, taken_moons)
            if suggs:
                top = suggs[0]
                warnings.append({
                    "code": "moon-suggestion",
                    "skill_id": sid,
                    "source": src,
                    "message": f"{top['moon']} · {top['name']} · {top['source_url']} · {top['rationale']}",
                })
            else:
                warnings.append({
                    "code": "moon-catalog-exhausted",
                    "skill_id": sid,
                    "source": src,
                    "message": "No unclaimed catalog moon matches this role.",
                })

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
    inventory_out = {
        "skills": {
            resolved_skills[slug]["stable_id"]: {
                "slug": slug,
                "group": resolved_skills[slug]["group"],
                "role": resolved_skills[slug]["role"],
                "host": resolved_skills[slug]["host"],
                "moon": resolved_skills[slug]["moon_id"],
                "status": resolved_skills[slug]["status"],
                "source": f".agents/skills/{slug}/SKILL.md",
            }
            for slug in sorted(resolved_skills, key=lambda s: resolved_skills[s]["stable_id"])
        },
        "aliases": {k: v for k, v in sorted(cat["command_aliases"].items())},
        "claims": {mid: sid for mid, sid in sorted(claimed_moons.items())},
        "warnings": sorted(warnings, key=lambda w: (w["code"], w["skill_id"] or "", w["source"], w["message"])),
    }
    return {
        "celestial": celestial_out,
        "inventory": inventory_out,
        "groups": groups,
        "resolved_skills": resolved_skills,
        "catalog": cat,
    }


def _rank_suggestions(
    role_id: str,
    host_id: str,
    cat: dict[str, Any],
    taken_moons: set[str],
) -> list[dict[str, str]]:
    """Rank unclaimed tag-matching catalog moons purely without side effects."""
    role = cat["roles"][role_id]
    eligible_tags = list(role["tags"])
    ranked: list[tuple[tuple[int, int, str], dict[str, str]]] = []
    for mid, mobj in cat["moons"].items():
        if mid in taken_moons:
            continue
        matching = [t for t in eligible_tags if t in mobj["analogies"]]
        if not matching:
            continue
        key = (0 if mobj["parent"] == host_id else 1, mobj["priority"], mid)
        ranked.append((
            key,
            {
                "moon": mid,
                "name": mobj["name"],
                "parent": mobj["parent"],
                "source_url": mobj["source_url"],
                "rationale": mobj["analogies"][matching[0]],
            },
        ))
    ranked.sort(key=lambda pair: pair[0])
    return [item for _, item in ranked]


def _parse_frontmatter(text: str) -> dict[str, str]:
    match = re.match(r"\A---\n(.*?)\n---(?:\n|\Z)", text, re.S)
    if not match:
        return {}
    out: dict[str, str] = {}
    for line in match.group(1).splitlines():
        kv = re.match(r"([A-Za-z0-9_-]+):\s*(.*?)\s*$", line)
        if not kv:
            continue
        val = kv.group(2)
        if len(val) >= 2 and ((val[0] == val[-1] == '"') or (val[0] == val[-1] == "'")):
            val = val[1:-1]
        out[kv.group(1)] = val
    return out


def _git_verify_repo(repo: Path) -> str:
    if not repo.is_dir():
        raise InventoryError(f"{repo}: missing checkout directory")
    proc = subprocess.run(["git", "-C", str(repo), "rev-parse", "--verify", "HEAD"], capture_output=True, text=True)
    if proc.returncode != 0:
        raise InventoryError(f"{repo}: missing required git HEAD commit: {proc.stderr.strip()}")
    return proc.stdout.strip()


def _load_repo_inventory(repo: Path) -> dict[str, Any]:
    _git_verify_repo(repo)
    raw = subprocess.run(["git", "-C", str(repo), "ls-files", "-z"], check=True, capture_output=True).stdout
    tracked = sorted(p for p in raw.decode("utf-8", "replace").split("\0") if p)
    tracked_set = set(tracked)
    if not manifests_present(repo, tracked_set):
        raise InventoryError(f"{repo}: missing celestial/moon-catalog manifests")

    skills: dict[str, dict[str, Any]] = {}
    frontmatters: dict[str, dict[str, str]] = {}
    for p in tracked:
        if p.startswith(".agents/skills/") and p.endswith("/SKILL.md"):
            parts = p.split("/")
            if len(parts) == 4 and parts[2] != "core":
                slug = parts[2]
                skills[slug] = {"name": slug}
                frontmatters[slug] = _parse_frontmatter((repo / p).read_text(encoding="utf-8", errors="replace"))

    lanes: list[dict[str, Any]] = []
    registry_scripts = repo / ".agents/skills/task-registry/scripts"
    if (registry_scripts / "registry/lanes.py").is_file():
        sys.path.insert(0, str(registry_scripts))
        from registry.lanes import load_catalogue
        with tempfile.TemporaryDirectory() as ldir:
            for p in tracked:
                if p.startswith(".agents/skills/task-registry/lanes/"):
                    shutil.copy(repo / p, ldir)
            cat = load_catalogue(ldir)
        for name in cat.names:
            ln = cat.lane(name)
            lanes.append({
                "name": name,
                "chain": [s.lstrip("/") for s in ln.chain],
                "file": f".agents/skills/task-registry/lanes/{name}.md",
            })
    return resolve_inventory(repo, tracked_set, skills, lanes, frontmatters)


def suggest_for_skill(repo: Path, stable_id: str) -> list[dict[str, str]]:
    """Return sorted moon suggestions for an active stable skill ID."""
    inv = _load_repo_inventory(repo.resolve())
    match = next((v for v in inv["resolved_skills"].values() if v["stable_id"] == stable_id), None)
    if match is None:
        raise InventoryError(f"Unknown active skill ID: {stable_id!r}")
    if match["role_unresolved"]:
        return []
    cat = inv["catalog"]
    taken = set(inv["inventory"]["claims"]) | set(cat["reserved_moons"]) | {
        s["moon"] for s in cat["seed"].values() if s["moon"]
    }
    return _rank_suggestions(match["role"], match["host"], cat, taken)


def _detect_git_renames(base_repo: Path, cand_repo: Path, base_head: str, cand_head: str) -> list[tuple[str, str]]:
    """Detect SKILL.md renames across commits (or cross-repo trees when histories are independent)."""
    has_base_obj = subprocess.run(
        ["git", "-C", str(cand_repo), "cat-file", "-e", f"{base_head}^{{commit}}"],
        capture_output=True,
    ).returncode == 0
    if has_base_obj:
        proc = subprocess.run(
            ["git", "-C", str(cand_repo), "diff", "-M", "--name-status", base_head, cand_head, "--", ".agents/skills"],
            capture_output=True, text=True,
        )
        lines = proc.stdout.splitlines() if proc.returncode == 0 else []
        pairs: list[tuple[str, str]] = []
        for line in lines:
            parts = line.split("\t")
            if len(parts) == 3 and parts[0].startswith("R") and parts[1].endswith("/SKILL.md") and parts[2].endswith("/SKILL.md"):
                old_slug = parts[1].split("/")[2]
                new_slug = parts[2].split("/")[2]
                if old_slug != new_slug:
                    pairs.append((old_slug, new_slug))
        return pairs

    # Disjoint test repos: compare .agents/skills snapshots via git diff --no-index -M
    base_sk = base_repo / ".agents/skills"
    cand_sk = cand_repo / ".agents/skills"
    if not (base_sk.is_dir() and cand_sk.is_dir()):
        return []
    proc = subprocess.run(
        ["git", "diff", "--no-index", "-M", "--name-status", str(base_sk), str(cand_sk)],
        capture_output=True, text=True,
    )
    pairs = []
    b_norm = base_sk.resolve().as_posix()
    c_norm = cand_sk.resolve().as_posix()
    for line in proc.stdout.splitlines():
        parts = line.split("\t")
        if len(parts) == 3 and parts[0].startswith("R") and parts[1].endswith("/SKILL.md") and parts[2].endswith("/SKILL.md"):
            old_rel = Path(parts[1]).resolve().as_posix()
            new_rel = Path(parts[2]).resolve().as_posix()
            if old_rel.startswith(b_norm + "/") and new_rel.startswith(c_norm + "/"):
                old_slug = old_rel[len(b_norm) + 1:].split("/")[0]
                new_slug = new_rel[len(c_norm) + 1:].split("/")[0]
                if old_slug != new_slug:
                    pairs.append((old_slug, new_slug))
    return pairs


def _load_site_snapshot(site: Path, label: str) -> dict[str, Any]:
    if not (site / "map-data.json").is_file():
        raise InventoryError(f"{label}: site missing map-data.json in {site}")
    try:
        return json.loads((site / "map-data.json").read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        raise InventoryError(f"{label}: invalid map-data.json in {site}: {exc}") from exc


def validate_transition(base_repo: Path, cand_repo: Path, base_site: Path, cand_site: Path) -> None:
    """Validate immutable IDs, renames, retirements, replacements, and moon claims between revisions."""
    base_head = _git_verify_repo(base_repo.resolve())
    cand_head = _git_verify_repo(cand_repo.resolve())
    base_data = _load_site_snapshot(base_site.resolve(), "base-site")
    cand_data = _load_site_snapshot(cand_site.resolve(), "candidate-site")
    if cand_data.get("snapshot_schema") != 2 or not isinstance(cand_data.get("inventory"), dict):
        raise InventoryError("candidate-site: expected snapshot_schema 2 with inventory")

    cand_loaded = _load_repo_inventory(cand_repo.resolve())
    cand_inv = cand_data["inventory"]
    cand_cat = cand_loaded["catalog"]

    if base_data.get("snapshot_schema") != 2 or not isinstance(base_data.get("inventory"), dict):
        # Legacy v1 base -> enriched v2 bootstrap
        base_slugs = set(base_data.get("skills", {}))
        cand_active = set(cand_inv["skills"])
        cand_aliases = set(cand_inv.get("aliases", {}))
        for slug in sorted(base_slugs):
            if slug not in cand_active and slug not in cand_aliases and slug not in cand_cat["retired"]:
                raise InventoryError(f"Legacy skill {slug!r} absent in candidate without alias or retirement record")
        return

    base_inv = base_data["inventory"]
    base_cat_path = base_repo.resolve() / CATALOG_REL
    base_retired = {}
    if base_cat_path.is_file():
        base_retired = _load_strict_json(base_cat_path).get("retired", {})
    for rid in sorted(base_retired):
        if rid not in cand_cat["retired"]:
            raise InventoryError(f"Retired stable ID {rid!r} cannot be removed from {CATALOG_REL} retired")

    base_by_slug = {rec["slug"]: sid for sid, rec in base_inv["skills"].items()}
    cand_by_slug = {rec["slug"]: sid for sid, rec in cand_inv["skills"].items()}
    for old_slug, new_slug in _detect_git_renames(base_repo.resolve(), cand_repo.resolve(), base_head, cand_head):
        old_id = base_by_slug.get(old_slug)
        new_id = cand_by_slug.get(new_slug)
        if old_id and new_id and old_id != new_id:
            raise InventoryError(
                f"Git detected rename .agents/skills/{old_slug} -> .agents/skills/{new_slug} changed stable ID "
                f"from {old_id!r} to {new_id!r}; declare map_id: {old_id} in the renamed SKILL.md"
            )

    base_ids = set(base_inv["skills"])
    cand_ids = set(cand_inv["skills"])
    removed_ids = sorted(base_ids - cand_ids)
    added_ids = sorted(cand_ids - base_ids)

    for old_id in removed_ids:
        if old_id not in cand_cat["retired"]:
            raise InventoryError(f"Removed skill {old_id!r} requires a retirement entry in {CATALOG_REL} retired")
        base_moon = base_inv["skills"][old_id]["moon"]
        if cand_cat["retired"][old_id]["moon"] != base_moon:
            raise InventoryError(
                f"Retirement entry for {old_id!r} must record prior moon {base_moon!r}, "
                f"got {cand_cat['retired'][old_id]['moon']!r}"
            )
        if added_ids:
            repl = cand_cat["replacements"].get(old_id)
            if not repl or repl["new_id"] not in cand_ids:
                raise InventoryError(
                    f"Ambiguous deletion of {old_id!r} alongside additions {added_ids}; "
                    f"preserve map_id or record replacements[{old_id!r}] in {CATALOG_REL}"
                )

    for mid, base_owner in sorted(base_inv.get("claims", {}).items()):
        cand_owner = cand_inv.get("claims", {}).get(mid)
        if cand_owner and cand_owner != base_owner:
            if base_owner in cand_ids:
                raise InventoryError(
                    f"Moon claim {mid!r} transferred from active skill {base_owner!r} to {cand_owner!r}"
                )
            ret = cand_cat["retired"].get(base_owner)
            if not (ret and ret["released"]):
                raise InventoryError(
                    f"Moon claim {mid!r} from {base_owner!r} cannot be claimed by {cand_owner!r} until released: true"
                )


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Star Map celestial inventory queries and lifecycle validation.")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_sug = sub.add_parser("suggest", help="Suggest unclaimed catalog moons for a skill.")
    p_sug.add_argument("--repo", type=Path, required=True)
    p_sug.add_argument("--skill", required=True)

    p_val = sub.add_parser("validate-transition", help="Validate inventory lifecycle between base and candidate.")
    p_val.add_argument("--base-repo", type=Path, required=True)
    p_val.add_argument("--candidate-repo", type=Path, required=True)
    p_val.add_argument("--base-site", type=Path, required=True)
    p_val.add_argument("--candidate-site", type=Path, required=True)

    args = parser.parse_args(argv)
    try:
        if args.cmd == "suggest":
            print(json.dumps(suggest_for_skill(args.repo, args.skill), indent=2))
            return 0
        if args.cmd == "validate-transition":
            validate_transition(args.base_repo, args.candidate_repo, args.base_site, args.candidate_site)
            return 0
    except (InventoryError, ValueError, OSError) as exc:
        print(f"map-inventory: error: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
