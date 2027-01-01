#!/usr/bin/env python3
"""Validate, compare, and render Star Map PR preview artifacts.

Modes:
  --validate-site SITE
  --base-site BASE --candidate-site CANDIDATE
    --base-sha SHA --head-sha SHA --candidate-sha SHA --out OUT
"""
from __future__ import annotations

import argparse
import html
import json
import os
import re
import shutil
import stat
import sys
import tempfile
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

SUPPORTED_SCHEMAS = (1, 2)
MAX_OUTPUT_BYTES = 15 * 1024 * 1024  # 15 MiB uncompressed output cap
SHA40_RE = re.compile(r"^[0-9a-f]{40}$")
COMMIT_PREFIX_RE = re.compile(r"^[0-9a-f]{4,40}$")
_MISSING = object()


class PreviewError(Exception):
    """Raised on validation, provenance, safety, or capacity failure."""


@dataclass(frozen=True)
class GroupInfo:
    id: str
    name: str
    kind: str  # core | phase | ring
    phase_index: Optional[int]
    skills: Tuple[str, ...]


@dataclass(frozen=True)
class Snapshot:
    source: str
    schema: int
    version: str
    commit_prefix: str
    groups: Tuple[GroupInfo, ...]
    skills: Dict[str, Dict[str, Any]]
    lanes: Tuple[Dict[str, Any], ...]
    inventory_skills: Dict[str, Dict[str, Any]]
    aliases: Dict[str, str]
    claims: Dict[str, str]
    warnings: Tuple[Dict[str, Any], ...]
    placement_of: Dict[str, str]


def _is_strict_int(value: Any) -> bool:
    return isinstance(value, int) and not isinstance(value, bool)


def _require_str(value: Any, source: str, field: str, non_empty: bool = True) -> str:
    if not isinstance(value, str) or (non_empty and not value.strip()):
        raise PreviewError(f"{source}: {field} must be a non-empty string, got {value!r}")
    return value


def _require_str_list(value: Any, source: str, field: str) -> List[str]:
    if not isinstance(value, list) or not all(isinstance(item, str) for item in value):
        raise PreviewError(f"{source}: {field} must be a list of strings, got {value!r}")
    return list(value)


def _load_json_no_duplicates(path: Path) -> Dict[str, Any]:
    if not path.exists() or os.path.islink(path) or not path.is_file():
        raise PreviewError(f"{path}: snapshot file missing or not a regular file")
    try:
        raw = path.read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError) as exc:
        raise PreviewError(f"{path}: unreadable snapshot: {exc}") from exc

    def reject_duplicates(pairs: List[Tuple[str, Any]]) -> Dict[str, Any]:
        obj: Dict[str, Any] = {}
        for key, val in pairs:
            if key in obj:
                raise PreviewError(f"{path}: duplicate JSON key {key!r}")
            obj[key] = val
        return obj

    try:
        parsed = json.loads(raw, object_pairs_hook=reject_duplicates)
    except json.JSONDecodeError as exc:
        raise PreviewError(f"{path}: malformed JSON: {exc}") from exc
    if not isinstance(parsed, dict):
        raise PreviewError(f"{path}: root JSON value must be an object")
    return parsed


def _parse_schema(data: Dict[str, Any], source: str) -> int:
    supported = ", ".join(str(v) for v in SUPPORTED_SCHEMAS)
    if "snapshot_schema" not in data:
        if "inventory" in data:
            raise PreviewError(
                f"{source}: inventory object requires snapshot_schema: 2 (supported versions: {supported})"
            )
        return 1
    schema = data["snapshot_schema"]
    if not _is_strict_int(schema) or schema not in SUPPORTED_SCHEMAS:
        raise PreviewError(f"{source}: unsupported snapshot_schema {schema!r} (supported versions: {supported})")
    if schema != 2 and "inventory" in data:
        raise PreviewError(
            f"{source}: inventory object requires snapshot_schema: 2 (supported versions: {supported})"
        )
    return schema


