#!/usr/bin/env python3
"""Render a visual recap model (JSON) into one self-contained HTML page.

The page uses the jplugin page design every visual plan uses: the shared theme
(<jplugin root>/references/jplugin-theme.css) and the plan page's navigation
script (visual-plan/scripts/plan_page.js) are inlined, so a recap and a plan
read alike. Only the content is recap-specific: the html-presentation JSON
schema, its markdown subset (html-presentation's md_to_html), ``+``/``-``
colouring for fenced ``diff`` blocks, and one tab set per run of consecutive
``keychange-*`` sections.

No network calls, no external assets: only inline <style>/<script>.
"""

from __future__ import annotations

import argparse
import html
import importlib.util
import json
import re
from datetime import datetime
from pathlib import Path
from typing import Any, Callable, Dict, List
from urllib.parse import urlsplit

SKILLS = Path(__file__).resolve().parents[2]
THEME_CSS = SKILLS.parent / "references" / "jplugin-theme.css"
PAGE_JS = SKILLS / "visual-plan" / "scripts" / "plan_page.js"
GENERATOR = SKILLS / "html-presentation" / "scripts" / "generate-presentation.py"

KEYCHANGE = "keychange-"

RECAP_CSS = """
.diff-add { color: var(--c-criterion); }
.diff-del { color: var(--c-blocker); }
.diff-ctx { color: var(--muted); }
.tab-btns { display: flex; flex-wrap: wrap; gap: 8px; margin: 0 0 18px; }
.tab-btns[hidden] { display: none; }
.tab-btns .btn { white-space: normal; text-align: left; line-height: 1.3; max-width: 100%; }
.tab-btns .btn[aria-selected="true"] { background: var(--ink); color: var(--paper); border-color: var(--ink); }
.tab-panel { border-top: 1px solid var(--line); }
.tab-panel[hidden] { display: none; }
.code-block { margin: 0 0 24px; }
.code-block figcaption { display: flex; justify-content: space-between; gap: 12px; font: 12px/1.4 var(--mono); color: var(--muted); }
.code-block pre { margin-top: 6px; }
.refs { list-style: none; padding: 0; }
.refs li { padding: 6px 0; border-bottom: 1px solid var(--line); }
.meta-line span + span::before { content: " · "; }
@media print {
  .tab-panel[hidden] { display: block !important; }
  .tab-btns { display: none !important; }
}
""".strip()

# Runs before plan_page.js, so a deep link to a hidden tab panel is shown
# before that script scrolls to it. Without the script every panel stays
# visible under its own heading.
RECAP_JS = """
(function () {
  'use strict';
  var doc = document;
  Array.prototype.forEach.call(doc.querySelectorAll('[data-tabset]'), function (set) {
    var list = set.querySelector('[role="tablist"]');
    var tabs = Array.prototype.slice.call(list.querySelectorAll('[role="tab"]'));
    function select(tab, focus) {
      tabs.forEach(function (t) {
        var on = t === tab;
        t.setAttribute('aria-selected', on ? 'true' : 'false');
        t.tabIndex = on ? 0 : -1;
        doc.getElementById(t.getAttribute('aria-controls')).hidden = !on;
      });
      if (focus) { tab.focus(); }
    }
    function fromHash() {
      var id = decodeURIComponent(location.hash.slice(1));
      var hit = tabs.filter(function (t) { return t.getAttribute('aria-controls') === id; })[0];
      if (hit) { select(hit); }
    }
    list.hidden = false;
    select(tabs[0]);
    fromHash();
    window.addEventListener('hashchange', fromHash);
    list.addEventListener('click', function (event) {
      var tab = event.target.closest('[role="tab"]');
      if (tab) { select(tab); }
    });
    list.addEventListener('keydown', function (event) {
      var i = tabs.indexOf(doc.activeElement);
      var next = { ArrowRight: i + 1, ArrowLeft: i - 1, Home: 0, End: tabs.length - 1 }[event.key];
      if (i < 0 || next === undefined) { return; }
      event.preventDefault();
      select(tabs[(next + tabs.length) % tabs.length], true);
    });
  });
})();
""".strip()

