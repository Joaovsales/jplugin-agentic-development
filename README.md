# jplugin for agentic development

A reusable, project-agnostic configuration system that enforces **spec-driven, TDD-first development** across all your projects — with persistent memory, specialized agents, and a structured session lifecycle. Works with Claude Code, Codex, Pi, Cursor, and other AI coding tools.

---

## What's Included

| Layer | What it does |
|-------|-------------|
| **AGENTS.md** (managed block) | Core rules: Spec → Plan → TDD workflow, Clean Code, SOLID, quality gate — one file read by Claude Code (through the `@AGENTS.md` line in `CLAUDE.md`), Pi and Codex; `/sync` rewrites only the block |
| **Skills** (`.agents/skills/`) | Cross-harness workflows for planning, building, verification, review, learning, synchronization, and project-specific verification recipes |
| **Agents** (`.claude/agents/`) | 8 specialized subagents for planning, coding, review, debugging, security |
| **Hooks** (`.agents/hooks/`) | Session banner, checkpoint flush and unpushed-commit warning, registered once by the plugin's `hooks/hooks.json` |
| **Learning store** (`tasks/solutions/`) | Typed per-document learnings, grep-first retrieval, written via `/learn` |

Codex uses the same canonical `.agents/` sources through the explicit adapter
`bash scripts/install-codex.sh`; no Codex-specific project rules are required.

## Codex Setup

From the workflow repository, install the shared user-level configuration:

```bash
git clone <this-repo-url> ~/jplugin-agentic-development
cd ~/jplugin-agentic-development
bash scripts/install-codex.sh --preview
bash scripts/install-codex.sh
```

The adapter installs the harness under `~/.agents` — `skills/`, `references/`,
`hooks/`, `git-hooks/` and `agents/` — and, when `~/.pi/agent/` exists, the canonical personas
into Pi's user-scope `~/.pi/agent/agents/`. It converts the same Markdown
agents into `~/.codex/agents/*.toml`, and merges optional lifecycle hooks into
`~/.codex/hooks.json`. The preview reports planned changes without writing.
Named Scout agents get their model and effort from `config/agent-policy.toml`;
the installer also merges a three-child concurrency default into Codex config
while retaining an existing user override. It writes no `~/.codex/AGENTS.md`: the shared rules reach
Codex through the managed block `/sync` writes into each project's `AGENTS.md`
(a block an earlier adapter rendered into `~/.codex/AGENTS.md` is offered for
removal by `install.sh`). Existing personal content is preserved and rerunning
the command is idempotent. Review the hook commands with Codex's `/hooks` command
before enabling them.

If preview identifies an exact older generated agent file, adopt it explicitly
after reviewing the plan. Adoption backs up the old file first; personal or
ambiguous agent files are preserved.

```bash
bash scripts/install-codex.sh --adopt-legacy
python3 scripts/agent-policy explain --harness codex --lane how-explore
python3 scripts/agent-policy doctor --harness codex
```

`explain` shows the policy route for a lane or role. `doctor` inspects effective
Codex routing and reports configuration layers that are unavailable or shadow
managed roles. A global model or reasoning-effort default can cap Ceiling roles, so use named Scout
roles rather than setting one for the entire session.

For a non-default Codex directory, set `CODEX_HOME` before running the script.
For an existing project, run `bash ~/jplugin-agentic-development/scripts/scaffold-project.sh`
from inside the repository: it adds the neutral `project-template/AGENTS.md`
seed and the rest of the scaffold without touching files already present. The
Codex adapter registers no git alias; `git scaffold` and `newproject` come from
`install.sh` (below), which you can run as well.

Update all installed workflow artifacts with:

```bash
cd ~/jplugin-agentic-development
git pull
bash scripts/install-codex.sh
```

---

## Using This as Your Default for Every Project

Run `install.sh` once. It sets up three layers of enforcement: layers 1 and 3 activate automatically for every future project, and layer 2 is the one explicit `git scaffold` step that `newproject` runs for you.

### Step 1 — Clone and install

```bash
git clone <this-repo-url> ~/jplugin-agentic-development
cd ~/jplugin-agentic-development
bash install.sh
```

Then paste the printed `newproject()` function into your `~/.bashrc` or `~/.zshrc`:

```bash
source ~/.bashrc   # or source ~/.zshrc
```

### Step 2 — Start every new project with

```bash
newproject my-app
cd my-app
claude
```

That's it. Claude is fully oriented from the first message.

---

## What `install.sh` Does

### Layer 1 — Global Claude config (`~/.claude/`)

Copies the agents into `~/.claude/agents/`, and registers this checkout as a Claude Code plugin marketplace with the `jplugin` plugin installed at user scope. Claude Code reads all of it for **every session in every project** — no per-project setup needed. Nothing else is written under `~/.claude/`: the shared rules live in the managed block of each project's `AGENTS.md` (written by `/sync`), and the session hook runs from the plugin's `hooks/hooks.json`.

```
~/.claude/
├── agents/            ← all agents available in every project
└── plugins/           ← Claude Code's own records: the jplugin-agentic-development
                         marketplace (this checkout) and the installed jplugin plugin
```

