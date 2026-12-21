# Review record: specs/resolve-each-wait-once.md
> Run: 1 · general-purpose · dispatch a6ebbc6d1361dac90 · spec a7092fe945f3

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | readiness | MUST-FIX | 75 | manual | human | applied | — |
| 2 | readiness | MUST-FIX | 100 | manual | human | applied | — |
| 3 | readiness | SHOULD-FIX | 100 | manual | agent | applied | — |
| 4 | readiness | SHOULD-FIX | 100 | manual | agent | applied | — |
| 5 | readiness | SHOULD-FIX | 100 | gated_auto | agent | applied | — |
| 6 | readiness | SHOULD-FIX | 100 | manual | human | applied | — |
| 7 | readiness | SHOULD-FIX | 75 | gated_auto | agent | declined | job.py wraps any command; exit 2 is a real failure for most (pytest usage error, grep), and a cached-suite setup failure is a defect to fix, so it stays `failed`. Stated in § Edge Cases. |
| 8 | readiness | SHOULD-FIX | 75 | gated_auto | agent | applied | — |
| 9 | readiness | SHOULD-FIX | 75 | gated_auto | agent | applied | — |
| 10 | readiness | SHOULD-FIX | 75 | gated_auto | agent | applied | — |
| 11 | zoom-out | SHOULD-FIX | 75 | manual | human | applied | — |
| 12 | design | SHOULD-FIX | 100 | manual | agent | applied | — |
| 13 | design | SHOULD-FIX | 100 | gated_auto | agent | applied | — |
| 14 | design | NITPICK | 75 | gated_auto | agent | applied | — |
| 15 | comprehension | NITPICK | 100 | gated_auto | agent | applied | — |

## Report

~~~
review-nonce: c40c90c62ff3ebd31f0e5293ee9790e9
What this proposes: The spec puts one wait rule in a new reference, `.agents/references/waiting.md`. The rule has three paths, tried in order: take the host's completion notification, else block in one tool call, else back off with a bound up to the job's deadline. Build, debug, verify-evidence and wrap-up replace their own wait paragraphs with a citation of it, and `/verify-evidence` drops its fixed poll schedule. A new `job.py start|wait|cancel` keeps a record of each detached job under the git common directory. The first outcome recorded is final (`passed`, `failed`, `not-run`, `cancelled`, `timeout`), and only `passed` exits 0. A worker that cannot wake itself either waits inside its turn or hands the job to its coordinator with a `[WAITING] job <id> — …` line.
How the existing system works, per this spec: Each of the four skills carries its own copy of a near-identical wait paragraph, and the copies have drifted. `/verify-evidence` polls on a fixed schedule. Nothing records a detached job's outcome, so a worker that starts a background job and ends its turn leaves a result nobody reads (the "detached-job park"). An earlier run, or another job, could be mistaken for the answer. `cached-suite.sh` already exits 3 when it refuses to run, and the resilience reference already makes the orchestrator own long verification.
comprehension: 1 finding
zoom-out: 1 finding
readiness: 10 findings
design: 3 findings

1. [MUST-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/resolve-each-wait-once.md:56 — The spec never says whether `cancel` or a passed deadline stops the command, or only records an outcome. The wording implies the command keeps running.
  evidence: spec:56 "A completion that arrives after `cancel` or after the deadline is noted on stderr as ignored and changes nothing"; spec:94 "After `cancel` or the deadline, the runner's own result is noted as ignored". The repository: cached-suite.sh:22-23 "One wrapped command runs at a time per clone. A second one waits for the lock, up to CACHED_SUITE_MAX_WAIT_SECONDS (default 3 h)".
  failure: The builder has to decide whether to kill the process. If it records `timeout` or `cancelled` and leaves the command running, a cancelled `cached-suite.sh` full suite keeps the clone's suite lock. The next suite then waits up to 3 h or exits 3 with "nothing ran". (lens: readiness)
2. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: human] specs/resolve-each-wait-once.md:67 — The transfer line has a sender but no receiver. No file in either Surface teaches `/build` (or `batch-close.md`) to recognise `[WAITING] job <id>` in a dispatch's return, run `job.py wait <id>`, and hold Slice Close until the outcome arrives.
  evidence: spec:67-69 "ends its turn with `[WAITING] job <id> — <what it verifies>`, which transfers the wait: the live coordinator that dispatched it runs `job.py wait <id>`". The repository: build/SKILL.md:274 copies only lines starting `[AMBIGUITY]` from a dispatch's output, and build/SKILL.md:301 "Slice Close fires when the slice's work returns".
  failure: A delegated slice returns `[WAITING] job …`. `/build` scans for `[AMBIGUITY]` only, then closes the slice on unverified tests or treats the return as finished. That is the detached-job park again, now one level up. AC4 only checks that waiting.md "states" the line. (lens: readiness)
3. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/resolve-each-wait-once.md:74 — `--deadline` and `--for` have no default value, and no limit tied to the host tool's time cap.
  evidence: spec:74-75 "`job.py start [--deadline <seconds>] …`", "`job.py wait <id> [--for <seconds>]`"; spec:52-53 "blocks, internally, until then or until `--for` seconds pass".
  failure: The builder picks what happens when no value is given. If a plain `wait` blocks with no bound, path 2 overruns the Bash tool's 10-minute cap on Claude Code and the call is killed with no outcome. If `start` has no deadline, the `timeout` outcome and AC1's "within the job's deadline" have nothing to measure against. (lens: readiness)
4. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/resolve-each-wait-once.md:43 — The spec does not give path 3's backoff numbers, or say what replaces `/verify-evidence` § C's poll lines.
  evidence: spec:43-44 "doubling from a short first interval to a capped one — and stop at the job's deadline". The repository: verify-evidence/SKILL.md:79 "Poll intervals: 15s for first 2min, then 30s" and :80 "Transient errors retry at polling layer (5s → 10s → 20s backoff)". `gh_pr.py checks --watch` already blocks, which would be path 2 for the `github-checks` row.
  failure: The builder invents the first interval and the cap. It also has to decide on its own whether the transient-retry line (also fixed numbers) goes, and whether the `github-checks` poll of `mcp__github__get_commit` becomes a blocking `gh_pr.py checks --watch`. (lens: readiness)
5. [SHOULD-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/resolve-each-wait-once.md:131 — Existing assertions pin the very paragraphs AC4 removes, and the spec does not say where those pins move.
  evidence: spec:131 "build, debug, verify-evidence and wrap-up cite it in place of their own wait paragraphs". The repository: tests/test-doc-conventions.sh:1719-1726 assert that build/SKILL.md and wrap-up-session/SKILL.md each name "run_in_background", "completion notification", 'foreground `sleep`', 'poll loop', "leaves the working tree alone", "A refusal is not a test result." and "never count it as a fix attempt".
  failure: Removing the paragraphs turns the "suite admission" assertions red. The builder then has to guess two things: whether to move those tokens to waiting.md or delete them, and whether the adjacent "A refusal is not a test result" paragraph counts as part of the wait paragraph it should drop. (lens: readiness)
6. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: human] specs/resolve-each-wait-once.md:21 — "Stated once" leaves out a sixth copy in the AGENTS.md managed block, and debug cites that copy as its wait rule.
  evidence: spec:21 "Every wait … follows one rule, stated once in `.agents/references/waiting.md`". The repository: AGENTS.md:16 "Run affected and targeted tests through the same wrapper and wait for the background task's completion", pinned by test-doc-conventions.sh:1728-1729. debug/SKILL.md:188 "wait for its completion notification (`AGENTS.md` § Workflow step 4)".
  failure: AGENTS.md is in no Surface. The builder either leaves a copy that will drift again, or edits a synced managed block outside the declared Surface and triggers `[SURFACE]`. (lens: readiness)
7. [SHOULD-FIX | confidence: 75 | autofix_class: gated_auto | owner: agent] specs/resolve-each-wait-once.md:61 — `cached-suite.sh` exit 2 means nothing ran, but under the spec it records `failed`, which counts as a fix attempt.
  evidence: spec:61-62 "`not-run` (the command exited 3, the `cached-suite.sh` refusal, or could not start) exits 3". The repository: cached-suite.sh:25 "Exit 3 means nothing ran; exit 2 means setup failed."
  failure: A wrapper setup failure (for example, mktemp failing under the store) is recorded as `failed`. The owner then spends one of its two fix attempts on a test failure that never happened. (lens: readiness)
8. [SHOULD-FIX | confidence: 75 | autofix_class: gated_auto | owner: agent] specs/resolve-each-wait-once.md:82 — Several output details are unspecified: which stream carries the log tail, what form `pending` takes, and who prints the "ignored" note.
  evidence: spec:82-84 "the last 40 lines of the command's log; then `job: <id> <outcome> exit=<n|-> log=<path>` as the last line"; spec:62-63 "prints `pending` and exits 5"; spec:56 "noted on stderr as ignored".
  failure: The builder has to choose three things. First, whether `pending` is a bare word or `job: <id> pending exit=- log=…`. Second, whether the tail goes to stdout or stderr. Third, whose stderr carries the note, given that the runner is detached and its stderr is probably the log. Tests and every caller that parses the last line then pin whatever the builder invented. (lens: readiness)
9. [SHOULD-FIX | confidence: 75 | autofix_class: gated_auto | owner: agent] specs/resolve-each-wait-once.md:135 — The spec names harness files by project-relative `.agents/…` paths, but skill text must use the install placeholders.
  evidence: spec:135 "`.agents/references/waiting.md` — the one wait rule"; spec:106 "`.agents/skills/build/scripts/job.py`". The repository: tests/test-skill-paths.sh:21-22 rejects "a project-relative `.agents/…` path naming a file the install ships" and requires `<this skill>/../../references/…` or `<jplugin root>/…`.
  failure: A builder who copies the spec's paths into the citations fails test-skill-paths.sh. The spec should state the citation form, `<this skill>/../../references/waiting.md` and `<jplugin root>/skills/build/scripts/job.py`. (lens: readiness)
