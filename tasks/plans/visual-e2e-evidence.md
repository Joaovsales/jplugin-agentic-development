## Plan: visual-e2e-evidence
> Spec: specs/visual-e2e-evidence.md

### Slice 1/5 — Playwright CLI backend
- [x] Playwright CLI backend <!-- task-id: plan.specs-visual-e2e-evidence-md.playwright-cli-backend --> — Slice 1/5: the Playwright CLI runbook, backend order Playwright CLI → Chrome MCP → Lightpanda, and the Chrome-only VISU… ([#205](https://github.com/Joaovsales/jplugin-agentic-development/issues/205))
  [x] TDD: tests/test-e2e-classifier.sh § resolution order — Playwright CLI is order 1 detected by `command -v playwright-cli`, Chrome MCP 2, Lightpanda 3 -> rewrite verify-evidence § Backend resolution (AC 1)
  [x] TDD: tests/test-browser-runbook.sh — loops every `.claude/browsers/*.md`; playwright-cli declares name, fidelity full, screenshot file, detect_command, pinned version, platforms, and the command crib -> write `.claude/browsers/playwright-cli.md` (AC 2)
  [x] TDD: tests/test-e2e-classifier.sh § outcome matrix — row "Chrome MCP only | VISUAL | BLOCKED" and never PASS -> add the matrix row and Failure Handling line (AC 3)
> Handover: landed da65d47 — `.claude/browsers/playwright-cli.md` (pinned 0.1.22, `screenshot: file`, crib smoke-tested headless 2026-09-29); verify-evidence § Backend resolution is Playwright CLI → Chrome MCP → Lightpanda → none with Detected-by and Screenshot columns; matrix row and Failure Handling line for Chrome-only VISUAL → `BLOCKED`
> Do not re-derive: every runbook now declares `screenshot: file|session|none` (lightpanda is `none`); the crib's screenshot is `playwright-cli screenshot --filename=tasks/e2e-artifacts/<short-sha>/<AC-id>.png`; `playwright-cli` writes `.playwright-cli/` in the CWD on every command; Playwright MCP is gone from the order, not demoted
> Surface: undeclared `.claude/browsers/lightpanda.md` (stale "behind Chrome MCP and Playwright MCP" prose + the new `screenshot: none` key the shared contract requires)

### Slice 2/5 — Screenshot evidence check
- [x] Screenshot evidence check <!-- task-id: plan.specs-visual-e2e-evidence-md.screenshot-evidence-check --> — Slice 2/5: the Screenshot: line and "no file, no PASS" in Evidence Format and Iron Law 5, e2e_evidence.py check, and th… ([#206](https://github.com/Joaovsales/jplugin-agentic-development/issues/206)) (blocked-by: plan.specs-visual-e2e-evidence-md.playwright-cli-backend)
  [x] TDD: tests/test-e2e-evidence.sh § prose — Evidence Format carries `Screenshot: tasks/e2e-artifacts/<short-sha>/<AC-id>.png` and Iron Law 5 names "without its PNG" -> edit verify-evidence § Evidence Format and Iron Laws (AC 4)
  [x] TDD: tests/test-e2e-evidence.sh § check — fixture logs: all present → exit 0 silently; missing line / missing file → non-zero naming entry + AC; DOM-FUNCTIONAL and BLOCKED ignored -> `scripts/e2e_evidence.py check [--log]` (AC 5)
  [x] TDD: tests/test-e2e-evidence.sh § gitignore — both .gitignore files carry `tasks/e2e-artifacts/` and `.playwright-cli/` -> add the entries (AC 12)
> Handover: landed b1bec22 — `verify-evidence/scripts/e2e_evidence.py check [--log PATH] [--sha SHORT ...]`; Evidence Format gains the VISUAL PASS example with `Screenshot:`; Iron Law 5 extended; both .gitignore files ignore `tasks/e2e-artifacts/` and `.playwright-cli/`
> Do not re-derive: exit 0 silent / 1 one stderr line per entry (`<log>:<line>: <entry heading> — <AC>: <reason>`) / 2 missing log; paths resolve from CWD (run from repo root); `--sha` matches the trailing short-sha of the `## ` heading — pass it at wrap-up, because older VISUAL PASS entries predate screenshots; the real log passes unscoped today
> Surface: none (per-commit); the base-relative `check` lists other slices' files

### Slice 3/5 — Evidence branch publisher
- [x] Evidence branch publisher <!-- task-id: plan.specs-visual-e2e-evidence-md.evidence-branch-publisher --> — Slice 3/5: publish_evidence.py pushes PNGs to the orphan e2e-evidence branch and prints the PR section, with opt-out, n… ([#207](https://github.com/Joaovsales/jplugin-agentic-development/issues/207))
  [x] TDD: tests/test-publish-evidence.sh § publish — bare-repo remote: first run creates the orphan branch, a second run adds a child commit, no force-push, feature HEAD and tree untouched, one commit-pinned `?raw=true` image per PNG -> `publish_evidence.py` via a temporary GIT_INDEX_FILE + commit-tree + push (AC 7)
  [x] TDD: tests/test-publish-evidence.sh § skip paths — no PNGs → no output, no push; `E2E evidence: local` or a non-GitHub origin → local paths only, no push -> config and remote parsing (AC 8)
  [x] TDD: tests/test-publish-evidence.sh § race — remote advanced between fetch and push → one rebuild + retry succeeds; a second rejection → non-zero exit and `evidence: publish failed` -> retry-once loop (AC 9)
> Handover: landed 244d83b — `wrap-up-session/scripts/publish_evidence.py [--repo DIR] [--sha SHORT ...]` (default HEAD short-sha); stdout = PR-body section only (`## Visual evidence` / `## Visual evidence (local only)` / empty); stderr = one `evidence:` line (`published <n> to <o/r>[ — public repo]`, `local <n>`, `none`, `publish failed (<git error>)`); exit 1 only on publish failed
> Do not re-derive: plumbing via temp GIT_INDEX_FILE, never touches the feature branch; retry once from a fresh fetch; no force-push anywhere; public marker from `gh api repos/<o/r> --jq .private`
> Surface: none
> Open: [AMBIGUITY] publishes every PNG under tasks/e2e-artifacts/<sha>/ for --sha, not every Screenshot: path in the log (picked A — the log is append-only across sessions)

### Slice 4/5 — Wrap-up wiring
- [x] Wrap-up wiring <!-- task-id: plan.specs-visual-e2e-evidence-md.wrap-up-wiring --> — Slice 4/5: § E2E coverage runs the check; § The Pull Request embeds the evidence section and reports evidence: ([#208](https://github.com/Joaovsales/jplugin-agentic-development/issues/208)) (blocked-by: plan.specs-visual-e2e-evidence-md.screenshot-evidence-check, plan.specs-visual-e2e-evidence-md.evidence-branch-publisher)
  [x] TDD: tests/test-e2e-evidence.sh § wrap-up — § E2E coverage names `e2e_evidence.py check` and routes a failure to the run/acknowledge prompt -> edit wrap-up § E2E coverage (AC 6)
  [x] TDD: tests/test-publish-evidence.sh § wrap-up — § The Pull Request runs the publisher before `gh pr create` and on re-sync, and the report has an `evidence:` line with a public-repo marker -> edit wrap-up § The Pull Request and the report template (AC 10)
  [x] Verify: affected tests green at the slice checkpoint; the full suite (AC 13) is `/wrap-up-session` § *Full suite*, never re-run here
> Handover: landed f678ff6 — § E2E coverage step 1 runs `e2e_evidence.py check --sha <short-sha>` and a named entry counts as missing (existing run/acknowledge prompt); § The Pull Request puts `publish_evidence.py` stdout in the body before the PR is created and on every re-sync, a publish failure never blocks the PR; the Report gains `- Evidence:`
> Do not re-derive: wrap-up SKILL.md sits at its 300-line budget (test-instruction-budget) — the `gh pr create` fence was inlined to pay for the additions, and `gh pr create` must still appear exactly once (test-routine-wrapup AC7); `references/closure-actions.md` § PR re-sync was not edited
> Surface: [SURFACE] +tests/test-e2e-evidence.sh, +tests/test-publish-evidence.sh | reason: the slice's own TDD rows pin AC 6 and AC 10 there; AC 13's full suite belongs to /wrap-up-session § Full suite

### Slice 5/5 — Optional Playwright install
- [x] Optional Playwright install <!-- task-id: plan.specs-visual-e2e-evidence-md.optional-playwright-install --> — Slice 5/5: install.sh installs the pinned @playwright/cli and Chromium, or prints a NOTE when npm is missing ([#209](https://github.com/Joaovsales/jplugin-agentic-development/issues/209))
  [x] TDD: tests/test-install-sh.sh § playwright — stubbed npm on PATH: installs the pinned @playwright/cli, then runs install-browser chromium; no npm → NOTE and exit 0 -> new optional install.sh step (AC 11)
> Handover: landed 91098b8 — install.sh step 6b installs `@playwright/cli@0.1.22` then `playwright-cli install-browser chromium`; no npm / npm failure / browser failure → NOTE, exit 0
> Do not re-derive: `PLAYWRIGHT_CLI_VERSION` in install.sh and `pinned_version` in the runbook must move together; tests/test-install-sh.sh `SAFE_PATH` is now a symlink farm excluding npm/npx/node/playwright-cli because `/usr/bin/npm` exists on this machine — any new functional case inherits that guard
> Surface: none
