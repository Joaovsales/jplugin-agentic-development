---
name: verify-evidence
description: Enforce evidence-based verification before any completion claims. Supports --scope deployment and --scope e2e. Use before committing, creating PRs, marking tasks done, or claiming success.
argument-hint: "[--scope deployment|e2e]"
harness: universal
---

# /verify-evidence — Verification Before Completion

## Overview

Claiming work is complete without verification is dishonesty, not efficiency. Every claim of success must be backed by fresh, direct evidence obtained in the same message as the claim. Memory of a previous run is not evidence. Confidence is not evidence. Only output from a command you just ran is evidence.

## Evidence before claims

Back every completion claim with fresh verification evidence: a claim resting on memory, an earlier run or
a sub-agent's word is the commonest false "done", and the reader cannot tell it from a checked one.

---

## Default Mode (no flag)

A completion claim is made only after the command that proves it has run in full, in this session, and its whole
output has been read. The claim carries that evidence — the command, its exit code, the counts, an output excerpt.
When the output does not confirm the claim, state the actual status with the same evidence instead: a partial
run, a skimmed log or an earlier result proves nothing about the current tree.

When a test command runs through `cached-suite.sh`, wait for it once
(`<this skill>/../../references/waiting.md`). Exit 3 with its refusal line means no test ran.

**Not checked is never clean.** A check that did not run — no command to run, a
suite lock refusal, a missing tool, a review that could not be dispatched — is reported as
`not checked: <check> — <reason>`: never as a pass, never omitted. A skip carries its reason.

### Common Failures

| Claim | Requires | Not Sufficient |
|-------|----------|----------------|
| Tests pass | Full test suite with 0 failures and exit code 0 | Partial suite run, running only the new test |
| Linter clean | Linter on all changed files with 0 errors | Assuming no lint errors |
| Build succeeds | Build command exits 0 with no errors | Previous build succeeded |
| Bug fixed | Reproduction test passes AND full suite green | Reading the fix and concluding it's correct |
| Requirements met | Each AC mapped to passing test or demonstrated behavior | Reviewing the spec and believing it matches |

### Signs a claim is not yet verified

- Using "should", "probably", "seems to", "likely", or "appears to" in a completion statement
- Expressing satisfaction before verification ("Great!", "Perfect!", "Done!")
- About to commit or push without a fresh test run in the same message
- Trusting an agent's success report without independently running verification commands
- Relying on partial verification

---

## `--scope deployment`

Wait for post-push deployment builds to resolve. On failure, fetch logs, fix, push, and loop. Maximum 3 fix iterations per service before escalation.

This scope is **service-agnostic** — all service-specific behavior comes from runbook files in `tasks/deployments/<service>.md`.

### Pre-Flight

1. Run `git status --porcelain`. If any output: STOP — uncommitted changes must be resolved first.
2. Locate the routing table: look for `^## Deployment Targets[[:space:]]*$` in `AGENTS.md`; no match there, look in `.claude/project.md` and, on a match, print `Deployment Targets found in .claude/project.md — /sync will move them to AGENTS.md` (Claude Code only). `CLAUDE.md` is the `@AGENTS.md` pointer and is not searched.
3. Resolve: `git rev-parse HEAD` (current SHA), `git rev-parse --abbrev-ref HEAD` (branch), confirm remote exists.
4. Filter: keep only target rows whose `Triggers on branch` matches the current branch. If empty: skip silently.

### Per-Target Verification

For each applicable target:

**A. Load and validate the runbook** from `tasks/deployments/<service>.md`. Required fields: `name`, `display_name`, `detect_files`, `status_source`, `auth_check_command`, `dashboard_url_template`, `default_timeout_minutes`.

**B. Auth check**: run `auth_check_command`. If non-zero: mark `AUTH_FAILED`, move to next target.

**C. Wait for build status** once, as `<this skill>/../../references/waiting.md` says:
- `github-checks` path: a blocking wait — `<this skill>/../wrap-up-session/scripts/gh_pr.py checks <n> --watch`, or the commit's checks filtered by `check_contexts`; all must succeed
- `cli` path: run `cli_status_command`, parse `state` or `status` field, at growing intervals until the runbook's timeout
- A transient error is retried there and does not consume a fix iteration.

**D. Fix loop** (max 3 iterations on failure):
1. Fetch logs (via `log_fetch_command` or `details_url`)
2. Match `common_failure_patterns` hints
3. Diagnose and apply fix in main context
4. Commit fix as NEW commit: `fix(deploy): <summary> [deploy-retry N/3]`
5. Push and restart poll

**E. Escalation**: after 3 failed iterations, write `tasks/deploy-report.md` and mark `FAILED_MAX_ITERATIONS`.

