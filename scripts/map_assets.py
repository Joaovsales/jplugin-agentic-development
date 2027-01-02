#!/usr/bin/env python3
"""Validate and project Jplugin Star Map release media (specs/solar-system-viewer.md)."""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
import struct
import subprocess
import sys
import zlib
from pathlib import Path
from typing import Any
from urllib.parse import urlparse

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

# Exact body and photo bindings mapped onto the 24 independently audited & decoded assets below.
EXPECTED_BODY_BINDINGS = {
    "mercury": {"overview": "mercury-base-1k"},
    "venus": {"overview": "venus-base-1k"},
    "earth": {"overview": "earth-base-1k"},
    "mars": {"overview": "mars-base-1k"},
    "uranus": {"overview": "uranus-base-1k"},
    "neptune": {"overview": "neptune-base-1k"},
    "jupiter": {"overview": "jupiter-base-1k", "color": "jupiter-base-2k", "detail": "jupiter-detail-1k"},
    "europa": {"overview": "europa-base-1k", "color": "europa-base-2k", "detail": "europa-detail-1k"},
    "saturn": {"overview": "saturn-base-1k", "color": "saturn-base-2k", "detail": "saturn-detail-1k", "ring": "saturn-rings"},
}

EXPECTED_PHOTO_BINDINGS = {
    "jupiter-juno-io": ("jupiter", "jupiter-juno-io-preview", "jupiter-juno-io-inspection"),
    "europa-galileo": ("europa", "europa-galileo-preview", "europa-galileo-inspection"),
    "saturn-cassini": ("saturn", "saturn-cassini-preview", "saturn-cassini-inspection"),
    "saturn-webb": ("saturn", "saturn-webb-preview", "saturn-webb-inspection"),
}

