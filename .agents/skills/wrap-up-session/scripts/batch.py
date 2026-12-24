#!/usr/bin/env python3
"""Select a worker's test mode or close a coordinator's integration batch."""

from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

sys.dont_write_bytecode = True
from gh_pr import GITHUB_URL_RE, GhError, ask, git, path, pull_query, read_pull, repo_slug, set_draft

SKILLS = Path(__file__).resolve().parents[2]
CACHED_SUITE = SKILLS / "build" / "scripts" / "cached-suite.sh"
sys.path.insert(0, str(SKILLS / "task-registry" / "scripts"))
from registry.globs import SpecPathError, match_path, validate_pattern  # noqa: E402

END_MARKER = "<!-- jplugin-agentic-development:end -->"
DOCS_ONLY_LINE = re.compile(r"^Docs only:[ \t]*(.*?)[ \t]*$", re.MULTILINE)
ISOLATED_LINE = re.compile(r"^Isolated areas:[ \t]*(.*?)[ \t]*$", re.MULTILINE)
AFFECTED_LINE = re.compile(r"^Affected tests:[ \t]*(.*?)[ \t]*$", re.MULTILINE)


class BatchError(Exception):
    """A batch could not be verified or published."""


@dataclass(frozen=True)
class Pull:
    number: str
    head: str
    draft: bool


def pull_snapshot(slug: str, number: str, base: str) -> Pull:
    pull = read_pull(slug, number)
    source = pull.get("head") or {}
    head = source.get("sha", "")
    draft = pull.get("draft")
    if pull.get("state") != "open" or (pull.get("base") or {}).get("ref") != base:
        raise BatchError(f"PR #{number} must be open and target {base}")
    if str((source.get("repo") or {}).get("full_name", "")).casefold() != slug.casefold():
        raise BatchError(f"PR #{number} must come from a branch in {slug}")
    if not isinstance(head, str) or not re.fullmatch(r"[a-f0-9]{40}|[a-f0-9]{64}", head):
        raise BatchError(f"PR #{number} has no usable head commit")
    if not isinstance(draft, bool):
        raise BatchError(f"PR #{number} did not report its draft state")
    return Pull(number, head, draft)


def current_pull(slug: str, pinned: Pull, base: str) -> Pull:
    current = pull_snapshot(slug, pinned.number, base)
    if current.head != pinned.head:
        raise BatchError(f"PR #{pinned.number} moved from {pinned.head} to {current.head}")
    return current


def run_git(*args: str) -> None:
    subprocess.run(["git", *args], check=True)


def fetch_commit(ref: str) -> str:
    run_git("fetch", "--no-tags", "origin", ref)
    return git("rev-parse", "FETCH_HEAD^{commit}")


def verify_origin(slug: str) -> None:
    fetch_url = git("remote", "get-url", "origin")
    push_urls = git("remote", "get-url", "--push", "--all", "origin").splitlines()
    if len(push_urls) != 1:
        raise BatchError("origin must fetch and push to the same repository")
    for url in (fetch_url, push_urls[0]):
        match = GITHUB_URL_RE.fullmatch(url)
        if not match or f"{match['owner']}/{match['repo']}".casefold() != slug.casefold():
            raise BatchError("origin must fetch and push to the same repository")


def worker_push() -> None:
    if not os.environ.get("JPLUGIN_BATCH_ID"):
        raise BatchError("worker-push requires JPLUGIN_BATCH_ID")
    branch = git("branch", "--show-current")
    if not branch:
        raise BatchError("worker-push requires a branch")
    slug = repo_slug()
    verify_origin(slug)
    query = pull_query(slug, branch, "open")
    page = 1
    while True:
        pulls = ask("GET", path(slug, f"{query}&per_page=100&page={page}"))
        if not isinstance(pulls, list):
            raise BatchError("could not list the open worker PRs")
        for pull in pulls:
            if pull.get("draft") is False:
                set_draft(slug, str(pull["number"]), True)
            elif pull.get("draft") is not True:
                raise BatchError("a worker PR did not report its draft state")
        if len(pulls) < 100:
            break
        page += 1
    run_git("push", "-u", "origin", branch)


def verify_base(base_ref: str, expected: str) -> None:
    if git("ls-remote", "--refs", "origin", base_ref).split()[:1] != [expected]:
        raise BatchError(f"{base_ref} moved during batch close")


