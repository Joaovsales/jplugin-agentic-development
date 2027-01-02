#!/usr/bin/env python3
"""Provision pinned WebGL vendor scripts and run offline WebGL2 smoke checks.

Usage:
  check_webgl.py --provision-vendor --html docs/map/index.html
  check_webgl.py SITE_DIR [--executable CHROMIUM]

Provisioning checks STAR_MAP_VENDOR_DIR (explicit, absolute), parses the 9
pinned external <script> tags in HTML, downloads only from the pinned CDN hosts,
verifies SHA-384 integrity, and exits before importing Playwright.

Runtime check verifies STAR_MAP_VENDOR_DIR and SRI digests against SITE_DIR's
index.html, launches headless Chromium with software WebGL2, fulfills those
9 vendor URLs offline with CORS headers, aborts all other external hosts, and
exercises symbolic navigation, pause/resume, route filtering, camera return,
Guided Tour 4/8 Dysnomia layout, Improve Tour, Simplify, and mobile 390px List.
"""
import argparse
import base64
from concurrent.futures import ThreadPoolExecutor, as_completed
import functools
import gzip
import hashlib
import html.parser
import http.server
import json
import math
import os
from pathlib import Path
import subprocess
import sys
import threading
import time
import urllib.parse
import urllib.request


STARTUP_BASELINE_GZIP9 = 46532
STARTUP_GZIP9_MAX = 75204
FIRST_GROUP_BUDGET_MAX = 327680
DEFERRED_BUDGET_MAX = 245760
CUMULATIVE_BUDGET_MAX = 573440
COLD_FIRST_GROUP_PATHS = {
    "assets/jupiter/base-1k.webp",
    "assets/europa/base-1k.webp",
    "assets/saturn/base-1k.webp",
    "assets/saturn/rings.png",
}
DEFERRED_GLOBE_PATHS = {
    "assets/mercury/base-1k.webp",
    "assets/venus/base-1k.webp",
    "assets/earth/base-1k.webp",
    "assets/mars/base-1k.webp",
    "assets/uranus/base-1k.webp",
    "assets/neptune/base-1k.webp",
}


ALLOWED_HOSTS = {"cdn.jsdelivr.net", "cdnjs.cloudflare.com"}
EXPECTED_VENDOR_COUNT = 9


class ScriptParser(html.parser.HTMLParser):
    def __init__(self):
        super().__init__()
        self.scripts = []

    def handle_starttag(self, tag, attrs):
        if tag.lower() != "script":
            return
        attr = dict(attrs)
        src = attr.get("src", "")
        if src.startswith("https://") or src.startswith("http://"):
            self.scripts.append((src, attr.get("integrity", "")))


def parse_vendor_scripts(html_path: Path) -> list[tuple[str, str, str]]:
    if not html_path.is_file():
        raise RuntimeError(f"missing HTML file: {html_path}")
    parser = ScriptParser()
    parser.feed(html_path.read_text(encoding="utf-8"))
    if len(parser.scripts) != EXPECTED_VENDOR_COUNT:
        raise RuntimeError(f"expected {EXPECTED_VENDOR_COUNT} external scripts in {html_path}, found {len(parser.scripts)}")
    entries = []
    seen_names = set()
    for src, integrity in parser.scripts:
        parsed = urllib.parse.urlparse(src)
        if parsed.scheme != "https" or parsed.hostname not in ALLOWED_HOSTS:
            raise RuntimeError(f"disallowed external script URL: {src}")
        if not integrity.startswith("sha384-"):
            raise RuntimeError(f"missing sha384 integrity on {src}")
        b64_digest = integrity[len("sha384-"):]
        basename = Path(parsed.path).name
        if not basename or basename in seen_names:
            raise RuntimeError(f"conflicting or empty basename for {src}: {basename!r}")
        seen_names.add(basename)
        entries.append((src, basename, b64_digest))
    return entries


def sha384_b64(data: bytes) -> str:
    return base64.b64encode(hashlib.sha384(data).digest()).decode("ascii")


def require_vendor_dir() -> Path:
    raw = os.environ.get("STAR_MAP_VENDOR_DIR", "").strip()
    if not raw:
        raise RuntimeError("STAR_MAP_VENDOR_DIR must be explicitly set to an absolute path")
    p = Path(raw)
    if not p.is_absolute():
        raise RuntimeError(f"STAR_MAP_VENDOR_DIR must be absolute: {raw}")
    return p


def provision_vendor(html_path: Path) -> None:
    vendor_dir = require_vendor_dir()
    entries = parse_vendor_scripts(html_path)
    vendor_dir.mkdir(parents=True, exist_ok=True)
    for src, basename, expected_digest in entries:
        target = vendor_dir / basename
        if target.is_file():
            existing = target.read_bytes()
            if sha384_b64(existing) == expected_digest:
                continue
        req = urllib.request.Request(src, headers={"User-Agent": "jplugin-star-map-vendor-fetch/1.0"})
        with urllib.request.urlopen(req, timeout=30) as resp:
            if resp.status != 200:
                raise RuntimeError(f"HTTP {resp.status} fetching {src}")
            payload = resp.read()
        actual_digest = sha384_b64(payload)
        if actual_digest != expected_digest:
            raise RuntimeError(f"SHA-384 mismatch for {src}: expected {expected_digest}, got {actual_digest}")
        tmp_path = target.with_suffix(target.suffix + ".tmp")
        tmp_path.write_bytes(payload)
        tmp_path.replace(target)
    print(f"provisioned {len(entries)} verified vendor scripts in {vendor_dir}")


def load_verified_vendor_bytes(html_path: Path) -> dict[str, bytes]:
    vendor_dir = require_vendor_dir()
    if not vendor_dir.is_dir():
        raise RuntimeError(f"STAR_MAP_VENDOR_DIR directory does not exist: {vendor_dir}")
    entries = parse_vendor_scripts(html_path)
    by_url = {}
    for src, basename, expected_digest in entries:
        file_path = vendor_dir / basename
        if not file_path.is_file():
            raise RuntimeError(f"missing vendor file {file_path} for {src}")
        payload = file_path.read_bytes()
        actual_digest = sha384_b64(payload)
        if actual_digest != expected_digest:
            raise RuntimeError(f"vendor SRI mismatch for {file_path}: expected {expected_digest}, got {actual_digest}")
        by_url[src] = payload
    return by_url


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


class QuietServer(http.server.ThreadingHTTPServer):
    def handle_error(self, request, client_address):
        _, exc, _ = sys.exc_info()
        if isinstance(exc, (BrokenPipeError, ConnectionResetError, ConnectionAbortedError)):
            return
        super().handle_error(request, client_address)


def dist3(a, b) -> float:
    return math.sqrt(sum((x - y) ** 2 for x, y in zip(a, b)))


def slug_of(data: dict, stable_id: str) -> str:
    """Resolve current skill slug from immutable stable ID in snapshot."""
    return data.get("inventory", {}).get("skills", {}).get(stable_id, {}).get("slug", stable_id)


def make_offline_router(origin: str, vendor_by_url: dict[str, bytes]):
    """Serve same-origin files and SHA-384-verified vendor scripts offline."""

    def handle_route(route):
        url = route.request.url
        if url.startswith(origin):
            route.continue_()
        elif url in vendor_by_url:
            route.fulfill(
                status=200,
                content_type="application/javascript; charset=utf-8",
                headers={"Access-Control-Allow-Origin": "*"},
                body=vendor_by_url[url],
            )
        else:
            route.abort()

    return handle_route