def _parse_groups(data: Dict[str, Any], source: str) -> Tuple[List[GroupInfo], Dict[str, List[str]]]:
    core = data.get("core")
    phases = data.get("phases")
    rings = data.get("rings")
    if not isinstance(core, dict) or not isinstance(phases, list) or not isinstance(rings, list):
        raise PreviewError(f"{source}: core must be an object and phases/rings must be lists")

    groups: List[GroupInfo] = []
    seen_ids: set = set()
    placements: Dict[str, List[str]] = {}

    def register(gid: str, name: str, kind: str, phase_index: Optional[int], sk_list: List[str]) -> None:
        if gid in seen_ids:
            raise PreviewError(f"{source}: duplicate group id {gid!r}")
        seen_ids.add(gid)
        groups.append(GroupInfo(gid, name, kind, phase_index, tuple(sk_list)))
        for slug in sk_list:
            placements.setdefault(slug, []).append(gid)

    register("core", "Core", "core", None, _require_str_list(core.get("skills"), source, "core.skills"))
    for idx, item in enumerate(phases):
        if not isinstance(item, dict):
            raise PreviewError(f"{source}: phases[{idx}] must be an object")
        register(
            _require_str(item.get("id"), source, f"phases[{idx}].id"),
            _require_str(item.get("name"), source, f"phases[{idx}].name"),
            "phase",
            idx,
            _require_str_list(item.get("skills"), source, f"phases[{idx}].skills"),
        )
    for idx, item in enumerate(rings):
        if not isinstance(item, dict):
            raise PreviewError(f"{source}: rings[{idx}] must be an object")
        register(
            _require_str(item.get("id"), source, f"rings[{idx}].id"),
            _require_str(item.get("name"), source, f"rings[{idx}].name"),
            "ring",
            None,
            _require_str_list(item.get("skills"), source, f"rings[{idx}].skills"),
        )
    return groups, placements


def _validate_legacy_skills_and_lanes(
    data: Dict[str, Any], source: str, placements: Dict[str, List[str]]
) -> Tuple[Dict[str, Dict[str, Any]], List[Dict[str, Any]], Dict[str, str]]:
    skills_raw = data.get("skills")
    if not isinstance(skills_raw, dict):
        raise PreviewError(f"{source}: skills must be an object")

    skills: Dict[str, Dict[str, Any]] = {}
    for slug, entry in skills_raw.items():
        _require_str(slug, source, "skills key")
        if not isinstance(entry, dict):
            raise PreviewError(f"{source}: skills[{slug!r}] must be an object")
        name = _require_str(entry.get("name"), source, f"skills[{slug}].name")
        if name != slug:
            raise PreviewError(f"{source}: skills[{slug}].name {name!r} does not match key {slug!r}")
        desc = entry.get("description")
        if not isinstance(desc, str):
            raise PreviewError(f"{source}: skills[{slug}].description must be a string")
        files = _require_str_list(entry.get("files"), source, f"skills[{slug}].files")
        calls = _require_str_list(entry.get("calls"), source, f"skills[{slug}].calls")
        called_by = _require_str_list(entry.get("calledBy"), source, f"skills[{slug}].calledBy")
        skills[slug] = {
            "name": name,
            "description": desc,
            "files": files,
            "calls": calls,
            "calledBy": called_by,
        }

    for slug, targets in placements.items():
        if slug not in skills:
            raise PreviewError(f"{source}: unknown skill {slug!r} in group placement {targets[0]!r}")

    placement_of: Dict[str, str] = {}
    for slug in skills:
        groups_for = placements.get(slug, [])
        if len(groups_for) != 1:
            raise PreviewError(
                f"{source}: skill {slug!r} must have exactly 1 placement, found {len(groups_for)} ({groups_for})"
            )
        placement_of[slug] = groups_for[0]

    for slug, entry in skills.items():
        for field in ("calls", "calledBy"):
            for target in entry[field]:
                if target not in skills:
                    raise PreviewError(f"{source}: skills[{slug}].{field} references unknown skill {target!r}")

    lanes_raw = data.get("lanes")
    if not isinstance(lanes_raw, list):
        raise PreviewError(f"{source}: lanes must be a list")
    lanes: List[Dict[str, Any]] = []
    seen_lanes: set = set()
    for idx, lane in enumerate(lanes_raw):
        if not isinstance(lane, dict):
            raise PreviewError(f"{source}: lanes[{idx}] must be an object")
        lname = _require_str(lane.get("name"), source, f"lanes[{idx}].name")
        if lname in seen_lanes:
            raise PreviewError(f"{source}: duplicate lane name {lname!r}")
        seen_lanes.add(lname)
        lkind = _require_str(lane.get("kind"), source, f"lanes[{idx}].kind")
        chain = _require_str_list(lane.get("chain"), source, f"lanes[{idx}].chain")
        for cmd in chain:
            if cmd not in skills:
                raise PreviewError(f"{source}: lane {lname!r} command {cmd!r} has no active skill")
        ends = _require_str(lane.get("ends"), source, f"lanes[{idx}].ends", non_empty=False)
        lfile = _require_str(lane.get("file"), source, f"lanes[{idx}].file")
        lanes.append({"name": lname, "kind": lkind, "chain": chain, "ends": ends, "file": lfile})

    return skills, lanes, placement_of


