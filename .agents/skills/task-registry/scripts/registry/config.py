"""Project configuration contract and provider selection.

Configuration is a documented file in the project, not flags on a command line,
so every skill and every agent resolves the same tracker without being told. The
file is `docs/task-tracking.md` by default, or wherever a
`Task tracking instructions: <path>` pointer in the project instructions says.

Selection precedence (spec AC-3):

  1. explicit `provider =` in the configuration
  2. GitHub, when a GitHub remote and an authenticated `gh` both exist
  3. local Markdown

No tracker is ever selected implicitly beyond the two rungs above. Reachable
credentials are not consent to write to a company tracker, which is why a third
tracker is added by declaring `provider =`, never by being detectable.
"""

from __future__ import annotations

import configparser
import io
import os
import re
import subprocess
from dataclasses import dataclass, field
from typing import Dict, Mapping, Optional, Tuple

CONFIG_DEFAULT_PATH = "docs/task-tracking.md"
#: The install's skills tree, found from this file rather than the working
#: directory: a project that does not vendor `.agents/` has none of its own
#: (specs/plugin-resolved-payload.md). In this repository the two are one tree.
INSTALL_SKILLS = os.path.normpath(
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")
)
CONFIG_TEMPLATE_PATH = os.path.join(INSTALL_SKILLS, "task-registry", "templates", "task-tracking.md")
#: Searched in order, first hit wins. `AGENTS.md` is the project's instruction
#: file — the pointer sits below the managed block's end marker. `.claude/
#: project.md` is where projects declared it before the single instruction
#: file; it stays readable, with a `doctor` notice, until `/sync` moves the
#: line (specs/single-instruction-file.md, D3). `CLAUDE.md` is the `@AGENTS.md`
#: import and is not searched.
LEGACY_POINTER_FILE = ".claude/project.md"
POINTER_FILES = ("AGENTS.md", LEGACY_POINTER_FILE)
LEGACY_POINTER_NOTICE = (
    f"pointer found in {LEGACY_POINTER_FILE} — /sync will move it to AGENTS.md"
)
POINTER_RE = re.compile(r"Task tracking instructions:\s*([^\s`<>]+)", re.IGNORECASE)
_FENCE_RE = re.compile(r"```(?:ini|cfg|conf|toml)\s*\n(.*?)```", re.DOTALL)

PROVIDERS = ("github", "local")

#: Values that used to be valid here. A downstream project carries its
#: `docs/task-tracking.md` outside every syncable root, so `/sync` deletes the
#: adapter and leaves the declaration behind — and "unknown provider" would tell
#: that operator their config was always wrong rather than that it was valid one
#: sync ago. Naming the retirement is the difference between a puzzle and an
#: instruction.
RETIRED_PROVIDERS = {
    "jira": "retired in Cut 1 of specs/workflow-routing.md — the adapter was "
            "never run against a real Jira. Set `provider = github` or "
            "`provider = local`.",
}

#: Operator-held escape hatch. It lives in the environment rather than in the
#: configuration file on purpose: a checked-in file is content, and content must
#: not be able to lower a safety floor for everyone who clones the repository.
TRUSTED_CONFIG_ENV = "TASK_REGISTRY_TRUSTED_CONFIG"


#: GitHub label vocabulary this harness already ships, mapped read-only. The
#: mapping is a *reading* of provider-facing vocabulary; it never renames or
#: replaces a label. `question` is deliberately absent — it is ambiguous between
#: `decision` and `research`, so it maps only when a project configures it.
DEFAULT_KIND_LABELS: Mapping[str, str] = {
    "bug": "bug",
    "enhancement": "feature",
    "design-decision": "decision",
}
#: Deliberately small. This map is bidirectional: the GitHub provider
#: reverse-looks-up `kind -> first label` to decide what to stamp on a published
#: issue (`_mapped_labels`), so `tech-debt: task` would label EVERY published
#: task `tech-debt`.

DEFAULT_PRIORITY_LABELS: Mapping[str, str] = {"now": "high", "next": "medium"}

#: The step every chain must end on. `/wrap-up-session` is the review gate whose
#: omission shipped #93 green, and `references/routines.md` marks it
#: "non-skippable for every routine without exception".
TERMINAL_ROUTINE_SKILL = "/wrap-up-session"

#: Where a lane chain's skills are looked for: the install's tree, then the
#: project's own `.agents/skills` for a skill the project ships itself. An
#: absolute root ignores the project root it is joined to.
SKILL_ROOTS = (INSTALL_SKILLS, ".agents/skills")

#: Configuration sections the routine machinery read. They still load, and
#: `doctor` names the ones a file carries (specs/routine-agnostic.md D13).
OBSOLETE_SECTIONS = ("routines", "routines.selectors", "routines.skills")