### Outcomes

| State | Action |
|-------|--------|
| `ALL_GREEN` | Proceed, record attempt counts |
| `AUTH_FAILED` | STOP — report which auth check failed |
| `TIMEOUT` | STOP — report dashboard URL, ask user |
| `CANCELLED` | STOP — ask user whether to proceed |
| `FAILED_MAX_ITERATIONS` | STOP — point to `tasks/deploy-report.md` |
| `SKIPPED` | Proceed |

---

## `--scope e2e`

Force end-to-end browser validation of user-facing acceptance criteria.

Unit tests prove functions work. E2E walkthroughs prove features work.

### Pre-Flight

1. Read the active spec from `specs/` and extract **user-facing ACs**
2. Classify every AC before selecting a driver or backend
3. Resolve a project-local verification skill, then resolve its compatible
   driver or the generic browser backend (below)
4. Launch and diagnose the app using the selected local recipe, or `/start-qa`
   when using the generic fallback
5. Load authentication state as a real user would — cookie-based session, not injected tokens

### Project-local verification skill resolution

Discover `verify-*` entries in the project's `.agents/skills/` and `.claude/skills/`
trees. A name present in both is one skill, read from `.agents/skills/`: the
`.claude/skills/` entry is a copy left from before the plugin.

- With **exactly one project-local `verify-<app>` skill**, read it and use its
  grounded Launch, Doctor, Drive, Evidence, Cleanup, and Helpers contract. Its
  declared surface and capability ceiling must satisfy the classified AC. A
  local recipe selects *how* to drive the app; it never relaxes the classifier.
- With **more than one project-local `verify-<app>` skill**, use the one an
  `> Owner:` line in the active plan names. With none, STOP and ask which
  application is in scope. List the candidates and do not choose one. Write
  the answer as an `> Owner:` line (`<this skill>/../../references/asking-the-person.md`).
- With **no project-local `verify-<app>` skill**, recommend
  `/create-verification-skill`, then continue through the unchanged generic
  backend resolution below. This is a recommendation only: never create or
  launch it automatically.

If the selected local skill's capability ceiling is below an AC's tier, use a
compatible higher-fidelity backend when the recipe permits it; otherwise record
`BLOCKED`. A DOM-only local driver cannot pass a VISUAL AC.

For a non-browser surface, follow the local skill's Drive contract without
requiring a browser backend. For a browser surface, resolve the recipe's compatible
driver first. When there is no local skill, use the generic order below exactly
as before.

### Backend resolution

Ordered; first available wins.

| Order | Backend | Detected by | Fidelity | Screenshot | Eligible ACs |
|-------|---------|-------------|----------|------------|--------------|
| 1 | Playwright CLI | `command -v playwright-cli` | full | file | all |
| 2 | Chrome MCP | its MCP tools exposed in the session | full | session id | DOM-FUNCTIONAL only |
| 3 | Lightpanda MCP | its MCP tools exposed in the session | DOM only | none | DOM-FUNCTIONAL only |
| 4 | none | — | — | — | STOP |

The Playwright CLI is a shell command, not an MCP server, so every harness —
Claude Code, Codex, Pi — drives it the same way with no registration; never
substitute `@playwright/mcp`. It goes first because it is the only backend whose
screenshot is a file, and a VISUAL PASS needs its PNG on disk. A missing
backend is never an error — fall through. The runbooks, including each
capability ceiling, are `<this skill>/../../references/browsers/playwright-cli.md` and
`<this skill>/../../references/browsers/lightpanda.md`.

### AC classification

Classify each user-facing AC **before** walking it. The tier decides which
backends may run it.

**VISUAL** — needs a full-fidelity backend. The AC references appearance, layout,
alignment, spacing, colour, theme, dark mode, responsiveness or breakpoints;
"looks like" or "renders correctly"; screenshots or visual regression; canvas,
charts, maps or drawn output; hover, animation, transition or drag-and-drop;
print/PDF output; or realtime behaviour depending on WebSockets, Web Workers,
Service Workers or WebRTC.

**DOM-FUNCTIONAL** — lightpanda-eligible. The AC is satisfied by asserting
navigation and URL state, redirects and HTTP status, form fill/submit and
validation messages as text, authentication through the real login flow,
presence/absence/text of elements, or absence of console errors.

> **Fail closed: when classification is uncertain, the AC is VISUAL.**
> Uncertainty resolves toward the stricter tier, never the permissive one. A page
> with broken layout still exposes a correct DOM, so guessing DOM-FUNCTIONAL
> converts a missing check into a green one — the single failure this tier
> system exists to prevent.

### Outcome matrix

