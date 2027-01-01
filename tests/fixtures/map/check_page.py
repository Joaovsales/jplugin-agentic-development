#!/usr/bin/env python3
"""Drive a built star map in a browser, offline, and print each problem found.

Usage: check_page.py SITE_DIR [--executable CHROMIUM]

Requests to other hosts are blocked, so three.js never loads and the page must
fall back to its list view. That view reads the same generated data as the 3D
one: every skill and lane has to appear, and a skill, the tour and a file have to
open.
"""
import argparse
import functools
import http.server
import json
import threading
from pathlib import Path

from playwright.sync_api import TimeoutError as NeverHappened, sync_playwright


VIEWPORTS = {"desktop": (1280, 720), "tablet": (720, 1000), "phone": (390, 844)}
# the panel is on screen, nothing covers it, and its heading is the argument
PANEL_SAYS = """text => { const panel = document.getElementById('panel'), box = panel.getBoundingClientRect();
  return panel.contains(document.elementFromPoint(box.x + box.width / 2, box.y + box.height / 2))
    && panel.querySelector('h2')?.textContent === text; }"""
# nothing covers the lower edge of any header button
HEADER_CLEAR = """() => [...document.querySelectorAll('#acts button')].filter(button => button.offsetParent).every(button => {
  const box = button.getBoundingClientRect();
  return button.contains(document.elementFromPoint(box.x + box.width / 2, box.bottom - 3)); })"""


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


