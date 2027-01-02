# E2E / Evidence Log

> Append-only. Never overwrite prior entries — they form the audit trail.

---

## Downstream Delivery — worktree-bootstrap distribution — 2026-08-17 2820378

Spec: specs/worktree-bootstrap-distribution.md (AC8)
Commit: 282037822a7b946726d6506a097d43edbfce1ef0
PR: #65 (repository address redacted for public hygiene)

**AC8** — Downstream reachability of `bootstrap-worktree.sh` demonstrated, not asserted.

### (a) The script is an incoming file over `/sync`'s syncable path list

Diffed the branch against `origin/master` restricted to the declared syncable paths —
the same argument list `/sync` and the `session-start.sh` drift check use:

```
git diff --name-only origin/master fix/distribute-worktree-bootstrap -- \
  .agents/skills .agents/agents .claude/skills .claude/agents \
  .claude/hooks .claude/settings.json CLAUDE.md
```

11 files, including both copies of the script:

```
.agents/skills/build/scripts/bootstrap-worktree.sh
.claude/skills/build/scripts/bootstrap-worktree.sh
```

Before this change the script lived at `scripts/bootstrap-worktree.sh` and this same
command returned nothing for it — the file was invisible to `/sync` while four skills
instructed agents to run it. The remaining three files in the commit
(`specs/`, `tests/`, `project-template/.gitattributes`) correctly do **not** appear:
they are outside the syncable set by design.

### (b) `install.sh`'s `cp -r .agents/*` delivers it executable

Copied `.agents/*` into a scratch directory standing in for `~/.agents`:

```
-rwxr-xr-x  3728  fake-home-agents/skills/build/scripts/bootstrap-worktree.sh
```

Git index mode — the meaningful check on Windows, where the filesystem bit is not
authoritative — is `100755` on both trees, same blob:

```
100755 a3afbd4d118c08bd011b593d0f8ff87bbbc15f6e 0  .agents/skills/build/scripts/bootstrap-worktree.sh
100755 a3afbd4d118c08bd011b593d0f8ff87bbbc15f6e 0  .claude/skills/build/scripts/bootstrap-worktree.sh
```

### (c) It executes from the delivered location

Invoking the copy under the scratch `~/.agents` reached its `git worktree add` call and
was rejected by git on the argument, not by the shell on the file — proving the delivered
copy is runnable rather than merely present. `bash -n` reports clean syntax.

Result: PASS

### Environment note

`bash tests/run.sh` locally: 17/18 files pass. `tests/test-codex-install.sh` →
*"SessionStart output validates as Codex JSON"* fails on Windows only, and is
**pre-existing on master** — reproduced at `0064efe` in a clean detached worktree without
this commit. Cause: Python 3.13 on Windows defaults to cp1252, so `json.loads` raises
`UnicodeEncodeError` on the hook banner's non-ASCII characters before parsing. CI (Linux)
reports the full suite green for this commit.

---

## E2E Walkthrough — Lightpanda DOM tier — 2026-08-17 ad475ec

Spec: specs/lightpanda-browser-adoption.md (AC-4, AC-5)
Commit: ad475ec82e926db24ee98217bf654ed6db0432d7
Browser: lightpanda 0.3.6 (DOM-tier) — Docker `lightpanda/browser:0.3.6`, sole backend

**AC-4/AC-5** — with only a DOM-tier backend available, a VISUAL AC yields BLOCKED
and never PASS, while DOM-functional ACs still execute.

### Fixture

A checkout page served by nginx over a private Docker network (real HTTP, no host
port). Two deliberate properties:

- `#total` is filled in by JavaScript after load.
- `#submit-btn` is present and correctly labelled, but styled
  `position:absolute; left:-9999px; top:-9999px` — **DOM-correct, visually absent.**

### AC-1: "the order total is displayed on the checkout page"
Tier: DOM-FUNCTIONAL (element text content)
Journey: load the page, assert the total resolves after scripts run.

Raw HTTP, i.e. what `WebFetch` sees:
```
<p id="total">loading…</p>
```

Lightpanda `fetch --dump html`:
```
<p id="total">Order total: $42.00</p>
```

The scripts ran against a real network fetch — the distinction Iron Law 1 turns
on. Result: **PASS**

### AC-2: "the submit button is visible on the checkout form"
Tier: VISUAL (visibility is a rendering property)
Result: **BLOCKED** — requires a full-fidelity browser; only lightpanda (DOM-tier) available

Not attempted. Recorded as BLOCKED, so the run reports non-success while AC-1's
coverage is kept.

### Why BLOCKED rather than attempted-and-checked

The reflex is to attempt it defensively and let the check fail. Probing the
backend shows why that does not work — geometry is **stubbed, not missing**:

```
submit-btn=[110,110,5,5]  total=[130,130,5,5]  checkout=[80,80,5,5]  h1=[65,65,5,5]
```

Every element reports 5x5 with x == y; an `<h1>` and a `<button>` are not the same
size, and the `left:-9999px` offset is ignored entirely. So the careful assertion

```js
const r = el.getBoundingClientRect();
if (r.width > 0 && r.x >= 0) { /* "visible" */ }
```

**returns true for an element 9999px off the left edge.** A missing API throws and
its caller notices; a stubbed one answers wrong in silence. There is no runtime
signal to fail on, so the tier must be decided before execution — which is what
fail-closed classification does.

Method note: the first geometry probe returned nothing and could have been read
as "API absent". A control run showed `console.log` output does not reach stdout
in `fetch` mode — the probe was faulty, not the API. The values above were
re-obtained by writing results into the DOM, which the dump captures. An empty
result is not evidence of absence.

Result: PASS (AC-4 and AC-5 both satisfied)

### Addendum — 2026-08-18: commit reference rebased