def publish(slug: str, pulls: list[Pull], base: str, base_commit: str, integration: str, tested: str) -> None:
    base_ref = f"refs/heads/{base}"
    integration_ref = f"refs/heads/{integration}"
    for pull in pulls:
        current_pull(slug, pull, base)
    verify_base(base_ref, base_commit)
    run_git("push", "--no-follow-tags", f"--force-with-lease={integration_ref}:", "origin", f"{tested}:{integration_ref}")
    promoted: list[str] = []
    try:
        verify_base(base_ref, base_commit)
        for pull in pulls:
            if current_pull(slug, pull, base).draft:
                # Track the attempt in case GitHub applies it before the client sees an error.
                promoted.append(pull.number)
                set_draft(slug, pull.number, False)
        for pull in pulls:
            if current_pull(slug, pull, base).draft:
                raise BatchError(f"PR #{pull.number} remained draft")
        verify_base(base_ref, base_commit)
    except (BatchError, GhError) as exc:
        rollback_errors = []
        for number in promoted:
            try:
                set_draft(slug, number, True)
            except GhError as error:
                rollback_errors.append(f"restore draft on PR #{number}: {error}")
        try:
            run_git("push", "--no-follow-tags", f"--force-with-lease={integration_ref}:{tested}", "origin", f":{integration_ref}")
        except (OSError, subprocess.CalledProcessError) as error:
            rollback_errors.append(f"withdraw {integration_ref}: {error}")
        if rollback_errors:
            raise BatchError(f"{exc}; rollback failed: {'; '.join(rollback_errors)}") from exc
        raise


def close_batch(base: str, integration: str, numbers: list[str], command: list[str], check_only: bool) -> int:
    for branch in (base, integration):
        if git("check-ref-format", "--branch", branch) != branch:
            raise BatchError(f"use an explicit branch name for {branch!r}")
    if integration == base:
        raise BatchError("the integration branch must differ from the base branch")
    if git("status", "--porcelain"):
        raise BatchError("start in a clean coordinator worktree")

    slug = repo_slug()
    verify_origin(slug)
    pulls = [pull_snapshot(slug, number, base) for number in numbers]
    base_ref = f"refs/heads/{base}"
    integration_ref = f"refs/heads/{integration}"
    if git("ls-remote", "origin", integration_ref):
        raise BatchError(f"origin already has an integration branch named {integration}")
    base_commit = fetch_commit(base_ref)
    run_git("switch", "-c", integration, base_commit)
    print(f"batch: integration {integration} from {base} at {base_commit}", flush=True)
    for pull in pulls:
        fetched = fetch_commit(f"refs/pull/{pull.number}/head")
        if fetched != pull.head:
            raise BatchError(f"PR #{pull.number} moved while it was fetched")
        print(f"batch: merging PR #{pull.number} at {pull.head}", flush=True)
        run_git("merge", "--no-ff", "--no-edit", pull.head)

    tested = git("rev-parse", "HEAD")
    result = subprocess.run([shutil.which("bash") or "bash", str(CACHED_SUITE), "--", *command]).returncode
    if result:
        return result if result > 0 else 128 - result
    if git("rev-parse", "HEAD") != tested or git("status", "--porcelain"):
        raise BatchError("the integration changed during the suite")
    if check_only:
        print(f"batch: verified {tested} locally")
        return 0

    publish(slug, pulls, base, base_commit, integration, tested)
    print(f"batch: published {integration} at {tested}")
    return 0


def project_block(agents_md: str) -> str:
    """The project's own half of AGENTS.md: everything below the managed block."""
    _, marker, project = agents_md.partition(END_MARKER)
    return project if marker else agents_md


def active_text(agents_md: str) -> str:
    """The project block as a reader sees it: no fenced code, no HTML comments.

    A declaration shown as an example in a fence, or left inside a comment, is
    not a declaration. Reading one turns a project's documentation into a grant.
    """
    kept, fence, comment = [], "", False
    for line in project_block(agents_md).splitlines():
        marker = re.match(r"^[ \t]*(`{3,}|~{3,})", line)
        if marker and not comment:
            run = marker.group(1)
            if not fence:
                fence = run
                continue
            if run[0] == fence[0] and len(run) >= len(fence):
                fence = ""
                continue
        if fence:
            continue
        text = ""
        while line:
            if comment:
                end = line.find("-->")
                line, comment = ("", True) if end < 0 else (line[end + 3:], False)
                continue
            start = line.find("<!--")
            if start < 0:
                text, line = text + line, ""
            else:
                text, line, comment = text + line[:start], line[start + 4:], True
        kept.append(text)
    return "\n".join(kept)