def _lanes():
    """The shipped lane catalogue. Imported here, not at module top: `lanes.py`
    imports `ConfigError` from this module, and reading it at import would make
    every `import registry.config` a lanes-directory read."""
    from .lanes import catalogue

    return catalogue()


class ConfigError(Exception):
    """The configuration exists but cannot be read as configuration."""


class ConfigPointerError(ConfigError):
    """A project-instruction pointer names a configuration file that cannot be used.

    Missing target or a target outside the project root. Kept distinct from a
    malformed file because `doctor` reports it on the `configuration:` line.
    """


@dataclass(frozen=True)
class Config:
    """Everything the registry needs to know about this project's tracking."""

    root: str
    provider: Optional[str] = None
    repository: str = ""
    project: str = ""
    index_path: str = "tasks/todo.md"
    local_detail_dir: str = "tasks/details"
    require_write_approval: bool = True
    allow_label_creation: bool = False
    offline_reads: str = "degrade"
    migration_policy: str = "manual"
    #: The lane catalogue's refusal, recorded only by a non-strict load so that
    #: `doctor` can print it. A strict load raises it instead.
    catalogue_fault: str = ""
    #: The `OBSOLETE_SECTIONS` the file carries, in file order. Loaded, never read.
    obsolete_sections: Tuple[str, ...] = ()
    kind_labels: Mapping[str, str] = field(default_factory=lambda: dict(DEFAULT_KIND_LABELS))
    priority_labels: Mapping[str, str] = field(
        default_factory=lambda: dict(DEFAULT_PRIORITY_LABELS)
    )
    status_sources: Mapping[str, str] = field(default_factory=dict)
    source_path: Optional[str] = None
    #: The project-instruction file whose pointer named `source_path`, or None
    #: when the default path or nothing was used. `doctor` prints a notice when
    #: it is the pre-single-file location.
    pointer_file: Optional[str] = None
    #: True when the configuration asked to drop the approval requirement and the
    #: operator had not opted in. Surfaced by `doctor` so the refusal is visible.
    approval_relaxation_ignored: bool = False

    def path(self, relative: str) -> str:
        """Resolve a configured path, refusing anything outside the project root.

        Every path in the configuration comes from a file in the repository, so a
        pull request could otherwise point `local_detail_dir` at `../../.ssh` and
        have the registry write there on the next `publish --apply`.
        """
        return confine(self.root, relative, "configured path")


def confine(root: str, relative: str, what: str) -> str:
    """Absolute path for `relative` under `root`, or ConfigError if it escapes."""
    resolved = os.path.realpath(os.path.join(root, relative))
    anchor = os.path.realpath(root)
    if resolved != anchor and not resolved.startswith(anchor + os.sep):
        raise ConfigError(
            f"{what} {relative!r} resolves outside the project root — refusing to use it"
        )
    return resolved


def _as_bool(value: str, default: bool) -> bool:
    if value is None or str(value).strip() == "":
        return default
    return str(value).strip().lower() in ("1", "true", "yes", "on", "required")


def find_config_path(root: str) -> Optional[str]:
    """`find_config_source` without the declaring file — see there."""
    return find_config_source(root)[0]


def find_config_source(root: str) -> Tuple[Optional[str], Optional[str]]:
    """Resolve the configuration document, following a project-instruction pointer.

    Returns `(config_path, pointer_file)`: the document, and the instruction
    file whose pointer named it (None for the default path).

    Three states, and only the first is silent:

      * no pointer anywhere — the default path when present, else None;
      * a pointer whose target exists — that file;
      * a pointer whose target is missing or escapes the root — ConfigPointerError.

    The third is a declared intent with a broken target. Folding it into the
    first made a project run on defaults while its own instructions said it was
    configured, and nothing said so (#82). The first pointer found wins, broken
    or not: a dangling `AGENTS.md` pointer is not rescued by a valid
    `.claude/project.md` one, because the most authoritative declaration is the
    wrong one.
    """
    for pointer_file in POINTER_FILES:
        declared = _declared_pointer(root, pointer_file)
        if declared is None:
            continue
        # The pointer is read out of a repository file, so it is untrusted
        # input: `Task tracking instructions: ../../etc/shadow` is echoed back
        # in the refusal, never opened.
        try:
            candidate = confine(root, declared, "task tracking pointer")
        except ConfigError as exc:
            raise ConfigPointerError(f"{pointer_file}: {exc}") from exc
        if not os.path.isfile(candidate):
            # ``!r`` matches ``confine``: the pointer is repository text, so it is
            # echoed escaped, never raw, to a terminal or an agent's context.
            state = "exists but is not a file" if os.path.exists(candidate) else "does not exist"
            raise ConfigPointerError(
                f"{pointer_file} declares `Task tracking instructions: {declared!r}`, "
                f"but {declared!r} {state} — create it from {CONFIG_TEMPLATE_PATH}, "
                "or remove the pointer"
            )
        return candidate, pointer_file
    default = os.path.join(root, CONFIG_DEFAULT_PATH)
    return (default if os.path.isfile(default) else None), None