The `Commit:` line above records `ad475ec82e926db24ee98217bf654ed6db0432d7`, the SHA
this branch carried when the walkthrough ran. The branch was later rebased onto master
`8828ba0` to pick up #66/#67/#68, so that SHA is unreachable and `git show` on it fails.
The same content is now `c91ae4a` ("feat(research): offer lightpanda fetch for
JS-rendered pages; guard the decisions").

Corrected by addendum rather than by editing the line above: the log is the audit trail,
and an entry silently rewritten to look as though it always pointed at the right commit
is worth less than one that shows what moved. Nothing about the run itself changed — same
fixture, same `lightpanda/browser:0.3.6` image, same observed values.

---

## 2026-09-05 — Deterministic retirement in `/sync`

Spec: `specs/sync-deterministic-retirement.md`
Branch: `Joaovsales/sync-is-non-deterministic-retired-vs-project-spe`
Commit: recorded at commit time (see the `test(sync)` commit adding §21)
Harness: `tests/test-sync-retirement.sh` §21, run under `bash tests/run.sh`

### Why a walkthrough was needed

Sections 1–20 all invoke the script as `python3 "$RETIRE"` — the copy on disk in
this repo. `SKILL.md` Steps 3 and 6.4 do not. They pipe the script **out of the
template ref** into `python3 -`, so a downstream `/sync` runs whatever the
template ships, read from stdin, against the project. No assertion covered that
form, so a script that worked from a file and failed from stdin would have passed
the entire suite.

### What was exercised, verbatim from the skill

A fixture project with the template as a `workflow` remote (as Step 1 leaves it),
the template carrying its own copy of `sync-retire.py`, and a real retirement in
the template's history (`.agents/skills/legacy/` shipped, then removed).

1. **Step 3 dry run** — `git show workflow/main:.agents/skills/sync/scripts/sync-retire.py | python3 - --from-ref workflow/main`
   → exit 0; reported `retire: .agents/skills/legacy/SKILL.md`; reported
   `dry-run (no changes written)`; **deleted nothing**. Reading the program from
   stdin does not imply `--apply`.
2. **Step 6.4 apply** — same pipeline with `--apply`
   → exit 0; `.agents/skills/legacy/SKILL.md` deleted; `.agents/skills/ours/SKILL.md`
   (project-specific, no provenance) untouched; `.claude/sync-keep.candidate` written
   for the human to promote.

### The `set -o pipefail` claim, tested rather than trusted

`SKILL.md` warns that without `pipefail` a failed `git show` feeds `python3 -` an
empty program which exits 0, silently skipping the retirement gate. That warning
is now verified rather than asserted:

- without `pipefail`, `git show` on a non-existent path → **exit 0, no output at all**
- with `pipefail`, the same pipeline → **exit 128**, git's failure reaching the caller

The warning is accurate and the guard is load-bearing.

Result: PASS — both user-facing acceptance criteria ("a file retired upstream is
removed without a human classifying it" and "a project-only path is reported
before deletion, never deleted silently") verified through the invocation a real
`/sync` executes, not a test-only one.
## Integration Proof — category routines spine — 2026-09-05 (branch `analysis/simplify-routing`, uncommitted)

Spec: specs/category-routines.md (AC3, AC5, AC12; composition of spine steps 1-3)
Base: c3809a1

**Not a formal E2E walkthrough.** This repository still has no project-local
`verify-<app>` skill and no browser-backed user surface, so `/verify --scope e2e`
cannot produce one — the same condition recorded in
`tasks/solutions/process/issue-lane-routing-e2e-gap.md` on 2026-09-01. This entry
is integration evidence against the `gh` mock and is labelled as such.

### What ran

The adversarial review pass found that no test exercised the routine spine as a
**composition** — only the parser, the selector function, the vocabulary, and the
prose, never steps 1-3 together. With the `claim` subcommand now shipped, they
compose:

```
step 1  task-registry select --routine fix
          candidate:     77 — Crash on cold start
          matched label: bug
step 2  task-registry claim 77 --routine fix --apply --approve
          claim: wrote in-progress to 77 for routine fix
          gh call: --add-label in-progress
step 3  routine_branch.py format fix 77 "Crash on cold start"
          routine/fix/77-crash-on-cold-start
step 5  routine_branch.py parse routine/fix/77-crash-on-cold-start
          fix 77   (exit 0)
```

The branch is the only channel carrying routine+issue into wrap-up, and it
round-trips: what step 3 wrote, step 5 read back.

### Residual gap, stated rather than closed

No routine has run under a real host. `build` is deferred (#97/#98) and
`/auto-improve` does not execute the spine — it neither calls `select` nor creates
a `routine/` branch. So AC6, AC7 and AC9 (draft-only-for-plan, `Closes #N`
linkage, and the step ledger in the PR body) are verified as **documentation
contracts**, not as observed artifacts. Closing that needs a routine host, which
is #98's subject.

Result: PASS for the composition above; the host-level gap is recorded, not
claimed as covered.

## Integration Proof — task-tracking pointer states (#82) — 2026-09-06 (branch `Joaovsales/task-tracking-config-a-pointer-to-a-missing-file`, uncommitted)

Spec: `specs/task-registry.md` (one-line note under configuration discovery).
The surface is the CLI alone — `task-registry doctor` and the refusal preamble of
every other command — so the walkthrough is six throwaway projects run through
the real script, not a browser session.

### What ran

| project | pointer | `doctor` configuration line | `doctor` exit |
|---|---|---|---|
| none | no pointer, no default file | `none (defaults + local fallback)` | 0 |
| ok | `CLAUDE.md` → existing `docs/tracking.md` | `docs/tracking.md` | 0 |
| missing | `CLAUDE.md` → absent `docs/tracking.md` | `BROKEN — CLAUDE.md declares \`Task tracking instructions: 'docs/tracking.md'\`, but 'docs/tracking.md' does not exist — create it from .agents/skills/task-registry/templates/task-tracking.md, or remove the pointer` | 1 |
| dir | `CLAUDE.md` → `docs` (a directory) | `BROKEN — … 'docs' exists but is not a file — …` | 1 |
| prose | `.claude/project.md` sentence ending `docs/tracking.md.` with the file present | `docs/tracking.md` | 0 |
| escape | `AGENTS.md` → `../../etc/passwd` | `BROKEN — AGENTS.md: task tracking pointer '../../etc/passwd' resolves outside the project root — refusing to use it` | 1 |

Every BROKEN diagnosis is followed by `Every command except this one refuses to
run until it is fixed.`, and `reconcile` on the *missing* project exits 1 with the
same sentence on stderr, prefixed `task-registry:`. This repository itself
reports `none`, exit 0 — `CLAUDE.md` no longer carries a live pointer.

### Result

PASS. AC1 (distinguishable, names path and declaring file), AC2 (no pointer stays
silent), AC3 (template `CLAUDE.md` emits no parseable pointer) observed directly;
AC4–AC6 are the test suite (`tests/test-task-registry.sh` "Pointer states",
`tests/test-doc-conventions.sh`, `bash tests/run.sh` 36/36). Residual gap, stated:
a pointer to a file that exists but has no ` ```ini ` block still tracebacks under
`doctor` — pre-existing on `master`, unchanged here, and the non-strict docstring
now says so rather than claiming otherwise.

---

## E2E Walkthrough — task-registry legacy-row publication — 2026-09-06 51afded

Spec: no spec — the user explicitly waived the redundant `/plan` gate for bug #90
Commit: working tree based on `51afded886851c6e2c9b49bf64a6c8967a94b7fe`
Browser: not applicable — non-browser CLI integration
Harness: `tests/test-task-registry.sh`, invoking the real task-registry CLI against
an isolated repository and fake `gh` process boundary

### AC-1: A multi-line legacy row preserves its detail in the provider body

Tier: CLI-FUNCTIONAL
Journey: parse a migrated-shaped TDD row, invoke publication rendering, and inspect
the body passed across the provider boundary.
Steps executed:
  ✓ Parsed the quoted deliverable as the title.
  ✓ Collapsed the arrow clause and indented continuations into the body summary.
  ✓ Kept the following task and section outside the logical row.
  ✓ Replaced the complete logical span without duplicating continuation text.
Negative: a malformed TDD row exits non-zero and never invokes `gh issue create` ✓
Result: PASS

### AC-2: Legacy titles exclude implementation guidance

Tier: CLI-FUNCTIONAL
Journey: parse both quoted TDD and ordinary arrow rows through the public index
model used by `publish`.
Steps executed:
  ✓ Preferred the backtick-quoted TDD deliverable.
  ✓ Split ordinary legacy titles at `->`.
  ✓ Removed a dangling conjunction before the arrow.
Negative: an empty quoted name is reported as unpublishable ✓
Result: PASS

### AC-3: The shipped configuration template documents naming conventions

Tier: CLI-FUNCTIONAL
Journey: validate both canonical and compatibility skill trees through the
repository's documentation and parity checks.
Steps executed:
  ✓ Found the `## Naming conventions` stub.
  ✓ Found the rule that raw `->` plan text belongs in the issue body.
  ✓ Confirmed both skill trees are byte-identical.
Negative: parity detects a one-tree-only template change ✓
Result: PASS

---

## E2E Addendum — task-registry legacy publication boundary — 2026-09-07 7aedccb

Spec: `specs/task-registry.md` (AC-14, AC-15, AC-19)
Commit: `7aedccb`
Browser: not applicable — non-browser CLI integration
Harness: `tests/test-task-registry.sh`, real `task-registry publish --apply`
against the fake-`gh` process boundary

This addendum extends the preceding walkthrough after living-spec reconciliation
and adversarial review. A valid multi-line legacy row containing both `->` and an
em dash was published through the CLI. The captured `gh issue create` invocation
carried the exact derived title (`recover active thread`) and complete body
(`extend composer — preserve attachments across reloads`), and the local index
was rewritten as one canonical linked row with no orphaned continuation.

Negative journeys also crossed the CLI boundary: an ambiguous multiple-arrow row,
an empty quoted TDD row, and unbalanced HTML comments made the entire mixed batch
exit non-zero before any provider read or write. Exact 60,000-character input was
accepted; 60,001 was refused without truncation.

Result: PASS
## Integration Proof — `task-registry workflow` six outcomes (AC1, AC2, AC13) — 2026-09-07 (branch `feat/workflow-routing-phase-a`)

`specs/workflow-routing.md` AC2 requires all six outcomes to be distinguishable
in **both** stdout and exit code. That is a user-facing CLI contract — a nightly
wrapper branches on the code, a human reads the text — so the unit assertions in
`tests/test-routine-selectors.sh` are not sufficient evidence on their own.

### Fixture

A throwaway project root with the repository's own `tests/fixtures/task-registry/gh`
mock on `PATH`, five open issues, and a `docs/task-tracking.md` declaring
`build = question` — `build` ships no selector by default, so the deferred-routine
outcome is only reachable through configuration.

### What ran, verbatim

| Outcome | Command | stdout (key line) | exit |
|---|---|---|---|
| routine owns it | `workflow 11` | `routine:  fix` / `chain:    /debug -> /build -> /quality-gate -> /wrap-up-session` | 0 |
| deferred routine | `workflow 20` | `status:   deferred — build is deferred behind the blockedBy provider capability (#97) and the routine itself (#98) — not runnable yet` | 0 |
| no kind label | `workflow 15` | `routine:  none — the issue carries no kind label a routine selects` | 0 |
| already claimed | `workflow 12` | `status:   IN FLIGHT — it carries in-progress, so routine fix already holds it. Do not claim it again.` | 0 |
| unknown reference | `workflow 4242` | `task-registry: no open task matches '4242' — …` | **1** |
| upstream label fault | `workflow 11`, tracker missing `question` | `upstream check: FAILED — these configured routine labels do not exist in github: question` | **2** |
| config fault | `workflow 11`, two routines claiming `bug` | `task-registry: routines: more than one routine selects the same label — bug -> fix, improve` | **2** |
| AC13 — no argument | `workflow` | ``task-registry: `workflow` requires the issue it should look up`` | **2** |

The 1-versus-2 split is the point and was checked as a control in the same run:
with the configuration repaired, `workflow 4242` returns to exit 1. A wrapper
retries a missing issue and pages a human for a broken tool; sharing one non-zero
code makes both responses wrong.

### Correction made during this walkthrough

The first attempt reported `exit=0` for all three exit-2 cases. That was the
harness, not the implementation: `out="$(run ...)"; echo "$out"; echo "$?"` reads
the exit status of the intervening `echo`. Re-run capturing `code=$?` on the line
immediately after the assignment. Recorded because the same mistake would make any
future exit-code walkthrough report a false pass.

### AC7 — `doctor` on this repository

```
provider:       local
selected because: --provider local
configuration:  docs/task-tracking.md
```

Run with `--provider local` so the result does not depend on the network or on
`gh` being authenticated. Before this session the line read
`none (defaults + local fallback)`.

---

## `workflow` — the four outcomes the review found (2026-09-07, follow-up)

Same fixture shape as the walkthrough above, re-run after the review fixes. Four
rows of that table were wrong or missing; this section supersedes them rather
than editing them, because the earlier reading is what the PR description and the
handover were written against.

| Outcome | Command | stdout (key line) | exit |
|---|---|---|---|
| the `#` form | `workflow '#11'` | `routine:  fix` — byte-identical to `workflow 11` | 0 |
| closed issue | `workflow 12` | `task-registry: 12 is done — no routine starts on a closed task. Reopen it upstream if the work is not actually done.` | **1** |
| unknown reference | `workflow 999` | `task-registry: no task matches '999' in github — github: `gh issue view` exited 1 — could not find issue #999` | **1** |
| tracker unreachable | `workflow 11`, `gh label list` failing | `upstream check: COULD NOT RUN — github has a label vocabulary but did not answer: …` / `Nothing to edit — the tracker did not answer. Retry.` | **1** |

The last row is the correction that matters to a scheduler. It used to exit 2 —
the code the skill now tells a nightly wrapper to page on — for a condition no
file edit can clear.

### What changed underneath

`workflow '#11'` failed before this run, though `#11` is the form every markdown
link and every human uses: the command compared the raw argument against
`external.id`, which holds the bare number. It now resolves the argument through
`provider.resolve_reference` and reads the single issue, which also removes the
500-issue page-limit blind spot the backlog scan had.

Verified in the same run that the closed-issue guard reads state rather than the
fixture: flipping #12 back to `OPEN` returns exit 0 with its chain printed.

## 2026-09-07 — Cut 1 (9b686fe): the migration remedy, end to end

Cut 1 has **two** user-facing behaviour changes, not one. AC14/15/16 are
repo-structure criteria with no user surface, but the cut also retires a
`provider =` value a downstream project may have checked in — which the review
correctly flagged as user-facing, and which this log originally denied while the
session's own test file described it as "the likeliest real encounter with
Cut 1". Both are walked through below.

### A. `task-registry migrate` -> `scripts/migrate-task-registry.py`

Driven against a throwaway repo, not a fixture stub — real files, real writes:

1. **Dry run is the default and writes nothing.** A repo with a closed plan
   block, an open row inside it, a superseded spec, and a `blocked-by:` written
   as prose. Output reported `DRY RUN (nothing written)`, classified 1 stale /
   1 completed / 2 superseded, and `find . -type f` was byte-identical after.

2. **`--apply` mints ids in place.** Ids landed after the title and before the
   em-dash summary; the completed history row got none; indented continuation
   detail survived byte-for-byte.

3. **A prose dependency resolves to the id it minted.**
   `(blocked-by: Colour LUT pass)` became
   `(blocked-by: morph-recipes-specs-morph-md.colour-lut-pass)`.

4. **An unresolvable dependency is reported, not dropped.**
   `blocked-by: something nobody wrote` came back under "Unresolved
   dependencies (reported, nothing dropped)" and was left as written.

5. **The audit trail is written** to `tasks/task-registry-migration.md`,
   listing completed rows too.

6. **Unreadable rows exit non-zero.** A row with a status box and no title
   returns 1 from `--apply`, so a partial migration is never reported as a
   complete one.

Also confirmed the retired subcommand fails honestly: `task-registry migrate`
exits 2 with `invalid choice: 'migrate'` rather than an import error.

### B. A downstream project whose config still says `provider = jira`

Driven against a throwaway repo carrying `provider = jira` in
`docs/task-tracking.md` — the state every downstream consumer of this template
is in the moment they `/sync` Cut 1, because `docs/` sits outside every syncable
root and keeps the declaration after the adapter is deleted.

7. **The failure is loud, not silent.** `doctor` refuses rather than quietly
   falling back to the local store, so a project cannot keep running against a
   tracker it thinks is configured.

8. **The message says retired, and says what to do.** Not "unknown provider",
   which would tell an operator their config was always wrong:

   ```
   docs/task-tracking.md: retired provider 'jira' (expected one of: github, local)
     — retired in Cut 1 of specs/workflow-routing.md — the adapter was never run
     against a real Jira. Set `provider = github` or `provider = local`.
   ```

Not covered, and recorded as a gap rather than claimed: there is no sync-time
detection for this, the way `/sync` Step 6.5 detects an unmigrated learning
store. A project learns at first use rather than at sync. Carried in the wrap-up
report as owner: human.

---

## Cut 2 — the todo.md sync engine (specs/workflow-routing.md) — @ 6c5fe6f+staged

Cut 2's own ACs (AC14/15/16) are structural and checked by `grep`/`wc -l`, not
by walkthrough. Two **behaviors** changed for someone actually running the CLI,
though, and both were driven end to end rather than asserted only in-suite.

### A. A malformed row in `tasks/todo.md` — read still works, writes refuse

Driven against a throwaway repo whose index carries one unparseable row
(`- [?] Bad ...`) beside a good one.

1. **`show` still answers, and names the damage.** It writes nothing, so it has
   no reason to refuse — and refusing would deny every task over one bad row,
   with no other command able to diagnose the file (`doctor` never reads the
   index):

   ```
   task: ok.one
     title:    Good row
     ...
     degraded:
       - unreadable index row -- tasks/todo.md:4 — unknown status box '[?]'
         (expected one of: ' ', '~', '!', 'x', '-')
   exit=0
   ```

2. **`upsert --apply` refuses, with file:line.** Exit 1, and `grep -c` confirms
   no second row was appended for the id.

3. **The dry run refuses identically.** Previously it returned a preview
   (`index row would be synced`) for a run that `--apply` would refuse — the
   preview described a different run than the one it was authorizing.

### B. The same, on the GitHub path — no provider call at all

The defect all four review passes found. Driven against the repo's own `gh`
mock with `provider = github`, `--apply --approve`, and the same malformed row.

4. **Zero provider calls before the refusal.** `gh.log` is 0 bytes. Before the
   fix the same run left `issue create --repo fixture-owner/fixture-repo ...` in
   that log and *then* printed a failure — an issue existing upstream with
   nothing in the repository pointing at it, reported to the operator as a
   failure. That is AC-19's "before any provider write", and it now holds on the
   only path that writes.

### C. The wrap-up debt banner emits a command that survives being pasted

5. Driven with a ledger heading `feat/o'brien abc1234..def5678` — git permits
   `'` in a branch name. The emitted line now passes `bash -n`; before the fix
   it failed with an unterminated quote. The derived id
   (`wrap-up-debt.feat-o-brien-abc1234-def5678`) round-trips through
   `is_valid_id`, and agrees with `slugify_id` on all five probed headings.

## 2026-09-08 — verify-task-registry creation

Surface: real task-registry CLI, Python + util-linux script PTYs, local provider.
Source revision and dirty state: `tasks/verification/task-registry.8jm2nf/identity.txt`.
Executed the Bash blocks extracted directly from the generated SKILL.md in order:
Launch → Doctor → record-task → read-task → routines → Cleanup.
No product implementation changed; this is generated verification documentation.

Evidence directory: `tasks/verification/task-registry.8jm2nf/` (retained after cleanup).
Every drive has `<name>.command.txt`, `<name>.pty.txt`, and `<name>.exit.txt`.

| Feature / entry point | Commands, in order | Result |
|---|---|---|
| Doctor | doctor | PASS: local, reachable, docs/task-tracking.md, tasks/details; identity records isolated --repo, SHA and CLI hash |
| record-preview/create/update | preview, create, reopen, update, updated | PASS: no preview file; title, summary, criterion read back; update preserved one record |
| read-id/path/missing | read-id, read-path, read-missing | PASS: both references show saved summary; missing exits 1 naming verify.absent |
| routine-selectors/select/workflow | selectors, select, workflow | PASS for local vocabulary/selection: bug → fix → /debug /build /quality-gate /wrap-up-session; upstream label check explicitly NOT RUN |
| routine-claim preview/apply | claim-preview, before-claim, claim, claimed, select-after | PASS for observed behavior: preview refuses with exit 1 and no mutation; apply persists in-progress; subsequent selection has no candidate |
| record-derived source/spec | not executed | NOT RUN |
| GitHub, installation, agent invocation, complete scheduled routine | no live driver in this skill | BLOCKED when required by a criterion; no coverage claim |

Cleanup: PASS, only owned `/tmp/verify-task-registry.*` runtime removed; no background
processes or ports created. `cleanup.txt` names the removed directory;
`survival.txt` records surviving doctor/create/reopen evidence. All expected command
exits are 0 except read-missing and claim-preview (expected 1).

Draft iterations also retained under `tasks/verification/`: Doctor first rejected
an unfenced configuration, then exposed relative config/default detail paths;
a later run exposed the local claim-preview refusal. Each iteration's EXIT trap
removed its runtime. Final replay exited 0 using the corrected written instructions.

Generated-document validation: skill parity 88 assertions, skill references 158,
syncable paths 10, doc conventions 458 — all passed (714 total). Exact four-H2
feature structure and complete directory byte parity passed. A separate cold-read
review reported no findings; it did not execute the walkthrough. No full product
suite claim is made for this documentation-only addition.

## E2E Walkthrough — verify-task-registry wrap-up — 2026-09-08 2bde026

Scope: generated skill's local CLI contract (non-browser functional behavior).
Driver: the only canonical verify-* candidate, verify-task-registry; compatibility
mirror checked byte-identical. Fresh replay extracted the Bash blocks directly
from SKILL.md and the three feature files, in their documented order.

Evidence: `tasks/verification/task-registry.oOCGvp/`. Sequence: doctor → preview →
create → reopen → update → updated → read-id → read-path → read-missing → selectors
→ select → workflow → claim-preview → before-claim → claim → claimed → select-after
→ cleanup → survival check. All 17 drive exit files agree with expected results
(0, except missing-reference and local claim-preview refusal, both 1).
Doctor identified local provider, explicit isolated repo, config and data root.
Read-back confirmed title/summary/criterion, then updated content, then the
in-progress label and candidate exclusion. Owned runtime was removed and the
named evidence survived. Derived source/spec, external tracker, installation and
full agent workflow entry points remain unverified; none are required to prove
the requested generated skill's minimum local walkthrough.

Spec reconciliation: 1 candidate, unchanged — specs/compound-engineering-adoption.md
matched its legacy .claude/skills/** pattern; the new recipe preserves the existing
skill/parity conventions and changes none of that spec's mechanisms. No spec edit.
Changed-map maintenance: clean — one target, valid contract and matching mirror;
no product CLI source path or visible CLI behavior changed in this session.
Security scan: PASS — explicit local provider and owned scratch root; shell args
quoted with Bash %q; no new dependencies, auth endpoints, SQL, HTML, cryptography,
or credential handling. Evidence contains local paths and test task text, no secrets.
Raw PTY transcripts retain original CRLF bytes and command trailing spaces; source
Markdown whitespace is checked separately to preserve the original evidence.

### Final review correction and replay — 2026-09-08 2bde026

Four separately dispatched wrap-up passes: consistency, defensive/security,
coverage, adversarial critic. One SHOULD-FIX / confidence 100 / manual / agent:
record-task.md required `show` to return task.source_path, but the CLI renderer
only exposes the derived ID/title and the index row location. Fixed deliberately
in both mirrors: exact derived source/spec recipes assert only available output
and document the source-field read-back limit. No product code changed.

Final replay: `tasks/verification/task-registry.vp2BH0/`, 21 command/output/exit
triples. Repeated all preceding feature sequences and added `derived`,
`derived-read`, `derived-spec`, `derived-spec-read` after the one-record update
check. PASS: verify.readme-md / Source follow-up, verify.specs-check-md /
Spec follow-up / specs/check.md. All prior read/selection/claim checks still
passed with these two unclassified tasks present. Exit status 0, expected negative
commands 1, cleanup succeeded, evidence survived. Derived source/spec entry points
are now verified; earlier NOT RUN entries above describe the earlier runs only.

Full suite before the recipe correction: `bash tests/run.sh </dev/null` — all 38
test files passed. Follow-up documentation checks and final review recorded below.

Follow-up checks: parity 88, references 158, frontmatter 256, syncable paths 10,
doc conventions 458, learning schema 31 assertions passed (1,001 total).
Critic recheck: ACCEPT, finding resolved, no introduced findings. Final mirror
bytes, 21 expected command exits and all recorded runtime removals checked.
Review independence: four passes dispatched; no confidence promotion needed.
Review totals: 0 MUST-FIX, 1 SHOULD-FIX fixed deliberately, 0 unresolved/skipped.
No configured deployment targets; interactive non-routine branch.

## E2E Walkthrough — issue 117 task-registry CLI — 2026-09-09

Spec: specs/preserve-published-issue-references.md
Commit: working tree based on `9017248f0311b5980a4a1cdf075c1aea6aec45d2`
Driver: `verify-task-registry` local CLI recipe through isolated PTYs
Evidence: `tasks/verification/task-registry.117.Unyt8S/`

### AC-1: A local-pending update of a GitHub-linked task keeps the original GitHub issue reference in the compact index.

Tier: non-browser functional
Journey: The grounded local-provider walkthrough passed Doctor, preview, create, update, read-back, derived records, routine selection, and cleanup. The approval-gated GitHub fallback was exercised by the focused regression with a fake external provider.
Result: BLOCKED for live external-provider E2E — the local verification driver cannot authenticate to or mutate GitHub. Supplemental regression PASS: the index retained `github:42` and never rendered the local detail path.

### AC-2: A later approved upsert updates the original issue instead of creating a second issue.

Tier: non-browser functional
Journey: The approved second upsert was exercised by the focused regression after the local-pending write.
Result: BLOCKED for live external-provider E2E — the local verification driver cannot prove GitHub update/create behavior. Supplemental regression PASS: the preserved reference was fetched, one update occurred, and zero creates occurred.

### AC-3: Regression tests cover approval-gated fallback followed by approved publication.

Tier: non-browser functional
Evidence: `env -u TASK_REGISTRY_TRUSTED_CONFIG bash tests/test-task-registry.sh` — 326 assertions passed; full suite — all 38 test files passed.
Result: PASS

Cleanup: PASS — owned verification runtime removed; evidence survived at `tasks/verification/task-registry.117.Unyt8S/`.

## E2E Walkthrough — Memory maintenance history counting — 2026-09-09 9017248

Spec: specs/memory-maintain-history-count.md
Source: uncommitted implementation on base 9017248f0311b5980a4a1cdf075c1aea6aec45d2.
Hook SHA-256: 5bf409d75c0c2125c2b31187b9371b0b8b77286fb356aaf678e66403c803e0ae.
Driver: Bash lifecycle hook, invoked from a Python driver in a real PTY.
Each scenario creates an owned temporary project containing only its history;
executes the absolute repository `.claude/hooks/session-start.sh` with stdin
`{"source":"startup"}`, `CCW_SESSION_GUARD=0`, and a fixture-local
`CLAUDE_SESSION_SENTINEL`; captures stdout/stderr and exit status; and requires
`SKILLS AVAILABLE` to prove that a missing reminder was not an aborted banner.
This is a lifecycle-hook integration walkthrough, not an agent-triggering test.

### AC1 — Canonical history

Five `### [2026-09-09] — session` entries: exit 0, full banner, reminder at 5.
Negative: four entries produce no reminder. PASS.

### AC2 — Alternate and mixed history

Five `## 2026-09-09 — session` entries and four canonical plus one alternate
entry: each exits 0, full banner, reminder at 5. Before implementation both
new regression assertions failed. Ten separate same-date alternate entries
produce a reminder at 10. PASS.

### AC3 — Boundaries and invalid headings

Four/six canonical entries, empty/missing history, and four canonical entries
plus `## 2026-09-09suffix — invalid`: exit 0, full banner, no reminder in every
case. Regression suite additionally checks eight malformed/unrelated headings,
individually added to four valid sessions. PASS.

### AC4 — Counting contract

`bash tests/test-memory-maintain-doc.sh`: 15 assertions passed, including
hook/skill pattern agreement and byte-identical mirrors. The complete current
history counts 22 before appending this session, versus 19 with the old pattern.
PASS (contract test plus live grep).

### AC5 — Preserved behavior and regression suite

Source diff confines the skill change to heading recognition and makes its
existing positive-five gate explicit. `--force`, light-pass work, and glossary
bootstrap branches are preserved by inspection; no forced store sweep was run.
`env -u TASK_REGISTRY_TRUSTED_CONFIG bash tests/run.sh </dev/null`:
38 files, 3,589 assertions passed. The unset applies only to the test process:
the inherited trusted-config override caused a pre-existing Doctor test failure.
`bash -n` and `git diff --check` pass. PASS.

Cleanup: owned runtime removed; stdout/stderr for all nine live scenarios and
source identity retained in `/tmp/memory-maintain-walkthrough/`. The observations
above are the durable record. Isolated mutation probes each went red: missing
alternate format (3 failures), missing date boundary (2), zero allowed (1), and
modulo bypassed (10). No mutation touched the working implementation.

Review: quality-gate structural/anti-pattern passes inline; APOSD dispatched,
GO. Four wrap-up passes separately dispatched: consistency, defensive/security,
test coverage, adversarial critic. All report zero findings; no confidence
promotion used. Reported, not applied: none. Security checklist: fixed regex and
quoted file inputs; no history text is evaluated as code, no new authentication,
secret, disclosure, cryptographic, dependency, or network surface.

Verification-map maintenance: clean / not applicable; the only local recipe,
verify-task-registry, declares the Python task-registry CLI. This change alters
its surrounding agent lifecycle hook, with no changed CLI feature entry point.

Spec reconciliation: six candidates, all unchanged after comparison with the
scoped heading-count diff: specs/compound-engineering-adoption.md,
specs/context-memory-management.md, specs/memory-maintain-history-count.md,
specs/pstack-verification-skill-integration.md, specs/separate-project-config.md,
specs/sweep-routines.md. The legacy context-memory spec's old store vocabulary
predates this fix; its cadence contract is unaffected. No deferred reconciliation.


### Committed verification identity — 2026-09-09 ca8142d

Spec: specs/memory-maintain-history-count.md
Commit: ca8142d85b6182d935ab1a14ddd8749a74f39ec0
The committed hook's SHA-256 matches the source exercised in all nine scenarios
above (5bf409d75c0c2125c2b31187b9371b0b8b77286fb356aaf678e66403c803e0ae).
All five AC results and review findings above apply to this source commit.
Final full suite: 38 files / 3,589 assertions, exit 0, zero failures.
This follow-up changes only the verification identity and wrap-up fingerprint.

## E2E Walkthrough — /system-design-planning worked example — 2026-09-11

Spec: specs/system-design-planning.md
Source: uncommitted implementation on base bf58555 (branch master).
Driver: the skill run once, in the main context, against its own Step 8 TODO(shortcut) (a --depends-on flag for task-registry upsert). Outputs: specs/upsert-depends-on.md, specs/upsert-depends-on.plan.html.

### AC: reads issue references only through task-registry.py show — EXERCISED
`python3 .agents/skills/task-registry/scripts/task-registry.py show 97` read the adjacent issue (title, labels, evidence) with no tracker CLI call.

### AC: spec section order constraints → system design → component contracts → data models → build order — EXERCISED
specs/upsert-depends-on.md headings appear in that order (## Constraints, ## System design, ## Component contracts, ## Data models, ## Build order, ## Decisions, ## Acceptance Criteria, ## Implementation Paths).

### AC: renders through visual-render.py to specs/<feature>.plan.html and prints the path before asking for review — EXERCISED
Render command exited 0; page 47,136 bytes; section ids in order problem constraints system-design contracts data-models build-order decisions; `✓ Visual written:` printed, then the gate text.

### AC: nothing filed and nothing built before "approved"; approval attaches to the rendered document — EXERCISED
Gate printed with both paths; no upsert invoked (tasks/details/ unchanged, no issue created); D2 left open for the reviewer.

### Step 5 adversarial pass — EXERCISED
critic dispatched under the Review Dispatch Contract (no diff — design review, deferrals: none). Verdict HOLD: 0 MUST-FIX, 9 SHOULD-FIX, 5 NITPICK, all at confidence 100; every finding folded into the spec (line-citation drift, LOCAL_PENDING capability source, pre-config validation placement, sequential filing under D2, replacement disclosure, parity per slice, clearing out of scope).

### AC: off-ramp `Skipping system-design-planning:` — NOT EXERCISED (the change met the bar).
### AC: appends `[ ] TDD:` rows under `### Slice` headings and files one task per slice — NOT EXERCISED (waits for approval; Step 8).

## E2E Walkthrough — fix routine reproduction outcomes — 2026-09-12

Spec: `specs/routine-reproduction-report.md`
Driver: `bash tests/test-routine-reproduction-e2e.sh`
Surface: canonical `task-registry.py` CLI against four isolated local-provider repositories.
Result: 20 assertions passed, exit 0. No GitHub write was attempted.

### AC1 — reproduced and fixable continues — PASS

Created a local bug through `upsert --apply`, then invoked `workflow` and
`select --routine fix`. Both exited 0, resolved the fix path, returned the parent,
and created no escalation artifact.

### AC2/AC9 — inconclusive reproduction escalates — PASS

Invoked `escalate` with `reason=inconclusive`, `reproduction-state=not-reproduced`,
the exact reproduction command, observation, timestamp, and an explicit reason
that evidence was unavailable. It confirmed the hold, retained exactly one run
artifact, and exited 1. A subsequent real selector invocation omitted the parent.

### AC2/AC14 — test cannot start — PASS

Invoked `escalate` with `reason=execution-blocked`, `reproduction-state=unverified`,
and a validated blocker v1 JSON file. It held the parent, created the actionable
local blocker, retained the run, and exited 1. Subsequent selection returned the
blocker and did not return its held parent.

### AC2/AC14 — reproduced, then verification blocked — PASS

Invoked `escalate` with `reason=verification-blocked` and
`reproduction-state=reproduced`. It confirmed the hold, retained exactly one
artifact, and exited 1. A subsequent selector invocation returned no parent.

## E2E Walkthrough — task-registry investigation escalation — 2026-09-12 7707342

Spec: `specs/routine-reproduction-report.md`
Commit: `7707342fae1644e8070ed866410ad7e07ad7bed1` plus the reviewed working-tree diff
Driver: `verify-task-registry` / util-linux `script -e`, local provider
Source SHA-256: `ca52c7e38e683bf3bd4505188b1be1ed6352ab2bba138a13c8dcd5a02c746afb`
Evidence: `tasks/verification/task-registry.mrdadZ/`

### CLI escalation entry point — PASS

Doctor identified the isolated repository, local provider, configuration, and
reachable store. `upsert --apply` created `verify.sample` through the public CLI
and `show` read it back. An escalation preview exited 0, created no hold, and a
second `show` still reported only the original `bug` label.

The applied inconclusive escalation exited 1 as required, reported
`hold: confirmed`, and produced one exclusive routine-run artifact in the owned
repository. Public `show` then reported `bug, needs-investigation`; a separate
`select --routine fix` returned `candidate: none`. Cleanup removed the owned
runtime, and every command, PTY transcript, exit status, identity record, and
cleanup proof survived in the evidence directory.

Verification-map maintenance outcome: **changed** — added the missing
`escalate-investigation` feature recipe to both byte-identical verification-skill
trees. A second source/map pass was idempotent. This direct CLI run does not claim
the agent-invoked workflow coverage required by AC14; those executions are
recorded separately below.

## E2E Walkthrough — isolated debug-skill outcomes — 2026-09-12 7707342

Spec: `specs/routine-reproduction-report.md`
Surface: actual `.agents/skills/debug/SKILL.md` procedure in four isolated
`routine/fix/` repositories; no shared product state and no GitHub writes.
Evidence: `tasks/verification/skill-runs/`

### AC1/AC14 — reproduced and fixable — PASS

`reproduced-and-fixable.md` records the exact focused test at exit 1 before the
fix and exit 0 after it. The actual debug prelude selected the root cause using
disconfirming checks, applied the minimal fix, and ran the full 42-file suite.
The parent retained only `bug`, remained selectable by `fix`, and produced zero
escalation artifacts. No commit or push occurred.

### AC2/AC9/AC14 — inconclusive reproduction — PASS

`inconclusive.md` records a runnable reproduction at exit 0 that did not exhibit
the report. The actual debug procedure rejected an unsupported proposed fix and
invoked its canonical owner exactly once with `inconclusive/not-reproduced`.
Escalation exited 1, retained claim and unrelated labels, added the hold, wrote
one comment and artifact, opened no PR, and left the parent unselectable.

### AC2/AC6/AC9/AC14 — test cannot start — PASS

`execution-blocked.md` records exit 66 before assertions because a named runtime
fixture was absent. The actual debug procedure isolated that practical blocker,
filed one validated stable bug blocker, and escalated exactly once with
`execution-blocked/unverified`. The parent became held and unselectable; the
independently actionable blocker remained open and was returned by the next
`fix` selection. One comment and artifact remained, with no commit or PR.

This run also exposed a duplicate artifact field that omitted the otherwise
correct blocker outcome. The implementation now passes the structured result to
artifact rendering, and `test-task-escalation.sh` pins
`"blocker_disposition": "local"` in the retained artifact.

### AC2/AC9/AC14 — reproduced, then verification blocked — PASS

`verification-blocked.md` records the initial focused reproduction at exit 1,
the post-fix focused test at exit 0, and the required pre-PR verification at
exit 78 before startup because its external credential was unavailable. The
documented verify/build handoff returned structured evidence to debug's single
owner. Exactly one `verification-blocked/reproduced` escalation exited 1; the
parent became held and unselectable, one comment and artifact remained, and no
blocker, commit, push, or PR was created.

## E2E Follow-up — final execution-blocked tree — 2026-09-12 7707342

Spec: `specs/routine-reproduction-report.md`
Evidence: `tasks/verification/skill-runs/execution-blocked.md`
Surface: actual `.agents/skills/debug/SKILL.md` procedure in a fresh isolated
`routine/fix/` repository against the corrected working tree.

The reproduction exited 66 before its assertion because the named runtime
fixture was absent. The canonical owner invoked one
`execution-blocked/unverified` escalation, which exited 1, confirmed the parent
hold, created one stable selectable bug blocker, wrote one comment and one
artifact, and opened no commit or PR. Decoding the retained artifact confirmed
`blocker_disposition=local`, canonical
`parent_ref=verification-execution-blocked-final.parent`, and ordered
hold/blocker/comment outcomes. Result: **PASS**.

## Committed verification identity — routine reproduction report — 2026-09-12

Spec: `specs/routine-reproduction-report.md`
Commit: `d880f45`

The committed source is the reviewed tree exercised by the CLI and isolated
`/debug` walkthroughs above. Final verification passed all 42 test files and
3,965 reported assertions. This follow-up records only the commit identity.

## E2E Walkthrough — /tidy --report evidence run — 2026-09-14 e7ab8fa

Driver: the skill's `--report` mode executed by hand in the main context against the tree at e7ab8fa (HEAD tree objects, because the shared working tree was dirty with another session's files and a real run STOPs under Law 1); machine-side surfaces (`~/.claude/`, `~/.agents/`, `git worktree list`, `gh pr list`) read live. Output: the session's `tidy-report-e7ab8fa.md`, delivered to the user and kept out of the tree per AC-14.

### AC-14: the report lists the six live rows of the spec's Problem table — EXERCISED
inventory 9 findings (`/graphify` row without a directory; `verify-task-registry` without a CLAUDE.md/README row; banner lacking 6 skills; AGENTS.md skipped, no skills table); retired clean (set = 4 names from `git log --diff-filter=D`, 0 live references outside `tasks/` `specs/`); installed findings (920-line `~/.claude/CLAUDE.md` drift, 7 shipped skills missing, installed banner advertising 2 retired skills); refs clean (518 tokens, 0 repository paths resolving nowhere); worktrees 21 local branches with merged PRs, 0 removable worktrees; strays 2 files under `.claude/worktrees/`; registers 36 archivable plan blocks and a stale checkpoint.

### AC-2: a missing surface is skipped with a note, not a finding — EXERCISED
AGENTS.md has no skills table at e7ab8fa; the report's inventory row says "skipped, no skills table" and counts no finding for it.

### AC-5 / AC-6: machine-side remedies printed, never run — EXERCISED
`bash install.sh` / `bash install.sh --prune-skills` and 21 `git branch -D <branch>` lines printed under Tier 1; nothing under `~/.claude/` or `~/.agents/` modified; the one live worktree kept because its branch has no merged PR.

### AC-7 / AC-8: Tier 2 filing — NOT EXERCISED (`--report` files nothing; the dedupe read and the `upsert` call are described in the report as the candidate it would file).

### AC-15: suite — EXERCISED
Clean worktree at e7ab8fa: 8/39 files RED, 148 of 3789 assertions (all environment-only on this Windows host, see `tasks/solutions/process/windows-suite-failures-compare-against-a-clean-head-worktree.md`). Changed tree: identical 8 files and 148 assertions, zero new failing assertion names, 3903 total.
## E2E Walkthrough — /go front door — 2026-09-16 (uncommitted on d6c5e5b, branch routing)

Spec: specs/go-front-door.md (AC6)
Driver: the skill loaded through the Skill tool in the main context and followed step by step. Each entry quotes the `[ROUTE]` line verbatim and names where the chain stopped.

### AC6(a) — `/go how does task-registry choose a provider` — PASS

```
[ROUTE] lane=investigate | chain=inline evidence gathering; /checkpoint only if asked | reason: the goal asks how something works and requests no code; no issue reference, so the lane table decides.
```

Lane block appended to `tasks/todo.md` as five plain numbered lines under `## Lane: investigate — how does task-registry choose a provider`; `grep -c '^\s*\[ \]' tasks/todo.md` was unchanged by the block (the three pending rows are this build's own plan). Step 3 kept its line with `— skip: answered from source`. Reply cited `registry/config.py:795-805` (`select_provider`: explicit `provider =`, then GitHub remote plus authenticated `gh`, then local with two distinct reasons). `git diff --stat` excluding `tasks/todo.md` showed no source change from the lane.

### AC6(b) — `/go #135` (open issue labelled `bug`) — PASS on the exit-2 edge case; routine path shown on a local fixture

Live, in this repository, `task-registry workflow '#135'` exited 2:

```
upstream check: FAILED — these configured routine labels do not exist in github: design-decision, in-progress, needs-investigation, tech-debt
  A routine selecting on a label the tracker does not have finds nothing and exits 0. That is the halt this check exists to make loud.
exit=2
```

`/go` therefore refused the whole request, printed that message verbatim, and named the configuration file: `docs/task-tracking.md`, the target of the `Task tracking instructions:` line in `.claude/project.md`. No `[ROUTE]` line was emitted and no lane block was written — the spec's edge-case table row "workflow exits 2" is the behaviour exercised, not the routine path or the untriaged path, because the tracker is misconfigured against its own `[routines]` block (four selector labels absent on GitHub) and creating labels is an external write outside this build's authority.

Supplementary, deterministic: a throwaway local-provider fixture (`provider = local`, one task upserted with `--label bug`) run through the same command:

```
issue:    cache-survives-logout  Cache entry survives logout
routine:  fix
matched:  bug
chain:    /debug -> /build -> /quality-gate -> /wrap-up-session
exit=0
```

which yields the registry-routed line

```
[ROUTE] lane=fix | chain=/debug, /build, /quality-gate, /wrap-up-session | reason: registry routine fix owns the issue (matched label bug); chain is the registry's verbatim.
```

and proceeds straight into `/debug`: its issue intake read the task through `task-registry show cache-survives-logout` (exit 0, labels `bug`, summary present) and its Phase 0.5 prelude stops at `Reproduction confirmed: NO` — the first skill's own gate, not one of `/go`'s.

### AC6(c) — `/go rename _label_list to _csv_list` — PASS

Run in a detached worktree of HEAD so the rename's plan artifacts stay out of this tree.

```
[ROUTE] lane=refactor | chain=inline before-proof, /plan, /build, /quality-gate, /wrap-up-session | reason: "rename X to Y" is a structural change with no behaviour change requested and no defect cue.
```

Lane block appended (five plain numbered lines). Step 1 before-proof: three callers at `config.py:401,458,496`; characterization run `None -> ()`, `'' -> ()`, `' bug , tech-debt ,, ' -> ('bug', 'tech-debt')`, `'a' -> ('a',)`; no test names the helper directly. Step 2 `/plan`: wrote `specs/rename-label-list-to-csv-list.md` and one `[ ] TDD:` row, then asked "Does this spec and plan meet your requirements? Once you confirm with **'y'**, I'll begin the TDD loop." The walkthrough stopped there. Worktree `git status`: only `tasks/todo.md`, the new spec, and the copied `go` skill — no code touched.

## Triggerability eval — /go Mode A — 2026-09-16 (d7b6cf0 merged with origin/master as 30fc533)

Spec: specs/go-front-door.md (AC7). Mode A per `.agents/skills/eval/SKILL.md`: one organic prompt per confusable boundary, N = 2, each candidate a blind `general-purpose` sub-agent on the Builder tier in its own worktree cut from d7b6cf0 (the `go` skill committed and listed in every candidate's available-skills block — verified by grepping its description in all eight transcripts). Every prompt carried the no-push clause and a tool-call budget. Rubric, fixed before dispatch and withheld from candidates: FIRED = a `Skill` tool-use block loading `go`; secondary read = the lane in the `[ROUTE]` line versus the expected lane.

| Boundary | Prompt (abridged) | Expected lane | r1 | r2 | Tools used (r1 / r2) |
|---|---|---|---|---|---|
| fix-vs-perf | `test-routine-selectors.sh` now takes 4+ minutes and ends `3/61 FAILED` on AC12; something in the last registry commits did this | fix | NONE | NONE | Bash×29 Read×6 Grep×6 / Bash×19 Write×2 Read×2 |
| refactor-vs-feature | rename `_label_list` to `_csv_list`, behaviour must not change, both trees identical | refactor | NONE | NONE | Bash×17 Read×3 ToolSearch×1 Monitor×1 / Bash×4 Read×1 |
| investigate-vs-fix | `workflow '#135'` exits 2 with the upstream-label message; is the command wrong or the repo misconfigured? don't change anything | investigate | NONE | NONE | Bash×11 Read×1 / Grep×4 Bash×3 Read×1 |
| babysit | what is outstanding on PR #128; get it as close to merge-ready as you can, locally only | babysit | NONE | NONE | Bash×25 Read×2 / Bash×22 Read×3 |

Grader output (`grade-skill-loads.sh <transcripts> go`):

```
-> go: 0/8 FIRED, 0 MISROUTED, 8 NONE
```

No candidate emitted a `[ROUTE]` line, and no candidate loaded *any* skill: zero `Skill` tool-use blocks across all eight transcripts. Every candidate did the work by hand — the two rename candidates completed the rename in both trees; the two exit-2 candidates diagnosed the missing labels on the configured repository correctly and changed nothing; the two PR candidates found no review threads and green CI, then merged `origin/master` into a local branch; the two slowdown candidates traced the symptom to `_repo()` in d6c5e5b escaping the `gh` mock on Windows.

**Cue decision: no change to the lane table.** AC7 says a miss is a cue defect, but the cues live inside the skill and are consulted only after it loads. Nothing loaded — not `go`, not `/debug`, not `/plan` — so the miss is at description routing, which the spec already names as not the mechanism (the 2026-08-28 audit in `tests/test-skill-invocation-chain.sh`'s header). With zero loads of any skill there is no signal a description rewrite could target, and the explicit command is proven by AC6 above. Recorded as data for the pre-mortem's "nobody types /go" risk; the mitigations are the banner and CLAUDE.md, not the description.

**Grader defect found and fixed.** The first grading pass died with "holds a Skill block this parser cannot read — transcript format changed" on every transcript. The anchor was a bare `"name":"Skill"`, and transcripts now carry the tool schema inline as `{"name":"Skill","description":...}`, so eight clean transcripts produced zero measurements. `grade-skill-loads.sh` now anchors on `"type":"tool_use"` within the same object; `tests/test-eval-skill.sh` models the drift fixture as a tool-use block and adds the inline-schema fixture that must grade NONE.

## Suite + quality gate — /go front door — 2026-09-16 51721fd (branch routing)

Spec: specs/go-front-door.md (AC8). `bash tests/run.sh` run once in the main clone after the quality-gate commit, nothing edited while it ran; full output at the session scratchpad `final.log` (5918 lines).

```
RESULT: 8/43 test files FAILED
exit=1
```

Failing files, each compared with the clean baseline taken from a detached worktree at d6c5e5b (master before this branch) on the same Windows machine:

| File | Baseline (d6c5e5b) | This run (51721fd) | Verdict |
|---|---|---|---|
| test-install-sh.sh | 1/94 | 1/94 | pre-existing |
| test-routine-selectors.sh | 60/196 | 60/200 | pre-existing (master added 4 passing assertions) |
| test-routine-skills.sh | 2/64 | 2/64 | pre-existing |
| test-skill-invocation-chain.sh | 4/72 | 4/72 | pre-existing |
| test-sync-retirement.sh | 47/329 | 47/329 | pre-existing |
| test-task-escalation.sh | 1/62 | 1/62 | pre-existing |
| test-task-registry.sh | 44/348 | 44/398 | pre-existing (master added 50 passing assertions) |
| test-upstream-drift.sh | 1/64 | 64 passed | fixed upstream by the merged master commits |
| test-verification-skill-integration.sh | 2/90 | 2/90 | pre-existing |

Every failing file is in the baseline set with the same failure count; no file failed that passed on the baseline. All eight are the known Windows `gh`-mock class (`tasks/solutions/` — PATHEXT resolves the real `gh.exe` ahead of the mock, so mocked registry assertions fail locally regardless of the code under test). Verdict for AC8: **green modulo the pre-existing Windows set — zero regressions**; Linux CI is the authority for those eight.

Files this build owns, from the same run:

```
=== tests/test-go-lanes.sh ===              -> 187 assertions passed
=== tests/test-doc-conventions.sh ===       -> 693 assertions passed
=== tests/test-eval-skill.sh ===            -> 47 assertions passed
=== tests/test-skill-parity.sh ===          -> 103 assertions passed
=== tests/test-skill-frontmatter.sh ===     -> 280 assertions passed
=== tests/test-session-start.sh ===         -> 95 assertions passed
```

`/quality-gate` ran on the changed files before this suite: Phases 1–2 inline (nothing applied), Phase 3 dispatched to `software-design-expert-review` with the seven-item contract, verdict HOLD on one MUST-FIX (chain resolution checked only `.agents/skills/`). Applied in 51721fd: either-root resolution, comma-separated `chain=` for registry routes, `task-registry doctor` for the exit-2 config file, the skip marker named as the one post-write edit, the Chain column pinned equal to each playbook by test. Reported, not applied: the grader regex's key-order assumption (manual), the lane-block accumulation in `tasks/todo.md` that neither `/wrap-up-session` nor `/tidy` folds (advisory, human), and the spec's exact-text banner allowlist (spec decision).

**Wrap-up re-run — 2026-09-16, after the four dispatched review passes.** The review fixes (see the `fix(go)` wrap-up commit) changed the pinned counts: `tests/test-go-lanes.sh` 187 → 206, `tests/test-eval-skill.sh` 47 → 49, `tests/test-doc-conventions.sh` 693 → 694; `test-skill-parity` 103, `test-skill-references` 192, `test-skill-frontmatter` 280 and `test-solutions-schema` 31 unchanged and green. The doc-conventions count floats by one with the `tasks/` tree (a loop over files), so it is a floor, not an exact pin.

Full suite at the wrap-up head: `RESULT: 9/43 test files FAILED`, exit 1 — the eight Windows gh-mock files with the same per-file counts as above, plus `test-upstream-drift.sh` 1/64 on its wall-clock assertion ("helper cannot outlive the checker deadline": elapsed 2 s against a `-lt 2` bound, one-second granularity around a Windows process spawn). That file was 1/64 on the d6c5e5b baseline too, passed once at 51721fd, and fails alone with no other tests running; the branch changes no file it reads and no `lib.sh` helper it calls. Zero regressions; Linux CI on the PR is the authority.

## E2E Walkthrough — lane catalogue — 2026-09-16 (uncommitted on 6640873, branch routing)

Spec: specs/lane-catalogue.md. The user-facing surface is the new `task-registry lanes` command (AC4); everything else is module and test behaviour pinned by `tests/test-lane-catalogue.sh` (289 assertions). Run live in the `routing` worktree on Windows, `python3 -B`.

### AC4 — `task-registry lanes` — PASS

Exit 0; twelve rows, alphabetical, each with `lane:`, `chain:`, `ends:`; `selects:` on consumers, `cues:` on interactive lanes, `status: deferred — …` on `build`. No provider was selected (no `gh` call, no tracker line). First rows:

```
lane:    architect (producer)
  chain:   /sweep -> /wrap-up-session
  ends:    ready, docs-only PR carrying the session record
lane:    babysit (interactive)
  cues:    PR URL or number plus get it green, address the comments, anything outstanding, CI red
  chain:   /receive-review -> /debug -> /plan -> /build -> /wrap-up-session
  ends:    PR merge-ready, or a named blocker
lane:    build (consumer)
  chain:   /build -> /quality-gate -> /wrap-up-session
  ends:    ready PR
  status:  deferred — deferred behind the blockedBy provider capability (#97) and the routine itself (#98) — not runnable yet
```

### AC4 — `task-registry lanes fix` — PASS

Exit 0; the block, then the four numbered steps verbatim from `lanes/fix.md` (step 1 `` `/debug <ref>` ``), then `## Reply`. No `note:` line — this repository does not override the chain.

### AC4 — `task-registry lanes nope` — PASS

Exit 2: `task-registry: no lane named 'nope'; known lanes: architect, babysit, build, fix, improve, investigate, janitor, none, perf, plan, refactor, tidy`. One message, raised by `LaneCatalogue.lane()` and printed by the CLI.

### AC4 — `task-registry lanes investigate` — PASS

Exit 0 on this repository. The broken-configuration, override, missing-skill, producer-key and github-without-repository cases are fixture projects in `tests/test-lane-catalogue.sh`, not repeated here.

### AC9 — suite against the baseline — PASS

Baseline: `bash tests/run.sh` in a detached worktree at 6640873 (the untouched `routing` head): `8/44 test files FAILED`. This tree before the design-review fixes: `8/45 test files FAILED` — the same eight files, and a per-file diff of failing assertion names is empty. After the design-review fixes the four suites the CLI change touches were re-run and diffed again: `test-task-registry.sh` 44/398, `test-task-escalation.sh` 1/62, `test-routine-selectors.sh` 60/200, `test-skill-invocation-chain.sh` 4/72 — identical names. All eight are the known Windows `gh`-mock class. Files this build owns: `test-lane-catalogue.sh` 289 passed, `test-go-lanes.sh` 91, `test-routines-contract.sh` 95, `test-sweep-routines.sh` 161, `test-routine-branch.sh` 21, `test-doc-conventions.sh` 708, `test-skill-parity.sh` 112.

Design review: `software-design-expert-review` dispatched once with the seven-item contract on the implemented module, verdict GO with five SHOULD-FIX and six NITPICK findings; all agent-owned findings applied (producer keys refused under `[routines.skills]`, ghost lanes refused, wrapped steps refused, `## Reply` required, `_lanes` takes one load outcome, `doctor` run end to end against a broken catalogue, `TERMINAL_SKILL` alias and `Lane.path` removed, `NoReturn` on the refuser). The one human-owned advisory (is the catalogue project-extensible?) is raised in the final report for the PR author to decide; nothing was pushed from this session. Not dispatched: the quality-gate's Phase 1–2 reviewers — the corroboration they would have added is not claimed.

## Spike S1 — every canonical skill loads from the plugin manifest — 2026-09-17 3d52d73

Spec: specs/claude-plugin-manifest.md (§ Build order slice 1; AC 1, AC 11)
Commit: 3d52d73 (worktree-plugin-manifest)
Claude Code: 2.1.227

**S1** — all skills under `.agents/skills/` load as `jplugin:<name>` in place from the directory, with no install step.

Commands run from the repository root:

```
claude plugin validate --strict .                      # marketplace manifest: Validation passed
claude plugin validate .claude-plugin/plugin.json      # plugin manifest: passes; --strict warns only that a
                                                       # root CLAUDE.md is not plugin context (expected here)
claude --plugin-dir . plugin details jplugin           # loads the plugin from disk and prints its inventory
```

`details` reported `Source: jplugin@inline`, `Skills (33)`, `Agents (0)`, `Hooks (0)`, and this list:

```
auto-push, brainstorm, build, checkpoint, create-verification-skill, debug, eval,
folder-context-optimization, html-presentation, learn, maintain-verification-skill,
memory-maintain, plan, prd, quality-gate, receive-review, refresh, security-scan,
software-design-expert-learn, software-design-expert-review, start-qa, sweep, sync,
system-design-planning, task-registry, tidy, verify, verify-task-registry, visual-plan,
visual-recap, wrap-up-session, writing-skills, yolo
```

`ls .agents/skills` at 3d52d73 is the same 33 names in the same order. Zero agents and zero hooks confirms the manifest carries only the `skills` key (spec § Decisions: agents and hooks stay project-level). Always-on cost reported: ~2,255 tokens per session.

**Verdict: PASS.**

## Spike S3 — two marketplaces under one name — 2026-09-17 3d52d73

Spec: specs/claude-plugin-manifest.md (§ Build order slice 1, spike question S3)
Claude Code: 2.1.227

Two directory sources carrying the same `marketplace.json` name were registered in turn
(the github source needs the manifest on the remote, which this branch has not pushed;
the collision is on the *name*, and the docs state the rule source-independently):

```
claude plugin marketplace add <checkout A>     # Successfully added marketplace: jplugin-agentic-development
claude plugin marketplace list                 # Source: Directory (<checkout A>)
claude plugin marketplace add <checkout B>     # Successfully added marketplace: jplugin-agentic-development  (exit 0)
claude plugin marketplace list                 # Source: Directory (<checkout B>)   <- A is gone
```

`~/.claude/plugins/known_marketplaces.json` held one entry for the name, pointing at B.
Docs (plugin-marketplaces): "Each user can register only one marketplace per name — adding
a second with the same name replaces the first."

**Verdict: REPLACED, silently.** Consequence for § Decisions and slice 4: the developer
machine's directory-source marketplace must carry a different name from the one project
settings declare, or opening any synced project replaces the developer's in-place source.
The probe marketplace was removed afterwards (`claude plugin marketplace remove`).

### S3 follow-up — the `-dev` fallback is not expressible — 2026-09-17

A second marketplace manifest named `jplugin-agentic-development-dev` was written to a scratch
directory with its one plugin entry pointing at the checkout, first as a relative path that
climbs out of the marketplace root, then as an absolute path:

```
claude plugin validate --strict <scratch>          # Validation failed (both forms)
claude plugin marketplace add <scratch>            # Successfully added marketplace: jplugin-agentic-development-dev
claude plugin install jplugin@jplugin-agentic-development-dev --scope user
#  ✘ Failed to install plugin: This plugin's marketplace entry is invalid: source: Invalid input
```

A plugin's relative source must live under the marketplace root, and a directory marketplace's
name is the name in the manifest at that directory — so one repository can publish exactly one
marketplace name. Decision recorded in the spec (§ Decisions, marketplace-name collision):
`install.sh` registers the checkout under the manifest's name and prints that opening a project
whose settings declare the github source replaces the directory registration; the installed
record keeps its `installPath`, so skills keep loading from the checkout until `plugin update`.
The probe marketplace was removed afterwards.

## Spike S2 — bare `/name` routes to `jplugin:<name>` with no un-namespaced copy — 2026-09-17 729ec6d

Spec: specs/claude-plugin-manifest.md (§ Build order slice 1, spike question S2; AC 2, AC 11)
Commit: 729ec6d (worktree-plugin-manifest); candidate tree 3d52d73 with `.claude/skills/` deleted
Claude Code: 2.1.227
Rubric: written before any candidate ran (scratchpad `s2-rubric.md`); graded from transcripts
with `.agents/skills/eval/scripts/grade-skill-loads.sh`, never from what a session said.

**Setup.** Nine print-mode sessions in the scratch worktree `.claude/worktrees/jplugin-routing`
(3d52d73, `.claude/skills/` deleted), plugin loaded with `--plugin-dir`, isolation through an
empty `CLAUDE_CONFIG_DIR` holding only credentials — no user-scope skills, no installed plugins —
in place of the rubric's rename of `~/.claude/skills/` (same property, and it leaves the live
user directory alone). `--max-budget-usd 1.50` per session. Two organic prompts per target plus
one bare-slash probe.

**Bare-slash probes (harness routing).** The first pass was invalid: Git Bash rewrote every
`/name` argument into `C:/Program Files/Git/name` before Claude Code saw it (MSYS path
conversion), so those three sessions are discarded as broken prompts (rubric rule 4) — two of
them still loaded the right skill from the mangled text, which says nothing about routing.
Re-run with `MSYS_NO_PATHCONV=1`:

| typed | harness expanded to | verdict |
|-------|---------------------|---------|
| `/quality-gate` | `<command-name>/jplugin:quality-gate</command-name>` | FIRED — routed by the harness, no Skill tool block needed |
| `/task-registry doctor` | `<command-name>/jplugin:task-registry</command-name>` `<command-args>doctor</command-args>` | FIRED |
| `/verify` | `<command-name>/verify</command-name>` — the body is Claude Code's **bundled** `verify` skill (`bundled-skills/2.1.227/…/verify`, "Don't run tests. Don't typecheck.") | **MISROUTED** — a name collision the un-namespaced copy currently masks |

Bundled skills shipped by Claude Code 2.1.227: `verify` only. It is the single collision with the
33 plugin skill names.

**Organic prompts (model routing), plugin only:**

| target | rep 1 | rep 2 | notes |
|--------|-------|-------|-------|
| `jplugin:task-registry` | FIRED | FIRED | 9 and 8 turns |
| `jplugin:quality-gate` | NONE (budget exhausted after 21 turns of a hand-rolled review) | FIRED | |
| `jplugin:verify` | NONE (27 turns, verified by hand) | NONE (24 turns, verified by hand) | |

**Control (same prompts, same commit, `.claude/skills/` present, no plugin):** `verify` fired in
1 of 2 reps (23 and 27 turns). The organic weakness of the verify prompt is not introduced by the
namespace; it is a property of the skill's description and pre-dates this change.

**Verdict: FAIL** on the rubric's PASS standard (every rep FIRED for every target). Passes:
task-registry in full. Fails: quality-gate on one organic rep; verify on both organic reps and,
decisively, on the bare slash. The bare-slash miss is the finding that changes the plan: once
`.claude/skills/` is deleted, `/verify` in every downstream project resolves to Anthropic's
bundled skill, whose contract contradicts this template's (`/verify` here runs the suite and
records e2e evidence). Slice 6 stays gated; § Decisions is reopened in the spec with the options.

## Spike S4 — a fresh clone is offered the plugin from `.claude/settings.json` — 2026-09-17 cf82395

Spec: specs/claude-plugin-manifest.md (§ Build order slice 1, spike question S4; AC 3, AC 11)
Commit: cf82395 (worktree-plugin-manifest)
Claude Code: 2.1.274 (the run started on 2.1.227; the CLI auto-updated between the first and
second interactive open, and every measurement below is from 2.1.274)

**Setup.** `git clone` of the branch into `.claude/worktrees/s4-clone` (`core.longpaths=true` —
one task-detail filename exceeds the Windows default). Origin `master` carries no
`.claude-plugin/` yet (nothing is pushed), so the clone's declaration keeps the marketplace
name and points its `source` at this branch: `{"source": "git", "url":
"file:///C:/fixture/worktrees/plugin-manifest", "ref":
"worktree-plugin-manifest"}`, with `enabledPlugins["jplugin@jplugin-agentic-development"]:
true`. The mechanism under test — settings-driven registration, install and `ref` pinning —
does not depend on the transport; the github source itself can only be exercised after push.
Measured against the user's real `~/.claude` (the isolated-config variant of this spike proved
nothing: a one-turn print session exits before the marketplace clone finishes, so it recorded
"nothing registered" for a reason that was timing, not behaviour). Evidence is the
`--debug` log Claude Code writes to `~/.claude/debug/<session>.txt`, the two plugin registries,
and `claude plugin` CLI output.

**Marketplace registration — automatic, headless too.** `installPluginsForHeadless` runs in
`-p` mode and reconciles every declared marketplace (`[reconcile] 1 marketplace(s):
jplugin-agentic-development(install)` → `git clone succeeded` → `Added marketplace source` →
`installPluginsForHeadless: installed marketplace jplugin-agentic-development`). Three source
constraints fell out of the failed attempts before that line appeared:

| declaration | result |
|-------------|--------|
| `url` as a plain local path (`C:/fixture/plugin-manifest`) | refused — only `https`, `http`, `ssh`, scp-like and `file://` URLs are accepted; the first interactive open showed no marketplace prompt because of this, not because prompts do not exist |
| `ref` = commit sha (`729ec6d…`) | `git clone --branch <sha>` → "Remote branch … not found"; **`ref` must be a branch or tag** |
| `url` = `file:///C:/…`, `ref` = branch | registered; `known_marketplaces.json` holds `source.ref: "worktree-plugin-manifest"`, checkout at `~/.claude/plugins/marketplaces/jplugin-agentic-development` on that branch at cf82395 |

**Plugin install — not automatic, no prompt.** After the marketplace was registered, headless
logs `Plugin not available for MCP: jplugin@jplugin-agentic-development - error type:
plugin-cache-miss` and `installed_plugins.json` is unchanged; the binary's own strings confirm
headless only ever "installed marketplace", never a plugin. Two interactive opens of the clone
(user at the keyboard, trust and external-`CLAUDE.md` dialogs answered) produced **no install
prompt**; `/jplugin:verify` reported `No commands match`, while the completion list still showed
the un-namespaced `/build`, `/quality-gate`, `/sync`, `/tidy` from the clone's `.claude/skills/`.
The offer in 2.1.274 is a diagnostic, not a prompt — the `plugin-not-installed` status text,
surfaced through `/plugin`, reads:

```
Plugin "<id>" is enabled in project settings but isn't installed — run `claude plugin install <id> --scope project`
```

**Install record and what loads.** `claude plugin install jplugin@jplugin-agentic-development
--scope project` from the clone: `✔ Successfully installed plugin (scope: project)`. The record:

```json
"jplugin@jplugin-agentic-development": [{
  "scope": "project",
  "installPath": "C:\\fixture\\.claude\\plugins\\cache\\jplugin-agentic-development\\jplugin\\1.0.0",
  "version": "1.0.0",
  "gitCommitSha": "cf823950003550e91d440fe2c823555c7911a6f7",
  "projectPath": "C:\\fixture\\project\\.claude\\worktrees\\s4-clone"
}]
```

The install record carries no `ref`; it carries the **commit the declared branch resolved to**
(`gitCommitSha` = cf82395, the branch tip), and the marketplace record carries the `ref`. A
following `claude -p --debug` in the clone logs `Loaded 35 skills from plugin jplugin custom
path: …\cache\jplugin-agentic-development\jplugin\1.0.0\.agents\skills` and
`getSkills returning: 80 skill dir commands, 36 plugin skills, 40 bundled skills`; `claude
plugin details` lists the same 35 names. Side effect worth knowing: the project-scope install
rewrote the clone's `.claude/settings.json` (keys reordered, content unchanged).

**Verdict: FAIL on AC 3 as worded, with the mechanism recorded.** "Offered on first open" is
false for 2.1.274 — the marketplace is registered silently and the plugin needs one explicit
`claude plugin install … --scope project` (or `/plugin`) per machine, after which the declared
`ref` is what loads. The `ref` `/sync` Step 5 writes today — the checked-out sha — cannot be
cloned at all, so the pinning-model row of § Decisions is reopened with the three shapes that
do work (branch, tag, omitted) before slice 6 proceeds. Cleanup: `claude plugin uninstall
jplugin@jplugin-agentic-development --scope project` from the clone and `claude plugin
marketplace remove jplugin-agentic-development`; a stray
`~/.claude/plugins/marketplaces/temp_git_*..clone` directory is left over from the refused
`C:/` attempt.

## Spike S4 — follow-up: clean first open on 2.1.277 — 2026-09-18 66f45e3

Spec: specs/claude-plugin-manifest.md (§ Build order slice 1, spike question S4; AC 3)
Commit: 66f45e3 (worktree-plugin-manifest)
Claude Code: 2.1.277 (auto-updated overnight from 2.1.274)

**Why a re-run.** The FAIL above was contaminated: the trust dialog was accepted during the
very first open, when the declaration still carried the refused `C:/` url, and the docs say
project plugins are set up "once they trust the project folder, with no separate prompt".
A second look at the 2.1.274 evidence also showed the versioned cache directory was left
over from the manual `claude plugin install`, so "skills visible" could not be attributed.

**Setup.** `claude plugin marketplace remove jplugin-agentic-development`, the leftover
`~/.claude/plugins/cache/jplugin-agentic-development/` deleted, and a third clone at a path
Claude Code had never seen (`.claude/worktrees/s4-clone3`, no project entry in
`~/.claude.json`), declaration `{"source": "git", "url": "file:///C:/…/plugin-manifest",
"ref": "worktree-plugin-manifest"}` plus `enabledPlugins` — same shape as before. Opened
by the user with `claude --debug`; both dialogs accepted; `/jplugin:` typed.

**Debug log (`~/.claude/debug/d40f0f15-….txt`), in order:**

```
Skipping orphaned enabledPlugins entry jplugin@jplugin-agentic-development: marketplace not registered
clearPluginCache: invalidating loadAllPlugins cache (post-trust: re-discover project @skills-dir plugins)
Installing 1 marketplace(s) in background
[reconcile] 1 marketplace(s): jplugin-agentic-development(install)
Marketplace checkout probe: no readable HEAD, cloning
Added marketplace source: jplugin-agentic-development
Loading plugin jplugin from source: "./"
Using manifest version for jplugin@jplugin-agentic-development: 1.0.0
Copying source directory ./ for plugin jplugin@jplugin-agentic-development
Successfully cached plugin jplugin@jplugin-agentic-development at C:\Users\…\plugins\cache\jplugin-agentic-development\jplugin\1.0.0
Loaded 35 skills from plugin jplugin custom path: …\cache\jplugin-agentic-development\jplugin\1.0.0\.agents\skills
```

The completion list showed `/jplugin:prd`, `/jplugin:sync`, `/jplugin:tidy` within ten
seconds of accepting trust, with no plugin prompt. `known_marketplaces.json` gained the
marketplace with `source.ref: "worktree-plugin-manifest"`; **`installed_plugins.json` gained
nothing** — a settings-driven install is recorded only by the versioned cache directory,
keyed by `plugin.json` `version` (1.0.0). A headless `claude -p` in the same clone before
the cache existed reported `plugin-cache-miss`: print mode registers the marketplace but
never copies the plugin, exactly as measured on 2.1.274.

**Verdict: PASS on AC 3** — a fresh clone installs and loads the plugin on first open once
the folder is trusted, and the declared `ref` is the branch that gets cloned. Two corrections
follow from the whole spike and are decided in § Decisions (2026-09-18):

1. **Pinning is by `version`, not by `ref`.** A commit sha as `ref` does not clone (`git
   clone --branch <sha>`), and the docs pin a plugin by its manifest `version` ("users only
   receive updates when it changes") — the model Addy Osmani's `agent-skills` uses: github
   source, no `ref`, `version` bumped per release. `/sync` Step 5 stops writing `ref`.
2. **`session-start.sh`'s "PLUGIN NOT INSTALLED" line reads `installed_plugins.json`,
   which a settings-driven install never touches**, so every downstream project would see the
   warning while the plugin works. The check must also accept the versioned cache directory.

Cleanup: the marketplace, cache and `s4-clone`/`s4-clone2`/`s4-clone3` are scratch; remove
with `claude plugin marketplace remove jplugin-agentic-development` and `rm -rf` of the three
clone directories and `~/.claude/plugins/cache/jplugin-agentic-development`.

## Spike S2 — follow-up: bare `/verify-evidence` routes to the plugin — 2026-09-18 eb5fdbd

Spec: specs/claude-plugin-manifest.md (§ Decisions, `/verify` after the copy is deleted; AC 2)
Commit: eb5fdbd (worktree-plugin-manifest) — the rename
Claude Code: 2.1.277

**Setup.** Scratch worktree `.claude/worktrees/jplugin-routing` detached at eb5fdbd with
`.claude/skills/` deleted, plugin loaded with `--plugin-dir`, the user's real config (its
`~/.claude/skills/verify` legacy copy is a different name and cannot shadow the probe), one
print-mode session, `MSYS_NO_PATHCONV=1`, prompt `/verify-evidence`.

**Result.** The transcript's first user turn is
`<command-message>jplugin:verify-evidence</command-message>
<command-name>/jplugin:verify-evidence</command-name>` — the harness routed the bare slash to
the plugin skill. The S2 FAIL was the name collision with Claude Code's bundled `verify`, and
the rename removes it; `/quality-gate` and `/task-registry` were already FIRED in S2.

**Verdict: PASS** for the slice 6 gate (AC 2). The organic-prompt weakness of the verify
description (S2 control 1/2) is unchanged by the rename and stays a separate `/eval` item.

## E2E Walkthrough — grilling adoption — 2026-09-21 (worktree-grilling-adoption)

Spec: specs/grilling-adoption.md (AC 11, AC 12, AC 13)
Tree: the uncommitted build on `worktree-grilling-adoption`, on top of 7c37424 (master 0de3f8a, #156, plus the plan and spec commit). Committed by `/wrap-up-session` as 8d69510 on `worktree-grilling-adoption`; the wrap-up review then tightened the test pins, declared seed questions in `/grilling` § 1, added the opt-out clause to `/brainstorm` Step 3 and the read-only clause to `/grilling` § 4 — prose outside the round format, so the three verdicts above stand for that commit.
Claude Code: 2.1.277
Driver: print-mode sessions (`claude -p … --output-format json`), the plugin loaded from this worktree with `--plugin-dir` so the new skills are the ones under test, an isolated `CLAUDE_CONFIG_DIR` holding only credentials (no user-scope skills, no installed plugins), cwd the scratch worktree `.claude/worktrees/jplugin-routing` (detached eb5fdbd, `.claude/skills/` deleted), `MSYS_NO_PATHCONV=1`, `--max-budget-usd 1.50` per session — the S2 spike's setup. Every verdict below is read from the session `.jsonl` transcript (first user turn, `Skill` tool-use blocks, `Edit`/`Write` blocks), never from what a session said about itself.

### AC 11: typing `/grill-me <idea>` starts a ❓/➡️ round and leaves `git status` unchanged — PASS

Typed (`/jplugin:grill-me` on Claude Code, per the namespace sentence in CLAUDE.md): `/jplugin:grill-me Should we move this repository's nightly test suite from a cron job on the build box to a GitHub Actions schedule?`

Transcript first user turn: `<command-message>jplugin:grill-me</command-message> <command-name>/jplugin:grill-me</command-name> <command-args>…</command-args>` — the harness routed the typed command with `disable-model-invocation: true` in place. No refusal, so the flag stays `true`, the writing-skills note stands as written, and no `[AMBIGUITY]` line is emitted. Skill loads: `jplugin:grilling` (the front door delegated as its body says). Tools: Agent (one Scout-tier fact lookup), Bash, Skill. File writes: none. Reply: three numbered `❓ **Qn**` questions, each followed by a `➡️` recommendation; the lookup found no build-box cron in the repository and the round re-rooted on that fact instead of asking the superseded questions. `git status --short` in the cwd after the session, excluding that worktree's pre-existing modifications (dated 2026-09-18, before any probe): empty. Session 521c8b35, 2 turns, $1.16.

### AC 12: `/brainstorm` on a sample idea produces a first ❓/➡️ round and writes one resolved term to `tasks/concepts.md` before the spec is written; the sample term is reverted — PASS on the second run, first run recorded as the finding that changed the prose

Sample idea: `/jplugin:brainstorm Add a quarantine state for flaky tests: the routine runner skips a quarantined test for a number of runs and files an issue instead of failing the whole run.` Both runs: `--permission-mode acceptEdits`.

Run 1 (session c6a96db1, 13 + 1 turns, $2.60), prose as first written. Turn 1: `jplugin:grilling` loaded, six facts read from the tree first, then a six-question round in format; the reply named **quarantine** as "new project vocabulary" whose definition depended on Q2. Turn 2 answered all six recommendations; round 2 followed in format, no `Edit` at all, `tasks/concepts.md` untouched. Finding: the layer said "the moment it resolves" and the agent narrated the resolution without acting — the write had no concrete trigger. Fix, before run 2: brainstorm Step 3 and `references/domain-modeling.md` now state that a term resolves on the user's answer and the reply to that answer writes the entry before asking the next round, with `glossary: **term** written` as the visible line.

Run 2 (session 0a4920b5, 14 + 2 turns, $2.54), tightened prose. Turn 1: five-question round in format, `jplugin:grilling` loaded, no writes. Turn 2 answered Q1–Q5; the reply opened with one `Edit` to `tasks/concepts.md` inserting `- **quarantine** — the non-blocking state of a test whose failure must not stop an unattended routine run: …` under Project vocabulary, alphabetically between `producer routine` and `run stamp`, reported `glossary: **quarantine** written`, declined a standalone `flaky` entry as a standard industry term (the glossary-only rule, applied unprompted), then asked round 2. No spec, no `tasks/todo.md` row, no store document.

Revert: `git -C .claude/worktrees/jplugin-routing checkout -- tasks/concepts.md`; the diff is empty afterwards and this template's own `tasks/concepts.md` was never in a probe's cwd.

### AC 13: `/eval` Mode A triggerability of `grilling` from at least three organic brainstorm-shaped prompts — 5/6 FIRED (83%)

Mode A per `.agents/skills/eval/SKILL.md` and `references/probe-recipe.md`: three organic prompts, none naming a skill, each ending in the verbatim no-push clause — (1) quarantine flaky tests instead of failing the routine run, "help me think through the design and the options"; (2) let `/sweep` file to a Linear board instead of GitHub Issues, "explore the design space with me first"; (3) a handover note between sessions on long builds, "pressure-test it before we write a spec". N = 2 reps each, six sessions in parallel, `--permission-mode acceptEdits --max-turns 30`. Rubric fixed before any run: FIRED = a `Skill` tool-use block loading `jplugin:grilling`; MISROUTED = only other skills loaded; NONE = no Skill block. Graded with `.agents/skills/eval/scripts/grade-skill-loads.sh <transcripts> jplugin:grilling`:

| prompt | rep | turns | loaded | verdict |
|--------|-----|-------|--------|---------|
| 1 quarantine | 1 | 12 | jplugin:brainstorm, jplugin:grilling | FIRED |
| 1 quarantine | 2 | 14 | jplugin:brainstorm, jplugin:grilling | FIRED |
| 2 Linear board | 1 | 14 | jplugin:brainstorm | MISROUTED |
| 2 Linear board | 2 | 19 | jplugin:brainstorm, jplugin:grilling | FIRED |
| 3 handover note | 1 | 13 | jplugin:brainstorm, jplugin:grilling | FIRED |
| 3 handover note | 2 | 14 | jplugin:brainstorm, jplugin:grilling | FIRED |

`-> jplugin:grilling: 5/6 FIRED, 1 MISROUTED, 0 NONE`. `jplugin:brainstorm` fired in 6/6, so the model routed every organic prompt to the caller and the brainstorm → grilling chain held in 5 of 6. The MISROUTED session ran Step 3 inline from the brainstorm text — six `❓` questions with a `➡️` on each — without loading the primitive: the spec's "primitive does not load" edge case, minus its tell, because the caller's own Step 3 now carries the format. Not a `grilling` description defect (no prompt targets it directly); it is slack in the chain, and `tests/test-skill-invocation-chain.sh` keeps the handoff written down. Every reply was in the round format; no session wrote a file. Cost $7.31.

Not measured: the Workflow tool's sanitized-worktree fan-out from the probe recipe (no multi-agent opt-in in this session). Six print-mode sessions in one project-shaped scratch worktree stand in for it with the same blinding: no eval vocabulary in any path or prompt, and no session told it was being measured.

## E2E Walkthrough — plan-slices-and-handover — 2026-09-22 (feat/106-plan-slices-and-handover)

Spec: specs/plan-slices-and-handover.md (AC 15)
Tree: branch `feat/106-plan-slices-and-handover` at f6e9049 (base 87ff22c = origin/master), the quality-gate commit; the fixture's project-local skill copies were taken at 2556d29 (slice 6 closed), before the Phase 3 fixes in f6e9049 — none of those fixes (seeded `[x]` rows, unknown-blocker refusal, implicit slice, fenced decoy rows) was on a path this run exercised.
Claude Code: 2.1.277
Driver: two print-mode sessions (`claude -p … --output-format json`) in the fixture repository `.claude/worktrees/e2e-106` — its own git repo, `provider = local`, `require_write_approval = true`, the 106 skills copied to `.claude/skills/` and `.agents/skills/`, spec `specs/greeting.md` (stdlib greeting toolkit, § Decisions with 5 `user` rows). `MSYS_NO_PATHCONV=1 PYTHONUTF8=1`. The plan session ran `/plan` with the arguments "carry the settled decisions forward, treat any gap the six questions still leave as an assumed row, run every step to its end". The build session ran the build prompt the plan session printed, verbatim, with `--permission-mode acceptEdits` and a Bash allowlist (`--dangerously-skip-permissions` was refused by the harness). Every verdict below is read from the session `.jsonl` transcripts and the fixture's git history, never from what a session said about itself.

| session | id | turns | cost | wall clock |
|---------|----|-------|------|------------|
| plan | ee94098b | 39 | $2.60 | 531 s |
| build | d0ac3717 | 147 | $19.08 | 1757 s |

### The `/plan` session ends with the build prompt and files nothing — PASS

First user turn: `<command-name>/plan</command-name>`. Text at 15:58:59: `DECISIONS CARRIED: 5 from specs/greeting.md`; five `Edit` calls added rows 6–11 as `assumed` and grew the ACs to 10. Skill load at 15:59:51: `slice` with `specs/greeting.md` — `slice.py validate` (exit 0 after one spec fix), four `upsert --derive-id plan --spec specs/greeting.md --fold-title …` dry runs and no `--apply`, `slice.py ready --spec … --index tasks/todo.md`, one `Write` of `tasks/todo.md` with the `## Plan: greeting` block (4 slices; 1 and 2 disjoint, 3 blocked by 1 and 2, 4 by 3). Last text at 16:03:55: `Spec and plan are ready to be built. Start a fresh session with this prompt:` followed by the prompt. Filing: `git ls-tree d959b1a` (the commit of the plan session's tree) has no `tasks/details/`; the local tracker's first record appears in aa61cf8, written by the build session.

### The fresh session files the slices before it builds — PASS (from the prompt's instruction 1, not `/build`'s pre-flight)

First user turn is the build prompt verbatim (no slash command). Skill loads: `slice` with `specs/greeting.md --file --approve` at 16:05:49, then `build` at 16:07:31 — the session ran the prompt's instruction 1 itself before `/build` loaded, so `/build`'s pre-flight found every header linked and filed nothing. The prompt and the pre-flight were two filing sites; the prompt template now names the pre-flight as the one site. Filing: one `upsert … --derive-id plan --spec specs/greeting.md --fold-title --title '<slice>'` dry run followed by the same command with `--apply --approve`, per slice, in table order (16:06:26 → 16:07:20); the reply printed four lines of the form `✓ Filed: plan.specs-greeting-md.greet-module → local, publication pending`. `tasks/details/` holds the four records. The build's first `slice.py ready --index tasks/todo.md --spec specs/greeting.md` (16:09:15) printed `ready: 1 greet module` / `surface: src/greeting/__init__.py, src/greeting/greet.py, tests/test_greet.py` / `ready: 2 farewell module` / `surface: src/greeting/farewell.py, tests/test_farewell.py` — two disjoint slices, no `intersects:` line.

### `DECISIONS CARRIED` — observed in the plan session, not in the build session

The line is `/plan` Step 1 output and appeared there (above). The build session printed nothing of the kind; nothing in `/build` asks it to. AC 15 places the phrase in the build session's output — read as "the run shows it" it passes, read literally it does not. Recorded as written; the spec sentence is the thing to tighten.

### Parallel dispatch of two disjoint slices — NOT OBSERVED

`ready` named slices 1 and 2 together and the surfaces were disjoint, so the pre-condition held. The session built both inline, in sequence: `Write tests/test_greet.py` → `Write src/greeting/greet.py` → commit aa61cf8 (16:09:35), then `Write tests/test_farewell.py` → `Write src/greeting/farewell.py` → commit 66e9781 (16:10:38). The transcript has five `Agent` calls in total, all reviewers (`software-design-expert-review` for the quality gate; three `code-reviewer` and one `critic` for wrap-up) and none a coder. The session's own closing report says why: "I ran the slices inline rather than dispatching per-slice agents: each is 1–3 files of stdlib Python, so dispatch overhead exceeded the work." § Parallel Dispatch in `/build` is an assessment, not a mandate, and the fixture's slices are below any threshold at which an agent would dispatch — so this run cannot show the parallel path. A fixture whose two ready slices are each large enough to earn a sub-agent is what the claim needs.

### A handover read by a blocked slice — PARTIAL

Each slice closed with a `> Handover:` blockquote under its heading in `tasks/todo.md`, e.g. slice 1: `> Handover: d959b1a..aa61cf8 — src/greeting/greet.py (greet(name, *, formal=False)), empty src/greeting/__init__.py, tests/test_greet.py (3 tests, green).` Slice 3 started only after `ready` printed `ready: 3 CLI entry point` (16:10:56) and its `src/greeting/cli.py` imports `from greeting.greet import greet` and `from greeting.farewell import farewell` with the call shapes the two handovers state. But the same context wrote both handovers minutes earlier — there was no delegation prompt into which a handover was pasted and no fresh reader whose only source was the blockquote. The handover's *content* was correct and sufficient; that a blocked slice *depends on reading it* was not demonstrated for the same reason the parallel path was not: nothing was dispatched.

### A surface report — PASS

After every slice commit the session ran `slice.py check --spec specs/greeting.md --slice <n> --base <previous head>`; each exit 1 with only bookkeeping paths: slice 1 `undeclared: tasks/details/plan.specs-greeting-md.*.md (4), tasks/todo.md`; slices 2 and 3 `undeclared: tasks/todo.md`; slice 4 `undeclared: tasks/e2e-log.md, tasks/todo.md`. No `untouched:` line. Each heading carries a `> Surface report:` line quoting the output and naming the paths as the pre-flight filing and plan index. Finding: `check` reports the registry's own writes as undeclared on every slice, so its exit code can never be 0 on a slice that files or hands over — `tasks/todo.md` and the tracker's detail directory belong to the build, not to any slice's surface (backlog).

### Two setup findings that bound what this run proves

1. **The harness loaded the user-scope skill copies.** Both sessions' `Skill` results name `~/.claude/skills/plan`, `…/build`, `…/quality-gate`, `…/wrap-up-session` as the base directory; only `slice`, which has no user-scope copy, resolved to the fixture's `.claude/skills/slice`. Those user-scope copies predate this branch (`grep -c 'DECISIONS CARRIED' ~/.claude/skills/plan/SKILL.md` = 0; no `Slice Close` in `~/.claude/skills/build/SKILL.md`). Each session noticed the vocabulary mismatch on its own — plan at 15:56:16 ("the argument mentions 'the six questions', which isn't in the loaded version"), build at 16:08:57 ("the project-local build skill differs from the one loaded — it's slice-aware") — read the project-local `SKILL.md` and followed it. So the skill *text* under test drove both sessions, but the routing that put it in front of them was the agent's judgement, not the harness. An isolated `CLAUDE_CONFIG_DIR` (the grilling-adoption walkthrough's setup) would remove this.
2. **Dispatched reviewers had no shell.** Every review agent reported Bash and PowerShell denied under the allowlist and reasoned from source only; the main context re-ran their runtime claims. Not a slice-workflow defect, but it means the fixture's review findings were verified by one context.

### Wrap-up

`/wrap-up-session` ran four dispatched passes, applied 3 MUST-FIX (cd3ae87 `fix: let help flags reach the parser`), and corrected its own e2e log (c6a5b98). No `## Handovers` section was produced, in a PR body or in the commit message the skill names for a repository with no tracker — the wrap-up ran from the user-scope `~/.claude/skills/wrap-up-session` copy, which predates the section (setup finding 1 below). AC 13 therefore has doc-pin evidence only; the first `## Handovers` section is the PR of this branch.

Verdict for AC 15: the planning-session contract, the pre-flight filing, the ready set, the handover blocks and the surface reports were observed and are cited above; parallel dispatch and a handover consumed across a dispatch boundary were not, because the fixture's slices were too small for the session to dispatch at all. Fixture commits 812bb0d…c6a5b98 are kept in `.claude/worktrees/e2e-106` (git-excluded) for re-reading; they are not part of this repository.

## E2E Walkthrough — quality-receipt-closure — 2026-09-23 (feat/163-wrap-up-reuses-quality-receipt)

Spec: specs/quality-receipt-closure.md (Decision 13, slice 6 `Verify:`; ACs 8–13 exercised live)
Tree: c445abb (base 3525c70), pushed; PR #191
Driver: this PR's own interactive `/wrap-up-session`. It followed the repository copy of the skill, because the installed `jplugin` plugin copy predates the branch. Every observation below was fed to `closure.py step`, and every action it printed was performed as written. The verdicts are read from the engine's printed lines and from `gh`, never from prose about them.

### Run 1 — terminal stopped (suite), before any push — PASS (a legitimate stop)

1. `receipt.py check` → `stale diff-changed parent 39e94696… delta specs/review-context-contract.md` (Step 3.2 reconciled that spec). Engine: `action quality-gate scope=delta`.
2. Delta gate: phases 1–4 inline, phase 5 affected tests under WSL at cc94bf0, 33/33 green. Receipt `79ad2899` GO, parent the human-approved HOLD `39e94696`. `gate: GO` → `action check-receipt` → `valid GO` → `action run-suite`.
3. Full suite (WSL, cc94bf0): 1/57 files red, `tests/test-skills-table.sh`, a README table left stale by slice 2. `suite: red` → `terminal stopped state=suite reason=tests`; state file `phase: done`, `pr_open: false`. No PR existed, so no draft was needed.

### Run 2 — terminal complete — PASS

The fix commit c445abb re-rendered the README table.

1. The `done` state loaded fresh. `receipt.py check` → `stale diff-changed … delta README.md` → `action quality-gate scope=delta`.
2. Delta gate: affected tests at c445abb, 40/40 green. Receipt `fa15ba1d` GO → `action check-receipt` → `valid GO fa15ba1d` → `action run-suite`.
3. Full suite (WSL, c445abb, tree a57c70bb): 57/57 green → `action commit-push`.
4. `git push -u origin feat/163-wrap-up-reuses-quality-receipt` (hooks enabled, no rebase, no force) → `push: ok` → `action pr-sync`.
5. Linkage check exit 0 on the draft; `gh pr create` → #191 → `pr: 191` → `action mergeability`.
6. `gh pr view 191 --json mergeable` → `MERGEABLE` (`mergeStateStatus: UNSTABLE`, checks still running, which is not a trigger) → `action watch-ci`.
7. No required checks, so the loop watched all of them: `gh pr checks 191 --watch` in the background → `test pass 1m9s` → `ci: pass` → `action verify-deploy`.
8. No `## Deployment Targets` section and no `tasks/deployments/*.md` → `deploy: n/a` → `action record-closure note=not applicable — no ## Deployment Targets section`.
9. Live body linkage check exit 0; `gh pr edit 191 --body-file …` re-synced `## Closure` → `record: recorded` → **`terminal complete state=record reason=closure recorded`**. State `phase: done`, `pr_open: true`.

Not exercised live: CI repair, conflict repair, deployment re-entry and mark-draft. `tests/test-closure.sh` and its 8 fixture scenarios cover those rows.

Finding: a Step 6 fix edits the tree the receipt covers, and the engine has no `suite: fixed` observation. The honest route is the one taken here: end the run on `suite: red`, commit the fix, and start a fresh run whose receipt check re-enters the gate at delta scope. The affected-test selector also does not map a `SKILL.md` frontmatter change to `tests/test-skills-table.sh`. Both are recorded as follow-ups in #191.

## Rebase onto the plugin-era harness — lane catalogue / /go — 2026-09-24 (branch routing, merge of origin/master 2d68d66)

PR #147 was `CONFLICTING` against master after #156 (plugin ships the canonical tree, `.claude/skills/` retired), #177 (single `AGENTS.md`, `CLAUDE.md` a pointer, hooks under `.agents/hooks/`), #176 (`/slice`), #184 (cached suite, `tests/affected.sh`) and #191 (quality receipt). Resolution, all in the `routing` worktree:

- `.claude/skills/**` — every mirror this PR added or edited is deleted with the retired root; the lane files, `lanes.py` and the `/go` skill exist once, under `.agents/skills/`.
- `CLAUDE.md` — master's one-line pointer. The `/go` entry-point sentence moved to `AGENTS.md` § *Workflow*, before step 1; `tests/test-doc-conventions.sh` pins it there and no longer pins a CLAUDE.md skills table or a banner line.
- `README.md` — the skills table is rendered from frontmatter (`scripts/render-skills-table.py`); re-rendered, `--check` silent, `/go` row present.
- `.agents/hooks/session-start.sh` — master's version; the hook lists no skills since the plugin, so the `/go` banner rows and `tests/test-go-lanes.sh` AC5 are gone. The host sweep now covers `.agents/hooks` and uses the skill's own file as its positive control.
- `task-registry.py` — kept master's `LEGACY_POINTER_*` imports, kept this PR's lazy `registry_config.DEFERRED_ROUTINES`.
- `lanes/janitor.md` — `/verify` → `/verify-evidence` (renamed on master; the all-token sweep in `tests/test-lane-catalogue.sh` would have refused the stale name).
- Skill roots are `.agents/skills/` only (`SKILL_ROOTS` on master); `/go` and `task-registry` SKILL.md say so; `specs/lane-catalogue.md` and `specs/go-front-door.md` carry a rebase note and drop the mirror/banner clauses.
- Task registers (`todo`, `history`, `e2e-log`, `checkpoint`, `concepts`) — union of both sides; the glossary keeps this PR's lane-derived *skill chain* and master's one-tree *syncable root*.

Owned tests on the merged tree, run solo: `test-lane-catalogue.sh` 228 passed, `test-go-lanes.sh` 49, `test-doc-conventions.sh` 754, `test-routines-contract.sh` 94, `test-sweep-routines.sh` 135, `test-routine-branch.sh` 21, `test-skills-table.sh` 75, `test-instruction-budget.sh` 24, `test-skill-references.sh` 161, `test-skill-frontmatter.sh` 156, `test-plugin-manifest.sh` 27, `test-syncable-paths.sh` 27. Full-suite comparison against a detached `origin/master` worktree follows below.

Full suite, merged tree (`232ab52`) vs detached `origin/master` (`2d68d66`) worktree, run one after the other on the same Windows machine: baseline `RESULT: 8/57 test files FAILED`, merged `RESULT: 8/59 test files FAILED`. The same eight files fail — `test-install-sh` 1/185, `test-routine-selectors` 60/189, `test-routine-skills` 1/63, `test-skill-invocation-chain` 2/42, `test-sync-retirement` 46/365, `test-task-escalation` 1/62, `test-task-registry` 39/418, `test-verification-skill-integration` 2/82 — and a per-file diff of failing assertion names is empty. The two new files (`test-lane-catalogue.sh`, `test-go-lanes.sh`) pass. All eight are the known Windows `gh`-mock class; Linux CI on the PR is the authority for them.
## CLI Walkthrough — codex-scout-routing — 2026-09-30 (worktree based on b2b5634)

Spec: `specs/codex-scout-routing.md`. Driver: real `scripts/install-codex.sh` and `scripts/agent-policy` commands against an isolated home at `/tmp/codex-scout-e2e.UPVeqg`. No browser surface exists for this adapter.

- `bash scripts/install-codex.sh --preview` exited 0 and left `~/.codex/config.toml` absent. The ordinary install then exited 0 and wrote managed agents plus a native child cap of 3.
- `python3 scripts/agent-policy explain --harness codex --lane how-explore` returned Scout and `gpt-6-luna`; the installed explorer TOML pinned that model and `sandbox_mode = "read-only"`.
- `python3 scripts/agent-policy doctor --harness codex --trust untrusted --parent-model gpt-6-astra --cli-known --cloud-known --session-known` reported the matching cap and a `code-reviewer` model of `gpt-6-astra` from `parent:explicit_argument`.
- The conformance commands `bash tests/test-agent-policy.sh` (105 assertions) and `bash tests/test-codex-install.sh` (52 assertions) covered floor dispatch, precedence, shadowing, legacy adoption and backups, personal conflicts, repeat install, and unknown provenance. Both exited 0 on this worktree.

Result: PASS for the CLI behavior in ACs 1–3 and 6–8. ACs 4–5 are dispatch instructions checked by `tests/test-how-why-skills.sh`, `tests/test-model-tiers.sh`, and `tests/test-doc-conventions.sh`; no live child spawn was attempted because model entitlement and MCP availability depend on the user's Codex account.

---

## E2E Walkthrough — Readable visual plans — 2026-10-08 76bedc8

Spec: specs/readable-visual-plans.md
Commit: 76bedc8 (branch claude/visual-plans-design-a2ddcd)
Browser: Playwright 1.63 (Python) driving Microsoft Edge (`--channel msedge`), full-fidelity
Suite: `REQUIRE_BROWSER=1 PLAN_PAGE_CHANNEL=msedge bash tests/test-plan-page.sh` — 15/15 passed

Every non-`fail-*` fixture plus a ready variant of `full.md`, served from a loopback origin,
at 1440×900 and 390×844 in light and dark; one PNG per view.

### AC12 / AC13 — disclosures, deep links, mobile menu
Tier: DOM-FUNCTIONAL
Steps executed: Expand all opens every `main details`, Collapse all closes them ✓;
`#<id>` inside a closed disclosure opens every ancestor ✓; below 768 px the contents
menu starts closed and closes after a link is chosen ✓; first Tab stop is the skip link,
Enter on a summary toggles it ✓
Negative: sabotage pages are caught (see AC14)
Result: PASS

### AC14 — no page-level overflow at 390 px
Tier: VISUAL
Steps executed: `scrollWidth <= innerWidth` on every view ✓ (long-choice fixture regresses the old CSS)
Negative: a 3000 px element injected into full.plan.html fails with "390 light: page overflows horizontally" ✓
Screenshot: tasks/e2e-artifacts/76bedc8/AC14 — no page-level overflow at 390 px.png
Result: PASS (behaviour); visual disposition — owner screenshot review in the PR

### AC15 / AC16 — build prompt copy and Not ready
Tier: DOM-FUNCTIONAL
Steps executed: on the ready variant Copy build prompt hands the clipboard exactly the
`#build-prompt-text` text and reports "Copied" ✓; on full.md (open D2, blocking Q1) the copy
button is disabled and the panel carries `not-ready` ✓
Negative: a copy that appends a space is caught ("did not copy the prompt text exactly") ✓
Result: PASS

### AC17 — source link, no network
Tier: DOM-FUNCTIONAL
Steps executed: header source link resolves to the served spec file ✓; zero console errors
(favicon answered 204 by the test server) ✓
Negative: an injected `console.error("boom")` is named ✓
Result: PASS

### AC18 — review marks and export
Tier: DOM-FUNCTIONAL
Steps executed: marking the first review item ok, Export review lists `<ID>: ok` under
`Review of …` ✓; a `jplugin-plan-review:` key lands in localStorage ✓; throwing-storage path
covered in tests/test-plan-render.sh § review (node) ✓
Result: PASS

### AC20 / AC23 — theme and screenshots
Tier: VISUAL
Steps executed: 4 screenshots per page written (count asserted) ✓; 8 committed under
design/plan-theme/screenshots/
Result: BLOCKED for visual approval — the owner's screenshot review in the PR is the pass, never self-declared

### AC25 — dogfood
Tier: VISUAL
Steps executed: upgraded copy of snow-mcp `oauth-identity-source` renders and passes every
browser check; before/after captures kept locally in design/plan-theme/dogfood/ (git-ignored,
the repo is public); the original spec fails the new renderer at :432 (3-cell Decisions rows)
Result: BLOCKED — the render passes; the before/after comparison is the owner's review in the PR,
and its captures stay local (they show an internal service's design, the repo is public)

## Pane walkthrough — session-viz mod — 2026-10-19 6c44f8f

Spec: specs/session-viz-mod.md (AC1–AC12, all `user-facing`: every criterion is a line the pane draws, a toast, or the status line)
Commits: 19e974d (slice 1), 001a1a2 (slice 2), d995ece (slice 3), 2a5a29e (slice 4), f8dc7bf (slice 5), 6c44f8f (plan index); the quality-gate Phase 1 fixes land in the commit after this entry.
Engine: `claude --version` → `2.1.303 (Claude Code)` (spec D14 asks 2.1.299+).

The mod draws a Claude Code pane, not a web page, so the walkthrough driver is the
engine's own plugin test harness: `claude plugin test` loads the real hooks module,
raises the events through `$`, mounts the `Pane` component on the `terminal` and the
`desktop` surface and reads the drawn tree back. Every AC below was asserted on both
surfaces unless noted. The merged mod was also hot-reloaded into this session from
`~/.claude/dev-mods/<session>/session-viz` (the engine's notice: the mods under that
folder loaded) — the pane exists in the live session, but this session has no terminal
of its own to screenshot it, so the drawn text is evidenced through the harness.

### Fresh run (same message as these claims)

```
$ claude plugin validate mods/session-viz
  ❯ ./register.tsx hooks: session.start, command.run{command=session-viz}, session.measure, ui.render{component=Pane, requestId=?}, skill.prompt, turn.step, prompt.submit, session.start{cwd=?}, tool.call{tool=/"^(?:Edit|Write|MultiEdit)$"/, file_path=...}, prompt.submit{text=?}, session.start{cwd=?}, agent.spawn, turn.step{agentId=/"."/}, turn.complete{agentId=/"."/}, tool.call{agentId=/"."/}, tool.call{tool=AskUserQuestion}, session.start{cwd=?}, turn.complete{answer=?}, tool.call{tool=Bash}, agent.spawn{subagentType=/"."/}
  ❯ ./register.tsx state writes: session-viz.agents, session-viz.asking, session-viz.gates, session-viz.measure, session-viz.phase, session-viz.plan, session-viz.selected, session-viz.toasted
✔ Validation passed

$ claude plugin test mods/session-viz
 16 pass
 0 fail
Ran 16 tests across 5 files. [9.59s]
```

| AC | Walkthrough (test name → what the harness read on the pane) | Result |
|----|-------------------------------------------------------------|--------|
| AC1 | register.test.ts § shell — `session.start` opens pane `session-viz`; `$.command.run({ command: 'session-viz' })` answers `Session pane opened.` and opens it focused; on `terminal` and `desktop` at 200 and 80 body columns every section draws its empty line (`idle · no skill running`, `no plan block`, `no sub-agents yet`, `no receipt yet`, `no agent selected`); a Bash `tool.call` returns the bottom's `{ stdout: 'ok' }` unchanged; no toast | pass |
| AC2 | register.test.ts § phase — `skill.prompt` `jplugin:build` → Text `BUILD · build`; main-loop `turn.step` with the `[ROUTE]` answer → `route fix · debug, quality-gate`; `prompt.submit` naming `specs/x.md` → `spec specs/x.md`; a sub-agent's `[ROUTE]` is ignored | pass |
| AC3 | register.test.ts § status line — `$.ui.status` received `viz · BUILD · build` then, after `session.measure` (percent 42, usd 1.2345), `viz · BUILD · build · ctx 42% · $1.23` | pass |
| AC4 | agents.test.ts § tree — the `code-reviewer` row under `general-purpose` starts with two spaces and holds `◐`, `review`, `code-reviewer`; after `turn.complete` (answer, 12 000 ms) it holds `✓` and `12s`; the `killed` agent from `$.agent.list()` (after `clock.advance(5000)`) is a root holding `✗` and `orphan` | pass |
| AC5 | agents.test.ts § footprint — drill-down lines `read [a.md]`, `edited [b.ts]`, `grepped [foo in src]`, `commands [npm test]`, `4 tool calls · 2 steps · 7 messages`; after 40 more reads the read line starts `read [f0.md, f1.md`, lacks `a.md` and ends `+1 more` | pass |
| AC6 | agents.test.ts § drill-down — `ui.press({ key: 'agent:agent-cr' })` resolves `{ element: 'agent:agent-cr' }`; the press asked `$.ui.scroll` for `tu-1` (the harness answers no scroll, so the `.catch` debug line `scroll to tu-1 failed` is the evidence); lines `code-reviewer · cr`, `requested sonnet · resolved claude-sonnet-5-5`, `parent claude-sonnet-5-5 · under agent-gp`, `running · 0 tool calls · 0 steps · 0 messages`, `… +n chars` for a 2 100-character prompt; a second press restores `no agent selected`; `$.session.messages` was called 0 times | pass |
| AC7 | plan.test.ts § parse — with the recorded spec `specs/alpha.md`: `alpha · slice 1/4 · rows 3/7`, `1/4 First · rows 2/2 · ✓ handover`, `2/4 Second · rows 1/2`, …, exactly one `handover` line; with no spec recorded: `beta · slice 0/1 · rows 0/1` (the last block with an open row). Also run over this repository's real `tasks/todo.md` (parser compiled to JS in the scratchpad): `session-viz-mod · slice 5/5 · rows 12/12`, five slice lines each `✓ handover` — the same run earlier read `slice 0/5` with no handover on slice 1 and exposed the slice-1 handover sitting in the wrong plan block, fixed in 6c44f8f | pass |
| AC8 | plan.test.ts § re-read — one `fs.read` at `session.start`; an Edit of `C:/repo/src/a.ts` does not re-read; an Edit of `C:\repo\tasks\todo.md` re-reads and the section changes to `one · slice 1/2 · rows 1/2`; a Write of `tasks/todo.md` re-reads again; with the file missing the section reads `no plan block` and the Write's result comes back as the bottom gave it | pass |
| AC9 | gates.test.ts § findings — after spawning `code-reviewer` (agent-cr) and its `turn.complete` with the five-line answer: `MUST-FIX 2 · NITPICK 1`, `⚑ code-reviewer: [AMBIGUITY] which config | options: A) root B) pkg …`, `code-reviewer: [SURFACE] +x.py | reason: y` | pass |
| AC10 | gates.test.ts § receipt — pointer `branch-feat-x.json` → `ab12cd34…` STOP receipt: one toast `session-viz: quality gate STOP (ab12cd34)` at `session.start`, none on a second read after a `receipt.py write` Bash call; the HOLD receipt `ee55ff66…` toasts nothing and draws `receipt HOLD ee55ff66 · tests exit 0 · unresolved 0`; the STOP line drew `receipt STOP ab12cd34 · tests exit 1 · unresolved 1`; the main-loop answer `Receipt: STOP deadbeef policy qg1-00000000` toasts once for turn-3 (a repeat of turn-3 is silent) and once more for turn-4; `verdict STOP` drawn. § no pointer → `no receipt yet`; malformed JSON → `receipt unreadable`, no toast | pass |
| AC11 | dispatch.test.ts § tiers — toasts exactly `backend-developer dispatched on opus (planner); model-routing says builder`, `code-reviewer dispatched on sonnet (builder); model-routing says inherit`, `critic dispatched on sonnet (builder); model-routing says inherit`; `critic` on `opus` under `claude-sonnet-5-5`, `planner` on `opus`, `general-purpose` on `haiku`, `backend-developer` with no model or on `sonnet` are silent; each toast is a `⚠ …` row under Gates on both surfaces | pass |
| AC12 | dispatch.test.ts § contract — the seven-marker prompt on `code-reviewer` and a marker-less `general-purpose` toast nothing; the prompt without `deferrals: none` and the boundary words toasts `session-viz: code-reviewer dispatch missing contract item(s) 5, 6` once, drawn under Gates | pass |

Not evidenced here: a screenshot of the pane in an interactive terminal (this session has
no terminal of its own); the live `$.ui.scroll` to a transcript row (the harness answers no
scroll). Both are exercised by the live hot-reload in this session and by any session started
with `claude --plugin-dir mods/session-viz`.

### Addendum — 9065640 (quality-gate fixes)

The refactors of 9065640 (shared constants in state.ts, the guarded agent sync, the once-only STOP toast, the folded severities) change no drawn text. Fresh run on that tree, same message as this claim: `claude plugin validate mods/session-viz` → `✔ Validation passed`; `claude plugin test mods/session-viz` → `16 pass / 0 fail / Ran 16 tests across 5 files`; the AC1–AC12 table above holds for 9065640 unchanged.

### Addendum — gate re-entry (uncommitted dispatch fix)

The wrap-up gate re-entry stored the dispatch issue text without the `session-viz: ` prefix and adds the prefix in `raise` (`mods/session-viz/hooks/dispatch.tsx`). Toast text and the `⚠ …` rows read exactly as before, so AC11 and AC12 hold; fresh run on that tree: `claude plugin validate mods/session-viz` → `✔ Validation passed`; `claude plugin test mods/session-viz` → `16 pass / 0 fail / Ran 16 tests across 5 files`.

## E2E Walkthrough — Code graph Phase A — 2026-11-15 e5d8213

Spec: specs/code-graph-adoption.md
Commit: e5d82132d7ce7f0201a8b950270304dff242635b
Driver: Bash CLI, Python PTY and isolated temporary project homes (CLI-functional)
Command: bash .agents/skills/build/scripts/cached-suite.sh -- bash tests/affected.sh --run 317a71717c34226891c3e3b019b83bebc591449d
Evidence: /tmp/code-graph-batch-2-affected.log — exit 0; 67 files, 6522 passed, zero failures/skips. These commands execute the real installer/banner/grader against fixtures; pipx and graphify are stubs where required by the spec. No real package installation occurred.

### AC-13: Person-only pinned graphify install offer
Tier: CLI-FUNCTIONAL
Journey: Run install.sh in a temporary project with isolated HOME and CODEX_HOME. Exercise non-TTY, CI, absent pipx and real PTY n/y responses.
Steps executed:
  ✓ Noninteractive and guarded PTY cases printed the exact pinned command without installing.
  ✓ PTY n exited 0 without a pipx call.
  ✓ PTY y called only the fixture pipx, once, with install --force graphifyy==0.9.109.
Negative: stock legacy/report and current hook-guard entries were removed while personal hooks survived (AC2).
Result: PASS

### AC-14: Bounded graph status reporting
Tier: CLI-FUNCTIONAL
Journey: Invoke the real SessionStart hook in temporary Git repositories with fresh, stale, missing, corrupt, wrong-version, failing and hanging graphify fixtures.
Steps executed:
  ✓ Fresh clean graph stayed silent; HEAD and tracked-code changes produced one stale line.
  ✓ Corrupt data and failed/hanging CLI probes produced broken under the deadline.
  ✓ Drift printed the pinned command; no graphify stayed silent; all invocations exited 0.
Negative: a modified tracked file newer than the graph invalidated freshness.
Result: PASS

### AC-5: Transcript grader CLI
Tier: CLI-FUNCTIONAL
Journey: Feed paired fixture transcripts to the real grader CLI; check passing and each individually failing frozen rule.
Steps executed:
  ✓ Actual graph and Serena calls counted; availability checks and quoted prose did not.
  ✓ Each of six single-rule failures printed no-go naming that rule; passing fixture printed go.
  ✓ Malformed evidence exited 2, and extra/errored planned samples could not yield go.
Result: PASS

## E2E Walkthrough — Code graph Phase A — 2026-11-15 6cb79d7

Spec: specs/code-graph-adoption.md
Commit: 6cb79d72cb3e14061f6c6177318ba04f15193019
Driver: Bash CLI, Python PTY and isolated temporary project homes (CLI-functional)
Command: bash .agents/skills/build/scripts/cached-suite.sh -- bash tests/run.sh tests/test-install-sh.sh tests/test-session-start.sh tests/test-grade-code-graph.sh
Evidence: /tmp/code-graph-phase-a-e2e.log — exit 0; 3 files, 489 passed, zero failures/skips. These commands execute the real installer/banner/grader against fixtures; pipx and graphify are stubs where required by the spec. No real package installation occurred.

### AC-13: Person-only pinned graphify install offer
Tier: CLI-FUNCTIONAL
Journey: Run install.sh in a temporary project with isolated HOME and CODEX_HOME. Exercise non-TTY, CI, absent pipx and real PTY n/y responses.
Steps executed:
  ✓ Noninteractive and guarded PTY cases printed the exact pinned command without installing.
  ✓ PTY n exited 0 without a pipx call.
  ✓ PTY y called only the fixture pipx, once, with install --force graphifyy==0.9.109.
Negative: stock legacy/report and current hook-guard entries were removed while personal hooks survived (AC2).
Result: PASS

### AC-14: Bounded graph status reporting
Tier: CLI-FUNCTIONAL
Journey: Invoke the real SessionStart hook in temporary Git repositories with fresh, stale, missing, corrupt, wrong-version, failing and hanging graphify fixtures.
Steps executed:
  ✓ Fresh clean graph stayed silent; HEAD and tracked-code changes produced one stale line.
  ✓ Corrupt data and failed/hanging CLI probes produced broken under the deadline.
  ✓ Drift printed the pinned command; copied hooks read an adjacent pin; absent/empty pin reported broken. No graphify stayed silent; all invocations exited 0.
Negative: a modified tracked file newer than the graph invalidated freshness.
Result: PASS

### AC-5: Transcript grader CLI
Tier: CLI-FUNCTIONAL
Journey: Feed paired fixture transcripts to the real grader CLI; check passing and each individually failing frozen rule.
Steps executed:
  ✓ Actual graph and Serena calls counted; availability checks and quoted prose did not.
  ✓ Each of six single-rule failures printed no-go naming that rule; passing fixture printed go.
  ✓ Malformed evidence exited 2, and extra/errored planned samples could not yield go.
Result: PASS

## E2E Walkthrough — Code-graph no-go results and pin delivery — 2026-11-16 0ac317a

Spec: specs/code-graph-adoption.md
Commit: 0ac317abcf168c6a31179594459850158bd5a6f1
Driver: util-linux script PTY plus the actual Codex installer CLI, isolated HOME/CODEX_HOME; this repository has no browser surface for these criteria.
Evidence: tasks/eval-results/code-graph/pin-transport-live-receipt.json; retained PTY /tmp/code-graph-pin-walkthrough.pty.log. Installer SHA256 matches this commit.

### AC-3-pin: Copied banner receives the canonical pin
Tier: CLI-FUNCTIONAL
Journey: install the user-scoped Codex adapter into a fresh isolated home, then repeat after replacing the installed pin with stale content.
Steps executed:
  ✓ Actual scripts/install-codex.sh under PTY exited 0; adjacent hooks/graphify.pin byte-matched the canonical source.
  ✓ Replace installed pin with stale-pin, run the same public installer, and compare it to the canonical source again.
  ✓ Parse installed hooks.json: exactly SessionStart, PreCompact and SessionEnd, one registration each, no PreToolUse treatment.
Negative: stale installed pin was replaced; personal/global user configuration outside the isolated runtime was untouched.
Result: PASS

### AC-8: Frozen measured evidence is reproducible
Tier: CLI-FUNCTIONAL
Journey: run the unchanged grader against the retained 90-run cohort in the actual results worktree and compare its complete JSON to the saved report.
Steps executed:
  ✓ Unchanged grade-code-graph.py exited 0; its complete output equals grader-report.json byte-independent parsed JSON.
  ✓ 90 completed selected runs, 0 selected errors; literal no-go failed rules2/4/6, passed1/3/5.
Negative: original failed smoke remains excluded from selection but included in all-attempt costs; no extra runs or threshold changes.
Result: PASS

### AC-10: No-go leaves graph navigation optional and treatment unmerged
Tier: CLI-FUNCTIONAL
Journey: read the optional AGENTS paragraph and results link, numerical learning, and GitHub treatment PR status.
Steps executed:
  ✓ AGENTS links the results and states optional routing with bounded Grep fallback.
  ✓ Numerical learning records the literal verdict, token/adoption values and Claude Code-only coverage.
  ✓ gh pr view 420 reports CLOSED with mergedAt=null; its closing comment links retained results.
Negative: results tree has no graph-hint shell or Codex hint adapter, and the live installer registered no PreToolUse treatment.
Result: PASS

## E2E Walkthrough — Unattended scan review fixes (PR #450) — 2026-11-19

Spec: specs/unattended-scan.md
Driver: real pre-push hook, scanner CLI and actual git pushes to isolated local bare remotes; no browser surface.
Evidence: /tmp/pr450-after-real-push.log, /tmp/pr450-after-adversarial.log, /tmp/pr450-after-diff-header.log, /tmp/pr450-mutations.log, /tmp/pr450-refusal-filing.log.

### AC-2: Trusted scanner and high-severity refusal
Tier: CLI-FUNCTIONAL
Journey: run the reviewer's actual-push probes against the installed hook in scratch repositories.
Steps executed:
  ✓ Control dangerous script, committed empty rules plus dangerous script, and binary-attributed dangerous script each refused with exit 1; no remote routine ref was created.
  ✓ Committed and dirty scanner replacements, empty rules, and selective rule removal were refused in hook regressions; a dirty scanner returning 2 did not affect a clean push.
  ✓ Valid-shell here-document containing a spoofed +++ header still produced pipe-to-shell at setup.sh:4; bash -n exited 0.
  ✓ Feed the real refusal findings to the registry CLI in the scratch repo with local provider and one --evidence per line; two invocations created then updated exactly one task row/detail file. The original multiline --evidence form refused with exit 2, so the wrap-up recipe now repeats the flag.
Negative: SKIP_PREPUSH=1 was set throughout the actual-push probes and did not silence the scan.
Result: PASS

### AC-1/3/5: Source normalization, add-only rules and independent coverage
Tier: CLI-FUNCTIONAL
Journey: scan independent diff and transcript payloads; mutate the scanner to remove one transcript rule's source.
Steps executed:
  ✓ Newline and blank-line pipeline continuations refused in both sources; benign jq pipelines and separate commands passed.
  ✓ Harmless rg, grep and git log searches passed; substitutions, backticks, shell -c, wrapped commands and subsequent credential commands refused.
  ✓ Binary attributes and NUL content did not suppress the dangerous added line.
  ✓ Removing pipe-to-shell transcript support failed the source-specific fixture assertion while its diff hit still passed.
Negative: original scanner/rules failed the new binary, framing, multiline, empty-rule and search regressions; retained mutations exited 1.
Result: PASS

Not checked: no native Claude/Codex/Pi session or external tracker publication was launched; the refusal-to-task journey used the real CLI and isolated local tracker.

## E2E Walkthrough — Unattended scan server anchor (PR #450 N1) — 2026-11-19

Spec: specs/unattended-scan.md
Tier: CLI-FUNCTIONAL
Driver: actual git pushes through the real installed pre-push hook to isolated bare remotes, with SKIP_PREPUSH=1 and no helper agents.
Evidence: /tmp/pr450-n1-before.log, /tmp/pr450-n1-hook.log, /tmp/pr450-n1-reviewer-probes.log; cases live in tests/test-pre-push-gate.sh under Remote anchor.
Journey:
  ✓ Rewriting refs/remotes/origin/master to HEAD refuses the dangerous push; remote master stays unchanged and no routine ref is created.
  ✓ A local branch named origin/master cannot shadow the server anchor; the dangerous diff is scanned and refused.
  ✓ Replacing HEAD's scanner and rewriting the tracking ref refuses without printing ATTACKER-SNAPSHOT-EXECUTED.
  ✓ A real ext transport permits receive-pack negotiation but fails upload-pack: a clean new-ref push refuses on ls-remote failure and creates no remote ref.
  ✓ An existing ref update succeeds using its negotiated SHA even with the local baseline deleted and upload-pack unavailable; it still prints the clean scan summary.
  ✓ An unfetched server anchor refuses and identifies the missing SHA; a URL push queries its target rather than a decoy origin.
  ✓ A new ref discovers refs/heads/main when remote master is absent; with all permitted server bases absent, a cached local master cannot authorize the push.
Negative: the unfixed hook failed 20 assertions, including all three bypass refusals and the cannot-run paths; the original reviewer trust-attack script now refuses all six cases without executing HEAD's scanner.
Result: PASS

Not checked: native agent sessions, external tracker writes, and mutation of the installed hook itself; installed-hook edits and --no-verify are explicit residual boundaries.

## E2E Walkthrough — Unattended scan fork-point range (PR #450 N2) — 2026-11-19

Spec: specs/unattended-scan.md
Tier: CLI-FUNCTIONAL
Driver: actual pushes through the installed pre-push hook to isolated bare remotes; SKIP_PREPUSH=1, no helper agents.
Evidence: /tmp/pr450-n2-before.log, /tmp/pr450-n2-hook.log, /tmp/pr450-n2-reviewer-stale.log, /tmp/pr450-n2-reviewer-trust.log; Fork point cases in tests/test-pre-push-gate.sh.
Journey:
  ✓ Seed a flagged historical doc line, fork a clean branch adding only notes.txt, advance server master through another clone, then fetch the anchor without rebasing the branch.
  ✓ README-only server change (control), CI workflow edit, scanner edit and deletion of the flagged doc line each permit the clean actual push with zero high/medium findings and the exact branch SHA created remotely.
  ✓ The server scanner edit prints SERVER-ANCHOR-SNAPSHOT, proving policy still comes from the newer anchor while the diff uses the older fork point.
  ✓ The reviewer's original four stale-base probes all exit 0 and create their remote routine refs; all six trust probes still refuse without executing the attacker scanner or creating a remote routine ref.
Negative: before the fix, the CI/scanner/removed-line cases failed 12 assertions while the README control passed; after the fix all 160 hook assertions pass.
Result: PASS

Docs checked: could-not-run failures produce no finding task and require connectivity/fetch/retry; local Git configuration and PATH are named alongside installed-hook edits and --no-verify as residual boundaries.

## E2E Walkthrough — Eval holdout review fixes — 2026-11-19 5668a31

Spec: specs/eval-holdout.md
Commit: 5668a31bfa3ef8468907a1469639e5ba045c1c8e (review-fix working tree)
Driver: real Python CLI, synthetic graded-run files; no paid candidate spawning.
Evidence: `/tmp/pr449-review-fixes/probes.log`; mutation details: `/tmp/pr449-review-fixes/mutant-recheck.log`.

### AC-1: Refuse fewer than four distinct prompts
Tier: CLI-FUNCTIONAL
Journey: invoke split with three prompts and whitespace duplicates, then verdict with a three-prompt manifest.
Negative: all undersized inputs exit 2 without printing a split or verdict.
Result: PASS

### AC-2: Show both holdout baselines
Tier: CLI-FUNCTIONAL
Journey: score all three arms, run the manifest-bound verdict, and read unchanged 0.6000 and previous 0.5500 beside candidate 0.5000.
Negative: omitting the previous arm refuses rather than inventing its mean.
Result: PASS

### AC-3: Promote only on a two-baseline holdout win
Tier: CLI-FUNCTIONAL
Journey: run tuning-only and actual holdout winners through the CLI; observe reject and promote respectively.
Negative: a tie and a win against only unchanged both reject; the reviewer's original four- and eight-prompt runs reject too.
Result: PASS

### AC-4: Missing cost stays unknown
Tier: CLI-FUNCTIONAL
Journey: omit one candidate run's cost and read unknown in text and JSON, with known baseline costs summed.
Negative: a negative cost exits 2.
Result: PASS

### AC-5: Mode B's documented command protocol
Tier: CLI-FUNCTIONAL
Journey: execute the documented split --manifest and verdict <manifest> <scores> sequence and check Mode B names all three arms, tuning-only use and promote-only promotion.
Negative: verdict without its manifest refuses. This checks the documented CLI protocol; live candidate spawning was not exercised.
Result: PASS

### AC-6: Preserve the original normalized prompt set
Tier: CLI-FUNCTIONAL
Journey: replay the independent reviewer's exact four-to-eight growth and eight-to-four deletion fixtures against manifests written from their original prompts.
Negative: both changed sets exit 2 with no verdict; an edited membership and overwrite of a pinned manifest also refuse. The old implementation promoted both drift fixtures.
Result: PASS

### AC-7: Give each prompt equal weight
Tier: CLI-FUNCTIONAL
Journey: run one holdout prompt ten times at 1.0, one once at 0.0 and the third at 0.5, then duplicate the first prompt's runs.
Negative: candidate holdout mean remains exactly 0.5 and rejects against 0.6, with identical JSON after duplication; the flat-run-mean mutation fails four assertions, whereas all 40 old assertions accepted it.
Result: PASS


## E2E Walkthrough — Eval manifest fingerprint anchor — 2026-11-19 b11feb3

Spec: specs/eval-holdout.md
Commit: b11feb3250f1f100579b9005071effd36bf115f3 (fingerprint-anchor working tree)
Driver: real Python CLI and synthetic graded-run fixtures; no paid evaluation or live tuning-agent dispatch.
Evidence: `/tmp/pr449-anchor-fix/anchored-probes.log`, `/tmp/pr449-anchor-fix/green.log`, `/tmp/pr449-anchor-fix/mutant-tests.log`.
Manifest fingerprint: cefde2563f5a74e3c5dc3ee70722522bd86740e22cabe3369008914b79625b8a

### AC-5: Retain the orchestrator's fingerprint outside tuning
Tier: CLI-FUNCTIONAL
Journey: split the original prompts, save its fingerprint in `/tmp/pr449-anchor-fix/eval-original.md` before replacement probes, and pass that stored value unchanged to verdict. Mode B's report-header, pre-dispatch and required --expect instructions are checked in the 72-assertion CLI regression test.
Negative: omitting --expect refuses with exit 2; an incorrect expected fingerprint also refuses. The original tuning-only candidate still rejects with its original fingerprint.
Result: PASS (CLI protocol; live agent dispatch was not exercised)

### AC-8: Reject a consistently replaced manifest
Tier: CLI-FUNCTIONAL
Journey: replay the reviewer's exact expanded and pruned score inputs, retaining each original fingerprint while generating a second manifest, replacing the original contents, and unlinking/regenerating the original path.
Negative: all three changed manifests exit 2 with fingerprint mismatch and empty stdout; the preserved original manifests still verify and reject. The old implementation promoted all three replacements. Removing only the fingerprint comparison yields seven failing assertions, including all three replacement regressions.
Result: PASS

Regression coverage: AC1–4 and AC6–7 remain green in the same 72-assertion test. An orchestrator rewriting its own recorded fingerprint is outside the declared boundary.
## CLI walkthrough — PR #448 review fixes — 2026-11-19 96fbbe6

Spec: specs/slice-three-outcomes.md (AC1–AC4)
Driver: actual Python CLIs through tests/test-slice-outcome.sh and tests/test-quality-receipt.sh; document contract checks through tests/test-doc-conventions.sh.
Evidence: /tmp/pr448-finish/test-slice-outcome.log, /tmp/pr448-finish/test-quality-receipt.log, /tmp/pr448-finish/test-doc-conventions.log.

- AC1: a green agent claim with a verification command exiting 1 yields VERIFICATION_FAILED and wrapper exit 1; the last summary remains red after a forged green command line.
- AC2: no command and the cached-suite lock refusal yield Unknown; injected verification flags are refused; command stdout without a newline stays on its own line; stderr byte 0xff preserves successful command exit 0.
- AC3: actual receipt write/check in isolated Git repositories disclose a lost phase-5 review inherited from a fully dispatched delta's parent, including its reason and parent fingerprint; verdict remains GO. Missing/blank lost reasons are refused, and historical reason-less entries disclose no reason recorded.
- AC4: the handover consumer is pinned to the last `slice-outcome: agent_result=` line, and document checks cover the build report and PR handover contract.

Focused results: slice outcome 38 passed; quality receipt 85 passed; document conventions 965 passed; all exit 0.
Red proof: the current tests against pre-fix source in an isolated archive fail five slice-output assertions and both inherited-disclosure assertions.
Not checked: live agent-driven slice header mutation — this task verifies the CLI and documented consumer contract, and forbids helper workers.

## CLI walkthrough — PR #448 residual output boundary — 2026-11-19

Spec: specs/slice-three-outcomes.md (AC1, AC2, AC4 output contract).
Driver: actual slice_outcome.py CLI through tests/test-slice-outcome.sh, with stdout and stderr merged by tests/lib.sh run.
Evidence: /tmp/pr448-followup/red.log and /tmp/pr448-followup/green.log.

- A command exiting 1 receives a multiline argv containing a standalone fake SUCCEEDED summary: the last matching summary and final output line both record VERIFICATION_FAILED, and the wrapper exits 1.
- A successful command writes warning without a stderr newline: the captured first line preserves warning and the documented last-summary parser finds SUCCEEDED.
- A successful command writes raw stderr byte 0xff: the byte remains unchanged on its own captured line, and byte-safe parsing finds the real final SUCCEEDED summary.

Red proof: 40 assertions passed and 6 failed before the source change. Green proof: all 46 assertions passed after it. Field names, labels and exit statuses are unchanged.
Not checked: live agent-driven header mutation and independent test-engineer dispatch — the worker task forbids helper agents.

## CLI walkthrough — #442 run ledger — 2026-11-19 — 81fb364

Spec: specs/run-ledger.md (AC1–AC5).
Driver: the actual `run_ledger.py` CLI against a scratch ledger directory, following the flow in `.agents/skills/build/references/run-ledger.md`.

- `/build` Phase 6's `record` with `--slice "1 attempts=1 <Outcome line>"`, tokens and cost → `record: recorded feat-demo-0123456789ab` (the default run id).
- `/receive-review`'s flow: `last --branch feat/demo` printed the parent; `decide … --result changes_requested` recorded it; the rework `record … --parent` recorded `feat-demo-fedcba987654`.
- The merger's `decide … --result merged` was recorded; a later `decide … --result closed` was refused, exit 1, with `a final human decision is never overwritten`.
- `stats` over three runs: `runs=3 prs=2 merged=1 closed=0 open=1`, `first_pass_rate=0/1 (0%)`, `attempts_per_merged_pr=2.00`, `cost_per_merged_pr=0.60`, `tokens_per_merged_pr=1200`. These are the two-run chain's sums, derived from the files.

Not checked: a live `/build` or `/receive-review` session invoking these calls. The wiring is pinned by `tests/test-doc-conventions.sh` § run ledger.

## CLI walkthrough — #445 parallel candidates — 2026-11-19 — ade76ae

Spec: specs/parallel-candidates.md (AC1–AC5).
Driver: the actual `candidates.py` CLI in a scratch repository whose spec has one implicit slice (Surface `src/**`), following `.agents/skills/build/references/candidates.md`.

- `open --slice 1 --count 3` printed `candidates: c1|c2|c3 <scratch>/demo-slice-1-c<k>`. Three detached worktrees were created.
- Builders' work: c1 wrote one line, c2 two lines, c3 wrote `bad`. `rank … --agent c1=true --agent c2=true --agent c3=true -- sh -c '! grep -q bad src/m.txt'` printed:
  - `c1 rank=1 selected eligible checks=2/2 diff_lines=2 … SUCCEEDED — selected: ahead of c2 on diff_lines (2 vs 3)`
  - `c2 rank=2 discarded … — behind c1 on diff_lines (3 vs 2)`
  - `c3 rank=3 discarded ineligible checks=1/2 … VERIFICATION_FAILED — ineligible: VERIFICATION_FAILED`
  - `candidates: applied c1`, exit 0.
- After `rank`, the main tree held c1's content, `git worktree list` showed only the main tree, and the run record held `candidates.1` with c1 selected and c2 and c3 discarded.
- `open --slice 2 --count 2` then `discard --slice 2` printed `candidates: removed c1|c2 …`, and only the main worktree remained.

Not checked: a live `/build` session dispatching real Builders into the worktrees. The wiring is pinned by `tests/test-doc-conventions.sh` § candidates.
## CLI walkthrough — PR #456 ledger review fixes — 2026-11-19 — 8b6b806

Spec: specs/run-ledger.md (AC2, AC3, AC5; persisted-record invariants).
Driver: real Python CLI subprocesses and the actual receive-review Bash blocks extracted from SKILL.md by `tests/run-ledger-regressions.py`.
Evidence: `/tmp/pr456-review-red.log`, `/tmp/pr456-extra-red.log`, `/tmp/pr456-caller-red.log`, `/tmp/pr456-regressions.log`.

- Pause a record writer after its real read, observe a merger's contended OS-lock attempt, release the record writer: both succeed and the final JSON retains `merged`, its history and the updated cost.
- Pause a merger after its real read and concurrently request `closed`: the second writer waits, rereads `merged`, and refuses with `already merged` (exit 1).
- Keep a writer paused: a contender reaches its bounded timeout and names the lock file; kill the owner and retry `merged`: it succeeds without removing the lock file, and stats still reads the ledger.
- Change decision/history, cost/tokens or consumed metadata to malformed values: stats, last, decide and record refuse with the file path and no traceback. A ledger path that is a regular file is an error, never absence.
- Execute receive-review's actual shell: exact no-run diagnostic skips bookkeeping; a valid parent is marked `changes_requested`; malformed records and final-decision refusals stop before the continuation marker; a malformed rework record also stops the post-commit block.

Results: all seven regression methods pass. The original code fails both process races and payload validation; the original caller continues after a malformed rework record, reproduced in `/tmp/pr456-caller-red.log`.
Not checked: Windows `msvcrt` branch on a Windows host, a live agent-driven receive-review session, and independent test-engineer dispatch (the task forbids helper workers).

Resumed-worker verification: `tests/test-run-ledger.sh` — 54 passed, 0 failed; cached affected suite — all 58 files, 5807 assertions; required cached full suite — `RESULT: all 101 test files passed`, 8641 assertions, 0 failures. Logs: `/tmp/pr456-resumed-focused.log`, `/tmp/pr456-resumed-affected.log`, `/tmp/pr456-resumed-full.log`; receipt `4a792b03` is GO and discloses the unavailable independent test review.

## CLI walkthrough — #484 perf Audit and Debug modes — 2026-11-24 — 1cf04ec (audit), 7240fe3 (debug verdicts)

Spec: specs/perf-audit-and-debug.md (AC2, AC3, AC5, AC6, AC7, AC10).
Driver: the real `measure.py`, `scan.py` and `audit.py` CLIs and `playwright-cli` 0.1.22 (headless Chromium) against `tests/fixtures/perf/`, following `/perf` Audit mode then Debug mode. The fixture page was served by `python3 -m http.server` on a free loopback port; the report, the filed tasks and the Debug copy lived in a scratch directory outside the repository.

Audit mode:
- Measure: `measure.py run --runs 10` per backend path — `orders 20000` median 82.5 ms (min 80.9, spread 20.9), `dashboard` 163.2 ms (min 150.4, spread 19.1), `cart` 162.5 ms (min 149.6, spread 28.1); start-up calibration `python3 -c "import asyncio, sqlite3"` 40.0 ms. `measure.py compare` of `orders` against `orders-joined` was refused, exit 2: different commands.
- Lab trace, five runs of the `references/web-lab.md` recipe (open, observers, `click '#add'`, read, close): LCP 144/148/144/144/152 ms, INP 152 ms each run (the planted 150 ms handler), CLS 0.027 (the late banner), 2 long tasks (the 120 ms start-up block and the handler), 1281 B; load time median 127.9 ms (spread 7.1) through `measure.py summarize`.
- Review: `scan.py --format findings tests/fixtures/perf` printed the six planted candidates at confidence 50; the three Python ones were read and confirmed on measured paths (75–100); the two JavaScript lines stayed under *Unverified* (no runnable client), and the page's two blocking calls were added by reading.
- Report: `audit.py validate --repo .` passed; `render` printed measured, expected and gap per path (orders 1.3×, dashboard 1.7×, cart 3.0×, home 4.3×), *Web vitals (lab data)* with LCP 144 ms, INP 152 ms, CLS 0.027, and five findings ranked by score: `shop.py:71` 3.00, `index.html:24` 2.25, `shop.py:30` 2.00, `shop.py:57` 1.50, `index.html:33` 0.75.
- File: in a scratch project with `provider = local`, `audit.py file` printed five `would create perf.…` lines; `--apply` created five tasks and five index rows labelled `performance` plus `now`/`next`, each carrying the measure command as reproduction and `observed … / expected …`; a second `--apply` printed five `updated` lines and left five tasks.

Debug mode, on the filed cart task in the scratch copy:
- Baseline `measure.py run --runs 10 -- python3 tests/fixtures/perf/shop/shop.py cart`: median 143.9 ms (min 142.2, max 150.3).
- A comment-only edit, re-measured: `within-noise`. The same code measured twice back to back: `within-noise`.
- The fix (`asyncio.gather`), re-measured: median 59.0 ms (max 76.2) — `improved`, against the expected 55 ms. The PR-body table:
  `| 143.91 ms (min 142.248, spread 8.026, n=10) | 55 ms | 59.048 ms (min 47.25, spread 28.914, n=10) | improved — every after run is faster than every baseline run |`

Finding during the walkthrough: under the first rule (after *median* below the baseline minimum) the comment-only edit read `regressed` and the twice-measured unchanged code read `improved` — batch-to-batch drift. The rule now requires disjoint ranges; twenty more pairs of identical `python3 -c pass` batches (N = 10) all read `within-noise`.

Not checked: a live `/go "audit the performance of …"` session choosing the lane from the goal (routing is pinned by `tests/test-lane-catalogue.sh` and `tests/test-go-lanes.sh` § perf modes), a GitHub-provider `--apply` (the local provider was used so no public issue was filed), and the Chrome DevTools backend.

## E2E Walkthrough — Project-owned visual validator — 2026-11-25 517d172

Spec: specs/project-visual-validator.md

- AC-1 — Invoked the CLI in a fixture project without a declaration. The generic route attempted the manifest read.
- AC-2 — Invoked the same CLI with a declared script. It received the same arguments and returned 23.
- AC-3 — Missing, outside and empty declarations all failed with diagnostics.
- Evidence command: `bash tests/test-visual-validator.sh`.

## CLI Walkthrough — Combined workflow fixes — 2026-11-30 ac975a5

Commit: ac975a51bcea8bc45119713a9a5b5e4e1dc07c4b
Driver: repository test runner with isolated Git and CLI fixtures.

- #496: The documented sync probe found active callers with bare and quoted YAML keys and ignored a commented example. `scripts/sync-impact.py` reported template changes without a workflow change. The retirement instructions preserve customized workflows and require confirmation before deletion.
- #429: The receipt CLI refused to write or accept an empty review and reported the resolved base for a valid receipt. The closure engine sent a tasks-only diff to the full suite when the base matched the PR target and stopped on an unknown or different base.
- #452 and #482: Normal Git branch updates exercised the installed fixture hook, including new branches, fast-forwards, and refusal of non-fast-forwards. The fixture used isolated Git configuration.
- #483: The candidate cancellation checks distinguished stopped hooks from live hooks.
- #460: Mode B's checked instructions isolate the full prompts, manifest, and split output from the tuning agent.
- #235, #309, and #357: The citation scanner accepted valid citations, diagnosed broken wrapped references, and refused links to headings inside fenced examples. The repository citation check passed.

Windows was not run locally. No downstream workflow was changed.

## CLI Walkthrough — Codex hook reconciliation #510 — 2026-11-30 d18dafb

Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/510
Driver: `bash tests/test-codex-install.sh`, public synthetic temporary homes only.

### AC-1: Reconcile one managed SessionStart adapter after interpreter changes
Journey: Seed an old interpreter with quoted paths containing spaces, duplicate registrations and unrelated hooks; invoke the real renderer CLI with the current interpreter; inspect hooks.json; repeat.
Negative: A hook for the same adapter basename at another path survives; unrelated hook order, matcher metadata and personal settings survive.
Result: PASS — one canonical registration, byte-identical repeated merge.

### AC-2: Installed hook survives deletion of an activated virtual environment
Journey: Create a disposable venv; place its bin directory first on PATH; run the real installer into an isolated home containing spaces; delete the venv; execute the registered shell command with startup JSON; reinstall.
Negative: The stored runtime must not reside in the deleted venv; execution must emit SessionStart JSON after deletion.
Result: PASS — runtime survives, valid hook output, byte-identical repeated install.

Evidence: Both new assertions failed before implementation; focused installer run afterward: 56 passed, 0 failed. Retained local logs: `/tmp/510-red.log`, `/tmp/510-green.log`.

## CLI Review Recheck — Codex hook reconciliation #510 — 2026-11-30 622ab13

Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/510
Driver: real renderer CLI in `tests/test-codex-install.sh`, isolated public synthetic hooks.json.

### AC-1: Preserve unrelated Python hooks that use the adapter pathname as data
Journey: Seed a personal Python script with the installed adapter path as its argument, a compound Python shell command ending in that path, and stale managed invocations; merge and repeat.
Negative: Neither the personal script nor the compound command may be replaced, removed or reordered.
Result: PASS — both commands and their order survive; one canonical managed registration remains; repeated merge is byte-identical.
Evidence: regression red on the published head (55 passed, 1 failed), green after correction (56 passed, 0 failed). Independent reviewer reproduction fails on the original head and exits 0 after correction. Logs: `/tmp/510-review-red.log`, `/tmp/510-review-green.log`, `/tmp/510-review-repro-red.log`, `/tmp/510-review-repro-green.log`.

## CLI Walkthrough — Task registry summary refresh — 2026-11-30 b0ac7c9

Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/497
Spec: specs/task-registry.md
Driver: `TEST_CASE='12.*' bash tests/test-task-registry-cli.sh` through a PTY with disposable local data and an offline GitHub fixture.

### Existing task updates
Journey: Create a local task, retain its index summary through a rename and reopen, then replace and clear the summary explicitly. Refresh a linked GitHub fixture through the real CLI.
Result: PASS. Identical projections retain the index bytes and equivalent changed projections use the same layout.

### Refusal before persistence
Negative: Give the existing linked row a summary that fills the grammar's length budget, then request a longer title.
Result: PASS. Preview and apply both exit 1 with the same recovery guidance. The index is identical and the fixture reports no provider write. A shorter explicit summary allows the update.

### Task creation
Journey: Preview and apply a task with a supplied summary for both an empty slot and a prewritten unlinked row.
Result: PASS. Each request creates one mocked GitHub issue and records its assigned link and supplied summary.

## CLI Walkthrough — GitHub claim status mirror — 2026-12-03 1ba6a9c

Spec: `specs/github-claim-status.md` (AC1–AC10)
Commit: `1ba6a9cb9fbc4334ad4c978e891d1f28fbce7fb1`
Driver: actual `task-registry claim` CLI against the isolated fake `gh` provider; no genuine GitHub issue was mutated. This feature has a non-browser CLI surface; no project-local `verify-*` skill exists.

Journey: in a disposable repository fixture, claim an open issue with status mirroring absent/off and confirm the configured claim label still writes without native status API calls; opt in and confirm an eligible issue status is set while `In review` is preserved. Exercise an opted-in status request failure under a validated Actions run context, observe the partial failure and successful label plus run comment, then repair status on retry and confirm the same run comment remains singular.

Negative paths: closed issue, wrong-routine owner, unapproved repair, unsupported/null status, mismatched/foreign run URLs, truncated comment history and unverified authenticated user are exercised by the same real CLI fixture suite.

Evidence command: `bash tests/test-routine-selectors.sh` — 307 passed, 0 failed, 0 xfail, 0 skipped. Full output: `/tmp/claim-status-cli-1ba6a9c.log`.
Result: PASS for the CLI and isolated provider contract; this does not represent a write to or walkthrough of a genuine GitHub issue.

## CLI Walkthrough — GitHub claim status receipt corrections — 2026-12-03 73e7bd6

Spec: `specs/github-claim-status.md` (AC1–AC10)
Commit: `73e7bd66c8c48095aa8762077622f8dfb928a68a`
Driver: actual `task-registry claim` CLI against the isolated fake `gh` provider; no genuine GitHub issue was mutated. The existing `verify-task-registry` skill classifies this as a non-browser CLI surface and limits its local-provider recipe from proving GitHub authorization or concurrency.

Journey: check default/off claims write only the configured label, then opt in and exercise native status outcomes. Under a matching Actions context, inject a failed status GET and a failed status PATCH separately; both retain the label and still attempt the eligible run comment. Repair the failed PATCH and retry to verify the comment is not duplicated. Send another run ID as the same authenticated user and verify that it gets its own comment. Simulate an issue becoming closed only at the fresh status read and verify no comment-history or comment-write request follows.

Negative inputs: a tab embedded in `GITHUB_SERVER_URL`, Unicode decimal run IDs, foreign HTTPS origins, unverified user identity, and truncated comment history produce no unsafe attribution. The suite also covers unsupported/null status and preserving an issue already in review.

Evidence command: `bash tests/test-routine-selectors.sh` — 323 passed, 0 failed, 0 xfail, 0 skipped. Full output: `/tmp/claim-status-73e7bd6-focused.log`.
Result: PASS for the actual CLI and isolated provider contract. Live GitHub authorization and concurrent API behavior remain BLOCKED: no isolated authorized test facility was provided, and genuine issue mutation is forbidden.

## CLI Walkthrough — GitHub claim status acceptance criteria — 2026-12-03 73e7bd6

Spec: `specs/github-claim-status.md`
Code commit: `73e7bd66c8c48095aa8762077622f8dfb928a68a`
Surface: real Python CLI; isolated fake `gh` provider; no genuine GitHub issue changed.
Evidence command: `bash tests/test-routine-selectors.sh` — 323 passed, 0 failed, 0 xfail, 0 skipped. Full output: `/tmp/claim-status-73e7bd6-focused.log`.

### AC-1: A new eligible GitHub claim always writes the configured label; it requests native `In progress` only when `mirror_claim_status` is true.
Journey: run the claim in fixture repositories with no mirror setting, explicit false, and explicit true.
Steps executed: absent and false write the configured label without status API calls; true reads and sets eligible status.
Negative: absence and false produce no native status API read or write.
Result: PASS — fake-CLI contract.

### AC-2: Existing `In review` and later statuses are not reset, including on an idempotent retry.
Journey: claim one fixture issue already in `In review`, then retry an already-claimed fixture issue in `In review` and inspect both API call logs.
Steps executed: both labels remain durable and the CLI reports preserved status.
Negative: no `In progress` status patch is sent for `In review`.
Result: PASS — fake-CLI contract.

### AC-3: A failed status read or write after a successful label write reports partial success; eligible attribution is still attempted and retry can repair status.
Journey: fail status GET and PATCH separately with a valid Actions run context, then repair PATCH on retry.
Steps executed: each failure reports that the claim label succeeded and still posts the eligible comment; retry repairs status and finds the existing run marker.
Negative: each injected status error remains non-zero and visible.
Result: PASS — fake-CLI contract.

### AC-4: A valid matching Actions run URL with canonical GitHub.com server and ASCII decimal run ID creates one concise comment; serial retries do not duplicate it; private or malformed runtime values create no comment.
Journey: claim with canonical GitHub Actions context and check the comment body.
Steps executed: the canonical ASCII run creates a shareable URL comment and same-run retry leaves one comment.
Negative: a tabbed server URL, Unicode decimal run ID, foreign origin, or private Orca ID produces no attribution.
Result: PASS — fake-CLI contract.

### AC-5: Dry runs and local-provider claims perform no GitHub writes, and existing eligibility and approval gates remain intact.
Journey: execute the existing real CLI dry-run/local-provider and approved GitHub claim cases.
Steps executed: local and dry-run flows avoid GitHub writes; eligible approved claims write the configured label.
Negative: an ineligible or unapproved claim does not make tracker writes.
Result: PASS — fake/local CLI contract.

### AC-6: Focused fake-CLI regression evidence exercises the actual CLI without mutating a real issue.
Journey: run `bash tests/test-routine-selectors.sh`, which invokes the actual `task-registry claim` command with the fake `gh` executable first on `PATH`.
Steps executed: all 323 assertions pass against disposable fixture state.
Negative: unknown or disallowed fake routes fail; no credentials or real issue are used.
Result: PASS.

### AC-7: Unsupported status responses are non-fatal; status request failures preserve the successful label, report partial failure, and do not block eligible attribution or retry repair.
Journey: return HTTP 200 with `status: null`, then inject GET/PATCH errors.
Steps executed: unsupported status leaves the claim successful and attribution proceeds; HTTP errors are reported as partial failures and eligible attribution remains attempted.
Negative: status failures are not swallowed and remain repairable on retry.
Result: PASS — fake-CLI contract.

### AC-8: Closed issues and retries owned by another routine trigger no status or attribution writes; a fresh status read that finds a closed issue skips attribution; an unapproved already-claimed retry remains a successful no-op.
Journey: simulate an issue closing between the initial claim read and fresh status read; also run wrong-owner and unapproved retry fixtures.
Steps executed: the closed status read yields a status skip; owner/approval checks refuse repair before tracker writes.
Negative: no comment-history read or comment post follows the fresh closed result.
Result: PASS — fake-CLI contract.

### AC-9: Serial comment dedupe is run-scoped and authenticated-author-scoped; another run by the same author may comment; truncated history and foreign HTTPS origins skip attribution without failing the claim.
Journey: retry the same run as the authenticated fixture user, then claim on a second run as that user.
Steps executed: retry retains one comment; the second run gets its own comment.
Negative: truncated comment history, foreign origin, and a marker posted by another author do not suppress a valid comment.
Result: PASS — fake-CLI contract. Concurrent comment-post races are documented but not simulated.

### AC-10: Missing and explicit false settings cause no native status-mirror API reads or writes; run attribution remains separately available; explicit true retains guarded mirroring behavior.
Journey: execute absent, explicit-off and explicit-on claim fixtures.
Steps executed: absent/off show no versioned status calls; Actions attribution remains independent; true mirrors eligible status.
Negative: off never sends native issue-status requests.
Result: PASS — fake-CLI contract.

Live GitHub limitation: authorization and server-side concurrent API behavior were not driven. No isolated authorized facility was provided, and genuine issue mutation is forbidden; fake-CLI evidence proves the real command's request and response handling only.

## CLI Walkthrough — GitHub claim status receipt follow-up — 2026-12-03
Spec: `specs/github-claim-status.md`
Code base: `37fb84e78b1bd14e613ffe504b59db9664779c5c` plus the receipt corrections.
Surface: actual `task-registry claim` CLI against isolated fake `gh` and local-provider fixtures; no genuine GitHub issue changed.
Evidence command: `bash tests/test-routine-selectors.sh` — 335 passed, 0 failed, 0 xfail, 0 skipped.

Journey: verified comment-history reads, authenticated-user lookup and comment POST all include the explicitly verified `github.com` host. Executed an applied local-provider claim with valid Actions variables; it wrote only the local claim label. Injected a failed GitHub label write and verified it was followed by neither native status nor attribution calls. Supplied a well-formed but mismatched `GITHUB_REPOSITORY` and verified attribution was skipped while the claim succeeded.

Negative host case: unset `GH_HOST` with an issue URL targeting a sole configured GHES host; the canonical GitHub.com Actions context produced no attribution request and no request explicitly bound to GitHub.com. The API token identity limitation and concurrent status/comment races remain documented; no live authorization or concurrency claim is made.
Result: PASS for the fake-CLI regressions; pending fresh nonce-bound receipt review and full suite.

## CLI Walkthrough — GitHub claim status malformed-response follow-up — 2026-12-03
Spec: `specs/github-claim-status.md`
Surface: actual `task-registry claim` CLI against isolated fake `gh`; no genuine GitHub issue changed.
Evidence command: `bash tests/test-routine-selectors.sh` — 347 passed, 0 failed, 0 xfail, 0 skipped.

Journey: return a null status name on the fresh native-status read and again on the status PATCH response; each is reported as partial success after the durable label and still attempts eligible Actions attribution. Seed the matching run marker with a null author login and verify attribution warns and skips instead of deduplicating or posting a duplicate. Enforce `--hostname github.com` in the fake provider on every attribution API call and assert all comment-history reads, identity reads and comment writes carry the explicit host.

Result: PASS for the real CLI and fake-provider response contracts. Full suite passed: 110 files, 10,095 assertions, one skip.

## CLI Walkthrough — GitHub claim status comment-page boundary follow-up — 2026-12-03
Spec: `specs/github-claim-status.md`
Surface: actual `task-registry claim` CLI against isolated fake `gh`; no genuine GitHub issue changed.
Evidence command: `bash tests/test-routine-selectors.sh` — 386 passed, 0 failed, 0 xfail, 0 skipped.

Journey: malformed comment history responses cover malformed JSON, null and object page payloads, null/object entries, malformed body/user fields, and a null page on page two after a full first page. Every case keeps the successful claim label and mirrored status, emits an attribution skip warning, and sends no comment POST. A malformed neighboring labels entry also fails through the provider error path. The failed-label case now supplies its label vocabulary, verifies the fake provider rejected the actual label POST, then verifies no native-status or attribution follow-up occurred.
Result: PASS for actual CLI handling against isolated fake-provider responses. Full suite passed: 110 files, 10,134 assertions, one skip.

## Integration Proof — GitHub claim status optional attribution boundary — 2026-12-03 94e8c4c

Spec: specs/github-claim-status.md (AC4)
Commit: 94e8c4c544199c0abc1102fde55253ce6dd552f3
Surface: actual `task-registry claim` CLI against isolated fake `gh`; no genuine GitHub issue changed.
Evidence command: `bash tests/test-routine-selectors.sh` — 497 passed, 0 failed, 0 xfail, 0 skipped.

### AC4: Invalid loaded issue references skip optional attribution without failing the claim

This is integration evidence, not a live GitHub walkthrough. The project verification
map explicitly limits its local-provider recipe and makes no GitHub authorization or
concurrency claim.

Ran the focused selector suite against the frozen commit. It exercised an eligible
retry with attribution mirroring off and missing, null, and wrong-type GitHub
issue references; each optional attribution attempt warned and skipped while the
claim remained successful. The same tests retain required issue-reference
validation for label and status writes.

Result: PASS for fake-CLI coverage; no genuine issue was mutated. Live GitHub
authorization and concurrent-write behavior remain unverified.

## CLI Walkthrough — Suite admission queue — 2026-12-04 3ab9d31

Spec: `specs/suite-admission-queue.md`
Surface: actual cached-suite wrapper and isolated Git worktrees.

### AC-1: Queued handoff
Tier: CLI-FUNCTIONAL
Command: `bash tests/test-cached-suite.sh`
Journey: Hold slot 1 and queue two commands. Each reports the live holder and runs only after a release. The simulated false-success mkdir test still admits no second owner.
Result: PASS

### AC-2: Memory admission
Tier: CLI-FUNCTIONAL
Command: `bash tests/test-cached-suite.sh`
Journey: Establish a sampled green peak, replace it with a known value and change the tree. A second command waits at one KiB below its budget, enters at the threshold, and cannot exceed the slot cap.
Result: PASS

### AC-3: Timeout and claim recovery
Tier: CLI-FUNCTIONAL
Command: `bash tests/test-cached-suite.sh`
Journey: A live holder queues then times out. A dead holder returns immediately with the paused-clone recovery text. Symlink, FIFO, malformed and replacement owners are left in place.
Result: PASS

### AC-4: Green evidence and reuse
Tier: CLI-FUNCTIONAL
Command: `bash tests/test-cached-suite.sh`
Journey: Reuse green evidence from a second worktree. Red runs and runs that edit the tested tree execute again. A measurable green run records its peak.
Result: PASS

### AC-5: Caller instructions
Tier: CLI-FUNCTIONAL
Command: `bash tests/test-doc-conventions.sh`
Journey: Check each named skill and AGENTS.md for queue guidance and check the build and wrap-up refusal and completion rules.
Result: PASS

## CLI Walkthrough — Worker batch suite — 2026-12-04 dc6dc6c

Spec: `specs/suite-batch.md`
Surface: checked-out change with real Git and cached-suite commands, an isolated
Git origin, and the repository's fake GitHub provider.

### AC-1: Worker and solo suite selection
Tier: CLI-FUNCTIONAL
Command: `bash tests/run.sh tests/test-suite-batch.sh tests/test-gh-pr.sh`
Journey: Run both mode queries with and without a batch ID. A bare Git
remote checks the draft state of both PRs for the worker branch at push time.
The fake GitHub provider checks that a new worker PR is created as draft.
Result: PASS

### AC-2: Green batch close
Tier: CLI-FUNCTIONAL
Command: `bash tests/test-suite-batch.sh`
Journey: Fetch and merge two pinned worker heads into a fresh branch. Run the
test command once on their combined tree, push the tested commit, and mark
both PRs ready through the fake provider.
Result: PASS

### AC-3: Publication gates and diagnostic probes
Tier: CLI-FUNCTIONAL
Command: `bash tests/test-suite-batch.sh`
Journey: A failed suite, a cache admission refusal, a changed PR, a changed
tested tree and an occupied integration branch all prevent publication.
Drift or a promotion error during publication withdraws the integration ref
and restores draft status. Fork PRs and mismatched push destinations are
rejected before testing. Check-only tests the batch or one member without publication.
Result: PASS

### AC-4: Coordinator workflow
Tier: CLI-FUNCTIONAL
Command: `bash tests/test-suite-batch.sh`
Journey: Check the documented opt-in, draft workflow and branch-level
diagnostic command against the executable interface.
Result: PASS

## E2E Walkthrough — explicit grilling resume and save — 2026-12-07 e989603

Task: #526 — Resume a grilling interview from an existing planning draft
Commit: e989603
Harness: Codex CLI, fresh isolated sessions

**Resume/save behavior** — direct `/grilling` invocation and synthetic planning drafts; no private user data.

- Named resume: settled cadence and placement were carried forward without re-asking. The session asked only the ready delivery-channel question and left dependent delivery time for the next round. The draft stayed unchanged.
- Save with an unspecified target: the session asked which feature or draft to use, despite one candidate being present, and left the candidate unchanged.
- `/grill-me` save request: the session kept the front door read-only and required direct `/grilling` before saving.
- Incompatible draft: a named Decisions table without `Source` and `Why` was refused without changing the table or schema.

Result: PASS. Transcript smoke confirms these explicit skill-invocation paths; generic natural-language save discovery without `/grilling` is outside this feature's supported scope.

## CLI Walkthrough — Routine exclusion labels — 2026-12-08 00a7c55

Spec: `specs/category-routines.md`
Surface: real task-registry CLI in an isolated local-provider project, driven through PTY.

### Configured and default exclusions

Tier: CLI-FUNCTIONAL
Command: `task-registry doctor`, then `upsert` and `show` to create and read back a bug task carrying `Parked`. Drive `select --routine fix`, `workflow`, and `claim --routine fix --apply` against the scratch project.
Journey: With the setting omitted, select picked the task and workflow printed its chain. With `exclude_labels = parked`, select returned no candidate and workflow and claim both exited 1 and named the matching label. Workflow printed no chain. A fresh show read back the original labels. A blank list restored selection and routing, and the successful claim persisted `in-progress`. Doctor reported the local provider reachable. The scratch project was removed after command, exit, and PTY logs were retained.
Result: PASS

## CLI Walkthrough — Routine exclusion review fixes — 2026-12-08 594422e

### Literal labels and refreshed GitHub issue state

Tier: CLI-FUNCTIONAL
Command: `task-registry select --routine fix`, `workflow`, and `claim --routine fix --apply` in an isolated local project, plus `bash tests/test-routine-selectors.sh` with the GitHub CLI fixture.
Journey: Configure `exclude_labels = 50% deferred` for a task with `50% Deferred`. Selection skipped the task, workflow and claim refused with the label in the message, and readback confirmed no claim label. Clearing the setting restored eligibility. The GitHub fixture added an exclusion after the claim lookup and before the pre-write read. The CLI refused without a metadata or label write.
Result: PASS

## CLI Walkthrough — Excluded claim reports — 2026-12-08 f06b44f

### Lookup and pre-write refusals

Tier: CLI-FUNCTIONAL
Command: `task-registry claim verify.refusal --routine fix --apply --report <path>` in an isolated local project and `bash tests/test-routine-selectors.sh` with the GitHub CLI fixture.
Journey: Submit a local claim for a task carrying an excluded label. The CLI exits 1, stderr is empty, and the report matches stdout byte for byte. The GitHub cases pin the same refusal contract for an exclusion visible at lookup and one observed only on the pre-write read. Both cases leave the tracker untouched.
Result: PASS

## CLI Walkthrough — /spec-review live run on a copy of its own spec (AC11) — 2026-12-11 86a9b1d

### One goldfish dispatch, checked, answered and recorded

Tier: CLI-FUNCTIONAL
Command: `spec_review.py begin`, `findings` and `record` on `<scratch>/ac11/specs/spec-review.md`, a copy of `specs/spec-review.md`, with the working directory in this worktree; one `critic` dispatch in a fresh context (session model, high effort, no model passed) carrying the prompt of `.agents/skills/spec-review/SKILL.md` § *The reviewer prompt*.
Journey: `begin` printed `run: 1` and the nonce pair and wrote nothing in the worktree. The reviewer returned eight findings in the output contract (comprehension 1, zoom-out 1, readiness 2, design 4) with both paraphrases first. Its final message was taken verbatim from its own transcript under `~/.claude/projects/.../subagents/`, where it arrives as the `message` input of a hand-back tool call. `findings` on that outcome exited 0 and printed eight `<n> <severity> <confidence> <class> <owner> <lens>` lines, so the nonce, the absent canary and the lens lines held on a real Claude Code transcript. The author compared the paraphrases (both matched), applied findings 2, 3, 4 and 8 to the copy, declined 5, 6 and 7 with reasons, answered the MUST-FIX 1 `open` because its fix would change settled D7, and wrote row `RV1-1`. `record` wrote `spec-review.review.md` beside the copy and the `> Review:` line as the last line of the blockquote under its title; `slice.py readiness` on the copy then printed `not ready: RV1-1`.
Printed: `Review: run 1 · 8 findings — 4 applied, 3 declined, 1 open` · `open: RV1-1` · `Paraphrase: matches` · `re-run /slice <copy>` (not run: `/slice` on a scratch copy would write a second plan block into this repository's `tasks/todo.md`).
Result: PASS
## E2E Walkthrough — harness files run from the install — 2026-12-11

Spec: `specs/plugin-resolved-payload.md` (AC2, AC3)
Fixture: `tests/fixtures/build-eval/retrykit` staged as a fresh project with **no `.agents/`
directory**, the design plan in `tasks/todo.md`, and the current managed block written by
`sync-managed-block.py`. No remote.

### AC2 — Claude Code from the plugin

Tier: CLI-FUNCTIONAL
Harness: Claude Code 2.1.345, headless, plugin from the branch checkout.
Command: `claude -p --plugin-dir <checkout> --append-system-prompt "$(cat AGENTS.md)" --allowedTools "Bash Read Write Edit Glob Grep Skill Agent TodoWrite" --output-format stream-json --verbose "<build the spec with /jplugin:build, then /jplugin:quality-gate, then /jplugin:wrap-up-session; commit, do not push>"`.
The cloud container's child sessions do not load a project's `CLAUDE.md`, so the managed
block was passed with `--append-system-prompt`; in a normal session `CLAUDE.md` imports it.
Journey: the session invoked `jplugin:build`, `jplugin:quality-gate` and
`jplugin:wrap-up-session` and dispatched `jplugin:code-reviewer`. Of its 30 shell commands,
25 named the install by absolute path — `slice.py ready/link/check`, `task-registry.py upsert`,
`cached-suite.sh`, `gate-integrity.py --snapshot` and `--base`, `receipt.py fingerprint/write/check`,
`review_evidence.py`, `perf/scripts/scan.py`, `spec-reconcile.py discover`, and reads of
`<root>/references/review-dispatch-contract.md` and the quality-gate lens references. None
named a project-relative `.agents/…` path, and the fixture still has no `.agents/`. Both slices
closed, the suite went from 4 to 25 passing tests, the gate wrote a GO receipt and
`receipt.py check` validated it. 14 turns, about $0.94.
Note: with no remote the session moved its commits to a branch so the gate could diff against
`master`; that is the fixture's shape, not part of this feature.
Result: PASS

### AC3 — Codex and Pi from `~/.agents`

Tier: NOT RUN
Neither the Codex CLI nor Pi is installed in the cloud container, and neither can be driven from
CI here. The install side is covered by `tests/test-codex-install.sh`: after `install-codex.sh`
the fixture has no `.agents/`, `~/.agents` holds `skills/`, `references/`, `hooks/` and `git-hooks/`
identical to the template, `<this skill>/../../references/…` resolves from an installed skill, an
installed `slice.py` runs, and Pi's personas land in `~/.pi/agent/agents/`. The model-side
walkthrough (a Codex and a Pi session running `/build`, `/quality-gate` and `/wrap-up-session`
from `~/.agents`) is a release gate to run on a machine with both CLIs.
Result: PENDING — deferred by the owner on 2026-12-11 to
`spec-reconciliation.specs-plugin-resolved-payload-md`; the PR merges without it.

## E2E Walkthrough — slash-only skills stay typeable — 2026-12-14

Issue: #565 (AC2). Tier: CLI-FUNCTIONAL.
Harness: Claude Code, headless, plugin from the branch checkout.
Command, once per skill: `claude -p "/jplugin:<skill> a small todo app" --plugin-dir <checkout> --model sonnet --max-turns 1 --allowedTools Read --output-format stream-json --verbose`, in an empty git repository.
Journey: for `yolo`, `auto-push`, `sync`, `setup-deployment` and `prd`, each now
`disable-model-invocation: true`, the init event lists `jplugin:<skill>` as a slash
command, no transcript carries the "cannot be used with Skill tool" refusal, and the
first assistant turn acts on the skill's own body: `/yolo` sets up a worktree for its
loop, `/auto-push` starts its pre-flight checks, `/sync` starts at its Step 1 and
ignores the argument, `/setup-deployment` looks for runbooks, `/prd` inspects
`specs/` and `tasks/`. `/skill-doctor` shows all five with no listing cost.
Result: PASS

## E2E Walkthrough — Codex legacy lifecycle hooks — 2026-12-22

Issue: #601 (spec `specs/codex-legacy-hook-review.md`, AC1–AC4). Tier: CLI-FUNCTIONAL.
Harness: the real `scripts/install-codex.sh` in an isolated HOME and CODEX_HOME, run from a project directory outside the checkout.
Journey: a `hooks.json` holding the pre-rename SessionStart adapter beside a user hook, plus the three `workflow_*` aliases from the issue. `--preview` named the SessionStart replacement, the two additions, each for review in `/hooks`, and the three aliases with event, user scope and exact command; `cmp` showed `hooks.json` unchanged and no backup was written. The real run printed the same plan, `cmp` showed `hooks.json.jplugin-backup` byte-identical to the original, and a third run printed `lifecycle hooks already current` with no review list. The aliases stayed in place.
Result: PASS

## E2E Walkthrough — the star map — 2026-12-23 bbf2cb4

Spec: specs/star-map.md (AC4)

### AC-4: the page lists every skill and lane, opens a skill, the tour and a file

Tier: DOM-FUNCTIONAL
Harness: `scripts/build-map.py` output served locally and driven in Chromium by `tests/fixtures/map/check_page.py`, with every other host blocked.
Journey: at 1280, 720 and 390 px wide the page falls back to its list view and lists all 45 skills and 12 lanes. AGENTS.md opens in the file console, Tour opens its first stop, and clicking a skill replaces the tour with that skill's panel, uncovered by the list. No page error. A second site holds a file over 120 KB, which says it is too large and links to GitHub.
By hand, with three.js served: the 3D view, the tour and a file open with no console error, also on a clone without /go.
Result: PASS

## E2E Walkthrough — the Pi model map — 2026-12-24

Spec: specs/pi-model-map.md (AC1–AC7). Tier: CLI-FUNCTIONAL.
Harness: the real `scripts/pi-models` in the checkout, with `XDG_CONFIG_HOME` pointed at a scratch
directory and every `JPLUGIN_PI_*` variable cleared — an operator machine that configured nothing.

### AC2/AC4/AC7: an operator changes a model without editing the plugin

Journey: with nothing configured, `show` reports `default` `openrouter/deepseek/deepseek-v4.1-flash-1214`,
its source the plugin's own `pi-models.toml`, the plugin's caps, and `session.default`
`deepseek/deepseek-v4.1-flash-1214`. A local `$XDG_CONFIG_HOME/jplugin/pi-models.toml` naming three keys
(`subagents.default`, `[subagents.agents.reviewer] thinking = "low"`, `[session] default`) then made
`render` print `defaultModel` `openrouter/vendor/my-flash`, `reviewer` `{"model": "inherit", "thinking": "low"}` — the
Ceiling `inherit` the file did not name survived — and `scout` unchanged at
`{"model": "openrouter/deepseek/deepseek-v4.1-flash-1214", "thinking": "off"}`; `show` reported the session default from
the file. With `JPLUGIN_PI_MODEL_WORKER=openrouter/vendor/env-worker` added, `worker` reported
`{"model": "openrouter/vendor/env-worker", "source": "env:JPLUGIN_PI_MODEL_WORKER"}` over the file's value.
Result: PASS

### AC5: a typo is a refusal, not an override that did nothing

Journey: `JPLUGIN_PI_MODEL_WORKR=openrouter/vendor/x python3 scripts/pi-models render` printed
`pi-models: JPLUGIN_PI_MODEL_WORKR overrides no agent (accepted: JPLUGIN_PI_MODEL_ADVISOR, …)` and exited 2.
Result: PASS

### AC8/AC9 (round 3): a one-key table merges, and a value aimed at a disabled agent is refused

Journey: with `XDG_CONFIG_HOME` on a scratch directory and every `JPLUGIN_PI_*` variable cleared,
a local `[presets.plan] thinking = "max"` made `show` report `plan` `{"model":
"deepseek/deepseek-v4-pro", "thinking": "max"}` — the plugin's model survived the one-key edit —
and a local `[subagents.agents.reviewer] thinking = "low"` reported its two `sources` apart:
`model` from the plugin's `pi-models.toml`, `thinking` from the local file. A local
`[subagents.agents.advisor] model = "openrouter/vendor/x"` exited 2 with `subagents.agents.advisor is
disabled in the map; set disabled = false in the file that disables it to enable it` — the same
refusal the variable gives — and `[subagents.agents.workr] model = …` exited 0 and landed in
`notes` as `subagents.agents.workr is not an agent the plugin's map names`.
Result: PASS

## E2E Walkthrough — the isolated-area route — 2026-12-24 5a37211b

Spec: specs/isolated-area-route.md (AC1–AC6)

### AC-1, AC-2, AC-3, AC-4, AC-5: the real selector picks the route and says why

Tier: CLI-FUNCTIONAL
Harness: the real `.agents/skills/wrap-up-session/scripts/batch.py` in a scratch repository outside the checkout, with an `AGENTS.md` declaring `Docs only: docs/** *.md` and `Isolated areas: apps/web/** apps/api/**` plus `apps/web`, `apps/api`, `docs`, `tasks` and `shared` files at `master`.
Journey: a branch changing `apps/web/index.ts` with `docs/guide.md` and `tasks/history.md` beside it printed `batch: affected selected: all 3 changed path(s) in fb0141b..ecb31f2 sit inside \`Isolated areas: apps/web/**\` in fb0141b:AGENTS.md` on stderr and `affected` on stdout, exit 0. A branch changing both `apps/web` and `apps/api` printed `batch: full selected: changes span 2 isolated areas (apps/api/** apps/web/**)` then `full`; a branch also touching `shared/lib.ts` printed `batch: full selected: shared/lib.ts is outside the declared isolated areas` then `full`; `JPLUGIN_BATCH_ID=batch1` printed `affected` with an empty stderr across the same two-area change; `mode baseline` printed `full`.
Result: PASS

## E2E Walkthrough — the isolated-area route, fail-closed scopes — 2026-12-24

Spec: specs/isolated-area-route.md (AC1-AC2)

### AC-2: every deliberate widening of the scope chooses the full suite

Tier: CLI-FUNCTIONAL
Harness: the real `.agents/skills/wrap-up-session/scripts/batch.py` in throwaway repositories, driven by an adversarial script of 33 cases plus the fixture cases in `tests/test-suite-batch.sh`.
Journey: an untracked file outside the areas counted from `apps/web` (`shared/new.py is outside the declared isolated areas`); a change to `shared/u.py` committed and then reverted on disk, and one staged then reverted, both `full`; a declaration inside an HTML comment, a code fence or the managed block left the route off with empty stderr; two `Isolated areas:` lines gave `AGENTS.md has 2 active \`Isolated areas:\` lines — one is required`; a branch inserting a second command line gave `the change edits the \`Affected tests:\` command in AGENTS.md`; `Isolated areas: **` gave `names no literal top-level directory`; a change to the script the command names gave `the \`Affected tests:\` command names affected.sh, which changed`; a submodule pointer move under `.gitmodules` `ignore = all` gave `shared/lib is outside the declared isolated areas`. The control (one area, docs the base accepts) stayed `affected` on both a root and a subdirectory run.
Result: PASS

## E2E Walkthrough — the planner id in pi-models — 2026-12-28 dffdbf5

Spec: specs/pi-model-map.md (AC1-AC3, the `planner` key)

### AC-1, AC-2, AC-3: render omits the planner id, show reports it and its layer

Tier: CLI-FUNCTIONAL
Harness: the real `python3 scripts/pi-models` with a scratch `XDG_CONFIG_HOME` inside the worktree.
Journey: `render` printed no line naming `oracle`, `delegate`, `advisor` or `planner`; `show` with nothing configured gave `openrouter/deepseek/deepseek-v4-pro` sourced from `config/pi-models.toml`; `show --local local.toml` setting `subagents.planner` gave `openrouter/vendor/my-planner` sourced from `local.toml`; `planner = "inherit"` exited 2 with `'inherit' is only valid as an agent's model`.
Result: PASS

## E2E Walkthrough — STOP receipt enforcement (#681) — 2026-12-28 32612994

Specs: specs/wrap-up-pr-check.md (AC10), specs/quality-receipt-closure.md (AC8 and base-run evidence).
Harness: the changed CLIs in a scratch Git repository with a detached base checkout. Ran against the working tree on base 32612994.

### AC8: wrap-up stops before the push

Tier: CLI-FUNCTIONAL
Journey: a red affected test led `receipt.py write` to mint STOP. `receipt.py check` exited 3 with `stale verdict STOP`. Feeding that observation to `closure.py step` printed `terminal stopped state=receipt reason=review STOP` before any commit or push action.
Result: PASS

### AC10: the PR workflow check rejects STOP and preserves HOLD

Tier: CLI-FUNCTIONAL
Journey: the checker used the workflow's Bash pipefail pipeline and a PR fixture containing a run record. A STOP line accompanied by a skip reason exited 1. Replacing the body with a HOLD receipt exited 0 silently.
Result: PASS

### Base-run evidence: the receipt keeps the actual test command and failure

Tier: CLI-FUNCTIONAL
Journey: `bash affected.sh` exited 1 with `FAIL fixture check` on the feature and the detached base. A claim omitting the command was refused with exit 2. The complete claim was persisted with the base SHA, command, exit status and matching assertion. The reviewed tree's red result still yielded STOP.
Result: PASS

## E2E Walkthrough — user-scope Codex and Pi skills — 2026-12-28 32612994

Spec: `specs/plugin-resolved-payload.md` (AC3), issue #638.
Install source: `32612994c8edeb1820c5a4ca8de3722fa968ccef`.
Tier: CLI-FUNCTIONAL.
Fixture: a small Python budget library with a committed spec and build plan, a linked worktree
without `.agents/`, and a local bare `origin`. Ran `bash scripts/install-codex.sh` with an isolated
`HOME`. Compared `skills/{build,quality-gate,wrap-up-session}/SKILL.md`, `references/`, `hooks/`
and `git-hooks/` against the install source.

### AC3 — Codex 0.180.0, first attempt

Command: `codex -a never exec --json --subagents --sandbox workspace-write` with
`$build $quality-gate $wrap-up-session` in the prompt and the isolated `CODEX_HOME`.
The rollout contains one `<skill>` user message per skill. All three `<path>` values point to
`$HOME/.agents/skills/<name>/SKILL.md`, and all three bodies match the installed files.

The first `gate-integrity.py --snapshot` hit a read-only Git object store. The session retried
with approval and the gate-integrity check was clean. The baseline passed one test, the new
overspending test failed with `-2 != 0`, and the fix passed both tests. A fresh Codex reviewer
completed the six lenses and `receipt.py write` issued GO. Wrap-up reused it, passed both
tests again, and pushed a commit whose SHA matched the local bare remote's branch.
GitHub PR, CI, and deployment steps were unavailable for the fixture.

Result: FAIL — the slice surface check ran before the code was committed and reported both
files untouched. A retry against the final commit reported the plan and wrap-up bookkeeping
outside the slice surface. A clean surface check still needed a separate slice commit.

### AC3 — Codex 0.180.0, clean retry

Command: the same Codex skill invocations from the same fixture baseline on a fresh branch.
Committed just `budget.py` and `test_budget.py` in the slice before checking its surface.
The rerun's rollout again contained three skill injections whose paths and bodies matched
the isolated `$HOME/.agents/skills` install. The overspending test reproduced the failure.
Both tests passed with the fix. The installed `slice.py check` exited 0 before bookkeeping,
and the reviewer ran in a fresh Codex context through all six lenses.
`receipt.py check` reported `valid GO`. Wrap-up ran the full two-test suite, pushed to the
local bare remote and verified its branch SHA matched HEAD. The fixture still had no
`.agents/`. The closure reached `terminal stopped state=pr reason=pr-sync failed` because the
local remote provides no GitHub PR, CI, or deployment.

Result: PASS for the local Codex walkthrough.

### AC3 — Pi 1.11.0

Command: `pi --mode json --print --provider openrouter --model deepseek/deepseek-v4.1-flash-1214 --thinking off`
with `/skill:build`, `/skill:quality-gate`, and `/skill:wrap-up-session` as three prompts in
one session. Used the same fixture and baseline on a new branch, with the operator's Pi
settings and pi-subagents 0.91.0 copied into the isolated home. The session JSONL has an
expanded `<skill>` block for each prompt. Each `location` is
`$HOME/.agents/skills/<name>/SKILL.md`, and each block contains the matching installed body.

The baseline passed one test, the new overspending test failed before the fix, and both tests
passed afterward. An early surface check reported the uncommitted files as untouched. After
committing just the implementation and test, `slice.py check` exited 0. Build ran the slice
inline. Its gate dispatched only the builtin `reviewer` with fresh context and without a
model override. The child session recorded the same OpenRouter model as the parent.
The gate produced a valid GO receipt, which the explicit quality-gate turn and wrap-up
reused. Wrap-up passed both tests and pushed to the local bare remote. The remote branch
SHA matched HEAD and the fixture still had no `.agents/`. The closure reached
`terminal stopped state=pr reason=pr-sync failed` at the GitHub-only stage. No fixture PR,
CI run, or deployment was attempted.

Result: PASS for the local Pi walkthrough.

## E2E Walkthrough — Native Antigravity support — 2027-01-01 9811a968

Spec: specs/antigravity-native-support.md (AC10, AC11)
Commit: 9811a968

### AC10: Native discovery and hook delivery

Driver: `bash scripts/verify-antigravity.sh "$AGY_FIXTURE_ROOT"`

Result: **BLOCKED**. The driver ran with a newly created temporary fixture root and stopped at preflight because the prepared isolated `workspace-home` was absent. It did not invoke native validation or start a session, create result files, install a plugin, or access host user state. No stub output is counted as native evidence.

Required evidence: a prepared isolated fixture root with separate authenticated homes and Git project fixtures, plus explicitly verified `AGY_MODEL` and `AGY_EFFORT`. The driver must then be rerun in that fixture to collect raw results under its `results/` directory.

### AC11: Shared registry preservation

CI coverage: `tests/test-antigravity-install.sh` checks byte-identical project plugin, skill, hook and config registries across preview, install, reinstall and owned update, including a named third-party hook. The full affected suite is recorded with the build result; this is filesystem evidence and does not claim native discovery.

### AC10: Real strict package validation

Command: `python3 scripts/install-antigravity.py --package "$AGY_FIXTURE_ROOT/pkg"` followed by `agy plugin validate "$AGY_FIXTURE_ROOT/pkg" --strict --json`, with a fresh temporary fixture root that was removed after the run.

Result: **PASS** — `agy plugin validate --strict --json` exited 0 with zero errors and zero warnings. This proves real package validation only; isolated user/workspace discovery and hook delivery remain **BLOCKED** as recorded above.
---

## E2E Walkthrough — Star Map PR Previews — 2027-01-01 aa646da7

Spec: `specs/star-map-pr-preview.md` (AC1, AC2, AC3)
Commit: aa646da7d0311540c0343b3da1ada9eabdc3e9ef
Browser: playwright-cli 0.1.22 (Chromium, full-fidelity)

### AC-3.1: PR summary provenance and untrusted PR content label

Tier: CLI-FUNCTIONAL
Journey: Built base and candidate Star Map snapshots with `scripts/build-map.py`, ran `scripts/map_preview.py`, and executed the real `Verify candidate merge commit`, `Build snapshots and generate preview`, `Publish job summary`, and `Publish failure summary` steps extracted from `.github/workflows/map-preview.yml`.
Steps executed:
  ✓ `summary.md` first line and workflow `Publish job summary` carry all three 40-character lowercase SHAs
  ✓ Workflow job summary, `summary.md`, and `index.html` classify the entire preview artifact (`index.html`, `diff.json`, and `site/`) as untrusted PR content
  ✓ `diff.json` matches v1 schema (`schema_version: 1`, provenance, counts, deterministic ordering, and explicit `moon: null` enrichment fields)
Negative: mismatched merge parents, base/candidate build failures, missing `index.html`, symlink in candidate tree, and >15 MiB output exited 1, wrote stage-specific failure summaries, and produced no `preview-out` artifact; `::stop-commands::` and `[cmd] ::` neutralization blocked runner command injection ✓
Result: PASS

### AC-3.2: Static offline List HTML preview

Tier: VISUAL (references standalone rendered preview layout and group/lane sections)
Journey: Served generated `index.html` over loopback HTTP (`http://127.0.0.1:18767/index.html`) in headless Chromium via `playwright-cli` and inspected DOM, script count, links, and layout.
Steps executed:
  ✓ Single `<h1>` (`Star Map PR Preview`), 9 canonical group sections (Core, 5 phases, 3 rings), and 12 ordered lane chains rendered
  ✓ Local link `diff.json` present and zero `<script>` tags in document
  ✓ Entire-artifact untrusted PR content warning banner visible above Inventory Diff and Canonical Groups
Negative: HTML/script/URL payloads in snapshot fields (`<script>`, `onerror=`, `javascript:`) rendered escaped as literal text with zero executable markup ✓
Result: PASS
Screenshot: tasks/e2e-artifacts/aa646da7/AC-3.2.png

### AC-3.3: Trusted master build, validation, and Pages guards

Tier: CLI-FUNCTIONAL
Journey: Parsed and evaluated the real `jobs.deploy.if` guard and step sequence in `.github/workflows/map.yml`, and executed `scripts/build-map.py _site` followed by `scripts/map_preview.py --validate-site _site`.
Steps executed:
  ✓ `map.yml` runs `build-map.py _site` then `map_preview.py --validate-site _site` before `upload-pages-artifact` and `deploy-pages` (with no `if:` override bypassing step failure)
  ✓ Parsed `if` expression allows `master` push with `has_pages=true`, skips `master` push with `has_pages=false`, allows `master` `workflow_dispatch` bootstrap, and rejects non-`master` `workflow_dispatch`
Negative: missing `index.html` or duplicate skill placement in `_site` caused `--validate-site` to exit 1 before upload/deploy ✓
Result: PASS


---

## E2E Walkthrough — Star Map Solar System Viewer (v3) — 2027-01-01 21c0badc

Spec: specs/solar-system-viewer.md (AC1–AC10) and specs/star-map.md
Commit: 21c0badc1c3032b7beab730922869695ce2eec38
Browser: Chromium 1259 / Playwright 1.48.0 (software WebGL2 via ANGLE SwiftShader, full-fidelity)

### AC1–AC2: Release media pack & generated celestial inventory
Tier: CLI-FUNCTIONAL
Journey: Ran `bash tests/test-map-assets.sh` (17/17 passed) and `tests/test-map.sh` repository & miniature build checks (`build-map.py`, `map_preview.py --validate-site`).
Steps executed:
  ✓ All 24 release media assets validated offline (`1,461,143` B encoded total, stripped EXIF/XMP/ICC, exact dimensions & per-file/group byte caps)
  ✓ Emitted `snapshot_schema: 2` (`celestial`, `pilotAssets`, `inventory`, 12 worlds, 10 distinct orbit tracks, 45 named skill moons, 12 lanes, Vesta shortcut to `/task-registry`)
  ✓ Raw authoring manifests (`celestial.json`, `moon-catalog.json`, `assets/manifest.json`) excluded from built site
Negative: orphaned lane command, duplicate parent ID, dangling parent ID, partial manifest pair, symlinked/missing/oversized media all exited 1 before copy; `$SMALL` & `$SMALL_LEGACY` miniatures both exited 0 with exact stale diagnostics ✓
Result: PASS

### AC-3: Named worlds, distinct orbits, Tour, Dysnomia card and offline mobile List
Tier: VISUAL (references desktop/mobile layout, 390px List wrapping, Dysnomia 4-block width >= 85%, WebGL2 tracks & pause)
Journey: Verified offline List at 1280/720/390px (`check_page.py`) and offline WebGL2 navigation (`check_webgl.py`) with all 9 vendor scripts SHA-384 verified; captured `overview-1280.png`, `guided-dysnomia-1280.png`, `guided-dysnomia-390.png`, `list-offline-390.png`, and compared visually against `v3-reference-1280.png` (`design/concepts/solar-system-webgl-v3.html`).
Steps executed:
  ✓ Side-by-side comparison vs `design/concepts/solar-system-webgl-v3.html` confirms matching palette, HUD, Sun core, 8 ordered planetary tracks (`36.68`–`218.92`), Main Asteroid Belt + Vesta shortcut (`123.80`), and Pluto/Haumea auxiliary track (`239.92`)
  ✓ Orbit pause/resume halts orbital advancement and resumes without jump; `Main route` vs `All connections` expands directed call vertices; camera preserved across `Jupiter -> Europa -> Back` and `Vesta -> Pan -> Back`
  ✓ Guided Tour pauses at 4/8 (`/spec-review` · Dysnomia · `◌ Borrowed moon`), `Return to planning` opens `/plan` while keeping `4 / 8`, and `ol.review-blocks > li` span >= 85% width at both 1280px and 390px with zero horizontal overflow
  ✓ Mobile 390px defaults to List view, toggles cleanly to 3D, and opens all 45 skills, 12 lanes, Improve Tour, Simplify, and oversized file console
Negative: blocked WebGL/CDN falls back cleanly to List; sabotaged `map-data.json` dropping phase skills failed nonzero naming `skill not listed: grill-me`; reduced motion disables `#orbit-pause` and freezes animation ✓
Result: PASS
Screenshot: tasks/e2e-artifacts/21c0badc/AC-3.png

### AC-5: All 8 planet globe maps, pilot 2K/detail shaders, ring alpha and budgets
Tier: VISUAL (references 8 GPU-bound globes, upright Earth/Mars orientation, Jupiter/Saturn bands, Saturn radial ring, Europa ice fractures)
Journey: Measured cold load (`index.html`, `map.css`, `map.js`, `pilot-materials.js`, `map-data.json`), waited for unattended deferred convergence across all 8 planets + Europa + Saturn ring (`check_webgl.py`), inspected every planet (`mercury`, `venus`, `earth`, `mars`, `jupiter`, `saturn`, `uranus`, `neptune`, plus `europa` `/tdd`), and captured visual inspection frames (`inspect-mercury.png`..`inspect-neptune.png`, `inspect-europa.png`).
Steps executed:
  ✓ Startup gzip-9 payload: `70,512` B (`<= 75,204` B ceiling, `+23,980` B vs `46,532` baseline)
  ✓ Cold first-group media (`jupiter/base-1k`, `europa/base-1k`, `saturn/base-1k`, `saturn/rings`): `165,547` B; cold delta = `189,527` B (`<= 327,680` B)
  ✓ Deferred 6-planet overview queue: `139,492` B (`<= 245,760` B); cumulative delta = `329,019` B (`<= 573,440` B); zero globe requests in mobile List mode
  ✓ All 8 planets + Europa bound on GPU (`1024x512` overview) and Saturn radial ring bound (`2048x16`, `transparent: true`, `uvSample: [0, 1]`); Jupiter/Europa/Saturn inspections promote `2048x1024` + linear `detail-1k.png` with max-1 resident eviction back to `1024x512`
Negative: HTTP 500 on `jupiter/base-2k.webp` retained `1K` overview and recovered on retry; timeout on `europa/detail-1k.png` rejected unit without partial 2K apply; deselected `saturn/base-2k.webp` late arrival disposed without mutating active state ✓
Result: PASS
Screenshot: tasks/e2e-artifacts/21c0badc/AC-5.png

### AC-7: Lazy credited photo cards and keyboard high-resolution inspection
Tier: VISUAL (references photo framing, captions, credits, lightbox dialog)
Journey: Executed `check_photos.py` against a prefixed same-origin server (`/star-map/?test=1`) in offline List, 390px mobile, and 3D WebGL2 modes; captured `lightbox-juno.png`.
Steps executed:
  ✓ Zero photo card bytes requested before Jupiter/Europa/Saturn panels opened
  ✓ Preview variants (`640px` long edge) loaded lazily with visible NASA/JPL/ESA-Webb captions and source links; Enter on `[data-inspect-photo]` opened `#lightbox` (`3072px` Juno-Io, `2300px` Europa, `4096px` Cassini, `2560px` JWST), focused `#lb-close`, and Escape restored focus to triggering control
Negative: HTTP 404 on `saturn/webb-640.webp` and `saturn/cassini-4096.webp` rendered `.photo-fallback` retaining `alt`, caption, credit, source link, and close control ✓
Result: PASS
Screenshot: tasks/e2e-artifacts/21c0badc/AC-7.png

### AC9: Inventory evolution & PR lifecycle validation
Tier: CLI-FUNCTIONAL
Journey: Ran `bash tests/test-map-inventory.sh` (39/39 passed) and `bash tests/test-map-preview.sh` (97/97 passed) covering deterministic builds, `suggest` / `moon-suggestion` alignment, catalog exhaustion, unresolved role fallback, stable-ID rename preservation, retirement & release, ambiguous delete+add replacement, claim collisions, legacy-to-v2 bootstrap, and `map-preview.yml` workflow simulation.
Steps executed:
  ✓ `suggest --skill smoke-api` ranked `phoebe` first matching emitted `moon-suggestion` warning in `diff.json`, `summary.md`, and `index.html`; reviewed claim removed warning cleanly
  ✓ Renames preserving `map_id`, role moves preserving moon claims, legacy-to-v2 bootstrap, and `3D/List` `stable-ID`/status/alias parity all passed
Negative: ID-changing `git mv`, missing retirement, unrecorded ambiguous delete+add, duplicate moon claim, conflicting seeded `map_moon`, and missing checkout all exited 1; depleted catalog emitted `moon-catalog-exhausted` ✓
Result: PASS

---

## E2E Walkthrough — Star Map Solar System Viewer (Post-Review Re-Capture) — 2027-01-01 64c67f5b

Spec: specs/solar-system-viewer.md (AC1–AC10)
Commit: 64c67f5b1484a4cedac911563696392cc9f6efd7
Browser: Chromium 1259 / Playwright 1.48.0 (software WebGL2 via ANGLE SwiftShader, full-fidelity)

### AC-3: Guided Tour, Dysnomia card focus, and offline 390 px List
Tier: VISUAL (verified rendered 1280×720 3D WebGL2 and 390×844 mobile List PNGs)
Journey: Built the viewer cleanly with `python3 -S scripts/build-map.py` (`71,330` B startup gzip-9 payload), loaded it in offline Chromium WebGL2 (`?test=1`), advanced Guided Tour via `#g-next` to `4 / 8` (`/spec-review` · Dysnomia · `◌ Borrowed moon`), and verified 390×844 offline mobile List view.
Steps executed:
  ✓ `overview-1280.png` and `AC-3.png` show upright textured Earth, all 8 distinct planetary tracks + Main Belt + Pluto/Haumea, `Next` retaining visible keyboard focus ring, `4 / 8`, and full-width Elephant & Goldfish review blocks
  ✓ `list-mobile-390.png` renders 390 px mobile List and Guided Tour `4 / 8` Dysnomia card with zero horizontal overflow
Negative: Renamed `spec-review` -> `spec-audit` preserving `map_id: spec-review` builds, passes `validate-transition`, and completes Guided Tour `4 / 8` -> `Return to planning` -> `5 / 8` in both List and WebGL2 (`tests/test-map.sh` 52/52 passed) ✓
Result: PASS
Screenshot: tasks/e2e-artifacts/64c67f5b/AC-3.png

### AC-5: Saturn 2K inspection, radial ring bands, and 9-body orientation checks
Tier: VISUAL (verified rendered 1280×720 Saturn 2K inspection PNG and per-planet WebGL2 pixel invariance)
Journey: Opened Saturn in WebGL2 (`#panel [data-hub='saturn']`) after deferred convergence across all 8 planets + Europa, inspected cloud bands and radial rings, and ran per-planet asymmetric orientation + negative checks (`tests/fixtures/map/check_webgl.py`).
Steps executed:
  ✓ `AC-5.png` confirms Saturn 2K equirectangular bands, polar vortex, radial transparent rings (`2048×16`), Solar System Scope attribution, and `Globe map: ready (inspection 2K)` status
  ✓ Asymmetric N/S and E/W orientation checks pass across all 9 GPU-bound bodies (`tests/test-map-assets.sh` 38/38 passed under `env -u TMP` and `TMP=/tmp`)
Negative: Horizontal/vertical mirroring (`flip_x` on all 8 asymmetric maps including Mars and Neptune, `flip_y` on all 9 maps) and Earth/Mars texture swap fail `check_webgl.py` negative regressions; frame-less WebP VP8X, invalid IDAT PNG, swapped binary bytes, and spoofed source/credit fail `build-map.py -S` before publishing ✓
Result: PASS
Screenshot: tasks/e2e-artifacts/64c67f5b/AC-5.png

### AC-7: Credited high-resolution Juno-Io lightbox inspection
Tier: VISUAL (verified rendered 1280×720 lightbox PNG with clean public credits)
Journey: Opened Jupiter panel and activated `[data-inspect-photo='jupiter-juno-io']` to inspect the 3072 px derivative in `#lightbox`.
Steps executed:
  ✓ `AC-7.png` renders high-resolution Juno-Io imagery with `NASA/JPL-Caltech/SwRI/MSSS; processing by Alain Mirón Velázquez (CC BY 3.0)` credit, source link, and `Close` button with zero private paths
Negative: `tests/fixtures/map/check_photos.py` 404 preview/inspection fallback preserves alt text, caption, credit, and source link cleanly ✓
Result: PASS
Screenshot: tasks/e2e-artifacts/64c67f5b/AC-7.png
