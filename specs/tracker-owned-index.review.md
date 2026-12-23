# Review record: specs/tracker-owned-index.md
> Run: 1 · general-purpose · dispatch ab10a325aaf6e3f94 · spec 3757524233f9

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 2 | design | MUST-FIX | 100 | manual | agent | applied | — |
| 3 | design | MUST-FIX | 90 | manual | agent | applied | — |
| 4 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 5 | readiness | SHOULD-FIX | 100 | manual | agent | applied | — |
| 6 | readiness | SHOULD-FIX | 90 | manual | agent | applied | — |
| 7 | readiness | SHOULD-FIX | 85 | manual | agent | applied | — |
| 8 | design | SHOULD-FIX | 80 | manual | agent | applied | — |

## Report

~~~
review-nonce: 489e89ba8e8a1ecd7826921d3ea951a4
What this proposes: When a project explicitly declares `provider = github`, it stops keeping `tasks/todo.md`. Open work becomes the repository's open issues, read through a new `task-registry list` command, and a task that cannot be published yet lives only in its own `tasks/details/<id>.md`. `upsert` stops adding rows (plan deferrals get linked to the feature issue with `link_parent`), the hooks show an offline tracker line with a pending count, skills read open work through `list`, and a one-shot `retire-index` converts this repository and downstream projects. Local-provider and auto-detected-GitHub projects keep the file as it is today.
How the existing system works, per this spec: Today every provider keeps `tasks/todo.md` as an index of rows that belong to no plan. Under GitHub those rows repeat issue state, go stale when an issue closes, and cause merge conflicts when rows are appended outside a plan (#552). `upsert` writes the issue or a local-pending details file and also writes a row. `/go`, `/sweep` and `/tidy` write ledger blocks into the file. The session-start hook counts rows but never matches the real `- [ ]` bullet, so it always reports 0 pending.
comprehension: none
zoom-out: none
readiness: 5 findings
design: 3 findings

1. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/tracker-owned-index.md:215 — "pending record" is never defined as a set of files. In this repository `tasks/details/` holds 36 records, and only 10 of them belong to open, unpublished rows. `list` (line 143), the hook ("count pending files", lines 113 and 198) and the R3 mitigation all count "pending records", but `retire-index` handles rows only (lines 185–188) and never deals with the other 26 files. (lens: readiness)
  evidence: spec line 215 says "exists only while its task is unpublished under a tracker index", and line 113 says "count pending files, offline". In the repository, `ls tasks/details | wc -l` gives 36, while `grep -E '^\s*- \[[ ~]\]' tasks/todo.md | grep -c tasks/details/` gives 10. The other files are records of done plan slices (`tasks/plans/single-instruction-file.md:7` `- [x] References move … (tasks/details/design.specs-single-instruction-file-md.references-move.md)`), records of done rows (`tidy.tasks-todo-md.sixteen-closed-plan-blocks…`, `- [x]` with #143), and open records with no row at all (`tasks/details/route.finalize-discards-lane-completion.md` `status: open`).
  failure: the builder has to decide alone whether "pending" means every file, files whose `status:` is open, or files with no external ref and no done plan row. Under the literal reading, after AC10 the banner and `list` report "36 pending publication" for this repository instead of 10, and plan-slice records that the plan files still link to are listed as unpublished work.

2. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/tracker-owned-index.md:305 — AC6 asks for three pending records, but the `retire-index` contract yields two. (lens: design)
  evidence: AC6 (line 305) says "an open linked row, an open row whose issue is closed, an open local row and an open plain row … keeps or writes the three pending records". The contract drops a closed-issue row without writing anything (line 185, "reported as `drift: …` and dropped"), keeps one file for the local row (line 186) and writes one for the plain row (line 187).
  failure: if the builder writes the AC6 test as stated, it fails against the contract, so either the contract gets changed to write a pending record for closed-issue rows (reopening work the issue already closed) or the test asserts the wrong number.

3. [MUST-FIX | confidence: 90 | autofix_class: manual | owner: agent] specs/tracker-owned-index.md:307 — AC8 forbids any skill outside `task-registry` from naming `tasks/todo.md` as a file it reads. But `/sync` Step 6.5.1 has to read that file to detect a leftover index (line 321), and slice 4 runs the AC8 test before slice 5 changes `/sync`. R2's exemption for "the local-provider notes" (line 264) is never defined. (lens: design)
  evidence: line 307 says "no skill outside `task-registry` names `tasks/todo.md` as a file it reads or writes". Line 321 says "`.agents/skills/sync/SKILL.md` — Step 6.5.1 also detects a leftover index". In the repository, `.agents/skills/sync/SKILL.md:542` has `grep -qE '^#{1,2} +Plan:|^## +Session Summary' tasks/todo.md`.
  failure: the `test-doc-conventions.sh` check built in slice 4 either fails on `sync/SKILL.md`, which is not in slice 4's Surface, or gets an allow-list the builder invents. Every other legitimate mention (local-provider docs, migration notes) then needs another guessed exemption.

4. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/tracker-owned-index.md:263 — R1's mitigation ("list open issues only (`state=open`) by default") needs a change to the GitHub provider's listing. That provider file appears in no Implementation Path and no slice Surface. (lens: readiness)
  evidence: spec line 263 says "list open issues only (`state=open`) by default; `--all` pays for history". In the repository, `providers/github.py:223` has `target = self._path(f"issues?state=all&per_page={PAGE_SIZE}&page=1")`, and the provider interface `list_tasks(self)` (base.py:181) takes no state argument.
  failure: the slice 1 or slice 2 builder either edits `providers/github.py` and `base.py` outside their Surface, which fails the surface check, or filters `list_tasks()` after the fact, which still pages through every issue up to `LIST_LIMIT = 100_000`. The second option is the slowness R1 says this spec avoids.

5. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/tracker-owned-index.md:274 — AC7 (a published pending record loses its details file) is delivered by slice 1's "Delivers" column, but no slice lists it under ACs. (lens: readiness)
  evidence: the slice 1 row says "a published pending record loses its details file" with ACs "1, 2, 3". No row in § Build Order lists AC7, and line 306 states AC7.
  failure: `/build` closes slices on the ACs each one lists, so no slice is required to ship the AC7 test. The deletion after readback can ship untested, or be skipped entirely.

6. [SHOULD-FIX | confidence: 90 | autofix_class: manual | owner: agent] specs/tracker-owned-index.md:276 — slice 4's Surface leaves out skill files that name `tasks/todo.md`, and AC8 will refuse them. (lens: readiness)
  evidence: the slice 4 Surface lists the skills under line 320, but not `.agents/skills/slice/SKILL.md`, which has at line 80 "conflict with another branch's plan, as appending to `tasks/todo.md` did.", and not `.agents/skills/slice/scripts/migrate_task_files.py`. Both show up in `grep -rlF tasks/todo.md .agents/skills`. `build/SKILL.md` is in the Surface but names the file 0 times.
  failure: the slice 4 builder finds that the AC8 check fails on files outside the Surface. They either edit out of scope or weaken the check, and neither choice is stated in the spec.

7. [SHOULD-FIX | confidence: 85 | autofix_class: manual | owner: agent] specs/tracker-owned-index.md:196 — the hook contract covers only "the `tasks/todo.md` section". Both hooks also read or point to `tasks/todo.md` on their resume paths, and the spec does not say what those paths become. (lens: readiness)
  evidence: spec lines 196–202 say "prints `📋 TASKS GitHub issues …` in place of the `tasks/todo.md` section", and line 202 says "`pre-compact.sh`: the same switch for its in-progress section". In the repository, `session-start.sh:134-145`, the post-compaction branch, picks the "Active task" from `tasks/todo.md`, and `pre-compact.sh:82-84` tells the agent "Read this file, `tasks/todo.md` and the active plan file" and "Continue from the first `[~]` … item in `tasks/todo.md`".
  failure: under a declared GitHub provider, the resume message after compaction still sends the agent to a deleted file. Or the builder has to make up replacement wording that AC5 never tests.

8. [SHOULD-FIX | confidence: 80 | autofix_class: manual | owner: agent] specs/tracker-owned-index.md:214 — the spec says `index_owner` is "the only place the rule is written", but the hooks write the same rule again in shell. (lens: design)
  evidence: line 214 says "one function, `index_owner(selection)` (NEW), the only place the rule is written". Lines 196–197 say "under a declared GitHub provider (read from the config file with `grep`, no Python import, no network)". In the repository, `docs/task-tracking.md:15` reads `provider = github`, and `select_provider` (config.py:866–868) also accepts configuration from the other sources that `configuration.md` § *Discovery and selection* lists.
  failure: a project that declares the provider in another discovered location, or through a `Task tracking instructions:` pointer, gets a hook banner that disagrees with `list` and `upsert`. Changing the rule then means editing Python plus two shell hooks, and the spec names no test that keeps them in step.

## Not verified
- Whether `doctor` already has a hook for notices that `retire-index` can extend, and how far `test-task-registry-regressions.sh` must change in slice 1 while AC9 requires local fixtures to pass "without edits".
- The review card (`system-design-planning/references/review-card.md`) was not opened, so the design lens covered contradictions and coverage only.
~~~