def declared_globs(agents_md: str, line: re.Pattern, name: str, negatable: bool,
                   every: bool) -> list[list[str]] | None:
    """Every active `Name:` declaration line in the project block, each as its globs.

    None when the line is undeclared. A glob this program cannot interpret raises
    SpecPathError: it would match nothing, and the declaration would quietly do
    nothing. `negatable` accepts a leading `!` as a docs-only exception;
    everywhere else `validate_pattern` refuses one. `every` is for a caller that
    reads the count of lines — it validates each of them; a caller that honours
    only the last line validates only that one, so a superseded stale line keeps
    its old behaviour.
    """
    found = line.findall(active_text(agents_md))
    if not found:
        return None
    declared = [entry.split() for entry in found]
    for globs in (declared if every else declared[-1:]):
        for glob in globs:
            validate_pattern(glob.removeprefix("!") if negatable else glob, f"AGENTS.md `{name}:`")
    return declared


def docs_only_patterns(agents_md: str) -> list[str] | None:
    """The `Docs only:` globs below the AGENTS.md end marker, or None when undeclared.

    The last active line wins, as it always has for this declaration.
    """
    found = declared_globs(agents_md, DOCS_ONLY_LINE, "Docs only", negatable=True, every=False)
    return found[-1] if found else None


def isolated_area_lines(agents_md: str) -> list[list[str]] | None:
    """Every active `Isolated areas:` line, each as the area globs it declares.

    A `!` exception is refused: a declared area stands alone, so an
    uninterpretable glob is a SpecPathError rather than a hole.
    """
    return declared_globs(agents_md, ISOLATED_LINE, "Isolated areas", negatable=False, every=True)


def affected_commands(agents_md: str) -> list[str]:
    """Every active `Affected tests:` command line in the project block."""
    return [entry.strip() for entry in AFFECTED_LINE.findall(active_text(agents_md))]


def docs_only_match(declared: list[str], changed: str) -> bool:
    """Whether one changed path matches a `Docs only:` glob and no `!` exception."""
    include = [p for p in declared if not p.startswith("!")]
    exclude = [p[1:] for p in declared if p.startswith("!")]
    return any(match_path(p, changed) for p in include) and not any(match_path(p, changed) for p in exclude)


def record_or_docs(declared_docs: list[str], changed: str) -> bool:
    """Whether one path is a relative `tasks/` record, or a doc the globs accept.

    The PR check's rule for a PR that needs no wrap-up. The isolated-area route
    does not use it: it admits a `tasks/` record only through the base's
    `Docs only:` globs, so nothing a project has not declared can ride along.
    """
    return changed.startswith("tasks/") or docs_only_match(declared_docs, changed)


def base_agents_md(merge_base: str) -> str:
    """The merge base's own AGENTS.md, where every declaration is read from.

    Read from the base, so a branch cannot widen a declaration for itself.
    """
    return git("show", f"{merge_base}:AGENTS.md")


def worktree_agents_md() -> str | None:
    """The working tree's AGENTS.md, or None when it is not there."""
    current = Path(git("rev-parse", "--show-toplevel")) / "AGENTS.md"
    return current.read_text(encoding="utf-8") if current.is_file() else None


def changed_since(merge_base: str) -> list[str]:
    """Every path changed since the merge base: committed, staged, unstaged or untracked.

    The union of the three diffs is the scope that will be pushed: the working
    tree alone misses a change committed or staged and then reverted on disk.
    `--no-relative` and a root-anchored `ls-files` keep it whole when the
    selector runs from a subdirectory. `--no-renames` makes a moved file count
    at both paths, so code moved under docs/ is not docs.
    """
    root = git("rev-parse", "--show-toplevel")
    diff = ("-c", "core.quotePath=false", "-C", root, "diff", "--no-renames", "--no-relative",
            "--ignore-submodules=none", "--name-only")
    listed = [
        git(*diff, merge_base),              # the working tree
        git(*diff, "--cached", merge_base),  # the index
        git(*diff, merge_base, "HEAD"),      # what HEAD carries that the base does not
        git("-c", "core.quotePath=false", "-C", root, "ls-files", "--others", "--exclude-standard"),
    ]
    return sorted({line for out in listed for line in out.splitlines()} - {""})


