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


# the panel is on screen and its heading is the argument
PANEL_SAYS = """text => { const panel = document.getElementById('panel');
  return getComputedStyle(panel).display !== 'none' && panel.querySelector('h2')?.textContent === text; }"""


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


def check(page, origin, data, embedded):
    problems = []

    def expect(condition, problem, arg=None):
        try:
            page.wait_for_function(condition, arg=arg, timeout=10000)
        except NeverHappened:
            problems.append(problem)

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
    page.click("#tclose")

    if "go" in data["skills"]:  # the tour's first stop
        page.click("#tour")
        expect(PANEL_SAYS, "the tour did not open", "/go")
    # a skill that holds a file too large to embed, when the site has one
    skill = next((name for name, item in data["skills"].items() if set(item["files"]) - embedded), "task-registry")
    page.click(f"#list [data-skill='{skill}'] >> nth=0")
    expect(PANEL_SAYS, f"/{skill} did not open from the list view", "/" + skill)
    for path in sorted(set(data["skills"][skill]["files"]) - embedded):
        page.click(f"#panel [data-file='{path}']")
        expect("document.getElementById('tbody').textContent.includes('too large')", f"{path} does not say it is too large")
        page.click("#tclose")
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
        problems = check(browser.new_page(), f"http://127.0.0.1:{server.server_port}/", data, embedded)
        browser.close()
    server.shutdown()
    for problem in problems:
        print(problem)
    print(f"checked {len(data['skills'])} skills, {len(problems)} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    raise SystemExit(main())
