"""Browser check for a rendered visual recap (#283): drives the page at desktop
and phone widths in light and dark and exits non-zero on the first failure.

Usage: check_page.py <recap.html> [--shots DIR] [--channel NAME | --executable PATH]
Exit 3 when playwright is not importable.
"""

import argparse
import sys
from pathlib import Path

try:
    from playwright.sync_api import sync_playwright
except ImportError:
    print("playwright is not importable", file=sys.stderr)
    sys.exit(3)

VIEWS = [(1440, 900), (390, 844), (375, 812)]
SCHEMES = ["light", "dark"]


def check_view(page, url, width, scheme, shots):
    problems = []
    errors = []
    page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
    page.on("pageerror", lambda e: errors.append(str(e)))
    page.goto(url)
    tag = "%dpx %s" % (width, scheme)

    overflow = page.evaluate("document.documentElement.scrollWidth - window.innerWidth")
    if overflow > 0:
        problems.append("%s: page overflows by %dpx" % (tag, overflow))
    if page.locator("h1").count() != 1:
        problems.append("%s: expected one h1" % tag)
    bg = page.evaluate("getComputedStyle(document.body).backgroundColor")
    want = "rgb(247, 247, 244)" if scheme == "light" else "rgb(22, 23, 20)"
    if bg != want:
        problems.append("%s: body background %s, expected the shared theme's paper %s" % (tag, bg, want))

    page.keyboard.press("Tab")
    if page.evaluate("document.activeElement.className") != "skip":
        problems.append("%s: first Tab does not reach the skip link" % tag)

    tabs = page.locator('[role="tab"]')
    if not page.locator('[role="tablist"]').is_visible():
        problems.append("%s: tablist hidden with the script running" % tag)
    if not page.locator("#keychange-1").is_visible() or page.locator("#keychange-2").is_visible():
        problems.append("%s: only the first key change should show at load" % tag)
    tabs.nth(0).focus()
    page.keyboard.press("ArrowRight")
    if tabs.nth(1).get_attribute("aria-selected") != "true" or not page.locator("#keychange-2").is_visible():
        problems.append("%s: ArrowRight did not select the second key change" % tag)
    if page.evaluate("document.activeElement.id") != "tab-keychange-2":
        problems.append("%s: focus did not follow the selected tab" % tag)
    page.keyboard.press("End")
    if tabs.nth(2).get_attribute("aria-selected") != "true":
        problems.append("%s: End did not select the last key change" % tag)

    add = page.locator(".diff-add").first
    colour = add.evaluate("e => getComputedStyle(e).color")
    if colour in ("", page.evaluate("getComputedStyle(document.body).color")):
        problems.append("%s: diff additions are not coloured" % tag)

    summary = page.locator("main .sec > details > summary").first
    summary.focus()
    page.keyboard.press("Enter")
    closed = summary.evaluate("s => !s.parentElement.open")
    page.keyboard.press("Enter")
    if not closed or not summary.evaluate("s => s.parentElement.open"):
        problems.append("%s: Enter on a section heading does not toggle it" % tag)

    page.locator('[data-action="collapse"]').click()
    if page.locator("main details[open]").count():
        problems.append("%s: Collapse all left a section open" % tag)
    page.locator('[data-action="expand"]').click()

    page.goto(url + "#keychange-3")
    page.wait_for_timeout(100)
    if not page.locator("#keychange-3").is_visible():
        problems.append("%s: a deep link to a key change does not show it" % tag)

    link = page.locator(".refs a").first
    if link.get_attribute("target") != "_blank":
        problems.append("%s: reference links lost target=_blank" % tag)

    if shots:
        page.goto(url)
        page.screenshot(path=str(Path(shots) / ("recap-%d-%s.png" % (width, scheme))), full_page=True)
    problems += ["%s: console error: %s" % (tag, e) for e in errors]
    return problems


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("page")
    parser.add_argument("--shots")
    parser.add_argument("--channel")
    parser.add_argument("--executable", help="a Chromium binary, when playwright's own is not installed")
    args = parser.parse_args()
    url = Path(args.page).resolve().as_uri()
    if args.shots:
        Path(args.shots).mkdir(parents=True, exist_ok=True)
    problems = []
    with sync_playwright() as pw:
        browser = pw.chromium.launch(channel=args.channel, executable_path=args.executable)
        for width, height in VIEWS:
            for scheme in SCHEMES:
                context = browser.new_context(viewport={"width": width, "height": height}, color_scheme=scheme)
                problems += check_view(context.new_page(), url, width, scheme, args.shots)
                context.close()
        browser.close()
    for p in problems:
        print("FAIL " + p)
    print("checked %d views, %d problems" % (len(VIEWS) * len(SCHEMES), len(problems)))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
