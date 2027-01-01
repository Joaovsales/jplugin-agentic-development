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
import functools
import gzip
import hashlib
import html.parser
import http.server
import json
import math
import os
from pathlib import Path
import threading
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


def dist3(a, b) -> float:
    return math.sqrt(sum((x - y) ** 2 for x, y in zip(a, b)))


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


def run_desktop_check(browser, origin: str, data: dict, vendor_by_url: dict[str, bytes]) -> list[str]:
    problems = []
    page = browser.new_page(viewport={"width": 1280, "height": 720})
    page.on("pageerror", lambda err: problems.append(f"desktop pageerror: {err}"))
    page.route("**/*", make_offline_router(origin, vendor_by_url))
    page.goto(f"{origin}?test=1")

    try:
        page.wait_for_function("() => !document.getElementById('load') && window.pilotEvidence", timeout=20000)
    except Exception as exc:
        page.close()
        return problems + [f"desktop scene did not initialize: {exc}"]

    ev = page.evaluate("() => window.pilotEvidence()")
    if ev.get("renderer") is not True:
        page.close()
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

    # Orbit pause & resume without jump (wait for initial flyHome to settle first)
    page.wait_for_function("() => !window.pilotEvidence().flying", timeout=6000)
    pos_t0 = page.evaluate("() => window.pilotEvidence().positions.mercury")
    try:
        page.wait_for_function(
            "([x, y, z]) => { const p = window.pilotEvidence().positions.mercury; return Math.hypot(p[0]-x, p[1]-y, p[2]-z) > 1e-4; }",
            arg=pos_t0,
            timeout=3000,
        )
    except Exception:
        problems.append("mercury did not advance in unpaused explore")

    page.click("#orbit-pause")
    page.wait_for_function("() => document.getElementById('orbit-pause').textContent === 'Resume orbit' && window.pilotEvidence().paused === true", timeout=3000)
    pos_p0 = page.evaluate("() => window.pilotEvidence().positions.mercury")
    page.wait_for_timeout(350)
    pos_p1 = page.evaluate("() => window.pilotEvidence().positions.mercury")
    if dist3(pos_p0, pos_p1) > 1e-6:
        problems.append(f"orbit advanced while paused: {pos_p0} -> {pos_p1}")

    page.click("#orbit-pause")
    page.wait_for_function("() => document.getElementById('orbit-pause').textContent === 'Pause orbit' && window.pilotEvidence().paused === false", timeout=3000)
    pos_r0 = page.evaluate("() => window.pilotEvidence().positions.mercury")
    if dist3(pos_p1, pos_r0) > 0.25:
        problems.append(f"orbit jumped after resuming from pause: {pos_p1} -> {pos_r0}")
    try:
        page.wait_for_function(
            "([x, y, z]) => { const p = window.pilotEvidence().positions.mercury; return Math.hypot(p[0]-x, p[1]-y, p[2]-z) > 1e-4; }",
            arg=pos_r0,
            timeout=3000,
        )
    except Exception:
        problems.append("orbit failed to resume moving after unpause")

    # Route diagram filter modes
    page.click("#panel [data-hub='jupiter']")
    page.click("#panel [data-skill='build']")
    page.wait_for_function("() => document.querySelector('#panel h2')?.textContent === '/build' && window.pilotEvidence().links > 0", timeout=5000)
    main_links = page.evaluate("() => window.pilotEvidence().links")
    page.click("#diagram-mode")
    page.wait_for_function("() => window.pilotEvidence().mode === 'all' && document.getElementById('diagram-mode').textContent === 'Main route'", timeout=3000)
    try:
        page.wait_for_function("prev => window.pilotEvidence().links > prev", arg=main_links, timeout=3000)
    except Exception:
        all_links = page.evaluate("() => window.pilotEvidence().links")
        problems.append(f"All connections did not increase link vertices ({main_links} -> {all_links})")
    page.click("#diagram-mode")

    # Jupiter -> Europa -> Back camera preservation
    page.click("[data-crumb='hub:jupiter']")
    page.wait_for_function("() => document.querySelector('#panel h2')?.textContent.includes('Jupiter') && !window.pilotEvidence().flying", timeout=6000)
    jup_cam = page.evaluate("() => window.pilotEvidence().camera")
    page.click("#panel [data-skill='tdd']")
    page.wait_for_function("() => document.querySelector('#panel h2')?.textContent === '/tdd' && document.getElementById('panel').textContent.includes('Natural moon') && document.getElementById('panel').textContent.includes('Orbits Jupiter') && !window.pilotEvidence().flying", timeout=6000)
    page.click("#crumbs [data-back]")
    page.wait_for_function("() => document.querySelector('#panel h2')?.textContent.includes('Jupiter')", timeout=5000)
    restored_jup_cam = page.evaluate("() => window.pilotEvidence().camera")
    if not jup_cam or not restored_jup_cam or dist3(jup_cam[0], restored_jup_cam[0]) > 0.25:
        problems.append(f"Jupiter -> Europa -> Back camera not preserved: {jup_cam} vs {restored_jup_cam}")

    # Asteroids dock -> Ceres -> Vesta -> Pan -> Back
    page.click("#dock [data-visit='belt']")
    page.wait_for_function("() => document.querySelector('#panel h2')?.textContent.includes('Ceres')", timeout=5000)
    page.click("#panel [data-alias='vesta']")
    page.wait_for_function("() => document.querySelector('#panel h2')?.textContent === 'Vesta' && document.getElementById('panel').textContent.includes('Shortcut') && !window.pilotEvidence().flying", timeout=6000)
    vesta_cam = page.evaluate("() => window.pilotEvidence().camera")
    page.click("#panel [data-skill='task-registry']")
    page.wait_for_function("() => document.querySelector('#panel h2')?.textContent === '/task-registry' && !window.pilotEvidence().flying", timeout=6000)
    page.click("#crumbs [data-back]")
    page.wait_for_function("() => document.querySelector('#panel h2')?.textContent === 'Vesta'", timeout=5000)
    restored_vesta_cam = page.evaluate("() => window.pilotEvidence().camera")
    if not vesta_cam or not restored_vesta_cam or dist3(vesta_cam[0], restored_vesta_cam[0]) > 0.25:
        problems.append(f"Vesta -> Pan -> Back camera not preserved: {vesta_cam} vs {restored_vesta_cam}")

    # Guided tour 8 stops, pause on 4/8 Dysnomia, #return-plan, Next -> 5/8 Slice, Exit
    page.click("#crumbs [data-crumb='home']")
    page.wait_for_function("() => /phases,\\s*\\d+\\s*lanes/.test(document.querySelector('#panel h2')?.textContent || '')", timeout=5000)
    page.click("#guide")
    page.wait_for_function("() => window.pilotEvidence().guide?.step === 0 && document.querySelector('#panel h2')?.textContent === '/go'", timeout=5000)
    for _ in range(3):
        page.click("#g-next")
    page.wait_for_function("""() => {
        const g = window.pilotEvidence().guide;
        const h2 = document.querySelector('#panel h2')?.textContent;
        const ol = document.querySelector('#panel ol.review-blocks');
        const items = ol ? [...ol.querySelectorAll(':scope > li')] : [];
        const olW = ol?.clientWidth || 0;
        return g?.step === 3 && g?.paused === true && h2 === '/spec-review' && olW > 0 && items.length === 4 && items.every(li => li.getBoundingClientRect().width >= olW * 0.85);
    }""", timeout=5000)
    page.click("#return-plan")
    page.wait_for_function("""() => {
        const g = window.pilotEvidence().guide;
        const h2 = document.querySelector('#panel h2')?.textContent;
        return g?.step === 3 && g?.paused === true && g?.returned === true && h2 === '/plan' && document.getElementById('guide-bar')?.textContent.includes('Planning restored');
    }""", timeout=5000)
    page.click("#g-next")
    page.wait_for_function("() => window.pilotEvidence().guide?.step === 4 && document.querySelector('#panel h2')?.textContent === '/slice'", timeout=5000)
    page.click("#g-exit")
    page.wait_for_function("() => window.pilotEvidence().guide === null", timeout=5000)

    # Improve tour, Simplify, File terminal
    page.click("#tour")
    page.wait_for_function("() => document.querySelector('#panel h2')?.textContent === '/go'", timeout=5000)
    page.click("#tour")
    page.click("#simp")
    page.wait_for_function("() => document.querySelector('#panel h2')?.textContent === 'Where to unhobble'", timeout=5000)
    page.click("#simp")
    page.click("#panel [data-hub='sun']")
    page.wait_for_function("() => document.querySelector('#panel h2')?.textContent.includes('Sun')", timeout=5000)
    page.eval_on_selector("#panel [data-file='AGENTS.md']", "node => node.click()")
    page.wait_for_function("() => document.getElementById('term').classList.contains('on') && document.getElementById('tbody').textContent.includes('Agent Instructions')", timeout=5000)
    page.click("#tclose")

    page.close()
    return problems