def _validate_v2_inventory(
    data: Dict[str, Any], source: str, legacy_skills: Dict[str, Dict[str, Any]], placement_of: Dict[str, str]
) -> Tuple[Dict[str, Dict[str, Any]], Dict[str, str], Dict[str, str], List[Dict[str, Any]]]:
    inv = data.get("inventory")
    if not isinstance(inv, dict):
        raise PreviewError(f"{source}: snapshot_schema 2 requires an inventory object")
    for req in ("skills", "aliases", "claims", "warnings"):
        if req not in inv:
            raise PreviewError(f"{source}: inventory missing required field {req!r}")

    inv_skills_raw = inv["skills"]
    if not isinstance(inv_skills_raw, dict):
        raise PreviewError(f"{source}: inventory.skills must be an object")

    inv_skills: Dict[str, Dict[str, Any]] = {}
    slug_to_id: Dict[str, str] = {}
    moon_to_id: Dict[str, str] = {}
    req_fields = ("slug", "group", "role", "host", "moon", "status", "source")
    for sid, entry in inv_skills_raw.items():
        _require_str(sid, source, "inventory.skills key")
        if not isinstance(entry, dict):
            raise PreviewError(f"{source}: inventory.skills[{sid!r}] must be an object")
        for field in req_fields:
            if field not in entry:
                raise PreviewError(f"{source}: inventory.skills[{sid!r}] missing required field {field!r}")
        slug = _require_str(entry["slug"], source, f"inventory.skills[{sid}].slug")
        group = _require_str(entry["group"], source, f"inventory.skills[{sid}].group")
        role = _require_str(entry["role"], source, f"inventory.skills[{sid}].role")
        host = _require_str(entry["host"], source, f"inventory.skills[{sid}].host")
        src = _require_str(entry["source"], source, f"inventory.skills[{sid}].source")
        status = _require_str(entry["status"], source, f"inventory.skills[{sid}].status")
        moon = entry["moon"]

        if slug not in legacy_skills:
            raise PreviewError(f"{source}: inventory.skills[{sid}].slug {slug!r} not in legacy skills")
        if slug in slug_to_id:
            raise PreviewError(f"{source}: duplicate enriched skill for slug {slug!r}")
        if group != placement_of[slug]:
            raise PreviewError(
                f"{source}: inventory.skills[{sid}].group {group!r} != placement {placement_of[slug]!r}"
            )
        if status == "named":
            _require_str(moon, source, f"inventory.skills[{sid}].moon")
            if moon in moon_to_id:
                raise PreviewError(f"{source}: moon {moon!r} reused by {moon_to_id[moon]!r} and {sid!r}")
            moon_to_id[moon] = sid
        elif status == "provisional":
            if moon is not None:
                raise PreviewError(f"{source}: provisional skill {sid!r} must have null moon, got {moon!r}")
        else:
            raise PreviewError(f"{source}: inventory.skills[{sid}].status must be named or provisional, got {status!r}")

        slug_to_id[slug] = sid
        inv_skills[sid] = {
            "slug": slug,
            "group": group,
            "role": role,
            "host": host,
            "moon": moon,
            "status": status,
            "source": src,
        }

    missing_legacy = sorted(set(legacy_skills) - set(slug_to_id))
    if missing_legacy:
        raise PreviewError(f"{source}: legacy skills missing from inventory.skills: {missing_legacy[0]!r}")

    aliases_raw = inv["aliases"]
    if not isinstance(aliases_raw, dict):
        raise PreviewError(f"{source}: inventory.aliases must be an object")
    aliases: Dict[str, str] = {}
    for alias_slug, target_id in aliases_raw.items():
        _require_str(alias_slug, source, "inventory.aliases key")
        _require_str(target_id, source, f"inventory.aliases[{alias_slug}]")
        if alias_slug in legacy_skills:
            raise PreviewError(f"{source}: alias {alias_slug!r} shadows an active command")
        if target_id not in inv_skills:
            raise PreviewError(f"{source}: dangling alias {alias_slug!r} -> {target_id!r}")
        aliases[alias_slug] = target_id

    claims_raw = inv["claims"]
    if not isinstance(claims_raw, dict):
        raise PreviewError(f"{source}: inventory.claims must be an object")
    claims: Dict[str, str] = {}
    for moon_id, owner_id in claims_raw.items():
        _require_str(moon_id, source, "inventory.claims key")
        _require_str(owner_id, source, f"inventory.claims[{moon_id}]")
        if owner_id not in inv_skills:
            raise PreviewError(f"{source}: claim {moon_id!r} targets unknown skill {owner_id!r}")
        owner = inv_skills[owner_id]
        if owner["status"] != "named" or owner["moon"] != moon_id:
            raise PreviewError(
                f"{source}: claim {moon_id!r} -> {owner_id!r} disagrees with skill ({owner['status']}, {owner['moon']!r})"
            )
        claims[moon_id] = owner_id
    for moon_id, owner_id in moon_to_id.items():
        if claims.get(moon_id) != owner_id:
            raise PreviewError(f"{source}: named skill {owner_id!r} moon {moon_id!r} missing matching claim")

    warnings_raw = inv["warnings"]
    if not isinstance(warnings_raw, list):
        raise PreviewError(f"{source}: inventory.warnings must be a list")
    warnings: List[Dict[str, Any]] = []
    for idx, w in enumerate(warnings_raw):
        if not isinstance(w, dict):
            raise PreviewError(f"{source}: inventory.warnings[{idx}] must be an object")
        for req in ("code", "skill_id", "source", "message"):
            if req not in w:
                raise PreviewError(f"{source}: inventory.warnings[{idx}] missing field {req!r}")
        code = _require_str(w["code"], source, f"inventory.warnings[{idx}].code")
        wsrc = _require_str(w["source"], source, f"inventory.warnings[{idx}].source")
        msg = _require_str(w["message"], source, f"inventory.warnings[{idx}].message", non_empty=False)
        sid = w["skill_id"]
        if sid is not None:
            _require_str(sid, source, f"inventory.warnings[{idx}].skill_id")
            if sid not in inv_skills:
                raise PreviewError(f"{source}: inventory.warnings[{idx}].skill_id {sid!r} is not active")
        warnings.append({"code": code, "skill_id": sid, "source": wsrc, "message": msg})

    return inv_skills, aliases, claims, warnings