def run_desktop_check(browser, origin: str, data: dict, vendor_by_url: dict[str, bytes], tour_only: bool = False) -> list[str]:
    problems = []
    tdd_slug = slug_of(data, "tdd")
    reg_slug = slug_of(data, "task-registry")
    spec_slug = slug_of(data, "spec-review")
    plan_slug = slug_of(data, "plan")
    slice_slug = slug_of(data, "slice")
    go_slug = slug_of(data, "go")
    ctx = browser.new_context(viewport={"width": 1280, "height": 720})
    page = ctx.new_page()
    page.set_default_timeout(45000)
    page.on("pageerror", lambda err: problems.append(f"desktop pageerror: {err}"))
    page.route("**/*", make_offline_router(origin, vendor_by_url))
    page.goto(f"{origin}?test=1")

    try:
        page.wait_for_function("() => !document.getElementById('load') && window.pilotEvidence", timeout=20000, polling=50)
    except Exception as exc:
        ctx.close()
        return problems + [f"desktop scene did not initialize: {exc}"]

    ev = page.evaluate("() => window.pilotEvidence()")
    if ev.get("renderer") is not True:
        ctx.close()
        return problems + ["WebGL2 renderer failed to initialize (fallback to 2D or disabled)"]
    if page.evaluate("() => document.body.classList.contains('list')"):
        problems.append("desktop loaded in list fallback instead of 3D")

    if ev.get("worldCount") != 12:
        problems.append(f"expected 12 worlds, got {ev.get('worldCount')}")
    if ev.get("revision") != "147":
        problems.append(f"expected THREE.REVISION 147, got {ev.get('revision')}")
    if ev.get("skills") != len(data["skills"]) or ev.get("lanes") != len(data["lanes"]):
        problems.append(f"counts mismatch: {ev.get('skills')}/{ev.get('lanes')} vs {len(data['skills'])}/{len(data['lanes'])}")
    if data.get("inventory"):
        parity = ev.get("inventoryParity", {})
        inv = data["inventory"]
        expected_sk = {sid: {"slug": rec["slug"], "status": rec["status"], "host": rec["host"]} for sid, rec in inv["skills"].items()}
        if parity.get("skills") != expected_sk:
            problems.append(f"3D inventory skill parity mismatch")
        dom_3d = page.evaluate("""() => {
          const skills = {};
          for (const b of document.querySelectorAll('#labels [data-skill][data-stable-id]')) {
            skills[b.dataset.stableId] = { slug: b.dataset.skill, status: b.dataset.moonStatus || null };
          }
          const aliases = {};
          for (const b of document.querySelectorAll('#labels [data-alias][data-target]')) {
            aliases[b.dataset.alias] = b.dataset.target;
          }
          return { skills, aliases };
        }""")
        if dom_3d["skills"] != {sid: {"slug": rec["slug"], "status": rec["status"]} for sid, rec in inv["skills"].items()}:
            problems.append("3D DOM label stable-ID/status mismatch against inventory")
        if dom_3d["aliases"] != {aid: a["target"] for aid, a in data["celestial"].get("aliases", {}).items()}:
            problems.append("3D alias target mismatch against celestial aliases")

    tracks = ev.get("tracks", {})
    planet_keys = ["mercury", "venus", "earth", "mars", "jupiter", "saturn", "uranus", "neptune"]
    planet_orbits = [tracks.get(k, {}).get("orbit") for k in planet_keys]
    if len(set(planet_orbits)) != 8 or any(o is None for o in planet_orbits):
        problems.append(f"planet tracks not distinct: {planet_orbits}")
    ordered_keys = ["mercury", "venus", "earth", "mars", "ceres", "jupiter", "saturn", "uranus", "neptune", "pluto"]
    radii = [tracks.get(k, {}).get("radius", -1) for k in ordered_keys]
    if not all(radii[i] < radii[i + 1] for i in range(len(radii) - 1)):
        problems.append(f"track radii not strictly increasing: {dict(zip(ordered_keys, radii))}")
    if tracks.get("pluto", {}).get("orbit") != "auxiliary" or tracks.get("haumea", {}).get("orbit") != "auxiliary":
        problems.append(f"pluto/haumea must share auxiliary track: {tracks.get('pluto')} / {tracks.get('haumea')}")

    if not tour_only:
        # Orbit pause & resume without jump (wait for initial flyHome to settle first)
        page.wait_for_function("() => !window.pilotEvidence().flying", timeout=20000)
        pos_t0 = page.evaluate("() => window.pilotEvidence().positions.mercury")
        try:
            page.wait_for_function(
                "([x, y, z]) => { const p = window.pilotEvidence().positions.mercury; return Math.hypot(p[0]-x, p[1]-y, p[2]-z) > 1e-4; }",
                arg=pos_t0,
                timeout=15000,
            )
        except Exception:
            problems.append("mercury did not advance in unpaused explore")

        page.click("#orbit-pause")
        page.wait_for_function("() => document.getElementById('orbit-pause').textContent === 'Resume orbit' && window.pilotEvidence().paused === true", timeout=15000, polling=50)
        pos_p0 = page.evaluate("() => window.pilotEvidence().positions.mercury")
        page.wait_for_timeout(350)
        pos_p1 = page.evaluate("() => window.pilotEvidence().positions.mercury")
        if dist3(pos_p0, pos_p1) > 1e-6:
            problems.append(f"orbit advanced while paused: {pos_p0} -> {pos_p1}")

        page.click("#orbit-pause")
        page.wait_for_function("() => document.getElementById('orbit-pause').textContent === 'Pause orbit' && window.pilotEvidence().paused === false", timeout=15000, polling=50)
        pos_r0 = page.evaluate("() => window.pilotEvidence().positions.mercury")
        if dist3(pos_p1, pos_r0) > 0.25:
            problems.append(f"orbit jumped after resuming from pause: {pos_p1} -> {pos_r0}")
        try:
            page.wait_for_function(
                "([x, y, z]) => { const p = window.pilotEvidence().positions.mercury; return Math.hypot(p[0]-x, p[1]-y, p[2]-z) > 1e-4; }",
                arg=pos_r0,
                timeout=15000,
            )
        except Exception:
            problems.append("orbit failed to resume moving after unpause")

        # Route diagram filter modes
        page.click("#panel [data-hub='jupiter']")
        page.click("#panel [data-skill='build']")
        page.wait_for_function("() => document.querySelector('#panel h2')?.textContent === '/build' && window.pilotEvidence().links > 0", timeout=15000, polling=50)
        main_links = page.evaluate("() => window.pilotEvidence().links")
        page.click("#diagram-mode")
        page.wait_for_function("() => window.pilotEvidence().mode === 'all' && document.getElementById('diagram-mode').textContent === 'Main route'", timeout=15000, polling=50)
        try:
            page.wait_for_function("prev => window.pilotEvidence().links > prev", arg=main_links, timeout=15000, polling=50)
        except Exception:
            all_links = page.evaluate("() => window.pilotEvidence().links")
            problems.append(f"All connections did not increase link vertices ({main_links} -> {all_links})")
        page.click("#diagram-mode")

        # Jupiter -> Europa -> Back camera preservation
        page.click("[data-crumb='hub:jupiter']")
        page.wait_for_function("() => document.querySelector('#panel h2')?.textContent.includes('Jupiter') && !window.pilotEvidence().flying", timeout=20000)
        jup_cam = page.evaluate("() => window.pilotEvidence().camera")
        page.click(f"#panel [data-skill='{tdd_slug}']")
        page.wait_for_function("slug => document.querySelector('#panel h2')?.textContent === '/' + slug && document.getElementById('panel').textContent.includes('Natural moon') && document.getElementById('panel').textContent.includes('Orbits Jupiter') && !window.pilotEvidence().flying", arg=tdd_slug, timeout=20000)
        page.click("#crumbs [data-back]")
        page.wait_for_function("() => document.querySelector('#panel h2')?.textContent.includes('Jupiter')", timeout=15000, polling=50)
        restored_jup_cam = page.evaluate("() => window.pilotEvidence().camera")
        if not jup_cam or not restored_jup_cam or dist3(jup_cam[0], restored_jup_cam[0]) > 0.25:
            problems.append(f"Jupiter -> Europa -> Back camera not preserved: {jup_cam} vs {restored_jup_cam}")

        # Asteroids dock -> Ceres -> Vesta -> Pan -> Back
        page.click("#dock [data-visit='belt']")
        page.wait_for_function("() => document.querySelector('#panel h2')?.textContent.includes('Ceres')", timeout=15000, polling=50)
        page.click("#panel [data-alias='vesta']")
        page.wait_for_function("() => document.querySelector('#panel h2')?.textContent === 'Vesta' && document.getElementById('panel').textContent.includes('Shortcut') && !window.pilotEvidence().flying", timeout=20000)
        vesta_cam = page.evaluate("() => window.pilotEvidence().camera")
        page.click(f"#panel [data-skill='{reg_slug}']")
        page.wait_for_function("slug => document.querySelector('#panel h2')?.textContent === '/' + slug && !window.pilotEvidence().flying", arg=reg_slug, timeout=20000)
        page.click("#crumbs [data-back]")
        page.wait_for_function("() => document.querySelector('#panel h2')?.textContent === 'Vesta'", timeout=15000, polling=50)
        restored_vesta_cam = page.evaluate("() => window.pilotEvidence().camera")
        if not vesta_cam or not restored_vesta_cam or dist3(vesta_cam[0], restored_vesta_cam[0]) > 0.25:
            problems.append(f"Vesta -> Pan -> Back camera not preserved: {vesta_cam} vs {restored_vesta_cam}")

        # Guided tour 8 stops, pause on 4/8 Dysnomia, #return-plan, Next -> 5/8 Slice, Exit
        page.click("#crumbs [data-crumb='home']")
        page.wait_for_function("() => /phases,\\s*\\d+\\s*lanes/.test(document.querySelector('#panel h2')?.textContent || '')", timeout=15000, polling=50)
    page.click("#guide")
    page.wait_for_function("slug => window.pilotEvidence().guide?.step === 0 && document.querySelector('#panel h2')?.textContent === '/' + slug", arg=go_slug, timeout=15000, polling=50)
    page.focus("#g-next")
    for idx in range(3):
        page.keyboard.press("Enter")
        focused = page.evaluate("() => document.activeElement?.id || ''")
        if focused != "g-next":
            problems.append(f"desktop guided tour lost focus from #g-next at step {idx + 1} (focused={focused!r})")
    page.wait_for_function("""slug => {
        const g = window.pilotEvidence().guide;
        const h2 = document.querySelector('#panel h2')?.textContent;
        const ol = document.querySelector('#panel ol.review-blocks');
        const items = ol ? [...ol.querySelectorAll(':scope > li')] : [];
        const olW = ol?.clientWidth || 0;
        return g?.step === 3 && g?.paused === true && h2 === '/' + slug && olW > 0 && items.length === 4 && items.every(li => li.getBoundingClientRect().width >= olW * 0.85);
    }""", arg=spec_slug, timeout=15000, polling=50)
    page.focus("#g-prev")
    page.keyboard.press("Enter")
    if page.evaluate("() => document.activeElement?.id || ''") != "g-prev":
        problems.append("desktop guided tour lost focus from #g-prev on step back")
    page.focus("#g-next")
    page.keyboard.press("Enter")
    page.wait_for_function("() => window.pilotEvidence().guide?.step === 3", timeout=15000, polling=50)
    page.click("#return-plan")
    page.wait_for_function("""slug => {
        const g = window.pilotEvidence().guide;
        const h2 = document.querySelector('#panel h2')?.textContent;
        return g?.step === 3 && g?.paused === true && g?.returned === true && h2 === '/' + slug && document.getElementById('guide-bar')?.textContent.includes('Planning restored');
    }""", arg=plan_slug, timeout=15000, polling=50)
    page.click("#g-next")
    page.wait_for_function("slug => window.pilotEvidence().guide?.step === 4 && document.querySelector('#panel h2')?.textContent === '/' + slug", arg=slice_slug, timeout=15000, polling=50)
    page.click("#g-exit")
    page.wait_for_function("() => window.pilotEvidence().guide === null", timeout=15000, polling=50)

    if not tour_only:
        # Improve tour, Simplify, File terminal
        page.click("#tour")
        page.wait_for_function("slug => document.querySelector('#panel h2')?.textContent === '/' + slug", arg=go_slug, timeout=15000, polling=50)
        page.click("#tour")
        page.click("#simp")
        page.wait_for_function("() => document.querySelector('#panel h2')?.textContent === 'Where to unhobble'", timeout=15000, polling=50)
        page.click("#simp")
        page.click("#panel [data-hub='sun']")
        page.wait_for_function("() => document.querySelector('#panel h2')?.textContent.includes('Sun')", timeout=15000, polling=50)
        page.eval_on_selector("#panel [data-file='AGENTS.md']", "node => node.click()")
        page.wait_for_function("() => document.getElementById('term').classList.contains('on') && document.getElementById('tbody').textContent.includes('Agent Instructions')", timeout=15000, polling=50)
        page.click("#tclose")

    ctx.close()
    return problems


