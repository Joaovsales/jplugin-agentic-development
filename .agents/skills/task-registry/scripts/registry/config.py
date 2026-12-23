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
from typing import Dict, List, Mapping, Optional, Sequence, Tuple

CONFIG_DEFAULT_PATH = "docs/task-tracking.md"
#: The install's skills tree, found from this file rather than the working
#: directory: a project that does not vendor `.agents/` has none of its own
#: (specs/plugin-resolved-payload.md). In this repository the two are one tree.
INSTALL_SKILLS = os.path.normpath(
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")
)
# Spelled with "/" on Windows too: it is only ever shown, in fault messages.
CONFIG_TEMPLATE_PATH = os.path.join(INSTALL_SKILLS, "task-registry", "templates", "task-tracking.md").replace(os.sep, "/")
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

#: Routine names that used to be valid, for the same reason as
#: RETIRED_PROVIDERS: the template shipped `build = ...` in `[routines.skills]`,
#: so a project started from it still carries the line after `/sync`.
RETIRED_ROUTINES = {
    "build": "retired with its lane (#98, not planned) — delete the line; "
             "/build still runs from the improve lane and from build prompts.",
}


#: GitHub label vocabulary this harness already ships, mapped read-only. The
#: mapping is a *reading* of provider-facing vocabulary; it never renames or
#: replaces a label. `question` is deliberately absent — it is ambiguous between
#: `decision` and `research`, so it maps only when a project configures it.
DEFAULT_KIND_LABELS: Mapping[str, str] = {
    "bug": "bug",
    "enhancement": "feature",
    "design-decision": "decision",
}
#: Deliberately NOT extended with the routine precedence labels. This map is
#: bidirectional: the GitHub provider reverse-looks-up `kind -> first label` to
#: decide what to stamp on a published issue (`_mapped_labels`). Adding
#: `tech-debt: task` therefore labelled EVERY published task `tech-debt` -- which
#: is the `fix` routine's own selector, so the registry would have been feeding
#: issues to a routine by writing them. Routine selection never reads this map;
#: it reads DEFAULT_SELECTORS and DEFAULT_KIND_PRECEDENCE below.

DEFAULT_PRIORITY_LABELS: Mapping[str, str] = {"now": "high", "next": "medium"}

#: The routine vocabulary — which lanes are routines, which select on which
#: labels, which are producers, and what each runs — is not
#: written here. It is read from the lane catalogue (`lanes.py`, one markdown
#: file per lane under `../../lanes/`) so that the scheduled router and `/go`
#: read one definition. The four names below are still importable from this
#: module, resolved lazily by `__getattr__` at the bottom of the file:
#:
#:   CONTRACT_ROUTINES, PRODUCER_ROUTINES, DEFAULT_SELECTORS,
#:   DEFAULT_ROUTINE_SKILLS
#:
#: Lazy on purpose: importing this module must read no lane file, or `doctor` —
#: the command a human runs because something is broken — dies on a broken lane
#: before it can name it. `load_config` reads the catalogue and reports a fault
#: the way it reports any other configuration fault.
#:
#: One label axis, disjoint sets: `now`/`next` are the PRIORITY axis and order
#: candidates *within* a pool, so no lane selects on them. Selecting on both
#: axes gave two routines a claim on one issue in a third of all cases.

#: First match wins. This orders the LABEL keys of `[labels.kind]`, not canonical
#: kinds: `tech-debt` and `documentation` both normalize to `task`, so a chain
#: over kinds could not tell them apart and could not rank them.
DEFAULT_KIND_PRECEDENCE: Tuple[str, ...] = (
    "bug",
    "design-decision",
    "simplify",
    "tech-debt",
    "enhancement",
    "documentation",
)

#: The step every chain must end on. `/wrap-up-session` is the review gate whose
#: omission shipped #93 green, and `references/routines.md` marks it
#: "non-skippable for every routine without exception".
TERMINAL_ROUTINE_SKILL = "/wrap-up-session"