10. [SHOULD-FIX | confidence: 75 | autofix_class: gated_auto | owner: agent] specs/resolve-each-wait-once.md:75 — The spec defines neither the job id's format nor how it is validated, yet the id names a directory under the store.
  evidence: spec:75 "`job.py wait <id>`"; spec:86 "Records under `$(git rev-parse --git-common-dir)/jplugin-jobs/<id>/`"; spec:96 "Unknown id. `wait` exits 2 naming the id".
  failure: Validating input at a trust boundary is one of the protections AGENTS.md § Code Economy never allows cutting. Without a format, `wait ../cached-suite` or an id containing `/` resolves outside `jplugin-jobs/`, and the builder decides alone whether that is "unknown" (exit 2) or gets read. (lens: readiness)
11. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/resolve-each-wait-once.md:66 — The transfer line makes it legitimate for a worker to end its turn with a pending job. That reverses the resilience reference's structural fix, and the spec does not say whether that sentence changes.
  evidence: spec:66-70 "ends its turn with `[WAITING] job <id> …`, which transfers the wait"; spec:124 "the resilience reference keeps owning worker liveness and gains only the transfer line". The repository: subagent-resilience.md:197-199 "Whatever the worker still runs, it runs synchronously in-turn or polls in-turn, and it ends its turn only with an explicit result", and :193 "Instructing harder did not fix it".
  failure: The builder adds the transfer line to a section that still says "ends its turn only with an explicit result", so the reference contradicts itself. The new path also depends on workers emitting a line exactly, which is the instruction-compliance approach the field incident showed fails. (lens: zoom-out)
12. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/resolve-each-wait-once.md:128 — AC1's synthetic hosts test the test's own fixtures, and no test pins path 3 as § Behavior defines it.
  evidence: spec:128 "a notifying host makes no `wait` call … a backoff host's repeated short waits end on the outcome"; spec:42-43 "Bounded backoff. Neither: the owner checks a status that cannot block (a deployment CLI)"; spec:121 (D2) "the notification path does not use job.py".
  failure: "Makes no `wait` call" is a property of a fixture the test writes itself, so it cannot fail. The "backoff host" uses `job.py wait`, which blocks, so it is path 2 with a short `--for`. The doubling, the cap and the stop at the deadline, which waiting.md and verify-evidence will state, are never checked by any test. (lens: design)
13. [SHOULD-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/resolve-each-wait-once.md:98 — Several stated behaviours have no acceptance criterion covering them.
  evidence: spec:98-99 a killed runner "resolves to `not-run`"; spec:100 "Outside a git repository. Records go under the system temp directory"; spec:92 "or from another worktree"; spec:61-63 `failed` exits 1, `cancelled`/`timeout` exit 4, `pending` exits 5; spec:82-85 the last-line format, the 40-line tail and `cancel`'s output; spec:56 the stderr "ignored" note. AC3 pins only "only `passed` exits 0".
  failure: These are built from prose and never checked. A later change that maps `timeout` to 1, or drops the not-run recovery after a runner is killed, leaves the suite green. (lens: design)
14. [NITPICK | confidence: 75 | autofix_class: gated_auto | owner: agent] specs/resolve-each-wait-once.md:131 — AC4 leaves out closure-actions.md, which the spec edits.
  evidence: spec:138 lists "`.agents/skills/wrap-up-session/references/closure-actions.md` — cite the rule"; spec:131 names only "build, debug, verify-evidence and wrap-up". The repository: closure-actions.md:147-148 carries its own "never a foreground `sleep` or poll loop; wait for its completion notification".
  failure: The builder edits closure-actions.md but test-doc-conventions.sh pins no citation there, so the copy can come back without any test failing. Spec:120's "Five near-identical paragraphs" and spec:27's "The four skills" also do not say which five. (lens: design)
15. [NITPICK | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/resolve-each-wait-once.md:120 — "the unhobbling lens" is used without definition, and tasks/concepts.md does not have it.
  evidence: spec:120 "one home matches the unhobbling lens."
  failure: A fresh reader cannot check Decision 1's reasoning, because it rests on a term defined neither in the spec nor in the glossary. (lens: comprehension)

## Not verified
- The Claude Code Bash tool's foreground cap (600000 ms per this harness's tool description) is assumed to be the limit behind finding 3. Codex and Pi limits were not checked.
- I did not run any test. The assertion failures in findings 5 and 9 are inferred from the test source, not observed.
- tasks/concepts.md § *plugin payload path* says a payload change forces a version bump in the same commit. scripts/release-plugin-version.sh:9-10 says CI bumps the version on push to master and no PR touches it. I treated the glossary entry as stale and raised no Surface finding about plugin.json. The glossary entry itself needs a correction (source: tasks/concepts.md compared against scripts/release-plugin-version.sh).
- I did not check test-instruction-budget.sh or test-citations.sh to see whether either constrains the new reference or the shortened skills.
~~~