def validate_snapshot(site_dir: Path) -> Snapshot:
    index_path = site_dir / "index.html"
    if not index_path.exists() or os.path.islink(index_path) or not index_path.is_file():
        raise PreviewError(f"{index_path}: site entry page missing or not a regular file")
    data_path = site_dir / "map-data.json"
    source = str(data_path)
    data = _load_json_no_duplicates(data_path)
    schema = _parse_schema(data, source)
    version = _require_str(data.get("version"), source, "version")
    commit = data.get("commit")
    if not isinstance(commit, list) or not commit or not isinstance(commit[0], str) or not COMMIT_PREFIX_RE.fullmatch(commit[0]):
        raise PreviewError(f"{source}: commit[0] must be a lowercase hex prefix, got {commit!r}")

    groups, placements = _parse_groups(data, source)
    skills, lanes, placement_of = _validate_legacy_skills_and_lanes(data, source, placements)

    inv_skills: Dict[str, Dict[str, Any]] = {}
    aliases: Dict[str, str] = {}
    claims: Dict[str, str] = {}
    warnings: List[Dict[str, Any]] = []
    if schema == 2:
        inv_skills, aliases, claims, warnings = _validate_v2_inventory(data, source, skills, placement_of)

    return Snapshot(
        source=source,
        schema=schema,
        version=version,
        commit_prefix=commit[0],
        groups=tuple(groups),
        skills=skills,
        lanes=tuple(lanes),
        inventory_skills=inv_skills,
        aliases=aliases,
        claims=claims,
        warnings=tuple(warnings),
        placement_of=placement_of,
    )


