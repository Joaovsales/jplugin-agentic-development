#!/usr/bin/env python3
"""Verify Slice 5 credited photo previews, explicit inspection, keyboard focus,
and missing-photo fallback from a prefixed same-origin site (/star-map/).

Usage:
  check_photos.py SITE_DIR [--executable CHROMIUM]
"""
import argparse
import functools
import http.server
import json
import os
from pathlib import Path
import shutil
import tempfile
import threading
import urllib.parse

from check_webgl import load_verified_vendor_bytes, make_offline_router


EXPECTED_CARDS = {
    "jupiter-juno-io": ("jupiter", 640, 3072),
    "europa-galileo": ("europa", 640, 2300),
    "saturn-cassini": ("saturn", 640, 4096),
    "saturn-webb": ("saturn", 640, 2560),
}


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


def check_photo_flows(page, origin_prefix: str, photos: dict, mode_label: str, problems: list[str], vendor_by_url: dict | None):
    photo_reqs = []

    def track(req):
        if req.url.startswith(origin_prefix) and "/assets/" in req.url:
            rel = urllib.parse.urlparse(req.url).path
            if any(k in rel for k in ("juno-io", "galileo", "cassini", "webb")):
                photo_reqs.append(rel)

    page.on("request", track)
    page.on("pageerror", lambda err: problems.append(f"{mode_label} pageerror: {err}"))

    if vendor_by_url is not None:
        page.route("**/*", make_offline_router(origin_prefix, vendor_by_url))
    else:
        page.route("**/*", lambda route: route.continue_() if route.request.url.startswith(origin_prefix) else route.abort())

    page.goto(f"{origin_prefix}?test=1")
    page.wait_for_function("() => !document.getElementById('load') && window.pilotRenderPhoto", timeout=15000)
    page.wait_for_timeout(300)
    if photo_reqs:
        problems.append(f"{mode_label}: photo bytes requested before any photo panel became visible: {photo_reqs}")

    # Direct unit test of renderPhoto contract
    unit_err = page.evaluate("""async () => {
      const card = {
        body: 'jupiter',
        preview: { path: 'x.webp', width: 640, height: 400, credit: 'NASA', license: 'CC BY 3.0', source_url: 'https://example.org/p' },
        inspection: { path: 'y.webp', width: 3072, height: 1920, credit: 'NASA', license: 'CC BY 3.0', source_url: 'https://example.org/i' },
        alt: 'Alt text',
        caption: 'Caption text'
      };
      const r1 = window.pilotRenderPhoto(card, 'preview', { document, loadImage: async (im) => { im.src = 'data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw=='; } });
      if (!r1.element || !r1.element.querySelector('figcaption')?.textContent.includes('Caption text')) return 'missing synchronous figcaption';
      if ((await r1.outcome).status !== 'ready') return 'expected ready outcome';
      const r2 = window.pilotRenderPhoto(card, 'preview', { document, loadImage: async () => { throw new Error('404'); } });
      if ((await r2.outcome).status !== 'unavailable') return 'expected unavailable outcome';
      if (!r2.element.textContent.includes('Alt text') || !r2.element.querySelector('a[href="https://example.org/p"]')) return 'fallback dropped alt or source link';
      const ac = new AbortController(); ac.abort();
      const r3 = window.pilotRenderPhoto(card, 'inspection', { document, loadImage: async () => {}, signal: ac.signal });
      if ((await r3.outcome).status !== 'canceled') return 'expected canceled outcome';
      return '';
    }""")
    if unit_err:
        problems.append(f"{mode_label}: renderPhoto contract failed: {unit_err}")

    # Exercise all 4 cards + explicit inspection + keyboard Escape focus restore
    root = "#panel" if vendor_by_url is not None else "#list"
    panel_nav = (
        ("jupiter", f"{root} [data-hub='jupiter']", ["jupiter-juno-io"]),
        ("tdd", f"{root} [data-skill='tdd'] >> nth=0", ["europa-galileo"]),
        ("saturn", f"{root} [data-hub='saturn']", ["saturn-cassini", "saturn-webb"]),
    )
    for target, sel, card_ids in panel_nav:
        page.click("[data-crumb='home']")
        if target == "tdd" and root == "#panel":
            page.click("#panel [data-hub='jupiter']")
        page.click(sel)
        for cid in card_ids:
            try:
                page.wait_for_function(
                    "cid => document.querySelector(`[data-card-id='${cid}']`)?.dataset.photoStatus === 'ready'",
                    arg=cid,
                    timeout=8000,
                )
            except Exception:
                problems.append(f"{mode_label}: preview {cid} never became ready")
                continue
            body_name, prev_edge, insp_edge = EXPECTED_CARDS[cid]
            dims = page.evaluate(
                "cid => { const im = document.querySelector(`[data-card-id='${cid}'] img`); return [im?.naturalWidth || 0, im?.naturalHeight || 0]; }",
                cid,
            )
            if max(dims) != prev_edge:
                problems.append(f"{mode_label}: preview {cid} expected long edge {prev_edge}, got {dims}")
            if any(str(insp_edge) in r for r in photo_reqs):
                problems.append(f"{mode_label}: high-res {cid} requested before explicit inspection")

            btn_sel = f"[data-inspect-photo='{cid}']"
            page.focus(btn_sel)
            page.keyboard.press("Enter")
            try:
                page.wait_for_function(
                    "() => !document.getElementById('lightbox').hidden && document.querySelector('#lb-body [data-photo-intent=\"inspection\"]')?.dataset.photoStatus === 'ready'",
                    timeout=10000,
                )
            except Exception:
                problems.append(f"{mode_label}: inspection {cid} failed to become ready in lightbox")
                page.keyboard.press("Escape")
                continue
            idims = page.evaluate("() => { const im = document.querySelector('#lb-body img'); return [im?.naturalWidth || 0, im?.naturalHeight || 0]; }")
            if max(idims) != insp_edge:
                problems.append(f"{mode_label}: inspection {cid} expected long edge {insp_edge}, got {idims}")
            if page.evaluate("() => document.activeElement?.id") != "lb-close":
                problems.append(f"{mode_label}: lightbox did not focus #lb-close on open")
            page.keyboard.press("Escape")
            page.wait_for_function("() => document.getElementById('lightbox').hidden", timeout=3000)
            restored = page.evaluate("() => document.activeElement?.dataset?.inspectPhoto || ''")
            if restored != cid:
                problems.append(f"{mode_label}: Escape did not restore focus to {cid} (focused={restored!r})")

    if not page.evaluate("() => document.getElementById('panel').textContent.includes('Infrared') || document.getElementById('panel').textContent.includes('Webb')"):
        problems.append(f"{mode_label}: Webb infrared caption missing")