def check(page, origin, data, embedded):
    problems = []

    def expect(condition, problem, arg=None):
        try:
            page.wait_for_function(condition, arg=arg, timeout=5000)
        except NeverHappened:
            problems.append(problem)

    def click(selector):
        try:
            page.click(selector, timeout=5000)
        except NeverHappened:
            problems.append(f"cannot click {selector}")

    page.on("pageerror", lambda error: problems.append(f"page error: {error}"))
    page.route("**/*", lambda route: route.continue_() if route.request.url.startswith(origin) else route.abort())
    page.goto(origin)
    try:
        page.wait_for_function("document.body.classList.contains('list')", timeout=15000)
    except NeverHappened:
        return problems + ["the list view never opened"]
    shown = set(page.eval_on_selector_all("#list [data-skill]", "nodes => nodes.map(node => node.dataset.skill)"))
    problems += [f"skill not listed: {name}" for name in sorted(set(data["skills"]) - shown)]
    lanes = page.eval_on_selector_all("#list [data-lane]", "nodes => nodes.map(node => node.dataset.lane)")
    if sorted(lanes) != sorted(lane["name"] for lane in data["lanes"]):
        problems.append(f"lanes shown: {lanes}")
    page.eval_on_selector("#list [data-file='AGENTS.md']", "node => node.click()")
    expect("document.getElementById('tbody').textContent.includes('Agent Instructions')", "AGENTS.md did not open")
    click("#tclose")

    improve = next(lane for lane in data["lanes"] if lane["name"] == "improve")
    stops = [name for name in ["go"] + improve["chain"] if name in data["skills"]]
    if stops:
        click("#tour")
        expect(PANEL_SAYS, "the tour did not open", "/" + stops[0])
    elif page.is_visible("#tour"):
        problems.append("the tour is offered with no skill to visit")
    # a skill that holds a file too large to embed, when the site has one
    skill = next((name for name, item in data["skills"].items() if set(item["files"]) - embedded), "task-registry")
    click(f"#list [data-skill='{skill}'] >> nth=0")
    expect(PANEL_SAYS, f"/{skill} did not open from the list view", "/" + skill)
    for path in sorted(set(data["skills"][skill]["files"]) - embedded):
        click(f"#panel [data-file='{path}']")
        expect("document.getElementById('tbody').textContent.includes('too large')", f"{path} does not say it is too large")
        click("#tclose")
    longest = max(data["skills"], key=len)  # its breadcrumb wraps the header
    click(f"#list [data-skill='{longest}'] >> nth=0")
    expect(HEADER_CLEAR, "a header button is covered or off screen")
    if data.get("celestial", {}).get("schema_version") == 1 and not (set(data["skills"]) - shown):
        expect("document.documentElement.scrollWidth <= window.innerWidth", "list overflows horizontally")
        cel = data["celestial"]
        inv = data.get("inventory")
        if inv:
            list_parity = page.evaluate("""() => {
              const skills = {};
              for (const b of document.querySelectorAll('#list [data-skill][data-stable-id]')) {
                skills[b.dataset.stableId] = { slug: b.dataset.skill, status: b.dataset.moonStatus || null };
              }
              const aliases = {};
              for (const b of document.querySelectorAll('#list [data-alias][data-target]')) {
                aliases[b.dataset.alias] = b.dataset.target;
              }
              return { skills, aliases };
            }""")
            expected_sk = {sid: {"slug": rec["slug"], "status": rec["status"]} for sid, rec in inv["skills"].items()}
            if list_parity["skills"] != expected_sk:
                problems.append(f"list skill stable-ID parity mismatch: {list_parity['skills']} != {expected_sk}")
            expected_al = {aid: a["target"] for aid, a in cel.get("aliases", {}).items()}
            if list_parity["aliases"] != expected_al:
                problems.append(f"list alias target parity mismatch: {list_parity['aliases']} != {expected_al}")
        def slug_of(sid):
            if inv and sid in inv.get("skills", {}):
                return inv["skills"][sid]["slug"]
            return sid

        tdd_slug = slug_of("tdd")
        sweep_slug = slug_of("sweep")
        spec_slug = slug_of("spec-review")
        reg_slug = slug_of("task-registry")
        plan_slug = slug_of("plan")
        slice_slug = slug_of("slice")

        if any(m.get("status") == "provisional" for m in cel.get("moons", {}).values()):
            prov = next(s for s, m in cel["moons"].items() if m.get("status") == "provisional")
            click("[data-crumb='home']")
            click(f"#list [data-skill='{prov}'] >> nth=0")
            expect("document.getElementById('panel').textContent.includes('Provisional satellite')", f"{prov} missing provisional label")
        if tdd_slug in data["skills"]:
            click("[data-crumb='home']")
            click(f"#list [data-skill='{tdd_slug}'] >> nth=0")
            expect("document.getElementById('panel').textContent.includes('Natural moon') && document.getElementById('panel').textContent.includes('Orbits Jupiter') && !document.getElementById('panel').textContent.includes('Borrowed moon')", "tdd missing natural moon details")
        if sweep_slug in data["skills"]:
            click("[data-crumb='home']")
            click(f"#list [data-skill='{sweep_slug}'] >> nth=0")
            expect("document.getElementById('panel').textContent.includes('Borrowed moon') && document.getElementById('panel').textContent.includes('Orbits 243 Ida') && document.getElementById('panel').textContent.includes('Shown at Ceres')", "sweep missing borrowed asteroid details")
        if spec_slug in data["skills"]:
            click("[data-crumb='home']")
            click(f"#list [data-skill='{spec_slug}'] >> nth=0")
            expect("""() => {
                const card = document.querySelector('#panel .dysnomia-card');
                const ol = card?.querySelector('ol.review-blocks');
                const items = ol ? [...ol.querySelectorAll(':scope > li')] : [];
                const text = document.getElementById('panel').textContent;
                if (!ol || ol.classList.contains('steps') || items.length !== 4) return false;
                if (!text.includes('Borrowed moon') || !text.includes('Orbits Eris') || !text.includes('Shown at Earth')) return false;
                const olW = ol.clientWidth;
                return olW > 0 && items.every(li => li.getBoundingClientRect().width >= olW * 0.85);
            }""", f"{spec_slug} Dysnomia card/block layout invalid")
        if "vesta" in cel.get("aliases", {}) and reg_slug in data["skills"]:
            click("[data-crumb='home']")
            expect(f"document.querySelectorAll(\"#list [data-skill='{reg_slug}']\").length === 1", "vesta duplicated task-registry in list")
            expect(f"document.querySelector(\"#list [data-alias='vesta']\")?.getAttribute('aria-label')?.includes('Opens Pan · /{reg_slug} · Core') && document.querySelector(\"#list [data-alias='vesta']\")?.textContent?.includes('Shortcut')", "vesta list accessibility label invalid")
            click("#list [data-alias='vesta']")
            expect(PANEL_SAYS, "vesta shortcut panel did not open", "Vesta")
            click(f"#panel [data-skill='{reg_slug}']")
            expect(PANEL_SAYS, f"vesta did not open /{reg_slug}", "/" + reg_slug)
        guided_stops = [slug_of(s) for s in ("go", "grilling", "plan", "spec-review", "slice", "build", "quality-gate", "wrap-up-session")]
        if all(s in data["skills"] for s in guided_stops):
            click("[data-crumb='home']")
            click("#guide")
            expect("document.getElementById('guide-bar')?.textContent.includes('1 / 8') && document.getElementById('g-pause')?.textContent === 'Resume'", "guided tour did not open paused at 1 / 8 in list")
            page.focus("#g-next")
            for step_idx in range(3):
                page.keyboard.press("Enter")
                focused = page.evaluate("() => document.activeElement?.id || ''")
                if focused != "g-next":
                    problems.append(f"guided tour lost focus from #g-next on advance {step_idx + 1} (focused={focused!r})")
            expect(f"document.getElementById('guide-bar')?.textContent.includes('4 / 8') && document.getElementById('panel').querySelector('h2')?.textContent === '/{spec_slug}'", f"guided tour did not reach 4 / 8 /{spec_slug}")
            expect("""() => {
                const ol = document.querySelector('#panel ol.review-blocks');
                const items = ol ? [...ol.querySelectorAll(':scope > li')] : [];
                const olW = ol?.clientWidth || 0;
                return olW > 0 && items.length === 4 && items.every(li => li.getBoundingClientRect().width >= olW * 0.85);
            }""", "guided tour 4/8 Dysnomia blocks narrower than 85%")
            page.focus("#g-prev")
            page.keyboard.press("Enter")
            if page.evaluate("() => document.activeElement?.id || ''") != "g-prev":
                problems.append("guided tour lost focus from #g-prev on step back")
            page.focus("#g-next")
            page.keyboard.press("Enter")
            expect("document.getElementById('guide-bar')?.textContent.includes('4 / 8')", "guided tour did not return to 4 / 8")
            click("#return-plan")
            expect(f"document.getElementById('guide-bar')?.textContent.includes('4 / 8') && document.getElementById('guide-bar')?.textContent.includes('Planning restored') && document.getElementById('panel').querySelector('h2')?.textContent === '/{plan_slug}'", "return to planning did not preserve 4 / 8")
            click("#g-next")
            expect(f"document.getElementById('guide-bar')?.textContent.includes('5 / 8') && document.getElementById('panel').querySelector('h2')?.textContent === '/{slice_slug}'", f"guided next after return did not advance to 5 / 8 /{slice_slug}")
            click("#g-exit")
            expect("!document.getElementById('guide-bar')", "guided tour did not exit")
    return problems


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("site", type=Path)
    parser.add_argument("--executable")
    args = parser.parse_args()
    data = json.loads((args.site / "map-data.json").read_text(encoding="utf-8"))
    embedded = set(json.loads((args.site / "map-files.json").read_text(encoding="utf-8")))
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=str(args.site)))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    with sync_playwright() as playwright:
        browser = playwright.chromium.launch(executable_path=args.executable)
        origin = f"http://127.0.0.1:{server.server_port}/"
        problems = []
        for name, (width, height) in VIEWPORTS.items():
            page = browser.new_page(viewport={"width": width, "height": height})
            problems += [f"{name}: {problem}" for problem in check(page, origin, data, embedded)]
        browser.close()
    server.shutdown()
    for problem in problems:
        print(problem)
    print(f"checked {len(data['skills'])} skills, {len(problems)} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    raise SystemExit(main())