def _skill_records(snap: Snapshot) -> Tuple[Dict[str, Dict[str, Any]], Dict[str, str]]:
    """Return ({pair_key: normalized_record}, {slug: stable_id_or_slug}) for a snapshot."""
    by_slug_inv = {entry["slug"]: (sid, entry) for sid, entry in snap.inventory_skills.items()}
    records: Dict[str, Dict[str, Any]] = {}
    id_by_slug: Dict[str, str] = {}
    for slug, legacy in snap.skills.items():
        default_source = f".agents/skills/{slug}/SKILL.md"
        source_val = default_source if default_source in legacy["files"] else None
        rec: Dict[str, Any] = {
            "slug": slug,
            "group": snap.placement_of[slug],
            "description": legacy["description"],
            "source": source_val,
            "files": sorted(legacy["files"]),
        }
        if snap.schema == 2:
            sid, enriched = by_slug_inv[slug]
            rec.update({
                "id": sid,
                "role": enriched["role"],
                "host": enriched["host"],
                "moon": enriched["moon"],
                "status": enriched["status"],
                "source": enriched["source"],
            })
            id_by_slug[slug] = sid
        records[slug] = rec
    return records, id_by_slug


def _diff_maps(
    entity: str, before_map: Dict[str, Any], after_map: Dict[str, Any]
) -> List[Dict[str, Any]]:
    changes: List[Dict[str, Any]] = []
    for key in set(before_map) | set(after_map):
        b = before_map.get(key)
        a = after_map.get(key)
        if b is None:
            changes.append({"entity": entity, "key": key, "kind": "added", "before": None, "after": a, "fields": []})
        elif a is None:
            changes.append({"entity": entity, "key": key, "kind": "removed", "before": b, "after": None, "fields": []})
        elif b != a:
            if isinstance(b, dict) and isinstance(a, dict):
                fields = sorted(k for k in set(b) | set(a) if b.get(k, _MISSING) != a.get(k, _MISSING))
            else:
                fields = ["value"]
            changes.append({"entity": entity, "key": key, "kind": "updated", "before": b, "after": a, "fields": fields})
    return changes


def build_diff(
    base: Snapshot, cand: Snapshot, base_sha: str, head_sha: str, cand_sha: str
) -> Dict[str, Any]:
    base_sk, base_ids = _skill_records(base)
    cand_sk, cand_ids = _skill_records(cand)

    if base.schema == 2 and cand.schema == 2:
        base_paired = {base_ids[slug]: rec for slug, rec in base_sk.items()}
        cand_paired = {cand_ids[slug]: rec for slug, rec in cand_sk.items()}
    else:
        base_paired = base_sk
        cand_paired = cand_sk

    changes: List[Dict[str, Any]] = []
    changes.extend(_diff_maps("skill", base_paired, cand_paired))

    base_groups = {
        g.id: {"id": g.id, "name": g.name, "kind": g.kind, **({"phase_index": g.phase_index} if g.phase_index is not None else {})}
        for g in base.groups
    }
    cand_groups = {
        g.id: {"id": g.id, "name": g.name, "kind": g.kind, **({"phase_index": g.phase_index} if g.phase_index is not None else {})}
        for g in cand.groups
    }
    changes.extend(_diff_maps("group", base_groups, cand_groups))

    base_lanes = {
        l["name"]: {"name": l["name"], "chain": list(l["chain"]), "kind": l["kind"], "ends": l["ends"], "source": l["file"]}
        for l in base.lanes
    }
    cand_lanes = {
        l["name"]: {"name": l["name"], "chain": list(l["chain"]), "kind": l["kind"], "ends": l["ends"], "source": l["file"]}
        for l in cand.lanes
    }
    changes.extend(_diff_maps("lane", base_lanes, cand_lanes))
    changes.extend(_diff_maps("alias", base.aliases, cand.aliases))
    changes.extend(_diff_maps("claim", base.claims, cand.claims))

    def warn_key(w: Dict[str, Any]) -> str:
        return json.dumps([w["code"], w["skill_id"], w["source"], w["message"]], separators=(",", ":"))

    changes.extend(_diff_maps("warning", {warn_key(w): w for w in base.warnings}, {warn_key(w): w for w in cand.warnings}))
    changes.sort(key=lambda c: (c["entity"], c["key"], c["kind"]))

    return {
        "schema_version": 1,
        "provenance": {"base_sha": base_sha, "head_sha": head_sha, "candidate_sha": cand_sha},
        "snapshot_schemas": {"base": base.schema, "candidate": cand.schema},
        "counts": {
            "skills": {"base": len(base.skills), "candidate": len(cand.skills)},
            "lanes": {"base": len(base.lanes), "candidate": len(cand.lanes)},
            "changes": len(changes),
        },
        "changes": changes,
    }