| Backend available | AC tier | Result |
|---|---|---|
| Playwright CLI | any | walk through normally |
| Chrome MCP only | DOM-FUNCTIONAL | walk through normally |
| Chrome MCP only | VISUAL | `BLOCKED` — **never** `PASS` |
| lightpanda only | DOM-FUNCTIONAL | walk through, log as DOM-tier |
| lightpanda only | VISUAL | `BLOCKED` — **never** `PASS` |
| none | any | STOP |

A `BLOCKED` AC has not failed — it was never attempted — so it does not halt the
walkthrough, and the remaining DOM-functional ACs still execute. But any run
containing a `BLOCKED` AC reports **non-success** to its caller (`/build` Phase 4,
`/wrap-up-session` § *E2E coverage*). Partial coverage is reported as partial coverage.

### Walkthrough Protocol

For a changed browser UI, require a committed executable
`tests/visual/<feature>.sh` or a committed equivalent project suite grounded
in the project verification skill. Run it locally through
`scripts/visual_check.py`'s `run_visual_check(project, feature,
changed_states, output)` contract. The script launches the real app, drives
every changed route/state through Playwright CLI, checks interactions and
console errors, captures desktop and mobile PNGs after reaching each state,
and writes `manifest.json` in `JPLUGIN_UI_OUTPUT`. The manifest's `states`
map gives each state `desktop`, `mobile`, `interactions: true` and
`console_errors: []`. The validator checks all changed states and complete
PNG captures at desktop (≥768 px) and mobile (240–600 px) widths. Keep the
local run output for review.
Missing CLI/Chromium, app launch failure, broken interaction, console error
or missing viewport blocks UI completion; report the exact command or state.
A browser fixture that only writes PNG headers is test evidence for the
validator, never a production walkthrough.

A valid manifest proves the captures exist, never that the UI looks right:
the script that took them cannot judge them. Open both PNGs of every changed
state yourself and compare them with the project's design brief and the
state's acceptance criteria. A defect you see is a failed verification and
goes back to the repair loop; a state you judge right is recorded with what
you saw (§ *UI evidence publication*). The same holds for the CI run and its
artifact: they are capture and publication evidence, not visual approval.

For each user-facing AC:

1. **Describe the user journey** in plain language
2. **Execute each step in the real browser** through the backend — `playwright-cli` commands or MCP tool calls: navigate, click, type, submit, wait
3. **Assert observable state**: URL, required text/elements, network status, no console errors
4. **Negative path check**: at least one failure variant per AC

### Evidence Format

When the project tracks tasks externally, attach the evidence link to the task
through `/task-registry` (`show <task-id>` to confirm it landed). Never post to
the tracker directly — the evidence field is part of the normalized task
record, so it survives a change of tracker.

Append to `tasks/e2e-log.md`:

```markdown
## E2E Walkthrough — <Feature Name> — <YYYY-MM-DD> <short-sha>

Spec: specs/<feature>.md
Commit: <full-sha>
Browser: <backend> <version> (full-fidelity | DOM-tier)

### AC-1: <criterion text>
Tier: DOM-FUNCTIONAL (asserts element text)
Journey: <plain-language steps>
Steps executed:
  ✓ Navigate /path → 200, element visible
  ✓ Fill form, submit → 302 redirect
  ✓ Assert session state
Negative: invalid input rejected with inline error ✓
Result: PASS

### AC-2: <criterion text>
Tier: VISUAL (references layout)
Journey: <plain-language steps>
Result: PASS
Screenshot: tasks/e2e-artifacts/<short-sha>/<AC-id>.png