def command_paths(command: str, changed: list[str]) -> list[str]:
    """Changed paths the `Affected tests:` command itself names.

    Editing a script the command runs changes the evidence it gives, so a change
    to a path the command names exactly sends the run to the full suite. A
    directory argument names no file (`npm --prefix apps/web test`), and a
    script the command reaches only through another script or a `cd` is beyond
    this check — the docs say so.
    """
    # Back to POSIX separators: `changed_since` reads git's paths, and on Windows
    # `normpath` would turn every `/` into a `\\` that never matches one.
    named = {os.path.normpath(token).replace(os.sep, "/")
             for token in re.split(r"[\s;|&()=<>'\"`]+", command) if token}
    return sorted(set(changed) & named)


def scope_summary(merge_base: str, changed: int) -> str:
    """`all N changed path(s) in <base>..<head>` plus a dirty-tree note, for a reason line."""
    head = git("rev-parse", "--short", "HEAD")
    dirty = " plus uncommitted changes" if git("status", "--porcelain") else ""
    return f"all {changed} changed path(s) in {merge_base[:7]}..{head}{dirty}"


def base_docs_only(merge_base: str) -> list[str] | None:
    """The `Docs only:` globs declared in the merge base's own AGENTS.md, or None.

    A malformed glob raises SpecPathError.
    """
    try:
        return docs_only_patterns(base_agents_md(merge_base))
    except GhError:
        return None


def docs_only_skip(merge_base: str) -> str | None:
    """Why the suite can be skipped, or None when it must run (#525).

    Every path changed since `merge_base`, committed or not, must match a
    `Docs only:` glob declared in the merge base's own AGENTS.md, and no
    `!`-prefixed exception. A branch that changes the declaration runs the suite.
    """
    declared = base_docs_only(merge_base)
    if not declared:
        return None
    current = worktree_agents_md()
    if current is None or docs_only_patterns(current) != declared:
        return None
    changed = changed_since(merge_base)
    if not changed or not all(docs_only_match(declared, f) for f in changed):
        return None
    return (f"suite skipped: {scope_summary(merge_base, len(changed))} "
            f"match `Docs only: {' '.join(declared)}` in {merge_base[:7]}:AGENTS.md")