#: Where a chain's skills are looked for: the install's tree, then the
#: project's own `.agents/skills` for a skill the project ships itself. An
#: absolute root ignores the project root it is joined to.
SKILL_ROOTS = (INSTALL_SKILLS, ".agents/skills")

#: Written before a routine branches, and skipped when already present.
DEFAULT_CLAIM_LABEL = "in-progress"
DEFAULT_ESCALATION_LABEL = "needs-investigation"


def _lanes():
    """The shipped lane catalogue. Imported here, not at module top: `lanes.py`
    imports `ConfigError` from this module, and reading it at import would make
    every `import registry.config` a lanes-directory read."""
    from .lanes import catalogue

    return catalogue()


#: The legacy names, each a view of the catalogue. `from registry.config import
#: PRODUCER_ROUTINES` still works (PEP 562), and now reads the lane files.
_LANE_VIEWS = {
    "CONTRACT_ROUTINES": lambda lanes: lanes.routines,
    "PRODUCER_ROUTINES": lambda lanes: lanes.producers,
    "DEFAULT_SELECTORS": lambda lanes: lanes.selectors,
    "DEFAULT_ROUTINE_SKILLS": lambda lanes: lanes.chains,
}


def __getattr__(name: str):
    view = _LANE_VIEWS.get(name)
    if view is None:
        raise AttributeError(f"module {__name__!r} has no attribute {name!r}")
    return view(_lanes())


class ConfigError(Exception):
    """The configuration exists but cannot be read as configuration."""


class ConfigPointerError(ConfigError):
    """A project-instruction pointer names a configuration file that cannot be used.

    Missing target or a target outside the project root. Kept distinct from a
    malformed file because `doctor` reports it on the `configuration:` line —
    there is no loaded file for a routines fault to belong to.
    """