An earlier `install.sh` also wrote `~/.claude/CLAUDE.md`, `~/.claude/hooks/session-start.sh` with a `SessionStart` entry in `~/.claude/settings.json`, and (through the Codex adapter) a managed block in `~/.codex/AGENTS.md`. Nothing reads those copies now — the hook copy fires a second banner beside the plugin's — so the installer lists whichever it finds and deletes them only after you answer `y`. A personal `~/.claude/CLAUDE.md` without the template header is never listed, and `~/.codex/AGENTS.md` itself is never deleted, only its block.

Skills are **not** copied into `~/.claude/skills/` any more: the plugin manifest (`.claude-plugin/plugin.json`) points Claude Code at `.agents/skills/` in the checkout, so every skill is invoked as `/jplugin:<name>` (bare `/<name>` also resolves while no other skill claims the name). If an earlier install left copies in `~/.claude/skills/`, the installer lists them and deletes them only after you answer `y`; anything there the template never shipped is never touched. Without the `claude` CLI on `PATH` the plugin step prints a note and skips.

**Requires Claude Code 2.1.227 or newer** (plugin `skills` paths). **Developing skills in the checkout:** run `claude --plugin-dir <checkout>` — the checkout's own `.claude/settings.json` declares the github marketplace, which replaces the directory registration `install.sh` made, so a plain session loads the cached release, not your edits.

The **SessionStart hook** runs from the plugin (`hooks/hooks.json`) at the start of every Claude Code session. It prints:
- Learning-store counts from `tasks/solutions/` (documents + needs_review)
- Pending and in-progress tasks from `tasks/todo.md`
- Current git branch and uncommitted change count
- One warning line per problem, and nothing when there is none: template drift, an `AGENTS.md` without the managed block in an adopting project, a stale code graph

**Keeping a file of your own under `.agents/`.** List the paths your project owns in `.claude/sync-keep`, one glob per line (`*`, `?`, `**`). `/sync` never deletes a match, and the session banner never names it as a vendored copy. A customised copy of a harness file no longer runs, because the installed skill calls its own sibling: ship the change as a project-owned skill or file under a name the harness does not use (see *Where the Harness Runs From*).

### Layer 2 — Project scaffold (`git scaffold`)

Copies `project-template/` to `~/.agents/project-template/` and registers a global git alias, `git scaffold`, that copies it into the current repository. Git has no post-init hook, so bootstrap is an explicit command rather than a side effect of `git init`. It only ever **adds** files — anything already present is kept byte-for-byte, so it is safe to re-run in any repo:

```
tasks/todo.md            ← task index (rows that belong to no plan)
tasks/plans/<feature>.md ← one plan block per feature
tasks/solutions/         ← typed learning store (schema in its README.md)
tasks/history.md         ← session narrative log
tasks/concepts.md        ← concept glossary (swept once by /memory-maintain, then accreted)
specs/                   ← feature specification directory
AGENTS.md               ← project instructions for every harness (/sync adds the shared block)
CLAUDE.md               ← the single line @AGENTS.md (Claude Code's import)
.gitignore, .gitattributes, .ignore
```

The installer also sets `git config --global init.templateDir ~/.git-templates` so new repositories receive the pre-push hook.

### Layer 3 — `newproject` shell function

```bash
newproject() {
  local name="${1:?Usage: newproject <project-name>}"
  mkdir -p "$name" && cd "$name" || return 1
  git init -q && git scaffold || return 1   # explicit bootstrap: git has no post-init hook
  echo "# $name" > README.md
  git add . && git commit -q -m "chore: init project with coding-agent scaffold" || return 1
}
```

Wraps `git init` plus `git scaffold` (layer 2) and makes an initial commit. One command from zero to a scaffolded project that can be opened with Claude, Codex, Pi, or another supported harness.

### Optional — graphify code graph

`graphify` builds a queryable code graph so the agent can traverse a repo instead of grepping it. It is entirely optional — everything above works without it.

The split matters: **the CLI installs once per machine, the graph is per project and per clone.**

Run `bash install.sh` yourself. It reads `.agents/graphify.pin` and offers
`pipx install --force graphifyy==<PIN>` only with a terminal, no `CI` variable,
and `pipx` available. The default is **N**; otherwise it prints the command.
Agents never install or upgrade graphify.

```bash
# Manual installation, if you prefer to install before running the installer:
GRAPHIFY_PIN="$(cat .agents/graphify.pin)"
pipx install --force "graphifyy==$GRAPHIFY_PIN"

# Inside each project (per clone — none of this is shared):
graphify update .           # build/refresh graphify-out/graph.json
bash /path/to/jplugin-agentic-development/install.sh
```

`install.sh` wires the installed CLI, moves budgeted query rules into `AGENTS.md`,
removes graphify's stock whole-report hook, and installs git refresh hooks. The
CLI remains optional; a missing or broken graph always leaves ordinary search available.

---

## Where the Harness Runs From