def isolated_route(merge_base: str) -> tuple[str, str] | None:
    """The solo wrap-up route the `Isolated areas:` declaration selects, and why.

    `affected` when every path changed since `merge_base` sits inside one
    declared area, or is a doc the `Docs only:` globs accept; `full` for
    everything else — a change outside the areas, one spanning two of them, an
    ambiguous, empty or edited declaration, a project with no `Affected tests:`
    command. None when the base declares no active area line at all: the fast
    route is off and there is nothing worth saying.
    """
    try:
        base_md = base_agents_md(merge_base)
    except GhError:
        return None  # no AGENTS.md at the base: nothing was declared
    declared = isolated_area_lines(base_md)
    if not declared:
        return None
    if len(declared) > 1:
        return "full", f"AGENTS.md has {len(declared)} active `Isolated areas:` lines — one is required"
    areas = declared[0]
    if not areas:
        return "full", "the `Isolated areas:` line declares no area"  # inert, and said out loud
    for area in areas:
        if any(char in area.split("/")[0] for char in "*?") or not area.split("/")[0]:
            return "full", f"`Isolated areas:` glob {area} names no literal top-level directory"
    current = worktree_agents_md()
    if current is None:
        return "full", "the working tree has no AGENTS.md"
    if isolated_area_lines(current) != declared:
        return "full", "the change edits the `Isolated areas:` declaration in AGENTS.md"
    # The command is this route's only evidence, so the branch may not weaken it either.
    commands = affected_commands(base_md)
    if not commands:
        return "full", "AGENTS.md declares no `Affected tests:` command to run"
    if len(commands) > 1:
        return "full", f"AGENTS.md has {len(commands)} active `Affected tests:` lines — one is required"
    command = commands[0]
    if not command:
        return "full", "the `Affected tests:` line declares no command"  # inert, and said out loud
    if affected_commands(current) != commands:
        return "full", "the change edits the `Affected tests:` command in AGENTS.md"
    changed = changed_since(merge_base)
    if not changed:
        return "full", f"no path changed in {merge_base[:7]}..HEAD"
    named = command_paths(command, changed)
    if named:
        return "full", f"the `Affected tests:` command names {named[0]}, which changed"
    docs = docs_only_patterns(base_md) or []
    # A `tasks/` record accompanies the area only where `Docs only:` accepts it:
    # this route allows nothing a project has not declared.
    code = [f for f in changed if not docs_only_match(docs, f)]
    if not code:
        return "full", "every changed path is a doc or task record, which the `Docs only:` rule governs"
    covered: dict[str, None] = {}  # an ordered set: the areas this change touches
    for path in code:
        hits = [area for area in areas if match_path(area, path)]
        if not hits:
            return "full", f"{path} is outside the declared isolated areas"
        if len(hits) > 1:
            return "full", f"{path} matches more than one declared isolated area ({' '.join(hits)})"
        covered[hits[0]] = None
    if len(covered) > 1:
        return "full", f"changes span {len(covered)} isolated areas ({' '.join(covered)})"
    area = next(iter(covered))
    return "affected", (f"{scope_summary(merge_base, len(changed))} "
                        f"sit inside `Isolated areas: {area}` in {merge_base[:7]}:AGENTS.md "
                        f"and run `{command}`")


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_subparsers(dest="action", required=True)
    mode = modes.add_parser("mode", help="print the suite policy for a worker or solo session")
    mode.add_argument("phase", choices=("baseline", "wrap-up"))
    mode.add_argument("--base", help="wrap-up only: the ref the scope is read from, for the docs-only skip and the isolated-area route")
    worker = modes.add_parser("worker-push", help="ensure any open worker PR is draft, then push")
    close = modes.add_parser("close", help="check the combined worker branches before publication")
    close.add_argument("--check-only", action="store_true")
    close.add_argument("base")
    close.add_argument("integration")
    close.add_argument("pulls", nargs="+")
    separator = argv.index("--") if "--" in argv else len(argv)
    args = parser.parse_args(argv[:separator])
    command = argv[separator + 1:]

    if args.action == "mode":
        if separator != len(argv):
            mode.error("takes only a phase")
        if args.base and args.phase != "wrap-up":
            mode.error("--base applies to wrap-up only")
        if args.base:
            # Scope that cannot be verified is not docs-only: say why, then use the usual policy.
            merge_base = None
            try:
                merge_base = git("merge-base", args.base, "HEAD")
                reason = docs_only_skip(merge_base)
            except (GhError, OSError, SpecPathError) as exc:
                print(f"batch: docs-only not checked: {exc}", file=sys.stderr)
                reason = merge_base = None  # one report for an unreadable scope
            if reason:
                print(f"batch: {reason}", file=sys.stderr)
                print("docs-only")
                return 0
            # A worker batch keeps its affected route whatever the declaration says.
            if merge_base and not os.environ.get("JPLUGIN_BATCH_ID"):
                try:
                    chosen = isolated_route(merge_base)
                except (GhError, OSError, SpecPathError) as exc:
                    print(f"batch: isolated areas not checked: {exc}", file=sys.stderr)
                    chosen = None
                if chosen:
                    route, why = chosen
                    print(f"batch: {route} selected: {why}", file=sys.stderr)
                    if route == "affected":
                        print("affected")
                        return 0
        selected = {"baseline": "skip", "wrap-up": "affected"}
        print(selected[args.phase] if os.environ.get("JPLUGIN_BATCH_ID") else "full")
        return 0
    try:
        if args.action == "worker-push":
            if separator != len(argv):
                worker.error("takes no arguments")
            worker_push()
            return 0
        if not command:
            close.error("pass the full-suite command after --")
        if not all(re.fullmatch(r"[1-9][0-9]*", number) for number in args.pulls):
            close.error("use positive decimal PR numbers")
        if len(set(args.pulls)) != len(args.pulls):
            close.error("each PR must appear once")
        return close_batch(args.base, args.integration, args.pulls, command, args.check_only)
    except (BatchError, GhError, OSError, subprocess.CalledProcessError) as exc:
        print(f"batch: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
