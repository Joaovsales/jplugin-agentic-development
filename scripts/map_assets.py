#!/usr/bin/env python3
"""Validate and project Jplugin Star Map release media (specs/solar-system-viewer.md)."""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Any
from urllib.parse import urlparse

from PIL import Image

ASSETS_PREFIX = "docs/map/assets"
MANIFEST_REL = f"{ASSETS_PREFIX}/manifest.json"
ID_RE = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")

STANDARD_PLANETS = ("mercury", "venus", "earth", "mars", "uranus", "neptune")
PILOT_BODIES = ("jupiter", "europa", "saturn")
ALL_BODIES = STANDARD_PLANETS + PILOT_BODIES

BASE_ASSET_KEYS = frozenset({
    "path", "width", "height", "channels", "max_bytes", "color_space",
    "projection", "source_url", "license", "license_url", "credit", "transformations",
})
GLOBE_EXTRA_KEYS = frozenset({"depiction", "coverage_note"})
BODY_KEYS = frozenset({"profile", "overview", "inspection", "ring"})
PHOTO_KEYS = frozenset({"body", "preview", "inspection", "alt", "caption"})

PRIVATE_PATH_MARKERS = (
    "/home/", "/users/", "c:\\", "assetslibrary", "solar_system_assets_dir",
    "credits.md", "tasks/runs/", "tasks/sessions/", "tasks/solutions/",
)

# Spec per-file KiB ceilings (1 KiB = 1024 bytes)
SPEC_FILE_CAPS_KIB = {
    "mercury/base-1k.webp": 40,
    "venus/base-1k.webp": 40,
    "earth/base-1k.webp": 40,
    "mars/base-1k.webp": 40,
    "uranus/base-1k.webp": 40,
    "neptune/base-1k.webp": 40,
    "jupiter/base-1k.webp": 90,
    "jupiter/base-2k.webp": 220,
    "jupiter/detail-1k.png": 80,
    "europa/base-1k.webp": 90,
    "europa/base-2k.webp": 210,
    "europa/detail-1k.png": 95,
    "saturn/base-1k.webp": 90,
    "saturn/base-2k.webp": 210,
    "saturn/detail-1k.png": 80,
    "saturn/rings.png": 22,
    "jupiter/juno-io-640.webp": 40,
    "jupiter/juno-io-3072.webp": 330,
    "europa/galileo-640.webp": 40,
    "europa/galileo-2300.webp": 300,
    "saturn/cassini-640.webp": 50,
    "saturn/cassini-4096.webp": 480,
    "saturn/webb-640.webp": 40,
    "saturn/webb-2560.webp": 300,
}

PILOT_OVERVIEW_MAX_BYTES = 292 * 1024
STANDARD_OVERVIEW_MAX_BYTES = 240 * 1024
PHOTO_PREVIEW_MAX_BYTES = 170 * 1024
PHOTO_FULL_MAX_BYTES = 1410 * 1024
RELEASE_MEDIA_MAX_BYTES = 3040 * 1024


class AssetValidationError(ValueError):
    """Raised when the release media manifest or binary assets violate contract."""


def _is_int(value: Any) -> bool:
    return isinstance(value, int) and not isinstance(value, bool)


def _reject_duplicate_keys(pairs: list[tuple[str, Any]]) -> dict[str, Any]:
    obj: dict[str, Any] = {}
    for key, val in pairs:
        if key in obj:
            raise AssetValidationError(f"Duplicate JSON key: {key!r}")
        obj[key] = val
    return obj


def _load_strict_json(path: Path) -> Any:
    try:
        raw = path.read_text(encoding="utf-8")
    except OSError as exc:
        raise AssetValidationError(f"Cannot read {path}: {exc}") from exc
    try:
        return json.loads(raw, object_pairs_hook=_reject_duplicate_keys)
    except (json.JSONDecodeError, AssetValidationError) as exc:
        raise AssetValidationError(f"Invalid JSON in {path}: {exc}") from exc


