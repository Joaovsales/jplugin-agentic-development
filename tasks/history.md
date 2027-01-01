# History

> Migrated from the Session History section of tasks/memory.md.

### [2026-08-13] — Typed learning store (M3 + M3-MIG)

- Key changes: Built the typed learning store and cut the harness over to it.
  New `tasks/solutions/<category>/<slug>.md` schema (`tasks/solutions/README.md`),
  stdlib-only `scripts/migrate-learning-store.py` (dry-run default, `--apply`,
  archive-never-delete, conflict diversion to `.migrated.md`), and this repo's own
  migration applied (15 documents, originals in `tasks/archive/20260811T183743Z/`).
  Session-start banner reduced to one-line store counts; `/learn`, `/memory-maintain`,
  `/debug`, `/sync` rewritten for the store; retired-file references swept from both
  skill trees, hooks, CLAUDE.md, README, install.sh, project-template. New suites:
  test-migrate-learning-store.sh (78 asserts), test-solutions-schema.sh (31, incl.
  enum-sync across script/validator/README). Branch `worktree-m3-typed-learning-store`.
- Learnings captured: tasks/solutions/bugs/grep-zero-matches-aborts-hooks-under-set-e-pipefail.md,
  tasks/solutions/patterns/construct-retired-paths-at-runtime-to-keep-literal-sweeps-strict.md

### [2026-08-10] — Compound engineering Tier 2 (review epistemics)

- Key changes: Added `CLAUDE.md` § *Finding Model* (four axes — `severity`,
  `confidence`, `autofix_class`, `owner` — with three behavioral confidence anchors) and
  § *Independence Accounting*. `/quality-gate` and `/wrap-up-session` now enforce an apply
  gate (`gated_auto` **and** `confidence >= 75`) and must disclose whether their review
  passes ran `dispatched` or `inline`; inline runs may never promote confidence. The four
  review personas emit all four axes with a `file:line` evidence gate at anchor 75+.
  Guards: +71 lines in `test-doc-conventions.sh`, +22 in `test-agents.sh` (242 + 112
  assertions). Branch `feat/compound-engineering-tier-2`, stacked on Tier 1.
- Pattern: Confidence and severity are independent. Severity says how much a finding
  matters if real; confidence says whether it is real. Collapsing them is what lets an
  unproven guess be auto-applied with the authority of a proven defect. (extracted: tasks/solutions/patterns/confidence-and-severity-are-independent-severity-says-how-mu.md)
- Pattern: A `MUST-FIX` at `confidence: 50` must be *verified*, not fixed and not blocked
  on — otherwise a speculative finding deadlocks every commit. Caught in this session's own
  Phase 3 gate, in the very rule being written. (extracted: tasks/solutions/patterns/a-must-fix-at-confidence-50-must-be-verified-not-fixed.md)
- Lessons added: 4 patterns above
- Deferred: Tier 3.1/3.2/3.3 (typed learning store, harness cutover, concept glossary) —
  27 open tasks in `tasks/todo.md`. `tasks/lessons.md` deliberately NOT created; Tier 3
  retires it, so adding it now only gives the migration another file to archive.

### [2026-07-08] — Visual plan/recap skills