PAGE = """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light dark">
<title>{title}</title>
<style>{css}
{recap_css}</style>
</head>
<body class="plan recap">
<a class="skip" href="#main">Skip to content</a>
<header class="masthead">{masthead}</header>
<div class="shell">{toc}<main id="main">
{main}
</main>
</div>
<script>{recap_js}</script>
<script>{page_js}</script>
</body>
</html>
"""


def read_asset(path: Path) -> str:
    """A shared page asset; a missing one is an error, never a fallback design."""
    if not path.is_file():
        raise FileNotFoundError("visual-recap needs %s, which this install does not have" % path)
    return path.read_text(encoding="utf-8")


def load_markdown() -> Callable[[str], str]:
    """html-presentation's markdown subset, the language a recap's body_md is written in."""
    read_asset(GENERATOR)
    spec = importlib.util.spec_from_file_location("generate_presentation", GENERATOR)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module.md_to_html


def color_diff(markup: str) -> str:
    """Wrap each line of a rendered ```diff block in an add/del/context span."""
    def lines(match: re.Match) -> str:
        spans = []
        for line in match.group(2).split("\n"):
            kind = "diff-add" if line.startswith("+") else "diff-del" if line.startswith("-") else "diff-ctx"
            spans.append('<span class="%s">%s</span>' % (kind, line))
        return match.group(1) + "\n".join(spans) + "</code>"
    return re.sub(r'(<code class="lang-diff">)(.*?)</code>', lines, markup, flags=re.DOTALL)


def safe_href(url: str) -> str:
    """http(s), fragment or relative links only: a recap never carries a script URL."""
    return url if urlsplit(url.strip()).scheme.lower() in ("", "http", "https") else "#"