def _check_safe_string(value: Any, ctx: str) -> str:
    if not isinstance(value, str) or not value.strip():
        raise AssetValidationError(f"{ctx}: must be a nonempty string")
    low = value.lower()
    for marker in PRIVATE_PATH_MARKERS:
        if marker in low:
            raise AssetValidationError(f"{ctx}: prohibited private reference {marker!r}")
    return value


def _check_https_url(value: Any, ctx: str) -> str:
    text = _check_safe_string(value, ctx)
    parsed = urlparse(text)
    if parsed.scheme != "https" or not parsed.netloc:
        raise AssetValidationError(f"{ctx}: expected https URL, got {text!r}")
    return text


def _check_rel_asset_path(value: Any, ctx: str) -> str:
    rel = _check_safe_string(value, ctx)
    if (
        rel.startswith("/")
        or "\\" in rel
        or "?" in rel
        or "#" in rel
        or ":" in rel
        or ".." in rel.split("/")
    ):
        raise AssetValidationError(f"{ctx}: unsafe asset path {rel!r}")
    if not rel.endswith((".webp", ".png")):
        raise AssetValidationError(f"{ctx}: unsupported extension in {rel!r}")
    return rel


def _check_no_symlinks(base: Path, target: Path, ctx: str) -> None:
    if base.is_symlink():
        raise AssetValidationError(f"{ctx}: symlink not allowed at {base}")
    cur = base
    for part in target.relative_to(base).parts:
        cur = cur / part
        if cur.is_symlink():
            raise AssetValidationError(f"{ctx}: symlink not allowed at {cur}")


def _validate_image_binary(repo: Path, assets_root: Path, asset_id: str, rec: dict[str, Any], tracked: set[str]) -> int:
    rel = rec["path"]
    repo_rel = f"{ASSETS_PREFIX}/{rel}"
    if repo_rel not in tracked:
        raise AssetValidationError(f"assets.{asset_id}: {repo_rel} is not tracked in git")
    file_path = (assets_root / rel).resolve()
    if not file_path.is_relative_to(assets_root.resolve()):
        raise AssetValidationError(f"assets.{asset_id}: {rel} escapes {ASSETS_PREFIX}")
    _check_no_symlinks(assets_root, assets_root / rel, f"assets.{asset_id}")
    if not (assets_root / rel).is_file():
        raise AssetValidationError(f"assets.{asset_id}: missing file {repo_rel}")

    actual_bytes = (assets_root / rel).stat().st_size
    if actual_bytes <= 0:
        raise AssetValidationError(f"assets.{asset_id}: empty file {repo_rel}")
    if actual_bytes > rec["max_bytes"]:
        raise AssetValidationError(
            f"assets.{asset_id}: {actual_bytes} bytes exceeds max_bytes {rec['max_bytes']}"
        )
    spec_cap = SPEC_FILE_CAPS_KIB.get(rel)
    if spec_cap is not None and actual_bytes > spec_cap * 1024:
        raise AssetValidationError(
            f"assets.{asset_id}: {actual_bytes} bytes exceeds spec ceiling {spec_cap * 1024}"
        )

    expected_fmt = "WEBP" if rel.endswith(".webp") else "PNG"
    try:
        with Image.open(assets_root / rel) as im:
            im.load()
            if im.format != expected_fmt:
                raise AssetValidationError(
                    f"assets.{asset_id}: expected {expected_fmt}, got {im.format}"
                )
            if (im.width, im.height) != (rec["width"], rec["height"]):
                raise AssetValidationError(
                    f"assets.{asset_id}: dimensions {im.width}x{im.height} != declared {rec['width']}x{rec['height']}"
                )
            if im.mode != rec["channels"]:
                raise AssetValidationError(
                    f"assets.{asset_id}: channels {im.mode} != declared {rec['channels']}"
                )
            if im.info.get("exif") or im.info.get("xmp") or im.info.get("icc_profile"):
                raise AssetValidationError(
                    f"assets.{asset_id}: prohibited embedded metadata chunk in {repo_rel}"
                )
            for k, v in im.info.items():
                if isinstance(v, (str, bytes)):
                    s = v.decode("utf-8", errors="replace") if isinstance(v, bytes) else v
                    low = s.lower()
                    for marker in PRIVATE_PATH_MARKERS:
                        if marker in low:
                            raise AssetValidationError(
                                f"assets.{asset_id}: prohibited metadata {k!r} in {repo_rel}"
                            )
    except AssetValidationError:
        raise
    except Exception as exc:
        raise AssetValidationError(f"assets.{asset_id}: cannot decode {repo_rel}: {exc}") from exc

    return actual_bytes


