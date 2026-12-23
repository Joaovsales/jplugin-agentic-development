## Plan: routine-agnostic
> Spec: specs/routine-agnostic.md
- [ ] routine-agnostic <!-- task-id: plan.specs-routine-agnostic-md --> ([plan.specs-routine-agnostic-md](tasks/details/plan.specs-routine-agnostic-md.md))

### Slice 1/4 — Remove escalation
- [x] Remove escalation — `escalate`, `escalation.py`, the hold path in `upsert` and `/debug`'s escalation owner are gone

> Dispatched: attempt 1 · gate base da3e45b53a78fbf116f125508c9b8f76d8bc3ff8 · 2026-12-23T19:49Z · returned 2026-12-23T20:12Z

> Handover: landed 615186c..HEAD — escalate, registry/escalation.py, escalation_label, the held-upsert path (`upsert_task_result`, `UpsertResult`) and /debug's escalation owner are gone; /debug § *Unattended stop* replaces it; three escalation-only test files deleted
> Do not re-derive: gate-integrity needs `tests/expected-failures.txt` named in a slice Surface (added to the spec for every slice); the container's git breaks test-gate-integrity's clean-filter fixture, so slice checks run with `TEST_IN_DOCKER=1` (dockerd started); provider `add_labels` is now dead and goes with slice 2's provider cleanup
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: tasks/details/plan.specs-routine-agnostic-md.md, tasks/plans/routine-agnostic.md, specs/routine-agnostic.md
> [AMBIGUITY] The Surface lists `tests/**` but gate-integrity refuses a changed gate file not named literally | options: A) add `tests/expected-failures.txt` to each slice Surface B) leave the rows for a later human edit | picked: A | reason: AC12 requires deleting the rows with their tests, and only rows are removed

### Slice 2/4 — Remove issue selection and claiming
- [x] Remove issue selection and claiming — `select`, `selectors`, `claim`, `workflow`, `routines.py`, `lease.py`, the provider claim methods and `[routines]` configuration are gone; `/go #N` matches cues; weekly simplify reads `simplify` issues through § *Reading work*

> Dispatched: attempt 1 · gate base 4f0144aa25bb02ed4655ac0b5d24e56b24029bf9 · 2026-12-23T20:14Z · returned 2026-12-23T20:22Z

> Handover: landed e38d8f4 — select, selectors, claim, workflow, registry/routines.py, registry/lease.py, the GitHub provider's claim/lease/claim-status/linked-PR methods and `add_labels` are gone; config.py reads no [routines]* section and doctor prints one `obsolete:` line naming the ones present; `/go #N` reads the issue with `task-registry show` and matches labels against cues first; fix/improve/plan cues carry the old selector labels; weekly simplify reads its issue per § Reading work and finds last week's PR by title; four test files deleted (selectors, claim-lease, routine-skills, workflow-lane)
> Do not re-derive: `lanes` loads no configuration now, so a project's [routines.skills] changes no chain; lanes.py still carries routine/selects and TERMINAL_ROUTINE_SKILL (slice 3); routine-prompts/README.md and wrap-up's references/routines.md only had their select/claim rows cut (slices 3 and 4 delete them); the README skills table is regenerated from the changed descriptions
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: .agents/skills/task-registry/scripts/registry/detail.py (stale `claim` comment), .agents/skills/task-registry/scripts/registry/providers/local.py (dead `add_labels`), README.md (generated skills table), tasks/plans/routine-agnostic.md
> [AMBIGUITY] D14 says specs/workflow-routing.md is edited to describe the tree after the change, but it is a 450-line design history of the removed router | options: A) add an opening note stating today's tree and keep the history B) rewrite the whole spec | picked: A | reason: the history is the evidence for later decisions, and the note is what a reader needs first

### Slice 3/4 — No routine branches or prompts
- [x] No routine branches or prompts — `routine_branch.py`, the `routine/` namespace and `routine-prompts/` are gone; lanes carry only `cues` and `ends`; earlier runs are found by PR title; the pre-push scan keys on `UNATTENDED_SCAN=1` alone

> Dispatched: attempt 1 · gate base 99a5cb8ae50b1b855738ce8010c31de94455fc0f · 2026-12-23T20:40Z · returned 2026-12-23T20:42Z

> Handover: landed be4306e — routine_branch.py, tests/test-routine-branch.sh and task-registry/routine-prompts/ are gone; lanes.py accepts only `cues` and `ends` (both required) and refuses `routine`/`selects` by name, the catalogue has no routine/producer/selector/chain views; janitor/architect/workflow carry D7's cues and the one step `/sweep --routine <lens>`; /sweep gained § *On a schedule* (what each lens needs), a doctor step that stops on today's open PR, and § 7 *Wrap up* running /wrap-up-session itself; wrap-up gained § *Draft and linkage* (caller-owned title, linkage, draft) and lost its Routine: report line; the pre-push hook scans only on UNATTENDED_SCAN=1
> Do not re-derive: wrap-up's references/routines.md was scrubbed of every branch-name and prompt-file mention but still exists, as do its select/claim sections and the `references/routines.md` citations in /go, the lanes, yolo, auto-push, build, sync, tidy and AGENTS.md — slice 4 deletes it, writes references/unattended.md and moves § *Crossing the plan handover* into /go; wrap-up SKILL.md is at its 300-line budget
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: README.md (generated skills table), tasks/plans/routine-agnostic.md
> [AMBIGUITY] AC4 bars any `.agents` file naming a `routine/` branch while slice 4 owns deleting references/routines.md | options: A) scrub the branch and prompt mentions from routines.md now B) pull the whole routines.md retirement into slice 3 | picked: A | reason: slice 3 stays inside its Surface and green; slice 4 still owns the split
> [AMBIGUITY] D14 says lane-catalogue.md and weekly-simplify.md describe the tree after the change | options: A) an opening "tree today" note plus fixed paths and ACs B) rewrite the specs | picked: A | reason: the same reading as workflow-routing.md in slice 2

### Slice 4/4 — Retire routines.md
- [x] Retire routines.md — `routines.md` split into `/sweep`, `/go` and `references/unattended.md`; living specs, `AGENTS.md`, the glossary and the `.claude` skills match; suite green
> Dispatched: attempt 1 · gate base b30514199bad85508d83b31f76c35fa73742953b · 2026-12-23T20:50Z · returned 2026-12-23T22:20Z
> Handover: landed cf6877a..HEAD — references/routines.md deleted; references/unattended.md holds § What "unattended" means, § Step ledger, § Unattended scan and § E2E handoff; /go holds § Crossing the plan handover; tests/test-routines-contract.sh became tests/test-unattended-contract.sh (AC5, AC11); origin/master merged in (PRs 653, 657) with config.py and expected-failures.txt conflicts resolved
> Outcome: full suite 123/125 then the 2 failed files re-run green — agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: .agents/skills/build/references/resume.md and .agents/skills/task-registry/SKILL.md (stale `claim` mentions), tasks/solutions/ (two learnings cited the deleted files), tasks/plans/routine-agnostic.md
> [AMBIGUITY] AC11 asks that no spec's implementation_paths names a deleted file, including routine-agnostic.md's own | options: A) drop the deleted paths from every spec's frontmatter, keeping them in § Implementation Paths prose B) keep them in routine-agnostic.md as the delete list | picked: A | reason: the AC says no spec; the body still lists what was deleted