def run_mobile_check(browser, origin: str, data: dict, vendor_by_url: dict[str, bytes]) -> list[str]:
    problems = []
    spec_slug = slug_of(data, "spec-review")
    ctx = browser.new_context(viewport={"width": 390, "height": 844})
    page = ctx.new_page()
    page.set_default_timeout(45000)
    mob_reqs = []
    try:
        page.on("pageerror", lambda err: problems.append(f"mobile pageerror: {err}"))
        page.on("request", lambda req: mob_reqs.append(req.url) if "assets/" in req.url else None)
        page.route("**/*", make_offline_router(origin, vendor_by_url))
        page.goto(f"{origin}?test=1")
        try:
            page.wait_for_function("() => document.body.classList.contains('list') && window.pilotEvidence", timeout=15000, polling=50)
        except Exception as exc:
            return problems + [f"mobile did not start in list view: {exc}"]

        page.wait_for_timeout(400)
        if mob_reqs:
            problems.append(f"mobile list view requested globe assets unexpectedly: {mob_reqs}")
        if page.evaluate("() => document.documentElement.scrollWidth > window.innerWidth"):
            problems.append("mobile list overflows horizontally")

        # Toggle into 3D and verify Guided Tour 4/8 at 390px
        page.click("#view")
        page.wait_for_function("() => !document.body.classList.contains('list')", timeout=15000, polling=50)
        page.click("#guide")
        for _ in range(3):
            page.click("#g-next")
        try:
            page.wait_for_function("""slug => {
                const ol = document.querySelector('#panel ol.review-blocks');
                const items = ol ? [...ol.querySelectorAll(':scope > li')] : [];
                const olW = ol?.clientWidth || 0;
                return document.querySelector('#panel h2')?.textContent === '/' + slug && olW > 0 && items.length === 4 && items.every(li => li.getBoundingClientRect().width >= olW * 0.85);
            }""", arg=spec_slug, timeout=15000, polling=50)
        except Exception:
            problems.append("mobile 390px guided tour 4/8 Dysnomia blocks invalid")
        page.click("#g-exit")
        page.click("#view")
        page.wait_for_function("() => document.body.classList.contains('list')", timeout=15000, polling=50)
    finally:
        ctx.close()
    return problems


def compute_frame_metrics(raw: dict) -> dict:
    """Compute center patch luminance, chroma, and RGB samples from `__pilotInspectFrame` output."""
    w, h, data = raw["w"], raw["h"], raw["rgba"]
    center_rgb = []
    lums = []
    rb_vals = []
    left_l = []
    right_l = []
    for y in range(6, h - 6):
        for x in range(6, w - 6):
            idx = (y * w + x) * 4
            r, g, b = data[idx], data[idx + 1], data[idx + 2]
            lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
            center_rgb.append((r, g, b))
            lums.append(lum)
            rb_vals.append(r - b)
            if 7 <= y < h - 7:
                if x < w // 2:
                    left_l.append(lum)
                else:
                    right_l.append(lum)
    n = len(lums)
    mean_l = sum(lums) / n
    std_l = math.sqrt(sum((v - mean_l) ** 2 for v in lums) / n)
    return {
        "meanL": mean_l,
        "std": std_l,
        "RB": sum(rb_vals) / n,
        "EW": (sum(right_l) / len(right_l)) - (sum(left_l) / len(left_l)),
        "rgb": center_rgb,
    }


def inspect_planet_metrics(page, body_id: str, yaw: float, pitch: float = 0.0) -> dict:
    """Capture a 24x24 GPU framebuffer patch centered on `body_id` and compute surface metrics."""
    raw = page.evaluate(
        "([bid, y, p]) => window.__pilotInspectFrame(bid, y, p)",
        [body_id, yaw, pitch],
    )
    return compute_frame_metrics(raw)


def frame_rgb_diff(a: dict, b: dict) -> float:
    """Mean per-channel absolute RGB difference across two captured center patches."""
    pairs = zip(a["rgb"], b["rgb"])
    return sum(abs(c1 - c2) for p1, p2 in pairs for c1, c2 in zip(p1, p2)) / (len(a["rgb"]) * 3)


