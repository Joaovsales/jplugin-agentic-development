#!/usr/bin/env python3
"""Drive a built star map in a browser, offline, and print each problem found.

Usage: check_page.py SITE_DIR [--executable CHROMIUM]

Requests to other hosts are blocked, so three.js never loads and the page must
fall back to its list view. That view reads the same generated data as the 3D
one: every skill and lane has to appear, and a file has to open.
"""
import argparse
import functools
import http.server
import json
import threading
from pathlib import Path

from playwright.sync_api import TimeoutError as NeverHappened, sync_playwright


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


def check(page, origin, data):
    problems = []
    page.on("pageerror", lambda error: problems.append(f"page error: {error}"))
    page.route("**/*", lambda route: route.continue_() if route.request.url.startswith(origin) else route.abort())
    page.goto(origin)
    try:
        page.wait_for_function("document.body.classList.contains('list')", timeout=15000)
    except NeverHappened:
        return problems + ["the list view never opened"]
    shown = set(page.eval_on_selector_all("#list [data-skill]", "nodes => nodes.map(node => node.dataset.skill)"))
    problems += [f"skill not listed: {name}" for name in sorted(set(data["skills"]) - shown)]
    lanes = page.eval_on_selector_all("#lanes [data-lane]", "nodes => nodes.map(node => node.dataset.lane)")
    if sorted(lanes) != sorted(lane["name"] for lane in data["lanes"]):
        problems.append(f"lanes shown: {lanes}")
    page.eval_on_selector("#list [data-file='AGENTS.md']", "node => node.click()")
    try:
        page.wait_for_function("document.getElementById('tbody').textContent.includes('Agent Instructions')", timeout=10000)
    except NeverHappened:
        problems.append("AGENTS.md did not open")
    return problems


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("site", type=Path)
    parser.add_argument("--executable")
    args = parser.parse_args()
    data = json.loads((args.site / "map-data.json").read_text(encoding="utf-8"))
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=str(args.site)))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    with sync_playwright() as playwright:
        browser = playwright.chromium.launch(executable_path=args.executable)
        problems = check(browser.new_page(), f"http://127.0.0.1:{server.server_port}/", data)
        browser.close()
    server.shutdown()
    for problem in problems:
        print(problem)
    print(f"checked {len(data['skills'])} skills, {len(problems)} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    raise SystemExit(main())