def run_mobile_check(browser, origin: str, vendor_by_url: dict[str, bytes]) -> list[str]:
    problems = []
    page = browser.new_page(viewport={"width": 390, "height": 844})
    page.on("pageerror", lambda err: problems.append(f"mobile pageerror: {err}"))
    page.route("**/*", make_offline_router(origin, vendor_by_url))
    page.goto(f"{origin}?test=1")
    try:
        page.wait_for_function("() => document.body.classList.contains('list') && window.pilotEvidence", timeout=15000)
    except Exception as exc:
        page.close()
        return problems + [f"mobile did not start in list view: {exc}"]

    if page.evaluate("() => document.documentElement.scrollWidth > window.innerWidth"):
        problems.append("mobile list overflows horizontally")

    # Toggle into 3D and verify Guided Tour 4/8 at 390px
    page.click("#view")
    page.wait_for_function("() => !document.body.classList.contains('list')", timeout=5000)
    page.click("#guide")
    for _ in range(3):
        page.click("#g-next")
    try:
        page.wait_for_function("""() => {
            const ol = document.querySelector('#panel ol.review-blocks');
            const items = ol ? [...ol.querySelectorAll(':scope > li')] : [];
            const olW = ol?.clientWidth || 0;
            return document.querySelector('#panel h2')?.textContent === '/spec-review' && olW > 0 && items.length === 4 && items.every(li => li.getBoundingClientRect().width >= olW * 0.85);
        }""", timeout=5000)
    except Exception:
        problems.append("mobile 390px guided tour 4/8 Dysnomia blocks invalid")
    page.click("#g-exit")
    page.click("#view")
    page.wait_for_function("() => document.body.classList.contains('list')", timeout=5000)
    page.close()
    return problems