def _validate_asset_record(
    repo: Path, assets_root: Path, asset_id: str, raw: Any, tracked: set[str]
) -> tuple[dict[str, Any], int]:
    if not ID_RE.fullmatch(asset_id):
        raise AssetValidationError(f"assets.{asset_id}: invalid slug ID")
    if not isinstance(raw, dict):
        raise AssetValidationError(f"assets.{asset_id}: must be an object")

    color_space = raw.get("color_space")
    projection = raw.get("projection")
    is_globe = projection == "equirectangular" and color_space == "srgb"
    expected_keys = BASE_ASSET_KEYS | (GLOBE_EXTRA_KEYS if is_globe else frozenset())
    missing = expected_keys - set(raw)
    extra = set(raw) - expected_keys
    if missing:
        raise AssetValidationError(f"assets.{asset_id}: missing fields {sorted(missing)}")
    if extra:
        raise AssetValidationError(f"assets.{asset_id}: unlisted fields {sorted(extra)}")

    rel = _check_rel_asset_path(raw["path"], f"assets.{asset_id}.path")
    for int_field in ("width", "height", "max_bytes"):
        if not _is_int(raw[int_field]) or raw[int_field] <= 0:
            raise AssetValidationError(f"assets.{asset_id}.{int_field}: must be a positive integer")
    if raw["channels"] not in ("RGB", "RGBA"):
        raise AssetValidationError(f"assets.{asset_id}.channels: invalid {raw['channels']!r}")
    if color_space not in ("srgb", "linear"):
        raise AssetValidationError(f"assets.{asset_id}.color_space: invalid {color_space!r}")
    if projection not in ("equirectangular", "radial", "photo"):
        raise AssetValidationError(f"assets.{asset_id}.projection: invalid {projection!r}")

    _check_https_url(raw["source_url"], f"assets.{asset_id}.source_url")
    _check_safe_string(raw["license"], f"assets.{asset_id}.license")
    _check_https_url(raw["license_url"], f"assets.{asset_id}.license_url")
    _check_safe_string(raw["credit"], f"assets.{asset_id}.credit")
    transforms = raw["transformations"]
    if not isinstance(transforms, list) or not transforms:
        raise AssetValidationError(f"assets.{asset_id}.transformations: must be a nonempty list")
    for idx, item in enumerate(transforms):
        _check_safe_string(item, f"assets.{asset_id}.transformations[{idx}]")

    if is_globe:
        _check_safe_string(raw["depiction"], f"assets.{asset_id}.depiction")
        _check_safe_string(raw["coverage_note"], f"assets.{asset_id}.coverage_note")

    rec = {k: raw[k] for k in sorted(expected_keys)}
    actual_bytes = _validate_image_binary(repo, assets_root, asset_id, rec, tracked)
    return rec, actual_bytes