- Key changes: Added `/visual-plan` + `/visual-recap` (opt-in) that render self-contained HTML visual docs locally by wrapping the existing `html-presentation` generator; new `visual-render.py` post-processor injects diff coloring + tabsets. No external MCP/hosted service (adapted from BuilderIO/skills' hosted model).
- Pattern: To extend a `/sync`-managed skill's output without editing it, wrap it — a new skill owns a post-processor that operates on the managed skill's OUTPUT. Keeps the managed file untouched so `/sync` never clobbers the work. (extracted: tasks/solutions/patterns/to-extend-a-sync-managed-skill-s-output-without-editing-it-w.md)
- Pattern: The bash test suite enforces `.agents/` ↔ `.claude/` byte-identical skill parity (`test-skill-parity.sh`) + doc-convention token greps (`test-doc-conventions.sh`). Any new skill must be authored in BOTH trees identically and wired into both tests. (extracted: tasks/solutions/patterns/the-bash-test-suite-enforces-agents-claude-byte-identical-sk.md)
- Lessons added: none (captured as patterns above)

### [2026-08-13] — M4 concept glossary

- Key changes: Added `tasks/concepts.md` (accreting concept glossary) + template seed; `/memory-maintain` Phase 0 one-time bootstrap sweep keyed on a `> Sweep: pending` marker, fired from the light pass; `/learn` Step 7 concept capture; pruning rule in Phase 4; install.sh seed; guards in test-doc-conventions.sh + test-install-sh.sh. Dogfooded the sweep on this repo (10 terms admitted, marker flipped).
- Learnings captured: tasks/solutions/patterns/first-run-triggers-must-precede-every-early-exit-above-them.md

### [2026-08-14] — Agent registration repair

- Key changes: Three documented personas (`code-reviewer`, `context-document-optimizer`,
  `frontend-design-validator`) were absent from the harness agent registry despite existing
  in both trees with correct names and a green suite. Cause was a YAML parse error — their
  `description:` values were unquoted plain scalars carrying `": "` from auto-generated
  `<example>` prose. Rewrote all three colon-free (both trees), added `tests/test-agents.sh`
  § 4 (frontmatter constructs that break registration, with nine negative self-test fixtures)
  and § 5 (CLAUDE.md § Agents -> counterpart file, with a count floor so the check cannot
  fail open). Documented the constraint as rule 5 in `.agents/agents/README.md`.
- Verified live: all three personas registered on the next session start, and the four
  `/wrap-up-session` review passes dispatched — three of them `code-reviewer`, the exact
  pass that was broken.
- Learnings captured: tasks/solutions/bugs/unquoted-yaml-scalar-silently-deregisters-an-agent-persona.md
- Review: 4 parallel passes (3x code-reviewer, 1x critic), separately dispatched, so
  corroboration between them is independent. 4 MUST-FIX and 8 SHOULD-FIX raised; the
  vacuity findings (checks passing when their input vanished) were found independently by
  three of the four passes and all were fixed. One critic claim was disproven on check —
  a "lossless" single-quoted restore of the original description raises ParserError on its
  own apostrophes.
- Deployment: the broken copies in `~/.claude/agents/` were refreshed by hand the same day.
  Fixing the repo does not fix the machine - an installed persona has its own copy, so
  "repo is green" and "harness is fixed" are separate claims.

### [2026-08-18] — Windows session-guard key collapse

- Fixed a Windows-only defect in `.claude/hooks/session-start.sh`: the double-invocation
  guard fell back to `$PPID`, which is `1` for bash spawned from a native Windows parent,
  so every session in every repo shared one sentinel and a second repo opened inside the
  5-minute window got no banner at all. Confirmed in the wild — `/tmp/.ccw-session-start-1-*`
  was being rewritten by live sessions. Now keys on `session_id` parsed with sed (the `jq`
  branch is gone, and `jq` is absent on this machine so it was never the live path), falling
  back to a `cksum` of `$PWD`.
- Added seven guard assertions to `tests/test-session-start.sh`. The load-bearing detail is
  that they redirect to a file instead of capturing with `$(...)`: command substitution forks
  a fresh subshell per call, so `$PPID` varied per invocation and the old guard was **inert
  under test** — which is why the defect shipped. Three pre-existing assertions had to take
  `CCW_SESSION_GUARD=0`; they were green only because the guard never fired.
- The 4-pass review then found a MUST-FIX **in the fix**: the new `cksum` pipeline had no
  `|| true`, so under `set -eo pipefail` a missing `cksum` killed the hook at exit 127 with
  zero output — a worse silent-banner loss than the original bug, with the documented
  degradation unreachable. All four passes found it independently; reproduced directly.
  A second MUST-FIX explained why it was invisible: the "stays silent" assertions checked
  stdout only, and a crash also prints nothing.
- Also fixed from review: extracted a shared `json_string_field` helper (the sed idiom had
  been cloned, with two divergent character classes), widened the `session_id` capture to
  `[^"]*`, bounded the raw-path fallback, added expiry/empty-payload/cksum-absent coverage,
  and set `CCW_SESSION_GUARD=0` in `codex/hooks/session_start.py` — Codex registers once, and
  the now-stable cwd key would have suppressed its second session in a repo.
- Learnings captured: `tasks/solutions/bugs/ppid-is-1-on-windows-so-a-ppid-keyed-guard-collapses.md`,
  `tasks/solutions/patterns/command-substitution-forks-a-subshell-so-ppid-varies-per-call.md`
- Review: 4 parallel passes (3x code-reviewer, 1x critic), separately dispatched, so
  corroboration is independent. 2 MUST-FIX and 13 SHOULD-FIX raised; 1 SHOULD-FIX skipped
  (`pre-compact.sh` still requires `jq` — pre-existing line, advisory/human).
- Open, not acted on: the critic argued the fallback should be dropped entirely (no
  `session_id` -> just print), since the guard suppresses a cosmetic duplicate but fails by
  losing a functional banner. That deletes several findings rather than fixing them. Left to
  the user, because the requested fix shape was explicitly a stable-and-distinct *key*.
- Merged `origin/master` mid-wrap-up: #66 (`fix(codex): restore SessionStart output on
  Windows`) landed after this worktree branched and fixed the red baseline that was treated
  as out of scope here. It made the same `CCW_SESSION_GUARD=0` change to the Codex wrapper,
  so that edit and its test assertion were dropped in favour of master's -- master's pins the
  property behaviourally (invokes the adapter twice) rather than statically.
- Corrected: this session twice reported the Codex guard-disable as absent from the repo.
  It was absent from *this branch's base*, not from the repo. `master` advances mid-session;
  check it before concluding something does not exist.
- Not fixed, pre-existing: ~290 unreaped `.ccw-session-start-*` sentinels accumulating in
  `/tmp` since 30 July.

### [2026-08-18] — UTF-8 at every Python IO boundary

- Key changes: a one-line stdin decode fix (`--markdown -` used the platform default
  codec, cp1252 on Windows) expanded to four instances of one defect class after the
  review gate swept for siblings. `generate-presentation.py` now uses `utf-8-sig` on both
  markdown branches and pins stdout; `visual-render.py` decodes its subprocess capture
  explicitly (`text=True` swallows the decode error inside subprocess's reader thread and
  leaves `result.stderr` as `None` exactly when the child failed). New
  `tests/test-html-presentation.sh` (26 assertions) pins the previously untested stdin path.
- Two of the four failed *silently*, which is worse than the loud mojibake that prompted
  the fix: the BOM case loses the title and every section at exit 0, and the subprocess
  case discards the child's diagnostics.
- Superseded mid-wrap-up: this branch also fixed `codex/hooks/session_start.py` and
  diagnosed the long-red `tests/test-codex-install.sh`. #66 and #68 landed on master first
  and did both properly, so all Codex- and guard-related changes here were dropped in
  favour of upstream at merge.
- **My guard diagnosis was wrong about the mechanism.** I concluded the `$PPID` fallback
  collided by *PID recycling* inside the 300s sentinel window — which never explained why
  the failure was deterministic. #66 has the real answer: `$PPID` is **1** for bash spawned
  from a native Windows parent, so every invocation collapses onto a single sentinel by
  construction. I had the evidence for this (the same script emitting 2568 bytes under one
  parent and 0 under another) and read a stochastic story into it instead of measuring
  `$PPID`. Lesson: when a "race" reproduces deterministically, stop and measure the key.
- Review: 4 passes separately dispatched (3x code-reviewer, 1x critic), so corroboration
  between them is independent. The BOM defect and the stdout-print defect were each found
  by three passes independently and promoted on that basis. Every pass verified by
  reproduction rather than inspection.
- Reviewer limits worth recording: two passes confidently gave the encoding bug as the
  whole root cause of the red test. It was half — applying it left the test red. Each had
  reproduced `UnicodeEncodeError` in isolation rather than through the installed hook, and
  neither saw the guard. Agreement between reviewers is evidence about the defect they
  found, not about the absence of a second one behind the same symptom.
- Two process traps hit directly: `bash tests/run.sh | tail` returns **`tail`'s** exit
  status, so a red suite reported exit 0 alongside `RESULT: 1/19 test files FAILED`; and the
  first full suite run overlapped tree edits, so it was discarded and re-run on a settled
  tree with before/after `git status` snapshots as proof.
- Learnings captured: `tasks/solutions/patterns/explicit-encoding-at-every-python-io-boundary.md`

### [2026-08-18] — Lightpanda optional e2e browser tier

- Key changes: Evaluated two candidate repos and adopted one. Lightpanda enters as an
  optional, capability-scoped e2e backend behind a **fail-closed AC classifier**;
  `agent-reach` was declined outright (spec §2) rather than adopted partially. New
  `.claude/browsers/lightpanda.md` adapter runbook mirroring the `.claude/deployments/`
  frontmatter-plus-troubleshooting precedent; `.claude/browsers/` declared syncable across
  all 7 enumerations in 3 files; `/verify --scope e2e` gained backend resolution, the
  VISUAL / DOM-FUNCTIONAL tiers, and the `BLOCKED` outcome; `/prd` and `/brainstorm` gained
  `lightpanda fetch` as an optional research fallback that never blocks when absent.
  `/start-qa` and `install.sh` deliberately untouched (AC-10, AC-11).
- Design decision worth keeping: the load-bearing element is a single sentence —
  "when classification is uncertain, the AC is VISUAL". Reverse it and the gate inverts
  from *refuse to guess* to *guess and pass*, silently, with every test still green,
  because nothing else in the suite reads it. `tests/test-e2e-classifier.sh` therefore
  pins that sentence **verbatim in both skill trees** rather than paraphrasing it.
- Why a routing gate and not a runtime check: lightpanda's `getBoundingClientRect()` is
  *stubbed*, not absent — it returns plausible constants, so the standard visibility guard
  passes for an element 9999px off-screen. A capability gap that lies cannot be caught by
  the caller's feature detection, so it has to be refused before dispatch. Captured as
  `tasks/solutions/patterns/a-stubbed-web-api-is-more-dangerous-than-an-absent-one.md`.
- Investigation error worth recording: the first geometry probe returned nothing, which
  supported the tidy and wrong conclusion "the API is absent". A control run showed
  `console.log` never reaches stdout in `fetch` mode. Re-probing through the DOM inverted
  the finding. The method note stayed in `tasks/e2e-log.md` rather than being tidied away.
  Captured as `tasks/solutions/patterns/a-null-probe-result-needs-a-control-run.md`.
- Review: 4 passes run **inline**, not dispatched — the session operated under a standing
  no-subagent constraint. Per `CLAUDE.md` § *Independence Accounting* that forfeits
  corroboration-based promotion, so no finding here was promoted on agreement; naming the
  loss is the floor. Two real defects found and fixed: passing walkthroughs were not
  recording their tier (only blocked ones were), and a `harness: universal` skill pointed
  at a Claude-only `.claude/browsers/` path that `scripts/install-codex.sh:50` never copies.
- Process failure, self-caught: I argued the >6-task worktree trigger did not apply and
  worked in the shared clone. A `git add tasks/todo.md` then swept a parallel session's
  plans into my commit, which had to be rebuilt with `--amend`. The trigger was right and
  my exception was wrong; the shared register is exactly what the worktree isolates.
- AC-4 could not be satisfied by static assertions, and was not claimed on them. It needed
  a real lightpanda run, no Windows binary exists, and Docker Desktop was down — repaired
  first (stale AF_UNIX socket at `%LOCALAPPDATA%\Docker\run\dockerInference`, unremovable
  by `Remove-Item`, `del`, or `fsutil reparsepoint delete`; fixed by rotating the directory)
  and the walkthrough then ran container-to-container.
- Learnings captured: `tasks/solutions/patterns/a-stubbed-web-api-is-more-dangerous-than-an-absent-one.md`,
  `tasks/solutions/patterns/a-null-probe-result-needs-a-control-run.md`

### [2026-08-29] — Verification skill integration

- Key changes: Adapted pstack's MIT-licensed verification-skill creator and
  maintainer into both harness skill trees; integrated changed-scope maintenance
  into `/build`, `/wrap-up-session`, and `/verify`; added complete provenance;
  and added a general-purpose registry, checker, and weekly GitHub workflow for
  detecting path-scoped upstream drift without mutating downstream content.
- Verification: all 24 test files passed, including 64 verification-integration
  assertions and 32 upstream-drift assertions; 10/10 load-bearing mutation probes
  were rejected; the live registered upstream check exited cleanly.
- Wrap-up review: three independently dispatched review lenses plus one inline
  adversarial pass found 13 issues, all resolved. The fixes aligned candidate
  discovery across maintenance and E2E, made the example a fully indexed
  three-feature contract, closed false-green tests, and hardened the external Git
  checker with ref validation, bounded resources and diagnostics, process-tree
  timeout cleanup, safe workflow summary rendering, and an immutable
  checkout-action pin.
- Learnings captured: `tasks/solutions/patterns/markdown-heading-contracts-must-match-heading-levels-exactly.md`,
  `tasks/solutions/patterns/count-candidates-before-validating-the-selected-target.md`

### [2026-09-01] — Issue lane routing

- Key changes: Added a shared issue-routing policy engine, `/route` skill, three
  materialized lane playbooks, `UserPromptSubmit` hook, task-registry autonomy
  configuration, structured task resolution, exhaustive monotonicity tests, real-issue
  fixtures, runtime scope demotion, and `/auto-improve` delegation.
- Verification: all 29 test files passed; route triggerability fired 3/3 organic
  prompts. The blinded suppression comparison found no measurable hook advantage and
  retained that negative result in `tasks/eval-results/issue-lane-routing.md`.
- Review: the independent APOSD pass found six design findings across two rounds; all
  were remediated. One critic attempt hit its usage ceiling, but its retry and the other
  dispatched consistency, defensive, and coverage lenses completed independently. They
  exposed unsafe lifecycle, identity, and transaction edges; the fixes made diff/reviewer
  transitions monotonic, non-following, and recoverable.
- Formal user-surface E2E remained unavailable without a project verification skill;
  the user acknowledged the recorded gap before commit and push.
- Learnings captured: `tasks/solutions/architecture/hard-gate-on-tasks-todo-md.md`,
  `tasks/solutions/patterns/consume-structured-records-before-rendering-human-summaries.md`

### [2026-09-02] — qwen spend investigation + guardrails (yolo)
Investigated a $26.53/24h OpenRouter burn: pi session logs traced it to 6,006 qwen3-coder-next requests from one autonomous /build in PROJECT-pix-receipt-tracker (22 backend-developer spawns; 95% cache-read at $0.07/M). Root cause: `subagents.defaultModel` blanket-enforced qwen on all unscoped agents. Applied: defaultModel → deepseek-v4-flash, 80-turn caps on builder agents, key-limit deferred (needs management key). Verified via live smoke spawn. Docs: tasks/solutions/patterns/cheap-per-token-is-not-cheap-per-task-cap-subagent-turns.md

### [2026-09-05] — category routines replace the /route lattice (build)
Executed `specs/category-routines.md` (revision 4): deleted the issue-routing policy
engine shipped on 2026-09-01 — 923 LOC of lattice plus 728 LOC of tests, the
`UserPromptSubmit` hook, three lane playbooks and the radius tripwire — and replaced it
with four scheduled routines selecting on one label axis.
- Key changes: `routine_branch.py` (parse + format, round-trip tested); the routine
  contract at `.agents/skills/wrap-up-session/references/routines.md`; `registry/
  routines.py` plus `task-registry select` and `selectors` commands; `[routines]` and
  `[routines.selectors]` configuration; wrap-up's two PR procedures converged into one;
  `/auto-improve` Phases 3-5 rewired to name their reviewer set directly.
- Verification: 35 test files / 2,734 assertions green (was 32 / ~2,000 at baseline).
  Six new test files. AC12 and the branch convention additionally proven live against
  the `gh` mock and the CLI, not only through the suite.
- Review: the dispatched APOSD pass returned HOLD with three MUST-FIX. The most serious
  was a live regression this session introduced and the suite did not catch — widening
  `DEFAULT_KIND_LABELS` for the precedence chain made the GitHub provider stamp
  `tech-debt` on every published task, which is the `fix` routine's own selector. Root
  cause was a false premise in the spec (it assumed selection reads `[labels.kind]`; the
  implementation had correctly given selection its own section). Reverted with a
  regression guard. All ten findings resolved.
- Deferred: the `build` routine (#98, blocked on #97). Its selector deliberately ships
  absent so a deferred capability cannot fail a live gate; the branch parser is general
  over routine names, so `routine/build/...` already round-trips.
- Learnings captured: `tasks/solutions/architecture/a-bidirectional-map-cannot-be-widened-for-one-direction.md`,
  `tasks/solutions/patterns/validate-in-the-loader-not-in-one-optional-command.md`,
  `tasks/solutions/patterns/shape-validation-cannot-catch-a-membership-error.md`
### [2026-09-04] — Provider documentation drift

- Key changes: Corrected task-registry provider precedence in `CLAUDE.md` and both
  shipped configuration templates, replaced the wrap-up hook's false local-provider
  rationale with its actual no-registry-call boundary, and added focused regression
  assertions.
- Verification: `tests/test-doc-conventions.sh` passed 439 assertions after
  review-driven coverage fixes; all 32 test files passed in the debug suite.
- Learnings captured: `tasks/solutions/bugs/task-registry-provider-selection-docs-drift.md`

### [2026-09-04] — Deterministic retirement in /sync (routed: gated-at-plan-and-pre-push)
Replaced `/sync`'s per-run model judgement of "retired upstream vs project-specific"
with set arithmetic over a recorded `.claude/sync-keep` allowlist:
`retire = project paths under syncable roots − template paths under the same roots
− paths matching a sync-keep pattern`. New stdlib-only `sync-retire.py` (mirrored
byte-identically into `.claude/skills/`), 103 lines of rewritten `/sync` procedure,
a spec, and a 230-assertion behavioural suite.
- Verification: 33/33 test files, 2828 assertions, 0 failures; ruff and py_compile
  clean; both skill trees byte-identical.
- Review: three rounds, six dispatched reviewers. Round 1 (APOSD) returned HOLD.
  Round 2 (code + security) returned FAIL on a reproduced command-execution defect:
  an untrusted `--from-dir` template's `core.fsmonitor` ran during the pre-approval
  dry run. Round 3 (consistency, defensive, coverage, adversarial critic) returned
  REVISE and found the round-2 fixes incomplete — `_as_pattern` still let a newline
  escape its own comment, and three of the new assertions survived mutation.
- Every MUST-FIX was reproduced before being fixed and pinned by a mutation probe.
  Four probes exposed assertions that certified nothing; all four were rewritten.
- Ten follow-ups filed; two were then fixed in-session on the user's call. The
  regression (bootstrap projects keeping retired skills forever) and the fragility
  (one upstream file deletion disabling retirement everywhere) shared a root cause:
  the script only ever consulted the template's *current* state. Both were closed by
  reading the template's git history for provenance, and by scoping an empty root to
  itself while still refusing a source missing several roots.
- Learnings captured: `tasks/solutions/security/running-git-in-an-untrusted-checkout-executes-its-config.md`,
  `tasks/solutions/process/an-assertion-can-pass-because-a-different-guard-fired.md`,
  `tasks/solutions/tooling/mawk-has-no-interval-expressions.md`

### Round 2 review (2026-09-05)

Re-dispatched `code-reviewer` and `critic` against the fix batch. Both independently
found the record-loss survivor and the depth probe — separately dispatched contexts,
so that agreement counts.

- **The one that mattered**: bootstrap retired on *path identity*. A file the project
  wrote itself at a path the template once used (`.claude/hooks/pre-commit.sh` is a
  name both reach for), a synced file the project later edited, and a file with
  uncommitted changes were all deleted as "template content". Provenance is now the
  working-tree hash against every blob the template held at that path. Hashing the
  working tree rather than the index is what saves the uncommitted case, which
  `git checkout` could never restore.
- The precondition reordering closed one call site of the record-loss class, not the
  class: `write_candidate` could still fail after `apply_plan` for any reason other
  than "already exists". Folded into `_deletion_outcome` as a fourth category.
- The shallow probe was wrong in both directions in turn — repository-scoped (broke
  `--from-ref` for CI's `--depth 1` projects), then commit-count (caught only depth 1,
  so a `--depth 5` clone produced a different retirement set from the same SHA). Now
  detects a graft boundary, which is depth- and mode-independent.
- Four of my own assertions certified nothing and were rewritten: a probe aimed at an
  unreachable branch, a fixture appending after the block terminator, a symlink test
  whose target existed, and a `Traceback` check that `main` had always caught.
- Process: dispatching write-capable reviewers against the live worktree raced my own
  test runs. Use `isolation: "worktree"` next time.
- Learnings: `architecture/path-membership-is-not-proof-of-provenance.md`,
  `architecture/a-repository-level-flag-does-not-describe-one-revision.md`,
  `process/a-precondition-that-fires-after-the-act-reports-nothing.md`,
  `tooling/pkill-f-matches-the-shell-that-runs-it.md`

### [2026-09-06] — A task-tracking pointer to a missing file is no longer silent (#82)
`/debug 82`. `find_config_path()` fell through `os.path.isfile` to the default
path whenever a `Task tracking instructions:` pointer named a file that did not
exist, and its `except ConfigError: continue` did the same for a pointer that
escaped the project root — so "declared and broken" and "never declared" printed
the same `doctor` line and ran on the same defaults. The template's own
`CLAUDE.md` was the live instance: a bare pointer to `docs/task-tracking.md`,
a file that never shipped and cannot (`docs/` is not syncable).
- Root-Cause Prelude ranked three candidates; the regex (#2) was disconfirmed by
  running `POINTER_RE` over `CLAUDE.md`, and the doctor renderer (#3) by the
  absence of any declared-path field in `Config` for it to have dropped.
- Fix: a `ConfigPointerError` raised from the loader, naming the declaring file,
  the declared path, and the template to start from; `load_config(strict=)`
  replaces `validate_routines`, and `doctor` alone loads non-strict so it can
  render `configuration:  BROKEN — …` and exit 1 while every other command
  refuses in the preamble. `CLAUDE.md` now carries the convention as prose with
  a `<path>` placeholder — the issue's proposed backtick-wrap was tested and
  found insufficient, since `POINTER_RE` stops at a backtick without needing one.
- Tests: a three-state block (no pointer / pointer resolves / pointer missing,
  plus precedence and escape) written RED first; the doc-conventions guard now
  asserts the convention is documented and that any live pointer in `CLAUDE.md`
  resolves to a shipped file. 36/36 test files green.
- Two decisions recorded as `[AMBIGUITY]`: refuse rather than warn-and-run
  (spec AC7 in the issue's comment, and the malformed-config precedent), and
  make the escaping pointer loud too (same defect, same function, already
  documented as refused).
- Learnings captured: `tasks/solutions/bugs/task-tracking-pointer-to-a-missing-file-was-indistinguishable-from-no-pointer.md`,
  `tasks/solutions/patterns/a-declared-intent-with-a-broken-target-is-not-an-absent-one.md`
### [2026-09-07] — Legacy row publishing
- Key changes: task-registry now parses and rewrites complete multi-line logical rows, derives clean legacy titles, rejects malformed or oversized provider-bound rows, and ships naming-convention guidance.
- Key changes: issue #107 recorded the redundant routed `/plan` gate; after the session rebased, merged PR #105 had deleted `/route` and defined the `fix` routine as `/debug` directly into `/build`/TDD, so #107 was closed as superseded.
- Learnings captured: [task-registry publish lost legacy row detail](solutions/bugs/task-registry-publish-lost-legacy-row-detail.md) and [logical text records must own their rewrite span](solutions/patterns/logical-text-records-must-own-their-rewrite-span.md).

### [2026-09-07] — Phase A of the task-registry shrink: the `workflow` command (40f6b5e..15a6c29, base bbef230)

- Built `tasks/handover-workflow-routing.md` § 4 (Phase A, 7 rows) against
  `specs/workflow-routing.md`. Branch `feat/workflow-routing-phase-a` off
  `master` at `bbef230`.
- **Gate honoured first.** The handover's Step 0 requires #82 merged before any
  Phase A work, because both edit `CLAUDE.md`. #82 was still open as PR #109
  (green, mergeable); it was merged on the user's explicit authorization, then
  this branch was cut from the updated `master`. The spec + handover commit
  existed only locally on `analysis/simplify-routing` (whose remote was deleted
  when #105 squash-merged) and was cherry-picked across.
- Delivered: R2's `task-registry workflow <ref>` — the only real gap the spec
  found — plus the `[routines.skills]` configuration layer, an issue-number
  tie-break for selection, this repository's own `docs/task-tracking.md`, and
  `/wrap-up-session` Step 8.5.
- Two handover claims checked and corrected: A4 was **not** already done by #82's
  agent (#109 shipped the `CLAUDE.md` half only), and the spec's § *Ordering* /
  AC3 amendment the handover asks for in § 5 was **already present** in the
  committed spec, so A3 needed only the code change.
- Two `[AMBIGUITY]` decisions recorded: shipped default chains follow
  `references/routines.md` rather than the spec's illustrative ini block (they
  disagree on whether `plan` runs `/build`), and AC4's on-disk skill check is
  scoped to project-*declared* chains, since checking shipped defaults would make
  `load_config` raise in every existing fixture.
- **Four assertions were found to be unfalsifiable by mutation probing and
  narrowed** — none by reading. Captured as
  `tasks/solutions/process/a-config-equal-to-its-defaults-cannot-prove-it-was-read.md`,
  `tasks/solutions/process/a-stable-sort-hides-a-missing-final-tie-break.md`, and a
  second occurrence appended to
  `tasks/solutions/process/assertion-must-be-scoped-to-the-half-it-tests.md`.
- Phase A owns AC1–AC13 and AC15; AC14/AC16 belong to Phases B and C. 37/37 test
  files green.

## 2026-09-07 — Phase A review reconciliation [15a6c29..31edf29]

- Four review passes were dispatched separately (`code-reviewer`, defensive audit,
  test coverage, adversarial critic), so their agreement promoted confidence by
  one anchor where two independently found the same defect. Two findings promoted
  that way: the missing `result_truncated` guard and the closed-issue routing.
- **The highest-value finding came from mutation probing, not from reading.** Pass
  3 claimed the AC4 traversal assertions could not fail; deleting the shape guard
  and watching all 52 assertions stay green confirmed it. The same probe found the
  wrap-up early-exit routing was prose with a prose-matching test.
- Two claims in dispatched output were checked before acting rather than taken at
  face value, and both held: `AGENTS.md` genuinely had no pointer, and
  `get_task` genuinely exists on all four providers.
- Four findings were surfaced under `owner: human` rather than applied, all
  turning on what the spec means rather than what the code does. They are written
  up in the handover's new § 11 so Phase B does not rediscover them.
- The exit-code decision worth remembering: an outage and a misconfiguration both
  used to exit 2. They are now 1 and 2, because the question a scheduler asks is
  not "did it fail" but "should I wake someone".
- The pre-push wrap-up gate recorded 12 uncovered commits, and it was right. The
  earlier session summary's fingerprint read `[40f6b5e..15a6c29, base bbef230]`;
  the gate parses the bracket contents as `<sha>..<sha>` and validates both
  endpoints as bare hex, so the annotation made the whole entry unparseable and
  the run it recorded counted as no coverage at all. The base now sits outside
  the brackets. A fingerprint is a machine-read field — annotate around it, never
  inside it.

## 2026-09-07 — Phase B / Cut 1: retire the Jira adapter and the migration engine

Branch `feat/workflow-routing-phase-b` off `f6bb43c` (Phase A, PR #111). Two
commits: `9b686fe` (the whole cut, one revertable unit) and `5cc470b` (handover).

Deleted `providers/jira.py` (437) and `registry/migrate.py` (437), plus the
configuration the Jira adapter orphaned — `DEFAULT_JIRA_*`, five `Config` fields,
`Secret`, the insecure-transport floor and its env hatch, and redaction's
`_url_credentials`. 991 lines off the scripts tree (5,539 -> 4,548).

`migrate` became `scripts/migrate-task-registry.py`, a self-contained one-shot
that imports nothing from the skill — Cut 2 deletes the `index.py` and
`reconcile.py` it used to read through, so a replacement importing them would
break one phase later. Test section 10 was repointed at it rather than deleted.

Three things the session turned up that were not in the plan:

- The Jira surface was 17 files, not the 3 the handover listed (trap 1 again).
- `--provider jira` assertions pinned `PROVIDER_CLASSES` and never reached
  `config.PROVIDERS`; caught by mutation, fixed with a config-file assertion.
- `tests/test-syncable-paths.sh` refused a `SKILL.md` naming `scripts/…`, because
  `/sync` does not copy `scripts/`. Fixed with the `<template-clone>/` prefix.

AC16 was restated as a measured delta: its 4,090 absolute came from a baseline
Phase A had already moved, and `cloc` is not installed here.

Suite: 37 files green. Trees byte-identical. Revert verified by running it.

## 2026-09-08 — Phase C / Cut 2: delete the `tasks/todo.md` sync engine

Branch `feat/workflow-routing-phase-c` off `6c5fe6f` (`master` was held by
another worktree, so the branch came from `origin/master`).

Deleted `registry/reconcile.py` (797) — `reconcile`, `publish`, `pull`,
`frontier`, `_dependency_order`, `_cycles` — and extracted its surviving read
half into `registry/detail.py` (199): `Registry`, `show`, `_render_detail`,
`_matching_task`, `_combine_task`. `COMMANDS` lost four entries; the CLI gained a
terminal `AssertionError` guard so a missing dispatch is loud.

Two modules the plan had slated for deletion survived, and both for the same
reason — a surviving reader:

- `index.py` — `show` resolves against the local index, so `Registry` reads
  through it. Three genuinely dead members went (`collect_problems`, `row_text`,
  `replace_line`); `write_text` was deleted by mistake and restored, because the
  external-reference count had excluded `save()`'s internal call.
- `upsert.py` — `_published_ref` reads the link row `_sync_index` writes, and
  `providers/local.py:86,93` overwrites `external` with a local ref, so that row
  is the only memory of a GitHub publication. Deleting the write would have
  reintroduced duplicate-issue minting.

Cut 2 therefore measured **608 LOC** (4,562 -> 3,954 against `6c5fe6f`), not the
projected 1,395. The projection was left in `specs/workflow-routing.md` with the
miss recorded beside it rather than rewritten.

Trap 1 paid a third time: the spec's 10-row caller table had every line number
moved and missed four surfaces, including a shipped, checked AC in
`specs/wrap-up-gate-and-tdd-fold.md:173` pinned live by
`tests/test-pre-push-gate.sh:227` — a banner naming a deleted command would have
shipped green.

APOSD Phase 3 returned HOLD. Its MUST-FIX ("AC-19 lost its implementation") was
partly misattributed — the duplicate-append reproduces on base `6c5fe6f` too, so
that bug is pre-existing and what this session removed was the reporting that
surfaced it. Fixed at the load seam: `IndexUnreadable` + `load_index_strict`
(`index.py:369,373`), which closes the pre-existing path as well. Also applied:
the debt banner now derives its filing id instead of asking for one, three inert
`_annotate_resolution` keys deleted, `limitations` rendered under `degraded:`.

Deferred to Cut 3, reported not applied: split the three-field `Registry` context
out of `detail.py` so the write modules stop importing the read module; drop the
unconsumed `Report` from `__init__.__all__`.

Suite: 37 files, 3317 assertions, green. 12 mutation probes; one assertion came
back vacuous and was repaired.

- Learnings captured: `tasks/solutions/process/regenerate-a-caller-list-never-inherit-one.md`,
  `tasks/solutions/architecture/a-read-and-the-write-that-feeds-it-are-one-unit.md`,
  `tasks/solutions/patterns/inspection-and-action-need-two-loaders-not-one.md`,
  `tasks/solutions/process/assertion-must-be-scoped-to-the-half-it-tests.md` (third occurrence)

### [2026-09-07] — Sweep routines shipped
- Key changes: `/sweep` producer routine (`--routine janitor|architect`) with two
  lens references; `janitor` and `architect` added to the routine contract as
  producers (`PRODUCER_ROUTINES`, refused by `select`/`claim`, run-stamp branches);
  `Task.reproduction`/`proposed_fix` carried through all three providers with
  five ordered body sections; `/debug` takes an issue ref and has an unattended
  `blocked:` exit; `/software-design-expert-review --scope tree` and the
  verification-skill source-wave fallback; six project-agnostic routine prompts
  under `wrap-up-session/references/routine-prompts/`; `/auto-improve` retired and
  every reference repointed; `task-registry` configuration gains an "Unattended
  routines" section. 13/13 plan tasks, 37 test files green.
- Quality gate (Phase 3 dispatched) applied three changes: a `_section` helper in
  the local provider, section-authoritative reproduction/proposed-fix with a
  hand-edit regression test, and a corrected `--derive-id` usage line.
- Learnings captured:
  `tasks/solutions/bugs/grep-end-of-options-before-exclude-dir-drops-the-exclusions.md`,
  `tasks/solutions/bugs/test-suite-hangs-when-stdin-is-an-open-pipe.md`,
  `tasks/solutions/architecture/managed-section-is-the-field-home-and-the-metadata-block-a-projection.md`

### [2026-09-08] — Task registry verification
- Added a project-local verify-task-registry skill and three feature maps, mirrored in both skill trees.
- Exercised actual local CLI writes and read-back through isolated PTYs; retained command/output/exit evidence after owned-runtime cleanup.
- Coverage excludes GitHub, installation, and complete agent routines; derived source/spec entry points passed after correcting an unsupported source read-back expectation during wrap-up.
- Learnings captured: updated [stdin ownership](solutions/bugs/test-suite-hangs-when-stdin-is-an-open-pipe.md).

### [2026-09-09] — Published reference fallback
- Key changes: preserved published external references through local-pending upserts; made approved publication resolve the preserved reference before provider metadata matching; added regression coverage, specification, and E2E evidence.
- Learnings captured: [local-pending upserts must preserve published references](solutions/bugs/preserve-published-refs-when-local-pending-upserts-fall-back.md).

## Session Summary — 2026-09-09 [ba11f75..9017248]
- Completed: 4 issue 117 plan tasks, including implementation, regression coverage, specification updates, verification mapping, and evidence capture.
- Pending: none.
- Carry-forward: live GitHub publication E2E remains blocked because the local verifier has no external-provider driver; the mocked-provider regression covers the approved-reference update path.

### [2026-09-09] — Maintenance heading count

- Key changes: memory maintenance and its startup reminder count canonical and
  alternate session headings; added mixed-history, boundary, and pattern-parity
  regressions. Preserved the positive-multiple-of-five cadence.
- Verification: 38 test files / 3,589 assertions passed; nine isolated live-hook
  scenarios, four mutation probes, and five dispatched review passes completed.
- Learnings captured: [History heading drift](solutions/bugs/memory-maintain-history-heading-drift.md).

### [2026-09-09] — Git bootstrap fixed, verifier waves bounded (#99–#103)
- Root cause via `/debug`: Git has no `post-init` hook, so the installer's
  template-dir hook was copied into every new repo and never executed; the
  helper behind it also hardcoded `$HOME/coding-agent-workflow` with a silent
  exit and omitted three template files. Reproduced at Level 1 in an isolated HOME.
- Replaced with an explicit entry point: `scripts/scaffold-project.sh`,
  installed under `~/.agents/bin` beside a copy of `project-template/` and
  registered as the global `git scaffold` alias; `newproject` calls it after
  `git init`. README Layer 2 and the existing-project instructions rewritten
  (overwriting `cp` block gone).
- `maintain-verification-skill` full pass: source wave batched to worker slots
  with one independent review per feature and per-feature summary accounting.
- Tests: install test evaluates `newproject` as printed, installs through a
  symlinked spaced path, diffs output against the template inventory.
  37/38 files green; `test-task-registry.sh` "approval is a floor" doctor
  assertion fails identically on the untouched HEAD (pre-existing).
- Learnings captured: `tasks/solutions/bugs/git-post-init-hook-never-fires.md`

### [2026-09-11] — system-design-planning skill

- Key changes: new `/system-design-planning` skill (upstream architecture review → HTML approval gate → one issue per slice → /build), its spec, registration, static pins; worked example run producing specs/upsert-depends-on.md with a dispatched critic pass; tests/test-tdd-retirement.sh excludes .claude/worktrees; 31 stale worktrees removed.
- Learnings captured: tasks/solutions/bugs/recursive-grep-over-dot-claude-hits-stale-worktree-checkouts.md, tasks/solutions/tooling/claude-code-bash-tool-collapses-backslash-escapes.md, tasks/solutions/process/windows-suite-failures-compare-against-a-clean-head-worktree.md

### [2026-09-12] — Routine investigation escalation

- Key changes: added a monotonic `needs-investigation` hold, additive provider
  labeling, structured blocker upserts, the validated `task-registry escalate`
  command, routine handoffs, rollout guidance, and a grounded CLI verification
  recipe. Four isolated debug-skill runs cover normal continuation,
  inconclusive reproduction, execution blocking, and post-fix verification
  blocking.
- Verification: 42 test files and 3,965 reported assertions passed; canonical
  and Claude skill trees match; retained PTY and skill-run evidence is recorded
  in `tasks/e2e-log.md` and `tasks/verification/`.
- Learnings captured: [retain blocker outcome in escalation artifact](solutions/bugs/retain-blocker-outcome-in-escalation-artifact.md).

### [2026-09-15] — /tidy skill

- Key changes: new `/tidy` harness-hygiene skill — eight read-only checks
  (inventory, refs, strays, registers, worktrees, retired, installed, suite),
  three risk tiers, Tier 0 repairs committed on a host-supplied branch, Tier 1/2
  filed through `/task-registry upsert --derive-id tidy`, one record per run in
  `tasks/sweeps/`; registered in CLAUDE.md, README and session-start; pinned in
  tests/test-doc-conventions.sh over both tree copies. Built in the shared clone
  on a branch whose PR had already merged, so the work moved to `feat/tidy-skill`
  in its own worktree at wrap-up. Suite duration on Windows filed as #136.
- Verification: bash tests/run.sh over the worktree at d6c5e5b + this change: 42 files, 35 pass, 7 fail (install-sh 1/94, routine-selectors 60/196, routine-skills 2/64, sync-retirement 47/329, task-escalation 1/62, task-registry 44/348, verification-skill-integration 2/90 — 157 assertions). Every failing file re-run in a clean detached worktree at d6c5e5b fails the same count with identical assertion names (gh resolved through PATHEXT, mktemp path forms, chmod on Windows): zero regressions. skill-invocation-chain and upstream-drift, failing at e7ab8fa, pass at this base. Guards: doc-conventions 670, parity 96, references 186, frontmatter 272, syncable-paths 10. The full run was killed at file 35 after 38 minutes and the remaining 8 files were run separately (#136). `/tidy --report` run by hand against a clean detached
  worktree at the base commit (tasks/e2e-log.md).
- Learnings captured: tasks/solutions/conventions/write-skill-prose-so-the-static-guards-can-read-it.md
  (new); tasks/solutions/process/windows-suite-failures-compare-against-a-clean-head-worktree.md
  (2026-09-15 comparison added).

### [2026-09-15] — #132 metadata parser reads the writer's span

- Key changes: `parse_metadata_block` now reads exactly the BEGIN..END pair
  `_metadata_bounds` selects for `upsert_metadata_block`, so a marker quoted in
  prose or a write interrupted before END no longer injects a phantom `parent`
  or `depends-on` into local and GitHub task reads. Review passes then found a
  third locator in the local provider's prose scan (now on `metadata_bounds`
  too) and two silent corners of "no complete pair reads as empty"; a new
  `metadata_block_state` names stray, competing and damaged bodies, both
  providers note them, and writers refuse to rewrite over a damaged or
  competing one. Regression block in
  `tests/test-task-registry.sh` § 12 covers the parser, writer/parser agreement
  with one, two and both-sided marker layouts, `task_from_metadata`, local reads
  and rewrites, and the block-state contract on both providers.
- Verification: registry suite 44/370 failing on the branch and the identical
  44/348 on clean origin/master (known Windows gh-mock and symlink failures,
  tracked in #129); full suite 8/42 files failing with the same set on master;
  canonical and Claude copies byte-identical. Four review passes and a security
  scan dispatched as separate agents.
- Learnings captured: [metadata parser read a different span than the writer owned](solutions/bugs/metadata-parser-read-a-different-span-than-the-writer-owned.md),
  [reader and writer must share one span locator](solutions/patterns/reader-and-writer-must-share-one-span-locator.md).
- Memory maintenance: heavy pass ran (25th session entry) — 80 documents, no
  schema violations, no `needs_review` flags, no stale documents, 8 tag-overlap
  pairs inspected and kept separate, glossary unchanged.

### [2026-09-15] — tidy registered as a producer routine

- Key changes: `tidy` joins `CONTRACT_ROUTINES` (branch formatter) and
  `PRODUCER_ROUTINES` (registry refuses `select`/`claim`); routines.md gains the
  `tidy` row, a `### tidy — steps` section and the Tier 0 edge row; wrap-up's
  linkage table gains `routine/tidy/<YYYYMMDD>-sweep` → `chore(tidy): <date>`;
  `references/routine-prompts/tidy.md` is the scheduler prompt, routed in the
  README with a `gh`-read checklist bullet; tidy SKILL.md now points at its host;
  glossary counts updated. Same-day follow-on to #138.
- Verification: affected files run in the worktree — routine-branch 21, routines-contract 71, sweep-routines 160, skill-parity 97, skill-frontmatter 272, skill-references 190, syncable-paths 10, doc-conventions 676, all green; routine-selectors 60/200, routine-skills 2/64 and skill-invocation-chain 4/72 fail with exactly the assertion names a clean detached worktree at 4637138 fails (the Windows gh-stub, cp1252 and grep-ordering set) — zero regressions, and every new tidy assertion passes. Full suite deferred to CI (#136).
- Learnings captured: none new (the conventions from #138 applied unchanged).

### [2026-09-16] — #123 per-issue closing keyword

- Key changes: `/debug` on issue #123 in a worktree off master. Wrap-up's
  *Draft, and issue linkage* now states the multi-issue form `Closes #A, closes #B`
  and names the failing comma-list form; new
  `.agents/skills/wrap-up-session/scripts/pr_linkage.py check` lists every
  reference a closing keyword does not reach (exit 3) and *Creating and
  re-syncing* runs it on the draft before create and on the fetched body during
  every re-sync, stale or not; the Done report's
  `PR:` line gains a `linkage repaired` alternative. Mirrored to `.claude/`.
  Tests: new `tests/test-pr-linkage.sh` (14) and three multi-issue pins per tree
  in `tests/test-routine-wrapup.sh`.
- Evidence: PR #121's `closingIssuesReferences=[99]` for a five-issue comma list;
  #100–#103 closed by hand six minutes after merge. The issue's second symptom
  (image-video-generation-pipeline PR #141, single `Closes #91`, linked but not
  closed) differs only in the merger — `app/github-actions` versus a human on the
  control PR #140 — and is recorded open, not fixed.
- Verification: full Windows suite 35/43 files green; the 8 failing files fail
  with identical assertion names on a clean export of origin/master (the #129
  set), so zero regressions.
- Learnings captured: `tasks/solutions/bugs/closing-keyword-binds-to-one-issue-reference.md`
  (fixed), `tasks/solutions/bugs/bot-merged-pr-leaves-linked-issue-open.md`
  (open); `tasks/solutions/process/windows-suite-failures-compare-against-a-clean-head-worktree.md`
  updated with the worktree-session baseline recipe.

### [2026-09-16] — /go front door

- Key changes: new `/go <goal>` skill — lane table (seven lanes), precedence
  rule, `[ROUTE]` line, one Iron Law — with five frontmatter-less playbooks under
  `lanes/`; registry consulted first for `#N`; chains resolved against either
  skill root. `tests/test-go-lanes.sh` (187 assertions) pins the file set, skill
  resolution, `fix` == `DEFAULT_ROUTINE_SKILLS["fix"]`, table-row chain ==
  playbook tokens, gate-before-`/build`, and no routine host naming `/go`.
  CLAUDE.md/README `/go` rows and the entry-point sentence; banner leads and
  closes on `/go`. `flatten`/`first_pos` moved into `tests/lib.sh`.
  `grade-skill-loads.sh` anchor fixed (inline tool schema false positive).
- Verification: three live `/go` runs (investigate, untriaged `#135` exit-2
  refusal, refactor stopping at `/plan`'s gate) and the Mode A eval (0/8 fired,
  0 misrouted — recorded, lane table unchanged) in `tasks/e2e-log.md`; full
  suite 8/43 files failing, all in the Windows gh-mock baseline with identical
  counts, zero regressions; design review dispatched — HOLD cleared by applying
  the MUST-FIX and five SHOULD-FIX. Four review passes and a security scan
  dispatched as separate agents at wrap-up.
- Learnings captured: [eval grader anchor matched the inline tool schema](solutions/bugs/eval-grader-anchor-matched-the-inline-tool-schema.md),
  [pin a twice-declared contract equal by test](solutions/patterns/pin-a-twice-declared-contract-equal-by-test.md),
  [skill description does not route organic prompts](solutions/process/skill-description-does-not-route-organic-prompts.md).
- Glossary: `lane`, `lane block` added.
### [2026-09-18] — plugin manifest: S4 verdict, version pinning, verify-evidence, one tree

- Branch `worktree-plugin-manifest` (base master `2608d0a`), 17 commits, HEAD `35adb24`. Not pushed: two
  human-owned MUST-FIX review findings hold the push gate (see below).
- Spike S4 resolved PASS on 2.1.277 after a clean-trust re-run: a settings-declared plugin installs
  when the folder is trusted and leaves only the versioned cache — never `installed_plugins.json`.
  The first FAIL was a contaminated trust dialog (invalid `C:/` url, leftover cache).
- User decisions: pinning = github source, no `ref`, `version` bumped per release (Addy Osmani's
  model); `verify` → `verify-evidence` (Claude Code bundles `verify`).
- Slices built and committed: 5b (no-`ref` pinning, cache-aware hook), 5c (rename, 24 files),
  6 (`.claude/skills/` and the parity test deleted, 30 two-tree tests collapsed, namespace sentence).
- Wrap-up: living-spec reconciliation over 15 specs; four dispatched review passes (45 findings,
  0 auto-applied at 50, 31 applied or fixed deliberately); Windows suite failing names ⊆ baseline.
- Open for the maintainer: CI-synced projects keep a frozen `.claude/skills/` (sync-template.yml
  never deletes) — filed as an OPEN row in the spec's Decisions; and the AC3 github-source re-run
  after merge.
- Learnings captured: `tasks/solutions/tooling/settings-declared-plugin-installs-at-trust-and-leaves-only-the-cache.md`,
  `tasks/solutions/process/the-trust-dialog-is-the-install-moment-so-a-contaminated-first-trust-is-a-false-negative.md`,
  `tasks/solutions/tooling/a-marketplace-ref-must-be-a-branch-or-tag-so-the-plugin-version-is-the-pin.md`.

### [2026-09-21] — grilling adoption: /grilling primitive, /grill-me front door, domain layer in /brainstorm
- Key changes: adopted Matt Pocock's `grilling` interview primitive as `/grilling` (frontier
  rounds in the `❓`/`➡️` format, facts via Scout tier, decisions to the user, confirmation
  gate, opt-out line) and `grill-me` as the stateless user-only front door
  (`disable-model-invocation: true`); `/brainstorm` Step 3 now invokes `/grilling` and carries
  a domain-modeling layer (`references/domain-modeling.md`: glossary challenge, inline
  `tasks/concepts.md` writes, three-gate architecture decisions); `mattpocock-skills` pinned in
  `.github/upstreams.json` with `LICENSE.mattpocock` and a THIRD_PARTY_NOTICES section; rows in
  CLAUDE.md, README and the session banner; `tests/test-grilling-adoption.sh` (85 assertions).
- Built on a worktree rebased onto master after #156 landed mid-build (one canonical tree,
  `jplugin` plugin, `/verify-evidence`).
- E2E: `/jplugin:grill-me` routed with the flag in place, no writes; `/brainstorm` wrote the
  sample term on run 2 after the write trigger was tightened (run 1 narrated without writing);
  `/eval` Mode A: `grilling` 5/6 FIRED, one session ran Step 3 inline without loading it.
- Quality gate HOLD (dispatched design review): six `manual`/`advisory` findings reported, none
  applied — rounds-vs-opt-out rhythm rule stated in two files, callee format restated in the
  caller, undeclared seed frontier, glossary rule stated three times, `/learn` overlap rule
  bug-track shaped, `harness: universal` proven on Claude Code only.
- Windows suite: 160/1400 failing across nine files, all reproduced with identical assertion
  names at a clean base worktree (plus one second-granularity timing flake in upstream-drift).
- Wrap-up: four dispatched review passes returned 26 findings (2 MUST-FIX, both manual: AC 4
  claimed Step 6 unchanged while it gained the vocabulary constraint; the spec's "primitive does
  not load" tell was disproved by the eval). Both fixed deliberately in the spec, the format
  restatement recorded as a `TODO(shortcut)` and an OPEN decision; 7 gated_auto test-pin fixes
  applied (98 assertions); 3 agent-owned SHOULD-FIX skipped with justification; 6 human-owned
  findings carried to the PR. Store heavy pass ran (session 30).
- Learnings captured: `tasks/solutions/patterns/a-skill-write-needs-a-concrete-trigger-and-a-visible-line.md`,
  `tasks/solutions/patterns/a-caller-that-restates-its-callees-format-makes-the-callee-optional.md`,
  `tasks/solutions/tooling/print-mode-skill-probes-on-windows-git-bash.md`; updated
  `tasks/solutions/process/windows-suite-failures-compare-against-a-clean-head-worktree.md`;
  glossary: **front door**, **frontier**, **round** added.

## 2026-09-21 — #136 Windows suite duration (/debug) → PR #166
- Baseline on clean HEAD 0de3f8a in a `/tmp` clone (a clone in the Claude scratch workspace is a virtualized AppData path the Store python3 cannot read): serial 3051 s, sync-retirement alone 1275 s, the known 9 environment-only failing files.
- Root cause by timestamped xtrace: process-bound, not Python-bound — mkdir 25 %, git 26 %, python3 20 % (launcher delta 5 %), dirname + subshell 19 % of the slowest file; per-section times uniform, no pathological section.
- Fix: tests/run.sh per-file timing, closed stdin, `--jobs N`/`TEST_JOBS`; tests/lib.sh `TEST_PYTHON` resolution and `now_ms`; sync-retirement helpers builtin-first (1275 s -> 695 s, identical results); upstream-drift bound relative to the no-op helper run plus pid liveness; codex adapter resolves bash via `shutil.which` (a bare `bash` reached WSL under a plain CPython).
- Verification: `--jobs 4` 1404 s, `--jobs 8` 936 s, 8 files failing with the baseline's assertion names; acceptance target (<10 min) not met on this machine — carried forward.
- Documents: tasks/solutions/performance/windows-suite-takes-20-to-38-minutes-because-every-process-spawn-costs-over-a-second.md, tasks/solutions/patterns/a-bash-suite-on-windows-is-process-bound-so-attribute-time-by-spawn-before-optimizing.md, process doc updated.

### [2026-09-21] — stdin hang in the pre-push-gate Banner block

- Key changes: the two Banner-block invocations of the session-start hook in
  `tests/test-pre-push-gate.sh` (lines 218 and 224) gained `</dev/null`, matching
  the sibling quote-safety call at line 262. Every other hook execution across
  `tests/*.sh` already pipes stdin from `printf`, so it closes on its own. The hook
  is unchanged. One commit, rebased onto master after #156 landed.
- Evidence: `bash tests/test-pre-push-gate.sh < <(sleep 1000)` stopped after the
  `Hook: no network or tracker command invoked` assertion with no output — the
  hook's `HOOK_INPUT=$(cat ...)` at `.claude/hooks/session-start.sh:42` waits for
  an EOF the inherited pipe never delivers.
- Review: four passes dispatched. No defects in the diff. One corroborated
  advisory for a human — `tests/run.sh` launched every suite file with inherited
  stdin, so the hang class would return if a future test added an unredirected
  hook call. Not applied here as a scope decision; resolved independently by #166,
  which landed while this PR was open and now passes `</dev/null` to every file.
- Verification: full Windows suite 35/44 files green; the 9 failing files fail with
  identical assertion names on a clean detached worktree of origin/master
  (`.claude/worktrees/base-0de3f8a`, 159 shared names), so zero regressions. The
  one extra name in this run (`test-upstream-drift.sh` process-tree deadline) is the
  known one-second-granularity timing assertion and passed on a solo re-run (64/64);
  the suite had been running concurrently with four review agents.
- Learnings captured:
  `tasks/solutions/bugs/test-inherits-open-stdin-and-the-hook-reads-it-to-eof.md`
  (fixed).

## 2026-09-22 — #106 plan slices and handover (/build → /wrap-up-session) → PR #176
- Built the seven slices of `specs/plan-slices-and-handover.md` in the worktree
  `.claude/worktrees/106` on `feat/106-plan-slices-and-handover` (base 87ff22c):
  `/slice` skill and `slice.py validate/ready/check` over a shared
  `registry/globs.py` matcher; `upsert --parent`; `/plan`, `/system-design-planning`,
  `/brainstorm`, `/yolo`, `/auto-push` ending with a build prompt instead of a `y`
  gate; `/build` filing in pre-flight, dispatching from the ready set and closing
  every slice with a check and a `> Handover:`; `/wrap-up-session` `## Handovers`;
  `CLAUDE.md` § Workflow and five glossary terms.
- Slices 1–3 and the quality-gate fixes ran inline; slices 4–6 were dispatched to
  builder-tier agents with surfaces and verbatim handovers. Every slice closed with
  a two-commit pattern (code, then plan/handover) and a checkpoint flush.
- Quality gate: Phase 1 refactor, Phase 3 dispatched HOLD → 3 MUST-FIX applied
  (seeded `[x]` rows kept, unknown blockers refused once, implicit slice in
  `check`, fenced decoy rows ignored); 1 SHOULD-FIX and 1 NITPICK reported.
- AC 15 live run in the fixture `.claude/worktrees/e2e-106`: plan session ee94098b
  ended with the build prompt and filed nothing; build session d0ac3717 filed four
  slices in pre-flight and closed each with a handover and a surface report.
  Parallel dispatch and a handover crossing a dispatch boundary were not observed —
  the slices were too small for the session to dispatch. Both sessions were routed
  by the harness to user-scope skill copies and read the project-local ones
  themselves.
- Full suite at f6e9049 (`--jobs 8`, detached worktree `106-base`): 8/47 files,
  162 failing assertions vs 159 in the baseline; the 3 new are GitHub-mock
  `upsert --parent` pins unreachable from Python on Windows (#129).
- Documents: tasks/solutions/bugs/upsert-re-rendered-a-seeded-done-row-from-the-provider-record-on-first-filing.md
  (fixed), tasks/solutions/patterns/a-live-proof-of-parallel-dispatch-needs-slices-large-enough-to-earn-an-agent.md,
  appends to tooling/print-mode-skill-probes-on-windows-git-bash.md and
  patterns/explicit-encoding-at-every-python-io-boundary.md.

## 2026-09-22 — single instruction file: merge of #176, wrap-up review, PR
- Merged origin/master (#176 plan slices and handover, dfbbe2b) into
  `feat/single-agents-file` as f1313a4. Three conflicts, all resolved for the
  retired-surface design and then re-ported: `.agents/hooks/session-start.sh` and
  `CLAUDE.md` ours; `README.md` ours re-rendered by `scripts/render-skills-table.py`
  (the `/build`, `/plan`, `/slice`, `/system-design-planning` rows came from the
  frontmatter #176 rewrote). #176's `CLAUDE.md` § Workflow rewrite (Specify /
  Slice / Build in a fresh session) landed as `AGENTS.md` § Workflow steps 2 to 4
  inside the managed block; the `/slice` registration pin moved from the three
  inventories to the one rendered `README.md` row; `/build`'s checkpoint flush and
  `slice/references/sizing.md` stopped naming `.claude/hooks/` and the two skills
  tables.
- Master's tightened contracts hit the branch too: `registry/globs.py` (#176)
  refuses brace groups, so the spec's `implementation_paths` went from 27 brace
  entries to 56 explicit ones before `spec-reconcile.py discover` would run.
- Living-spec reconciliation over the merged diff: 20 candidates — 17 updated for
  the moved surfaces (`.claude/project.md` → `AGENTS.md`, `.claude/hooks/` →
  `.agents/hooks/`, `CLAUDE.md §` → `.agents/references/`), 3 unchanged,
  `specs/separate-project-config.md` removed (its subject no longer exists; the one
  remaining mention is historical in `tasks/e2e-log.md`). The three legacy-format
  specs got factual path edits only, not a format migration.
- Review: five passes dispatched (code-reviewer ×2 lenses, critic, design, security)
  over the 95-file `origin/master...HEAD` diff → 38 findings. Applied: atomic
  `settings.json` rewrite and exact-spelling hook match in `install.sh` (the old
  `endswith("hooks/session-start.sh")` would have deleted a user's own hook), the
  `awk` status split and symlink-safe rewrite in `strip_codex_block`, marker-count
  NOTE for a malformed Codex file, `~/.claude/CLAUDE.md` moved aside as
  `CLAUDE.md.pre-plugin.bak` instead of deleted, real paths in the removal prompt;
  `sync-managed-block.py` keeps the team's text under a reused
  `## Project-Specific Rules` heading (the old code dropped the whole segment),
  treats padded markers as markers, refuses non-UTF-8 by file name, reads
  `CLAUDE.md` inside the refusal try, reports every dropped or reused section and
  every generic heading or second pointer left outside the block; the `/sync`
  settings prune matches the three template scripts by name instead of every
  `.claude/hooks/*.sh`; `/system-design-planning` Step 5 reads `finding-model.md`
  before dispatch and joins the dispatch-site pins; the banner names an orphaned
  `.claude/project.md` beside a pointer `CLAUDE.md`; the CI mirror's PR body says
  it never migrates that file. 3 SHOULD-FIX skipped with reasons, 4 NITPICKs
  skipped, 5 owner-human items reported (CI script pinning and `template_ref`
  injection, the `/tmp` sentinel, the D4 `~/.claude/CLAUDE.md` overwrite policy,
  graph staleness after pull).
- Local harness: `tests/lib.sh` now exports `PYTHONUTF8=1` — Windows CPython wrote
  em dashes as cp1252 bytes, so the new registry notice assertion (and a class of
  baseline failures) could never match a UTF-8 needle.
- Full suite on the merge (`--jobs 4`): 8/53 files, 163 failing assertions vs 159
  in the pre-merge baseline; the 3 new are the `upsert --parent` GitHub-mock pins
  (#129, Windows only) and the 4th was the encoding class above, now fixed.
  Every touched test file re-run solo after the fixes; only baseline names remain.
- Documents: tasks/solutions/patterns/port-master-edits-onto-the-successor-surface-when-a-branch-retires-one.md,
  tasks/solutions/conventions/spec-implementation-paths-accept-only-star-question-and-double-star.md,
  a superseded note on bugs/readme-skill-table-merge-conflict.md, and the
  **managed block** glossary term in `tasks/concepts.md`.

### [2026-09-23] — fewer full-suite runs
- Key changes: built #178 in four slices (filed #183, #180, #181, #182) —
  `.agents/skills/build/scripts/cached-suite.sh` reuses a green run per working
  tree and command and refuses a second concurrent suite (exit 3);
  `tests/affected.sh [--run] <base>` selects the test files a change touches and
  `tests/run.sh` takes named files; `/build` runs the full suite only at its
  cached baseline and the affected-test command at every other checkpoint;
  `/wrap-up-session`, `/yolo` and `/auto-push` run full suites through the
  cache; `AGENTS.md` § Test Commands declares `Full suite:` and `Affected tests:`.
- Quality gate: GNU-only `mv -T`, bash-4 `mapfile` and a `set -u` empty-array
  expansion replaced for macOS bash 3.2; the dispatched design review added the
  `Full suite:` declaration (the cache key hashes argv) and put affected runs
  behind the lock.
- Baseline (cddf272, Windows, serial): 8/53 files, 152 failing assertions, 2085 s.
- Learnings captured: tasks/solutions/tooling/python-exact-match-patches-miss-crlf-working-copies.md

### [2026-09-23] — Quality receipt closure
- Key changes: `receipt.py` (quality-receipt/1: fingerprint excluding `tasks/**`,
  derived verdict, check/approve, delta chains) and `/quality-gate` phases 3–6
  that write it; `closure.py`, the wrap-up closure state machine (receipt, gate,
  approve, suite, push, pr, mergeable, merge, ci, repair, deploy, record,
  partial), with every cycle bounded by a counter; `/wrap-up-session` Step 4
  reuses the receipt in place of four review passes, and Step 7 drives the
  closure loop (merge-only conflict repair, CI watch and repair, a partial run
  marks the PR draft). Six slices, filed and built (#163, refs #162).
- Quality gate: two design passes (STOP, then HOLD). Fixed: HOLD routing,
  through a new `approve` phase that re-checks the receipt; the closure run
  lifecycle (`done`, keeping `pr_open`); corrupt state and receipt handling.
  Seven SHOULD-FIX items stay unresolved in the receipt, and the HOLD was
  approved by a human.
- Baseline (Windows): affected tests 6/31 files red with 104 assertions, none
  new; WSL Ubuntu, clean clone at 5e00630: 31/31 green in 63 s.
- Learnings captured: tasks/solutions/process/a-derived-receipt-verdict-on-windows-needs-its-test-phase-run-under-linux.md,
  tasks/solutions/patterns/a-state-reset-must-keep-facts-about-the-world.md

### [2026-09-28] — Wrap-up in five named phases
- Key changes: `/wrap-up-session` SKILL.md rewritten from ~780 lines of numbered
  steps into five `##` phases (Bookkeeping, Reconcile, Gate, Ship, Done) in 300
  lines, with the lookup detail in `references/spec-reconcile.md`,
  `references/closure-actions.md` and `references/routines.md` § Wrap-up on a
  routine branch. E2E coverage moved into Reconcile, ahead of the receipt and the
  suite. Every caller cites wrap-up by § name, and a test resolves each citation
  against SKILL.md's own headings. Behavioral drift in callers fixed:
  verify-deployment merges instead of rebasing, and the code-reviewer persona,
  lane files and README no longer claim wrap-up runs review passes. Seven
  slices (#200, #201), no script behavior changed.
- Quality gate: Phases 1–3 inline (duplicate `CA_FILE`, stale step labels);
  Phase 4 dispatched, HOLD with 5 SHOULD-FIX items and 1 NITPICK, all fixed and
  re-verified by the same reviewer (GO). Receipt GO fd05ed85, nothing unresolved.
- Baseline (Windows): affected tests on 1b116e8 had 9/44 files red. Two
  failures were new: the override rows still said "MUST-FIX". c1c3133 fixed
  them, and the two files were re-run green. WSL Ubuntu, clean clone at c1c3133 with a real `gh` on PATH: 44/44
  affected and 60/60 full.
- Learnings captured: tasks/solutions/process/a-derived-receipt-verdict-on-windows-needs-its-test-phase-run-under-linux.md (WSL has no gh)
### [2026-09-30] — Codex Scout routing
- Key changes: six slices of `specs/codex-scout-routing.md` built on `codex-scout-routing-build`; versioned policy, managed Scout roles, safe install preview and legacy adoption, child cap, dispatch guidance, and read-only doctor. CLI walkthrough and conformance tests recorded in `tasks/e2e-log.md`.
- Quality correction: doctor and effective-route inspection now separate required floor overrides from observed dispatch; global reasoning-effort defaults are diagnosed and refused during install.
- Learnings captured: [A policy route is not proof of an effective Codex dispatch](solutions/bugs/policy-route-is-not-proof-of-effective-codex-dispatch.md).

### [2026-09-29] — /make-it-simpler and the simplify routine
- Key changes: new skill `/make-it-simpler` (SKILL.md 131 lines, `scripts/signals.py` ranking seven signals deterministically and read-only, `references/lens.md`, `references/safe-moves.md`); new `simplify` consumer lane, ranked ahead of `tech-debt` in `kind_precedence` across config.py, the template, docs/task-tracking.md and routines.md; `CONTRACT_ROUTINES`; routines.md steps section, two branch rows and the scope stop; `/go` precedence `fix` > `perf` > `simplify` > `refactor`; AGENTS.md names three in-session exceptions. Nine slices filed (#212–#220).
- Quality gate: Phases 1–3 inline (a silent empty ranking when git fails, now exit 2; a 5-parameter function). Phase 4 dispatched, verdict HOLD. Fixed: ranking from a subdirectory leaked fixtures (now root-relative); the signal names now live only in one DETECTORS map; lens values are pinned; headings are names only; the PR-body contract has one home. Four advisory items stay unresolved.
- Baseline (Windows): full suite on 76d1f97 had 7/60 files red. The affected run was 6/40 red, all matching the baseline by name. WSL Ubuntu at 13e56ec found 11 real failures hidden inside baseline files (label fixtures without `simplify`); after bcd2562: 40/40 affected and 61/61 full.
- Learnings captured: tasks/solutions/process/a-new-default-selector-label-must-reach-every-github-label-fixture.md

### [2026-09-29] — Visual e2e evidence
- Key changes: `/verify-evidence --scope e2e` now tries the Playwright CLI first
  (`.claude/browsers/playwright-cli.md`, pinned 0.1.22, detected with
  `command -v playwright-cli`), then Chrome MCP, then Lightpanda. A VISUAL AC
  checked with only Chrome MCP is `BLOCKED`. A VISUAL PASS needs a
  `Screenshot: tasks/e2e-artifacts/<sha>/<AC-id>.png` line, which
  `e2e_evidence.py check` enforces. `publish_evidence.py` pushes the PNGs to an
  orphan `e2e-evidence` branch; it never force-pushes and retries once on a
  rejection. Wrap-up embeds that section in the PR body. `install.sh` step 6b
  optionally installs the CLI and Chromium. Five slices (#205–#209): three were
  built in parallel (1 inline, 3 and 5 in dispatched worktrees), then 2 and 4.
- Quality gate: Phases 1–3 inline (a leaked SAFE_PATH tmpdir; the git identity
  probe ran in the CWD instead of the repo). Phase 4 was dispatched and returned
  HOLD with one MUST-FIX: the publisher defaulted to HEAD's sha after the wrap-up
  commit. That and three SHOULD-FIX items were fixed in 05c7234, and a delta
  re-review returned GO. The four remaining SHOULD-FIX items (layout owner,
  locale-dependent retry, no-sha message, hand-synced pin) and three follow-ups
  from their delta review were fixed by a builder subagent in 204992e and
  51045d1, each verified by a mutation probe. Receipt 964a2096 is GO with two
  NITPICKs open.
- Baseline: the full suite was 60/60 at b2b5634. Each slice checkpoint ran the
  affected tests green (23, 27 and 29 files).
- Learnings captured: tasks/solutions/patterns/an-artifact-keyed-by-commit-must-be-read-by-the-commit-that-produced-it.md, tasks/solutions/tooling/in-the-template-repo-follow-the-repos-skills-not-the-plugin-cache.md

### [2026-09-29] — Stale plugin check
- Key changes: session-start banner warns when the installed jplugin record is behind the marketplace clone or a matching remote ref, printing the update commands without running them (#210); tests/test-plugin-manifest.sh fails a payload change without a plugin.json version bump, and the version went to 1.2.0 (#211); README § Releasing skills states the measured `claude plugin update` behaviour.
- Quality gate: Phases 1-3 inline (only a hex gitCommitSha reaches git argv); Phase 4 dispatched, HOLD (payload list missed .agents/references, marketplace-name literals, a second reader of the drift cache), all three fixed and re-verified GO. One SHOULD-FIX (globals in the block's helpers) and two NITPICKs reported, not applied.
- Baseline (Windows): 8/60 files, 152 failures before the build; affected run 7/32 files red with 0 failures new by name.
- Learnings captured: tasks/solutions/bugs/git-show-ref-colon-path-is-rewritten-by-msys-in-git-bash-hooks.md, tasks/solutions/performance/per-field-sed-parsing-in-the-session-start-banner-costs-seconds-on-windows.md, tasks/solutions/patterns/derive-plugin-payload-coverage-from-plugin-root-reads.md
### [2026-09-30] — First /make-it-simpler run
- Key changes: `/tidy` § *Filing a Tier 2 finding* cites `/sweep` § *2. Read the backlog* instead of restating the dedupe-set and escalated-task rule (#231, specs/simplify-duplicate-rule-in-agents-skills-tidy-skill-md.md). The GitHub `simplify` label was created.
- Quality gate: Phases 1–3 inline with no findings. Phase 4 was dispatched: GO, one SHOULD-FIX applied (the kept clause now says an escalated task is hands-off), one advisory left about sweep § 2's sweep-only wording.
- Evaluation: of 190 ranked candidates the top 10 were 8 `code-red-flag` hits whose evidence is line 501; the useful hits (duplicate-rule between skills) ranked 36th or lower. Four routine labels are missing on GitHub, so claim/select refuse.

### [2026-10-01] — UI design stack
- Key changes: built the shared design source installer, dynamic catalog, stable project brief, planner and frontend approval contracts, strict opt-in 3D gate, Playwright visual check, and CI artifact publication across nine slices (#237–#245).
- Quality gate: 44 affected test files passed; structural, AI-pattern, and security phases ran inline; independent APOSD review returned GO after workflow-update and source-layout fixes; receipt 766e0c55 was GO.
- Live fixture: private [PR #1](https://github.com/Joaovsales/jplugin-ui-evidence-fixture-20261001/pull/1) passed [Actions run 36933936242](https://github.com/Joaovsales/jplugin-ui-evidence-fixture-20261001/actions/runs/36933936242) on PR head `b3bf400`; its [artifact](https://github.com/Joaovsales/jplugin-ui-evidence-fixture-20261001/actions/runs/36933936242/artifacts/11197102413) is 11,943 bytes and expires 2026-10-31T22:16:38Z.
- Learnings captured: tasks/solutions/bugs/new-ui-scaffold-was-mistaken-for-existing-ui.md

### [2026-10-01] — /make-it-simpler follow-ups
- Key changes: signals.py ranking (D27): `code-red-flag` and `over-budget` outside always-loaded files score as 1-line cues, `tasks/` is never read, `specs/` is never a `duplicate-rule` home. On this repository the top 10 went from 8 size hits to prose signals led by AGENTS.md. Also the `claim --routine simplify` fix and the new `routine-prompts/simplify.md`.
- Quality gate: Phase 4 was dispatched, verdict HOLD with 1 MUST-FIX (the routine prompt re-ran the lane that `--unattended` already owns) and 5 SHOULD-FIX, all applied. Re-check verdict GO, and its last advisory (lens promised a /tidy check that doesn't exist) was applied as well.

### [2026-10-02] — Visual-plan design study publication
- Published three standalone Codex Scout Routing design studies from this repository on a separate branch, with portable source links and sanitized local paths.
- Playwright reran desktop and mobile checks for each prototype; the full repository suite and independent privacy review passed before PR #248.

### [2026-10-06] — Lane plan-handover crossing
- Key changes: new `routines.md` § *Crossing the plan handover* maps every crossing. `/go` and the improve/refactor/babysit lanes now cite it: interactive runs stop at the build prompt, unattended runs build in place with `--file` and no `--approve`. AGENTS.md step 3 names four exceptions. In `/build`, a build run in its planning session dispatches every slice to a sub-agent. Five slices (#250–#254) were built by parallel sub-agents with central verification. Plugin bumped to 1.4.2.
- Learnings captured: [process/a-slice-verify-command-misses-repo-wide-doc-guards.md](solutions/process/a-slice-verify-command-misses-repo-wide-doc-guards.md), [tooling/slice-check-reports-sibling-slices-in-a-parallel-build.md](solutions/tooling/slice-check-reports-sibling-slices-in-a-parallel-build.md), updated [process/a-derived-receipt-verdict-on-windows-needs-its-test-phase-run-under-linux.md](solutions/process/a-derived-receipt-verdict-on-windows-needs-its-test-phase-run-under-linux.md)

### [2026-10-08] — Readable visual plans
- Key changes: the renderer reads the spec markdown alone (`plan_render.py`, stdlib, no network). It renders typed cards, SVG flow, sequence and DAG diagrams, Blockers, a readiness gate shared with `/slice readiness`, and a hash-keyed review export that `/plan` applies. The plan theme ships in `design/plan-theme/`. A Playwright check runs at 1440/390 px in light and dark, and 8 screenshots are committed for owner review. Both planners render through it, and `content-model.json` is retired. 13 slices (#256–#268).
- Quality gate: Phase 4 was dispatched and returned HOLD. Four fixes were applied and 5 SHOULD-FIX were reported. Receipt c743aa3e is STOP from the Windows baseline. WSL passed 38/38 at the same tree, and the owner overrode STOP to push.
- Design stack installed in user scope (release 7975901f) on the owner's request.
- Learnings captured: [bugs/design-stack-setup-cannot-launch-npx-on-windows.md](solutions/bugs/design-stack-setup-cannot-launch-npx-on-windows.md), [tooling/playwright-clipboard-reads-crlf-on-windows-record-writetext.md](solutions/tooling/playwright-clipboard-reads-crlf-on-windows-record-writetext.md), updated [process/a-derived-receipt-verdict-on-windows-needs-its-test-phase-run-under-linux.md](solutions/process/a-derived-receipt-verdict-on-windows-needs-its-test-phase-run-under-linux.md)

### [2026-10-09] — Review load and failure cases
- Key changes: `finding-model.md` gains a `failure:` line (capped at 50 when missing), § Expected load (Load assumed:, lookup order, six scale patterns) and § Deferrals (one shortcut rule: load, a narrower real limit, or a never-cut hole). The four review personas cite them. `code-reviewer` is rewritten with a human layer (opener, numbered findings, Verdict/Lean/Not checked) and no filler. /quality-gate Phase 3 becomes Security and Load (lens `security-scan+load`). Clean Code now says split by job, never by line count. `/tidy --check shortcuts` runs the wrap-up ledger, whose pattern now matches `/*` and `<!--`. Four review fixtures were added. Slices 1–7 (#273–#279); slice 8, the A/B, is open. Plugin bumped to 1.6.0.
- Quality gate: Phases 1–3 were inline, with 4 fixes. Phase 4 was dispatched and returned HOLD with 9 findings; 6 were fixed and re-verified GO. Receipt f6760ca5 is STOP from the Windows baseline (199 failing assertions, none new).
- Learnings captured: [patterns/merging-restated-rules-into-one-home-can-drop-a-clause.md](solutions/patterns/merging-restated-rules-into-one-home-can-drop-a-clause.md), updated [process/a-slice-verify-command-misses-repo-wide-doc-guards.md](solutions/process/a-slice-verify-command-misses-repo-wide-doc-guards.md) and [patterns/construct-retired-paths-at-runtime-to-keep-literal-sweeps-strict.md](solutions/patterns/construct-retired-paths-at-runtime-to-keep-literal-sweeps-strict.md)

### [2026-10-09] — /plan renders the visual plan
- Key changes: `/plan` Step 3, now Slice and Render, applies `/visual-plan` § Skip when trivial, runs `plan_render.py` after `/slice`, prints `✓ Visual written: <path>`, and re-renders on every re-run of Step 3; a refusal re-runs the whole step. Step 4 shows the page path. D5 in `specs/readable-visual-plans.md` is revised. Five wiring assertions in `tests/test-plan-render.sh`. Plugin bumped to 1.6.1.
- Quality gate: Phases 1–3 were inline, with 1 reflow. Phase 4 was dispatched and returned HOLD with 3 SHOULD-FIX and 2 NITPICK; all were fixed and re-verified GO.
- Learnings captured: [bugs/plan-described-the-visual-plan-but-never-rendered-it.md](solutions/bugs/plan-described-the-visual-plan-but-never-rendered-it.md)

### [2026-10-19] — /diagram over an installed Archify tool
- Key changes: `/build` of `specs/diagram-skill.md` on `claude/practical-knuth-31f2ht` (PR #290), seven slices, slices 3 and 4 dispatched to sub-agents in worktrees and cherry-picked back. New `/diagram` skill: a thin page over Archify installed as a pinned user-scope tool (tag v3.2.0, commit 208acba8), `scripts/archify.sh` (`resolve` with the tool, Node >= 18 and browser checks; `install-command`; `check-candidate`; `finalize` forwarding upstream's command after the evidence check), `scripts/check-candidate.mjs` (meta.repository at HEAD, `sources` with path and line on every primary element, the primary collection read from the install's schema). `install.sh` step 6c (sparse clone verified against the commit), `.github/upstreams.json` `kind: installed` + `--validate` in the drift checker, notices and README § Sources, `.archify/` ignored, offers in `/how` and `/plan`, a produced diagram in `/system-design-planning`, `/tidy`'s `tools` check, plugin 1.7.0. Triggerability eval as twelve fresh `claude -p` candidates (3/6 target prompts fired, 0/6 neighbours collided), description rewritten; report `tasks/eval-results/diagram-triggerability.md`.
- Quality gate: three full-scope passes. Pass 1 HOLD (five findings: two applied, three fixed as follow-ups — SDP relays the resolver's note, the `finalize` wrapper, a zombie-robust helper check). Pass 2 GO with four SHOULD-FIX (receipt HOLD by count; two fixed as follow-ups — schema-derived primary key, registry-as-oracle tests). Pass 3 GO with five findings, two applied; receipt 583e5c9b GO with three reported. Tests ran as `nobody` through the cache (root passes permission-denial tests vacuously); the clone was unshallowed.
- Learnings captured: [bugs/kill-0-counts-a-zombie-as-alive-under-a-slow-reaping-pid-1.md](solutions/bugs/kill-0-counts-a-zombie-as-alive-under-a-slow-reaping-pid-1.md), [process/a-root-container-passes-permission-denial-tests-vacuously-so-run-the-suite-unprivileged.md](solutions/process/a-root-container-passes-permission-denial-tests-vacuously-so-run-the-suite-unprivileged.md), [tooling/sub-agents-inherit-the-session-start-plugin-roster-so-eval-a-new-skill-in-fresh-processes.md](solutions/tooling/sub-agents-inherit-the-session-start-plugin-roster-so-eval-a-new-skill-in-fresh-processes.md), [process/four-unresolved-should-fix-make-a-hold-and-a-delta-receipt-inherits-them.md](solutions/process/four-unresolved-should-fix-make-a-hold-and-a-delta-receipt-inherits-them.md); updated [patterns/pin-a-twice-declared-contract-equal-by-test.md](solutions/patterns/pin-a-twice-declared-contract-equal-by-test.md) (§ The oracle is a file, not a literal)

### [2026-10-16] — HyperFrames fifth source, factory-board mod
- Key changes: `/yolo` iteration on branch `claude/mods-kanban-agent-dashboard-b0c487` (080484d..4b8f9cf). Built the `mods/factory-board/` Claude Code mod (a Kanban pane of the session's sub-agents by stage, `specs/factory-board.md`) and then, through `/plan` → `/slice` → `/build` with four slices dispatched to sub-agents, HyperFrames as a fifth `/design-stack` source (`specs/design-stack-hyperframes.md`): shallow LFS-free clone, `hyperframes:<skill>` tool entries, a four-source manifest that stays valid offline, the `hyperframes.py` opt-in/production/pinned-version guard, skill and build text, README row. The quality gate's dispatched design review returned HOLD (10 findings); eight were fixed as build work (explicit opt-in vocabulary with negation on every path, one installed-source truth through `source_paths(release, installed)`, shared `skill_entry`, a brief direction allow-list, an exhaustive engine-status mapping and an optional spawn row in the mod); the re-review returned GO. Phase 5 ran under WSL Ubuntu with the `gh` wrapper (40 affected files green).
- Learnings captured: [tooling/agent-isolation-worktrees-start-from-master-not-the-session-branch.md](solutions/tooling/agent-isolation-worktrees-start-from-master-not-the-session-branch.md), [patterns/a-keyword-opt-in-guard-needs-negative-probes-from-the-neighbouring-vocabulary.md](solutions/patterns/a-keyword-opt-in-guard-needs-negative-probes-from-the-neighbouring-vocabulary.md), [process/a-tdd-row-test-file-must-sit-inside-its-slice-surface.md](solutions/process/a-tdd-row-test-file-must-sit-inside-its-slice-surface.md), [tooling/cached-suite-keys-on-the-verbatim-command-so-parallelism-comes-from-the-environment.md](solutions/tooling/cached-suite-keys-on-the-verbatim-command-so-parallelism-comes-from-the-environment.md); updated [process/a-derived-receipt-verdict-on-windows-needs-its-test-phase-run-under-linux.md](solutions/process/a-derived-receipt-verdict-on-windows-needs-its-test-phase-run-under-linux.md)

### [2026-10-14] — Per-track overlap dimensions (#168)
- Key changes: `/learn` Step 4 now scores a candidate against its own track's dimension set. The bug set is unchanged. The knowledge set is situation (`applies_when`), claim, files or module, rule, consequence. A cross-track match scores Moderate at most. Both store READMEs carry the same rows, pinned by `tests/test-solutions-schema.sh` § Overlap dimensions. `domain-modeling.md` scores architecture decisions on the knowledge-track set and maps context/decision/reason onto it. `specs/compound-engineering-adoption.md` points to Step 4. Plugin bumped to 1.6.2.
- Quality gate: Phases 1–3 were inline with no findings. Phase 4 was dispatched and returned GO with 2 SHOULD-FIX; both were fixed and re-verified GO. Receipt d032d845 is GO, recorded from a WSL clean clone at the same tree (22/22). The Windows run of the same command failed 104 assertions, all also failing at base.
- Learnings captured: [bugs/learn-overlap-dimensions-only-fit-the-bug-track.md](solutions/bugs/learn-overlap-dimensions-only-fit-the-bug-track.md), [process/name-the-gate-outcome-file-per-session-in-the-shared-receipt-store.md](solutions/process/name-the-gate-outcome-file-per-session-in-the-shared-receipt-store.md), updated [process/a-derived-receipt-verdict-on-windows-needs-its-test-phase-run-under-linux.md](solutions/process/a-derived-receipt-verdict-on-windows-needs-its-test-phase-run-under-linux.md)

### [2026-10-14] — /memory-maintain per-track merge test
- Key changes: built on the #168 branch, then rebased onto master once #286 merged. `/memory-maintain` Phase 2 defines the **merge test**: score the pair the way `/learn` Step 4 (§ 4. Score Overlap Before Writing) scores a candidate, on its track's five dimensions, and merge only on High, which is 4–5 and so the >70% threshold restated. The light pass applies it. Step 4's cross-track cap is the only boundary: PR #287's review dropped Phase 2's same-category filter, which made the cap unreachable there and diverged from `/learn`'s write-time rule. The old "same problem, same root cause" test could never fire for a knowledge-track pair, because none of the 82 knowledge documents carries `root_cause:`. Ten assertions in `tests/test-memory-maintain-doc.sh` § Merge test, reading Step 4's heading, High band and per-track dimension count from `/learn` itself. Plugin bumped to 1.6.3, above the 1.6.2 that #286 shipped.
- Quality gate: on the stacked branch, Phase 4 (dispatched) returned GO with 4 SHOULD-FIX. 1 was applied: the label now opens the rule and is pinned inside Phase 2. 2 went to #168's PR. After the rebase onto a7a6723, Phases 1–3 were inline with no findings, and Phase 4, dispatched again, returned GO with 2 SHOULD-FIX, both reported. Receipt 9b51b974 is GO from a WSL clean clone at the same tree (23/23 affected, 72/72 full). The Windows run of the same command failed 104 assertions, all also failing at the baseline. On PR #287 both reported findings were fixed; Phase 4, dispatched on the first fix, returned GO with 2 SHOULD-FIX, and both were applied (the dimension count is pinned; the category filter is dropped). A fourth dispatch, on that result, returned GO with 1 SHOULD-FIX and 1 NITPICK, both applied: Phase 2's statement of the cross-track cap joins its other copies in `tests/test-solutions-schema.sh` § Overlap dimensions, and a clause about an impossible same-category cross-track pair is gone.
- Learnings captured: updated [patterns/pin-a-twice-declared-contract-equal-by-test.md](solutions/patterns/pin-a-twice-declared-contract-equal-by-test.md) (§ A pointer is a copy too; the light pass scored the new candidate High against it, so it was folded in rather than written as a sibling), [bugs/learn-overlap-dimensions-only-fit-the-bug-track.md](solutions/bugs/learn-overlap-dimensions-only-fit-the-bug-track.md) and [process/baseline-must-precede-tree-edits.md](solutions/process/baseline-must-precede-tree-edits.md)

### [2026-10-13] — Close what a bot merge left open
- Key changes: `task-registry closes '#<pr>'` closes each issue a merged PR links and left open, through the gated `close_task`, or exits 1 naming each one it could not close. routines.md § Issue closure happens on merge tells a `GITHUB_TOKEN` merger to run it after the merge call and to grant `issues: write`. `select` is the backstop: an open issue whose closing PR in this repository merged, with nothing else in flight and not REOPENED, is never a candidate and gets a `stranded:` line carrying the `closes` command. gh lists closing PRs without their state, so `select`'s read (`list_tasks_with_linked_prs`) looks the states up with one `gh api graphql` `nodes(ids:)` call per 100 PRs. The optional-field degradation now loops, and the exclusion is unavailable when either field is missing. Root cause: GitHub fires no closing keyword for a `GITHUB_TOKEN` merge (0/47 bot-merged links closed by their PR, 102/103 human-merged), and `issues: write` does not restore it. Plugin bumped to 1.6.4, above the 1.6.3 that #287 shipped.
- Quality gate: Phases 1–3 were inline. Phase 4 was dispatched three times. The first pass, on the `closes` command, raised the backstop as a MUST-FIX. On the backstop (8975c8a) it returned HOLD with 2 MUST-FIX and 3 SHOULD-FIX; those were fixed in 7756cee and re-verified GO, and 1 NITPICK and a docstring were then applied. Two SHOULD-FIX were reported and not applied. Receipt aa5f1c97 is STOP from the Windows baseline: 104 failing assertions, none new by name. WSL Ubuntu ran 25/25 affected files green at the same tree (b126845e).
- Live, read-only: the backstop names the stranded issues image-video #94, #101, #155, #156 and private-knowledge-base #86.
- Learnings captured: [tooling/gh-closing-pr-references-carry-no-pr-state.md](solutions/tooling/gh-closing-pr-references-carry-no-pr-state.md), [patterns/a-degrade-once-path-breaks-when-a-second-optional-field-joins.md](solutions/patterns/a-degrade-once-path-breaks-when-a-second-optional-field-joins.md), updated [bugs/bot-merged-pr-leaves-linked-issue-open.md](solutions/bugs/bot-merged-pr-leaves-linked-issue-open.md)

### [2026-10-19] — session-viz mod built
- Key changes: `mods/session-viz/` — a Claude Code function-hooks mod drawing one `Session` pane (Phase · Plan · Agents · Gates · drill-down) and the `viz · …` status line from `$.state` atoms, observe-only; five slices of `specs/session-viz-mod.md` (#299–#303) built in one session, slice 1 inline and slices 2–5 by four parallel `backend-developer` agents in scratchpad copies; `claude plugin validate` and 16 harness tests green on 2.1.303; the mod hot-reloaded into the build session from `~/.claude/dev-mods/`.
- Quality gate: Phases 1–3 inline (three structural fixes), Phase 4 dispatched — HOLD with nine findings, six applied under the Apply Gate, one refuted by the engine types, two left with owners; re-verdict GO. Receipt ac52a67b STOP on tests exit 1: the affected run fails the same 111 assertions as the baseline on this Windows machine, none new. The wrap-up re-entered the gate once after spec reconciliation (receipt bdeeb22c STOP: design HOLD — the overloaded `null` in `readReceipt`, the `dropped` field outside the contract, two `prompt.submit` owners for the spec, the `Receipt | 'unreadable' | null` sentinel, the by-convention status refresh — tests exit 1 on the same 111); one gated fix applied. Not pushed.
- Learnings captured: [tooling/declare-atoms-per-file-and-match-every-shared-event-hook-in-a-claude-code-mod.md](solutions/tooling/declare-atoms-per-file-and-match-every-shared-event-hook-in-a-claude-code-mod.md), [process/dispatch-disjoint-slices-in-scratchpad-copies-and-verify-centrally.md](solutions/process/dispatch-disjoint-slices-in-scratchpad-copies-and-verify-centrally.md), [process/anchor-plan-index-inserts-on-the-plan-block.md](solutions/process/anchor-plan-index-inserts-on-the-plan-block.md).

### [2026-10-19] — GitHub over REST in sandboxes
- Key changes: the task registry's GitHub provider and the wrap-up pull-request path call GitHub only through `gh api` REST routes (specs/github-rest-in-sandboxes.md, #292–#298). Reachability is `gh api user` succeeding; reads page `issues`, `labels` and each candidate's `issues/{n}/timeline`; writes travel as JSON on stdin (`--input -`). The linked-PR exclusion reads each candidate's `cross-referenced` timeline events after the kind and claim filters, refuses on a timeline past `TIMELINE_LIMIT`, and the stranded check and `closes '#N'` share one closing-keyword parser over the PR body — no GraphQL, no `gh` 2.73 floor. `gh_pr.py` (`create`, `view`, `edit`, `ready`, `checks`, `mergeable`) replaces every `gh pr` in the wrap-up skill; `ready` posts to the `ccr/` routes and falls back to `gh pr ready` only on a 404. The `gh` fixture mock is `gh api`-only. Five specs reconciled (`category-routines`, `quality-receipt-closure`, `upsert-depends-on`, `lane-catalogue`, `visual-e2e-evidence`).
- Quality gate: Phases 1–3 inline (one security fix: `gh_pr.py` validates the number and quotes the branch). Phase 4 dispatched, GO; four review follow-ups applied, five findings carried to `tasks/backlog.md`. Receipt 7b3f8c4e is GO from a WSL run of the affected set (32/32 files) on the identical tree; the Windows run fails only mock-backed assertions the Python-called mock cannot reach (#129).
- Learnings captured: updated [tooling/gh-closing-pr-references-carry-no-pr-state.md](solutions/tooling/gh-closing-pr-references-carry-no-pr-state.md), [process/a-token-rename-must-grep-every-test-that-pins-the-old-token.md](solutions/process/a-token-rename-must-grep-every-test-that-pins-the-old-token.md)

### [2026-10-20] — simplify routine: brainstorm citation drift (#326)
- Key changes: `/make-it-simpler --unattended` ranked the tree at 2da4eab. Deep review dropped every `enforced-prose`, `doc-script-contradiction` and `duplicate-rule` cue in the top ten, because each was a test pin, a flag that belongs to a skill and not to the named script, or a contract restated on purpose. It filed and built the one fact signal: `/brainstorm` cited `/plan` § *Write the Spec*, a heading that does not exist. The citation now names § *2. Write the Spec (MUST persist to disk)*. Behavior changes: none.
- Quality gate: Phases 1–4 inline, no findings; receipt 235a124a GO; affected set 21/21 green before and after.
- Learnings captured: [process/an-enforced-prose-cue-on-a-test-pinned-line-is-a-pin-not-bulk.md](solutions/process/an-enforced-prose-cue-on-a-test-pinned-line-is-a-pin-not-bulk.md)

### [2026-10-21] — pre-push wrap-up gate false positive
- Key changes: `.agents/git-hooks/pre-push` reported every code commit of a push as `WRAP-UP GAP` and wrote `tasks/wrap-up-debt.md` whenever a `## Session Summary — <date> [a..b]` range covered two or more commits (reported from `Joaovsales/personal-website`, 2026-10-20: 14 code commits inside a valid range, all uncovered). Root cause: the covered list was `git rev-list` output, one SHA per line, and the membership test was a `case` pattern needing a space on both sides — a `case` word is never field-split, so only a one-commit range ever matched, which is exactly the range the existing "Covered" test used. Fix: the membership test word-splits the list, so no producer has to know the delimiter. A bracket group holding a date (`[YYYY-MM-DD]`, the form the skill documents) is skipped instead of being named unparseable on every push. Two regression fixtures (a three-commit covered range; a bracketed date), both failing on the previous hook; `commit_wrapup` and `assert_no_ledger` helpers replace five and three repeated blocks. Branch `claude/pre-push-gate-covered-list-682373`.
- Quality gate: Phases 1–3 inline with no findings. Phase 4 dispatched, GO with 3 SHOULD-FIX (all applied: the consumer-side membership test over the first draft's producer-side `tr`, and the two fixture helpers) and 1 NITPICK reported — the heading grammar is now spelled in four places that disagree on the date's brackets. A `grep -qx` pipe was rejected for the membership test: under pipefail an early `grep -q` exit can return printf's SIGPIPE once the list outgrows the pipe buffer. Receipt 01d33db6 GO, policy qg1-b803d96b; affected tests 55/55.
- Learnings captured: [bugs/pre-push-wrap-up-gate-never-matches-a-multi-commit-range.md](solutions/bugs/pre-push-wrap-up-gate-never-matches-a-multi-commit-range.md)

### [2026-10-21] — Visual plan rendered by /slice
- Key changes: the visual-plan render moved from `/plan` Step 3 into `/slice`'s propose phase as Step 6 — after the readiness gate, under `/visual-plan`'s skip gate, with `✓ Visual written:` in the required output — so a standalone `/slice <spec>` run (the change-request loop, or a button reply that re-runs it) lands the Build Order and the page together. `/plan` Step 3 is now the `/slice` call alone; `/system-design-planning` Step 6 is unchanged, since it re-renders after the self-review and critic edits. The wiring pins in `tests/test-plan-render.sh` moved to `/slice`'s propose section with a negative pin that `/plan` renders nothing itself; the slice token list in `tests/test-doc-conventions.sh` gained the two output lines. `specs/readable-visual-plans.md` D5 and `specs/plan-slices-and-handover.md` D2 revised; README flow line and skills table; plugin 1.7.2. Found when a `/slice` run from a button reply in the test-suite-aposd planning session produced no page.
- Learnings captured: [bugs/a-render-step-owned-by-the-caller-leaves-a-standalone-slice-run-without-its-page.md](solutions/bugs/a-render-step-owned-by-the-caller-leaves-a-standalone-slice-run-without-its-page.md); updated [bugs/plan-described-the-visual-plan-but-never-rendered-it.md](solutions/bugs/plan-described-the-visual-plan-but-never-rendered-it.md)

### [2026-10-21] — read-shunt baseline built
- Key changes: `specs/read-shunt-baseline.md` built in eight slices (#348–#355) on `claude/read-shunt-baseline-build-27c746`: `read_transcript.py` as the one session-JSONL parser (whole/ranged/excluded Reads, bare shell reads, sub-agent and sidechain markers, exit-2 drift; the real root's null-`toolUseResult` shapes classified from numbered text or excluded as notes), `read-incidence.py` and the committed baseline over 296 sessions — whole-file large reads 5.2% of parent tool-result bytes, median share 0.0%, **not worth gating** by D11; bare shell reads 28.9% — `grade-read-shunt.py` with paired per-task means over a runner-neutral results layout, the eleven-case `evals/read-shunt` suite from one seeded `fixture_gen.py`, /eval Mode C, PR #128 closed as superseded with its three learnings ported, and a one-run smoke through `claude plugin eval` (a `Bash` grant is refused on Windows; the second attempt graded into one row). Six `[AMBIGUITY]` decisions surfaced; three `[SURFACE]` lines.
- Quality gate: Phases 1–3 inline (three fixes). Phase 4 dispatched, GO with eight findings — three `gated_auto` applied, five SHOULD-FIX and the Phase 1 parameter-count finding reported with owners. Receipt 96f14a60 (policy qg1-b803d96b): the Windows affected run on the same fingerprint exited 1 with 13/46 files failing, every failure name also failing on the base commit e7c14eb (13 short files re-run in a detached worktree, the three long ones over 1.3–3.5 h under load); the receipt's test record is the WSL Ubuntu run of the identical tree d34e6965 — 46/46 affected files in 99 s, 79/79 full suite in 105 s at 4 jobs. Verdict HOLD: six unresolved SHOULD-FIX (the >3 rule), design GO, no MUST-FIX — awaiting approval. A first 12-job Linux pass left two artifacts, not defects: the run's own log inside the clone tripped sweep-routines AC9, and solutions-schema's real-store check raced a sibling test.
- Learnings captured: [patterns/classify-a-null-result-read-from-its-numbered-text-and-count-the-block-the-parent-received.md](solutions/patterns/classify-a-null-result-read-from-its-numbered-text-and-count-the-block-the-parent-received.md), [tooling/claude-plugin-eval-on-windows-refuses-bash-and-keeps-transcripts-only-under-keep-temp.md](solutions/tooling/claude-plugin-eval-on-windows-refuses-bash-and-keeps-transcripts-only-under-keep-temp.md); updated [process/a-derived-receipt-verdict-on-windows-needs-its-test-phase-run-under-linux.md](solutions/process/a-derived-receipt-verdict-on-windows-needs-its-test-phase-run-under-linux.md). Glossary: read-shunt, routing-around, whole-file large read.

### [2026-10-23] — read-shunt HOLD findings fixed, gate GO
- Key changes: the HOLD receipt d0e54862 was not approved; two forked sub-agents fixed its five recorded SHOULD-FIX (31b1863: shunt-log reader in the parser and the arranged copy, result-time classification with size-only `ToolResult`, the two frames named apart, sub-agent tokens `0` without a dispatch, `Bound` per promised quantity; the spec's Edge Cases name the repeated-tool-use shapes and the token rule, D7 names the reader). The tenth full-scope gate pass found four SHOULD-FIX on that code — the result-before-use ordering the classification relied on without checking it, the run-level token source that dropped a call's transcript when another call carried counters, the `subagent_reads` name shared by a method and a field with different filters, and a string-suffix path match in `find_shunt_log` — all applied by a Sonnet builder (6d2bed9) and verified by resuming the same reviewer for a scoped re-check, which returned GO with two cosmetic NITPICKs, applied (13368f9). `read-incidence.py` over the real root gives identical rows for all 304 sessions under the pre- and post-change parser, so no baseline figure moved.
- Quality gate: receipt 004334e8 GO (policy qg1-b803d96b) on tree 3f287c0c — Phases 1–3 inline (one simplification), Phase 4 dispatched: HOLD with four SHOULD-FIX and two NITPICK on the full pass, GO with two NITPICK on the resumed reviewer's scoped re-check, all six SHOULD-FIX and four NITPICK applied; eight NITPICK recorded. Tests: affected 48/48 green under WSL on the receipt's tree, full suite 79/79 green serially (TEST_JOBS=1, 382 s) after two six-job runs each failed only tests/test-solutions-schema.sh on an untouched document with a different violation — the load flake, recorded in memory. The Windows cached-suite lock was free this time, but the Windows affected run is known to fail on the gh-mock files (#129), so Phase 5 and the full suite ran on Linux as on 2026-10-22.
- Closure repair 1: PR #361 reported `conflicting`; `origin/master` (c9f429a) merged in with four `tasks/` register conflicts taken as the union (03f545c). The merged tree's full suite failed `tests/test-lib.sh` § invariants on the three eval test files — presence/absence echo encoding, `mktemp -d`, per-file `PYTHON*` exports — so they moved to the library primitives (f202176). Delta receipt c9ff20b4 GO (parent 004334e8) over the four changed test files; the resumed delta reviewer returned GO on both scoped re-checks; Linux serial affected 56/56, full 94/94.
- Learnings captured: [process/resume-the-reviewer-for-a-scoped-re-check-instead-of-another-full-pass.md](solutions/process/resume-the-reviewer-for-a-scoped-re-check-instead-of-another-full-pass.md) — nine full passes each surfaced new findings while one scoped re-check by the resumed reviewer converged in a round.

### [2026-10-22] — read-shunt design findings resolved
- Key changes: the HOLD receipt 96f14a60 was not approved; its six SHOULD-FIX findings were fixed by a Sonnet builder and re-gated at full scope (the branch pointer named an unapproved HOLD, so `receipt.py check` printed `stale missing`); each of the next seven passes found more on the code the previous fixes touched — two MUST-FIX among them (the arrange step resolved a run's temp home by probing for `config/`, so two runs pointed at one home wrote one transcript under two outcomes; the parser let a trailing inline sidechain assistant turn overwrite the parent's final context and counted a sidechain compaction as the parent's), plus one the re-measurement after a denominator change exposed (one tool use in ten in the real root is an `api-request-blob` copy or a re-logged record, counted as a call of its own; every baseline count was inflated by about a sixth, the verdict was not) — and each round landed as one commit (63dd565..9c4a100) before the next review. Fifty-nine design findings in all; forty-nine fixed, ten recorded on the spec-reconciliation task (three SHOULD-FIX by design — hook-dependent log shape, memory upgrade path, two frames of reference — and the ninth pass's two on the grader's `None` semantics and the fixture promise grammar). The shell-grammar fix re-measured over the real root: shell reads 5679 → 5765, shell bytes 14.8 → 15.4 MB (29.0% → 30.1%), whole-file large unchanged, verdict unchanged.
- Quality gate: receipt d0e54862 HOLD (policy qg1-b803d96b) on tree 26850a55 — design GO, five SHOULD-FIX recorded, affected 48/48 and full 79/79 green under WSL. The ninth gate pass returned GO with two further SHOULD-FIX on code earlier passes had not flagged (the grader's `None` for sub-agent tokens, the fixture promise grammar), so iteration stopped there; those two plus the three recorded by design make five unresolved SHOULD-FIX, one over the receipt's HOLD line, and the approve-hold step is the user's. After that review the WSL suite exposed a Linux-only ordering defect — `iter_sessions` walked project directories unsorted — fixed in 63a5b2b (one `dirnames.sort()`, no re-review) and re-run green. Quality receipt: minted after the Phase 5 run on this tree (see the history entry for its fingerprint); by count it derives HOLD — five SHOULD-FIX recorded, design verdict GO — and waits on the approve-hold decision.
- Learnings captured: [process/four-unresolved-should-fix-make-a-hold-and-a-delta-receipt-inherits-them.md](solutions/process/four-unresolved-should-fix-make-a-hold-and-a-delta-receipt-inherits-them.md) updated — `receipt.py check` itself routes a fixed HOLD to full scope (`stale missing`, because the branch pointer names an unapproved HOLD whose chain is invalid), and each full pass surfaces new findings, so budget for more than one; new: [tooling/claude-code-transcripts-repeat-tool-uses-in-api-request-blob-records.md](solutions/tooling/claude-code-transcripts-repeat-tool-uses-in-api-request-blob-records.md) — a transcript parser must read only assistant/user/system records and absorb a tool-use id once.

### [2026-10-21] — test-suite-aposd build and gate
- Key changes: `/build` for `specs/test-suite-aposd.md`, 12 slices (#336–#347) on branch `claude/test-suite-aposd-build-14b7ef`: `tests/lib.sh` as a deep module (`fixture_dir`/`fixture_repo`/`fixture_copy`, `run`, `assert_exit`/`assert_refused`/`assert_true`/`assert_false`/`assert_file_exists`/`assert_file_absent`/`assert_sweep_empty`, `under_test`/`py_module`, `skip`, `pass`/`fail` as the only counter writers, `finish` failing zero assertions, the `XFAIL`/`XPASS` platform baseline, `begin_case`/`end_case` with `TEST_CASE`); `tests/affected.sh` prefix-matches `under_test` literals; `run.sh` per-file `timeout` and the `ASSERTIONS:` summary; `cached-suite.sh` keys on the environment; `tests.yml` with `TEST_JOBS=4 REQUIRE_ALL=1 REQUIRE_BROWSER=1` and playwright+chromium; every test file migrated (29 added, 2 removed, 65 modified; `test-task-registry.sh` → 7 pieces, `test-sync-retirement.sh` → 6); `tests/expected-failures.txt` with 289 Windows rows (#129/#203/#269); plugin 1.7.3. Slices ran in parallel worktrees (sonnet agents), verified centrally on a WSL clone (final Linux run: 91 files, 7178 passed, 0 failed). `origin/master` merged mid-build (plugin 1.7.2, the `/slice` render move).
- Quality gate: Phases 1–3 inline (applied: `end_case` pass-through inlined, `run_file` comment); Phase 4 dispatched, GO with 8 SHOULD-FIX reported and 3 NITPICK applied (case counts as deltas, `run_file --stream`, `new_fixture`→`store_project` in test-migrate-learning-store.sh); one finding (dead `|| exit 143` guards) refuted — every builder runs in a command substitution. Phase 5 on Windows: first run red on the gh-auth rows (host `gh` logged in) → STOP receipt b0ecf2d2 → baseline reconciled (4 rows out, 4 in, under a gh-auth cause comment) → second run 91 files, 6885 passed, 0 failed, 289 xfail → receipt aeaef114 **HOLD** by count (8 SHOULD-FIX), policy qg1-b803d96b. D3 replaced pins: 29.
- Learnings captured: [conventions/a-fixture-builder-run-in-a-command-substitution-keeps-its-exit-143-guard.md](solutions/conventions/a-fixture-builder-run-in-a-command-substitution-keeps-its-exit-143-guard.md); updated [process/a-derived-receipt-verdict-on-windows-needs-its-test-phase-run-under-linux.md](solutions/process/a-derived-receipt-verdict-on-windows-needs-its-test-phase-run-under-linux.md) (D2 correction) and [process/four-unresolved-should-fix-make-a-hold-and-a-delta-receipt-inherits-them.md](solutions/process/four-unresolved-should-fix-make-a-hold-and-a-delta-receipt-inherits-them.md)

### [2026-10-21] — APOSD-first build, design mode reverted
- Key changes: built `specs/aposd-first-build.md` slices 1–14 (#311–#324) — a plan block of bare slice headers under one feature issue upserted by `/build` pre-flight, `/slice --file` removed, every slice dispatched to a sub-agent, one home for TDD in `/tdd` (called by `/build` and `/debug`), `build/SKILL.md` held at 600 lines, the `test-engineer` persona with a `/quality-gate` Phase 5 test-adequacy review, the gate wording fixes (decision comments kept, shallow-interface parameter rule, boundary moves never `gated_auto`, R2/R10 per the book), and the `tests/fixtures/build-eval/` A/B fixtures. The AC17 Mode B eval ran two rounds (8 runs each); round 1 failed on routing (1 of 4 design runs routed), round 2 after the routing fix met equal AC coverage at 3.09× cost with no fewer design findings, so the owner chose revert: the freeze check, the design-mode loop, `ready`'s `mode=` and the persona's Write job were removed (66dba11, spec D23). Tech debt filed as #328–#331.
- Learnings captured: [tooling/build-eval-run-directories-need-the-arms-agents-tree.md](solutions/tooling/build-eval-run-directories-need-the-arms-agents-tree.md), [patterns/a-second-skill-path-loses-to-the-default-unless-routed-first.md](solutions/patterns/a-second-skill-path-loses-to-the-default-unless-routed-first.md), [process/a-pre-registered-keep-or-revert-rule-settles-a-costly-feature.md](solutions/process/a-pre-registered-keep-or-revert-rule-settles-a-costly-feature.md)

### [2026-10-22] — test-suite-aposd: design findings fixed, host-state rows skipped, re-gated
- Key changes: the user chose "fix first" over approving receipt aeaef114 (HOLD by count). A `sonnet` `backend-developer` fixed the seven agent-owned SHOULD-FIX findings in one dispatch and two of the second pass's five in another (21dafea): a filtered `begin_case` opens no case (the `if begin_case …; then …; fi` wrap is the one form, `end_case` a no-op with no case open, `_CASE_ON` gone); one trailer grammar (`tests/run.sh` `tally` parses only the library's, a file exiting 0 without it is `FAIL <file>: no assertion trailer`; the two Python in-process files fold unittest verdicts through `pass`/`fail`); `py_module` prints the directory like `under_test`, or assigns `<var>` in the file's shell (12 files lose `${PYTHONPATH%%:*}`); the declaration grammar lives once in `tests/affected.sh`, queried through `--declared` and `--covering`; the AC-17 suite-wide sweeps live once in `tests/test-lib.sh` § invariants (four stray `PYTHONDONTWRITEBYTECODE=1` prefixes removed); `fail <message> [<actual>]` is the one public form over `_fail_count`/`_fail_detail`/`_fail_value`, a third argument stops the file; `assert_sweep_empty … -- <grep args> -- <roots>` passes grep its arguments verbatim; the seven `sed -i '$d'` seed edits became seed variants under `tests/fixtures/task-registry/`. Then the host-state rows: `test-task-registry-config.sh` probes for the gh mock and `skip`s its github rows when Python runs the host's gh (8fb5bf9); eight config rows left the baseline (289 → 281).
- Quality gate: full scope again (an unapproved HOLD is no parent — `receipt.py` `_link_valid`); Phases 1–3 inline, Phase 4 dispatched (GO, five SHOULD-FIX: two fixed in-run, three carried); Phase 5 `bash tests/affected.sh --run e7c14eb3…` on Windows: first run red on the gh-auth rows under load (STOP receipt e93897dc), second run green after the probe-and-skip; receipt 032af75c **GO**, policy qg1-b803d96b; unresolved: 3 SHOULD-FIX (run's merged capture and the fixture primitives' wrapping idiom, owner agent; the per-piece preambles, owner human) and 3 NITPICK. Linux (WSL, 21dafea): 91 files, 7208 passed, 0 failed, 122 s.
- Learnings captured: updated [process/four-unresolved-should-fix-make-a-hold-and-a-delta-receipt-inherits-them.md](solutions/process/four-unresolved-should-fix-make-a-hold-and-a-delta-receipt-inherits-them.md) (§ What "fix first" costs) and [process/a-derived-receipt-verdict-on-windows-needs-its-test-phase-run-under-linux.md](solutions/process/a-derived-receipt-verdict-on-windows-needs-its-test-phase-run-under-linux.md) (host-state rows → probe and skip).

### [2026-10-22] — test-suite-aposd: closure repair 1 (CI's REQUIRE_ALL reached the fixture sub-runs)
- Key changes: PR #356's first CI run failed 3 of 7223 assertions, all of them fixture sub-runs that assert what a skipping file does *without* `REQUIRE_ALL` while inheriting CI's `REQUIRE_ALL=1`. `run_case` (test-lib.sh) now runs its case through `env -u REQUIRE_ALL -u REQUIRE_BROWSER`, taking leading `VAR=value` arguments for the cases that want a knob set; `run_box` (test-run-sh.sh) does the same for the 19 fixture-suite and plan-page sub-runs, replacing four hand-written `env -u` sites in two spellings. Nothing in `tests/lib.sh` or `tests/run.sh` changed; AC 2 and AC 14 keep their pins (`run_case REQUIRE_ALL=1 …`, `run_box REQUIRE_ALL=1 …`).
- Quality gate: delta scope (the two test files), parent 032af75c; Phases 1–3 inline, Phase 4 dispatched (GO; one SHOULD-FIX applied in the main context, one NITPICK dissolved); Phase 5 `bash tests/affected.sh --run e7c14eb3…` (the whole suite, since the branch changes the runner); receipt 1e5819b9 **GO** (policy qg1-b803d96b) Phase 5 ran twice on Windows: the first attempt left `TEST_FILE_TIMEOUT` at its 300 s default and seven slow files were killed by the cap under the six-job load (0 assertion failures); the second, with the 10800 s cap the earlier Windows runs used, was green in 1860 s (91 files, 6909 passed, 281 xfail, 2 skipped). The same two files pass under WSL Linux with `REQUIRE_ALL=1 REQUIRE_BROWSER=1` exported.
- Learnings captured: [bugs/fixture-sub-runs-inherit-the-ci-environment-so-the-sub-run-helper-scrubs-it.md](solutions/bugs/fixture-sub-runs-inherit-the-ci-environment-so-the-sub-run-helper-scrubs-it.md).

### [2026-10-25] — Pi model fleet repointed to DeepSeek, Ceiling migrated to `"model": "inherit"`
- Key changes: started from a question about how the Hermes `jev-*` plugins route models through OpenRouter (`~/.hermes/hermes-agent/plugin-catalog/jev-effort-router.yaml` and `kfchow-llm-value-router.yaml` rewrite an outgoing request's model and effort per turn from a `typesafe/jev` classifier call; none installed here) and ended in the project's own routing tables. The live `~/.pi/agent/settings.json` turned out to be two generations ahead of `AGENTS.md` and `PI_SETUP.md` — all OpenAI (`gpt-6-astra`/`gpt-5.6-sol`/`gpt-5.6-luna`) rather than the documented kimi/qwen/glm fleet. Repointed it (plus `presets.json`, `PI_SETUP.md`, `~/.pi/agent/AGENTS.md`) onto `deepseek-v4.1-flash` for the session default and read-heavy roles, `deepseek-v4-flash` for write-heavy builders and the debugger with a `deepseek-v4-pro` fallback, and `deepseek-v4-pro` for planner/oracle/critic: planner input cost fell 48×, output 119×. Then migrated the three plain-Ceiling reviewers to `"model": "inherit"` — `pi-subagents` 0.82.1 resolves that literal to the parent session model (`bundle/chunk-CIZQXJ5Q.js:7104`, `:7332`), so Pi finally has the real Ceiling that `.agents/references/model-routing.md` claimed only Claude Code could express; `critic` stays pinned because a directive cannot express its planner floor.
- Quality gate: full scope; Phases 1–3 inline, Phase 4 inline (no promotion — lost corroboration: the APOSD pass shares this context's priors, so its agreement with Phases 1–3 is one perspective repeated). One Phase 1 finding applied — `SWEEP_CTL` documented as shared by § 8b/§ 9/§ 11 rather than restructured, since § 9 already consumed it from § 8b and the coupling is pre-existing. Phase 5 `bash tests/affected.sh --run ba11f75` (the declaration selects the whole suite on this branch): 91 files, 7226 passed, 0 failed, 0 xfail, 144 s. Receipt 2e57f465 **GO**, policy qg1-b8f4dc32, 2 SHOULD-FIX and 2 NITPICK unresolved. The new § 11 guard was verified by negative control: appending `model: inherit` to `.agents/agents/code-reviewer.md` fails 2 assertions, and restoring it returns 95/0. The full suite then caught what the affected run could not: `.agents/references` is one of `tests/test-plugin-manifest.sh`'s `PAYLOAD_PATHS`, so the guard demanded a version bump — and being computed against the merge base, it passed while the payload change was uncommitted and failed only once committed. `.claude-plugin/plugin.json` 1.7.3 → 1.7.4 in the same commit, the tree re-gated at delta scope on that one file: receipt 6988ef57 **GO** (policy qg1-b8f4dc32, parent 2e57f465), and the full suite green on the final tree at 91 files, 7226 passed, 0 failed.
- Learnings captured: [conventions/pi-expresses-ceiling-as-model-inherit-not-a-pinned-model.md](solutions/conventions/pi-expresses-ceiling-as-model-inherit-not-a-pinned-model.md); [bugs/a-quote-in-a-single-quoted-grep-pattern-opens-a-string-that-never-closes.md](solutions/bugs/a-quote-in-a-single-quoted-grep-pattern-opens-a-string-that-never-closes.md); [bugs/a-stale-local-base-branch-inflates-every-range-the-harness-derives.md](solutions/bugs/a-stale-local-base-branch-inflates-every-range-the-harness-derives.md)

### [2026-10-25] — jev-routing: conflict repair, and a removed config field that disabled every subagent
- Key changes: PR #366 went `CONFLICTING` when master advanced five commits (#363/#364). One conflicted file, `tasks/todo.md`, one cause: master's `simplify` session and this one each appended a `## Session Summary` at the end, so both were kept — master's plan block and summary first, then this session's — and the merge was committed rather than rebased, because the branch is on origin and rewriting its history would break every clone that has it. The merge also carried the second problem: `~/.pi/agent/settings.json` had `fallbackModels` on `backend-developer`, `frontend-developer` and `code-debugger`, and `pi-subagents` 0.82.1 removed that field and throws on it inside `parseBuiltinOverrideEntry` — which runs in `discoverAgents`, so the throw aborted agent discovery and every dispatch in the session failed, not just the three overrides. Each override now names one model, checked against the parser's allowlist. The repository documented the field in four places and this session had added two of them, so all four are corrected and `PI_SETUP.md` now records why a provider error is returned rather than retried elsewhere. Removing the fallback also exposed a gap this session had papered over: the debugger's second rung is raised by switching models, and with no fallback field the only mechanism is a per-run `model` on the dispatch, now documented in `/build` § *Escalation ladder* and named there as the single sanctioned exception to "no per-call model params".
- Quality gate: delta scope on `.agents/skills/build/SKILL.md` and `PI_SETUP.md` after the merge, parent 0f32acb5; receipt 2d8dc9d5 **GO** (policy qg1-b8f4dc32). Affected tests 49 files, 4758 passed, 0 failed; full suite 91 files, 7230 passed, 0 failed. CI green on `e37efca`, `mergeStateStatus=CLEAN`.
- Defect found in the repair itself: `a0bd6ad` is a merge commit, so it committed the index — and only `tasks/todo.md` had been staged to resolve the conflict. The `fallbackModels` corrections were written before that commit and never added, so the pushed commit carried the fix in its message and not in its content, while the receipt (which hashes the working tree) reported `valid` throughout. `e37efca` ships both files unchanged from what the receipt reviewed. `git status --short` after a merge commit is the check that catches it.
- Learnings captured: [bugs/a-merge-commit-commits-only-the-index-so-unstaged-edits-do-not-ship.md](solutions/bugs/a-merge-commit-commits-only-the-index-so-unstaged-edits-do-not-ship.md); [conventions/a-removed-pi-subagents-override-field-throws-in-discovery-and-disables-every-subagent.md](solutions/conventions/a-removed-pi-subagents-override-field-throws-in-discovery-and-disables-every-subagent.md)

### [2026-10-27] — the stale-base defect behind the wrong commit count
- Key changes: asked what the PR's "other 184 commits" were, and there were none — PR #366 carries 10 commits and 15 files (+455/−98). The count came from measuring against a **local** `master` that is 192 commits behind `origin/master`; `git log origin/master..HEAD` is 10. The same root cause produced four wrong outputs in this session: the commit count, the 22-spec `spec-reconcile` candidate set, the 76-commit ledger row, and an affected-test set of 91 files where the real diff covers ~49. Two resolvers preferred a local branch — `resolve_base()` in `.agents/git-hooks/pre-push` and the `<base-branch>` definition in `wrap-up-session/SKILL.md` § No-change exit — while `receipt.py`'s `DEFAULT_BASE_CANDIDATES` already listed `origin/*` first, so the three disagreed. Both now try `refs/remotes/origin/<base>` before `refs/heads/<base>`, the skill says to `git fetch` before resolving, and the hook still performs no network I/O. `tests/test-pre-push-gate.sh` gains a fixture whose local `master` sits at the base while `origin/master` already carries the pushed commit; it fails 2 assertions against the old resolver (70 passed / 2 failed) and passes after (72/0). The mis-diagnosed learning (`process/spec-reconcile-on-a-long-lived-branch-…`, which blamed a "long-lived branch" and prescribed filtering by staging state) was replaced by `bugs/a-stale-local-base-branch-inflates-every-range-the-harness-derives.md`; the two ledger rows computed by the defect are voided in place with a note rather than deleted, and master's genuinely uncovered `4ff3c23` is kept.
- Quality gate: delta scope on `.agents/git-hooks/pre-push`, `wrap-up-session/SKILL.md`, its `references/spec-reconcile.md` and `tests/test-pre-push-gate.sh`, parent 2d8dc9d5; receipt 3090d211 **GO** (policy qg1-b8f4dc32). Affected tests 54 files, 5005 passed, 0 failed; full suite 91 files, 7233 passed, 0 failed. Two failures were caught on the way and fixed rather than worked around: the new `spec-reconcile.md` prose first pushed `SKILL.md` to 309 lines against its hard 300-line budget (`tests/test-instruction-budget.sh:150`), so the skill keeps the three-line rule and the explanation moved to the reference file — which is where that budget's own comment says lookup detail belongs.

### [2026-10-30] — idle compaction and /build's ambiguity batch
- Key changes: researched Claude Code's idle compaction and the one-hour prompt cache after a LinkedIn post described an "idle compact hook". It is a built-in (`idleCompaction`, on by default), and `PreCompact`/`PostCompact` already fire for it under the `auto` matcher, so `.agents/hooks/pre-compact.sh` flushes the checkpoint with no change. Reading the installed 2.1.308 binary showed the idle timer re-arms only on main-conversation requests and the host refuses only a turn in flight or a user present in the last minute — it never checks background tasks, so a `/build` turn that ends to wait on a `run_in_background` full suite (30–78 min here) can be compacted. The one state that loses is Phase 4.5's `[AMBIGUITY]` batch, which grepped agent output held in context; `/build` now copies each returning dispatch's `[AMBIGUITY]` lines under the slice heading in `tasks/todo.md` (below `> Handover:`, outside its four-line cap) and Phase 4.5 greps the plan block. `tests/test-doc-conventions.sh` gains six assertions, red before the change (886 passed / 6 failed) and green after (892/0); `build/SKILL.md` first went to 604 lines against its 600-line budget and was tightened to 598. `tests/test-install-sh.sh` timed out at the default 300 s twice and passed at 1500 s (225 passed, 0 failed, 7 xfail).
- Learnings captured: [tooling/idle-compaction-fires-while-a-background-task-runs-so-persist-what-the-turn-collects.md](solutions/tooling/idle-compaction-fires-while-a-background-task-runs-so-persist-what-the-turn-collects.md)

### [2026-11-03] — read-shunt closure repair 2: merge, version bump, full gate under the new policy
- Key changes: `origin/master` 91e7bbf merged (aeba7dd); plugin version 1.8.3 (c839de7) for the CI version guard the eval payload tripped; the spec's build prompt names the feature-issue upsert instead of the removed `/slice --file` (4f966b2); design and test-adequacy findings fixed (5f5fcb7, 1013744) — `Promise.arm`, a private `_TranscriptBuilder`, boundary tests for the Grep routing-around rule and the go rule's median clause, promise-level assertions in place of field-list pins.
- Quality gate: receipt 9a82ff84 GO (policy qg1-0d3c344e, full scope — master's policy change invalidated 004334e8 → c9ff20b4) on tree 038a40fc; Phase 4 dispatched HOLD → scoped re-check GO; Phase 5.1 test-engineer dispatched (persona via general-purpose, the agent type was not registered at session start) three SHOULD-FIX → re-check GO; three advisory NITPICK recorded; Linux serial affected 57/57, full 95/95.
- Learnings captured: memory — an affected run cannot catch suite-wide invariants or a policy change brought by a merge; after merging master run the full suite and `receipt.py check` before assuming a delta.

### [2026-11-07] — simplify routine: /system-design-planning cites /visual-plan § Process (#384)
- Key changes: `/make-it-simpler --unattended` ranked the tree. Most top hits were the `enforced-prose` and persona-mirror cues that earlier runs had already dropped, and #372, #368, #358, #357, #308 and #309 were already filed. Deep review confirmed one new minor candidate: § *6. Render* of `/system-design-planning` restated `/visual-plan` § *Process* (the typed-section list, SVG fences and the refusal format). Filed #384, claimed it, and replaced the two paragraphs with one that cites the home. The skill's own fix-and-re-render remedy stays. 341 → 336 lines; behavior changes: none. The before-proof and after-proof are identical across 7 test files. The fresh clone's `origin/master` ref was stale (the receipt's merge-base was 3c49472, not 4abdf40), and `git fetch origin master` corrected it before the gate's Phase 5.
- Quality gate: receipt 589ad0f1 GO (policy qg1-694ecceb). Phase 4 and the test-engineer were dispatched; both GO with no findings. Affected tests: 32 files, all green.
- Learnings captured: bullet added to [process/a-slice-verify-command-misses-repo-wide-doc-guards.md](solutions/process/a-slice-verify-command-misses-repo-wide-doc-guards.md) — `/<skill>` § citations are guarded only by `signals.py`.

### [2026-11-12] — simplify routine retune (#390), decisions recorded on the piled-up finds
- Key changes:
  - Owner review of open PRs and the routines.
  - #382 and #360 were merged up to master and re-versioned (1.8.5 and 1.8.6).
  - The `simplify` routine's silent exits were traced to `duplicate-rule` finds breaking the one-area cap and being filed `design-decision`, a label no routine consumes.
  - #390 makes a one-rule cross-area dedupe into § citations count as one area (`safe-moves.md` § *Cross-area deduplication*; persona copies stay out of scope). It also stops `signals.py` from re-flagging a citation line, measured without its citations. Plugin 1.8.7.
  - Decisions recorded on #387, #372, #368, #358 and #375 through the registry. #372 and #387 were re-kinded to task, with `design-decision` removed by hand. New issues: #391 (move `subagent-resilience.md` into `.agents/references/`) and #392 (thin reviewer personas that preload one review skill, from research into Pocock, Osmani and pstack).
  - #368 alignment: `/wrap-up-session`'s refusal rule names stderr again, pinned in both skills.
- Quality gate: receipt 543780dd GO (policy qg1-0d3c344e) before the #368 delta. Phase 4 went HOLD, then HOLD, then GO over three rounds.
- Learnings captured:
  - [tooling/registry-upsert-never-removes-a-label.md](solutions/tooling/registry-upsert-never-removes-a-label.md)
  - [process/a-routine-label-with-no-consumer-is-a-dead-letter-queue.md](solutions/process/a-routine-label-with-no-consumer-is-a-dead-letter-queue.md)

### [2026-11-12] — simplify routine: /quality-gate cites finding-model.md (#372)
- Key changes: `/make-it-simpler --unattended` ranked the tree. Deep review dropped every new cue: the `enforced-prose` hits were test-pinned rule text, and the planner `duplicate-rule` was the `.claude/agents` copy, which differs only in its `model:` pin. So nothing new was filed. `select` picked #372, and the owner had already decided it should be deduplicated. § *Finding Model* now cites finding-model.md § *Four axes*, *Emission format*, *Confidence anchors* and *Gates* and reads the file before Phase 1. It keeps the gate-only Apply Gate rules. 400 → 372 lines. Verbatim overlaps with the home dropped from 5 to 0. M2 was repointed to citation and absence pins, and 16 of those pins fail against the old text.
- Quality gate: Phase 4 went HOLD, then GO. The test-engineer's findings across two rounds were applied, and its AC2 finding was settled in the spec as command-validated. One NITPICK is open. Receipt GO.
- Learnings captured: paragraph added to [patterns/merging-restated-rules-into-one-home-can-drop-a-clause.md](solutions/patterns/merging-restated-rules-into-one-home-can-drop-a-clause.md). A pointer followed by a short list reads as the complete rule.

### [2026-11-13] — simplify routine: store READMEs cite /learn's overlap scoring (#387)
- Key changes: `/make-it-simpler --unattended` ranked the tree. Deep review dropped every new cue, the same pinned-prose and persona false positives as before, so nothing new was filed. `select` picked #387, which the owner had decided to deduplicate (PR #390). Both `tasks/solutions/README.md` and its `project-template/` seed now cite `/learn` § *4. Score Overlap Before Writing* and keep only the slug-collision rule. Each went 122 → 105 lines and the two stay byte-identical. § Overlap dimensions in `tests/test-solutions-schema.sh` was repointed to citation and absence pins (8 fail against the old text) and now pins the cited heading.
- Quality gate: Phase 4 GO with one SHOULD-FIX (the numbered `/learn` heading is now cited from more places; owner human). Test-engineer left 2 NITPICKs. Receipt GO.
- Learnings captured: [process/a-citation-outside-agents-is-checked-by-nothing-so-pin-its-heading.md](solutions/process/a-citation-outside-agents-is-checked-by-nothing-so-pin-its-heading.md)

### [2026-11-15] — /find-implicit-state-machines skill
- Key changes: new skill `.agents/skills/find-implicit-state-machines/` (SKILL.md, `references/signals.md`, `references/formal-bridge.md`, `scripts/state_machines.py` with `scan` / `check` / `tla`), test file `tests/test-find-implicit-state-machines.sh` with fixtures, README skills table regenerated. Self-scan wrote `.jplugin/state-machines/findings.json`: routine issue claim (HIGH, 3 hidden transitions), cached-suite lock (HIGH, 2 hidden), session-viz phase (MEDIUM, 17% transition coverage). The hidden transitions were filed as #413, #414, #415 rather than fixed — the skill is read-only. TLC 1.5.7 (Java 8 on this machine) ran the generated cached-suite skeleton and reported the hidden path. Dogfooding fixed two scanner bugs: a `build` source dir was treated as build output, and comment lines were counted.
- Learnings captured: [bugs/second-arrow-in-a-todo-row-blocks-every-task-registry-write.md](solutions/bugs/second-arrow-in-a-todo-row-blocks-every-task-registry-write.md)
### [2026-11-13] — select skips a task whose declared blocker is not done (#192)
- Key changes: `select_candidates` now takes the whole task list and the provider's `resolve_reference`, and returns `Selection(candidates, blockers)`. A `depends-on:` entry that resolves to an open task, or to no task (including another repository's URL), holds the task back and is printed as a `blocked:` line. An open `parent` blocks nothing. A task with no `depends-on:` whose prose names an open dependency (`Parent: #83`, the PKB #91 shape; code spans skipped) is printed as `unparsed:`. Every provider read records `extra["prose_dependencies"]`, and a task never scanned raises. `CODE_SPAN_RE` moved into `registry/model.py`. Plugin 1.8.10 (#310 took 1.8.9 mid-session).
- Quality gate: Phase 4 dispatched HOLD with four SHOULD-FIX (a second reference parser, "never scanned" read as clean, blockers derived twice, reason strings shared across modules), all fixed, then GO on a scoped re-check. Receipt a1b3c731 GO (policy qg1-7923d438). Affected: 27 files, 3657 passed, 0 failed. The first run timed out 12 files at 300 s under sibling-suite load and passed with `TEST_FILE_TIMEOUT=1500`.
- Learnings captured: none new (Windows timeouts under load are already in process/a-derived-receipt-verdict-on-windows-needs-its-test-phase-run-under-linux.md).
### [2026-11-15] — code graph Phase A
- Key changes: built slices 1–4 of specs/code-graph-adoption.md: pinned optional installer, bounded graph status reporting, transcript grader and ten seeded localization/control cases. The affected run passed 67 files and 6522 assertions. Paid evaluation and treatment remain gated on the protocol and Phase A merge.
- Learnings captured: [code-graph installer fixture isolation](solutions/bugs/code-graph-installer-fixtures-must-isolate-codex-home.md).
- Learnings captured: [code-graph invocation classification](solutions/bugs/code-graph-adoption-counts-executed-commands-not-probes.md).

### [2026-11-16] — Code-graph no-go
- Key changes: repaired native usage-delta compatibility with preserved accounting; completed the frozen 90-slot Claude Code cohort and retained the literal no-go on rules 2/4/6. Selected runs all completed; the single original failed smoke and sole same-slot retry remain in the 91-attempt audit.
- Learnings captured: [optional graph routing](solutions/architecture/code-graph-routing-remains-optional-after-measured-no-go.md), [native delta normalization](solutions/bugs/code-graph-native-usage-placeholders-need-delta-normalization.md).
- Key changes: treatment PR #420 was closed unmerged with the results link; independent results release retains only adjacent-pin transport, optional graph wording, reports and learnings.
- Pending: results release under quality, full-suite and Linux-CI gates. No further paid runs or downstream promotion.

### [2026-11-16] — Local-tier and registry close-out
- Key changes: ten PRs merged across 2026-11-15/16, with the session work done in separate worktrees by dispatched workers. #409 PI_SETUP.md agentOverrides drift guard (closed #403). #410 ambiguous-arrow read and write in the task index (closed #400, #402). #411 Bonsai runbook and hardened container (closed #407). #419 version-guard message and bump helper (refs #417). #424 routing second axis and worker-liveness doctrine (closed #406, #408). #425 local provider docs (closed #404). #426 container egress sealed and restart on unhealthy (refs #407). #427 comment-marker neutralisation in index rows (closed #412). #430 subagent-resilience.md moved to .agents/references/ (closed #391, #358). #432 blind local-reviewer eval (docs only). #405 (local personas) closed on the eval's evidence: the model is not fit.
- Wrap-up (branch Joaovsales/session-wrapup): the debt ledger's three active pre-session entries were reconciled into its audit-trail comment, and no issue was filed per commit. The airllm merge-range note was left as it stands.
- Known and not fixed here: install.sh copies with `cp -r`, which never deletes, so installed machines keep the pre-#430 copy at ~/.agents/skills/build/references/subagent-resilience.md.
- Learnings captured: [gate finds real defects](solutions/process/a-ci-green-diff-is-not-reviewed-evidence-the-layer-2-gate-finds-real-defects.md), [worker liveness](solutions/process/a-worker-parked-on-a-detached-job-is-not-hung-and-the-orchestrator-owns-long-verification.md), [three serialization points](solutions/process/parallel-work-serializes-on-the-plugin-version-the-todo-index-and-the-gpu.md), [source-check the brief](solutions/process/source-check-a-coordinator-briefs-figures-against-the-artifact.md), [derive-id overwrite](solutions/bugs/a-reused-derive-id-namespace-and-source-silently-overwrites-the-first-issue.md), [local reviewer not fit](solutions/architecture/local-reviewer-tier-is-not-fit-and-a-smoke-test-is-not-an-adequacy-test.md).

### [2026-11-17] — doc contracts #389, #202, #371 and two Windows-host test fixes
- Key changes:
  - #389:
    - `/wrap-up-session` names `publish_evidence.py` by its full path.
    - `session-start.sh` leaves rows inside a paired legacy route-lane block out
      of ACTIVE TASKS. Pairing is checked by order, so a truncated block, a
      reversed pair or a lone end marker hides nothing and is flagged as
      malformed.
    - The `/memory-maintain` light pass rewrites a block to `## Lane:` numbered
      lines.
  - #202: the three tidy restatements list all eleven `/tidy` checks, with no
    count word.
  - #371: `model-routing.md` § *Rules* states the Pi per-call exception (the
    debugger ladder), and every other per-call statement points to it.
  - #203:
    - `scripts/bump-plugin-version.sh` reads origin/master's manifest by SHA,
      because MSYS rewrote `origin/master:<path>`.
    - `test-pi-overrides-drift.sh` notes, rather than fails, a host with
      neither a `subagents` section nor a `pi-subagents` package.
    - #434's matching msys XFAIL rows are dropped.
  - Plugin version 1.8.19; master moved four times during the session.
- Quality gate:
  - Phase 4 took seven rounds and ended GO.
  - The Phase 5.1 test review found one SHOULD-FIX, ordered pairing, fixed in
    `02b4c48`; its four NITPICKs are unresolved.
  - Receipt b08e5833 GO (policy qg1-27cfa6d5).
  - Phase 5 ran in a `python:3.12-bookworm` container on the same tree: 56/56
    files, 6041 assertions. Three Windows runs had each failed one or two
    load-timing checks.
- Learnings captured (both appended to existing documents):
  - [bugs/git-show-ref-colon-path-is-rewritten-by-msys-in-git-bash-hooks.md](solutions/bugs/git-show-ref-colon-path-is-rewritten-by-msys-in-git-bash-hooks.md):
    the second instance and the SHA-first fix.
  - [process/a-derived-receipt-verdict-on-windows-needs-its-test-phase-run-under-linux.md](solutions/process/a-derived-receipt-verdict-on-windows-needs-its-test-phase-run-under-linux.md):
    the Docker recipe; a HOLD cannot cover a red test run.

## 2026-11-18 — #444 unattended scan (improve lane, unattended)

- Slice 1 (`2adb4c1`): `unattended_scan.py` with 20 built-in stdlib rules,
  each with fixtures and gaps, and an add-only project rule file.
- Slice 2 (`6ffdc4f`): the pre-push hook scans `routine/` and
  `UNATTENDED_SCAN=1` pushes before `SKIP_PREPUSH`; wrap-up files the finding.
- Quality gate: Phase 4 inline, test-engineer lost (no Agent tool in the Orca
  worker); receipt aaed27bb GO (policy qg1-314de3d6).
- Learning: [patterns/a-pre-push-hook-with-two-ref-readers-reads-stdin-once.md](solutions/patterns/a-pre-push-hook-with-two-ref-readers-reads-stdin-once.md).

### [2026-11-19] — PR #450 independent review fixes

Preserved the previous worker's regression fixtures and fixed all six review
findings: trusted scanner/rule snapshots, binary text extraction, hunk framing,
multiline pipelines, quoted reconnaissance and transcript-source assertions.
Actual scratch pushes now refuse every reported bypass; independent mutation
checks prove the new regressions fail against the original scanner and missing
transcript support. Learning: [scanner trust boundary](solutions/bugs/unattended-scan-must-not-trust-the-pushed-tree.md).

### [2026-11-19] — PR #450 N1 server-authoritative scanner anchor

Replaced mutable local-ref trust with the negotiated remote SHA for existing
refs and fully qualified server base refs for new refs, with no fallback when
lookup or the local anchor object is missing. Real installed-hook pushes now
refuse all three ref-trust attacks; lookup failure, missing-object and alternate
push-URL journeys are covered. Corrected the existing scanner trust learning
and documented the installed-hook residual boundary.

### [2026-11-19] — PR #450 N2 fork-point range

Separated new-ref range ancestry from policy trust: diffs and protected-file
checks start at the server anchor's merge base with the branch, while scanner
and rules still load from the server anchor. Four actual-push stale-base cases
pass and the trust probes still refuse. Clarified no-finding recovery for a
could-not-run scan and the Git-configuration/PATH residual boundary.
### [2026-11-18] — #443 eval variant-lift holdout
- Key changes: `/eval` Mode B splits its prompts with `variant-holdout.py split` (refuses fewer than four distinct prompts; SHA-256 order, first `n // 2` held out) and promotes only on `variant-holdout.py verdict`'s `promote` — the candidate's holdout mean strictly beats both `unchanged` and `previous`. The report shows the split, both baselines on tuning and holdout, and an arm's cost as `unknown` when any of its runs reported none. Plugin version 1.8.20.
- Quality gate: Phase 4 inline (no Agent tool in the worker session), test-engineer review lost. One SHOULD-FIX left for a human: prompts added after tuning shift the boundary; § Mode B now warns. Receipt GO.
- PR #449 review (CHANGES-REQUIRED) fixed: the open SHOULD-FIX was a real bypass in both directions — prompts added after tuning, or the holdout prompts dropped, re-split the set and promoted a tuning-only win. `split --manifest` now pins the membership before tuning and `verdict <manifest> <scores>` validates it and refuses added or missing prompts (AC6). A fixture with unequal run counts pins per-prompt averaging (AC7); a flat-mean mutation had passed all 40 old assertions. The learning's claim that dropping prompts never leaks was wrong and is corrected.
- Learnings captured: [split moves with the set](solutions/patterns/a-split-recomputed-from-the-scored-set-moves-when-the-set-changes.md).


### [2026-11-19] — #443 externally retained manifest fingerprint
- PR #449 re-review kept finding 1 open: a self-consistent replacement manifest still restored the tuning-only false promotion. `split` now prints a canonical SHA-256 fingerprint, and `verdict` requires the orchestrator's pre-tuning value via `--expect` before reading scores. Mode B records it in the report header outside the tuning agent's write surface and publishes the same value with results; an orchestrator rewriting its own recorded fingerprint is explicitly out of scope.
- Regression proof: the reviewer’s regenerated, in-place replaced and unlink-and-regenerated cases now refuse against the original fingerprint, while original manifests verify; 72 assertions pass. Removing just the comparison fails seven assertions. The existing split-drift learning and generated spec plan are reconciled.
### [2026-11-18] — blocked exit for an unbuildable slice (#440)
- Key changes:
  - `slice.py ready` prints `blocked: <n> <name>` for an open slice carrying `> Blocked:` and `waits: <n> <name> on blocked <m>` for every open slice whose `Blocked by` chain reaches it; neither is ever `ready:`.
  - `build/references/harness-dispatch.md` § *Blocked exit* defines `[BLOCKED] <reason> | tried: <…> | needs: <…>`; `build/SKILL.md` puts it in the delegation prompt as an acceptable result, persists it as `> Blocked:`, stops the slice with no Step 3 attempt or ladder rung, marks its ACs `⛔` in Phase 4 and reports `Blocked slices:` under `Ambiguities:` in Phase 6.
- Quality gate: receipt bd70deaf GO (policy qg1-314de3d6); Phases 1–4 inline, Phase 5 test-engineer review `lost` (no sub-agent dispatch in an Orca worker session).
- Learnings: rule 3 appended to [conventions/write-skill-prose-so-the-static-guards-can-read-it.md](solutions/conventions/write-skill-prose-so-the-static-guards-can-read-it.md) — cite another skill's file by its full `.agents/skills/` path.

### [2026-11-19] — blocked-exit review fixes (#440 / PR #455)
- Key changes: later build phases validate closed slices when readiness is exhausted; blocked ACs are classified before e2e checks; implicit slices honor persisted blocked state; malformed blocked records refuse readiness with exit 2.
- Test-first verification: the new regressions failed before implementation; focused tests passed 254 slice and 966 doc-contract assertions, affected tests passed all 50 files (5,849 assertions), and the full suite passed all 99 files (8,535 assertions).
- Quality gate: GO 35d84a34, policy qg1-314de3d6; Phases 1–4 inline without confidence promotion, Phase 5 test-engineer dispatch recorded lost because this worker was instructed to work alone.
- Learnings: [bugs/a-blocked-exit-must-reach-validation-through-every-plan-format.md](solutions/bugs/a-blocked-exit-must-reach-validation-through-every-plan-format.md).
## 2026-11-18 — #439 gate integrity (improve lane, unattended)

- Resumed after the previous worker hit its usage limit. Slices 1–3 had landed
  (3c962ca..f538420); this session closed slice 3 and ran the gate and wrap-up.
- `gate-integrity.py` compares each protected file with its base blob by
  content hash. `/build` Slice Close runs it and stops on `GATE_TAMPERED`, and
  `/quality-gate` runs it as Phase 0. `AGENTS.md` declares
  `Protected paths: tests/run.sh tests/affected.sh tests/lib.sh`.
- Quality gate: Phase 1 found and fixed a symlink false positive (TDD).
  Receipt GO; two NITPICKs left unresolved. The test-engineer review was
  `lost`: this worker had no sub-agent tool.
- Learning: [bugs/git-hash-object-on-a-symlink-hashes-the-target-file-not-the-link.md](solutions/bugs/git-hash-object-on-a-symlink-hashes-the-target-file-not-the-link.md).
- Plugin version 1.8.20.
### [2026-11-18] — #441 three outcomes at Slice Close (improve lane, unattended)

- Resumed after the previous worker hit the usage limit with slice 1 committed
  (`8eab3ec`) but not closed. Re-ran its tests (983 assertions green), closed it
  with a handover and `> Outcome:`, then built slice 2.
- Slice 1: `.agents/skills/build/scripts/slice_outcome.py` runs the
  orchestrator's own affected-test command and derives `agent_result`,
  `verification_result` and `slice_result` (True/False/Unknown). Only
  `SUCCEEDED` (exit 0) closes a slice.
- Slice 2: `receipt.py write` refuses a `lost` reviewer without a reason;
  `write` and `check` print `receipt: not checked phase <n> <lens> — <reason>`.
  `/verify-evidence` and `/quality-gate` state the `not checked` rule.
- Quality gate: Phase 1 found that the bare `cached-suite:` prefix read an
  uncached run's exit 3 as a refusal. Fixed by matching the lock line; the
  version guard required the 1.8.20 bump. Phase 4 was inline, and Phase 5.1 was
  recorded `lost` (the worker brief forbids sub-agents).
- Learning: [tooling/a-cached-suite-refusal-is-its-lock-line-not-any-cached-suite-prefix.md](solutions/tooling/a-cached-suite-refusal-is-its-lock-line-not-any-cached-suite-prefix.md).

### [2026-11-19] — Outcome boundary repair
- Key changes: PR #448's final summary follows the diagnostic, and an explicit newline follows both replayed streams; regressions cover multiline argv and merged partial text/binary stderr.
- Learnings captured: [outcome output producers](solutions/bugs/print-authoritative-outcomes-after-every-output-producer.md).

### [2026-11-19] — #442 run ledger (improve lane, unattended, resumed)

- Resumed after the previous worker hit the usage limit with both slices committed
  (`49f0a1f`, `7034240`) but slice 2 not closed.
- Slice 1: `.agents/skills/build/scripts/run_ledger.py` writes one
  `tasks/runs/<run-id>.json` per run (`record`, `decide`, `last`, `stats`) and
  derives first-pass rate, attempts and cost/tokens per merged PR from the files.
- Slice 2: `/build` Phase 6 step 5, `/receive-review` § *Record the rework run*,
  and `.agents/skills/build/references/run-ledger.md`. Its affected run found a
  RefInt failure: `/receive-review` named `references/run-ledger.md` bare. Fixed
  with the full path.
- Merged PR #448's review fixes twice (875778f, cf87923); no field or label
  `run_ledger.py` reads changed.
- Quality gate (inline, test-engineer `lost`): `run_ledger.py` ignores and cleans
  a crashed write's dot-temp file. Bumped the plugin to 1.8.21.
- Learnings: [bugs/a-pathlib-glob-reads-a-crashed-writes-dot-temp-as-a-record.md](solutions/bugs/a-pathlib-glob-reads-a-crashed-writes-dot-temp-as-a-record.md),
  rule 3 of [conventions/write-skill-prose-so-the-static-guards-can-read-it.md](solutions/conventions/write-skill-prose-so-the-static-guards-can-read-it.md).

### [2026-11-19] — #445 parallel candidates (improve lane, unattended)

- Plan: `specs/parallel-candidates.md` via `/plan` (D7: not `/system-design-planning` —
  one script plus one additive field in the `run-ledger/1` record); two slices.
- Slice 1: `.agents/skills/build/scripts/candidates.py` (`open`, `rank`, `discard`)
  and `run_ledger.add_candidates`; `tests/test-candidates.sh`. Built inline: this
  worker has no sub-agent tool.
- Slice 2: `/build` Phase 1 names `> Candidates: <N>`; `references/candidates.md`
  and `references/run-ledger.md` § *Candidates*; `tests/test-doc-conventions.sh`
  § candidates. `build/SKILL.md` reflowed to stay at 600 lines.
- Quality gate (inline, test-engineer `lost`): `rank` validates `--run-id` and
  `--base`, resolves the Surface before its cleanup `try`, applies before it
  records. Delta receipt on #442's.
- Learnings: [patterns/validate-inputs-before-a-finally-that-destroys-work.md](solutions/patterns/validate-inputs-before-a-finally-that-destroys-work.md).
### [2026-11-19] — Run ledger review fixes
- Key changes: serialized both ledger writers with a per-run OS lock, validated stored decisions and telemetry, and made the receive-review caller stop on ledger errors while preserving the exact no-run diagnostic and exit codes.
- Verification: deterministic process races, crash recovery, timeout, malformed payloads and executable caller blocks are covered by `tests/run-ledger-regressions.py` through `tests/test-run-ledger.sh`.
- Learnings captured: [atomic replace does not serialize ledger writers](solutions/bugs/atomic-replace-does-not-serialize-ledger-writers.md).
- Closure verification: resumed worker reran focused (54 assertions), affected (58 files / 5807 assertions) and full (101 files / 8641 assertions) suites; all passed with 0 failures, receipt `4a792b03` GO.

### [2026-11-19] — #445 PR #458 review fixes

- Merged #456's run-ledger fixes (e468d95); `add_candidates` now runs under `run_lock` and `load_record`, and `candidates.py` uses the public `run_id_arg`/`sha_arg`.
- Review fixes, test-first (14 assertions red before the fix, then green; each fix confirmed by a mutation probe): the outcome wrapper's exit status gates eligibility; `open` is all-or-nothing under cancellation; git-only removal keeps a locked worktree and exits 1; concurrent ledger writers are pinned.
- A blocked signal mask is inherited across fork/exec: `_bootstrap` blocks TERM/HUP/INT only around `Popen` and unblocks them in the child (`preexec_fn`), or `killpg` would wait out the 10 s SIGKILL fallback.
- Re-review N1/N2: a signal held across `Popen` is delivered at the unmask, so the settling `try` must already be open; and waiting for a process-group leader proves nothing about its descendants — TERM the group, bounded grace, then KILL the group before removing the directory they could write into.

### [2026-11-24] — #484 perf lane: Audit and Debug modes

- Planned with /plan and /slice (specs/perf-audit-and-debug.md, 7 slices), then built test-first in one worker session (no subagents, per the dispatch): `/perf` skill with `measure.py` (N ≥ 5 runs, min/median/spread, noise-band verdict), `scan.py` (N+1, await-in-loop, await waterfall for Python and JS), `audit.py` (perf-audit/1 schema, ranked render, one task per finding); the `perf` lane picks Audit or Debug at step 1; `/go` routes how-fast goals to `perf`; `/quality-gate` Phase 3 runs the scan.
- The end-to-end walkthrough found the first noise rule (after median below the baseline minimum) called unchanged code `improved`; the rule now requires disjoint ranges. Learning: [a performance win needs disjoint ranges](solutions/patterns/a-performance-win-needs-disjoint-ranges-not-a-median-below-the-baseline.md).
- Quality receipt GO (phase 5 test-engineer lost: no subagents); affected suite 58/58 files green.

## Session Summary — [2026-11-24] [cf86f82..5508be9]
- Completed: #484 slices 1–7, quality gate, e2e walkthrough (tasks/e2e-log.md).
- Pending: a live `/go "audit the performance of …"` routing run (/eval Mode A) and a Chrome DevTools backend run.
- Carry-forward: scan.py TODO(shortcut) — JS regex literals are not masked; upgrade to a real tokenizer if misses show up.

### [2026-11-25] Project-owned visual validation

- Added explicit CLI opt-in while preserving generic validation.
- Used the template's existing manual sync and startup ownership support from #491.
- Split the reusable sync workflow into #492 after the unattended CI configuration gate refused the push.

### [2026-11-30] — #510 Codex hook reconciliation

- Reproduced launcher-dependent duplicate SessionStart registrations and a stored disposable venv interpreter with failing synthetic installer regressions.
- Reconciled exact adapter operands while preserving unrelated hooks and selected the Python base executable for installed hooks.
- Learning: [stale Codex hook launchers](solutions/bugs/codex-hook-launcher-changes-leave-stale-registration.md). CLI evidence: tasks/e2e-log.md.

## Session Summary — [2026-11-30] [d18dafb..d18dafb]
- Completed: #510 implementation and focused installer regression (56 assertions); affected suite (4 files).
- Pending: full suite, publication and coordinator-owned independent five-lens quality review.
- Carry-forward: do not merge; retain ownership through CI and review corrections.

### [2026-11-30] — #510 independent review correction

- Confirmed the independent review reproduction: a personal Python script receiving the adapter pathname as data was replaced by the original reconciliation.
- Added red/green installer coverage for that script and a compound Python shell command, then restricted replacement to simple adapter invocations.
- Pending: independent reviewer recheck and revised-head CI; PR remains draft and must not be merged.

### [2026-11-30] — Task registry summary refresh

- Preserved omitted index summaries and validated changed existing rows before persistence.
- Exercised explicit clearing, preview/apply refusal and both GitHub creation paths with disposable CLI fixtures.
- Learning: [Distinguish an omitted index summary from an explicit empty update](solutions/bugs/distinguish-an-omitted-index-summary-from-an-explicit-empty-update.md).

### [2026-12-03] — GitHub claim status

- Implemented native GitHub `In progress` status after successful claims, preserving `In review` and later states and keeping status repairs available after partial failure.
- Added a deduplicated Actions run comment only for validated repository-matching runtime context; no comment is generated from private Orca session IDs.
- Verified with `bash tests/test-routine-selectors.sh` (269 passed) and Python compilation; no real issue was mutated.
- Pending: coordinator independent review, full suite and PR checks.

### [2026-12-03] — GitHub claim status review corrections

- Claude Opus 5.5 findings: unsupported status `null` is a non-fatal skip; retries preserve the no-op without approval; comment history truncation and author lookup failures skip attribution; run markers are scoped to run and authenticated user; fake `gh` now returns object/null status shapes.
- Sol 6.2 findings: retries validate routine ownership without the claim label; closed issues are refused before fresh writes; run URLs are restricted to the configured GitHub.com host/repository; the outdated claim docstring and missing regressions were corrected.
- Verified `python3 -m py_compile` and `bash tests/test-routine-selectors.sh` (296 passed); no real issue was mutated.
- Residual limitation for re-review: GitHub REST does not support conditional headers on `PATCH`; a close or later-status change after the fresh GET can race with the write. The code skips closed/non-queue states observed at the GET and the docs state the residual risk.
- Pending: coordinator re-review and explicit clearance before quality receipt, classification, full suite, E2E evidence or PR.

### [2026-12-03] — GitHub claim status opt-in review revision

- Added `[routines] mirror_claim_status`, defaulting off; claim labels and optional verified Actions attribution remain independent.
- Updated the specification and task-tracking docs; fake CLI proves absent/off make no status API calls and opt-in retains guarded mirroring.
- Verified Python compilation, `bash tests/test-routine-selectors.sh` (303 passed), and `git diff --check`; no real issue was mutated.
- Remaining for reviewer judgment: a close or later-status change can race between the fresh GET and PATCH because GitHub documents no conditional PATCH support.
- Pending: revised-head reviewer clearance before quality receipt, classification, full suite, E2E evidence or PR.

### [2026-12-03] — GitHub claim status attribution after status failure

- Isolated status synchronization errors so they remain partial failures after a durable claim label, while eligible Actions attribution still runs independently.
- Fake-GitHub CLI proves the run comment is posted on the failed status attempt and is deduplicated after status repair; `bash tests/test-routine-selectors.sh` passed 307 assertions and Python compilation passed.
- Follow-up recorded: Actions' default installation `GITHUB_TOKEN` may not authorize `GET /user`; attribution remains safely skipped when authenticated authorship cannot be verified.
- Pending: focused review clearance; PR remains unopened.

### [2026-12-03] — GitHub claim status receipt corrections

- Fixed the nonce-bound receipt findings: the spec summary now states opt-in behavior; Actions attribution requires the exact canonical GitHub.com URL and ASCII decimal run ID; a fresh closed-status read stops attribution while status API errors remain independent.
- Added fake-CLI cases for failed status GET attribution, close-after-initial-read suppression, malformed URLs/IDs, and same-author attribution on a different run. Documented the residual same-run concurrent comment race without adding locking or external state.
- Verification: Python compilation, `bash -n tests/test-routine-selectors.sh`, `bash tests/test-routine-selectors.sh` (323 passed), slice validation/readiness, and `git diff --check`; no genuine issue was mutated.
- Learning: [Independent best-effort effects need independent error boundaries](solutions/patterns/independent-best-effort-effects-need-independent-error-boundaries.md).
- Finding disposition: 1–3 and 5–6 fixed; 4 documented as a residual concurrency limit. No SHOULD-FIX is left unresolved in this revision.
- Pending: nonce-bound receipt review of `73e7bd6`, then receipt, full suite and PR wrap-up.
### [2026-12-03] — GitHub claim status optional attribution boundary

- Key changes: Invalid GitHub issue references now warn and skip only optional
  attribution; required issue validation remains in force for label and status
  writes. Fake-CLI retry coverage exercises missing, null, and wrong-type refs
  with mirroring off.
- Verification: focused fake-CLI suite 497 assertions; affected and full suites passed;
  full-scope receipt `GO` at fingerprint `3b98486d`. Independent review of `94e8c4c`
  left one advisory fixture-helper refactor unchanged. No genuine issue was mutated.
- Pending: push, PR checks and review follow-up.
- Carry-forward: status PATCH races, same-run concurrent comment races, and the
  Actions `GITHUB_TOKEN` `/user` authorization limitation remain documented.

### [2026-12-04] — Suite admission queue
- Key changes: Queued test runs across worktrees and added memory-gated Linux slots while preserving manual recovery and the refusal contract.
- Learnings captured: Updated [cached-suite refusal evidence](solutions/tooling/a-cached-suite-refusal-is-its-lock-line-not-any-cached-suite-prefix.md).

### [2026-12-04] — Worker batch suite
- Key changes: Added an opt-in worker suite policy, draft PR handling, and a coordinator command for testing and publishing the combined worker branches.
- Learnings captured: [Recheck batch inputs after publishing](solutions/patterns/recheck-batch-inputs-after-publishing.md).

## Session Summary — 2026-12-07 [0ec8d2d..6b656b6]
- Completed: explicit `/grilling` resume and save/handoff guidance for identified existing draft specs, including decision provenance, dependency ordering, compatibility checks, and the `/plan` boundary
- Pending: PR checks and review for the linked feature issue; final merge is owned by the coordinator
- Carry-forward: generic natural-language save discovery without explicit `/grilling` remains outside the supported scope; the quality receipt records one advisory note about missing committed regression coverage for frontier ordering

### [2026-12-08] — Routine exclusion labels
- Key changes: Consumer routines read an optional `exclude_labels` list from the task-tracking configuration. Selection, workflow lookup, and direct claims honor the same case-insensitive matches.
- Verification: GitHub CLI fixtures reproduced the gap. A local CLI walkthrough confirmed the refusal, read back the original labels, and confirmed that clearing the list restores the claim.

### [2026-12-08] — Routine exclusion review
- Key changes: Read exclusion labels literally and recheck the labels on the existing GitHub pre-write read.
- Learnings captured: [Literal labels and claim-time reads](solutions/bugs/routine-exclusions-parse-literal-labels-and-recheck-before-claims.md).

### [2026-12-08] — Excluded claim reports
- Key changes: Return claim exclusion refusals through the CLI result path so stdout and the requested report contain the same message.
- Learnings captured: [Literal labels and claim-time reads](solutions/bugs/routine-exclusions-parse-literal-labels-and-recheck-before-claims.md).

### [2026-12-09] — Selection on repositories with more than 500 issues and pull requests
- Key changes: The GitHub provider reads the issue listing to its last page instead of stopping at 500 entries, which issues and pull requests shared. The traversal follows GitHub's `Link` header and refuses a blank, bare, short or unlinked page; a failing page or the 100,000-entry runaway guard raises at the provider, so `select`, the workflow scan and `upsert` all refuse.
- Verification: CLI fixtures with 650 mixed issues and pull requests cover select, workflow, claim and `exclude_labels`; a listing cut short by a failing page is still refused. Against the old cap those cases fail.
### [2026-12-09] — Prompt audit for current models
- Key changes: Audited the harness's instruction text against current models (`docs/audits/2026-12-prompt-audit.md`). Applied the owner's decisions: /build builds in-session by default, one `builder` persona with one fail-twice rule, outcome over step scripts, AGENTS.md § *Changing Code*, caution pruning in /memory-maintain, reader-first reports. Retired personas are named by install.sh and the Codex installer, never deleted. /debug records a bug `verified` until the full suite runs.
- Learnings captured: [Restore the PreCompact checkpoint before a receipt](solutions/process/restore-the-precompact-checkpoint-before-writing-a-quality-receipt.md).

### [2026-12-11] — Session recap spec
- Key changes: `specs/session-recap.md`, an architecture spec with four slices, for a weekly recap of all local Claude Code sessions. A stdlib script reads on-disk transcripts into redacted, bounded records, and the skill labels them and writes a private Notion database through the connector. The recap files no issues; harness issues stay with the `workflow` producer. Reviewed by two critic passes and three quality-gate passes, with every finding applied; no valid receipt was minted, by the owner's choice (PR #549).
- Learnings captured: [Cross-repository analysis never files publicly](solutions/architecture/a-cross-repository-session-analysis-never-files-into-this-public-tracker.md), [Review a spec before wrap-up](solutions/process/review-a-spec-before-wrap-up-and-stop-the-gate-when-findings-turn-to-wording.md).

### [2026-12-11] — One file per plan and per session (#381, #143)
- Key changes: Plan blocks live in `tasks/plans/<feature>.md` and session summaries in `tasks/sessions/<date>-<branch-slug>-<sha>.md`, so `tasks/todo.md` holds only rows that belong to no plan and parallel PRs stop conflicting on it. `/task-registry` reads the index and every plan file as one; `slice.py active` is the one active-plan rule for the banner, pre-compact, session-viz, `/yolo` and `spec-reconcile.py`; the pre-push gate reads both summary locations for one release; `migrate_task_files.py` (with `--from` for branches cut before it) migrated this repository's own `tasks/todo.md`.
- Learnings captured: [A newest-by-commit rule must say what a tie means](solutions/patterns/a-newest-by-commit-rule-must-say-what-a-tie-means.md).


### [2026-12-13] — simplify #453: priority section states the rule only
- Key changes: `wrap-up-session/references/routines.md` § *Priority is not a selector* drops the measurement history (its home is `specs/category-routines.md`) and keeps the rule, a one-clause reason, and the pinned tokens. Prose only, no behavior change.
### [2026-12-12] — /tidy check headings are names (#437)
- Key changes: `/tidy`'s `## Steps` sub-headings lose their step numbers (`### Preconditions`, `### The checks`); the routine contract, the tidy routine prompt and the tidy lane cite `/tidy` § *The checks*, and `tests/test-doc-conventions.sh` anchors on the bare heading. `specs/diagram-skill.md` AC13's citation now resolves.
- Learnings captured: none (safe-moves 1 already states the rule).

### [2026-12-14] — Session recap spec: local SQLite instead of Notion
- Key changes: `specs/session-recap.md` keeps the history in one local SQLite file outside any repository, written only by `session_recap.py` (`collect`, `label`, `report`), with a markdown recap per week beside it. The Notion connector, its parent-page argument and its partial-write rules are gone, and rows outlive transcript retention. Re-sliced into five slices. Reviewed by one critic pass and two quality-gate passes, with every finding applied; receipt GO.
- Learnings captured: [A scheduled job covers every period since its last run](solutions/patterns/a-scheduled-job-covers-every-period-since-its-last-run.md).

### [2026-12-15] — Session recap spec: cloud project sessions
- Key changes: `specs/session-recap.md` now reads cloud project sessions, because sessions cannot be listed across projects. A weekly scheduled task in each project reads that project's sessions through the project's own tools: a light read of every session, plus a deep read of the ten costliest. `session_recap.py` (`window`, `ingest`, `deep`, `publish`) appends one snapshot of cumulative values per project and run to a private git data repository, and re-renders every weekly recap from all the snapshots. SQLite, `--week`, `--harness` and suite-run counts are gone. Re-sliced into five slices. One critic pass and one quality-gate pass, with every finding applied; receipt GO.
- Learnings captured: [A scheduled job covers every period since its last run](solutions/patterns/a-scheduled-job-covers-every-period-since-its-last-run.md) (rewritten).

### [2026-12-15] — Session recap spec: every surface
- Key changes: by the owner's choice, `specs/session-recap.md` covers laptop, standalone cloud and project sessions through three kinds of source writing one snapshot shape: a task per project, a laptop job reading transcripts (new `local` subcommand over `read_transcript.py` and `token_cost.py`, counted in full, cost estimated), and a personal cloud task over the account's session list (Q3: unverified outside projects). A session two sources hold counts once; window cost compares lines of the same cost basis across sources. Six slices. One delta quality-gate pass, every finding applied; receipt GO.
- Learnings captured: none.

### [2026-12-17] — Session recap spec: reader model, run cost and weekly analysis
- Key changes: `specs/session-recap.md` pins every reader to Scout tier (`haiku`) passed explicitly (D16), and makes each run record its own cost at publish time so the recap reports what it costs. A new weekly analysis run (D17) on the strongest model reads the week's recap, the three before it and the harness (skills, learning-store frontmatter, `evals/core/`), and writes at most three recommendations, each with a target file, sessions and an eval, through a new `analysis` subcommand into the private data repository; it files nothing. Seven slices. Two delta quality-gate passes, every finding applied; receipt GO.
- Learnings captured: none.

### [2026-12-21] — Session recap spec: ready to build
- Key changes: the recap's weekly pull request check (slice 6) is dropped because a CI job checks wrap-up on every pull request (D18); back to seven slices. A first `/spec-review` (10 findings) and a full-scope quality-gate pass (10 findings), all applied: `local` reads prompts, assistant text and slash commands through an extended `read_transcript.py`; the light fields are listed; window cost takes the greatest of a week's lines and same-week lines are never earlier than each other; `config.json` holds only the zone and only `publish` writes it; the private check reads the answer's `private` field, since a proxy may add credentials; deep counts come only from pages the harness saved; the unused `prs` field goes; the analysis checks only the recommendations' shape; files are named by date. Receipt GO.
- Learnings captured: none.

### [2026-12-18] — Session recap spec: weekly wrap-up check on merged pull requests
- Key changes: with the pre-push wrap-up gate retired, `specs/session-recap.md` adds a `prs` subcommand (D18) that the weekly analysis run calls first: it lists the pull requests merged into the harness in the week from the GitHub API, flags each without a `Quality receipt:` line, counts those with a run record on the default branch, and the recap says per pull request whether `wrap-up-session` ran in a session naming it. `local` lines now carry the pull request URLs of their transcript. A `prs` failure is noted and the analysis goes on. Eight slices (new slice 6, PR check). One delta quality-gate pass, every finding applied; receipt GO.
- Learnings captured: none.

### [2026-12-14] — Remove prompt scaffolding (#567)
- Key changes: No skill or reference states a tool-call budget; `/yolo` and `/auto-push` keep every gate as a plain rule and lose their all-caps law blocks, excuse tables and red-flag lists; compression-layer read rules are pasted only when a layer is present and the 400-line Read rule is gone; the managed block's Quality Gate names the per-criterion test instead of a coverage percentage; `/receive-review` states how to respond instead of listing banned phrases; issue numbers and incident stories leave six rule texts; the unattended pre-push refusal no longer names `--no-verify`. The core plugin-eval suite showed no score drop.
- Learnings captured: none.
### [2026-12-14] — Measure the harness: session tokens and the core eval suite (#566, #535)
- Key changes: `run_ledger.py record --session <id>` stores each session with the tokens its transcript and sub-agent files billed, per model and billing class, read through `read_transcript.py`; `stats` prices them with the new `eval/scripts/token_cost.py` (an estimate) and `--tokens`/`--cost` are gone. `/wrap-up-session` and `/build` pass the session id; Pi and Codex mint one. `evals/core` (five cases on a small CLI, `compare.py` for two builds) is the yardstick for later scaffolding removals. The read-shunt `parent-read` graders, which scored and failed both arms, are removed.
- Learnings captured: [A tool_used grader with arm both scores](solutions/tooling/a-tool-used-grader-scores-under-arm-both-so-indicators-sink-both-arms.md).

### [2026-12-14] — Remove the agent personas (#548, #375)
- Key changes: `.agents/agents/` and `.claude/agents/` are gone. A dispatch is a general agent at a tier whose prompt names a brief: quality-gate's `reviewer.md`, `references/adversarial-review.md`, software-design-expert-review's `red-flags.md`, build's `delegated-slice.md`; `model-routing.md` § *Agents* lists the briefs and the agent each harness dispatches per tier. Codex renders tier roles from `config/agent-policy.toml` (`--adopt-legacy` removed); Pi dispatches the pi-subagents builtins; the persona prompt problems the audit found were not carried over. No eval first, by the owner's decision.
- Learnings captured: [A drift guard that compares keys passes a disabled entry](solutions/patterns/a-drift-guard-that-compares-keys-passes-a-disabled-entry.md).

### [2026-12-14] — The spec review runs only when the spec needs it (#573)
- Key changes: `slice.py review-trigger` decides whether a spec needs `/spec-review`. A review is required for a system-design-planning heading, a contract section, more than one slice, more than one component or a shared-scripts surface, or an `--unattended` run. Otherwise it writes `> Review: skipped — <reason>` through `spec_review.py`'s public `with_review_line`. It reports `done` when a run line is under the title. `slice.py readiness` adds `review missing` when a required review never ran. `/plan` and `/system-design-planning` call the trigger instead of reviewing every spec, and `/yolo`, `/auto-push`, `/make-it-simpler` and the ownerless routine lane pass `--unattended`. The Review line is read only from the title blockquote, through `spec_review.review_line`, which shares its locator with the writer.
- Learnings captured: [Session-start fresh-graph test flakes under parallel load](solutions/bugs/session-start-fresh-graph-test-flakes-under-parallel-load.md) (open). The reader/writer split the gate review caught is the pattern in [Metadata parser read a different span than the writer owned](solutions/bugs/metadata-parser-read-a-different-span-than-the-writer-owned.md).
### [2026-12-15] — one weekly simplify routine; tidy routine retired

- Key changes: `/make-it-simpler` rewritten around a static review prompt (shared code, dead code, leftovers, shortcuts, slow paths, always-loaded bulk) and a proof bar; `--weekly` reviews the week's merges and the tree's largest costs and ships one PR, carrying an open earlier PR forward. `signals.py`, `lens.md`, `safe-moves.md` and `test-make-it-simpler.sh` deleted; the simplify lane chain is `/make-it-simpler -> /quality-gate -> /wrap-up-session`. The tidy routine, lane and prompt deleted; `/tidy` stays a hand-run skill.
- Why: the daily routine's text signals only found wording drift in its own docs (#559, #560, #563, #580), each wrapped in a spec and plan, and unmerged PRs were pruned and redone. Learning: `tasks/solutions/process/a-routine-that-finds-work-by-text-signals-ends-up-editing-its-own-docs.md`.

### [2026-12-17] — A review that did not run never satisfies the gate (#578)
- Key changes:
  - `record` stamps `spec <hash>` on every `> Review:` line. The hash is `plan_model.review_sha256`: the spec without that line, § Build Order or the `RV` rows.
  - `plan_model.review_status` is the line grammar's only reader.
  - `slice.py` never treats a `not run` line as done. It refuses a review of an earlier version only when the run is unattended (`review stale`).
  - `spec_review.py waive` writes the owner's waiver once `RV<run>` is settled on B. The waiver passes only when the run is attended, and when it covers an earlier version it is labelled as such.
  - The plan page header shows the review status.
  - specs/spec-review.md R9 is closed.
- Learnings captured: none.
### [2026-12-15] — Session-efficiency audit: faster suite, review rounds, lighter session start
- Key changes: `tests/run.sh` runs one job per CPU by default and, on Windows with Docker answering, hands the run to `tests/docker.sh`. `cached-suite.sh` is one lock: a second run waits (up to 3 h, then exit 3), a dead holder is taken over, and ownership is the exclusive owner write. `receipt.py` counts gate rounds; from round 3 no SHOULD-FIX derives HOLD. `/memory-maintain` leaves session start for wrap-up; AGENTS.md says "wrap up" means `/wrap-up-session` and adds a docs-only light path. `task-registry select` re-reads an empty GitHub pool once. Sixteen closed todo rows ticked.
- Learnings captured: none.
### [2026-12-15] — simplify: /system-design-planning cites /plan for the spec-prose rule (#579)
- Key changes: the "Write it to be read" rule keeps one home in `/plan` (label `**Write it to be read.**`, so it can be cited by name); `/system-design-planning` cites `/plan` § *Write it to be read* (334 → 331 lines). `tests/test-plan-render.sh` § editorial asserts the phrases in `/plan`, their absence from `/system-design-planning`, and the citation.
- Learnings captured: [Search test pins by the rule's phrases](solutions/process/search-test-pins-by-the-rules-phrases-not-its-label.md), [A shallow routine clone gives /quality-gate a stale merge-base](solutions/tooling/a-shallow-routine-clone-gives-quality-gate-a-stale-merge-base.md).
### [2026-12-15] — weekly simplify: week of 2026-12-15
- Key changes: carried #580 forward (the "Write it to be read" rule's one home in `/plan`, #579); deleted four `/debug` reference files no SKILL.md links (−236 lines); dropped `Config.is_configured` and `Task.is_linked`, which nothing reads.
- Not done: `tests/test-routine-selectors.sh` is the suite's slowest file (95 s of 407 s serial) because each of its ~1,850 `gh` mock calls starts bash plus Python (~45 ms); the open #582 already changes that mock and test, so it is left to that PR.
- Learning captured: [A skill file no SKILL.md links ships and reaches no session](solutions/process/a-skill-file-no-skill-md-links-ships-and-reaches-no-session.md).
### [2026-12-19] — simplify: one routine-name check for task-registry select and claim
- Key changes: `_select` and `_claim` share `_routine_refusal`, which absorbs `_producer_refusal` (task-registry.py +18 −22, same messages and exit codes).
- Not done: `tests/test-routine-selectors.sh` is still the slowest file (106–123 s); the 3 s `listing_settle_seconds` re-read is not the cause (103 s with it set to 0).
- Learnings captured: none — the stale merge-base on a shallow clone is already [documented](solutions/tooling/a-shallow-routine-clone-gives-quality-gate-a-stale-merge-base.md).
### [2026-12-21] — weekly simplify: week of 2026-12-21
- Key changes: carried #585 forward (one routine-name check for `select` and `claim`); dropped the removed wrap-up gate's leftovers from `tests/test-pre-push-gate.sh` (the fixture's `tasks/todo.md` and an unused `short()` helper, −4 net lines).
- Not done: `tests/test-routine-selectors.sh` takes ~110 s on the host but ~290 s in the `TEST_IN_DOCKER=1` container, past the default 300 s file timeout at 4 jobs, so the container suite needs `TEST_FILE_TIMEOUT=600` until the file gets faster.
- Learnings captured: none.
### [2026-12-21] — build: weekly session recap (specs/session-recap.md)
- Key changes: new `/session-recap` skill and `session_recap.py` (window, ingest, deep, local, publish, analysis) writing a private data repository; `read_transcript.py` returns prompts, assistant text and typed slash commands; spec § Snapshots and D19 say a window's cost subtracts only lines from earlier weeks.
- Not done: no test covers scrubbing a home-directory `cwd` before it becomes `repo` (review nitpick, left open); the live tool shapes are untested by design (synthetic data only).
- Learnings captured: [a STOP or unapproved HOLD parent makes a delta receipt stale](solutions/process/four-unresolved-should-fix-make-a-hold-and-a-delta-receipt-inherits-them.md) (confirmed again).
### [2026-12-21] — Build: check every PR for wrap-up in CI
- Key changes: `.github/workflows/wrap-up-check.yml` runs `wrap-up-session/scripts/pr_wrapup_check.py` on every PR (advisory). A code PR passes with a run record for its branch in its merge-base diff plus a `Quality receipt:` body line, a `Wrap-up: skipped — <reason>` line, or a diff of only base-declared `Docs only:` paths and `tasks/**`. `batch.py` exposes the shared `docs_only_match` and `base_docs_only`; AGENTS.md declares `Docs only: README.md docs/** specs/**`, which also turns on wrap-up's docs-only suite skip.
- Not done: the job summary shows only a skip's reason; a failing run's explanation is on stderr, in the step log (gate finding 1.2, NITPICK).
- Learnings captured: none.
### [2026-12-21] — Build: resolve each wait once (#587)
- Key changes: `.agents/references/waiting.md` is the one wait rule: the host's notification, else its blocking wait, never a poll loop of our own; a refusal is not a result; a worker never ends its turn on a running job. Build, debug, verify-evidence, wrap-up, closure-actions and AGENTS.md step 4 cite it; `/verify-evidence` lost its fixed poll schedule. A first version added `job.py` and a `[WAITING] job <id>` transfer protocol; Joao judged it scaffolding the hosts already provide, and both were removed before merge.
- Not done: the host-only `clean filter fixture` failure in `tests/test-gate-integrity.sh` (rm-guard shim) still needs `TEST_IN_DOCKER=1` for a clean run.
- Learnings captured: none.
### [2026-12-21] — Research: session-efficiency baseline for #589
- Key changes: `eval/scripts/context-efficiency.py` measures necessary and redundant rereads, compactions, handoff bytes, first-turn context and unknown usage from the transcripts a `claude plugin eval --keep-temp` run keeps; `read_transcript.py` now records compaction lines, compaction-summary bytes and no-usage messages. Baseline at `tasks/eval-results/session-efficiency/baseline-2026-12-21.md` (core 20 runs, read-shunt 22 runs).
- Finding: zero rereads, compactions and handoffs in all 42 runs, so these suites cannot show a #587/#588/#589 saving; #589 needs a long-session compaction case first.
- Learnings captured: none — the finding lives in the baseline doc.
### [2026-12-21] — Build: slice-close checks (specs/slice-close-checks.md)
- Key changes: a project may declare `Lint: <command>` and `Typecheck: <command>` below the `AGENTS.md` end marker; `/build` runs them directly at Slice Close before `slice_outcome.py` and again after the quality gate's fixes, and runs nothing when neither is declared (Phase 2's "if configured" linter step is gone). A slice closes when every criterion has a passing test; § Build Order gains a `Test first` column, and only marked criteria run through `/tdd`, which lost its universal rule, its delete-the-code line and its red-flags list. AGENTS.md step 4, README, the improve and build lanes, the improve routine prompt, `/yolo` and `/auto-push` say the same; `/debug` and the `fix` lane keep their failing test first.
- Not done: `/build`'s `## Phase 1 — Slice Execution (TDD Loop)` heading keeps its name (gate NITPICK; lean-build-skill keeps phase headings); the visual plan page does not show the `Test first` column.
- Learnings captured: none — the host-only clean-filter failure and `TEST_IN_DOCKER=1` are already recorded.
### [2026-12-21] — Build: detect stalled attempts (#588)
- Key changes: `/build` § *When the evidence stops changing* replaces "when a fix fails twice". An attempt is a hypothesis, a change and the smallest direct proof; new evidence is progress, an attempt that shows nothing new (or a source-only verifier GO, folded in from #468) is a stall, which earns one strategy reset and then a `> Blocked:` line naming the failure owner. Failed attempts leave `> Tried:` lines in the plan file. The delegated slice returns `stalled:`, which the session-viz mod now recognises as the escalation marker; `/debug`, wrap-up's full-suite repair and every caller cite the rule.
- Not done: `mods/session-viz` tests need the `claude-code/testing` engine, absent in cloud containers, so only a stubbed probe ran. verify-evidence's "Auth fails twice" and verify-deployment's "consume a fix attempt" still count; both are outside this spec.
- Learnings captured: none.
### [2026-12-22] — Build: Windows CI (#130, specs/windows-ci.md)
- Key changes: `.github/workflows/tests-windows.yml` runs `bash tests/run.sh` on `windows-latest` under Git Bash with a native Python, skipping docs-only changes. It cancels superseded runs, times out at 45 min, keeps the full log as an artifact and isn't required. `tests/expected-failures.txt` gains the first CI run's 1,189 failures as `msys-ci` rows under #129, and 15 rows the runner passes narrow to `msys` (dev host only). `tests/test-run-sh.sh` pins the workflow's contract.
- Not done: diagnosing the recorded failures (#129); making the check required once it's green on the baseline (#130's last criterion).
- Learnings captured: tasks/solutions/tooling/windows-ci-runner-differs-from-a-windows-dev-host.md.
### [2026-12-22] — Fix: visual plan theme in every install, every refusal in one run (#288, #486)
- Key changes: the theme half of #288 landed through #283 (`.agents/references/jplugin-theme.css`), so this branch dropped its own move to the visual-plan skill after merging master; `plan_render.py` puts its own directory on `sys.path`, so `python3 -I` works. Spec parsing collects every refusal (row by row, section by section, through `plan_md.Refusals`) and `plan_render.py --check` lists them without writing. The visual-plan SKILL.md states the table contract and triggers on hand-written specs; AGENTS.md step 2 says to run `/visual-plan` before asking approval of any spec. #288 part 1 (/plan renders after /slice) was already on master.
- Not done: `slice.py readiness` and `spec_review.py` still report only the earliest refusal.
- Learnings captured: none.
### [2026-12-22] — Fix: read Codex token usage (#574)
- Key changes: `read_transcript.py` reads a Codex rollout (picked by a first `session_meta` record) into the same `Transcript`: per-response `token_usage_record` usage per model, or on an older rollout the growth of cumulative `token_count` totals; prompts, assistant text, tool calls, cwd and branch. `iter_sessions` walks Codex's date folders and `session_id` maps a rollout name to its id, so the recap's `local` reader takes `--root ~/.codex/sessions`. Wrap-up and `run-ledger.md` pass `$CODEX_THREAD_ID` on Codex. `run_ledger.py stats` counts an unpriced PR's tokens and gives its cost as `unknown — unpriced on <k> of <n> merged PRs`.
- Not done: Codex models have no row in `token_cost.py`, so Codex cost stays unknown; a Codex sub-agent's rollout is a session of its own, not joined to its parent.
- Learnings captured: tooling/capture-a-real-codex-rollout-against-a-local-stub-model.md.
### [2026-12-22] — Read Pi token usage (#575)
- Key changes: `read_transcript.py` reads Pi session files into the same `Transcript` (header id as session id, every billed entry, a fork's copied prefix skipped), so `session_recap.py local --root ~/.pi/agent/sessions` puts Pi usage in the private store and `run_ledger.py stats --usage` joins it. Wrap-up and the run-ledger reference pass `$PI_SESSION_ID`. Session ids may hold a `.` (Pi's `--session-id`); `parse_instant` moved into `read_transcript.py`.
- Not done: the issue's ACs predate PR 603, so the Pi join test lives in `tests/test-session-recap.sh`, not `tests/test-run-ledger.sh`. No live Pi install was read, only its 1.11.0 docs and source. An unpriced model's tokens in `stats` are the Codex thread's (#574) change.
- Learnings captured: tooling/pi-session-files-copy-the-parent-on-fork.md.
### [2026-12-22] — Fix: visual recaps in the shared jplugin design (#283)
- Key changes: the page theme moved from `design/plan-theme/plan.css` to `.agents/references/jplugin-theme.css`, so Pi and Codex installs (which copy only `.agents/`) carry it; visual-plan could not render there before. `visual-render.py` no longer wraps html-presentation's legacy template: it builds recaps from `plan_page.render_shell`, `toc_nav`, `render_controls(blockers=False)`, `section_wrap` and `Slugs`, colours diff lines at render time and turns `keychange-*` sections into an ARIA tab set. html-presentation keeps its own template as the general narrative format, and its skill text says plans and recaps do not use it. New `tests/test-recap-page.sh` browser check (1440/390/375 px, light and dark); install tests render a plan and a recap from `~/.agents`.
- Behaviour changes: `visual-render.py --mode` is gone (recaps were always report mode); section icons are not drawn; contents entries are plain text on plans too.
- Not done: `tests/test-plan-page.sh` has no way to point at a Chromium binary when the Python playwright's own browser is missing (the recap check takes `PLAN_PAGE_EXECUTABLE`).
- Learnings captured: tasks/solutions/architecture/a-runtime-asset-lives-in-the-jplugin-root.md
### [2026-12-22] — Research: resuming from a bounded handoff (#589)
- Key changes: `evals/resume` (six cases on the core csvtool fixture: open, stale evidence and skipped gate, each resumed from the full earlier conversation or from `tasks/handoff.md`), `gates.py` (gate PASS after the last change, code and rule reads, context bytes, from kept traces), `tests/test-resume-evals.sh`. Result at `tasks/eval-results/session-efficiency/resume-2026-12-22.md`.
- Finding: in 24 runs no resumed session trusted the stale PASS or skipped the gate; the handoff form was as correct as full context but not cheaper. Keep the format; evidence pointers should name what they cover and "Done" should list every change. Adopting it in `/checkpoint` and the PreCompact snapshot is the follow-up.
- Learnings captured: 1 — `tasks/solutions/tooling/claude-plugin-eval-sandbox-bash-cannot-write-the-workspace.md`.
### [2026-12-22] — Fix: share the installers' template-history queries (#553)
- Key changes: `scripts/template-history.sh` holds the history check, the deletion log, the shipped versions (`-m`) and the hash (`hash-object --path`); `install.sh` and `scripts/prune-superseded.sh` source it. install.sh's persona check (`shipped_template_copy`, now `shipped_persona_copy`) gains `-m`, `--path` and per-path blob matching; its deletion log gains `--full-history`. Tests cover a CRLF checkout, a merge-only version and the helpers.
- Learnings captured: tooling/a-crlf-test-needs-path-scoped-attributes-to-prove-hash-object-path.md
### [2026-12-22] — Fix: Codex legacy lifecycle hooks and /hooks review guidance (#601)
- Key changes: `render-codex.py --merge-hooks` keeps one jplugin handler per event by rewriting a pre-rename or stale entry in place (the current one wins over an older copy), names any hook a removed copy moved, and lists unverified `workflow_*` lifecycle scripts and compound commands with their event and exact command, never editing them. `--preview` reports the merge without writing (`install-codex.sh --preview` now includes it); a real run writes only on change and keeps `hooks.json.jplugin-backup` as a byte copy. Each added or changed handler is named for review in `/hooks`; the installer approves nothing. Spec: `specs/codex-legacy-hook-review.md`.
- Behavior change: a compound command naming a pre-rename hook file is no longer deleted; the installer's two fixed closing lines are replaced by the renderer's report.
- Not done: the Claude Code `~/.claude/settings.json` PreCompact case #601 names as separate; no `install.sh` ever registered it.
- Learnings captured: 1 (`tasks/solutions/patterns/rewrite-a-codex-hook-in-place-rather-than-delete-and-append.md`).
### [2026-12-22] — Feature: a declared GitHub provider owns the task index (#550, #552)
- Key changes: `task-registry list` (`--all`, `--offline`) prints open work wherever the index lives; under an explicit `provider = github`, `upsert` writes issues and `tasks/details/<id>.md` pending records, never `tasks/todo.md` rows, links plan deferrals as sub-issues of the feature issue, and deletes a pending record once published. `retire-index` converts a leftover `tasks/todo.md` in one run. Hooks read `list --offline`; the session banner counts pending records and its file-index count now matches bulleted rows. /go lane blocks go to `tasks/lanes/<branch-slug>.md`; /sweep and /tidy ledgers go to the host checklist. This repo's `tasks/todo.md` is retired (recover with `git show dad90d0:tasks/todo.md`). Spec: `specs/tracker-owned-index.md`.
- Behaviour changes: an auto-detected GitHub provider keeps `tasks/todo.md`; `/wrap-up-session` reads the lane from the branch's lane file.
- Not done: publishing the never-published local records as issues waits on the owner's OK.
- Learnings captured: tooling/check-a-quality-receipt-with-the-receipt-script-that-wrote-it.md
### [2026-12-22] — Build: lean /build skill (specs/lean-build-skill.md, #471)
- Key changes: `/build`'s SKILL.md goes from 5,586 to 3,497 words (`LC_ALL=C wc -w`). It opens with six unconditional rules, and its fixed report template becomes six report contents. Parallel dispatch, crash resume and routine-branch handling move verbatim into `references/parallel-dispatch.md`, `resume.md` and `routine-branches.md`. Step 0.5 enters a worktree by default and stays put in a linked worktree or when `CLAUDE_CODE_REMOTE` is set. The build-eval fixtures now hold three features with current-format plans (textkit is new). A 12-run comparison, two arms over three fixtures, recommends **keep**: AC coverage and green share are equal, and cost is within the 1.25 margin (`tasks/eval-results/lean-build/2026-12-22/results.md`).
- Not done: the feature issue upsert ran as a dry run only, because the repo is public and publishing waits on the maintainer. Four conditional references (resume, routine-branches, design-stack-gates, candidates) are unmeasured because no fixture meets them.
- Learnings captured: 1 (`tasks/solutions/tooling/pin-word-counts-and-headless-evals-to-a-neutral-environment.md`).
### [2026-12-22] — Feature: MCP servers in the weekly session recap (#481)
- Key changes: the recap's Deep reads section lists each MCP server by calls and by the sessions that called it, rolled up from the `tool_calls` the deep and local readers already record (`mcp__<server>__<tool>` belongs to `<server>`). Spec § Recaps and AC5 name the line.
- Not done: the sessions count is tested with one deep session per server only (gate nit). Light lines still carry no tool calls, so the line covers the ten costliest project/cloud sessions and every local one.
- Learnings captured: none.
### [2026-12-22] — Feature: feedback lens in `/quality-gate` (specs/feedback-lens.md)
- Key changes: the gate's reviewer reads a sixth lens, `feedback`, which asks what each touched tool, command, hook or dispatch returns to the agent on success, truncation, timeout and a wrong argument. `feedback-probe.py` runs a command on one path and exits 1 when the return is uninformative, 0 when it is informative and 2 when the path was not reached. `receipt.py` takes its lens files from `review_evidence.LENSES`, and `receipt.py write` now requires a `feedback:` line, so receipts minted before this change are stale.
- Windows: a test that writes paths into JSON needs `cygpath -m`; Git Bash converts only command-line arguments for a native Python.
- Not done: the probe judges commands and servers with a port; a dispatch's reply needs another reproduction. How often a reviewer finds a seeded feedback defect was not measured.
- Learnings captured: 1 (`tasks/solutions/tooling/a-host-git-template-changes-every-fixture-repo.md`).
### [2026-12-23] — Build: one approval across retries and handoffs (specs/standing-approval.md, #467)
- Key changes: `.agents/references/asking-the-person.md` (under 250 words) states one rule, ask before a step the run cannot undo or one only the person can decide, with five examples; `/build`, `/debug`, `/verify-evidence`, `/refresh` and `/checkpoint` cite it. What the person says during a run is a `> Owner:` line under the plan's `## Plan:` heading (or `## Owner` in the checkpoint), which every resume reads. `/debug` Phase 0.5 proceeds instead of waiting, `/checkpoint` commits without asking, `/refresh` writes chat-only instructions as Owner lines, `pre-compact.sh` keeps the checkpoint's Owner lines on the same branch, and spec reconciliation copies the newest superseding line into its Decisions row. Eval suite `evals/standing-approval/` (4 cases) all pass on the final run.
- Behavior change: `/checkpoint` commits its checkpoint and plan files without asking (was a y/n); `/debug` no longer waits for confirmation after the Top-3 block.
- Not done: the baseline's one failure, `tests/test-gate-integrity.sh` "clean filter fixture", comes from this container's git config and is untouched. Each eval case ran once (three times for private-unattended).
- Learnings captured: 1 (`tasks/solutions/process/approving-a-plan-is-not-approving-the-irreversible-steps-it-names.md`).
### [2026-12-23] — Build: /debug owns bug fixes, /build runs plans (specs/debug-owns-bug-fixes.md, #161)
- Key changes: `/build`'s `references/routine-branches.md` is deleted; its one live rule (a verification that cannot start after a confirmed reproduction is `verification-blocked` with `reproduction-state=reproduced`) is in `/debug` Phase 3, and `/build` Phase 1.5 stops on a blocked map on every branch. The perf lane and `/perf` Debug mode hand the fix to `/debug`, with the baseline as the red proof (new intake row, Phase 2 sentence). One test rule replaces two lane loops: a lane that names `/build` names `/plan` before it (`build` excepted). Lanes no longer describe `/quality-gate`. `/debug` rewritten from 2,168 to 1,499 words: no Iron Law, Top-3 block, report template, Key Principles or Error Handling.
- Behavior change: `/build` Phase 1.5 no longer exempts `routine/fix/` branches; `/debug`'s prelude asks for at least one ruled-out alternative instead of exactly three candidates; the perf lane has 6 steps.
- Slices built 2, 3, 1, 4: slices 1 and 4 waited for the standing-approval build (PR 635).
- Not done: `/debug`'s `/perf` intake row says "the Phase 1 reproduction" without the spec's "run verbatim" (gate nit, word budget). `fix.md` step 1 still says the prelude "stops before any edit until a candidate is confirmed", and `specs/standing-approval.md` still mentions the Top-3 block.
- Learnings captured: 1 (`tasks/solutions/tooling/grep-exclude-also-skips-files-named-on-the-command-line.md`).
### [2026-12-23] — Stacked PRs as a suggestion, not a mechanism (#284, re-scoped)
- Key changes: `wrap-up-session/references/closure-actions.md` § *Stacked PRs* tells the agent to weigh shipping a sliced build as a stack of GitHub's native stacked PRs (one per slice or run of adjacent slices) before the first push, when the slices are separable components with a real merge order; no size or count decides it. It names `gh stack init`/`submit --auto`, folding post-slice fixes into their slices with `--fixup`/`--autosquash`, per-PR handovers, and where the receipt and run record go. `/build`'s report item 6 and `/wrap-up-session` § *The Pull Request* point at it.
- Not done: #284's original criteria (line budget, `stack.py`, per-PR receipts, fixture tests) are superseded by the owner's re-scope; GitHub's native stacks rebase on merge, so no restack helper. `/wrap-up-session` § *Commit and push* step 2 raises the stack before the first push.
- Learnings captured: 0.
### [2026-12-23] — Follow-ups to #161: one word-count helper, AC8's measure, the fix lane's stale wait
- Key changes: `tests/word-count.sh` holds `count_words` (GNU `wc -w` in the C locale, counted in Python), sourced from the repo root by `test-lean-build-skill.sh`, `test-standing-approval.sh` and `test-doc-conventions.sh`. `specs/debug-owns-bug-fixes.md` AC8 and its size bound name that measure. `lanes/fix.md` step 1 no longer says `/debug`'s prelude stops before any edit until a candidate is confirmed.
- Not done: nothing.
- Learnings captured: none.
### [2026-12-23] — A small change can skip the spec (#629)
- Key changes: AGENTS.md § *Workflow* step 2 exempts a small, reversible change that crosses no component boundary, persisted data model or external contract from spec and plan (was: docs-only changes of a few lines). It states its decisions in the reply and still runs affected tests, `/quality-gate` and `/wrap-up-session`; unsure, unattended, or a crossing found mid-edit takes the spec route. The `improve` lane offers that route on interactive runs (steps 2 and 3 keep `skip:` rows, `/quality-gate` runs on its own) and cites AGENTS.md step 2 instead of the retired CLAUDE.md § *Spec First*.
- Not done: the `claude -p` routing probe from #629's comment (trivial-rename and a small feature skip `/plan`; a contract change still reaches `/system-design-planning`). The unattended `improve` routine prompt keeps the full route by design.
### [2026-12-23] — Fix: the reviewer judges UI captures, not the capture script (#247)
- Key changes: `visual_check.py` no longer reads the manifest's `visual_disposition`; a valid manifest proves capture and a clean browser run only. `append_ui_entry` takes the reviewer's own account of both captures (`Visual review:` in the log) instead of a `pass` string, and `e2e_evidence.py check` refuses a UI VISUAL PASS without that line. `/verify-evidence` tells the agent to open both PNGs and compare them with the design brief and the state's criteria. `specs/ui-design-stack.md` names the new log field.
- Behavior change: a project manifest that still carries `visual_disposition` is accepted and the field ignored; `append_ui_entry`'s last argument is now the review text.
- Not done: the review text is only checked for being non-empty, so a caller passing the old `"pass"` token still records it (gate finding, left as a known limit rather than a word blocklist).
- Learnings captured: none.
### [2026-12-23] — Name Motion as the default for UI motion (#512)
- Key changes: `design-stack/templates/DESIGN.md` § Motion adds one line: the `motion` package when the project can take a dependency, platform APIs (`linear()`, Web Animations, View Transitions) when it cannot. New on-demand `.agents/references/motion.md` gives per-import gzip sizes measured on `motion` 15.0.3 (3.3 KB `motion/mini` to 59 KB React), where `linear()` springs stop (no release velocity), the platform fallback and the re-measure command. `/build`'s UI pre-flight in `design-stack-gates.md` points at it.
- Not done: #512's five-scene rebuild criterion was dropped by the owner (recorded on the issue); the persona edit was dropped because `frontend-developer.md` no longer exists. Briefs with a non-spatial direction write their own motion rule, so they reach the default only through the `/build` pointer (gate SHOULD-FIX 1.3, a known limit).
- Learnings captured: none.
### [2026-12-23] — A trivial unpushed edit skips the gate too (#629 follow-up)
- Key changes: a routing probe (Sonnet, old vs new AGENTS.md, 12 runs) found the contract change still routed to `/system-design-planning` in every run, `/plan` never firing on small tasks in either version, and the widened exemption sending a one-variable rename through `/quality-gate` and `/wrap-up-session`. AGENTS.md step 2 now lets a trivial unpushed edit (a rename, a typo) skip both, and § Quality Gate names the exception; the same paragraph was trimmed to fit the 16 KiB budget.
- After PR 652 freed AGENTS.md space: the trimmed words are back, and the Wrap up step and the task-complete line name the same exception.
- Not done: nothing.
- Learnings captured: none.
### [2026-12-23] — Retire /prd, backlog.md and project-context.md; trim AGENTS.md
- Key changes: `/prd` is gone, with every reader of the two files only it wrote: `/plan`'s backlog intake and Step 5 divergence check, `/system-design-planning`'s backlog and context reads, `/build`'s project-context load and Phase 5, `/yolo`'s backlog pick and rule, `/wrap-up-session`'s architecture-drift check, the finding model's `[NON-FUNCTIONAL]` source, parallel dispatch's role table (now § *Context for the agent*), and the registry's unused `backlog_path`. The new-UI `/design-stack` rule (`spatial` default) moved into `/plan` Step 2. Step numbers inside skills are kept (gaps at /plan 5, /build 5); AGENTS.md's workflow is now steps 1-4 and `improve.md` cites step 1.
- AGENTS.md trims: Build step states what `/build` guarantees; suite declarations get a "Test commands" paragraph; Worker batches shortened; § Quality Gate folded into Review Gate Taxonomy; Code Graph dropped from Core Principles; Agents shortened.
- Not done: `scripts/migrate-learning-store.py` still writes a legacy Project Context section to `tasks/project-context.md` (gate SHOULD-FIX 1.4, known limit).
### [2026-12-23] — Implementation Paths as a before/after file map
- Key changes: a spec's § Implementation Paths is one `tree` fence (`+` new, `~` changed, `-` deleted, `>` moved; unmarked entries are context). New `visual-plan/scripts/plan_tree.py` parses it strictly (refusals with spec lines) and renders a file-map figure with mark counts and Before | After columns; `parse_diagram` routes `tree`, the theme styles `.file-map`. `/plan`'s template (outer fence now four backticks so the tree nests), the architecture template, `specs/README.md`, `readable-visual-plans.md` and `living-spec-reconciliation.md` describe it; spec-reconcile settles a tree once the base branch carries its change.
- Behavior change: older specs keep their bullet lists and still render. Frontmatter `implementation_paths` is unchanged.
- Not done: a one-space mark glued to its note (`a.py +new`) still parses as an unmarked name (gate round 2 NITPICK, known limit).
- Learnings captured: none.
### [2026-12-23] — One Decisions table, ADRs at wrap-up, /brainstorm retired (#463)
- Key changes: `/plan` and `/system-design-planning` write one § Decisions table (`| ID | Question | Decision | Why | Source | ADR |`), `/spec-review` writes RV rows in it and still fills old shapes; spec reconciliation gains § Write the ADRs, writing `ADR` = `yes` rows to `tasks/solutions/architecture/` with a `Source:` backlink; planners grep ADRs first. `/brainstorm` and its domain-modeling layer are deleted; `/plan` Step 1 runs `/grilling` with an approaches round; the `none` lane runs `/grilling`; `/learn` takes glossary terms from the session's spec.
- Behavior change: `/grill-me` points feature work at `/plan`; the session-recap fixture's unrouted skill is `diagram`.
- Not done: tests/test-gate-integrity.sh's clean-filter assertion fails in the cloud container (git 2.43) and on untouched master there; CI is the proof.
- Learnings captured: tooling/git-2-43-reports-a-filtered-file-of-another-size-as-modified.md.
### [2026-12-23] — Fix the Windows test failures (#129)
- Key changes: scripts that start bash or a named program resolve it with `shutil.which` (batch, candidates, resume gates, slice_outcome), so Windows Python no longer starts WSL's bash. `unattended_scan` joins CR LF continuations; `session_recap` refuses without tzdata, writes LF, and talks to git in UTF-8 (strict decode). `plan_page.source_href` falls back to a file URI across drives; slice, perf scan, registry config and visual_check print paths with `/`. tests/lib.sh gains `exe_shim`, `gh_mock`, `native_path` and `arg_path`; Windows CI installs tzdata and sets TMP/TEMP to runner.temp. tests/expected-failures.txt was regenerated from a run with no list: msys-ci rows 1,328 to 22, each remaining group with its cause named.
- Behavior change: `session_recap` stops with an install hint when Python has no time zone database, where it used to fail on the first zone lookup.
- Not done: the 22 remaining msys-ci rows (concurrent ledger writes, ln -s copies, cmd.exe in npm scripts, process trees, PATH under `env`); the dev-host `msys` rows were not re-checked; the non-UTF-8 refusal has no test (gate NITPICK, known limit). Making the Windows check required (#130) is the owner's call.
- Learnings captured: bugs/windows-python-cannot-run-an-extensionless-mock-and-finds-wsl-bash-first.md.
### [2026-12-23] — Routine-agnostic Jplugin (specs/routine-agnostic.md)
- Key changes: the registry loses `select`, `selectors`, `claim`, `workflow` and `escalate`, leases, `routine_branch.py`, `routine-prompts/` and wrap-up's `references/routines.md`. The harness schedules runs: a scheduled task's prompt is the skill call (`/sweep --routine <lens>`, `/make-it-simpler --weekly`, `/session-recap`), and an issue trigger runs `/go #N`. What survives moved to its owner: `wrap-up-session/references/unattended.md` (what "unattended" means, step ledger, scan, E2E handoff), `/go` § *Crossing the plan handover*, `/sweep` § *Steps*. Lane frontmatter is `cues` + `ends` only.
- Behavior change: every `task-registry` command but `doctor` exits 2 (was 1) on a configuration fault, so `/go #N` refuses a broken tracker. Old `[routines*]` sections still load and `doctor` prints one `obsolete:` line. The pre-push scan runs only on `UNATTENDED_SCAN=1`. `/sweep` and weekly simplify stop when started on the default branch.
- Not done: the weekly simplify scheduled task still names the deleted prompt file; it is edited once this PR merges.
- Learnings captured: none (run quirks went to project memory).
### [2026-12-23] — Four quick fixes: deployment runbooks, /eval Mode D, /grilling writes, plugin dead weight (#658-#661)
- Key changes: deployment verification has one home, `/verify-deployment` (now `harness: universal`, runbooks in `.claude/deployments/`); `/verify-evidence --scope deployment` is gone, closure-actions.md routes to `/verify-deployment` and keeps the no-section nudge inline with the right path; the github-checks wait reads the commit's check runs filtered by `check_contexts` at growing intervals (no fixed poll schedule). `/eval` gains Mode D, with vs without through `claude plugin eval`, plus the one-skill route (a plugin copy minus that skill, `evals/core/compare.py`); `/writing-skills`' checklist asks a new or grown skill to name its eval case. `/grilling` § Resumable planning deleted; it writes nothing. Deleted the `awesome-claude-code-subagents` gitlink, `mods/factory-board/` (spec marked retired) and the design study (`design/prototypes`, `design/screenshots`, QA files); DESIGN.md links the prototype at its last commit.
- Behavior change: `/verify-deployment` no longer uses `mcp__github__get_commit` or 15/30 s polling.
- Not done: #660's optional /grill-me fold; #661 step 2 (narrow the plugin source to a payload directory, needs an install check across install.sh, /sync, Codex and Pi).
### [2026-12-23] — The star map: an interactive map of the harness
- Key changes: `docs/map/` is a three.js page that draws the phases, lanes, skills, stores and files as a small solar system, with a tour, a Simplify overlay and a list view for phones and for browsers without 3D. `scripts/build-map.py OUT_DIR` generates its data from the tracked files of the repository; nothing generated is committed. `.github/workflows/map.yml` would build and deploy it to GitHub Pages on every push to master. Pages is off for the repository, so the job is skipped. `tests/test-map.sh` checks the generator and drives the list view at desktop, tablet and phone width.
- Behavior change: none in the harness itself. README's directory list names `docs/map/`.
- Not done: Pages stays off, because a public repository on a personal account cannot have a private Pages site. The 3D view is checked by hand, not in CI.
- Learnings captured: none.
### [2026-12-24] — Let a project skip the full suite for an isolated change
- Key changes: a project opts in with one `Isolated areas: apps/web/** apps/api/**` line below its `AGENTS.md` end marker. `batch.py mode wrap-up --base` then prints `affected` for a solo session when every changed path since the merge base sits inside ONE declared area and every other changed path is a `tasks/` record or a doc the `Docs only:` globs accept; everything else prints `full` after a `batch: <route> selected: <why>` line on stderr. `batch.py` grows `project_block`, `declared_globs`, `isolated_areas`, `affected_command`, `changed_since`, `record_or_docs` and `scope_summary`; `pr_wrapup_check.py` now reads the docs-or-record rule through `record_or_docs`. `/wrap-up-session` § *Full suite* runs the declared `Affected tests:` command on that route, states in `## Closure` that the full suite was skipped, by which declaration and what ran, and keeps the batch handover to `JPLUGIN_BATCH_ID`; § *Commit and push* leaves a `verified` bug document `verified` on the solo affected route, as a batch worker does. `closure-actions.md` gains § *Isolated-area route*; `specs/isolated-area-route.md` is new and `specs/suite-batch.md` AC1 is amended.
- Behavior change: a solo wrap-up in a project that declares `Isolated areas:` may push on the affected tests alone where it used to run the full suite. A project that declares nothing prints nothing new. Worker batches and `/build`'s baseline are unchanged — the baseline stays `full` because it runs before the session has changed anything and the declaration places a diff.
- Not done: `/build`'s baseline does not use the declaration, so a build session still pays one full suite there. `Isolated areas:` is documented in `closure-actions.md` only, matching where `Docs only:` lives.
- Learnings captured: patterns/every-declaration-that-decides-what-runs-must-be-read-from-the-merge-base.md.
### [2026-12-24] — Isolated-area route: the independent review's fixes
- Key changes: `changed_since` is now the union of the working tree, index and `HEAD` diffs plus untracked files, read from the repository root with `--no-relative`, `--ignore-submodules=none` and `--no-renames` — the docs-only skip shares it, so a change committed or staged and reverted on disk no longer passes either rule. `active_text` strips fenced code, HTML comments and the managed block before any declaration is read (docs-only included: a commented-out `Docs only:` no longer skips the suite). The isolated route requires exactly one active line of each declaration, refuses an area glob with no literal top-level directory, admits a `tasks/` record only where the base's `Docs only:` globs cover it, and drops to `full` when a changed path is named in the `Affected tests:` command. `/wrap-up-session` § *Full suite* now runs the declared `Lint:` and `Typecheck:` on the affected route and says a run selecting no test file falls back to the full suite.
- Behavior change: the claim is narrowed to "the declarations and the command line may not change" — a script the command reaches only indirectly is out of reach and the docs say so. `docs_only_patterns` validates only the line it honours, so a superseded malformed `Docs only:` line costs nothing.
- Not done: the submodule pointer move is covered by one test (`.gitmodules` `ignore = all`); Windows/Git Bash behaviour of the new root-anchored git calls is unverified here.
- Learnings captured: patterns/a-changed-path-scope-is-the-union-of-committed-staged-and-disk.md.
### [2026-12-24] — Isolated-area route: the re-check's command-path fix
- Key changes: `command_paths` splits the command on whitespace and shell punctuation, normalises each piece so `./x` equals `x`, and matches changed paths exactly — a directory argument (`npm --prefix apps/web test`) keeps the affected route again, and a changed script named with a leading `./` runs the full suite. A script the command reaches only through another script or a `cd` is a documented limit in `closure-actions.md` and the spec. The main example now shows `Docs only: docs/** tasks/**` beside `Isolated areas:`, with the reason: `/wrap-up-session` writes `tasks/` records on every run.
- Not done: the review's optional items — `--ignore-submodules=dirty` for untracked files inside a submodule, a reason printed when prose `<!--` or an inline triple backtick hides a declaration, a closing fence carrying trailing text, and the `Closes #<n>` issue link.
### [2026-12-24] — Delete the Docs only: line (#684)
- Key changes: AGENTS.md no longer declares `Docs only: README.md docs/** specs/**`. Every path it named is read by a test — README.md and specs/spec-review.md directly, every tracked file outside tasks/ and specs/ through the whole-tree sweeps in test-repo-identity, test-instruction-budget, test-plugin-manifest and test-doc-conventions, and specs/ through test-doc-conventions' retired `/slice --file` grep — so nothing was left to narrow to and the line is gone. .github/workflows/tests-windows.yml drops both `paths-ignore` lists, so the Windows job now runs on every pull request and push; tests/test-run-sh.sh asserts the workflow ignores exactly the globs AGENTS.md declares in either state. tests/test-docs-only-line.sh is new: it reads the real AGENTS.md through batch.py's own docs_only_match and record_or_docs and routes README.md, specs/spec-review.md and every artefact `tests/affected.sh --declared` lists. specs/windows-ci.md (Behavior, D1, AC1, implementation paths) and specs/wrap-up-pr-check.md (edge case, D4) record the change.
- Behavior change: a docs-only branch no longer skips the local suite or the Windows job, and a docs-only PR now needs a run record, a `Quality receipt:` line or a `Wrap-up: skipped — <reason>` line to pass the advisory wrap-up check. The Linux suite already ran on every PR.
- Not done: no `Docs only:` declaration exists for downstream projects to copy from this repository; the globs remain documented in wrap-up-session's closure-actions.md as a project option. Windows CI's first run without the ignore list is unverified here.
- Learnings captured: patterns/docs-only-must-name-only-paths-no-test-reads.md.

### 2026-12-25 — state-machine findings refresh
- Key changes: dropped the deleted claim machine from `.jplugin/state-machines/findings.json` and re-cited the lock and phase machines (#687)
- Learnings captured: [findings outlived the code they cite](solutions/bugs/state-machine-findings-outlived-the-code-they-cite.md)


## 2026-12-28 — #680: oracle, delegate and advisor leave the Pi model map

Unattended autopilot run. The planner-floor reviews now dispatch `reviewer` with a per-run planner `model` only below planner tier; `subagents.planner` is the id's one home. The source commits were cherry-picked from the earlier run's local branch, which had stopped at a HOLD. Gate round 1 here also ended HOLD (`25754c8f`): three assertions deleted on purpose plus a missing provenance test for `planner`. The test was written and a second full-scope round returned GO (`455e66ad`).

## 2026-12-28 — #638: user-scope harness walkthroughs

Ran the installed build, quality gate and wrap-up skills in an isolated Codex and Pi
fixture. Verified skill paths and bodies from the session records, each GO receipt and
each push to the local bare remote. The walkthrough log records the first Codex surface
check failure and the clean retry, plus the GitHub-only steps the local fixture could not run.

### [2026-12-29] — Prose-dependency record removed
- Key changes: deleted the prose-dependency regex, its three helpers and both `Task.extra` writes from the task registry (#686); no output changes.
- Learnings captured: none

### [2027-01-01] — Star Map Solar System Viewer v3 (#702)
- Key changes: delivered the 24-asset public Solar System media pack and pure-stdlib SHA-256/bitstream validator (`scripts/map_assets.py`), celestial & role/moon inventory resolver (`docs/map/celestial.json`, `docs/map/moon-catalog.json`, `scripts/map_inventory.py`), 8-planet & Saturn radial-ring WebGL2 viewer with pilot 2K/detail materials, 4 lazy credited photo inspection cards, Guided Tour + 4-block Dysnomia card, 390 px offline List parity, `snapshot_schema: 2` evolution & PR `validate-transition`, offline SRI WebGL2 orientation checks, and reconciled living spec & E2E walkthrough (`specs/star-map.md`, `tasks/e2e-log.md`).
- Behavior change: Star Map replaces abstract phase spheres with Sun, Mercury, Venus, Earth, Mars, Ceres/Vesta belt, Jupiter, Saturn with rings, Uranus, Neptune, Pluto, Haumea, 45 named skill moons, provisional new-skill satellites, progressive globe tiers, and lazy photo lightbox inspection while preserving offline List fallback.
- Not done: Windows/Ubuntu hosted CI and live GitHub Pages publication await PR push and workflow completion.
- Learnings captured: none
### [2027-01-01] — Native Antigravity support
- Key changes: built eight slices covering the native bundle, hook adapter, scoped installer, workspace bootstrap, conservative dispatch, setup guidance and isolated release driver; fixed the eight fresh-review findings.
- Evidence: strict real package validation passed with zero errors and warnings; live isolated-home discovery and hook delivery remain blocked by missing prepared authenticated fixture homes.
- Learnings captured: [native runtime projection](solutions/architecture/project-native-antigravity-from-the-shared-runtime.md), [workspace snapshot](solutions/architecture/install-workspace-antigravity-as-a-contained-snapshot.md), [single active scope](solutions/architecture/choose-one-active-antigravity-scope-per-session.md).