@dataclass(frozen=True)
class Config:
    """Everything the registry needs to know about this project's tracking."""

    root: str
    provider: Optional[str] = None
    repository: str = ""
    project: str = ""
    index_path: str = "tasks/todo.md"
    backlog_path: str = "tasks/backlog.md"
    local_detail_dir: str = "tasks/details"
    require_write_approval: bool = True
    allow_label_creation: bool = False
    offline_reads: str = "degrade"
    migration_policy: str = "manual"
    #: Label a routine writes before it starts, and skips when it is already
    #: present. Disjoint selectors stop two *different* routines claiming one
    #: issue; only this stops two runs of the same routine overlapping.
    claim_label: str = DEFAULT_CLAIM_LABEL
    #: Opt-in projection of a successful GitHub claim to native issue status.
    mirror_claim_status: bool = False
    #: Human-owned investigation hold, removed only by explicit re-triage.
    escalation_label: str = DEFAULT_ESCALATION_LABEL
    #: Optional project labels that keep issues out of every consumer routine.
    exclude_labels: Sequence[str] = ()
    #: Provider label names in first-match-wins order, and the routine each is
    #: selected by. Read here rather than hardcoded in a skill: the halt that
    #: motivated this design was a label that had never been created.
    kind_precedence: Sequence[str] = DEFAULT_KIND_PRECEDENCE
    routine_skills: Mapping[str, Sequence[str]] = field(
        default_factory=lambda: dict(_lanes().chains)
    )
    #: Whether `[routines.skills]` was written by the project. The on-disk skill
    #: check reads it: a project is answerable for the chain it declared, while a
    #: shipped default names skills from this template and is pinned by
    #: tests/test-routine-skills.sh instead. Without the distinction, a checkout
    #: carrying the registry but not the rest of the harness could load no
    #: configuration at all.
    routine_skills_declared: bool = False
    routine_selectors: Mapping[str, Sequence[str]] = field(
        default_factory=lambda: dict(_lanes().selectors)
    )
    #: The lane catalogue's refusal, recorded only by a non-strict load so that
    #: `doctor` can print it. A strict load raises it instead.
    catalogue_fault: str = ""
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
    faults — a broken pointer (defaults are returned) and routine validation
    (skipped); the caller reports the fault it already caught. A target that
    exists but cannot be parsed still raises, strict or not. Every other command
    inherits the guarantees.
    """
    env = env if env is not None else os.environ
    lanes, catalogue_fault = _catalogue_or_fault(strict)
    shipped_chains = dict(lanes.chains) if lanes else {}
    shipped_selectors = dict(lanes.selectors) if lanes else {}
    try:
        config_path, pointer_file = find_config_source(root)
    except ConfigPointerError:
        if strict:
            raise
        config_path, pointer_file = None, None
    if config_path is None:
        return Config(
            root=root,
            routine_skills=shipped_chains,
            routine_selectors=shipped_selectors,
            catalogue_fault=catalogue_fault,
        )

    with open(config_path, "r", encoding="utf-8-sig") as handle:
        parser = _parse_ini(handle.read(), os.path.relpath(config_path, root))

    tracker = parser["tracker"] if parser.has_section("tracker") else {}
    routines = parser["routines"] if parser.has_section("routines") else {}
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

    declared_skills = _routine_skills(parser)
    config = Config(
        root=root,
        provider=provider,
        repository=(tracker.get("repository") or "").strip(),
        project=(tracker.get("project") or "").strip(),
        index_path=(tracker.get("index") or "tasks/todo.md").strip(),
        backlog_path=(tracker.get("backlog") or "tasks/backlog.md").strip(),
        local_detail_dir=(tracker.get("local_detail_dir") or "tasks/details").strip(),
        require_write_approval=require_approval,
        allow_label_creation=_as_bool(tracker.get("allow_label_creation"), False),
        offline_reads=(tracker.get("offline_reads") or "degrade").strip().lower(),
        migration_policy=(tracker.get("migration_policy") or "manual").strip(),
        claim_label=_claim_label(routines.get("claim_label")),
        mirror_claim_status=_as_bool(routines.get("mirror_claim_status"), False),
        escalation_label=_escalation_label(routines.get("escalation_label")),
        exclude_labels=_label_list(parser.get("routines", "exclude_labels", raw=True, fallback=None)),
        kind_precedence=_label_list(routines.get("kind_precedence")) or DEFAULT_KIND_PRECEDENCE,
        routine_skills=declared_skills if declared_skills is not None else shipped_chains,
        routine_skills_declared=declared_skills is not None,
        routine_selectors=_selectors(parser, shipped_selectors),
        catalogue_fault=catalogue_fault,
        kind_labels=section("labels.kind", DEFAULT_KIND_LABELS),
        priority_labels=section("labels.priority", DEFAULT_PRIORITY_LABELS),
        status_sources=section("status", {}),
        source_path=os.path.relpath(config_path, root).replace(os.sep, "/"),
        pointer_file=pointer_file,
        approval_relaxation_ignored=not configured_approval and not trusted,
    )
    # Validated here rather than in the one command that reports selectors: a
    # contested label makes selection depend on dict insertion order, and a gate
    # that only fires when a human types `selectors` does not protect the
    # unattended runs that are the whole point. Every command inherits it.
    if strict:
        validate_selectors(config)
    return config


def _claim_label(value: Optional[str]) -> str:
    """The configured claim label, never empty.

    `" "` is truthy, so stripping AFTER an `or` fallback yielded `""` -- and an
    empty claim label silently disables the only thing that stops two runs of one
    routine overlapping. Strip first, then fall back, so the guard cannot be
    turned off by whitespace nobody can see in a diff.
    """
    return (value or "").strip() or DEFAULT_CLAIM_LABEL


def _escalation_label(value: Optional[str]) -> str:
    """The explicit investigation hold, with blank declarations refused."""
    if value is None:
        return DEFAULT_ESCALATION_LABEL
    label = value.strip()
    if not label:
        raise ConfigError("routines: escalation_label must not be blank")
    return label


def _label_list(value: Optional[str]) -> Tuple[str, ...]:
    """A comma- or newline-separated label list, in the order it was written."""
    return tuple(item.strip() for item in re.split(r"[,\n]", value or "") if item.strip())


def _catalogue_or_fault(strict: bool):
    """(catalogue, "") or, non-strictly, (None, the refusal) so `doctor` can print it."""
    try:
        return _lanes(), ""
    except ConfigError as exc:
        if strict:
            raise
        return None, str(exc)


def _selectors(
    parser: configparser.ConfigParser, shipped: Mapping[str, Tuple[str, ...]]
) -> Dict[str, Tuple[str, ...]]:
    """Routine -> the provider labels it selects.

    Declared entries REPLACE the shipped map rather than layering over it, unlike
    `[labels.kind]`. A project renaming its vocabulary would otherwise keep the
    English defaults as a shadow selector set, and `fix` would claim both `bug`
    and `defeito` — two routines' worth of issues under one name, with the
    duplicate invisible in the configuration file.
    """
    if not parser.has_section("routines.selectors"):
        return dict(shipped)
    declared = {
        routine.strip(): _label_list(labels)
        for routine, labels in parser.items("routines.selectors")
    }
    return {routine: labels for routine, labels in declared.items() if labels}



def _routine_skills(parser: configparser.ConfigParser) -> Optional[Dict[str, Tuple[str, ...]]]:
    """Routine -> the ordered skills it runs, or None when the project declared none.

    Replaces wholesale like `[routines.selectors]`, not per key like
    `[labels.kind]`: a project that reorders one chain and inherits three others
    cannot see, in its own configuration file, which chains it actually chose.
    That is safe only because `_refuse_selector_without_chain` refuses a routine
    left with a selector and no chain, so the two rules ship together.

    None is a third state, distinct from an empty section: "the project said
    nothing" is what licenses the shipped defaults, and "the project declared
    chains" is what makes it answerable for their skills existing on disk.
    """
    if not parser.has_section("routines.skills"):
        return None
    # Empty chains are KEPT. `plan =` is a project saying "plan runs nothing",
    # which `_refuse_unterminated_chains` refuses by name; dropping the key made
    # it indistinguishable from a routine never mentioned, and left that
    # validator's "is empty" branch unreachable.
    return {
        routine.strip(): _skill_chain(steps)
        for routine, steps in parser.items("routines.skills")
    }


def _skill_chain(value: Optional[str]) -> Tuple[str, ...]:
    """A comma- or newline-separated skill chain, each step normalized to `/name`.

    Both spellings reach here from real configuration files, and normalizing on
    read means the terminal-step check compares one form instead of guessing.
    """
    return tuple("/" + step.lstrip("/") for step in _label_list(value))


def validate_selectors(config) -> None:
    """Refuse a configuration that cannot describe a total, unambiguous selection.

    Three failures, each silent if unchecked and each fatal to the one property
    that makes routines cheap: exactly one routine claims any given issue.
    """
    ranked = list(config.kind_precedence)
    claimed_by = _routines_by_label(config)
    _refuse_unknown_routines(config)
    _refuse_duplicate_ranks(ranked)
    _refuse_contested_labels(claimed_by)
    _refuse_escalation_conflict(config)
    _refuse_divergent_label_sets(ranked, claimed_by)
    _refuse_selector_without_chain(config)
    _refuse_unterminated_chains(config)
    _refuse_absent_chain_skills(config)


def _refuse_escalation_conflict(config) -> None:
    """Keep the hold distinct from every configured routing/status label."""
    conflicts = [config.claim_label, *config.kind_precedence]
    conflicts.extend(label for labels in config.routine_selectors.values() for label in labels)
    conflicts.extend(config.kind_labels)
    conflicts.extend(config.priority_labels)
    conflicts.extend(
        source.split(":", 1)[1]
        for source in config.status_sources.values()
        if source.lower().startswith("label:") and ":" in source
    )
    wanted = config.escalation_label.casefold()
    if any(label.casefold() == wanted for label in conflicts):
        raise ConfigError(
            "routines: escalation_label must be distinct from claim, selector, "
            "kind, priority, and status labels (comparison is case-insensitive)"
        )


def _refuse_unknown_routines(config) -> None:
    """A routine nobody can branch for is a configuration error, not a feature.

    `format_routine_branch` refuses a name outside the contract, so a project that
    invents one gets a clean load, a working `select`, and a crash at spine step 3
    -- after the claim label is already written. Refusing here moves that failure
    to load time, where it names the mistake instead of aborting a live run.
    """
    lanes = _lanes()
    _refuse_producer_keys(config, lanes)
    for section, declared in (
        ("[routines.selectors]", config.routine_selectors),
        ("[routines.skills]", config.routine_skills),
    ):
        unknown = sorted(set(declared) - set(lanes.routines))
        retired = [name for name in unknown if name in RETIRED_ROUTINES]
        if retired:
            raise ConfigError(
                f"routines: {section} declares the retired routine {retired[0]!r} — "
                f"{RETIRED_ROUTINES[retired[0]]}"
            )
        if unknown:
            raise ConfigError(
                f"routines: {section} declares "
                f"{', '.join(repr(name) for name in unknown)}, which the routine contract "
                f"does not define. Known routines: {', '.join(lanes.routines)}. Adding "
                "one is a new lane file in the shipped catalogue, not a configuration key."
            )


def _refuse_producer_keys(config, lanes) -> None:
    """A producer files issues; it neither selects them nor takes a project chain.

    Its chain is shipped with the lane catalogue and read through `lane(name)`,
    which is why `LaneCatalogue.chains` — the domain `[routines.skills]` may
    replace — holds consumers only. Refusing the key here is what makes that
    docstring true rather than hopeful.
    """
    for section, declared, verb in (
        ("[routines.selectors]", config.routine_selectors, "it files issues, it does not select them"),
        ("[routines.skills]", config.routine_skills, "its chain is shipped, not project-configurable"),
    ):
        producers = sorted(set(declared) & set(lanes.producers))
        if producers:
            raise ConfigError(
                f"routines: {section} declares "
                f"{', '.join(repr(name) for name in producers)}, which is a producer "
                f"routine — {verb}. Remove the key."
            )


def _routines_by_label(config) -> Dict[str, List[str]]:
    """Inverts the selector map, keeping every claimant so contests stay visible."""
    claimed_by: Dict[str, List[str]] = {}
    for routine, labels in config.routine_selectors.items():
        for label in labels:
            claimed_by.setdefault(label, []).append(routine)
    return claimed_by


def _refuse_duplicate_ranks(ranked: Sequence[str]) -> None:
    """A label ranked twice has two precedences, and the lower one is unreachable."""
    duplicates = sorted({label for label in ranked if ranked.count(label) > 1})
    if duplicates:
        raise ConfigError(
            f"routines: kind_precedence ranks these labels more than once — {', '.join(duplicates)}"
        )


def _refuse_contested_labels(claimed_by: Mapping[str, List[str]]) -> None:
    """Two routines on one label makes selection depend on dict ordering."""
    contested = sorted(label for label, routines in claimed_by.items() if len(routines) > 1)
    if not contested:
        return
    detail = "; ".join(
        f"{label} -> {', '.join(sorted(claimed_by[label]))}" for label in contested
    )
    raise ConfigError(f"routines: more than one routine selects the same label — {detail}")


def _refuse_selector_without_chain(config) -> None:
    """A routine that selects issues but runs nothing is a silently dead routine.

    This is the rule that makes wholesale replacement of `[routines.skills]` safe.
    A project overriding one chain supplies all of them, and the one it forgets
    would otherwise keep selecting and claiming issues -- writing the claim label
    onto an issue no chain will ever act on.
    """
    orphaned = sorted(set(config.routine_selectors) - set(config.routine_skills))
    if not orphaned:
        return
    raise ConfigError(
        "routines: these routines select issues but have no skill chain — "
        f"{', '.join(orphaned)}. [routines.skills] replaces the shipped map "
        "wholesale rather than merging per key, so a project that declares it "
        "must declare a chain for every routine it selects with."
    )


def _refuse_unterminated_chains(config) -> None:
    """Every chain ends at the review gate, or the routine can ship unreviewed.

    `references/routines.md` marks step 5 non-skippable for every routine without
    exception. Checking only for PRESENCE would accept a chain that runs the gate
    and then three more steps after it, which is the same omission wearing a
    different shape.
    """
    unterminated = sorted(
        routine
        for routine, chain in config.routine_skills.items()
        if not chain or chain[-1] != TERMINAL_ROUTINE_SKILL
    )
    if not unterminated:
        return
    detail = "; ".join(
        f"{routine} ends at {config.routine_skills[routine][-1]}"
        if config.routine_skills[routine]
        else f"{routine} is empty"
        for routine in unterminated
    )
    raise ConfigError(
        f"routines: every skill chain must end at {TERMINAL_ROUTINE_SKILL} — {detail}. "
        "It is the review gate, and a chain that runs it anywhere but last can "
        "still ship work after it."
    )


def _refuse_absent_chain_skills(config) -> None:
    """A declared chain naming a skill nobody installed fails at step 4, mid-run.

    By then the claim label is written and the branch exists, so the routine has
    already taken the issue out of every other routine's reach before discovering
    it cannot do the work. Refusing at load moves that to the one moment where
    the answer is a configuration edit rather than a cleanup.

    Only *declared* chains are checked. A shipped default names skills from this
    template, where tests/test-routine-skills.sh pins their presence; checking it
    here instead would refuse every command in a checkout that installed the
    registry without the rest of the harness.
    """
    if not config.routine_skills_declared:
        return
    # A step refused for its SHAPE is reported separately. Both end the load, but
    # "not installed" sends a reader to check their install for a step that would
    # be refused on any machine, however many skills they add.
    malformed = sorted(
        {
            f"{routine}: {skill!r}"
            for routine, chain in config.routine_skills.items()
            for skill in chain
            if not _skill_name(skill)
        }
    )
    if malformed:
        raise ConfigError(
            "routines: [routines.skills] names chain steps that are not skill "
            f"names — {'; '.join(malformed)}. A step is a directory name such as "
            "`/build`; a path separator or a `..` segment is refused whether or "
            "not it resolves."
        )
    missing = sorted(
        {
            f"{routine}: {skill!r}"
            for routine, chain in config.routine_skills.items()
            for skill in chain
            if not skill_on_disk(config.root, skill)
        }
    )
    if not missing:
        return
    raise ConfigError(
        "routines: [routines.skills] names skills that are not installed — "
        f"{'; '.join(missing)}. Looked in {' and '.join(root.replace(os.sep, '/') for root in SKILL_ROOTS)}."
    )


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


def _refuse_divergent_label_sets(
    ranked: Sequence[str], claimed_by: Mapping[str, List[str]]
) -> None:
    """The chain's domain and the selector union must be the same set.

    When they drift apart, issues fall into the gap: a label nobody ranks can
    never win precedence, and a label nobody selects ranks ahead of labels that
    would have matched.
    """
    unranked = sorted(set(claimed_by) - set(ranked))
    unselected = sorted(set(ranked) - set(claimed_by))
    if not (unranked or unselected):
        return
    parts = []
    if unranked:
        parts.append(f"selected but not ranked: {', '.join(unranked)}")
    if unselected:
        parts.append(f"ranked but selected by no routine: {', '.join(unselected)}")
    raise ConfigError(
        "routines: kind_precedence and [routines.selectors] describe different "
        f"label sets — {'; '.join(parts)}"
    )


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