def validate_map_assets(repo: Path, tracked: set[str]) -> dict[str, Any]:
    """Validate docs/map/assets/manifest.json and all 24 media derivatives offline."""
    repo = repo.resolve()
    assets_root = repo / ASSETS_PREFIX
    manifest_path = repo / MANIFEST_REL

    if MANIFEST_REL not in tracked:
        raise AssetValidationError(f"{MANIFEST_REL} is not tracked in git")
    if assets_root.is_symlink() or manifest_path.is_symlink():
        raise AssetValidationError(f"Symlink not allowed at {ASSETS_PREFIX}")
    if not manifest_path.is_file():
        raise AssetValidationError(f"Missing manifest: {MANIFEST_REL}")

    raw = _load_strict_json(manifest_path)
    if not isinstance(raw, dict):
        raise AssetValidationError("manifest root must be a JSON object")
    expected_top = {"schema_version", "assets", "bodies", "photos"}
    if set(raw) != expected_top:
        raise AssetValidationError(f"manifest root keys {sorted(raw)} != {sorted(expected_top)}")
    if not _is_int(raw["schema_version"]) or raw["schema_version"] != 1:
        raise AssetValidationError(f"schema_version must be integer 1, got {raw['schema_version']!r}")

    for section in ("assets", "bodies", "photos"):
        if not isinstance(raw[section], dict):
            raise AssetValidationError(f"{section} must be a JSON object")

    assets: dict[str, dict[str, Any]] = {}
    asset_sizes: dict[str, int] = {}
    seen_paths: dict[str, str] = {}
    for asset_id, rec_raw in raw["assets"].items():
        rec, size = _validate_asset_record(repo, assets_root, asset_id, rec_raw, tracked)
        if rec["path"] in seen_paths:
            raise AssetValidationError(
                f"Duplicate asset path {rec['path']!r} in {seen_paths[rec['path']]} and {asset_id}"
            )
        seen_paths[rec["path"]] = asset_id
        assets[asset_id] = rec
        asset_sizes[asset_id] = size

    # Ensure every tracked file under docs/map/assets/ is declared
    expected_tracked = {MANIFEST_REL} | {f"{ASSETS_PREFIX}/{rec['path']}" for rec in assets.values()}
    tracked_under_assets = {p for p in tracked if p.startswith(f"{ASSETS_PREFIX}/")}
    unexpected_tracked = sorted(tracked_under_assets - expected_tracked)
    if unexpected_tracked:
        raise AssetValidationError(f"Unexpected asset files in repo: {unexpected_tracked}")

    # Validate bodies
    bodies_raw = raw["bodies"]
    if set(bodies_raw) != set(ALL_BODIES):
        raise AssetValidationError(
            f"bodies keys {sorted(bodies_raw)} must equal {sorted(ALL_BODIES)}"
        )

    used_roles: dict[str, str] = {}

    def claim_asset(aid: Any, role: str) -> str:
        if not isinstance(aid, str) or aid not in assets:
            raise AssetValidationError(f"{role}: unknown asset ID {aid!r}")
        if aid in used_roles:
            raise AssetValidationError(
                f"{role}: duplicate asset role for {aid!r} (already claimed by {used_roles[aid]})"
            )
        used_roles[aid] = role
        return aid

    bodies: dict[str, dict[str, Any]] = {}
    std_overview_paths: set[str] = set()
    std_bytes = 0
    pilot_overview_bytes = 0

    for body_id in ALL_BODIES:
        b = bodies_raw[body_id]
        if not isinstance(b, dict) or set(b) != BODY_KEYS:
            raise AssetValidationError(f"bodies.{body_id}: must have exact keys {sorted(BODY_KEYS)}")
        profile = b["profile"]
        ov_id = claim_asset(b["overview"], f"bodies.{body_id}.overview")
        ov = assets[ov_id]
        if ov["projection"] != "equirectangular" or ov["color_space"] != "srgb" or ov["channels"] != "RGB":
            raise AssetValidationError(f"bodies.{body_id}.overview: must be equirectangular sRGB RGB")

        if body_id in STANDARD_PLANETS:
            if profile != "standard_globe":
                raise AssetValidationError(f"bodies.{body_id}: standard planet must use standard_globe profile")
            if b["inspection"] is not None or b["ring"] is not None:
                raise AssetValidationError(f"bodies.{body_id}: standard planet must have null inspection and ring")
            if ov["path"] in std_overview_paths:
                raise AssetValidationError(f"bodies.{body_id}: duplicate standard globe file {ov['path']}")
            std_overview_paths.add(ov["path"])
            std_bytes += asset_sizes[ov_id]
            bodies[body_id] = {"profile": profile, "overview": ov_id, "inspection": None, "ring": None}
        else:
            expected_prof = "icy_rock" if body_id == "europa" else "gas_giant"
            if profile != expected_prof:
                raise AssetValidationError(f"bodies.{body_id}: expected profile {expected_prof!r}, got {profile!r}")
            insp = b["inspection"]
            if not isinstance(insp, dict) or set(insp) != {"color", "detail"}:
                raise AssetValidationError(f"bodies.{body_id}.inspection: must have keys ['color', 'detail']")
            col_id = claim_asset(insp["color"], f"bodies.{body_id}.inspection.color")
            det_id = claim_asset(insp["detail"], f"bodies.{body_id}.inspection.detail")
            if assets[col_id]["projection"] != "equirectangular" or assets[col_id]["color_space"] != "srgb":
                raise AssetValidationError(f"bodies.{body_id}.inspection.color: must be equirectangular srgb")
            if assets[det_id]["projection"] != "equirectangular" or assets[det_id]["color_space"] != "linear":
                raise AssetValidationError(f"bodies.{body_id}.inspection.detail: must be equirectangular linear")
            pilot_overview_bytes += asset_sizes[ov_id]

            ring_id = b["ring"]
            if body_id == "saturn":
                if ring_id is None:
                    raise AssetValidationError("bodies.saturn.ring: required for Saturn")
                ring_id = claim_asset(ring_id, "bodies.saturn.ring")
                if assets[ring_id]["projection"] != "radial" or assets[ring_id]["channels"] != "RGBA":
                    raise AssetValidationError("bodies.saturn.ring: must be radial RGBA")
                pilot_overview_bytes += asset_sizes[ring_id]
            elif ring_id is not None:
                raise AssetValidationError(f"bodies.{body_id}.ring: must be null")

            bodies[body_id] = {
                "profile": profile,
                "overview": ov_id,
                "inspection": {"color": col_id, "detail": det_id},
                "ring": ring_id,
            }

    # Validate photos
    photos_raw = raw["photos"]
    if len(photos_raw) != 4:
        raise AssetValidationError(f"photos must have 4 cards, got {len(photos_raw)}")
    photos: dict[str, dict[str, Any]] = {}
    preview_bytes = 0
    full_photo_bytes = 0

    for card_id, p in photos_raw.items():
        if not ID_RE.fullmatch(card_id):
            raise AssetValidationError(f"photos.{card_id}: invalid slug ID")
        if not isinstance(p, dict) or set(p) != PHOTO_KEYS:
            raise AssetValidationError(f"photos.{card_id}: must have exact keys {sorted(PHOTO_KEYS)}")
        if p["body"] not in PILOT_BODIES:
            raise AssetValidationError(f"photos.{card_id}.body: must be one of {PILOT_BODIES}")
        prev_id = claim_asset(p["preview"], f"photos.{card_id}.preview")
        insp_id = claim_asset(p["inspection"], f"photos.{card_id}.inspection")
        if assets[prev_id]["projection"] != "photo" or assets[insp_id]["projection"] != "photo":
            raise AssetValidationError(f"photos.{card_id}: variants must use projection 'photo'")
        if max(assets[prev_id]["width"], assets[prev_id]["height"]) >= max(assets[insp_id]["width"], assets[insp_id]["height"]):
            raise AssetValidationError(f"photos.{card_id}: preview must be smaller than inspection")
        alt = _check_safe_string(p["alt"], f"photos.{card_id}.alt")
        caption = _check_safe_string(p["caption"], f"photos.{card_id}.caption")
        preview_bytes += asset_sizes[prev_id]
        full_photo_bytes += asset_sizes[insp_id]
        photos[card_id] = {
            "body": p["body"],
            "preview": prev_id,
            "inspection": insp_id,
            "alt": alt,
            "caption": caption,
        }

    unreferenced = sorted(set(assets) - set(used_roles))
    if unreferenced:
        raise AssetValidationError(f"Unreferenced assets in manifest: {unreferenced}")
    if len(assets) != 24:
        raise AssetValidationError(f"Expected 24 release media assets, got {len(assets)}")

    total_bytes = sum(asset_sizes.values())
    if pilot_overview_bytes > PILOT_OVERVIEW_MAX_BYTES:
        raise AssetValidationError(
            f"Pilot overview+ring {pilot_overview_bytes} bytes exceeds {PILOT_OVERVIEW_MAX_BYTES}"
        )
    if std_bytes > STANDARD_OVERVIEW_MAX_BYTES:
        raise AssetValidationError(
            f"Six standard globes {std_bytes} bytes exceeds {STANDARD_OVERVIEW_MAX_BYTES}"
        )
    if preview_bytes > PHOTO_PREVIEW_MAX_BYTES:
        raise AssetValidationError(
            f"Photo previews {preview_bytes} bytes exceeds {PHOTO_PREVIEW_MAX_BYTES}"
        )
    if full_photo_bytes > PHOTO_FULL_MAX_BYTES:
        raise AssetValidationError(
            f"Photo inspections {full_photo_bytes} bytes exceeds {PHOTO_FULL_MAX_BYTES}"
        )
    if total_bytes > RELEASE_MEDIA_MAX_BYTES:
        raise AssetValidationError(
            f"Total release media {total_bytes} bytes exceeds {RELEASE_MEDIA_MAX_BYTES}"
        )

    return {
        "schema_version": 1,
        "assets": assets,
        "bodies": bodies,
        "photos": photos,
        "total_bytes": total_bytes,
    }