Skills, their scripts and references, the lifecycle hooks, the pre-push hook and the
personas run from the **install**, never from the project. Every install has one jplugin
root with the same shape:

```
<jplugin root>/skills/<name>/   SKILL.md, scripts/, references/, templates/
<jplugin root>/references/      finding-model.md, review-dispatch-contract.md, model-routing.md, …
<jplugin root>/hooks/           session-start.sh, pre-compact.sh, session-stop.sh
<jplugin root>/git-hooks/pre-push
<jplugin root>/agents/          the canonical personas
```

| Harness | jplugin root |
|---|---|
| Claude Code | the plugin's `.agents` (`${CLAUDE_PLUGIN_ROOT}/.agents`), personas from its `.claude/agents/` |
| Codex, Pi | `~/.agents`, filled by `scripts/install-codex.sh`; Pi personas in `~/.pi/agent/agents/` |
| this template repository | its own `.agents` |

A skill names its files from the directory it was loaded from — `<this skill>/scripts/x.py`,
`<this skill>/../<other>/…`, `<jplugin root>/references/…` — and the model writes the resolved
absolute path, so the skill text and the scripts it runs always come from one release. A
project keeps only the `AGENTS.md` managed block, the `CLAUDE.md` pointer, `.claude/settings.json`,
its own skills and agents, and its `.claude/sync-keep` entries. A release reaches every project
when the install updates; `/sync` is needed only when the managed block or the settings change.
The pre-push hook reads its scanner from a copy beside it under the hooks directory, which the
session-start hook refreshes when it differs from the install. On Claude Code the
template's `.claude/settings.json` allows `Read(~/.claude/plugins/cache/jplugin-agentic-development/**)`,
so a skill reads its own references without a prompt per file; with `CLAUDE_CONFIG_DIR` set,
add the same rule for `$CLAUDE_CONFIG_DIR/plugins/cache/…` to your user settings.

**One-time migration for a project that vendored the harness.** An earlier `/sync` checked
`.agents/skills/`, `.agents/agents/`, `.agents/references/`, `.agents/hooks/`, `.agents/git-hooks/`
and `.claude/agents/` into the project. Those copies run nowhere now, and Codex loads a vendored
skill beside the installed one. To move off them, once per project:

1. Update the install: `claude plugin update jplugin@jplugin-agentic-development` (Claude Code),
   or `git pull && bash scripts/install-codex.sh` from the template checkout (Codex, Pi).
2. Run `/sync`. It writes the managed block, the pointer and the settings, lists every vendored
   copy whose bytes match a template release, and removes them when you confirm. It keeps the
   project's own skills, any edited copy, and every `.claude/sync-keep` path.
3. Move a change you made to a harness copy into a project-owned skill or file, then delete the
   copy. Until the copies are gone, the session banner prints `📦 VENDORED HARNESS FILES`.
4. Rewrite a project permission rule written for a vendored path, such as
   `Bash(python3 .agents/skills/*)`; the template's settings already allow reading the plugin cache.

The reusable `sync-template.yml` workflow never deletes: its PR writes the three files and names
the vendored copies, and the local `/sync` removes them.

## Keeping It Up to Date

Re-running `install.sh` is safe — it overwrites `~/.claude/` with the latest version:

```bash
cd ~/jplugin-agentic-development
git pull
bash install.sh
```