# Trusted release inventory: binds each asset ID to exact decoded dimensions, provenance, license, and SHA-256 bytes.
AUDITED_ASSETS = {
    "earth-base-1k": {"path": "earth/base-1k.webp", "width": 1024, "height": 512, "channels": "RGB", "color_space": "srgb", "projection": "equirectangular", "source_url": "https://www.solarsystemscope.com/textures/download/2k_earth_daymap.jpg", "credit": "Solar System Scope / INOVE", "license": "CC BY 4.0", "license_url": "https://creativecommons.org/licenses/by/4.0/", "sha256": "9bbd3c5ad1c16bf0cbc86641a120f8c7c2492011578368c4463d93693158db84"},
    "europa-base-1k": {"path": "europa/base-1k.webp", "width": 1024, "height": 512, "channels": "RGB", "color_space": "srgb", "projection": "equirectangular", "source_url": "https://astrogeology.usgs.gov/search/map/Europa/Voyager-Galileo/Europa_Voyager_GalileoSSI_global_mosaic_500m", "credit": "USGS Astrogeology Science Center / NASA / JPL-Caltech", "license": "U.S. Government Public Domain", "license_url": "https://www.usgs.gov/information-policies-and-instructions/copyrights-and-credits", "sha256": "565dfc58689dc6668a53b709bbdd522f90e5c7b59de8f9874194636cfc71d63a"},
    "europa-base-2k": {"path": "europa/base-2k.webp", "width": 2048, "height": 1024, "channels": "RGB", "color_space": "srgb", "projection": "equirectangular", "source_url": "https://astrogeology.usgs.gov/search/map/Europa/Voyager-Galileo/Europa_Voyager_GalileoSSI_global_mosaic_500m", "credit": "USGS Astrogeology Science Center / NASA / JPL-Caltech", "license": "U.S. Government Public Domain", "license_url": "https://www.usgs.gov/information-policies-and-instructions/copyrights-and-credits", "sha256": "94c3245a3671ea7aa0dd42005e2561fe89b2e43c667621c58e7d6a9b44601e0f"},
    "europa-detail-1k": {"path": "europa/detail-1k.png", "width": 1024, "height": 512, "channels": "RGB", "color_space": "linear", "projection": "equirectangular", "source_url": "https://astrogeology.usgs.gov/search/map/Europa/Voyager-Galileo/Europa_Voyager_GalileoSSI_global_mosaic_500m", "credit": "USGS Astrogeology Science Center / NASA / JPL-Caltech (source); Jplugin (derived visual relief and roughness)", "license": "U.S. Government Public Domain (source); Jplugin processing", "license_url": "https://www.usgs.gov/information-policies-and-instructions/copyrights-and-credits", "sha256": "58e9486d73fd84c7fbab1baa41f4247ffe174d85e9d63ea268efc516a64e46b0"},
    "europa-galileo-inspection": {"path": "europa/galileo-2300.webp", "width": 2300, "height": 1700, "channels": "RGB", "color_space": "srgb", "projection": "photo", "source_url": "https://science.nasa.gov/missions/europa-clipper/europa-clipper-resources/europas-stunning-surface/", "credit": "NASA/JPL-Caltech/SETI Institute", "license": "NASA/JPL Image Use Policy", "license_url": "https://www.jpl.nasa.gov/jpl-image-use-policy/", "sha256": "ac21741b89ca1909eef2b67fcbf08646ab25b891f1f16ddd7477898535e7fa17"},
    "europa-galileo-preview": {"path": "europa/galileo-640.webp", "width": 640, "height": 473, "channels": "RGB", "color_space": "srgb", "projection": "photo", "source_url": "https://science.nasa.gov/missions/europa-clipper/europa-clipper-resources/europas-stunning-surface/", "credit": "NASA/JPL-Caltech/SETI Institute", "license": "NASA/JPL Image Use Policy", "license_url": "https://www.jpl.nasa.gov/jpl-image-use-policy/", "sha256": "c3fef92eba5a1e540543a5f0ea36400417f5ccb1c40eabbc28ad744f4dc2bd53"},
    "jupiter-base-1k": {"path": "jupiter/base-1k.webp", "width": 1024, "height": 512, "channels": "RGB", "color_space": "srgb", "projection": "equirectangular", "source_url": "https://www.solarsystemscope.com/textures/download/2k_jupiter.jpg", "credit": "Solar System Scope / INOVE", "license": "CC BY 4.0", "license_url": "https://creativecommons.org/licenses/by/4.0/", "sha256": "dfbf71f19c83d33eba6d577345d738cfd5ea13a0fb8ca6e130266ed757cedbba"},
    "jupiter-base-2k": {"path": "jupiter/base-2k.webp", "width": 2048, "height": 1024, "channels": "RGB", "color_space": "srgb", "projection": "equirectangular", "source_url": "https://www.solarsystemscope.com/textures/download/2k_jupiter.jpg", "credit": "Solar System Scope / INOVE", "license": "CC BY 4.0", "license_url": "https://creativecommons.org/licenses/by/4.0/", "sha256": "4acb05cdb9161cdef25b9ce4b6f1b5a39894f6d664697e2d1ad3133f77425ae9"},
    "jupiter-detail-1k": {"path": "jupiter/detail-1k.png", "width": 1024, "height": 512, "channels": "RGB", "color_space": "linear", "projection": "equirectangular", "source_url": "https://www.solarsystemscope.com/textures/download/2k_jupiter.jpg", "credit": "Solar System Scope / INOVE (source); Jplugin (derived cloud contrast and roughness masks)", "license": "CC BY 4.0", "license_url": "https://creativecommons.org/licenses/by/4.0/", "sha256": "0fa4e994ceed2261bc112530a8753a9e1ed3bf092392f0fcc1a9eb3237202eaa"},
    "jupiter-juno-io-inspection": {"path": "jupiter/juno-io-3072.webp", "width": 3072, "height": 1740, "channels": "RGB", "color_space": "srgb", "projection": "photo", "source_url": "https://commons.wikimedia.org/wiki/File:PIA25726-Jupiter%2BMoonIo-Juno-20230731.jpg", "credit": "NASA/JPL-Caltech/SwRI/MSSS, processing by Alain Mirón Velázquez", "license": "CC BY 3.0", "license_url": "https://creativecommons.org/licenses/by/3.0/", "sha256": "cb6d4010701e8e161166c04767a099b1034666579c5451a67735d856ec406236"},
    "jupiter-juno-io-preview": {"path": "jupiter/juno-io-640.webp", "width": 640, "height": 362, "channels": "RGB", "color_space": "srgb", "projection": "photo", "source_url": "https://commons.wikimedia.org/wiki/File:PIA25726-Jupiter%2BMoonIo-Juno-20230731.jpg", "credit": "NASA/JPL-Caltech/SwRI/MSSS, processing by Alain Mirón Velázquez", "license": "CC BY 3.0", "license_url": "https://creativecommons.org/licenses/by/3.0/", "sha256": "05100b1150b9521c86b664a195805663901b32b0a0ecdb209374c279f8ed4ca0"},
    "mars-base-1k": {"path": "mars/base-1k.webp", "width": 1024, "height": 512, "channels": "RGB", "color_space": "srgb", "projection": "equirectangular", "source_url": "https://www.solarsystemscope.com/textures/download/2k_mars.jpg", "credit": "Solar System Scope / INOVE", "license": "CC BY 4.0", "license_url": "https://creativecommons.org/licenses/by/4.0/", "sha256": "b5bcf762a8fd704d185688cb3343510ef05eb52bf4b42e2e89c728a1f856e001"},
    "mercury-base-1k": {"path": "mercury/base-1k.webp", "width": 1024, "height": 512, "channels": "RGB", "color_space": "srgb", "projection": "equirectangular", "source_url": "https://www.solarsystemscope.com/textures/download/2k_mercury.jpg", "credit": "Solar System Scope / INOVE", "license": "CC BY 4.0", "license_url": "https://creativecommons.org/licenses/by/4.0/", "sha256": "84b29bc531c911c5b76136160b984dfffb08bec7b94a9e27236ebe6ea700ba38"},
    "neptune-base-1k": {"path": "neptune/base-1k.webp", "width": 1024, "height": 512, "channels": "RGB", "color_space": "srgb", "projection": "equirectangular", "source_url": "https://www.solarsystemscope.com/textures/download/2k_neptune.jpg", "credit": "Solar System Scope / INOVE", "license": "CC BY 4.0", "license_url": "https://creativecommons.org/licenses/by/4.0/", "sha256": "c2afe5f1a61f2dd4b34b90ca0e1e89fb0b23aed420a25a74439051bf115b19c5"},
    "saturn-base-1k": {"path": "saturn/base-1k.webp", "width": 1024, "height": 512, "channels": "RGB", "color_space": "srgb", "projection": "equirectangular", "source_url": "https://www.solarsystemscope.com/textures/download/2k_saturn.jpg", "credit": "Solar System Scope / INOVE", "license": "CC BY 4.0", "license_url": "https://creativecommons.org/licenses/by/4.0/", "sha256": "3cf8ec19bc8749464f48283222f9861029c665a0cbe70ad4da1f7d66502ae9e1"},
    "saturn-base-2k": {"path": "saturn/base-2k.webp", "width": 2048, "height": 1024, "channels": "RGB", "color_space": "srgb", "projection": "equirectangular", "source_url": "https://www.solarsystemscope.com/textures/download/2k_saturn.jpg", "credit": "Solar System Scope / INOVE", "license": "CC BY 4.0", "license_url": "https://creativecommons.org/licenses/by/4.0/", "sha256": "e1f4f5f6721ad983d924c3ce299f928d5d2a408c5db2ff883323b518aeebcf87"},
    "saturn-cassini-inspection": {"path": "saturn/cassini-4096.webp", "width": 4096, "height": 2094, "channels": "RGB", "color_space": "srgb", "projection": "photo", "source_url": "https://science.nasa.gov/svs/true-saturn/", "credit": "NASA/JPL/Space Science Institute", "license": "NASA/JPL Image Use Policy", "license_url": "https://www.jpl.nasa.gov/jpl-image-use-policy/", "sha256": "e4bcb6ee7c0a84da6277a22332aaa7cec4bdca032a1368960f484142b529f444"},
    "saturn-cassini-preview": {"path": "saturn/cassini-640.webp", "width": 640, "height": 327, "channels": "RGB", "color_space": "srgb", "projection": "photo", "source_url": "https://science.nasa.gov/svs/true-saturn/", "credit": "NASA/JPL/Space Science Institute", "license": "NASA/JPL Image Use Policy", "license_url": "https://www.jpl.nasa.gov/jpl-image-use-policy/", "sha256": "e19d4c0e5e318900b9a3e7fcd5c9fa5dd409679d2c86dbd4c56b90ca3cc99ff8"},
    "saturn-detail-1k": {"path": "saturn/detail-1k.png", "width": 1024, "height": 512, "channels": "RGB", "color_space": "linear", "projection": "equirectangular", "source_url": "https://www.solarsystemscope.com/textures/download/2k_saturn.jpg", "credit": "Solar System Scope / INOVE (source); Jplugin (derived cloud contrast and roughness masks)", "license": "CC BY 4.0", "license_url": "https://creativecommons.org/licenses/by/4.0/", "sha256": "82f11c6e86d2695992dddea910d105c131093ab417b0d99bc99f42b8b8199ba6"},
    "saturn-rings": {"path": "saturn/rings.png", "width": 2048, "height": 16, "channels": "RGBA", "color_space": "srgb", "projection": "radial", "source_url": "https://www.solarsystemscope.com/textures/download/2k_saturn_ring_alpha.png", "credit": "Solar System Scope / INOVE", "license": "CC BY 4.0", "license_url": "https://creativecommons.org/licenses/by/4.0/", "sha256": "12d3a1d9f6b18ee32e68b332508ab06cd213622b491a70d4cce34889d122cc48"},
    "saturn-webb-inspection": {"path": "saturn/webb-2560.webp", "width": 2560, "height": 1439, "channels": "RGB", "color_space": "srgb", "projection": "photo", "source_url": "https://esawebb.org/images/saturn1/", "credit": "NASA, ESA, CSA, STScI, M. Tiscareno (SETI Institute), M. Hedman (University of Idaho), M. El Moutamid (Cornell University), M. Showalter (SETI Institute), L. Fletcher (University of Leicester), H. Hammel (AURA), J. DePasquale (STScI)", "license": "CC BY 4.0", "license_url": "https://esawebb.org/copyright/", "sha256": "801d64a28bd3e0f30fcfda38e71b7fd7cfa5bf45411402ff38b4420ca29752c9"},
    "saturn-webb-preview": {"path": "saturn/webb-640.webp", "width": 640, "height": 360, "channels": "RGB", "color_space": "srgb", "projection": "photo", "source_url": "https://esawebb.org/images/saturn1/", "credit": "NASA, ESA, CSA, STScI, M. Tiscareno (SETI Institute), M. Hedman (University of Idaho), M. El Moutamid (Cornell University), M. Showalter (SETI Institute), L. Fletcher (University of Leicester), H. Hammel (AURA), J. DePasquale (STScI)", "license": "CC BY 4.0", "license_url": "https://esawebb.org/copyright/", "sha256": "32934aac9a314dbdc1a3233f75d4f618ec72889f2a9affdcee100d3024e10317"},
    "uranus-base-1k": {"path": "uranus/base-1k.webp", "width": 1024, "height": 512, "channels": "RGB", "color_space": "srgb", "projection": "equirectangular", "source_url": "https://www.solarsystemscope.com/textures/download/2k_uranus.jpg", "credit": "Solar System Scope / INOVE", "license": "CC BY 4.0", "license_url": "https://creativecommons.org/licenses/by/4.0/", "sha256": "ead86cd4010a93839388c9c470b8353dca8e4d26b6a9f2864f221ea5de0955a2"},
    "venus-base-1k": {"path": "venus/base-1k.webp", "width": 1024, "height": 512, "channels": "RGB", "color_space": "srgb", "projection": "equirectangular", "source_url": "https://www.solarsystemscope.com/textures/download/2k_venus_atmosphere.jpg", "credit": "Solar System Scope / INOVE", "license": "CC BY 4.0", "license_url": "https://creativecommons.org/licenses/by/4.0/", "sha256": "67d4b0b0c1c10f45d5e859fdc04df1bcd4f326d82b1fdb8756372f9cfd3ab7ee"},
}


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