class Page:
    """Builds the recap page from the html-presentation JSON model."""

    def __init__(self, data: Dict[str, Any], md: Callable[[str], str]):
        self.data = data
        self.md = lambda text: color_diff(md(text or ""))
        self.toc: List[tuple] = []
        self.used = set(("main",))

    def slug(self, text: str) -> str:
        base = re.sub(r"[^a-z0-9_-]+", "-", text.lower()).strip("-") or "section"
        sid, n = base, 2
        while sid in self.used:
            sid, n = "%s-%d" % (base, n), n + 1
        self.used.add(sid)
        return sid

    def section(self, sid: str, title: str, inner: str, count: str = "") -> str:
        self.toc.append((sid, title))
        extra = '<span class="sec-count">%s</span>' % count if count else ""
        return ('<section class="sec" id="%s"><details class="sec-body" open><summary><h2>%s</h2>%s'
                "</summary>%s</details></section>" % (html.escape(sid), html.escape(title), extra, inner))

    def keychanges(self, group: List[Dict[str, Any]]) -> str:
        tabs, panels = [], []
        for i, sec in enumerate(group):
            pid = self.slug(sec["id"])
            title = html.escape(sec.get("title") or pid)
            tabs.append('<button type="button" class="btn" role="tab" id="tab-%s" aria-controls="%s" '
                        'aria-selected="%s" tabindex="%d">%s</button>'
                        % (pid, pid, "true" if i == 0 else "false", 0 if i == 0 else -1, title))
            panels.append('<section class="tab-panel" id="%s" role="tabpanel" aria-labelledby="tab-%s" tabindex="0">'
                          "<h3>%s</h3>%s</section>" % (pid, pid, title, self.md(sec.get("body_md"))))
        inner = ('<div class="tabset" data-tabset><div class="tab-btns" role="tablist" aria-label="Key changes" hidden>'
                 "%s</div>%s</div>" % ("".join(tabs), "".join(panels)))
        return self.section(self.slug("key-changes"), "Key changes", inner, str(len(group)))

    def sections(self) -> List[str]:
        out, run = [], []
        for sec in self.data.get("sections", []) + [None]:
            if sec is not None and str(sec.get("id", "")).startswith(KEYCHANGE):
                run.append(sec)
                continue
            if run:
                out.append(self.keychanges(run))
                run = []
            if sec is not None:
                title = sec.get("title") or "Section"
                out.append(self.section(self.slug(sec.get("id") or title), title, self.md(sec.get("body_md"))))
        return out

    def code_blocks(self) -> str:
        blocks = self.data.get("code_blocks") or []
        if not blocks:
            return ""
        figures = []
        for b in blocks:
            lang = html.escape(b.get("lang", "text"))
            figures.append('<figure class="code-block"><figcaption><span>%s</span><span>%s</span></figcaption>'
                           '<pre><code class="lang-%s">%s</code></pre></figure>'
                           % (html.escape(b.get("caption", "")), lang, lang, html.escape(b.get("code", ""))))
        return self.section(self.slug("code"), "Code", color_diff("".join(figures)))

    def reflection(self) -> str:
        text = self.data.get("reflection")
        return self.section(self.slug("reflect"), "Reflect", "<p>%s</p>" % html.escape(text)) if text else ""

    def references(self) -> str:
        refs = self.data.get("references") or []
        if not refs:
            return ""
        items = "".join('<li><a href="%s" target="_blank" rel="noopener">%s</a></li>'
                        % (html.escape(safe_href(r.get("url", "#"))),
                           html.escape(r.get("title") or r.get("url") or "Reference")) for r in refs)
        return self.section(self.slug("references"), "References", '<ul class="refs">%s</ul>' % items)

    def lead(self) -> str:
        parts = []
        if self.data.get("takeaway"):
            parts.append('<div class="lead"><span class="lead-label">Takeaway</span><p>%s</p></div>'
                         % html.escape(self.data["takeaway"]))
        cards = self.data.get("summary_cards") or []
        if cards:
            stats = "".join('<div class="stat"><span class="stat-n">%s</span><span class="stat-l">%s</span>%s</div>'
                            % (html.escape(str(c.get("value", ""))), html.escape(str(c.get("label", ""))),
                               '<span class="stat-l">%s</span>' % html.escape(str(c["hint"])) if c.get("hint") else "")
                            for c in cards[:6])
            parts.append('<div class="strip">%s</div>' % stats)
        return "".join(parts)

    def masthead(self) -> str:
        meta = self.data.get("meta") or {}
        lines = ['<p class="folio"><span>Visual recap</span><span>%s</span></p><h1>%s</h1>'
                 % (datetime.now().strftime("%Y-%m-%d"), html.escape(self.data.get("title", "Visual recap")))]
        if self.data.get("subtitle"):
            lines.append('<p class="source">%s</p>' % html.escape(self.data["subtitle"]))
        if meta:
            lines.append('<p class="source meta-line">%s</p>' % "".join(
                "<span>%s: %s</span>" % (html.escape(str(k)), html.escape(str(v))) for k, v in meta.items()))
        return "".join(lines)

    def toc_nav(self) -> str:
        items = "".join('<li><a href="#%s">%s</a></li>' % (html.escape(sid), html.escape(t)) for sid, t in self.toc)
        return ('<nav class="toc" aria-label="Contents"><details class="toc-menu" open><summary>Contents</summary>'
                "<ol>%s</ol></details></nav>" % items)

    def render(self) -> str:
        controls = ('<div class="controls" role="toolbar" aria-label="Disclosure">'
                    '<button type="button" class="btn" data-action="expand">Expand all</button>'
                    '<button type="button" class="btn" data-action="collapse">Collapse all</button></div>')
        body = self.sections() + [self.code_blocks(), self.reflection(), self.references()]
        main = "\n".join(p for p in [self.lead(), controls] + body if p)
        return PAGE.format(
            title=html.escape(self.data.get("title", "Visual recap")), css=read_asset(THEME_CSS),
            recap_css=RECAP_CSS, masthead=self.masthead(), toc=self.toc_nav(), main=main,
            recap_js=RECAP_JS, page_js=read_asset(PAGE_JS),
        )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--input", required=True, help="Recap model: html-presentation JSON schema.")
    parser.add_argument("-o", "--output", required=True, help="Output HTML path.")
    parser.add_argument("--title", default=None)
    parser.add_argument("--subtitle", default=None)
    args = parser.parse_args()

    data = json.loads(Path(args.input).read_text(encoding="utf-8"))
    if args.title:
        data["title"] = args.title
    if args.subtitle:
        data["subtitle"] = args.subtitle
    output = Path(args.output).resolve()
    output.write_text(Page(data, load_markdown()).render(), encoding="utf-8")
    print(str(output))


if __name__ == "__main__":
    main()
