<!-- task files migrated from ea1ddafd93f7f31ad6ed6922cdbe96aedca6030b -->

- [ ] Define finding resolution per owner, and remove the owner carve-out from every gate <!-- task-id: review-gate.define-finding-resolution --> — The word "unresolved" is load-bearing in four commit gates and defined nowhere, so each gate re-derives it and two deri… ([review-gate.define-finding-resolution](tasks/details/review-gate.define-finding-resolution.md))
- [ ] Collapse the seven-region syncable-path enumeration into script-owned data <!-- task-id: sync.syncable-paths-single-source --> — the list is retyped in seven regions across three files; deterministic retirement made it machine-read for the first time ([sync.syncable-paths-single-source](tasks/details/sync.syncable-paths-single-source.md))
- [ ] A syncable root retired upstream leaves permanent orphans <!-- task-id: sync.retired-root-orphans --> — retirement works within declared roots; removing a whole root from the doc block leaves the project's copy forever ([sync.retired-root-orphans](tasks/details/sync.retired-root-orphans.md))
- [ ] Bound the retirement blast radius before --apply deletes <!-- task-id: sync.retire-blast-radius-cap --> — the plan is printed but nothing acts on it; a cap bounds defects that inflate the set ([sync.retire-blast-radius-cap](tasks/details/sync.retire-blast-radius-cap.md))
- [ ] A root retired upstream turns a valid sync-keep into a hard failure <!-- task-id: sync.stale-root-blocks-retirement --> — a pattern naming a root the template dropped exits 1 and blocks every unrelated retirement ([sync.stale-root-blocks-retirement](tasks/details/sync.stale-root-blocks-retirement.md))
- [ ] Adjacent unbounded quantifiers make the glob matcher hang <!-- task-id: glob-matcher-redos --> — `**`/`*?` runs compile to catastrophic backtracking; fix belongs with the shared-matcher extraction ([glob-matcher-redos](tasks/details/glob-matcher-redos.md))
- [ ] Step 6.4 deletes after Step 6 already asked the user to commit <!-- task-id: sync.retirement-lands-after-commit --> — pre-existing ordering, amplified now the deletion set is computed rather than four fixed paths ([sync.retirement-lands-after-commit](tasks/details/sync.retirement-lands-after-commit.md))
- [ ] The bootstrap candidate protects a generated skill file-by-file <!-- task-id: sync.candidate-emits-per-file-patterns --> — one exact rule per file, so anything added to a project-local skill is a fresh retire candidate ([sync.candidate-emits-per-file-patterns](tasks/details/sync.candidate-emits-per-file-patterns.md))
- [x] task-registry: provider-selection docs claim "no config = local + offline"; a GitHub remote actually selects github <!-- task-id: task-registry.provider-selection-docs-drift --> — Two documents state that a project without docs/task-tracking.md resolves to the offline local provider. The real order… ([#95](https://github.com/Joaovsales/jplugin-agentic-development/issues/95))
- [ ] task-registry: github provider reports native_hierarchy/native_dependencies false, but gh now exposes parent, subIssues, blockedBy and blocking <!-- task-id: task-registry.github-native-hierarchy-and-dependencies --> — The github provider hardcodes native_hierarchy=False and native_dependencies=False, so link_parent and add_dependency d… ([#97](https://github.com/Joaovsales/jplugin-agentic-development/issues/97))
- [ ] routines: implement the `build` routine (deferred from the first category-routines PR) <!-- task-id: routines.build-routine --> — specs/category-routines.md defines four routines. Three (plan, fix, improve) ship in the first PR. `build` is deferred… ([#98](https://github.com/Joaovsales/jplugin-agentic-development/issues/98)) (blocked-by: task-registry.github-native-hierarchy-and-dependencies)
- [x] Preserve published issue references across local-pending upserts <!-- task-id: task-registry-local-pending-upsert-shadows-published-reference --> — When an approval-gated upsert falls back to the local provider for a task already linked to GitHub, the local provider… ([#117](https://github.com/Joaovsales/jplugin-agentic-development/issues/117))
- [x] verify-task-registry is absent from every skills inventory surface <!-- task-id: tidy.claude-md.verify-task-registry-is-absent-from-every-skills-inventory-surface --> — The skill ships in both trees but appears in no skills table and not in the session-start banner, so it is invisible to… ([#142](https://github.com/Joaovsales/jplugin-agentic-development/issues/142))
- [x] Sixteen closed plan blocks are still in the todo index <!-- task-id: tidy.tasks-todo-md.sixteen-closed-plan-blocks-are-still-in-the-todo-index --> — tasks/todo.md is specified as an index but carries 16 fully-checked plan blocks older than the last two session summari… ([#143](https://github.com/Joaovsales/jplugin-agentic-development/issues/143))
- [x] Verify issue closure after a PR merged by the GitHub Actions app <!-- task-id: issue-linkage.agents-skills-wrap-up-session-references-routines-md --> — A PR whose body carried a single, correctly linked Closes #N merged into the default branch and the issue stayed open.… ([#146](https://github.com/Joaovsales/jplugin-agentic-development/issues/146))
- [x] skill-form citations are never resolved <!-- task-id: tech-debt.tests-test-citations-sh.skill-form-citations-are-never-resolved --> — tests/test-citations.sh resolves only `<path>.md` § *Heading* citations. A `/skill` § *Heading* citation is never check… ([#235](https://github.com/Joaovsales/jplugin-agentic-development/issues/235))
- [ ] Reconcile specs/compound-engineering-adoption.md with current learning-store, review and guard behavior <!-- task-id: spec-reconciliation.specs-compound-engineering-adoption-md --> — The legacy spec was updated for per-track overlap scoring (#168), which triggers its migration (implementation_paths, I… ([spec-reconciliation.specs-compound-engineering-adoption-md](tasks/details/spec-reconciliation.specs-compound-engineering-adoption-md.md))
- [x] Move subagent-resilience.md into .agents/references/ so every dispatching skill can cite it <!-- task-id: tech-debt.agents-skills-build-references-subagent-resilience-md --> — Four skills restate the sub-agent dispatch checklist because its home sits under /build's references/, a path that does… ([#391](https://github.com/Joaovsales/jplugin-agentic-development/issues/391))
- [x] Thin reviewer personas that preload one shared review skill <!-- task-id: design.agents-agents-code-reviewer-md --> — superseded: the personas were removed (#548). — Reviewer personas restate the dispatch contract and the finding model, and the copies drift (#375). Keep thin personas… ([#392](https://github.com/Joaovsales/jplugin-agentic-development/issues/392))
- [x] duplicate-rule in .agents/skills/quality-gate/SKILL.md <!-- task-id: simplify.agents-skills-quality-gate-skill-md.duplicate-rule-in-agents-skills-quality-gate-skill-md --> ([#372](https://github.com/Joaovsales/jplugin-agentic-development/issues/372))
- [x] duplicate-rule in .agents/skills/build/SKILL.md <!-- task-id: simplify.agents-skills-build-skill-md.duplicate-rule-in-agents-skills-build-skill-md --> ([#368](https://github.com/Joaovsales/jplugin-agentic-development/issues/368))
- [x] duplicate-rule in .agents/skills/auto-push/SKILL.md <!-- task-id: simplify.agents-skills-auto-push-skill-md.duplicate-rule-in-agents-skills-auto-push-skill-md --> ([#358](https://github.com/Joaovsales/jplugin-agentic-development/issues/358))
- [x] duplicate-rule in .agents/agents/code-reviewer.md <!-- task-id: simplify.agents-agents-code-reviewer-md.duplicate-rule-in-agents-agents-code-reviewer-md --> ([#375](https://github.com/Joaovsales/jplugin-agentic-development/issues/375))
- [ ] test-pre-push-gate.sh gitenv fixture fails on Windows: npm runs its script through cmd.exe <!-- task-id: bug.tests-test-pre-push-gate-sh --> — The 'Pushing repo's git env' case writes a POSIX script (env | grep ... && exit 1 || exit 0) into package.json; on Wind… ([#393](https://github.com/Joaovsales/jplugin-agentic-development/issues/393))
- [ ] test-session-start.sh drift case flakes on Windows: the hook's 5 s fetch can time out against a local fixture <!-- task-id: bug.tests-test-session-start-sh --> — The 'a template commit changing the block' case expects TEMPLATE DRIFT, but session-start.sh only computes drift when '… ([#395](https://github.com/Joaovsales/jplugin-agentic-development/issues/395))
- [x] duplicate-rule in .agents/skills/slice/SKILL.md <!-- task-id: simplify.agents-skills-slice-skill-md.duplicate-rule-in-agents-skills-slice-skill-md --> ([#308](https://github.com/Joaovsales/jplugin-agentic-development/issues/308))
- [x] citation-drift in .agents/skills/tidy/SKILL.md <!-- task-id: simplify.agents-skills-tidy-skill-md.citation-drift-in-agents-skills-tidy-skill-md --> ([#309](https://github.com/Joaovsales/jplugin-agentic-development/issues/309))
- [x] task-registry claim is check-then-act: two routine runs can both claim one issue <!-- task-id: find-implicit-state-machines.agents-skills-task-registry-scripts-task-registry-py.task-registry-claim-is-check-then-act-two-routine-runs-can-both-claim-one-issue --> — Implicit state machine 'Routine issue claim', hidden transition claimed -> claimed by two runs. `claim` reads the issue… ([#413](https://github.com/Joaovsales/jplugin-agentic-development/issues/413))
- [x] Routine claim label is never released: a dead run or a hold-only re-triage strands the issue <!-- task-id: find-implicit-state-machines.agents-skills-task-registry-scripts-registry-routines-py.routine-claim-label-is-never-released-a-dead-run-or-a-hold-only-re-triage-strands-the-issue --> — Implicit state machine 'Routine issue claim', hidden transitions claimed -> orphaned claim and escalated -> orphaned cl… ([#414](https://github.com/Joaovsales/jplugin-agentic-development/issues/414))
- [ ] Record merged/closed in the run ledger automatically when a PR is merged or closed <!-- task-id: run-ledger-merge-decision.specs-run-ledger-md --> — From #442 (PR #456), spec Decision D7 and Risk R1: run_ledger.py decide is the only writer of a run's human result, and… ([#457](https://github.com/Joaovsales/jplugin-agentic-development/issues/457))
- [x] Wrap-up coverage gap for github-issue-active 4bb31ab..94e8c4c <!-- task-id: wrap-up-debt.joaovsales-github-issue-active-4bb31ab-94e8c4c --> — The push of Joaovsales/github-issue-active from 4bb31ab to 94e8c4c carried 16 code commits without a matching Session S… ([#519](https://github.com/Joaovsales/jplugin-agentic-development/issues/519))
- [x] Resume a grilling interview from an existing planning draft <!-- task-id: grilling-resume.agents-skills-grilling-skill-md --> — Allow explicit /grilling sessions to resume decisions in an identified existing planning draft and save settled decisio… ([#526](https://github.com/Joaovsales/jplugin-agentic-development/issues/526))

# Fix: stdin hang in tests/test-pre-push-gate.sh Banner block
> No issue, no spec — user-directed test-hardening fix from a chat message.

- [x] Add `</dev/null` to the two Banner-block session-start.sh invocations (tests/test-pre-push-gate.sh:218, :224) -> matches the sibling at :262; every other hook call in tests/*.sh already pipes stdin from printf; hook unchanged; both `</dev/null` and `< <(sleep 30)` launches complete with 51 assertions

# Fix: #136 — Full suite takes 20–51 minutes on Windows because every process spawn costs over a second
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/136 (no spec — issue-driven fix via /debug)
> Baseline (clean HEAD 0de3f8a, idle Windows 11, sequential): TOTAL 3051 s; sync-retirement 1275 s, install-sh 296 s, task-registry 236 s, solutions-schema 193 s. Root cause: the suite is process-bound (every spawn 100–500 ms), not Python-bound (launcher delta is 6 % of the slowest file).

- [x] TDD: tests/test-run-sh.sh pins per-file timing -> tests/run.sh prints `--- <file>: <n> s ---` after each file and a `TOTAL:` line with the slowest files; `RESULT:` line unchanged; each file runs with stdin closed
- [x] TDD: tests/test-run-sh.sh pins `--jobs N` / `TEST_JOBS` -> files run concurrently up to N, each file's output is captured and printed as one block on completion, exit status and `RESULT:` identical to sequential; `--jobs 0` or non-numeric is a usage error (exit 2)
- [x] TDD: tests/test-run-sh.sh pins TEST_PYTHON resolution -> tests/lib.sh exports TEST_PYTHON once: a preset value wins; otherwise python3/python not under WindowsApps; otherwise the newest `Programs/Python/Python3*/python.exe`; otherwise python3. Every test invocation of `python3` becomes `"$TEST_PYTHON"`; string pins and comments untouched
- [x] TDD: tests/test-upstream-drift.sh deadline assertion -> millisecond timing relative to the noisy-helper run made just before it (same python+git path), plus a PID-liveness check when the helper was spawned; fails on an outliving helper, not on spawn latency
- [x] TDD: tests/test-sync-retirement.sh fixture helpers spend fewer processes with identical semantics -> `_f` uses `${1%/*}` and skips mkdir when the directory exists; make_template/make_project pre-create their directories in one mkdir; user.name/email written into .git/config instead of two git config calls; run_retire captures via `$(<out)` when stderr is empty; tree_hash hashes in one sha256sum pass. Assertion names and count (365) unchanged; Windows failure set (47) unchanged
- [x] Verify: `bash tests/run.sh` sequential and `--jobs 4` on this machine; compare failing assertion names per file against the baseline; record timings in the bug document
- [x] Record: tasks/solutions/performance/<slug>.md status fixed, regression tests named; process doc gains the virtualized-AppData gotcha; tasks/history.md entry

# Fix: #123 — A single `Closes #A, #B` list only closes the first issue
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/123 (no spec — issue-driven bug fix via /debug)

- [x] TDD: multi-issue pins in tests/test-routine-wrapup.sh + tests/test-pr-linkage.sh -> wrap-up states `Closes #A, closes #B` and the failing form; `scripts/pr_linkage.py check` runs on the draft before create and on the fetched body during every re-sync (exit 3 lists orphaned refs); Done report `PR:` line gains `linkage repaired`; byte-identical .claude copy
- [x] Follow-up filed as [#146](https://github.com/Joaovsales/jplugin-agentic-development/issues/146) (row in the index below): post-merge closure check for PRs merged by the GitHub Actions app — evidence in tasks/solutions/bugs/bot-merged-pr-leaves-linked-issue-open.md

# Fix: #132 — Align metadata reader with writer when task bodies contain stray or incomplete markers
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/132 (no spec — issue-driven bug fix)

- [x] TDD: regression block in tests/test-task-registry.sh § 12 -> parse_metadata_block reads the span metadata_bounds returns; local _unmanaged_regions takes the same span; metadata_block_state names stray, competing, and damaged bodies, providers note them, writers refuse a damaged or competing one; byte-identical .claude copy

# Fix: #117 — Preserve published issue references across local-pending upserts
> Spec: specs/preserve-published-issue-references.md

- [x] TDD: regression test for local-pending fallback preserving a GitHub reference -> exercise the approval-gated local write and assert the compact index keeps the original issue link
- [x] TDD: regression test for approved publication after fallback -> assert the second upsert updates the original issue and does not create a duplicate
- [x] TDD: local provider preserves incoming external references -> keep the local detail location separate from a previously published tracker address
- [x] Verification: run the focused task-registry tests and full test suite -> confirm all acceptance criteria and parity checks

# Active issue

- [x] Unblock comprehensive verification audits and Git project bootstrap <!-- task-id: verification.full-audit-unblock --> <!-- task-kind: operational --> — Umbrella for #100–#103; bootstrap fixed via `git scaffold`, waves bounded. AC1 reinterpreted (git has no post-init hook, so `newproject` is the one-command path); AC5's `verify-coding-agent-workflow` audit lives outside this repo — re-run it there with the `git init` entry point remapped to `git scaffold`. ([#99](https://github.com/Joaovsales/jplugin-agentic-development/issues/99))
- [x] Replace the unsupported Git post-init bootstrap trigger <!-- task-id: bug.git-post-init-bootstrap --> <!-- task-kind: bug --> — Git has no post-init hook; explicit `git scaffold` alias, loud failure, `newproject` tested as printed. ([#100](https://github.com/Joaovsales/jplugin-agentic-development/issues/100))
- [x] Remove the bootstrap helper's hardcoded HOME checkout path <!-- task-id: bug.bootstrap-template-path --> <!-- task-kind: bug --> — Template installed to `~/.agents/project-template`, resolved relative to the script; spaced/non-default checkout covered. ([#101](https://github.com/Joaovsales/jplugin-agentic-development/issues/101))
- [x] Make automatic and manual project bootstrap complete and preservation-safe <!-- task-id: bug.bootstrap-template-completeness --> <!-- task-kind: bug --> — Full inventory copied, existing files byte-identical, README `cp` block replaced. ([#102](https://github.com/Joaovsales/jplugin-agentic-development/issues/102))
- [x] Allow full verifier maintenance to use bounded independent review waves <!-- task-id: verification.bounded-source-waves --> <!-- task-kind: operational --> — Source wave batched to worker slots, one independent review per feature, per-feature summary accounting. ([#103](https://github.com/Joaovsales/jplugin-agentic-development/issues/103))

# Yolo iteration 1 — qwen spend guardrails

- [x] TDD: spec written (specs/qwen-spend-guardrails.md) — config task, no test suite; validation = JSON parse + doctor + API GET
- [x] C1 — settings.json defaultModel + builder turnBudget caps
- [ ] C2 — OpenRouter key limit PATCH + GET verify — **DEFERRED: requires a management key only the user can create (inference-key PATCH → 404). Pending user action.**
- [x] verify — subagent doctor + AC checks + yolo log entry

## Lane: gated-at-plan-and-pre-push

1. prelude: skip: not needed for this kind
2. /plan (auto-confirm: no) — spec + 12-task plan approved before any code
3. /build — 12/12 tasks, /quality-gate run on completion
4. route radius tripwire: finalize_route ran; recorded overflow — 4 paths outside declared scope (the spec, checkpoint, two task details). status: failed
5. /verify (evidence: tests) — 33/33 files, 2937 assertions; e2e walkthrough in tasks/e2e-log.md
6. reviewers: code-reviewer, security-reviewer — finalize_reviewers run: both completed, 0 unresolved, independently dispatched. Demoted on the tripwire, which had already failed (`critic` was also dispatched but is not in the decision's reviewer list, so it cannot be recorded there)
7. /wrap-up-session — user authorized the pre-push gate; pushed, PR #104 open, CI green

---

## Lane: investigate — how does task-registry choose a provider
1. Restate the question as a falsifiable claim and name the files it turns on
2. Read those files; quote the lines that answer it
3. Trace one live run if the code alone is inconclusive — skip: answered from source (config.py:795-805 is a single function)
4. Reply with the cited answer
5. `/checkpoint` only if the human asks to keep the answer

## Lane: fix — #168
1. `/debug #168` — root cause before code; the prelude stops before any edit until a candidate is confirmed, and a constraint in the goal ("don't change code yet", "repro first") is part of its problem statement. Reproduced and progressable work continues; an inconclusive or blocked investigation is held and reported by the canonical escalation owner
2. `/build` — TDD against the reproduced failure; no fix ships without a failing test that now passes — **non-skippable**
3. `/quality-gate` — structural, anti-pattern, and APOSD passes (runs inside the build's Phase 3; the row records where it ran) — **non-skippable**
4. `/wrap-up-session` — checks the quality receipt, tests, commit, push, and the pull request — **non-skippable**

## Fix: #168 — /learn overlap dimensions are bug-track shaped
- [x] TDD: tests/test-solutions-schema.sh § overlap dimensions — `/learn` Step 4 carries a `| bug |` and a `| knowledge |` dimension row; `tasks/solutions/README.md` and `project-template/tasks/solutions/README.md` carry the same two rows byte for byte -> per-track dimension table in `learn/SKILL.md` Step 4 and in both READMEs' Writing rules (AC 1)
- [x] TDD: tests/test-grilling-adoption.sh § AC 5 — `domain-modeling.md` scores an architecture decision with the knowledge-track set -> name the set in domain-modeling § Offer an architecture decision sparingly (AC 1)

## Lane: fix — /memory-maintain duplicate-merge criterion is bug-track shaped (stacked on #168)
1. `/debug /memory-maintain duplicate-merge criterion is bug-track shaped (stacked on #168)` — root cause before code; the prelude stops before any edit until a candidate is confirmed, and a constraint in the goal ("don't change code yet", "repro first") is part of its problem statement. Reproduced and progressable work continues; an inconclusive or blocked investigation is held and reported by the canonical escalation owner
2. `/build` — TDD against the reproduced failure; no fix ships without a failing test that now passes — **non-skippable**
3. `/quality-gate` — structural, anti-pattern, and APOSD passes (runs inside the build's Phase 3; the row records where it ran) — **non-skippable**
4. `/wrap-up-session` — checks the quality receipt, tests, commit, push, and the pull request — **non-skippable**

## Fix: /memory-maintain duplicate-merge criterion is bug-track shaped
- [x] TDD: tests/test-memory-maintain-doc.sh § merge test — `memory-maintain/SKILL.md` no longer carries "same root cause" or "semantic overlap"; Phase 2 scores a pair on `/learn` Step 4 (§ 4. Score Overlap Before Writing) and merges only on a High score (4–5 of the track's five dimensions, the >70% threshold restated); the light pass applies the Phase 2 merge test; a cross-track pair never merges -> Phase 2 and the light pass reference `/learn` Step 4 instead of restating a bug-track test
- [x] TDD: none (store doc) -> `tasks/solutions/bugs/learn-overlap-dimensions-only-fit-the-bug-track.md` drops its "Not changed: `/memory-maintain`'s merge test" line and records this fix and its pin (High overlap with #168's document: same problem, root cause, solution and prevention rule)
- [x] TDD: tests/test-plugin-manifest.sh § 10 version guard — the payload change carries a bump -> `.claude-plugin/plugin.json` 1.6.2 -> 1.6.3 (master carries #286's 1.6.2)
- [x] TDD: tests/test-memory-maintain-doc.sh § merge test — the High band and each track's dimension count are read from `/learn` Step 4's tables, so changing the band or the scale fails the pin -> Phase 2 restates the band verbatim (`High is 4–5 of the five dimensions`) instead of `4 or 5` (review finding 1, and the dimension-count finding the re-review raised)
- [x] TDD: tests/test-memory-maintain-doc.sh § merge test — Phase 2 carries no category boundary of its own, so Step 4's cross-track cap governs both passes -> Phase 2's `same category` pair filter is dropped and the cross-track sentence states Step 4's cap, pinned with its other copies in `tests/test-solutions-schema.sh` § Overlap dimensions (review finding 2; the re-review showed the category condition diverged from `/learn`'s write-time rule)

## Lane: fix — #146
1. `/debug #146` — root cause before code; the prelude stops before any edit until a candidate is confirmed, and a constraint in the goal ("don't change code yet", "repro first") is part of its problem statement. Reproduced and progressable work continues; an inconclusive or blocked investigation is held and reported by the canonical escalation owner
2. `/build` — TDD against the reproduced failure; no fix ships without a failing test that now passes — **non-skippable**
3. `/quality-gate` — structural, anti-pattern, and APOSD passes (runs inside the build's Phase 3; the row records where it ran) — **non-skippable**
4. `/wrap-up-session` — checks the quality receipt, tests, commit, push, and the pull request — **non-skippable**

## Fix: #146 — Verify issue closure after a PR merged by the GitHub Actions app
> Root cause (debug prelude, 2026-10-13): GitHub does not fire closing keywords for a `GITHUB_TOKEN` merge, and `issues: write` does not restore it — 0/47 bot-merged links closed by their PR vs 102/103 human-merged; pix #532 (token had `issues: write`) still open 4 s after merge. Bug doc: tasks/solutions/bugs/bot-merged-pr-leaves-linked-issue-open.md

- [x] Verify: the merger-identity hypothesis is confirmed with recorded evidence — the natural experiment (0/47 vs 102/103 across three repos) and the pix #532 permission test are in the bug doc; the user chose recorded evidence over a new controlled merge (AC 1)
- [x] TDD: tests/test-task-closes.sh § provider — `GitHubProvider.closing_references('#141')` sends `gh pr view --repo R --json state,closingIssuesReferences -- 141` and returns this repository's references; refuses a PR that is not MERGED, a reference that is not a number (before any gh call), and a closing reference in another repository; the local provider refuses -> `closing_references` on TrackerProvider (default refusal) and GitHubProvider (AC 2)
- [x] TDD: tests/test-task-closes.sh § command — `closes '#141' --apply --approve` closes each still-open linked issue through `close_task` and leaves closed ones alone, one line per closed issue; every reference already closed prints `nothing to do` and exits 0; a failed close names the issue, still attempts the rest, and exits 1; a dry run exits 1 naming each open issue and calls no `issue close`; no reference is a usage error (2) -> registry/closure.py + `closes` in COMMANDS and `_dispatch` (AC 2). The CLI runs in-process with `GitHubProvider._run` stubbed — the bash gh mock is unreachable from Python on Windows
- [x] TDD: tests/test-routines-contract.sh § closure — routines.md § Issue closure happens on merge says a `GITHUB_TOKEN` merge does not fire closing keywords and names `task-registry closes` after the merge call with `issues: write`, still without `gh issue`; task-registry SKILL.md lists `closes` in the argument hint, the command table and its own section -> doc edits (AC 2)
- [x] Verify: live, read-only — `task-registry closes '#189'` (dry run) against Joaovsales/image-video-generation-pipeline names #155 and #156 and exits 1; `closes '#141'` exits 0 with nothing to do (AC 2)
- [x] TDD: tests/test-task-closes.sh § select — an open issue whose closing PR merged (no other PR in flight, not REOPENED) is never a candidate and gets a `stranded:` line with `task-registry closes '#<pr>' --apply --approve`; a closed-unmerged PR no longer holds its issue; an unreadable PR state counts as in flight; a failed lookup exits 1 -> `_linked_pr_states` (one `gh api graphql` nodes(ids:) read per 100 PRs — gh lists closing PRs without their state) + `merged_linked_pr` in `_linked_pr_state`, `stranded` in routines.py, the line in `_select` (design review MUST-FIX, user-approved 2026-10-13). Live read: ivgp stranded #94 #101 #155 #156, pkb #86
- [x] Fix: the design review of 8975c8a (HOLD — 2 MUST-FIX, 3 SHOULD-FIX) is applied in 7756cee. (1) The PR-state lookup runs only on `select`'s read (`list_tasks_with_linked_prs`, base default `list_tasks()`), not on `get_task` or plain `list_tasks`. (2) `_issue_json` drops each rejected optional field in turn, and the exclusion is unavailable without either field. (3) Only a same-repo merged PR strands an issue, and `stranded()` returns (task, pr). (4) The states and facts are computed in one method, with one `_is_open`. (5) Routing goes through `_node_repo`. Pinned in tests/test-task-closes.sh § command and § select, and tests/test-task-registry.sh § old gh
- [x] Verify: the provider-coupling guards in tests/test-doc-conventions.sh and tests/test-routines-contract.sh still pass — no skill outside /task-registry calls `gh issue` (AC 3). On tree b126845e test-doc-conventions passed 866/866 and test-routines-contract 124/124
- [x] Follow-up: file one issue each in image-video-generation-pipeline and private-knowledge-base to run `task-registry closes '#<pr>' --apply --approve` after the auto-merge call and grant `issues: write` (user-approved 2026-10-13); list their stranded open issues. Filed through `task-registry upsert` as Joaovsales/image-video-generation-pipeline [#191](https://github.com/Joaovsales/image-video-generation-pipeline/issues/191) (stranded #94 #101 #155 #156) and [Joaovsales/private-knowledge-base#146](https://github.com/Joaovsales/private-knowledge-base/issues/146) (stranded #86). The image-video index has 70 legacy rows the registry refuses, so its issue was filed from a scratch clone with a fresh index

# Fix: pre-push wrap-up gate never matches a multi-commit covered range
> No issue, no spec — bug brief from a downstream project (`Joaovsales/personal-website`, 2026-10-20); learning in `tasks/solutions/bugs/pre-push-wrap-up-gate-never-matches-a-multi-commit-range.md`.

- [x] TDD: tests/test-pre-push-gate.sh § Covered range of several commits — three code commits under one `## Session Summary — <date> [a..b]` range: exit 0, no stderr, no ledger (fails on the previous hook: `WRAP-UP GAP`, ledger written) -> word-split the covered list in the membership test (`.agents/git-hooks/pre-push:141`); the `case` pattern over the whole list never field-split `git rev-list`'s newlines
- [x] TDD: tests/test-pre-push-gate.sh § Bracketed date in the heading is not a fingerprint — `## Session Summary — [YYYY-MM-DD] [a..b]`, the form `/wrap-up-session` documents: neither `unparseable session fingerprint` nor a gap -> skip a bracket group that is a date before validation (`.agents/git-hooks/pre-push:118`)
- [x] Quality gate: Phases 1–3 inline, no findings; Phase 4 dispatched GO with 3 SHOULD-FIX applied (consumer-side membership test, `assert_no_ledger`, `commit_wrapup`) and 1 NITPICK reported (the heading grammar now lives in four places — pick one canonical form when the heading is next touched); receipt 01d33db6 GO policy qg1-b803d96b; affected tests 55/55
- [ ] Run the Codex and Pi harness walkthroughs for the plugin install <!-- task-id: spec-reconciliation.specs-plugin-resolved-payload-md --> — AC3 of specs/plugin-resolved-payload.md: run /build, /quality-gate and /wrap-up-session from ~/.agents after install-co… ([spec-reconciliation.specs-plugin-resolved-payload-md](tasks/details/spec-reconciliation.specs-plugin-resolved-payload-md.md))
- [x] enforced-prose in .agents/skills/tidy/SKILL.md <!-- task-id: simplify.agents-skills-tidy-skill-md.enforced-prose-in-agents-skills-tidy-skill-md --> ([#561](https://github.com/Joaovsales/jplugin-agentic-development/issues/561))

## Tidy: 2026-12-14

- [x] `suite`
- [x] `inventory`
- [x] `retired`
- [x] `installed`
- [x] `refs`
- [x] `worktrees`
- [x] `strays`
- [x] `graph`
- [x] `registers`
- [x] `shortcuts`
- [x] `tools`
- [x] duplicate-rule in .agents/skills/plan/SKILL.md <!-- task-id: simplify.agents-skills-plan-skill-md.duplicate-rule-in-agents-skills-plan-skill-md --> ([#579](https://github.com/Joaovsales/jplugin-agentic-development/issues/579))
- [x] Keep run-ledger token counts out of the public repository <!-- task-id: run-ledger-private.specs-run-ledger-md --> — Every PR commits a tasks/runs/<run-id>.json record holding per-session token counts by model, so anyone reading this pu… ([#594](https://github.com/Joaovsales/jplugin-agentic-development/issues/594))

## Lane: improve — #588
1. Choose the spec route for #588 by CLAUDE.md § *Spec First*: `/brainstorm` first when the design is open, `/system-design-planning` instead of step 2 when the change crosses a component boundary, changes a persisted data model, or changes an external contract; otherwise straight to step 2. Either planner crosses the handover as `<this skill>/../wrap-up-session/references/routines.md` § *Crossing the plan handover* says. Skip when the issue already links a merged spec — skip: the change rewrites one rule in skill prose; its one contract (the delegated slice's return line) has a single reader, the session-viz mod, renamed in the same change
2. `/plan #588` — write or extend the spec and the task breakdown; the handover is crossed as `<this skill>/../wrap-up-session/references/routines.md` § *Crossing the plan handover* says. Kept with ` — skip: spec written by /system-design-planning` when step 1 took that route
3. `/build` — TDD against the acceptance criteria — **non-skippable**
4. `/quality-gate` — structural, anti-pattern, and APOSD passes (runs inside the build's Phase 3; the row records where it ran) — **non-skippable**
5. `/wrap-up-session` — checks the quality receipt, tests, commit, push, and the pull request — **non-skippable**

## Lane: improve — #587
1. Choose the spec route for #587 by CLAUDE.md § *Spec First*: `/brainstorm` first when the design is open, `/system-design-planning` instead of step 2 when the change crosses a component boundary, changes a persisted data model, or changes an external contract; otherwise straight to step 2. Either planner crosses the handover as `<this skill>/../wrap-up-session/references/routines.md` § *Crossing the plan handover* says. Skip when the issue already links a merged spec — skip: no contract or data-model change; the job record is a new local file under the git dir
2. `/plan #587` — write or extend the spec and the task breakdown; the handover is crossed as `<this skill>/../wrap-up-session/references/routines.md` § *Crossing the plan handover* says. Kept with ` — skip: spec written by /system-design-planning` when step 1 took that route
3. `/build` — TDD against the acceptance criteria — **non-skippable**
4. `/quality-gate` — structural, anti-pattern, and APOSD passes (runs inside the build's Phase 3; the row records where it ran) — **non-skippable**
5. `/wrap-up-session` — checks the quality receipt, tests, commit, push, and the pull request — **non-skippable**
- [ ] review_debt.py's publication-pending and failed-upsert branches have no <!-- task-id: review-finding.tests-test-quality-receipt-sh.review-debt-py-s-publication-pending-and-failed-upsert-branches-have-no --> — review_debt.py's publication-pending and failed-upsert branches have no test ([review-finding.tests-test-quality-receipt-sh.review-debt-py-s-publication-pending-and-failed-upsert-branches-have-no](tasks/details/review-finding.tests-test-quality-receipt-sh.review-debt-py-s-publication-pending-and-failed-upsert-branches-have-no.md))
