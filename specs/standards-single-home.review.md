# Review record: specs/standards-single-home.md
> Run: 1 · general-purpose · dispatch a05088d909e020a0f · spec eb36136c251e

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 2 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 3 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 4 | zoom-out | MUST-FIX | 100 | manual | human | open | RV1-4 |
| 5 | readiness | SHOULD-FIX | 100 | manual | agent | applied | — |
| 6 | readiness | SHOULD-FIX | 100 | manual | agent | applied | — |
| 7 | readiness | SHOULD-FIX | 100 | manual | agent | applied | — |
| 8 | readiness | SHOULD-FIX | 100 | manual | agent | applied | — |
| 9 | readiness | SHOULD-FIX | 100 | manual | agent | applied | — |
| 10 | readiness | SHOULD-FIX | 100 | manual | agent | applied | — |
| 11 | design | SHOULD-FIX | 100 | manual | agent | applied | — |
| 12 | design | SHOULD-FIX | 75 | manual | agent | applied | — |
| 13 | comprehension | SHOULD-FIX | 100 | manual | agent | applied | — |
| 14 | readiness | NITPICK | 100 | manual | agent | applied | — |
| 15 | readiness | NITPICK | 100 | manual | agent | applied | — |
| 16 | comprehension | NITPICK | 100 | manual | agent | applied | — |

## Report

~~~
review-nonce: bf4174564daeec64cc68e3ba1e90020c
What this proposes: Give each standard one home, which is also where it is checked. Clean Code, SOLID and APOSD leave the `AGENTS.md` managed block for the `/quality-gate` structure and design lens files, with one pointing entry left behind and `/tdd` and the Quality Gate section repointed. Conventions a tool cannot check go in a new project-owned `docs/conventions.md`, shipped as an empty template by `git scaffold`, read by the gate's reviewer and overriding the lens defaults; the `[CONVENTIONS]` section of `tasks/project-context.md` is retired. `/build` loses its routing sections, the failed-twice rule moves to `references/model-routing.md`, and every citation follows. No per-language rules file ships.
How the existing system works, per this spec: The managed block's Core Principles restate the Clean Code, SOLID and APOSD rules in every session, while the `/quality-gate` lenses are where finished work is actually checked; `/tdd`'s refactor step and the Quality Gate section refer to those standards. Project conventions sit in a `[CONVENTIONS]` section that `/prd` writes into `tasks/project-context.md` and that `/build` and `/wrap-up-session` name. `/build` carries its own `Model Routing` and `Claude Code Enhancements` sections, including the rule for a fix that fails twice, which `/debug`, `/refresh`, `/yolo`, `/auto-push`, `PI_SETUP.md` and two build references cite there, although `references/model-routing.md` is already the routing table. The spec does not say what the failed-twice rule requires or what `Claude Code Enhancements` holds.
comprehension: 2 findings
zoom-out: 1 finding
readiness: 11 findings
design: 2 findings

1. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/standards-single-home.md:115 — AC6 removes `/build`'s `Claude Code Enhancements` section, but no Behavior line says where its content goes. (lens: readiness)
  evidence: spec:115 "`/build` has no `Model Routing` and no `Claude Code Enhancements` section"; Behavior (spec:64-68) names only tiers, agents and the failed-twice rule. The section holds "Disjoint slices dispatch in parallel: multiple Agent tool calls in one message" (.agents/skills/build/SKILL.md:554) and the only pointer to "`harness-dispatch.md` § *Pi Dispatch* and § *Codex Dispatch*" (build/SKILL.md:561-563). harness-dispatch.md:4 says "Claude Code dispatch and the Ceiling-tier rule stay in `SKILL.md`". The cost-policy sentence at build/SKILL.md:19-20 has no stated home either.
  failure: the builder decides alone whether to delete or move the one-message parallel rule and the Pi/Codex pointer. Deleting them leaves a Pi or Codex build with no route to its dispatch rules, and harness-dispatch.md:4 becomes false.

2. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/standards-single-home.md:141 — Slice 4's Surface cannot deliver AC6: one file that cites `/build` for the rule is outside it and outside `implementation_paths`. (lens: readiness)
  evidence: spec:115 "every file that cited `/build` for that rule cites `model-routing.md`"; mods/session-viz/hooks/dispatch.tsx:68 "The line an escalated fix's brief carries (`/build` § *When a fix fails twice*)". The marker that mod reads is pinned in build/SKILL.md by tests/test-model-tiers.sh:246.
  failure: the builder either leaves a comment pointing at a deleted section, so AC6 is false as written, or edits outside the Surface. A test that greps only `.agents` passes either way.

3. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/standards-single-home.md:52 — "the entry format" of `docs/conventions.md` is never defined. (lens: readiness)
  evidence: spec:52-53 "a title, two sentences on what belongs in the file, the entry format and no rules"; spec:102 "It shows the entry format"; spec:112 "contains no convention"; spec:84 "A file with no entries adds no findings". No line gives the format, and no `conventions.md` exists in the tree to copy.
  failure: the builder invents the format. The AC3 test cannot tell the format illustration from a convention, and the reviewer brief has no rule for telling a filled file from the bare template.

4. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: human] specs/standards-single-home.md:100 — The spec makes `docs/conventions.md` the home of project conventions, but the learning store already has one, and no Decisions row relates the two. (lens: zoom-out)
  evidence: spec:100 "Where do project conventions live? | `docs/conventions.md`, read by the reviewer"; spec:103 "It has no convention to record yet". tasks/solutions/README.md:61 "| `convention` | knowledge | `conventions/` |"; `tasks/solutions/conventions/` in this repository holds five documents, such as `write-skill-prose-so-the-static-guards-can-read-it.md`; `/learn` writes that track (.agents/skills/learn/SKILL.md:55).
  failure: the builder writes the template's "what belongs here" sentences without the boundary. `/learn` keeps filing conventions in the store, which the reviewer never reads, so a project has two homes for the same kind of rule under a spec titled "One home for each standard".

5. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/standards-single-home.md:110 — AC1 depends on a rule inventory the spec does not list, and several current rules are in neither lens. (lens: readiness)
  evidence: spec:110 "every Clean Code, SOLID and APOSD rule it stated before is present"; spec:91-92 "added to the lens it belongs to". AGENTS.md:42 "one abstraction level, meaningful names, DRY and KISS", AGENTS.md:46 "Liskov, small interfaces", AGENTS.md:44 "Prefer general-purpose over special-case". lens-structure.md:17-20 lists only Single Responsibility, Open/Closed and Dependency Inversion; lens-design.md:7-14 has no general-purpose item.
  failure: the builder chooses what counts as a rule, which lens gets each missing one, and its wording as a reviewer check. The AC1 test then pins the builder's own list, so a dropped rule passes.

6. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/standards-single-home.md:123 — "gains the failed-twice rule" names no heading and does not say how the rule merges with what `model-routing.md` already states. (lens: readiness)
  evidence: spec:123 "`.agents/references/model-routing.md` — gains the failed-twice rule". model-routing.md:101-102 "**An escalated fix — `ceiling (builder floor)`.** When a fix fails twice (`/build` § *When a fix fails twice*)"; model-routing.md:179 cites the same section. harness-dispatch.md:24 "## Codex: escalated fix (Model Routing)" and :34 are named after the `/build` section being deleted, and PI_SETUP.md:371 cites :34 by that name. tests/test-citations.sh:21-23 fails a citation whose heading does not exist.
  failure: eight citing files need one heading name, and the builder picks it. The builder also decides whether to merge with § Floors (else the file states the rule twice) and whether to rename the two harness-dispatch headings.

7. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/standards-single-home.md:111 — AC2's Quality Gate half is already true, and the citation text and path form are not given. (lens: readiness)
  evidence: spec:111 "the `AGENTS.md` Quality Gate section cite the lens files for these standards, not an `AGENTS.md` section". AGENTS.md:62 "Code passes the `/quality-gate` review — its structure lens (Clean Code and SOLID), its design lens, and its security lens". spec:40 writes the path as `.agents/skills/quality-gate/references/lens-structure.md`, while the managed block ships to projects where "Harness files come from the install: … `<jplugin root>`" (AGENTS.md § Skills).
  failure: the builder cannot write a failing test for that half. A builder who copies the spec's `.agents/skills/…` path into the managed block ships a dead pointer to every Claude Code project, where the skills are a plugin.

8. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/standards-single-home.md:88 — The reviewer's conventions behaviour does not fit the reviewer brief it must be written into. (lens: readiness)
  evidence: spec:88-89 "The reviewer reports it once as a suggestion to move it into the linter configuration"; spec:58-59 "A documented convention overrides the lens baseline, and code that breaks one is a finding". reviewer.md:22-23 "Files outside the diff are evidence, never review targets"; reviewer.md:44 forbids "consider…"; its output contract allows only the tags `structure`, `deslop`, `security`, `design`, `tests`, and each review runs in a fresh context (quality-gate/SKILL.md:128).
  failure: the builder chooses the lens tag and severity of a convention finding and what "lens baseline" covers. "Once" cannot be kept by a reviewer with no memory, so the suggestion repeats on every gate run against a file outside the diff.

9. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/standards-single-home.md:85 — "Nothing reads the section" is contradicted by `/plan`, which is in no Surface. (lens: readiness)
  evidence: spec:85-86 "Nothing reads the section"; .agents/skills/plan/SKILL.md:47 "if exists, read it for broader project context (architecture, conventions, protection list)".
  failure: AC5's literal `[CONVENTIONS]` grep passes while `/plan` still tells the planner that conventions come from `tasks/project-context.md`, and nothing sends it to `docs/conventions.md`.

10. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/standards-single-home.md:42 — The single entry's label is not given, and two files outside every Surface cite the entry it replaces. (lens: readiness)
  evidence: spec:41-43 "names the standard in one entry and points at those files". .agents/skills/task-registry/scripts/registry/providers/base.py:131 "(AGENTS.md § *SOLID*, open/closed)" and providers/__init__.py:4 say the same. tests/test-citations.sh scans only Markdown, so nothing catches it.
  failure: unless the builder happens to keep a `**SOLID**` label, both comments point at an entry that no longer exists, and no test goes red.

11. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/standards-single-home.md:82 — Four stated reviewer behaviours and one `/build` behaviour have no acceptance criterion. (lens: design)
  evidence: spec:82-83 "says nothing about the missing file"; spec:84 "adds no findings"; spec:58-59 "code that breaks one is a finding"; spec:88-89 the linter suggestion; spec:67-68 "`/build` keeps one sentence". AC4 (spec:113) pins only "reads the file when present" and "overriding the lens baseline".
  failure: these are written from prose into the reviewer brief and `/build` and never tested, so a later edit that drops the silent-when-missing rule goes unnoticed.

12. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/standards-single-home.md:78 — Outputs says `/build` has no routing text; Behavior says it keeps one sentence; the tree keeps more. (lens: design)
  evidence: spec:78 "A `/build` skill with no routing text of its own" against spec:67-68 "`/build` keeps one sentence: a delegated slice runs at Builder tier, per that file". build/SKILL.md:292-294 "through a Builder-tier dispatch with the `debug` work type … § *When a fix fails twice* bounds it", pinned by tests/test-doc-conventions.sh:2207.
  failure: a builder following line 78 deletes Step 3's routing sentence and breaks the pinned assertion; one following line 67 leaves text line 78 says is gone.

13. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/standards-single-home.md:65 — "The rule for a fix that fails twice" is never stated, and the glossary's nearest term describes a different rule. (lens: comprehension)
  evidence: spec:65-67 "the rule for a fix that fails twice … Every skill that follows the failed-twice rule cites it there". tasks/concepts.md:30 "circuit breaker — … repeated task failures trigger the `/refresh` backstop, then planner-tier review, then a loop stop". The live text is an eleven-line paragraph with six sub-rules (build/SKILL.md:22-32).
  failure: a fresh reader cannot say what moves. The builder decides which of the six sentences are "the rule", including the `fix failed twice:` brief marker and the `/refresh` step.

14. [NITPICK | confidence: 100 | autofix_class: manual | owner: agent] specs/standards-single-home.md:130 — `tests/test-routine-step-ledger.sh` pins no wording this spec moves. (lens: readiness)
  evidence: spec:130 "existing assertions that pin the wording this spec moves". Its only related line is tests/test-routine-step-ledger.sh:55, an `awk` over `$skill`, which :23 sets to `wrap-up-session/SKILL.md`; the file never mentions `/build`, routing or the failed-twice rule.
  failure: the builder searches for an assertion to rewrite and finds none; slice 4 closes with an `untouched:` report, or line 55 is edited for no reason.

15. [NITPICK | confidence: 100 | autofix_class: manual | owner: agent] specs/standards-single-home.md:138 — The Size cells of slices 1 and 2 count the glob, not the expanded surface. (lens: readiness)
  evidence: spec:138 "7 files · 5 systems · 2 ACs" and spec:139 "7 files". `quality-gate/references/**` expands to six files, giving 11 and 12. slice/references/sizing.md:11-12 "counted off the **expanded** surface … never off the glob patterns themselves".
  failure: both slices exceed the eight-file ceiling without the `Sizing:` line saying so, and each may edit `lens-security.md`, `lens-tests.md` and `lens-deslop.md`, which no criterion needs.

16. [NITPICK | confidence: 100 | autofix_class: manual | owner: agent] specs/standards-single-home.md:53 — The scaffold re-run assumes the installed template was refreshed first. (lens: comprehension)
  evidence: spec:53-54 "adds it to an existing project on a re-run because the scaffold only ever adds files". scripts/scaffold-project.sh:13 reads `$SCRIPT_DIR/../project-template`, the installed copy that only install.sh:805-806 replaces.
  failure: an existing project gets the managed-block line through `/sync`, but `git scaffold` adds no file until `install.sh` is re-run, which the spec and the README text it changes never say.

## Not verified
- No test or script was run, including `slice.py validate`; test claims come from reading the test files.
- `specs/slice-close-checks.md` is not built yet. It will change `AGENTS.md`, `/build`, `/tdd` and `quality-gate/SKILL.md` before this spec builds, so the repository line numbers above will shift, and I did not project the tree after that merge.
- Whether the release workflow covers the `.claude-plugin/plugin.json` version bump that changes under `.agents/skills` and `.agents/references` force. That file is in no Surface; I assumed the workflow handles it, as the two sibling specs do.
- Whether the downstream drift check or session banner reacts to a missing `docs/conventions.md`.
- `codex/` and `config/agent-policy.toml` were only grepped for "fails twice" phrasing, not read for restatements of the rule.
- How `specs/lean-build-skill.md`'s later rewrite of `build/references/**` interacts with slice 4, beyond reading its text.
- I read the tree with read-only shell commands (`grep`, `sed`, `ls`) as well as Read and Grep. Nothing was modified, and `specs/*.review.md`, `tasks/checkpoint.md` and `tasks/history.md` were not opened.
~~~