def check_missing_fallback(browser, origin_prefix: str, executable: str | None, problems: list[str]) -> None:
    page = browser.new_page(viewport={"width": 1280, "height": 720})
    page.on("pageerror", lambda err: problems.append(f"fallback pageerror: {err}"))

    def route_fail_webb(route):
        url = route.request.url
        if not url.startswith(origin_prefix):
            route.abort()
        elif url.endswith("saturn/webb-640.webp") or url.endswith("saturn/cassini-4096.webp"):
            route.fulfill(status=404, body=b"missing")
        else:
            route.continue_()

    page.route("**/*", route_fail_webb)
    page.goto(f"{origin_prefix}?test=1")
    page.wait_for_function("() => document.body.classList.contains('list')", timeout=10000)
    page.click("#list [data-hub='saturn']")
    page.wait_for_function(
        "() => document.querySelector(\"[data-card-id='saturn-webb']\")?.dataset.photoStatus === 'unavailable' && document.querySelector(\"[data-card-id='saturn-cassini']\")?.dataset.photoStatus === 'ready'",
        timeout=8000,
    )
    ok_fb = page.evaluate("""() => {
      const c = document.querySelector("[data-card-id='saturn-webb']");
      return c && !c.querySelector('.photo-fallback').hidden && c.textContent.includes('Webb') && !!c.querySelector('figcaption a[href]');
    }""")
    if not ok_fb:
        problems.append("missing preview fallback dropped alt, caption or source link")

    page.click("[data-inspect-photo='saturn-cassini']")
    page.wait_for_function("() => document.querySelector('#lb-body .photo-card')?.dataset.photoStatus === 'unavailable'", timeout=8000)
    insp_fb = page.evaluate("""() => {
      const c = document.querySelector('#lb-body .photo-card');
      return c && !c.querySelector('.photo-fallback').hidden && c.textContent.includes('Cassini') && !!c.querySelector('figcaption a[href]') && !document.getElementById('lb-close').disabled;
    }""")
    if not insp_fb:
        problems.append("missing high-res inspection fallback dropped alt/caption/source or close control")
    page.click("#lb-close")
    page.close()


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("site", type=Path)
    parser.add_argument("--executable")
    args = parser.parse_args()

    data = json.loads((args.site / "map-data.json").read_text(encoding="utf-8"))
    photos = data.get("pilotAssets", {}).get("photos", {})
    if set(photos) != set(EXPECTED_CARDS):
        print(f"unexpected photo cards in map-data.json: {sorted(photos)}")
        return 1

    from playwright.sync_api import sync_playwright

    with tempfile.TemporaryDirectory() as tmp_root:
        prefixed_dir = Path(tmp_root) / "star-map"
        shutil.copytree(args.site, prefixed_dir)
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=tmp_root))
        threading.Thread(target=server.serve_forever, daemon=True).start()
        origin_prefix = f"http://127.0.0.1:{server.server_port}/star-map/"
        problems = []
        try:
            with sync_playwright() as playwright:
                browser = playwright.chromium.launch(
                    executable_path=args.executable,
                    args=["--enable-webgl", "--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader"],
                )
                # Offline List (prefixed)
                list_page = browser.new_page(viewport={"width": 1280, "height": 720})
                check_photo_flows(list_page, origin_prefix, photos, "list-prefixed", problems, None)
                list_page.close()

                # Mobile 390px List zero preload before panel open
                mob_page = browser.new_page(viewport={"width": 390, "height": 844})
                mob_reqs = []
                mob_page.on("request", lambda r: mob_reqs.append(r.url) if any(k in r.url for k in ("juno-io", "galileo", "cassini", "webb")) else None)
                mob_page.route("**/*", lambda route: route.continue_() if route.request.url.startswith(origin_prefix) else route.abort())
                mob_page.goto(f"{origin_prefix}?test=1")
                mob_page.wait_for_function("() => document.body.classList.contains('list')", timeout=10000)
                mob_page.wait_for_timeout(250)
                if mob_reqs:
                    problems.append(f"mobile 390px requested photos before detail: {mob_reqs}")
                mob_page.close()

                # Missing photo fallback
                check_missing_fallback(browser, origin_prefix, args.executable, problems)

                # 3D WebGL (when vendor scripts are present)
                if os.environ.get("STAR_MAP_VENDOR_DIR") and Path(os.environ["STAR_MAP_VENDOR_DIR"]).is_dir():
                    vendor_by_url = load_verified_vendor_bytes(args.site / "index.html")
                    gl_page = browser.new_page(viewport={"width": 1280, "height": 720})
                    check_photo_flows(gl_page, origin_prefix, photos, "webgl-prefixed", problems, vendor_by_url)
                    gl_page.close()
                browser.close()
        finally:
            server.shutdown()

    for problem in problems:
        print(problem)
    print(f"checked {len(photos)} credited photo cards, {len(problems)} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    raise SystemExit(main())