def _inspect_png(data: bytes, asset_id: str, repo_rel: str) -> tuple[int, int, str]:
    if not data.startswith(b"\x89PNG\r\n\x1a\n"):
        raise AssetValidationError(f"assets.{asset_id}: invalid PNG signature in {repo_rel}")
    offset = 8
    width = height = 0
    channels = ""
    saw_ihdr = False
    idat_parts: list[bytes] = []
    saw_iend = False
    while offset + 12 <= len(data):
        length = struct.unpack_from(">I", data, offset)[0]
        chunk_type = data[offset + 4:offset + 8]
        end = offset + 8 + length
        if end + 4 > len(data):
            raise AssetValidationError(f"assets.{asset_id}: truncated PNG chunk in {repo_rel}")
        payload = data[offset + 8:end]
        expected_crc = struct.unpack_from(">I", data, end)[0]
        if (zlib.crc32(chunk_type + payload) & 0xFFFFFFFF) != expected_crc:
            raise AssetValidationError(f"assets.{asset_id}: CRC mismatch in {repo_rel}")
        offset = end + 4

        if chunk_type == b"IHDR":
            if length != 13 or saw_ihdr:
                raise AssetValidationError(f"assets.{asset_id}: invalid PNG IHDR in {repo_rel}")
            width, height, bit_depth, color_type, compression, flt, interlace = struct.unpack(">IIBBBBB", payload)
            if bit_depth != 8 or compression != 0 or flt != 0 or interlace != 0:
                raise AssetValidationError(f"assets.{asset_id}: unsupported PNG encoding flags in {repo_rel}")
            if color_type == 2:
                channels = "RGB"
            elif color_type == 6:
                channels = "RGBA"
            else:
                raise AssetValidationError(f"assets.{asset_id}: unsupported PNG color_type {color_type}")
            saw_ihdr = True
        elif chunk_type in (b"tEXt", b"zTXt", b"iTXt", b"eXIf", b"iCCP"):
            raise AssetValidationError(
                f"assets.{asset_id}: prohibited metadata chunk {chunk_type.decode('ascii', 'replace')} in {repo_rel}"
            )
        elif chunk_type == b"IDAT":
            idat_parts.append(payload)
        elif chunk_type == b"IEND":
            saw_iend = True
            break
    if not (saw_ihdr and idat_parts and saw_iend) or offset != len(data):
        raise AssetValidationError(f"assets.{asset_id}: incomplete PNG stream in {repo_rel}")
    try:
        decoded = zlib.decompress(b"".join(idat_parts))
    except zlib.error as exc:
        raise AssetValidationError(f"assets.{asset_id}: invalid PNG IDAT stream in {repo_rel}: {exc}") from exc
    bpp = 3 if channels == "RGB" else 4
    stride = 1 + width * bpp
    if len(decoded) != height * stride:
        raise AssetValidationError(
            f"assets.{asset_id}: decoded PNG scanlines {len(decoded)} != expected {height * stride} in {repo_rel}"
        )
    for row in range(height):
        if decoded[row * stride] not in (0, 1, 2, 3, 4):
            raise AssetValidationError(f"assets.{asset_id}: invalid PNG scanline filter at row {row} in {repo_rel}")
    return width, height, channels