def _declared_pointer(root: str, pointer_file: str) -> Optional[str]:
    """The path a project-instruction file points at, or None if it has no pointer."""
    absolute = os.path.join(root, pointer_file)
    if not os.path.isfile(absolute):
        return None
    with open(absolute, "r", encoding="utf-8-sig") as handle:
        match = POINTER_RE.search(handle.read())
    if not match:
        return None
    # A prose mention can end the sentence the pointer sits in: `...: docs/
    # task-tracking.md.` names `docs/task-tracking.md`, and reading the period
    # as part of the path would turn a working project into a refusal.
    declared = match.group(1).rstrip(".,;:!?)")
    return declared or None


def _parse_ini(text: str, source: str) -> configparser.ConfigParser:
    match = _FENCE_RE.search(text)
    if not match:
        raise ConfigError(
            f"{source}: no ```ini configuration block found "
            f"(see {CONFIG_TEMPLATE_PATH})"
        )
    parser = configparser.ConfigParser()
    parser.optionxform = str  # labels are case-sensitive provider vocabulary
    try:
        parser.read_file(io.StringIO(match.group(1)))
    except configparser.Error as exc:
        raise ConfigError(f"{source}: malformed configuration block — {exc}") from exc
    return parser


def load_config(
    root: str,
    env: Optional[Mapping[str, str]] = None,
    strict: bool = True,
) -> Config:
    """Load configuration, or return defaults when the project has none.

    An absent configuration is not an error — that is the whole point of the
    local fallback. A *malformed* one is, and so is a *declared* one whose file
    cannot be used: a pointer with no target is a configured project, broken,
    not an unconfigured one.

    `strict=False` is for `doctor` alone. It is the command a user runs BECAUSE
    configuration is broken, so refusing to load would make the diagnostic
    unreachable exactly when it is needed. Non-strict loading covers exactly two
    faults — a broken pointer (defaults are returned) and a broken lane
    catalogue (recorded); the caller reports the fault it already caught. A target that
    exists but cannot be parsed still raises, strict or not. Every other command
    inherits the guarantees.
    """
    env = env if env is not None else os.environ
    catalogue_fault = _catalogue_fault(strict)
    try:
        config_path, pointer_file = find_config_source(root)
    except ConfigPointerError:
        if strict:
            raise
        config_path, pointer_file = None, None
    if config_path is None:
        return Config(root=root, catalogue_fault=catalogue_fault)

    with open(config_path, "r", encoding="utf-8-sig") as handle:
        parser = _parse_ini(handle.read(), os.path.relpath(config_path, root))

    tracker = parser["tracker"] if parser.has_section("tracker") else {}
    provider = (tracker.get("provider") or "").strip().lower() or None
    if provider is not None and provider not in PROVIDERS:
        retired = RETIRED_PROVIDERS.get(provider)
        detail = f" — {retired}" if retired else ""
        raise ConfigError(
            f"{os.path.relpath(config_path, root)}: "
            f"{'retired' if retired else 'unknown'} provider {provider!r} "
            f"(expected one of: {', '.join(PROVIDERS)}){detail}"
        )

    def section(name: str, defaults: Mapping[str, str]) -> Dict[str, str]:
        """Declared entries layered *over* the defaults, never instead of them.

        Replacing meant that adding one `question = research` line silently
        unmapped `bug`, `enhancement` and `design-decision` — a project that
        extends the vocabulary would find three quarters of it stop being read.
        Shadowing a default key still works: the declared value wins.
        """
        merged = dict(defaults)
        if parser.has_section(name):
            merged.update({key: value.strip() for key, value in parser.items(name)})
        return merged

    # Approval is a floor. A repository file may *add* the requirement, but
    # cannot take it away — otherwise a one-line diff in a pull request makes
    # every later `--apply` write to the tracker without a human confirming.
    configured_approval = _as_bool(tracker.get("require_write_approval"), True)
    trusted = _as_bool(env.get(TRUSTED_CONFIG_ENV), False)
    require_approval = configured_approval or not trusted

    return Config(
        root=root,
        provider=provider,
        repository=(tracker.get("repository") or "").strip(),
        project=(tracker.get("project") or "").strip(),
        index_path=(tracker.get("index") or "tasks/todo.md").strip(),
        local_detail_dir=(tracker.get("local_detail_dir") or "tasks/details").strip(),
        require_write_approval=require_approval,
        allow_label_creation=_as_bool(tracker.get("allow_label_creation"), False),
        offline_reads=(tracker.get("offline_reads") or "degrade").strip().lower(),
        migration_policy=(tracker.get("migration_policy") or "manual").strip(),
        catalogue_fault=catalogue_fault,
        obsolete_sections=tuple(name for name in parser.sections() if name in OBSOLETE_SECTIONS),
        kind_labels=section("labels.kind", DEFAULT_KIND_LABELS),
        priority_labels=section("labels.priority", DEFAULT_PRIORITY_LABELS),
        status_sources=section("status", {}),
        source_path=os.path.relpath(config_path, root),
        pointer_file=pointer_file,
        approval_relaxation_ignored=not configured_approval and not trusted,
    )