def _md_escape(text: Any) -> str:
    s = re.sub(r"[\r\n]+", " ", str(text))
    return re.sub(r"([\\`*_\[\]()#<>|&])", r"\\\1", s)


def render_summary(diff: Dict[str, Any]) -> str:
    prov = diff["provenance"]
    counts = diff["counts"]
    schemas = diff["snapshot_schemas"]
    lines = [
        f"Base: `{prov['base_sha']}` | Head: `{prov['head_sha']}` | Candidate: `{prov['candidate_sha']}`",
        "",
        "## Star Map PR Preview",
        "",
        f"- Snapshot schemas: base v{schemas['base']} -> candidate v{schemas['candidate']}",
        f"- Skills: {counts['skills']['base']} -> {counts['skills']['candidate']}",
        f"- Lanes: {counts['lanes']['base']} -> {counts['lanes']['candidate']}",
        f"- Inventory changes: {counts['changes']}",
        "",
        "> **Untrusted PR content:** This entire preview artifact (`index.html`, `diff.json`, and `site/`) is generated from PR candidate files. Treat every artifact file as untrusted PR content; inspect locally only in an isolated viewer or server.",
        "",
    ]
    changes = diff["changes"]
    if not changes:
        lines.append("No semantic map inventory changes.")
    else:
        lines.extend(["| Entity | Key | Change | Fields |", "|---|---|---|---|"])
        for ch in changes:
            fields = ", ".join(_md_escape(f) for f in ch["fields"]) if ch["fields"] else "—"
            lines.append(
                f"| {_md_escape(ch['entity'])} | `{_md_escape(ch['key'])}` | {_md_escape(ch['kind'])} | {fields} |"
            )
    return "\n".join(lines) + "\n"