# Per-planet real-WebGL2 invariance checks across all 8 planets + Europa:
# - lon_diff_min: minimum pairwise RGB diff across longitudes (surface feature rotation)
# - pole_diff_min: minimum RGB diff between North (+1.15) and South (-1.15) poles
# - seam_diff_max: maximum RGB diff across u=0 / u=0.5 seams (-0.06 vs +0.06 radians)
# - rb_range: expected average (R - B) chromaticity envelope across sampled frames
# Asymmetric N/S and E/W orientation contracts across all 9 GPU-bound globes:
# - ns_check: (yaw, pitch_north_or_a, pitch_south_or_b, metric, min_diff) whose sign/margin fails under flip_y
# - ew_check: (pitch, yaw_a, yaw_b, metric, min_diff) reflected across u=0/0.5 (yaw_b = pi - yaw_a), failing under flip_x
#   (Uranus is zonally symmetric horizontally: raw flipX mean diff = 0.21; N/S polar orientation still verified.)
PLANET_ORIENTATION_CONTRACTS = {
    "mercury": {
        "pitch": 0.0, "lon_diff_min": 12.0, "pole_diff_min": 20.0, "seam_diff_max": 18.0, "rb_range": (-10.0, 20.0),
        "ns_check": (3.142, 0.4, -0.4, "meanL", 22.0),
        "ew_check": (0.0, 0.0, 3.142, "meanL", 12.0),
    },
    "venus": {
        "pitch": 0.0, "lon_diff_min": 10.0, "pole_diff_min": 20.0, "seam_diff_max": 10.0, "rb_range": (90.0, 135.0),
        "ns_check": (1.571, 0.85, -0.85, "meanL", 28.0),
        "ew_check": (0.4, 2.356, 0.785, "meanL", 4.5),
    },
    "earth": {
        "pitch": 0.4, "lon_diff_min": 60.0, "pole_diff_min": 80.0, "seam_diff_max": 15.0, "rb_range": (-100.0, 75.0),
        "ns_check": (0.0, 1.15, -1.15, "meanL", 60.0),
        "ew_check": (0.4, 3.927, 5.498, "RB", 60.0),
    },
    "mars": {
        "pitch": 0.0, "lon_diff_min": 25.0, "pole_diff_min": 5.0, "seam_diff_max": 15.0, "rb_range": (55.0, 195.0),
        "ns_check": (1.571, 0.85, -0.85, "meanL", 18.0),
        "ew_check": (0.0, 0.785, 2.356, "RB", 35.0),
    },
    "jupiter": {
        "pitch": -0.4, "lon_diff_min": 25.0, "pole_diff_min": 6.0, "seam_diff_max": 12.0, "rb_range": (-30.0, 100.0),
        "ns_check": (0.785, -0.4, 0.4, "meanL", 30.0),
        "ew_check": (-0.4, 5.498, 3.927, "RB", 45.0),
    },
    "saturn": {
        "pitch": 0.0, "lon_diff_min": 1.0, "pole_diff_min": 5.0, "seam_diff_max": 8.0, "rb_range": (15.0, 40.0),
        "ns_check": (2.356, -0.4, 0.4, "meanL", 5.0),
        "ew_check": (-0.491, 3.485, 5.940, "meanL", 5.0),
    },
    "uranus": {
        "pitch": 0.0, "lon_diff_min": 0.0, "pole_diff_min": 40.0, "seam_diff_max": 8.0, "rb_range": (-75.0, -35.0),
        "ns_check": (0.0, 1.15, -1.15, "meanL", 40.0),
        "ew_check": None,
    },
    "neptune": {
        "pitch": 0.0, "lon_diff_min": 4.0, "pole_diff_min": 6.0, "seam_diff_max": 8.0, "rb_range": (-175.0, -125.0),
        "ns_check": (1.571, 0.85, -0.85, "meanL", 12.0),
        "ew_check": (-0.393, 4.565, 4.860, "meanL", 30.0),
    },
    "europa": {
        "pitch": 0.0, "lon_diff_min": 20.0, "pole_diff_min": 25.0, "seam_diff_max": 16.0, "rb_range": (20.0, 110.0),
        "ns_check": (0.0, -0.4, 0.4, "meanL", 7.0),
        "ew_check": (0.4, 2.356, 0.785, "meanL", 22.0),
    },
}


def verify_planet_orientations(
    page,
    bodies: tuple[str, ...] | None = None,
    check_seams: bool = True,
    check_rotations: bool = True,
    check_ns: bool = True,
    check_ew: bool = True,
) -> list[str]:
    """Assert WebGL2 globe rotation, seam continuity, asymmetric N/S and E/W orientation, and chroma."""
    problems = []
    targets = bodies or tuple(PLANET_ORIENTATION_CONTRACTS)
    rot_angles = (0.0, 0.785, 2.356, 3.927, 5.498)
    frames_by_body = {}
    planned = []
    seen_keys = set()

    def queue(bid: str, yaw: float, pitch: float) -> None:
        key = (bid, round(yaw, 4), round(pitch, 4))
        if key not in seen_keys:
            seen_keys.add(key)
            planned.append((key, [bid, yaw, pitch]))

    for bid in targets:
        spec = PLANET_ORIENTATION_CONTRACTS[bid]
        if check_rotations:
            for a in rot_angles:
                queue(bid, a, spec["pitch"])
        if check_seams:
            for y, p in (
                (0.0, 1.15),
                (0.0, -1.15),
                (math.pi / 2 - 0.02, 0.0),
                (math.pi / 2 + 0.02, 0.0),
                (-math.pi / 2 - 0.02, 0.0),
                (-math.pi / 2 + 0.02, 0.0),
            ):
                queue(bid, y, p)
        if check_ns:
            ny, np1, np2, _, _ = spec["ns_check"]
            queue(bid, ny, np1)
            queue(bid, ny, np2)
        if check_ew and spec["ew_check"] is not None:
            ep, ya, yb, _, _ = spec["ew_check"]
            queue(bid, ya, ep)
            queue(bid, yb, ep)

    raws = page.evaluate(
        "calls => calls.map(([bid, y, p]) => window.__pilotInspectFrame(bid, y, p))",
        [call for _, call in planned],
    )
    cache = {key: compute_frame_metrics(raw) for (key, _), raw in zip(planned, raws)}

    def sample(bid: str, yaw: float, pitch: float) -> dict:
        return cache[(bid, round(yaw, 4), round(pitch, 4))]

    for bid in targets:
        spec = PLANET_ORIENTATION_CONTRACTS[bid]
        all_f = []
        rots = {}
        if check_rotations:
            rots = {a: sample(bid, a, spec["pitch"]) for a in rot_angles}
            all_f.extend(rots.values())
            max_rot_diff = max(
                frame_rgb_diff(rots[a1], rots[a2])
                for i, a1 in enumerate(rot_angles)
                for a2 in rot_angles[i + 1 :]
            )
            if spec["lon_diff_min"] > 0.0 and max_rot_diff < spec["lon_diff_min"]:
                problems.append(f"{bid}: insufficient longitudinal rotation contrast ({max_rot_diff:.2f} < {spec['lon_diff_min']})")
            rb_lo, rb_hi = spec["rb_range"]
            rbs = [f["RB"] for f in rots.values()]
            if min(rbs) < rb_lo or max(rbs) > rb_hi:
                problems.append(f"{bid}: chromaticity (R-B) out of range {rb_lo}..{rb_hi}: got {min(rbs):.1f}..{max(rbs):.1f}")

        if check_seams:
            north = sample(bid, 0.0, 1.15)
            south = sample(bid, 0.0, -1.15)
            seam0_a = sample(bid, math.pi / 2 - 0.02, 0.0)
            seam0_b = sample(bid, math.pi / 2 + 0.02, 0.0)
            seam_pi_a = sample(bid, -math.pi / 2 - 0.02, 0.0)
            seam_pi_b = sample(bid, -math.pi / 2 + 0.02, 0.0)
            all_f.extend((north, south, seam0_a, seam0_b, seam_pi_a, seam_pi_b))

            pole_diff = frame_rgb_diff(north, south)
            if pole_diff < spec["pole_diff_min"]:
                problems.append(f"{bid}: N/S poles collapsed ({pole_diff:.2f} < {spec['pole_diff_min']})")
            s0_diff = frame_rgb_diff(seam0_a, seam0_b)
            spi_diff = frame_rgb_diff(seam_pi_a, seam_pi_b)
            if max(s0_diff, spi_diff) > spec["seam_diff_max"]:
                problems.append(f"{bid}: UV seam discontinuity (seam0={s0_diff:.2f}, seamPi={spi_diff:.2f} > {spec['seam_diff_max']})")

        if check_ns:
            ny, np1, np2, nmetric, nmin = spec["ns_check"]
            ns_1 = sample(bid, ny, np1)
            ns_2 = sample(bid, ny, np2)
            all_f.extend((ns_1, ns_2))
            ns_delta = ns_1[nmetric] - ns_2[nmetric]
            if ns_delta < nmin:
                problems.append(f"{bid}: N/S orientation inverted ({nmetric}({np1:+.2f})-({np2:+.2f})={ns_delta:.2f} < {nmin})")

        ew = spec["ew_check"]
        if check_ew and ew is not None:
            ep, ya, yb, emetric, emin = ew
            ew_1 = sample(bid, ya, ep)
            ew_2 = sample(bid, yb, ep)
            all_f.extend((ew_1, ew_2))
            ew_delta = ew_1[emetric] - ew_2[emetric]
            if ew_delta < emin:
                problems.append(f"{bid}: E/W handedness inverted ({emetric}({ya:.3f})-({yb:.3f})={ew_delta:.2f} < {emin})")

        if all_f and min(f["meanL"] for f in all_f) <= 20.0:
            problems.append(f"{bid}: rendered black/missing pixels (min meanL={min(f['meanL'] for f in all_f):.1f})")

        if rots:
            frames_by_body[bid] = {"rots": rots}

    if "earth" in frames_by_body and "mars" in frames_by_body:
        diff_em = frame_rgb_diff(frames_by_body["earth"]["rots"][0.785], frames_by_body["mars"]["rots"][0.785])
        if diff_em < 40.0:
            problems.append(f"earth vs mars too similar ({diff_em:.2f})")

    return problems


