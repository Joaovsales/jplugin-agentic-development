"""The `tree` fence: a spec's file map, rendered as Before | After columns.

One entry per line, indented two spaces per level under its directory:

    <name>[  <mark>[ <note>]]

`<name>` is a file, or a directory ending in `/`; a name may hold several path
segments (`references/spec-reconcile.md`). Two or more spaces separate it from
the mark, one of `+` (new), `~` (changed), `-` (deleted) or `>` (moved; the
note is the destination path). An entry with no mark is unchanged context. A
directory takes no mark: it appears in a column while any entry under it does.
An unsupported line fails with its spec line number, like the other fences.
"""

import re
from dataclasses import dataclass, field
from typing import List

from plan_md import SpecError, esc, inline

MARKS = {"+": "new", "~": "changed", "-": "deleted", ">": "moved"}
GLYPH = {"new": "+", "changed": "~", "deleted": "−", "moved": "→", "": ""}
_ONE_SPACE_MARK = re.compile(r"\s[+~>-](\s|$)")
_ENTRY = re.compile(r"^(?P<name>\S(?:.*?\S)?)(?:\s{2,}(?P<mark>\S+)(?:\s+(?P<note>.*\S))?)?\s*$")


@dataclass
class Entry:
    depth: int
    name: str
    kind: str  # new | changed | deleted | moved | "" (unchanged); directories are ""
    note: str = ""
    is_dir: bool = False
    children: List["Entry"] = field(default_factory=list)


@dataclass
class FileTree:
    roots: List[Entry] = field(default_factory=list)
    caption: str = ""


def _entry(raw: str, line: int, depth: int) -> Entry:
    m = _ENTRY.match(raw.strip())
    if not m:
        raise SpecError(line, "tree line must be `<name>  <mark> <note>`, got %r" % raw.strip())
    name, mark, note = m.group("name"), m.group("mark"), m.group("note") or ""
    if _ONE_SPACE_MARK.search(name):
        raise SpecError(line, "tree mark needs two spaces before it: %r" % raw.strip())
    if mark is not None and mark not in MARKS:
        raise SpecError(line, "tree mark must be one of + ~ - >, got %r" % mark)
    is_dir = name.endswith("/")
    if is_dir and mark:
        raise SpecError(line, "tree directory %s takes no mark; mark the files under it" % name)
    kind = MARKS[mark] if mark else ""
    if kind == "moved" and not note:
        raise SpecError(line, "tree move %s must name its destination after `>`" % name)
    return Entry(depth, name, kind, note, is_dir)


def parse_tree(body: str, fence_line: int) -> FileTree:
    tree = FileTree()
    stack: List[Entry] = []
    for offset, raw in enumerate(body.splitlines(), start=1):
        line = fence_line + offset
        if not raw.strip() or raw.strip().startswith("%%"):
            continue
        if raw.strip().lower().startswith("caption:"):
            tree.caption = raw.split(":", 1)[1].strip()
            continue
        indent = len(raw) - len(raw.lstrip(" "))
        if indent % 2 or "\t" in raw[:indent + 1]:
            raise SpecError(line, "tree indentation must be two spaces per level")
        depth = indent // 2
        if depth > len(stack):
            raise SpecError(line, "tree entry is indented deeper than its directory")
        del stack[depth:]
        entry = _entry(raw, line, depth)
        if stack and not stack[-1].is_dir:
            raise SpecError(line, "tree entry sits under %s, which is a file" % stack[-1].name)
        (stack[-1].children if stack else tree.roots).append(entry)
        stack.append(entry)
    if not tree.roots:
        raise SpecError(fence_line, "tree fence has no entries")
    return tree


def _shown(entry: Entry, side: str) -> bool:
    """Whether an entry exists on this side: Before has no new files, After no deleted ones."""
    if entry.is_dir:
        return any(_shown(c, side) for c in entry.children) or not entry.children
    return entry.kind != ("new" if side == "before" else "deleted")


def _rows(entries: List[Entry], side: str, out: List[str]) -> None:
    for e in entries:
        if not _shown(e, side):
            continue
        kind = "dir" if e.is_dir else (e.kind or "same")
        glyph = GLYPH[e.kind] if not e.is_dir else ""
        if side == "before":
            # Before marks what is about to go; After carries the notes
            hint = glyph if e.kind in ("changed", "deleted", "moved") else ""
            note = ""
        else:
            hint = glyph
            note = ("to %s" % e.note) if e.kind == "moved" else e.note
        out.append(
            '<li class="fm-row fm-%s" style="--depth:%d"><span class="fm-entry"><span class="fm-mark" aria-hidden="true">%s</span>'
            '<code class="fm-name">%s</code></span>%s%s</li>'
            % (kind, e.depth, esc(hint), esc(e.name),
               '<span class="visually-hidden"> (%s)</span>' % kind if kind not in ("dir", "same") else "",
               '<span class="fm-note">%s</span>' % inline(note) if note else ""))
        _rows(e.children, side, out)


def _count(entries: List[Entry], counts: dict) -> dict:
    for e in entries:
        if e.kind:
            counts[e.kind] = counts.get(e.kind, 0) + 1
        _count(e.children, counts)
    return counts


def render_tree(tree: FileTree, fig_id: str, source: str) -> str:
    counts = _count(tree.roots, {})
    chips = "".join('<span class="chip fm-chip fm-%s">%d %s</span>' % (k, counts[k], k)
                    for k in ("new", "changed", "deleted", "moved") if counts.get(k))
    cols = []
    for side, title in (("before", "Before"), ("after", "After")):
        rows: List[str] = []
        _rows(tree.roots, side, rows)
        cols.append('<div class="fm-col fm-%s"><h3 class="fm-title">%s</h3><ul class="fm-list">%s</ul></div>'
                    % (side, title, "".join(rows)))
    caption = tree.caption or "Files this spec touches, before and after the change"
    return (
        '<figure class="file-map" id="%s"><div class="fm-head"><figcaption>%s</figcaption>%s</div>'
        '<div class="fm-cols">%s</div>'
        '<details class="diagram-source"><summary>Tree source</summary><pre><code>%s</code></pre></details></figure>'
        % (fig_id, esc(caption), chips, "".join(cols), esc(source))
    )
