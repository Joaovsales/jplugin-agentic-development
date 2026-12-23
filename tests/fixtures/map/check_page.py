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