def _inspect_webp(data: bytes, asset_id: str, repo_rel: str) -> tuple[int, int, str]:
    if len(data) < 20 or data[:4] != b"RIFF" or data[8:12] != b"WEBP":
        raise AssetValidationError(f"assets.{asset_id}: invalid WebP header in {repo_rel}")
    riff_size = struct.unpack_from("<I", data, 4)[0]
    if riff_size + 8 != len(data):
        raise AssetValidationError(f"assets.{asset_id}: truncated RIFF WebP stream in {repo_rel}")
    offset = 12
    vp8x_info: tuple[int, int, str] | None = None
    frame_info: tuple[int, int, str] | None = None
    while offset + 8 <= len(data):
        fourcc = data[offset:offset + 4]
        sz = struct.unpack_from("<I", data, offset + 4)[0]
        end = offset + 8 + sz
        if end > len(data):
            raise AssetValidationError(f"assets.{asset_id}: truncated WebP chunk in {repo_rel}")
        payload = data[offset + 8:end]
        offset = end + (sz & 1)
        if fourcc in (b"EXIF", b"XMP ", b"ICCP"):
            raise AssetValidationError(
                f"assets.{asset_id}: prohibited metadata chunk {fourcc.decode('ascii', 'replace')} in {repo_rel}"
            )
        if fourcc == b"VP8 " and frame_info is None:
            if len(payload) < 10 or (payload[0] & 1) != 0 or payload[3:6] != b"\x9d\x01\x2a":
                raise AssetValidationError(f"assets.{asset_id}: invalid VP8 frame in {repo_rel}")
            raw_w, raw_h = struct.unpack_from("<HH", payload, 6)
            frame_info = (raw_w & 0x3FFF, raw_h & 0x3FFF, "RGB")
        elif fourcc == b"VP8L" and frame_info is None:
            if len(payload) < 5 or payload[0] != 0x2F:
                raise AssetValidationError(f"assets.{asset_id}: invalid VP8L frame in {repo_rel}")
            bits = struct.unpack_from("<I", payload, 1)[0]
            frame_info = ((bits & 0x3FFF) + 1, ((bits >> 14) & 0x3FFF) + 1, "RGBA" if ((bits >> 28) & 1) else "RGB")
        elif fourcc == b"VP8X" and vp8x_info is None:
            if len(payload) < 10:
                raise AssetValidationError(f"assets.{asset_id}: invalid VP8X chunk in {repo_rel}")
            flags = payload[0]
            if flags & 0x2C:
                raise AssetValidationError(f"assets.{asset_id}: prohibited WebP metadata flags in {repo_rel}")
            vp8x_info = (
                1 + int.from_bytes(payload[4:7], "little"),
                1 + int.from_bytes(payload[7:10], "little"),
                "RGBA" if (flags & 0x10) else "RGB",
            )
    if frame_info is None:
        raise AssetValidationError(f"assets.{asset_id}: missing image frame chunk (VP8/VP8L) in {repo_rel}")
    width, height, channels = frame_info
    if vp8x_info is not None:
        if (width, height) != (vp8x_info[0], vp8x_info[1]):
            raise AssetValidationError(
                f"assets.{asset_id}: VP8X canvas {vp8x_info[0]}x{vp8x_info[1]} != frame {width}x{height} in {repo_rel}"
            )
        channels = vp8x_info[2]
    if not width or not height or not channels:
        raise AssetValidationError(f"assets.{asset_id}: missing WebP dimensions in {repo_rel}")
    return width, height, channels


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

    data = (assets_root / rel).read_bytes()
    actual_bytes = len(data)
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

    if rel.endswith(".webp"):
        width, height, channels = _inspect_webp(data, asset_id, repo_rel)
    elif rel.endswith(".png"):
        width, height, channels = _inspect_png(data, asset_id, repo_rel)
    else:
        raise AssetValidationError(f"assets.{asset_id}: unsupported image extension {rel!r}")

    if (width, height) != (rec["width"], rec["height"]):
        raise AssetValidationError(
            f"assets.{asset_id}: dimensions {width}x{height} != declared {rec['width']}x{rec['height']}"
        )
    if channels != rec["channels"]:
        raise AssetValidationError(
            f"assets.{asset_id}: channels {channels} != declared {rec['channels']}"
        )

    audited = AUDITED_ASSETS.get(asset_id)
    if audited is None:
        raise AssetValidationError(f"assets.{asset_id}: not in audited release inventory")
    actual_sha = hashlib.sha256(data).hexdigest()
    if actual_sha != audited["sha256"]:
        raise AssetValidationError(
            f"assets.{asset_id}: content digest {actual_sha} != audited {audited['sha256']} in {repo_rel}"
        )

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
    audited = AUDITED_ASSETS.get(asset_id)
    if audited is None:
        raise AssetValidationError(f"assets.{asset_id}: unknown release asset ID")
    for field in ("path", "width", "height", "channels", "color_space", "projection", "source_url", "credit", "license", "license_url"):
        if rec[field] != audited[field]:
            raise AssetValidationError(
                f"assets.{asset_id}.{field}: {rec[field]!r} != audited {audited[field]!r}"
            )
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

    def verify_binding(role: str, aid: str, expected_aid: str) -> None:
        if aid != expected_aid:
            raise AssetValidationError(f"{role}: expected asset {expected_aid!r}, got {aid!r}")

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
        verify_binding(f"bodies.{body_id}.overview", ov_id, EXPECTED_BODY_BINDINGS[body_id]["overview"])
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
            verify_binding(f"bodies.{body_id}.inspection.color", col_id, EXPECTED_BODY_BINDINGS[body_id]["color"])
            verify_binding(f"bodies.{body_id}.inspection.detail", det_id, EXPECTED_BODY_BINDINGS[body_id]["detail"])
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
                verify_binding("bodies.saturn.ring", ring_id, EXPECTED_BODY_BINDINGS["saturn"]["ring"])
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
        exp_card = EXPECTED_PHOTO_BINDINGS.get(card_id)
        if not exp_card or p["body"] != exp_card[0] or prev_id != exp_card[1] or insp_id != exp_card[2]:
            raise AssetValidationError(f"photos.{card_id}: unexpected body/variant binding")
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