def run_orientation_negative_checks(browser, origin: str, site: Path, vendor_by_url: dict[str, bytes]) -> list[str]:
    """Verify flipX on every horizontally asymmetric globe, flipY on all 9 globes, and Earth/Mars swap fail."""
    problems = []
    all_bodies = tuple(PLANET_ORIENTATION_CONTRACTS)
    flip_x_overrides = {}
    flip_y_overrides = {}

    helper_ctx = browser.new_context(viewport={"width": 64, "height": 64})
    helper_page = helper_ctx.new_page()
    helper_page.set_content("<!doctype html><html><body></body></html>")
    raw_by_body = {bid: (site / f"assets/{bid}/base-1k.webp").read_bytes() for bid in all_bodies}
    tampered_b64 = helper_page.evaluate(
        """async items => {
          const out = {};
          for (const [bid, b64] of items) {
            const img = new Image();
            img.src = 'data:image/webp;base64,' + b64;
            await new Promise((res, rej) => { img.onload = res; img.onerror = rej; });
            const c = document.createElement('canvas');
            c.width = img.width;
            c.height = img.height;
            const ctx = c.getContext('2d');
            for (const [key, fx, fy] of [['x', true, false], ['y', false, true]]) {
              ctx.setTransform(1, 0, 0, 1, 0, 0);
              ctx.clearRect(0, 0, c.width, c.height);
              ctx.translate(fx ? img.width : 0, fy ? img.height : 0);
              ctx.scale(fx ? -1 : 1, fy ? -1 : 1);
              ctx.drawImage(img, 0, 0);
              out[bid + ':' + key] = c.toDataURL('image/webp', 0.92).split(',')[1];
            }
          }
          return out;
        }""",
        [[bid, base64.b64encode(raw).decode("ascii")] for bid, raw in raw_by_body.items()],
    )
    for bid in all_bodies:
        flip_x_overrides[f"assets/{bid}/base-1k.webp"] = base64.b64decode(tampered_b64[f"{bid}:x"])
        flip_y_overrides[f"assets/{bid}/base-1k.webp"] = base64.b64decode(tampered_b64[f"{bid}:y"])
    helper_ctx.close()

    asymmetric_ew_bodies = tuple(bid for bid, spec in PLANET_ORIENTATION_CONTRACTS.items() if spec["ew_check"] is not None)
    expected_flip_x = [f"{bid}: E/W handedness inverted" for bid in asymmetric_ew_bodies]
    expected_flip_y = [f"{bid}: N/S orientation inverted" for bid in all_bodies]
    cases = [
        ("flip_x_all_asymmetric", flip_x_overrides, asymmetric_ew_bodies, False, False, True, expected_flip_x),
        ("flip_y_all_bodies", flip_y_overrides, all_bodies, False, True, False, expected_flip_y),
        (
            "swap_earth_mars",
            {"assets/earth/base-1k.webp": raw_by_body["mars"], "assets/mars/base-1k.webp": raw_by_body["earth"]},
            ("earth", "mars"),
            True,
            True,
            True,
            ["earth:", "mars:"],
        ),
    ]
    offline_router = make_offline_router(origin, vendor_by_url)
    for label, overrides, targets, check_rots, c_ns, c_ew, expected_substrs in cases:
        vp = {"width": 720, "height": 405} if label == "swap_earth_mars" else {"width": 600, "height": 340}
        ctx = browser.new_context(viewport=vp)
        page = ctx.new_page()

        def make_tampered_router(ov):
            def route_tampered(route):
                path = urllib.parse.urlparse(route.request.url).path.lstrip("/")
                if route.request.url.startswith(origin) and path in ov:
                    route.fulfill(status=200, content_type="image/webp", body=ov[path])
                    return
                offline_router(route)
            return route_tampered

        page.route("**/*", make_tampered_router(overrides))
        page.goto(f"{origin}?test=1")
        if label == "swap_earth_mars":
            page.wait_for_function("() => !document.getElementById('load') && window.pilotEvidence", timeout=20000, polling=50)
            page.click("#panel [data-hub='earth']")
            page.click("#crumbs [data-crumb='home']")
            page.click("#panel [data-hub='mars']")
            page.wait_for_function(
                "() => { const ev = window.pilotEvidence?.(); return ['earth', 'mars'].every(id => ev?.slots?.[id]?.overview === 'ready' && ev?.meshes?.[id]?.gpuBound); }",
                timeout=30000,
                polling=50,
            )
        else:
            page.wait_for_function(
                "() => { const ev = window.pilotEvidence?.(); return ev?.startup?.deferredSettled === true && Object.values(ev.meshes || {}).every(m => m.gpuBound); }",
                timeout=30000,
                polling=50,
            )
        det = verify_planet_orientations(page, bodies=targets, check_seams=False, check_rotations=check_rots, check_ns=c_ns, check_ew=c_ew)
        ctx.close()
        for substr in expected_substrs:
            if not any(substr in p for p in det):
                problems.append(f"negative WebGL regression '{label}' missing failure '{substr}': got {det}")
    return problems


def startup_gzip9_bytes(site: Path) -> int:
    files = ("index.html", "map.css", "map.js", "pilot-materials.js", "map-data.json")
    return sum(len(gzip.compress((site / name).read_bytes(), compresslevel=9, mtime=0)) for name in files if (site / name).is_file())


def tracked_startup_paths(seen_same_origin: list[str]) -> set[str]:
    """Return same-origin asset and on-demand file-index paths observed on the network."""
    return {p for p in seen_same_origin if p.startswith("assets/") or p == "map-files.json"}


def verify_startup_asset_order(
    log_events: list[dict],
    seen_paths: set[str],
    cold_paths: set[str],
    deferred_paths: set[str],
    require_all_deferred: bool = False,
) -> list[str]:
    """Verify first-group completion precedes deferred starts, and reconcile listener vs event stream without map-files.json."""
    problems = []
    settled_indices = [i for i, e in enumerate(log_events) if e.get("type") == "firstGroupSettled"]
    if not settled_indices:
        return ["firstGroupSettled boundary missing from asset event log"]
    settled_idx = settled_indices[0]

    before = log_events[:settled_idx]
    starts_before = {e["path"] for e in before if e.get("type") == "start"}
    resolved_before = {e["path"] for e in before if e.get("type") == "fetchResolved"}
    if not cold_paths.issubset(starts_before) or not cold_paths.issubset(resolved_before):
        problems.append(
            f"cold first group incomplete before firstGroupSettled: starts={sorted(starts_before)}, resolved={sorted(resolved_before)}, expected={sorted(cold_paths)}"
        )
    premature_paths = (starts_before | resolved_before) - cold_paths
    if premature_paths:
        problems.append(f"deferred or unexpected assets observed before firstGroupSettled: {sorted(premature_paths)}")

    logged_paths = set()
    for idx, ev in enumerate(log_events):
        if ev.get("type") != "start":
            continue
        path = ev.get("path", "")
        logged_paths.add(path)
        if path in cold_paths:
            if idx > settled_idx or ev.get("firstGroupSettledAtStart"):
                problems.append(f"cold asset {path} started after firstGroupSettled boundary (idx={idx}, settled={settled_idx})")
        elif path in deferred_paths:
            if idx <= settled_idx or not ev.get("firstGroupSettledAtStart") or not ev.get("firstGroupReadyAtStart"):
                problems.append(
                    f"deferred asset {path} started before first group settled "
                    f"(idx={idx}, settled={settled_idx}, flag={ev.get('firstGroupSettledAtStart')}, ready={ev.get('firstGroupReadyAtStart')})"
                )
        else:
            problems.append(f"unexpected non-overview startup resource requested: {path}")

    allowed = cold_paths | deferred_paths
    extra_seen = seen_paths - allowed
    if extra_seen:
        problems.append(f"unexpected network startup requests: {sorted(extra_seen)}")
    unlogged_seen = seen_paths - logged_paths
    if unlogged_seen:
        problems.append(f"network requests missing from startup event log: {sorted(unlogged_seen)}")
    if require_all_deferred and seen_paths != allowed:
        problems.append(f"unattended overview startup requests mismatch: got={sorted(seen_paths)}, expected={sorted(allowed)}")
    return problems