### AC-3: <criterion text>
Tier: VISUAL (references layout)
Result: BLOCKED — requires a full-fidelity browser; only lightpanda (DOM-tier) available
```

Every VISUAL `PASS` carries a `Screenshot:` line naming a PNG the backend wrote
**after** the walkthrough reached the state the AC describes — one per VISUAL
AC, no "before" shot. DOM-FUNCTIONAL entries need none, though one is allowed
when the backend can take it. `tasks/e2e-artifacts/` is gitignored; the PNGs
reach the PR through the `e2e-evidence` branch at `/wrap-up-session`, never
through the feature branch. `python3
<this skill>/scripts/e2e_evidence.py check [--log <path>]
[--sha <short-sha>]` refuses every VISUAL PASS whose line or file is missing,
naming the entry and AC; it is silent and exits 0 when all are present.

The log is **append-only**. Never overwrite prior walkthroughs — they form the audit trail.

### UI evidence publication

For a UI change, keep each local retry as a new run ID and append its
desktop/mobile paths, interaction result, console result, your visual
review of the captures and review link with `scripts/ui_publication.py`'s
`append_ui_entry`; never replace prior E2E entries. The review is one line
in your own words on what both captures show against the brief and the
criteria; `e2e_evidence.py check` refuses a UI entry without one. A local-only project
uses a readable retained workspace path as its review link and verifies the
capture files still exist. A GitHub PR requires a committed
`tests/visual/<feature>.sh` and the one-time generated
`.github/workflows/jplugin-ui-evidence.yml` from `ui_publication.py
install-workflow --project <project>`. Commit both before opening the PR.
The installed workflow carries a template digest. After a harness upgrade,
`install-workflow --project <project> --update` refreshes an unchanged generated
copy; a locally edited workflow is refused for owner review. The synced
`scripts/visual_check.py validate` command is the stable project-side CI
entrypoint; preserve that path when evolving its implementation.
A project with its own evidence contract may commit `.claude/visual-validator`
containing one project-relative Python script path. The validator receives the
same CLI arguments, runs with the current Python interpreter and determines the
exit status. A missing, invalid or out-of-tree target fails validation. An absent
declaration selects the standard manifest validator. This applies to the CLI
only, so `run_visual_check` retains its capture and validation contract.
The workflow checks out the PR head commit, installs Playwright CLI/Chromium,
runs the committed project visual checks, validates their manifests, and
uploads its own captures with `actions/upload-artifact@v4` and
`retention-days: 30`. Local screenshots are not CI evidence.

After the workflow succeeds, use `ui_publication.py lookup --slug <owner/repo>
--pr <number> --sha <full-pr-head-sha>` to validate the run's commit, success,
artifact name, nonempty size, expiry and 30-day retention through authenticated
GitHub metadata. Link the returned Actions artifact URL in the E2E record and
in the task/PR through `/task-registry`; verify the task link landed. If the
run, upload, metadata or readable link is missing, return
`PublicationUnavailable` and leave that UI task open. Non-UI verification
keeps its existing path.

### Failure Handling

For a practical obstacle, return a **structured blocked outcome** containing the
exact failing command or walkthrough step, retained evidence (or why none is
available), and whether reproduction was already confirmed. The caller owns the
policy response. `/verify-evidence` must not invoke `task-registry escalate`; this avoids
two reports for one failure. A completed check that finds a defect is a failed
verification and returns through the existing debug/build repair loop.

- **Step fails**: STOP, report exact step + evidence, hand back to `/build` or `/debug`
- **No backend (`playwright-cli` absent, MCP browser unavailable)**: STOP. Do not fall back to curl or unit tests.
- **`playwright-cli` present, its Chromium missing**: a step failure naming
  `playwright-cli install-browser chromium` — never a silent drop to Chrome MCP
- **VISUAL AC, only a DOM-tier backend**: record `BLOCKED`, continue with the
  remaining DOM-functional ACs, report the run as non-success
- **VISUAL AC, only Chrome MCP**: record `BLOCKED` — requires a file-capable
  full-fidelity browser, since Chrome MCP's screenshots are session ids, not
  files; the DOM-functional ACs still run on it; report the run as non-success
- **DOM-tier backend errors on an unimplemented Web API**: treat as a step
  failure and name the API in evidence. Never re-classify the AC as passing —
  the gap is real and the feature was not verified
- **Auth fails twice**: STOP, report to user — this is usually a session misconfiguration
- **Dev server unreachable**: STOP, invoke `/start-qa`, then resume

### Walkthrough rules

Each rule exists because the walkthrough is the only proof a user-facing criterion works in the real app:

1. A real browser must load the real app — no jsdom, no headless emulation bypassing the network.
   A DOM-tier backend satisfies this: lightpanda loads over **libcurl** and makes real HTTP
   requests, unlike jsdom. "Bypassing the network" is what the law forbids, and it does not.
   What it cannot do is *see* the result — which the classifier handles, not this law.
2. Authentication must go through the real login flow — no token injection
3. Every user-facing AC gets its own walkthrough entry — no batching
4. A failed step halts the walkthrough — do not cascade to the next AC
5. Evidence is the `tasks/e2e-log.md` entry — if the entry doesn't exist, the walkthrough didn't happen,
   and a VISUAL PASS without its PNG on disk is not a PASS

---

## Integration

- **Default mode required by**: `/build` (after each task and in Phase 4), `/debug` (Phase 3), `/wrap-up-session` (§ *Full suite*)
- **`--scope e2e` invoked by**: `/build` Phase 4 (user-facing ACs), `/wrap-up-session` § *E2E coverage*
- **Project recipe maintained by**: `/maintain-verification-skill --scope changed`
- **`--scope deployment` invoked by**: `<this skill>/../wrap-up-session/references/closure-actions.md` § *Deployment verification*