def render_index_html(cand: Snapshot, diff: Dict[str, Any]) -> str:
    prov = diff["provenance"]
    counts = diff["counts"]
    schemas = diff["snapshot_schemas"]
    e = lambda v: html.escape(str(v), quote=True)

    group_sections = []
    for grp in cand.groups:
        items = []
        for slug in grp.skills:
            desc = cand.skills[slug]["description"]
            items.append(f"<li><code>/{e(slug)}</code> — {e(desc)}</li>")
        list_html = f"<ul>{''.join(items)}</ul>" if items else "<p><em>No skills in this group.</em></p>"
        group_sections.append(
            f"<section id=\"group-{e(grp.id)}\"><h3>{e(grp.name)} ({e(grp.kind)}, {len(grp.skills)})</h3>{list_html}</section>"
        )

    lane_items = []
    for lane in cand.lanes:
        chain_str = " &rarr; ".join(f"<code>/{e(c)}</code>" for c in lane["chain"])
        lane_items.append(
            f"<li><strong>{e(lane['name'])}</strong> ({e(lane['kind'])}): {chain_str} — <em>Ends:</em> {e(lane['ends'])}</li>"
        )

    change_rows = []
    for ch in diff["changes"]:
        fields = ", ".join(e(f) for f in ch["fields"]) if ch["fields"] else "—"
        change_rows.append(
            f"<tr><td>{e(ch['entity'])}</td><td><code>{e(ch['key'])}</code></td><td>{e(ch['kind'])}</td><td>{fields}</td></tr>"
        )
    diff_table = (
        f"<table><thead><tr><th>Entity</th><th>Key</th><th>Change</th><th>Fields</th></tr></thead><tbody>{''.join(change_rows)}</tbody></table>"
        if change_rows
        else "<p>No semantic map inventory changes.</p>"
    )

    return "\n".join([
        "<!DOCTYPE html>",
        "<html lang=\"en\">",
        "<head>",
        "<meta charset=\"utf-8\">",
        "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">",
        "<title>Star Map PR Preview</title>",
        "<style>",
        "body{font-family:system-ui,-apple-system,sans-serif;max-width:960px;margin:2rem auto;padding:0 1rem;line-height:1.5;color:#111;background:#fafafa}",
        "code{background:#eee;padding:0.1rem 0.3rem;border-radius:3px}",
        ".warn{border-left:4px solid #b45309;background:#fffbeb;padding:0.75rem 1rem;margin:1rem 0}",
        "table{border-collapse:collapse;width:100%;margin:1rem 0}th,td{border:1px solid #ddd;padding:0.4rem 0.6rem;text-align:left}",
        "</style>",
        "</head>",
        "<body>",
        "<h1>Star Map PR Preview</h1>",
        "<section aria-label=\"Provenance\">",
        "<h2>Provenance</h2>",
        f"<p>Base: <code>{e(prov['base_sha'])}</code><br>Head: <code>{e(prov['head_sha'])}</code><br>Candidate: <code>{e(prov['candidate_sha'])}</code></p>",
        f"<p>Schemas: base v{e(schemas['base'])} &rarr; candidate v{e(schemas['candidate'])} | Skills: {e(counts['skills']['base'])} &rarr; {e(counts['skills']['candidate'])} | Lanes: {e(counts['lanes']['base'])} &rarr; {e(counts['lanes']['candidate'])} | Changes: {e(counts['changes'])}</p>",
        "<p>Machine-readable diff: <a href=\"diff.json\">diff.json</a></p>",
        "<div class=\"warn\"><strong>Untrusted PR content:</strong> This entire preview artifact (<code>index.html</code>, <code>diff.json</code>, and <code>site/</code> at <a href=\"site/index.html\">site/index.html</a>) is generated from PR candidate files. Treat every file as untrusted PR content and inspect only in an isolated local viewer or server.</div>",
        "</section>",
        "<section aria-label=\"Inventory Diff\">",
        "<h2>Inventory Diff</h2>",
        diff_table,
        "</section>",
        "<section aria-label=\"Canonical Groups\">",
        "<h2>Canonical Groups</h2>",
        "".join(group_sections),
        "</section>",
        "<section aria-label=\"Lanes\">",
        "<h2>Lanes</h2>",
        f"<ul>{''.join(lane_items)}</ul>",
        "</section>",
        "</body>",
        "</html>",
        "",
    ])


def _validate_candidate_tree(candidate_site: Path) -> List[Path]:
    """Validate no symlinks, traversal, or non-regular files exist inside candidate_site."""
    root = candidate_site.resolve()
    if not root.is_dir() or os.path.islink(candidate_site):
        raise PreviewError(f"{candidate_site}: candidate site must be a real directory")

    files: List[Path] = []
    for dirpath, dirnames, filenames in os.walk(root, topdown=True, followlinks=False):
        dp = Path(dirpath)
        for dname in dirnames:
            dpath = dp / dname
            st = os.lstat(dpath)
            if stat.S_ISLNK(st.st_mode) or not stat.S_ISDIR(st.st_mode):
                raise PreviewError(f"{dpath}: symlink or non-directory in candidate tree")
            if not dpath.resolve().is_relative_to(root):
                raise PreviewError(f"{dpath}: escapes candidate tree")
        for fname in filenames:
            fpath = dp / fname
            st = os.lstat(fpath)
            if stat.S_ISLNK(st.st_mode) or not stat.S_ISREG(st.st_mode):
                raise PreviewError(f"{fpath}: symlink or non-regular file in candidate tree")
            if not fpath.resolve().is_relative_to(root):
                raise PreviewError(f"{fpath}: escapes candidate tree")
            files.append(fpath)
    return files


def _check_disjoint_out(out_dir: Path, base_site: Path, cand_site: Path) -> Path:
    out_res = out_dir.resolve()
    for label, inp in (("base-site", base_site), ("candidate-site", cand_site)):
        inp_res = inp.resolve()
        if out_res == inp_res or out_res.is_relative_to(inp_res) or inp_res.is_relative_to(out_res):
            raise PreviewError(f"--out {out_dir} must be outside {label} {inp}")
    if out_dir.exists() and (os.path.islink(out_dir) or not out_dir.is_dir()):
        raise PreviewError(f"--out {out_dir} exists and is not a directory")
    if out_dir.exists() and any(out_dir.iterdir()):
        raise PreviewError(f"--out {out_dir} must be empty or nonexistent")
    return out_res