def run_cold_materials_check(browser, origin: str, site: Path, vendor_by_url: dict[str, bytes]) -> list[str]:
    problems = []
    startup_gz = startup_gzip9_bytes(site)
    if startup_gz > STARTUP_GZIP9_MAX:
        problems.append(f"startup gzip-9 bytes {startup_gz} exceed ceiling {STARTUP_GZIP9_MAX}")

    # 1. Cold load with delayed first group, progressive convergence, credits & all-8 bindings
    ctx = browser.new_context(viewport={"width": 720, "height": 405})
    page = ctx.new_page()
    page.on("pageerror", lambda err: problems.append(f"materials cold pageerror: {err}"))
    seen_same_origin = []

    def track_request(req):
        if req.url.startswith(origin):
            seen_same_origin.append(urllib.parse.urlparse(req.url).path.lstrip("/"))

    page.on("request", track_request)
    cold_list_js = json.dumps(sorted(COLD_FIRST_GROUP_PATHS))
    page.add_init_script(f"""
      (() => {{
        const COLD_PATHS = {cold_list_js};
        const realFetch = window.fetch.bind(window);
        const realRAF = window.requestAnimationFrame.bind(window);
        const realSetTimeout = window.setTimeout.bind(window);
        const realClearTimeout = window.clearTimeout.bind(window);
        let releaseFirst;
        let released = false;
        let firstGroupBoundaryLogged = false;
        let nextHeldId = 1000000;
        const heldTimers = new Map();
        const activeRemap = new Map();
        window.__assetLog = [];
        // Decouple held-gate UI interaction checks from the 10s loadPilotMaterial abort timer
        // while preserving clearTimeout semantics and full timer duration after release.
        window.setTimeout = (fn, delay = 0, ...args) => {{
          if (!released && Number(delay) >= 9000) {{
            const id = ++nextHeldId;
            heldTimers.set(id, {{ fn, delay, args }});
            return id;
          }}
          return realSetTimeout(fn, delay, ...args);
        }};
        window.clearTimeout = id => {{
          if (heldTimers.delete(id)) return;
          if (activeRemap.has(id)) {{
            const realId = activeRemap.get(id);
            activeRemap.delete(id);
            return realClearTimeout(realId);
          }}
          return realClearTimeout(id);
        }};
        const markBoundaryIfSettled = () => {{
          if (!firstGroupBoundaryLogged && window.pilotEvidence?.().startup?.firstGroupSettled === true) {{
            firstGroupBoundaryLogged = true;
            window.__assetLog.push({{ type: 'firstGroupSettled' }});
          }}
        }};
        window.__markAssetBoundary = markBoundaryIfSettled;
        window.requestAnimationFrame = cb => realRAF(ts => {{
          markBoundaryIfSettled();
          return cb(ts);
        }});
        window.__firstGroupGate = new Promise(r => {{ releaseFirst = r; }});
        window.__releaseFirstGroup = () => {{
          released = true;
          for (const [id, entry] of heldTimers.entries()) {{
            heldTimers.delete(id);
            if (typeof entry.fn === 'function') {{
              activeRemap.set(id, realSetTimeout(entry.fn, entry.delay, ...entry.args));
            }}
          }}
          releaseFirst();
        }};
        const trackedPath = input => {{
          const rawUrl = typeof input === 'string' ? input : input.url;
          const parsed = new URL(rawUrl, location.href);
          if (parsed.origin !== location.origin) return null;
          const p = parsed.pathname.replace(/^\\/+/, '');
          return (p.startsWith('assets/') || p === 'map-files.json') ? p : null;
        }};
        window.fetch = async (input, init) => {{
          const url = typeof input === 'string' ? input : input.url;
          const p = trackedPath(input);
          if (p) {{
            markBoundaryIfSettled();
            const ev = window.pilotEvidence?.();
            const reqs = ev?.requests || [];
            window.__assetLog.push({{
              type: 'start',
              path: p,
              firstGroupSettledAtStart: !!ev?.startup?.firstGroupSettled,
              firstGroupReadyAtStart: COLD_PATHS.every(cp => reqs.some(r => r.path === cp && r.status === 'ready')),
            }});
          }}
          if (url.includes('assets/jupiter/base-1k.webp')) await window.__firstGroupGate;
          const res = await realFetch(input, init);
          if (p) {{
            window.__assetLog.push({{
              type: 'fetchResolved',
              path: p,
              firstGroupSettledAtEnd: !!window.pilotEvidence?.().startup?.firstGroupSettled,
            }});
          }}
          return res;
        }};
      }})();
    """)
    page.route("**/*", make_offline_router(origin, vendor_by_url))
    page.goto(f"{origin}?test=1")
    page.wait_for_function("() => !document.getElementById('load') && window.pilotEvidence", timeout=20000, polling=25)

    # Navigation remains interactive via real Playwright pointer input while first group is delayed
    held_state = page.evaluate("() => ({ settled: !!window.pilotEvidence().startup.firstGroupSettled, jup: window.pilotEvidence().slots.jupiter?.overview })")
    if held_state.get("settled") or held_state.get("jup") != "loading":
        problems.append(f"unexpected first-group state while jupiter 1k held: {held_state}")
    try:
        page.click("#orbit-pause", timeout=15000)
        p1 = page.evaluate("() => ({ paused: window.pilotEvidence().paused, text: document.getElementById('orbit-pause')?.textContent, settled: !!window.pilotEvidence().startup.firstGroupSettled })")
        page.click("#orbit-pause", timeout=15000)
        p2 = page.evaluate("() => ({ paused: window.pilotEvidence().paused, text: document.getElementById('orbit-pause')?.textContent, settled: !!window.pilotEvidence().startup.firstGroupSettled })")
    except Exception as exc:
        problems.append(f"#orbit-pause real pointer click failed before first group settled: {exc}")
    else:
        if p1.get("paused") is not True or p1.get("text") != "Resume orbit" or p2.get("paused") is not False or p2.get("text") != "Pause orbit":
            problems.append(f"#orbit-pause did not toggle cleanly before first group settled: {p1} -> {p2}")
        if p1.get("settled") or p2.get("settled"):
            problems.append(f"firstGroupSettled became true before jupiter 1k released: {p1} -> {p2}")
    early_assets = tracked_startup_paths(seen_same_origin)
    if not early_assets.issubset(COLD_FIRST_GROUP_PATHS):
        problems.append(f"unexpected early same-origin requests before first group settled: {sorted(early_assets - COLD_FIRST_GROUP_PATHS)}")

    # Release first group and check cold startup delta budget
    page.evaluate("() => window.__releaseFirstGroup()")
    page.wait_for_function("() => window.pilotEvidence().startup.firstGroupSettled === true", timeout=20000, polling=50)
    asset_log_first = page.evaluate("() => { window.__markAssetBoundary?.(); return window.__assetLog; }")
    settled_seen = tracked_startup_paths(seen_same_origin)
    problems += verify_startup_asset_order(asset_log_first, settled_seen, COLD_FIRST_GROUP_PATHS, DEFERRED_GLOBE_PATHS)
    first_budget_paths = COLD_FIRST_GROUP_PATHS | (settled_seen - DEFERRED_GLOBE_PATHS)
    first_group_bytes = sum((site / p).stat().st_size for p in first_budget_paths if (site / p).is_file())
    cold_delta = (startup_gz - STARTUP_BASELINE_GZIP9) + first_group_bytes
    if cold_delta > FIRST_GROUP_BUDGET_MAX:
        problems.append(f"cold first-group delta {cold_delta} exceeds {FIRST_GROUP_BUDGET_MAX}")

    # Wait unattended for all 6 deferred planets to converge and upload to WebGL2
    page.wait_for_function(
        "() => { const ev = window.pilotEvidence?.(); return ev?.startup?.deferredSettled === true && Object.values(ev.meshes || {}).every(m => m.gpuBound); }",
        timeout=30000,
        polling=50,
    )
    asset_log_all = page.evaluate("() => { window.__markAssetBoundary?.(); return window.__assetLog; }")
    unattended_seen = tracked_startup_paths(seen_same_origin)
    problems += verify_startup_asset_order(
        asset_log_all, unattended_seen, COLD_FIRST_GROUP_PATHS, DEFERRED_GLOBE_PATHS, require_all_deferred=True
    )
    ev = page.evaluate("() => window.pilotEvidence()")
    reqs = ev["requests"]
    asset_req_paths = [r["path"] for r in reqs]
    if len(asset_req_paths) != len(set(asset_req_paths)):
        problems.append(f"duplicate asset requests in unattended overview: {asset_req_paths}")
    deferred_bytes = sum((site / p).stat().st_size for p in DEFERRED_GLOBE_PATHS if (site / p).is_file())
    if deferred_bytes > DEFERRED_BUDGET_MAX:
        problems.append(f"deferred bytes {deferred_bytes} exceed {DEFERRED_BUDGET_MAX}")
    if cold_delta + deferred_bytes > CUMULATIVE_BUDGET_MAX:
        problems.append(f"cumulative bytes {cold_delta + deferred_bytes} exceed {CUMULATIVE_BUDGET_MAX}")

    all_expected_overview = ["mercury", "venus", "earth", "mars", "jupiter", "saturn", "uranus", "neptune", "europa"]
    for bid in all_expected_overview:
        m = ev["meshes"].get(bid, {})
        if not (m.get("hasMap") and m.get("gpuBound") and m.get("width") == 1024 and m.get("height") == 512):
            problems.append(f"overview mesh {bid} invalid GPU/map state: {m}")
    ring = ev.get("ring") or {}
    if not (ring.get("hasMap") and ring.get("gpuBound") and ring.get("transparent") and ring.get("width") == 2048 and ring.get("height") == 16):
        problems.append(f"saturn ring GPU binding invalid: {ring}")
    uv_s = ring.get("uvSample") or [1, 0]
    if not (abs(uv_s[0]) < 0.05 and abs(uv_s[1] - 1.0) < 0.05):
        problems.append(f"saturn ring radial UVs unexpected: {uv_s}")

    # Inspect baseline 6 planets (reuse 1K, no high-tier request, source credit visible)
    for wid in ("mercury", "venus", "earth", "mars", "uranus", "neptune"):
        page.click(f"[data-crumb='hub:{wid}'], #panel [data-hub='{wid}']")
        page.wait_for_function("id => document.querySelector(`[data-asset-body='${id}']`)?.textContent.includes('Solar System Scope / INOVE')", arg=wid, timeout=15000, polling=50)
        page.click("#crumbs [data-crumb='home']")
    post_baseline_reqs = page.evaluate("() => window.pilotEvidence().requests")
    if any(r["tier"] == "inspection" for r in post_baseline_reqs):
        problems.append("baseline planet inspection triggered unexpected high-tier request")

    # Verify per-planet WebGL2 rotation, seams, poles, handedness & chromaticity across all 9 globes
    problems += verify_planet_orientations(page)

    # Inspect pilot trio & verify max-1 high-res residency + eviction
    tdd_slug = slug_of(json.loads((site / "map-data.json").read_text(encoding="utf-8")), "tdd")
    for idx, (sel, bid) in enumerate((
        ("#panel [data-hub='jupiter']", "jupiter"),
        (f"#panel [data-skill='{tdd_slug}']", "europa"),
        ("#panel [data-hub='saturn']", "saturn"),
    )):
        page.click(sel)
        page.wait_for_function(
            "id => { const ev = window.pilotEvidence(); return ev.slots[id]?.inspection === 'ready' && ev.meshes[id]?.gpuBound && ev.meshes[id]?.detailBound; }",
            arg=bid,
            timeout=20000,
            polling=50,
        )
        ev_i = page.evaluate("() => window.pilotEvidence()")
        m = ev_i["meshes"][bid]
        if not (m["width"] == 2048 and m["height"] == 1024 and m["gpuBound"] and m["detailBound"]):
            problems.append(f"pilot inspection {bid} did not bind 2K + detail on GPU: {m}")
        if ev_i.get("residentInspection") != bid:
            problems.append(f"expected residentInspection={bid}, got {ev_i.get('residentInspection')}")
        other_pilots = [p for p in ("jupiter", "europa", "saturn") if p != bid]
        for ob in other_pilots:
            om = ev_i["meshes"][ob]
            if ev_i["slots"][ob]["inspection"] != "idle" or om["width"] != 1024 or om["detailBound"]:
                problems.append(f"eviction failed for {ob} after selecting {bid}: slot={ev_i['slots'][ob]} mesh={om}")
        if idx == 1:
            page.click("#crumbs [data-crumb='home']")
            page.click("#crumbs [data-crumb='home']")

    # Exercise module unit contract loadPilotMaterial directly
    unit_ok = page.evaluate("""async () => {
      const mod = await import('./pilot-materials.js');
      const ac = new AbortController(); ac.abort();
      const canceled = await mod.loadPilotMaterial({ overview: { path: 'a' } }, 'overview', { loadTexture: async () => ({}), signal: ac.signal });
      if (canceled.status !== 'canceled') return 'expected canceled pre-abort';
      let disposed = 0;
      const partialFail = await mod.loadPilotMaterial(
        { inspection: { color: { path: 'ok' }, detail: { path: 'bad' } } },
        'inspection',
        {
          loadTexture: async a => {
            if (a.path === 'ok') return { dispose: () => { disposed++; } };
            throw new Error('boom');
          },
        },
      );
      if (partialFail.status !== 'unavailable' || disposed !== 1) return 'expected unit dispose on partial failure';
      return 'ok';
    }""")
    if unit_ok != "ok":
        problems.append(f"loadPilotMaterial unit check failed: {unit_ok}")
    ctx.close()
    return problems