def _expand_asset(rec: dict[str, Any]) -> dict[str, Any]:
    out = dict(rec)
    out["path"] = f"assets/{rec['path']}"
    return out


def build_pilot_assets(validated: dict[str, Any]) -> dict[str, Any]:
    """Project validated manifest into public map-data.json pilotAssets shape."""
    assets = validated["assets"]
    bodies: dict[str, Any] = {}
    for body_id, b in validated["bodies"].items():
        insp = b["inspection"]
        bodies[body_id] = {
            "profile": b["profile"],
            "overview": _expand_asset(assets[b["overview"]]),
            "inspection": None
            if insp is None
            else {
                "color": _expand_asset(assets[insp["color"]]),
                "detail": _expand_asset(assets[insp["detail"]]),
            },
            "ring": None if b["ring"] is None else _expand_asset(assets[b["ring"]]),
        }
    photos: dict[str, Any] = {}
    for card_id, p in validated["photos"].items():
        photos[card_id] = {
            "body": p["body"],
            "preview": _expand_asset(assets[p["preview"]]),
            "inspection": _expand_asset(assets[p["inspection"]]),
            "alt": p["alt"],
            "caption": p["caption"],
        }
    return {"schema_version": 1, "bodies": bodies, "photos": photos}


def copy_asset_files(repo: Path, out: Path, validated: dict[str, Any]) -> None:
    """Copy only validated derivative files under out/assets/, excluding manifests."""
    src_root = repo / ASSETS_PREFIX
    dst_root = out / "assets"
    for rec in validated["assets"].values():
        rel = rec["path"]
        target = dst_root / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src_root / rel, target)


def _git_tracked(repo: Path) -> set[str]:
    out = subprocess.run(
        ["git", "-C", str(repo), "ls-files", "-z"],
        check=True,
        capture_output=True,
    ).stdout
    return {p for p in out.decode("utf-8").split("\0") if p and (repo / p).is_file()}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Validate Star Map public release media.")
    parser.add_argument("--repo", type=Path, default=Path(__file__).resolve().parent.parent)
    parser.add_argument("--json", action="store_true", help="Print projected pilotAssets JSON")
    args = parser.parse_args(argv)
    try:
        tracked = _git_tracked(args.repo)
        validated = validate_map_assets(args.repo, tracked)
        if args.json:
            print(json.dumps(build_pilot_assets(validated), indent=2))
        else:
            print(
                f"map-assets: {len(validated['assets'])} assets, "
                f"{len(validated['bodies'])} bodies, {len(validated['photos'])} photos, "
                f"{validated['total_bytes']} bytes OK"
            )
        return 0
    except (AssetValidationError, subprocess.CalledProcessError, OSError) as exc:
        print(f"map-assets: error: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