def startup_gzip9_bytes(site: Path) -> int:
    files = ("index.html", "map.css", "map.js", "pilot-materials.js", "map-data.json")
    return sum(len(gzip.compress((site / name).read_bytes(), compresslevel=9, mtime=0)) for name in files if (site / name).is_file())


def run_materials_check(browser, origin: str, site: Path, vendor_by_url: dict[str, bytes]) -> list[str]:
    problems = []
    startup_gz = startup_gzip9_bytes(site)
    if startup_gz > STARTUP_GZIP9_MAX:
        problems.append(f"startup gzip-9 bytes {startup_gz} exceed ceiling {STARTUP_GZIP9_MAX}")

    # 1. Cold load with delayed first group, progressive convergence, credits & all-8 bindings
    ctx = browser.new_context(viewport={"width": 1280, "height": 720})
    page = ctx.new_page()
    page.on("pageerror", lambda err: problems.append(f"materials cold pageerror: {err}"))
    seen_same_origin = []

    def track_request(req):
        if req.url.startswith(origin):
            seen_same_origin.append(urllib.parse.urlparse(req.url).path.lstrip("/"))

    page.on("request", track_request)
    page.add_init_script("""
      (() => {
        const realFetch = window.fetch.bind(window);
        let releaseFirst;
        window.__firstGroupGate = new Promise(r => { releaseFirst = r; });
        window.__releaseFirstGroup = () => releaseFirst();
        window.fetch = async (input, init) => {
          const url = typeof input === 'string' ? input : input.url;
          if (url.includes('assets/jupiter/base-1k.webp')) await window.__firstGroupGate;
          return realFetch(input, init);
        };
      })();
    """)
    page.route("**/*", make_offline_router(origin, vendor_by_url))
    page.goto(f"{origin}?test=1")
    page.wait_for_function("() => !document.getElementById('load') && window.pilotEvidence", timeout=20000)

    # Navigation remains interactive while first group is delayed
    page.click("#orbit-pause")
    page.wait_for_function("() => window.pilotEvidence().paused === true", timeout=3000)
    page.click("#orbit-pause")
    page.wait_for_function("() => window.pilotEvidence().paused === false", timeout=3000)
    if page.evaluate("() => window.pilotEvidence().startup.firstGroupSettled"):
        problems.append("firstGroupSettled became true before jupiter 1k released")
    early_assets = {p for p in seen_same_origin if p.startswith("assets/") or p == "map-files.json"}
    if not early_assets.issubset(COLD_FIRST_GROUP_PATHS):
        problems.append(f"unexpected early same-origin requests before first group settled: {sorted(early_assets - COLD_FIRST_GROUP_PATHS)}")

    # Release first group and check cold startup delta budget
    page.evaluate("() => window.__releaseFirstGroup()")
    page.wait_for_function("() => window.pilotEvidence().startup.firstGroupSettled === true", timeout=10000)
    settled_assets = {p for p in seen_same_origin if p.startswith("assets/") or p == "map-files.json"}
    if settled_assets != COLD_FIRST_GROUP_PATHS:
        problems.append(f"cold first group mismatch: got {sorted(settled_assets)}, expected {sorted(COLD_FIRST_GROUP_PATHS)}")
    first_group_bytes = sum((site / p).stat().st_size for p in settled_assets if (site / p).is_file())
    cold_delta = (startup_gz - STARTUP_BASELINE_GZIP9) + first_group_bytes
    if cold_delta > FIRST_GROUP_BUDGET_MAX:
        problems.append(f"cold first-group delta {cold_delta} exceeds {FIRST_GROUP_BUDGET_MAX}")

    # Wait unattended for all 6 deferred planets to converge
    page.wait_for_function("() => window.pilotEvidence().startup.deferredSettled === true", timeout=20000)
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
        page.wait_for_function("id => document.querySelector(`[data-asset-body='${id}']`)?.textContent.includes('Solar System Scope / INOVE')", arg=wid, timeout=5000)
        page.click("#crumbs [data-crumb='home']")
    post_baseline_reqs = page.evaluate("() => window.pilotEvidence().requests")
    if any(r["tier"] == "inspection" for r in post_baseline_reqs):
        problems.append("baseline planet inspection triggered unexpected high-tier request")

    # Inspect pilot trio & verify max-1 high-res residency + eviction
    for target_type, sel, bid in (
        ("hub", "#panel [data-hub='jupiter']", "jupiter"),
        ("skill", "#panel [data-skill='tdd']", "europa"),
        ("hub", "#panel [data-hub='saturn']", "saturn"),
    ):
        if target_type == "skill":
            page.click("#panel [data-hub='jupiter']")
        page.click(sel)
        page.wait_for_function(
            "id => { const ev = window.pilotEvidence(); return ev.slots[id]?.inspection === 'ready' && ev.meshes[id]?.gpuBound && ev.meshes[id]?.detailBound; }",
            arg=bid,
            timeout=10000,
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
        page.click("#crumbs [data-crumb='home']")
        if target_type == "skill":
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

    # 2. Priority promotion without duplicate fetch & List-only zero globe requests
    mob_ctx = browser.new_context(viewport={"width": 390, "height": 844})
    mob_page = mob_ctx.new_page()
    mob_reqs = []
    mob_page.on("request", lambda req: mob_reqs.append(req.url) if "assets/" in req.url else None)
    mob_page.route("**/*", make_offline_router(origin, vendor_by_url))
    mob_page.goto(f"{origin}?test=1")
    mob_page.wait_for_function("() => document.body.classList.contains('list')", timeout=10000)
    mob_page.wait_for_timeout(400)
    if mob_reqs:
        problems.append(f"mobile list view requested globe assets unexpectedly: {mob_reqs}")
    mob_ctx.close()

    # Priority promotion on Mars before deferred finishes
    promo_ctx = browser.new_context(viewport={"width": 1280, "height": 720})
    promo_page = promo_ctx.new_page()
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
    promo_page.wait_for_function("() => window.pilotEvidence?.()?.startup?.firstGroupSettled === true", timeout=15000)
    promo_page.click("#panel [data-hub='mars']")
    promo_page.wait_for_function("() => window.pilotEvidence().slots.mars?.overview === 'ready'", timeout=8000)
    promo_page.wait_for_function("() => window.pilotEvidence().startup.deferredSettled === true", timeout=15000)
    mars_reqs = [r for r in promo_page.evaluate("() => window.pilotEvidence().requests") if r["bodyId"] == "mars"]
    if len(mars_reqs) != 1:
        problems.append(f"mars priority promotion caused {len(mars_reqs)} requests instead of 1")
    promo_ctx.close()

    # 3. Failure modes: HTTP 500 fallback + retry, timeout rollback, out-of-order deselection, reduced motion
    fail_ctx = browser.new_context(viewport={"width": 1280, "height": 720})
    fail_page = fail_ctx.new_page()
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
          if (url.includes('assets/europa/detail-1k.png')) await new Promise(r => setTimeout(r, 350));
          if (url.includes('assets/saturn/base-2k.webp')) await window.__sat2kGate;
          return realFetch(input, init);
        };
      })();
    """)
    fail_page.route("**/*", fail_router)
    fail_page.goto(f"{origin}?test=1&assetTimeout=150")
    fail_page.wait_for_function("() => window.pilotEvidence?.()?.startup?.firstGroupSettled === true", timeout=15000)

    # HTTP 500 on Jupiter 2K -> retains 1K & unavailable, then retries cleanly
    fail_page.click("#panel [data-hub='jupiter']")
    fail_page.wait_for_function("() => window.pilotEvidence().slots.jupiter?.inspection === 'unavailable'", timeout=5000)
    if fail_page.evaluate("() => window.pilotEvidence().meshes.jupiter.width") != 1024:
        problems.append("jupiter did not retain 1K overview on 2K 500 failure")
    fail_flags["jup500"] = False

    # Timeout on Europa detail -> unavailable and 2K not partially applied
    fail_page.click("#panel [data-skill='tdd']")
    fail_page.wait_for_function("() => window.pilotEvidence().slots.europa?.inspection === 'unavailable'", timeout=5000)
    if fail_page.evaluate("() => window.pilotEvidence().meshes.europa.width") != 1024:
        problems.append("europa applied partial 2K despite detail timeout")

    # Out-of-order deselection on Saturn 2K
    fail_page.click("#crumbs [data-crumb='home']")
    fail_page.click("#crumbs [data-crumb='home']")
    fail_page.click("#panel [data-hub='saturn']")
    fail_page.wait_for_function("() => window.pilotEvidence().slots.saturn?.inspection === 'loading'", timeout=3000)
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
    fail_page.wait_for_function("() => window.pilotEvidence().slots.jupiter?.inspection === 'ready'", timeout=8000)
    fail_ctx.close()

    # 4. Reduced motion check
    rm_ctx = browser.new_context(viewport={"width": 1280, "height": 720}, reduced_motion="reduce")
    rm_page = rm_ctx.new_page()
    rm_page.on("pageerror", lambda err: problems.append(f"reduced-motion pageerror: {err}"))
    rm_page.route("**/*", make_offline_router(origin, vendor_by_url))
    rm_page.goto(f"{origin}?test=1")
    rm_page.wait_for_function("() => window.pilotEvidence?.()?.startup?.firstGroupSettled === true", timeout=15000)
    if not rm_page.is_disabled("#orbit-pause"):
        problems.append("#orbit-pause not disabled under reduced-motion")
    rm_ctx.close()
    return problems


def run_webgl_smoke(site: Path, executable: str | None) -> int:
    html_path = site / "index.html"
    if not html_path.is_file():
        raise RuntimeError(f"missing site index.html: {html_path}")
    vendor_by_url = load_verified_vendor_bytes(html_path)
    data = json.loads((site / "map-data.json").read_text(encoding="utf-8"))

    from playwright.sync_api import sync_playwright

    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=str(site)))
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
            problems += run_desktop_check(browser, origin, data, vendor_by_url)
            problems += run_mobile_check(browser, origin, vendor_by_url)
            problems += run_materials_check(browser, origin, site, vendor_by_url)
            browser.close()
    finally:
        server.shutdown()

    for problem in problems:
        print(problem)
    print(f"checked WebGL2 navigation for {len(data['skills'])} skills, {len(problems)} problems")
    return 1 if problems else 0


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("site", nargs="?", type=Path)
    parser.add_argument("--provision-vendor", action="store_true")
    parser.add_argument("--html", type=Path, default=Path("docs/map/index.html"))
    parser.add_argument("--executable")
    args = parser.parse_args()

    if args.provision_vendor:
        provision_vendor(args.html)
        return 0

    if not args.site:
        parser.error("SITE directory is required unless --provision-vendor is passed")
    return run_webgl_smoke(args.site, args.executable)


if __name__ == "__main__":
    raise SystemExit(main())