def _catalogue_fault(strict: bool) -> str:
    """The lane catalogue's refusal, or empty when it reads; raised instead when strict."""
    try:
        _lanes()
    except ConfigError as exc:
        if strict:
            raise
        return str(exc)
    return ""


def skill_on_disk(root: str, skill: str) -> bool:
    """Is `/name` an installed skill in either skills tree?

    A skill reference is a directory NAME, never a path, so anything carrying a
    separator or a `..` segment is refused before it reaches the filesystem. The
    name arrives from a file in the repository — the same untrusted input class
    the task-tracking pointer is confined for — and without this the probe reads
    `os.path.isfile("<root>/.agents/skills/../../../etc/SKILL.md")`, an existence
    oracle for arbitrary paths that answers False for the wrong reason.

    Rejecting the shape rather than confining the result keeps the rule legible:
    there is no legitimate chain step this refuses.
    """
    name = _skill_name(skill)
    if not name:
        return False
    return any(
        os.path.isfile(os.path.join(root, skill_root, name, "SKILL.md"))
        for skill_root in SKILL_ROOTS
    )


def _skill_name(skill: str) -> str:
    """The directory name `/name` refers to, or "" when it is not a name at all.

    Non-ASCII is refused alongside the separators: a name that renders as `/build`
    through a homoglyph or a bidi override is a different directory from the one a
    reviewer reads in the file, and a chain step is short enough that no
    legitimate one needs the range.
    """
    name = skill.lstrip("/")
    if not name or "/" in name or "\\" in name or name in (".", ".."):
        return ""
    if not all(ord(character) < 128 for character in name):
        return ""
    return name


def _run(command, cwd: str, timeout: int = 15) -> Tuple[int, str]:
    try:
        completed = subprocess.run(
            command,
            cwd=cwd,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout,
        )
    except (OSError, subprocess.SubprocessError) as exc:
        return 127, str(exc)
    return completed.returncode, (completed.stdout or "") + (completed.stderr or "")


def github_remote(root: str) -> str:
    """The `owner/repo` of a GitHub remote, or "" when there is none."""
    code, output = _run(["git", "remote", "-v"], root)
    if code != 0:
        return ""
    for line in output.splitlines():
        match = re.search(r"github\.com[:/]([^\s/]+/[^\s/]+?)(?:\.git)?\s", line + " ")
        if match:
            return match.group(1)
    return ""


#: The one reachability probe: the cheapest authenticated REST call, and the
#: one that passes where `gh auth status` fails (the cloud sandbox's proxy).
#: Provider selection and `GitHubProvider.discover()` both run exactly this
#: probe; each still reads the result through its own runner and wording.
GH_AUTH_PROBE = ("gh", "api", "user")


def gh_authenticated(root: str) -> bool:
    """`GH_AUTH_PROBE` exits 0."""
    code, _ = _run(list(GH_AUTH_PROBE), root)
    return code == 0


@dataclass(frozen=True)
class Selection:
    """Which provider was chosen, and the one-line reason why."""

    provider: str
    reason: str
    explicit: bool


#: Where the task index lives: `tasks/todo.md` and the plan files, or the tracker.
FILE_INDEX = "file"
TRACKER_INDEX = "tracker"


def index_owner(selection: Selection) -> str:
    """`tracker` when the project declared `provider = github`, else `file`.

    The only place the rule is written (specs/tracker-owned-index.md D1). An
    auto-detected GitHub keeps the file: detection follows whichever `gh` login
    the machine happens to have, so two clones would keep the index in two places.
    """
    return TRACKER_INDEX if selection.provider == "github" and selection.explicit else FILE_INDEX


def select_provider(config: Config) -> Selection:
    if config.provider:
        return Selection(config.provider, f"configured in {config.source_path}", True)
    remote = github_remote(config.root)
    if remote and gh_authenticated(config.root):
        return Selection("github", f"GitHub remote {remote} with authenticated gh", False)
    if remote:
        return Selection(
            "local", "GitHub remote found but gh is unavailable or unauthenticated", False
        )
    return Selection("local", "no configuration and no usable GitHub remote", False)