**Releasing skills to synced projects.** Claude Code pins each project's copy of the plugin
to `version` in `.claude-plugin/plugin.json` and refreshes it only when that value changes, so
every skill change has to reach master with a higher version.
`claude plugin update` compares versions only — measured on Claude Code 2.1.277, a commit
that changes a skill without a bump leaves every install where it was ("already at the latest
version"; specs/plugin-staleness-check.md § Why a bump is required).
`.github/workflows/release-plugin-version.yml` raises the patch number after each push to
master whose payload (the paths `PAYLOAD_PATHS` names in `scripts/release-plugin-version.sh`)
changed since the version was last set, and commits it as `chore(release): plugin <version>`.
A pull request never bumps the version, so open pull requests no longer contend for the next
number; one that wants a minor or major release raises it itself and the workflow leaves it.
The
session-start banner says when an installed copy is behind the template and prints the
commands that bring it current; it never runs them. `/sync` merges the marketplace declaration into the project; Claude Code caches the new
release on the project's next open. A marketplace `ref` is never written — it would have to
be a branch or tag, and the version is the pin.

**Batching project syncs.** From a template clone, compare the template commit your project
last synced with the current candidate before opening a sync PR.

```bash
python3 scripts/sync-impact.py "$LAST_SYNCED_TEMPLATE_SHA" origin/master
```

`project_sync` lists the files the next `/sync` writes: the managed block, the pointer and the
settings. Several version bumps can be reviewed together and synced in one PR when the project
can wait safely. Keep the full target SHA from the report in the PR for reproducibility.
`plugin_only` shows the manifest, the plugin's hook registration and every harness file under
`.agents/` and `.claude/agents/`: those reach the project with a plugin update, not a sync.
`other` shows changes outside these two surfaces. An empty `project_sync` means the two
template revisions have no changed project sync paths. Project-local overrides and drift
still need the `/sync` preview. Keep app CI decisions in the project, where the app's
dependencies on synced files can be checked.

The repository was renamed from its original slug. A clone made before the rename still
works through GitHub's redirect, but point it at the current name once so the redirect is
not load-bearing:

```bash
git remote set-url origin https://github.com/Joaovsales/jplugin-agentic-development.git
```

If you pasted `newproject` into your shell rc before `git scaffold` existed, replace it with the function the installer prints: the old one relied on a post-init hook git never runs, so it committed unscaffolded repos.

---

## Adding to an Existing Project

No need to use `newproject`. From inside the repository:

```bash
git scaffold
```

It adds every missing scaffold file and leaves existing ones untouched, so a project that already has its own `AGENTS.md` or `.gitignore` keeps them. Nothing is overwritten; to replace a file deliberately, delete it first and run `git scaffold` again.

Then edit `AGENTS.md` to fill in your project's stack and test commands, and run
`/sync` once to add the shared rules block.

---

## Session Workflow

```
Feature Request
    │
    ▼
/brainstorm ──► explore options → multi-option proposals → design approval
    │
    ▼
/plan ──► interviews you → writes spec → /slice → § Build Order + plan block + visual plan → build prompt
    │
    ▼  (fresh session started with the build prompt)
/build ──► pre-flight files the slices → ready set → TDD (sub-agents for parallel slices) → handovers → quality-gate → spec validation
    │
    ▼  (all tasks done)
/security-scan ──► audit changed files for OWASP issues
    │
    ▼
/wrap-up-session ──► sync learnings → reconcile specs → quality receipt → full suite → push → closure loop
```

---

## Skill Interdependency

```mermaid
flowchart TD
    A[Feature Request] --> B["/brainstorm\nDivergent design exploration"]
    B --> C["/plan\nSpec + task breakdown"]
    C --> D["/build\nAutonomous TDD orchestrator"]
    D --> E["/security-scan\nOWASP audit"]
    E --> F["/wrap-up-session\nReceipt, test, push"]

    %% Skills called by /build
    D -->|"after each task"| D2["code-reviewer\nSpec compliance + quality"]
    D -->|"on failure"| D3["/debug\nRoot cause analysis"]
    D -->|"after all tasks"| D4["/quality-gate\nOne fresh reviewer, five lenses"]
    D -->|"before claims"| D5["/verify-evidence\nEvidence-based verification"]

    %% Skills called by /debug
    D3 -->|"uses"| D5

    %% Skills called by /wrap-up-session
    F -->|"Bookkeeping"| F1["/learn\nPersist patterns to memory"]
    F -->|"Reconcile"| D5
    F -->|"Gate"| F2["quality receipt\nreused, or /quality-gate re-entered once"]
    F -->|"Ship"| F3["PR, CI watch, worktree integration"]

    %% Standalone skills
    G["/checkpoint\nSnapshot for handoff"]
    H["/receive-review\nProcess review feedback"]
    I["/writing-skills\nAuthor new skills"]
    J["/sync\nPull from template repo"]
    K["/start-qa\nManual QA launch"]
    L["/folder-context-optimization\nCleanup unused files"]

    style A fill:#f9f,stroke:#333
    style D fill:#4CAF50,stroke:#333,color:#fff
    style F fill:#2196F3,stroke:#333,color:#fff
    style D5 fill:#FF9800,stroke:#333,color:#fff
```

**Core workflow** (top row): brainstorm → plan → build → security-scan → wrap-up-session

**Alternate entry**: `/system-design-planning` replaces brainstorm → plan when the change crosses a component boundary, changes a persisted data model, or changes an external contract

**Internal calls**: /build implements slices itself and delegates disjoint slices to parallel sub-agents, checks each slice against its acceptance criteria, fixes a failure itself or through a `builder` with the `debug` work type (a fix that fails twice escalates once or asks), /quality-gate after all tasks, and /verify-evidence before any completion claims.

Project verification maps use a two-speed update path. `/build` and
`/wrap-up-session` invoke `/maintain-verification-skill --scope changed` before
E2E checks for user-facing session changes. Invoke
`/maintain-verification-skill` without that option for a full audit of every
mapped feature.

**Standalone skills** (bottom): Can be invoked independently at any time.

---

## Skills

Invoke with `/skill-name` in any session (Claude Code: `/jplugin:<name>`; bare `/<name>` also resolves while no other skill claims it). The table is generated from each skill's `SKILL.md` frontmatter by `python3 scripts/render-skills-table.py` — edit the `description` there, never a row; a blank *Harness* cell means every harness:

<!-- skills-table:begin -->
| Skill | What It Does | Harness |
|-------|-------------|---------|
| `/auto-push` | Semi-autonomous pipeline. User describes an idea; agent runs /plan and PAUSES for explicit approval. After approval, /build and /wrap-up-session run autonomously through commit and push. |  |
| `/brainstorm` | Explore a feature idea through divergent design thinking before committing to a spec. Use before /plan for non-trivial features requiring design decisions. |  |
| `/build` | Execute the task plan in tasks/plans/<feature>.md autonomously using TDD, building slices in this session and delegating only disjoint parallel slices or work that would crowd its context. Use in the session the build prompt starts. |  |
| `/checkpoint` | Snapshot current session progress to tasks/checkpoint.md for handoff or pause. |  |
| `/create-verification-skill` | Generate a project-local verification skill that drives the real app through its user surface. Use when a repository has no grounded way to prove UI, CLI, desktop, API, mobile, or library behavior. |  |
| `/debug` | Systematically investigate, diagnose, and fix bugs using root cause analysis. Use when debugging errors, test failures, runtime issues, or when the user reports a bug. Integrates with the typed learning store (tasks/solutions/). |  |
| `/design-stack` | Set up, update, and browse the shared UI design sources used by jplugin. Installs Taste, Impeccable, design references, img2threejs and HyperFrames once in user scope. |  |
| `/diagram` | Draw a checked, explorable standalone HTML diagram of a system, flow, schema or history through the installed Archify tool — architecture, workflow, sequence, dataflow, lifecycle, ERD, class, tree, timeline or waterfall. Use whenever the user wants a picture of how something is built or runs: 'draw the architecture', 'visualize the flow', 'map the module tree', 'diagram the request path', 'sketch the steps of this script', 'show me how X fits together', or 'archify this' — including when a step-by-step flow or a browser-openable picture is asked for and no diagram type is named. Always this skill, never ASCII, Mermaid or a hand-written SVG in chat. A diagram of a real codebase cites source at the pinned HEAD; `--refresh <path>` re-authors a committed one. Not for narrative pages, reports or slides (html-presentation), rendered plans (visual-plan) or branch recaps (visual-recap). |  |
| `/eval` | Blinded A/B evaluation of a skill, prompt, or workflow change before promoting it. Candidates run in sanitized worktrees on organic prompts and never learn they are being measured; grading comes from session transcripts, not self-report. Three runnable modes: triggerability (does the harness route to this skill at all), variant lift (does variant A beat variant B) and behavioural lift with cost (does a gate or hook change what the main loop reads, and what did it cost). Use before merging a skill edit, when a skill seems never to fire, or when deciding whether a rewrite actually helped. Triggers on: 'does this skill even fire', 'A/B this prompt', 'did the rewrite improve anything', 'evaluate my skills', 'run an eval'. |  |
| `/find-implicit-state-machines` | Find the implicit state machines in a codebase — status/mode/phase variables, boolean flags, guard chains, lock and marker files, handlers and async chains that move shared state with no declared machine — then document each one (states, transitions, entry, exits, tests, confidence), flag hidden transitions the code allows but nobody intended and machines with thin transition coverage, and write .jplugin/state-machines/findings.json. Read-only. Can bridge a found machine to a TLA+ skeleton for /statechart. Triggers on: 'find implicit state machines', 'what states can this get into', 'hidden transitions', 'unexpected state paths', 'map the state machines'. |  |
| `/folder-context-optimization` | Sweep a folder to identify legacy/unused files, propose archival, and update docs. Use when a directory feels bloated or disorganized. |  |
| `/go` | Natural-language front door for interactive work. Give it a goal in plain words — a question about the code, a defect, a rename, a slowness, an open PR to drive green, or a feature — and it picks one lane from the shared lane catalogue, prints a [ROUTE] line, records the lane's steps in tasks/todo.md, and runs the existing skills that lane names. Use when starting any interactive task and the right slash command is not obvious. Triggers on: 'how does X work', 'this is broken', 'rename/extract/dedupe', 'this is slow', 'get PR #N green', 'add support for'. |  |
| `/grill-me` | A relentless interview to sharpen a plan, decision, or idea, typed by the user and never started by the agent. Use when the user says 'grill me' about something. |  |
| `/grilling` | Interview the user relentlessly about a plan, decision, or idea until a shared understanding is reached, working the design tree in frontier rounds with a recommended answer on every question. Use when the user wants to stress-test their thinking, uses any 'grill' phrasing, or when another skill needs the decisions behind a piece of work settled before it acts. |  |
| `/how` | Use for \"how does X work\", code walkthroughs before changing something, and placement / ownership / layering questions (\"where should this live\", \"which package owns this\", \"is this the right layer\"). Explains subsystem architecture, runtime flow, onboarding mental models. Use why for motivation. |  |
| `/html-presentation` | Generate a polished, self-contained HTML presentation (report or slide-deck) from structured content. Use when another skill or the user needs to publish a session review, design audit, project summary, or any narrative as a beautiful HTML document with strong visual and information-design quality. Triggers on: 'make an html presentation', 'generate a report', 'turn this into slides', or invocation by another skill (e.g. software-design-expert-learn). |  |
| `/learn` | Extract durable learnings from the current session and persist them as typed documents in tasks/solutions/. |  |
| `/maintain-verification-skill` | Reconcile a project verification skill after changed user behavior or run a full source-and-live feature audit. Use after user-facing changes or when auditing a verify-app feature map. |  |
| `/make-it-simpler` | One behavior-preserving simplification a day, sized to one review and shipped as a pull request. Ranks the tree with scripts/signals.py (a rule stated in many files, citations that no longer resolve, always-loaded prose over budget, docs contradicting their scripts, prose a test already enforces, orphaned references, oversized scripts), deep-reviews the top candidates, classifies each minor or significant, then grills the operator on one pick (interactive) or files and builds within a three-slice cap (--unattended, the simplify routine). Use when a skill, doc or script has grown bulky, one rule lives in several files, or the harness wants its daily trim. Triggers on: 'make it simpler', 'simplify this', 'one home per rule', 'this is too long', 'trim'. |  |
| `/memory-maintain` | Sweep the typed learning store (tasks/solutions/) — resolve needs_review documents, merge duplicates, prune stale or contradicted entries and cautions whose reason no longer holds. Invoked at every session start and wrap-up; self-gates on session count. |  |
| `/perf` | Performance work in two modes, with numbers that survive noise. Audit (proactive) inventories an app's critical paths, measures each as N runs with min/median/spread, estimates how fast each should be, reviews the hot paths for wasted work (N+1 queries, awaits in loops, await waterfalls), and writes a ranked report that files one task per finding. Debug (reactive) measures one slow path's baseline and expected number before /debug and /build, then proves the after from the same command — a change inside the noise is not an improvement. Use from the perf lane, or directly. Triggers on: 'audit the performance of', 'how fast is this app', 'performance audit', 'this is slow', 'takes N seconds', 'latency'. |  |
| `/plan` | Interview user, write a feature spec, slice it into session-sized build steps, and end with a build prompt for a fresh session. Use for any non-trivial feature before coding. |  |
| `/prd` | Interview the user about a greenfield project, produce a structured PRD, ordered backlog, and agent context file. Use as the entry point for new projects. |  |
| `/quality-gate` | The post-build review gate: run when all tasks in tasks/todo.md are done, before wrap-up or commit. One fresh-context reviewer reads five lenses — structure, deslop, security and load, APOSD design, test adequacy — and emits four-axis findings (severity, confidence, autofix_class, owner) with one line per lens; disputed findings go to a tie-break; then the affected tests and a quality receipt bound to the diff. Triggers on: 'review before I call it done', 'thorough review of what I just built', 'I finished the tasks, check the code', 'run the quality gate', 'post-build review'. |  |
| `/receive-review` | Process incoming code review feedback with technical rigor. Use when receiving review comments on PRs, from users, or from automated review tools. |  |
| `/refresh` | Context reset for a session running out of room: snapshot working state to disk, then continue the work in a fresh context rebuilt from that snapshot. Distinct from /checkpoint, which saves progress and stops — reach for /refresh when the work continues but the context must be recycled. Triggers on: 'this conversation is getting too long', 'you are losing track', 'start clean and keep going', 'context is full', 'reset and continue', or when a /build fix has failed twice and is about to escalate. |  |
| `/security-scan` | OWASP-focused security audit scoped to the files changed in this session, worked through an explicit per-category checklist (input validation, authn/authz, secrets, crypto, dependencies, error handling). Use before committing or deploying changed code. Triggers on: 'security scan', 'check for vulnerabilities', 'any security issues in what I changed', 'is this safe to ship', 'OWASP audit'. |  |
| `/setup-deployment` | One-time interactive bootstrap for deployment verification. Scans the project for deployment signal files, asks the user to confirm detected services and project IDs, and writes the routing table into AGENTS.md below the managed block. | claude |
| `/slice` | Break a spec's acceptance criteria and implementation paths into session-sized slices — a Build Order table, a plan file in tasks/plans/, the rendered visual plan page and a build prompt — and the one dry-run that mints the feature row's id. Use after a spec carries § Decisions and § Acceptance Criteria, or to refresh the Build Order and plan block after the spec changes. |  |
| `/software-design-expert-learn` | End-of-session code review and design tutorial based on 'A Philosophy of Software Design' by John Ousterhout. Use when the user wants to review all code written in the current session, understand design trade-offs, learn software design principles, or improve code review skills. Triggers on: 'review my code', 'explain the design', 'why did we do it this way', 'session review', 'code critique', 'design critique', or explicit /skill:software-design-expert-learn invocation. |  |
| `/software-design-expert-review` | Run a focused APOSD design review on recently changed files. Scans for the 10 red flags from 'A Philosophy of Software Design' plus Error Design (R11), emits four-axis findings (severity, confidence, autofix_class, owner), and produces a GO / HOLD / STOP verdict. A standalone design review; /quality-gate's design lens holds the same red-flag catalogue. |  |
| `/spec-review` | Review a spec with one reviewer that never saw the planning conversation, answer every finding, and turn what still blocks into open decisions. Use after a spec is written and sliced, or on any spec by path. |  |
| `/start-qa` | Discover project config, restart app, and launch browser for manual QA testing. |  |
| `/sweep` | Producer routine engine — verify the codebase through one lens (janitor for bugs, architect for design, workflow for agent workflow efficiency) and file every proven finding as a registry task with a reproduction and a proposed fix. Use unattended from the janitor, architect and workflow routines, or by hand for a weekly audit. |  |
| `/sync` | Write the jplugin managed block, CLAUDE.md pointer and plugin settings into a project, and remove its vendored copies of the harness files. |  |
| `/system-design-planning` | Turn an issue or a feature idea into an upstream architecture review — system design, component contracts, data models, constraints, and a dependency-ordered build plan — rendered as a self-contained HTML document, then ends with a build prompt for a fresh session. Nothing is filed and nothing is built in this session; the reviewer approves by starting the build session with that prompt. Use instead of /brainstorm + /plan when the change crosses a component boundary, adds or changes a persisted data model, or introduces or changes an external contract. |  |
| `/task-registry` | Resolve one task against an external tracker (GitHub Issues) or a local Markdown store. Use when reading a task's full record, recording discovered work as a task, checking which tracker is configured, or selecting and claiming the next issue for a routine. |  |
| `/tdd` | Red-green-refactor for a list of acceptance criteria or a bug's expected behaviour, with Prove-It for bugs (reproduce with a failing test first). Called by /build for each slice and by /debug for its fix step; use directly when asked to do TDD or to write the test first. |  |
| `/tidy` | Harness hygiene sweep for a jplugin-agentic-development repository — the template, its mirror, and any project that vendored the harness through /sync. Nine checks over the surfaces that duplicate by design (skills tables, retired skills, installed copies under ~/.claude and ~/.agents, backticked paths, worktrees, stray files, the task registers, the code graph). Mechanical drift is fixed and committed one concern per commit, machine-side remedies are printed as commands and never run, larger drift is filed through /task-registry. Use by hand after a retirement or rename, or from a scheduled routine; --report sweeps without writing anything. |  |
| `/verify-deployment` | Wait for post-push deployment builds to resolve, fetch logs on failure, and loop a builder fix cycle up to 3 iterations before escalating. Service-agnostic — driven by runbook files in .claude/deployments/. | claude |
| `/verify-evidence` | Enforce evidence-based verification before any completion claims. Supports --scope deployment and --scope e2e. Use before committing, creating PRs, marking tasks done, or claiming success. |  |
| `/verify-task-registry` | Verify this repository's task-registry CLI through isolated local task creation, reading, and routine selection with retained PTY evidence. |  |
| `/visual-plan` | Render an existing text spec into a self-contained HTML visual plan — typed cards for decisions, criteria, risks, open questions and slices, real diagrams, a blockers panel, the build prompt and a review export — for approval before implementation. Use after /plan has already written specs/<feature>.md. |  |
| `/visual-recap` | Turn a completed branch's git diff into a self-contained HTML visual recap — narrative, file-tree, and annotated key changes. Use after implementation to produce a richer review artifact than a plain diff. |  |
| `/why` | Use for 'why does X work this way', 'why we picked Y', design rationale, regressions, postmortems, or data-backed thresholds. Returns a cited read on decisions and tradeoffs. Use how for runtime behavior. |  |
| `/wrap-up-session` | Close the session — learnings, spec reconciliation, the quality-receipt check, the full suite, then a clean commit, push and pull request. Use at the end of any coding session. |  |
| `/writing-skills` | Author new skills with proper structure, iron laws, and reference docs. Use when creating or improving skills for the workflow. |  |
| `/yolo` | Fully autonomous loop. User describes an idea; the agent runs /plan, /build, and /wrap-up-session in a Ralph-style loop until the backlog is empty or a circuit breaker trips. No user prompts between phases. |  |
<!-- skills-table:end -->

---

## Philosophy

This workflow is built on patterns that prevent common AI agent failure modes:

**Iron Laws** — Non-negotiable rules that the agent cannot rationalize away. Each critical skill has one:
- TDD: "No production code without a failing test first"
- Debug: "No fixes without root cause investigation first"
- Verify: "No completion claims without fresh verification evidence"

**Rationalization Tables** — Pre-addressed excuses. When the agent thinks "just this once" or "I'll test after", the skill already contains the rebuttal.

**Two-Stage Review** — Every task in `/build` passes through spec compliance review AND code quality review before proceeding.

**Evidence Over Claims** — The `/verify-evidence` skill bans phrases like "should work" or "looks correct". Only actual command output counts.

**Memory Across Sessions** — the typed learning store (`tasks/solutions/`) persists one document per learning with grep-first retrieval, so the agent doesn't repeat mistakes or bulk-load stale context. Old-format projects convert with the template repo's `scripts/migrate-learning-store.py`.

---

## Agents

Claude delegates to these automatically (or you can invoke them via the Agent tool):

| Agent | Best For |
|-------|---------|
| `planner` | Spec writing, task breakdown, architecture decisions |
| `builder` | Implementing or fixing a delegated slice, or diagnosing a failure — backend, frontend, debug or diagnose, named in the brief |
| `frontend-design-validator` | Verify UI matches design references |
| `code-reviewer` | Post-implementation quality review (the `/quality-gate` reviewer) |
| `security-reviewer` | OWASP checks, auth flows, injection vectors |
| `critic` | Adversarial quality gate for plans, code, specs |
| `context-document-optimizer` | Compress large docs for token efficiency |
| `software-design-expert-review` | Read-only APOSD design audit — depth, leakage, error design |
| `test-engineer` | Read-only review of test adequacy against the spec's acceptance criteria and interface (Review job) |

---

## Hooks

| Hook | Trigger | What It Does |
|------|---------|-------------|
| `session-start.sh` | Session start (the plugin's `hooks/hooks.json`) | Prints learning-store counts, active tasks and the git line, plus one warning line per problem: template drift, a missing managed block, a stale code graph |

---

## Directory Structure

```
.
├── install.sh                       ← Run once to set up global Claude config
├── AGENTS.md                        ← Core rules in the managed block; project rules below it
├── CLAUDE.md                        ← @AGENTS.md
├── project-template/                ← Scaffold copied into new projects
│   ├── AGENTS.md                    ← Project instructions seed (no block — /sync adds it)
│   ├── CLAUDE.md                    ← @AGENTS.md
│   └── tasks/
│       ├── todo.md
│       ├── history.md
│       ├── concepts.md
│       └── solutions/
├── .agents/
│   ├── hooks/                       ← lifecycle hook scripts (session-start, pre-compact, session-stop)
│   └── skills/                      ← canonical skills, each with SKILL.md + optional reference docs
├── hooks/
│   └── hooks.json                   ← registers SessionStart, PreCompact and Stop against .agents/hooks/
├── .claude-plugin/
│   ├── plugin.json                  ← the jplugin manifest (skills: ./.agents/skills)
│   └── marketplace.json             ← the marketplace entry Claude Code installs from
├── .claude/
│   ├── AGENTS.md                    ← Agent reference documentation
│   ├── settings.json                ← plugin declaration (no env, no hooks — see hooks/hooks.json)
│   └── agents/                      ← 8 specialized subagents
├── mods/
│   ├── factory-board/               ← Claude Code mod: Kanban pane of the session's sub-agents (see its README)
│   └── session-viz/                 ← Claude Code mod: the Session pane — phase, plan, agents, gates (install id session-viz@jplugin-agentic-development)
├── tasks/
│   ├── todo.md                      ← Task index (rows that belong to no plan)
│   ├── plans/                       ← One plan file per feature (`/slice`)
│   ├── history.md                   ← Session narrative log
│   ├── concepts.md                  ← Concept glossary (project vocabulary)
│   └── solutions/                   ← Typed learning store (written via /learn)
└── specs/                           ← Feature specifications
```

---

## Known Issues

### Raw SessionStart JSON printed into the transcript (upstream — not fixable here)

The **claude-mem** plugin (marketplace `thedotmack`) registers more than one `SessionStart` hook. Their stdout lands on a single stream and gets concatenated, so Claude Code receives two JSON objects back to back:

```
{"continue":true,"suppressOutput":true,"status":"ready"}{"continue":true,"suppressOutput":true}
```

That is not a single valid JSON object, so it can't be parsed as a hook response — Claude Code prints it into the transcript as raw text instead of suppressing it.

Effect is cosmetic noise only. Nothing in this repo emits it, and no change here can suppress it; the fix belongs in claude-mem upstream. Don't go hunting for it in `.agents/hooks/`.

---

## Sources

- [shanraisshan/claude-code-best-practice](https://github.com/shanraisshan/claude-code-best-practice) — Command/agent/skill architecture
- [affaan-m/everything-claude-code](https://github.com/affaan-m/everything-claude-code) — Memory system, hook lifecycle, continuous learning
- [obra/superpowers](https://github.com/obra/superpowers) — Iron laws, verification patterns, brainstorming workflow, systematic debugging
- [cursor/plugins — pstack](https://github.com/cursor/plugins/tree/8b41f6814e682e6c9614ab8537724a0dc72bdc3a/pstack) — Lauren Tan's MIT-licensed verification-skill creator, maintainer, feature-map pattern, and blinded eval playbook, plus the `how` / `why` codebase-explanation and design-rationale skills (all adapted from revision `8b41f6814e682e6c9614ab8537724a0dc72bdc3a`); see `THIRD_PARTY_NOTICES.md`
- [mattpocock/skills](https://github.com/mattpocock/skills/tree/5bcbabacf49c8158152a05ce361e0b5b846dd888) — Matt Pocock's MIT-licensed `grilling` interview primitive, `grill-me` front door and domain-modeling discipline (adapted from revision `5bcbabacf49c8158152a05ce361e0b5b846dd888`; see `THIRD_PARTY_NOTICES.md`)
- [tt-a1i/archify](https://github.com/tt-a1i/archify/tree/v3.2.0) — MIT-licensed diagram tool behind `/diagram`, installed in user scope at tag `v3.2.0` (commit `208acba8d412335185b2056fedf54b3405df43fb`), never vendored; see `THIRD_PARTY_NOTICES.md`