def run_aux_materials_checks(browser, origin: str, site: Path, vendor_by_url: dict[str, bytes]) -> list[str]:
    """Run priority-promotion, failure-rollback, and reduced-motion checks."""
    problems = []
    tdd_slug = slug_of(json.loads((site / "map-data.json").read_text(encoding="utf-8")), "tdd")
    # Priority promotion on Mars before deferred finishes
    promo_ctx = browser.new_context(viewport={"width": 720, "height": 405})
    promo_page = promo_ctx.new_page()
    promo_page.set_default_timeout(45000)
    promo_page.add_init_script("""
      (() => {
        const realFetch = window.fetch.bind(window);
        window.fetch = async (input, init) => {
          const url = typeof input === 'string' ? input : input.url;
          if (url.includes('assets/mercury/base-1k.webp') || url.includes('assets/venus/base-1k.webp')) {
            await new Promise(r => setTimeout(r, 250));
          }
          return realFetch(input, init);
        };
      })();
    """)
    promo_page.route("**/*", make_offline_router(origin, vendor_by_url))
    promo_page.goto(f"{origin}?test=1")
    promo_page.wait_for_function("() => window.pilotEvidence?.()?.startup?.firstGroupSettled === true", timeout=20000, polling=50)
    promo_page.click("#panel [data-hub='mars']")
    promo_page.wait_for_function("() => window.pilotEvidence().slots.mars?.overview === 'ready'", timeout=15000, polling=50)
    promo_page.wait_for_function("() => window.pilotEvidence().startup.deferredSettled === true", timeout=30000, polling=50)
    mars_reqs = [r for r in promo_page.evaluate("() => window.pilotEvidence().requests") if r["bodyId"] == "mars"]
    if len(mars_reqs) != 1:
        problems.append(f"mars priority promotion caused {len(mars_reqs)} requests instead of 1")
    promo_ctx.close()

    # 3. Failure modes: HTTP 500 fallback + retry, timeout rollback, out-of-order deselection, reduced motion
    fail_ctx = browser.new_context(viewport={"width": 720, "height": 405})
    fail_page = fail_ctx.new_page()
    fail_page.set_default_timeout(45000)
    fail_page.on("pageerror", lambda err: problems.append(f"failure test pageerror: {err}"))
    fail_flags = {"jup500": True}

    def fail_router(route):
        url = route.request.url
        if url.endswith("assets/jupiter/base-2k.webp") and fail_flags["jup500"]:
            route.fulfill(status=500, body=b"bad")
            return
        make_offline_router(origin, vendor_by_url)(route)

    fail_page.add_init_script("""
      (() => {
        const realFetch = window.fetch.bind(window);
        let releaseSat;
        window.__sat2kGate = new Promise(r => { releaseSat = r; });
        window.__releaseSat2k = () => releaseSat();
        window.fetch = async (input, init) => {
          const url = typeof input === 'string' ? input : input.url;
          if (url.includes('assets/europa/detail-1k.png')) await new Promise(r => setTimeout(r, 1200));
          if (url.includes('assets/saturn/base-2k.webp')) await window.__sat2kGate;
          return realFetch(input, init);
        };
      })();
    """)
    fail_page.route("**/*", fail_router)
    fail_page.goto(f"{origin}?test=1&assetTimeout=900")
    fail_page.wait_for_function("() => window.pilotEvidence?.()?.startup?.firstGroupSettled === true", timeout=20000, polling=50)

    # HTTP 500 on Jupiter 2K -> retains 1K & unavailable, then retries cleanly
    fail_page.click("#panel [data-hub='jupiter']")
    fail_page.wait_for_function("() => window.pilotEvidence().slots.jupiter?.inspection === 'unavailable'", timeout=15000, polling=50)
    if fail_page.evaluate("() => window.pilotEvidence().meshes.jupiter.width") != 1024:
        problems.append("jupiter did not retain 1K overview on 2K 500 failure")
    fail_flags["jup500"] = False

    # Timeout on Europa detail -> unavailable and 2K not partially applied
    fail_page.click(f"#panel [data-skill='{tdd_slug}']")
    fail_page.wait_for_function("() => window.pilotEvidence().slots.europa?.inspection === 'unavailable'", timeout=15000, polling=50)
    if fail_page.evaluate("() => window.pilotEvidence().meshes.europa.width") != 1024:
        problems.append("europa applied partial 2K despite detail timeout")

    # Out-of-order deselection on Saturn 2K
    fail_page.click("#crumbs [data-crumb='home']")
    fail_page.click("#crumbs [data-crumb='home']")
    fail_page.click("#panel [data-hub='saturn']")
    fail_page.wait_for_function("() => window.pilotEvidence().slots.saturn?.inspection === 'loading'", timeout=15000, polling=25)
    fail_page.click("#crumbs [data-crumb='home']")
    fail_page.click("#panel [data-hub='mars']")
    fail_page.evaluate("() => window.__releaseSat2k()")
    fail_page.wait_for_timeout(150)
    ev_f = fail_page.evaluate("() => window.pilotEvidence()")
    if ev_f["slots"]["saturn"]["inspection"] != "idle" or ev_f["meshes"]["saturn"]["width"] != 1024 or ev_f["startup"]["abortedCount"] < 1:
        problems.append(f"late saturn inspection mutated deselected state: slots={ev_f['slots']['saturn']} aborted={ev_f['startup']['abortedCount']}")

    # Retry Jupiter after 500 cleared -> recovers 2048
    fail_page.click("#crumbs [data-crumb='home']")
    fail_page.click("#panel [data-hub='jupiter']")
    fail_page.wait_for_function("() => window.pilotEvidence().slots.jupiter?.inspection === 'ready'", timeout=15000, polling=50)
    fail_ctx.close()

    # 4. Reduced motion check
    rm_ctx = browser.new_context(viewport={"width": 720, "height": 405}, reduced_motion="reduce")
    rm_page = rm_ctx.new_page()
    rm_page.on("pageerror", lambda err: problems.append(f"reduced-motion pageerror: {err}"))
    rm_page.route("**/*", make_offline_router(origin, vendor_by_url))
    rm_page.goto(f"{origin}?test=1")
    rm_page.wait_for_function("() => window.pilotEvidence?.()?.startup?.firstGroupSettled === true", timeout=20000, polling=50)
    if not rm_page.is_disabled("#orbit-pause"):
        problems.append("#orbit-pause not disabled under reduced-motion")
    rm_ctx.close()
    return problems