def run_compare(args: argparse.Namespace) -> int:
    for label, sha in (("base-sha", args.base_sha), ("head-sha", args.head_sha), ("candidate-sha", args.candidate_sha)):
        if not SHA40_RE.fullmatch(sha):
            raise PreviewError(f"--{label} must be a 40-char lowercase Git SHA, got {sha!r}")

    _check_disjoint_out(args.out, args.base_site, args.candidate_site)
    base_snap = validate_snapshot(args.base_site)
    cand_snap = validate_snapshot(args.candidate_site)
    cand_files = _validate_candidate_tree(args.candidate_site)

    if not args.base_sha.startswith(base_snap.commit_prefix):
        raise PreviewError(
            f"--base-sha {args.base_sha} does not match base snapshot commit prefix {base_snap.commit_prefix!r}"
        )
    if not args.candidate_sha.startswith(cand_snap.commit_prefix):
        raise PreviewError(
            f"--candidate-sha {args.candidate_sha} does not match candidate snapshot commit prefix {cand_snap.commit_prefix!r}"
        )

    diff = build_diff(base_snap, cand_snap, args.base_sha, args.head_sha, args.candidate_sha)
    summary_md = render_summary(diff)
    diff_json = json.dumps(diff, indent=2, sort_keys=False) + "\n"
    index_html = render_index_html(cand_snap, diff)

    args.out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=args.out.parent, prefix=".map-preview-stage-") as stage_raw:
        stage = Path(stage_raw)
        stage_res = stage.resolve()
        site_dst = stage / "site"
        site_dst.mkdir()
        cand_root = args.candidate_site.resolve()
        for src in cand_files:
            rel = src.relative_to(cand_root)
            dst = (site_dst / rel).resolve()
            if not dst.is_relative_to(stage_res):
                raise PreviewError(f"output path escapes staging directory: {dst}")
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src, dst)

        for name, content in (("summary.md", summary_md), ("diff.json", diff_json), ("index.html", index_html)):
            dst = (stage / name).resolve()
            if not dst.is_relative_to(stage_res):
                raise PreviewError(f"output path escapes staging directory: {dst}")
            dst.write_text(content, encoding="utf-8")

        total_bytes = sum(p.stat().st_size for p in stage.rglob("*") if p.is_file())
        if total_bytes > MAX_OUTPUT_BYTES:
            raise PreviewError(
                f"preview output size {total_bytes} bytes exceeds 15 MiB cap ({MAX_OUTPUT_BYTES} bytes)"
            )

        if args.out.exists():
            args.out.rmdir()
        shutil.move(str(stage), str(args.out))

    return 0


def main(argv: Optional[List[str]] = None) -> int:
    parser = argparse.ArgumentParser(description="Validate and compare Star Map snapshots for PR previews.")
    parser.add_argument("--validate-site", type=Path, help="validate a single generated site directory")
    parser.add_argument("--base-site", type=Path)
    parser.add_argument("--candidate-site", type=Path)
    parser.add_argument("--base-sha")
    parser.add_argument("--head-sha")
    parser.add_argument("--candidate-sha")
    parser.add_argument("--out", type=Path)
    args = parser.parse_args(argv)

    try:
        if args.validate_site is not None:
            if any(x is not None for x in (args.base_site, args.candidate_site, args.base_sha, args.head_sha, args.candidate_sha, args.out)):
                raise PreviewError("--validate-site cannot be combined with comparison arguments")
            validate_snapshot(args.validate_site)
            return 0

        missing = [
            flag
            for flag, val in (
                ("--base-site", args.base_site),
                ("--candidate-site", args.candidate_site),
                ("--base-sha", args.base_sha),
                ("--head-sha", args.head_sha),
                ("--candidate-sha", args.candidate_sha),
                ("--out", args.out),
            )
            if val is None
        ]
        if missing:
            raise PreviewError(f"missing required arguments: {', '.join(missing)}")
        return run_compare(args)
    except PreviewError as exc:
        print(f"map_preview: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