def run_materials_check(browser, origin: str, site: Path, vendor_by_url: dict[str, bytes]) -> list[str]:
    """Run cold startup, auxiliary pilot material, and orientation negative checks."""
    problems = run_cold_materials_check(browser, origin, site, vendor_by_url)
    problems += run_aux_materials_checks(browser, origin, site, vendor_by_url)
    problems += run_orientation_negative_checks(browser, origin, site, vendor_by_url)
    return problems


def available_cpu_count() -> int:
    if hasattr(os, "sched_getaffinity"):
        try:
            return len(os.sched_getaffinity(0))
        except OSError:
            pass
    return os.cpu_count() or 1


def _run_parallel_sections(site: Path, executable: str | None, skill_count: int) -> int:
    """Run core, cold, and orientation-negative sections across 2 workers when >= 4 CPUs are available."""
    out_lock = threading.Lock()

    def emit(msg: str) -> None:
        with out_lock:
            print(msg, flush=True)

    def run_sec(sec: str) -> tuple[str, int, list[str], int | None, float]:
        t0 = time.monotonic()
        cmd = [sys.executable, __file__, str(site), "--section", sec]
        if executable:
            cmd.extend(["--executable", executable])
        lines: list[str] = []
        reported_count: int | None = None
        with subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1) as proc:
            assert proc.stdout is not None
            for raw_line in proc.stdout:
                ln = raw_line.rstrip("\r\n")
                if not ln.strip():
                    continue
                if ln.startswith("checked WebGL2 navigation for "):
                    tail = ln.rsplit(",", 1)[-1].strip().split()[0]
                    if tail.isdigit():
                        reported_count = int(tail)
                    continue
                lines.append(ln)
                # Forward every diagnostic line immediately with section context so timeouts preserve any failure.
                emit(ln if (ln.startswith("[webgl section ") or ln.startswith("  [")) else f"  [{sec}] {ln}")
            rc = proc.wait()
        return sec, rc, lines, reported_count, time.monotonic() - t0

    problem_count = 0
    failed = False
    with ThreadPoolExecutor(max_workers=2) as pool:
        futures = {pool.submit(run_sec, sec): sec for sec in ("core", "cold", "neg")}
        for fut in as_completed(futures):
            sec = futures[fut]
            try:
                sec, rc, lines, reported_count, dt = fut.result()
            except Exception as exc:
                failed = True
                problem_count += 1
                emit(f"[webgl section {sec}] EXCEPTION: section {sec} raised {type(exc).__name__}: {exc}")
                continue
            if rc != 0:
                failed = True
                if not lines:
                    emit(f"  [{sec}] section {sec} exited with status {rc}")
                sec_count = max(reported_count, 1) if reported_count is not None else (len(lines) or 1)
                problem_count += sec_count
                emit(f"[webgl section {sec}] FAIL (rc={rc}, {dt:.1f}s)")
            else:
                emit(f"[webgl section {sec}] ok ({dt:.1f}s)")

    print(f"checked WebGL2 navigation for {skill_count} skills, {problem_count} problems", flush=True)
    return 1 if (problem_count or failed) else 0


def run_webgl_smoke(site: Path, executable: str | None, tour_only: bool = False, section: str = "all") -> int:
    html_path = site / "index.html"
    if not html_path.is_file():
        raise RuntimeError(f"missing site index.html: {html_path}")
    vendor_by_url = load_verified_vendor_bytes(html_path)
    data = json.loads((site / "map-data.json").read_text(encoding="utf-8"))

    if not tour_only and section == "all" and available_cpu_count() >= 4:
        return _run_parallel_sections(site, executable, len(data["skills"]))

    from playwright.sync_api import sync_playwright

    server = QuietServer(("127.0.0.1", 0), functools.partial(Quiet, directory=str(site)))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    problems = []
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(
                executable_path=executable,
                args=[
                    "--enable-webgl",
                    "--use-gl=angle",
                    "--use-angle=swiftshader",
                    "--enable-unsafe-swiftshader",
                ],
            )
            origin = f"http://127.0.0.1:{server.server_port}/"
            try:
                if tour_only:
                    steps = (
                        ("desktop-tour", lambda: run_desktop_check(browser, origin, data, vendor_by_url, tour_only=True)),
                        ("mobile", lambda: run_mobile_check(browser, origin, data, vendor_by_url)),
                    )
                elif section == "core":
                    steps = (
                        ("core-desktop", lambda: run_desktop_check(browser, origin, data, vendor_by_url, tour_only=False)),
                        ("core-mobile", lambda: run_mobile_check(browser, origin, data, vendor_by_url)),
                        ("core-aux", lambda: run_aux_materials_checks(browser, origin, site, vendor_by_url)),
                    )
                elif section == "cold":
                    steps = (("cold", lambda: run_cold_materials_check(browser, origin, site, vendor_by_url)),)
                elif section == "neg":
                    steps = (("neg", lambda: run_orientation_negative_checks(browser, origin, site, vendor_by_url)),)
                else:
                    steps = (
                        ("core-desktop", lambda: run_desktop_check(browser, origin, data, vendor_by_url, tour_only=False)),
                        ("core-mobile", lambda: run_mobile_check(browser, origin, data, vendor_by_url)),
                        ("cold", lambda: run_cold_materials_check(browser, origin, site, vendor_by_url)),
                        ("aux", lambda: run_aux_materials_checks(browser, origin, site, vendor_by_url)),
                        ("neg", lambda: run_orientation_negative_checks(browser, origin, site, vendor_by_url)),
                    )

                for sec_name, fn in steps:
                    t0 = time.monotonic()
                    try:
                        sec_probs = fn()
                    except Exception as exc:
                        sec_probs = [f"section {sec_name} raised {type(exc).__name__}: {exc}"]
                    dt = time.monotonic() - t0
                    if sec_probs:
                        print(f"[webgl section {sec_name}] FAIL ({len(sec_probs)} problems, {dt:.1f}s)", flush=True)
                        for prob in sec_probs:
                            for line in prob.splitlines():
                                print(f"  [{sec_name}] {line}", flush=True)
                        problems.extend(sec_probs)
                    else:
                        print(f"[webgl section {sec_name}] ok ({dt:.1f}s)", flush=True)
            finally:
                browser.close()
    finally:
        server.shutdown()

    print(f"checked WebGL2 navigation for {len(data['skills'])} skills, {len(problems)} problems", flush=True)
    return 1 if problems else 0


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("site", nargs="?", type=Path)
    parser.add_argument("--provision-vendor", action="store_true")
    parser.add_argument("--tour-only", action="store_true")
    parser.add_argument("--section", choices=("all", "core", "cold", "neg"), default="all")
    parser.add_argument("--html", type=Path, default=Path("docs/map/index.html"))
    parser.add_argument("--executable")
    args = parser.parse_args()

    if args.provision_vendor:
        provision_vendor(args.html)
        return 0

    if not args.site:
        parser.error("SITE directory is required unless --provision-vendor is passed")
    return run_webgl_smoke(args.site, args.executable, tour_only=args.tour_only, section=args.section)


if __name__ == "__main__":
    raise SystemExit(main())
