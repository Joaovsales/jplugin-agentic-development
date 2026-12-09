# Prompt audit — 2026-12

An audit of the harness's prompt text against the claude-api `prompt-audit` guide, run with the model-migration notes for
Fable 5.2 (behavioural shifts) and Sonnet 5.5. Findings are ordered by confidence. Line numbers are at the audit base,
`acac8f1`, so they match the quoted evidence; the commit that resolved each one is named in its row.

## Step 0 — scope and assumptions

- **Targets.** Fable 5.2 as orchestrator; Sonnet 5.5 and Opus 5.5 as builders and reviewers. Codex and Pi also read
  `.agents/`, so every change keeps the canonical tree harness-neutral and follows through `PI_SETUP.md`, `codex/` and
  `config/agent-policy.toml`.
- **In scope.** `AGENTS.md`, `project-template/`, `.agents/skills/**`, `.agents/agents/**`, `.agents/references/**`,
  the text `.agents/hooks/**` prints, `codex/`, `config/`, `PI_SETUP.md`.
- **Out of scope.** `awesome-claude-code-subagents/`, `specs/`, `tasks/` history and `docs/`, except where a kept file
  imports them. Specs were not audited, but eight were edited so they stop contradicting the changed skills, because
  tests and skills cite them: `aposd-first-build`, `blocked-exit`, `context-memory-management`, `lane-plan-handover`,
  `session-viz-mod`, `single-instruction-file`, `system-design-planning` and `ui-design-stack`. Each edit renames a
  persona, restates the fail-twice rule or the in-session `/build`, or marks a decision superseded.
- **Provider markers.** None that switch a file to another SDK: the harness is prompt text and shell/Python tooling.
  Codex (`gpt-5.x` agents through Orca) and Pi are named as other readers, not migrated.
- **Owner decisions.** Part 2 of the request (five items) was applied regardless of audit confidence; each is
  recorded below as a finding with its decision.

## Inventory

Word counts are `wc -w` over each file as committed (`git show <rev>:<path>`), at three revisions:

- **Before** — `5bfd7b4`, the `master` this branch merges into. It matches the audit base `acac8f1` on every row except
  the skills tree, which gained 271 words of new reference files on `master` in between (125,175 at `acac8f1`).
- **Audit** — `9b27a09`, the branch when the original audit and the Part 2 decisions were complete.
- **After review** — `bd71cd1`, after the follow-up changes from the independent review (§ *Follow-up changes after
  review*). Those changes restore safeguards, so several counts rise again.

| Surface | Files | Before | Audit | After review |
|---|---|---|---|---|
| `SKILL.md` (all skills) | 47 | 76,585 | 75,836 | 76,367 |
| Skills tree, every `.md` | — | 125,446 | 124,829 | 125,552 |
| `AGENTS.md` | 1 | 2,249 | 2,348 | 2,348 |
| `AGENTS.md` managed block | — | 2,076 | 2,175 | 2,175 |
| `.agents/agents/` | 12 → 10 | 10,994 | 10,505 | 10,531 |
| `.agents/references/` | — | 6,230 | 6,247 | 6,298 |
| `/build` | 1 | 4,935 | 4,770 | 4,862 |
| `/tidy` | 1 | 4,162 | 3,783 | 3,783 |
| `/debug` | 1 | 2,294 | 1,894 | 2,019 |
| `/sync` | 1 | 5,776 | 5,785 | 5,865 |
| `/memory-maintain` | 1 | 1,319 | 1,597 | 1,793 |
| `/learn` | 1 | 833 | 903 | 903 |

`AGENTS.md` grew by 99 words: the ownership section (Part 2 item 4) replaces two shorter restrictive ones. It sits at
16,376 of its 16,384-byte budget, so new guidance went into the skills that use it rather than into `AGENTS.md`.

## Findings

Columns: **pattern** is the guide's group; **action** is `fix` (applied), `flag` (left for the owner) or `keep`.

### High confidence

| # | Where | Evidence | Pattern | Why it is obsolete | Action |
|---|---|---|---|---|---|
| H1 | `.agents/skills/build/SKILL.md:209`, `AGENTS.md:17` | "every slice dispatches to a sub-agent: `/build` implements nothing itself" | 1d fossil — delegation pusher | Fable 5.2 already delegates readily. Forced dispatch re-reads the spec and code the session holds and bills it again, for no gain on a lone slice. | fix — `3f71f78` (Part 2.1) |
| H2 | `.agents/skills/build/SKILL.md:29-34`, `:549` | "Escalation ladder for test regressions … four failed attempts later"; "Max 3 fix attempts per regression" | 2 conflict + 1c | Two retry bounds that disagree (four rungs, three attempts), plus a third in `/debug`. | fix — `db0b9c6` (Part 2.2): one rule, "when a fix fails twice" |
| H3 | `.agents/skills/debug/SKILL.md:286` | "3+ failures = architectural problem" | 2 conflict | Contradicts the build rule above. | fix — `db0b9c6`, `ad263c5` |
| H4 | `.agents/skills/debug/SKILL.md:206` | "/loop 30s Run the test suite relevant to the bug fix." | 2 conflict | Polling conflicts with the cached-suite wrapper and its wait-for-completion rule. | fix — `db0b9c6` |
| H5 | `.agents/agents/backend-developer.md`, `frontend-developer.md`, `code-debugger.md` | three personas with the same body and turn budget, each with a duplicated frontmatter block | 4 redundant roster | The difference between them is an input, not a persona; three entries triple the routing tables. | fix — `db0b9c6` (Part 2.2): one `builder` taking the work type |
| H6 | `.agents/skills/software-design-expert-review/SKILL.md:3,16,149`; persona `:3` | "called by /build Phase 3.5" | 2 stale fact | No such phase exists; `/quality-gate`'s design lens reads the catalogue. A dead STOP branch told the agent to halt a build it was never part of. | fix — `93c0e3f` |
| H7 | `.agents/skills/debug/SKILL.md:88` | "see the WhatsApp UserMenu/Banner and dual-SIM sagas in memory" | 2 stale fact | Points at another project's memory, absent in every other clone, in a public repository. | fix — `93c0e3f` |
| H8 | `README.md:328` | "invokes code-reviewer for 2-stage review" | 2 stale fact | `/build` runs no such review. | fix — `93c0e3f` |
| H9 | `AGENTS.md:51`, `:108` | "**Minimal Impact.** Touch only what the task needs. No unsolicited refactors"; "## Surgical Changes" | 1g code ownership | Current models follow this literally and leave known bugs and duplication in place. | fix — `d483a3c` (Part 2.4): ownership sentence; unrelated work in its own commit; summary lists every extra change |
| H10 | `.agents/skills/tidy/SKILL.md:306` | "## Edge cases" — 21 rows, e.g. "dirty tree \| STOP (Law 1)" | 1c over-specification | Every row restates a Law, a Precondition, a check note or the filing rules; two copies drift. | fix — `8a420a4` |

### Medium confidence

| # | Where | Evidence | Pattern | Why it is obsolete | Action |
|---|---|---|---|---|---|
| M1 | Iron Law blocks in `go`, `verify-evidence`, `maintain-verification-skill`, `eval`, `create-verification-skill`, `debug`, `system-design-planning`, `visual-recap`, `html-presentation`, `tdd` | "NO PRODUCTION CODE WITHOUT A FAILING TEST FIRST" (`tdd/SKILL.md:23`) | 1a pressure language | Capitals and bare absolutes make current models over-apply a rule to cases it was not written for; the reason lets them judge the edge. | fix — `ad263c5`: sentence case plus reason |
| M2 | `tdd/SKILL.md:76`, `debug/SKILL.md:263-290`, `html-presentation/SKILL.md:126`, `system-design-planning/SKILL.md:289` | "\| "Just this once" \| That's rationalization. \|" | 1a / 1c | Excuse-and-rebuttal tables were written for models that talked themselves out of a process. Rows with real content became constraints or reasons. | fix — `ad263c5`, `0bc1019` |
| M3 | `.agents/references/subagent-resilience.md:31-33`, `:43`, `:244-248` | "A partial, honest artifact is SUCCESS. Hanging is the only failure."; "NEVER use Read on a file longer than ~400 lines" | 1a | Prompt templates copied verbatim into sub-agents; capitals without reasons. | fix — `ad263c5` |
| M4 | `.agents/agents/code-reviewer.md:3`, `context-document-optimizer.md:3`, `frontend-design-validator.md:3` | "Use PROACTIVELY after implementing or modifying code" | 1d delegation pusher | Fable 5.2 named candidate: descriptions that push dispatch add sub-agents the caller never costed. | fix — `e8f7326` |
| M5 | `.agents/skills/build/SKILL.md:270-280`, `:418-440`, `:576` | "**MISMATCHES** — list each specific gap"; "max_rounds: 3 / previous_failures: []"; "## Key Principles" | 1c step choreography, padding | Judgment work scripted as steps and pseudocode; Key Principles restated rules stated where they apply. | fix — `8a420a4` (Part 2.3): outcome, bounds kept as prose |
| M6 | `.agents/skills/verify-evidence/SKILL.md:24-34` | "1. **IDENTIFY** … 5. **ONLY THEN** … Skip any step = lying, not verifying." | 1c + 1a | A five-step script for one outcome: a claim carries fresh, full evidence. | fix — `c537eae` (Part 2.3) |
| M7 | `.agents/skills/writing-skills/SKILL.md:63-107` | "Cover 7-12 rationalizations"; Process: "Small enough to complete in one action" | 1c | The authoring guide taught the patterns this audit removes, so new skills would reintroduce them. | fix — `ad263c5`: teaches outcome, constraints and verification; exact commands only for fragile operations |
| M8 | `AGENTS.md:41` | "**Code Graph First.** Optional: …" | 2 conflict | The name says first, the rule says optional. | fix — `93c0e3f` |
| M9 | `.agents/skills/learn/SKILL.md:46`; `memory-maintain` (no cautions pass) | "prevention rule" written with no scope or reason; nothing prunes them | 1d cautions pile up | Cautions accumulate and outlive their reason. | fix — `f163a2b` (Part 2.5): pruning pass; confirmations for risky or irreversible actions are never pruned |
| M10 | `/build` Phase 6, `/wrap-up-session` § *Report*, builder persona | no reader-first instruction | keep-list 11 (added text) | Fable 5.2 reports tersely after long runs; builders at low or medium effort stop before finishing. | fix — `8a420a4`, `a12a2f2`, `db0b9c6` (builder § *Finishing work*, § *Your report*) |

### Low confidence — flagged, not applied

| # | Where | Evidence | Pattern | Why it is left | Action |
|---|---|---|---|---|---|
| L1 | `.agents/skills/yolo/SKILL.md:216`, `auto-push/SKILL.md:159` and both Iron Laws | "## Common Rationalizations — Reject These"; "NO PUSH WITHOUT THE APPROVAL." | 1a | These guard the approval and push gates. Softening them could weaken a confirmation rule, so the owner decides. | flag |
| L2 | Ownership sentence (H9) with `/build`'s Surface rule | "Improve the code you touch" | 1g cost | The guide notes ownership text raises output tokens (roughly 1.7–1.8×) and unrequested changes. The Surface rule and the summary rule bound it; measure cost per merged PR. | flag |
| L3 | `.agents/references/subagent-resilience.md:235` | "`mcp__serena__get_symbols_overview`" | 2 environment-specific | Names one MCP server's tools; harmless where absent, wrong where another is installed. | flag |
| L4 | `## Key Principles` in `slice`, `prd`, `make-it-simpler`, `brainstorm`, `yolo`, `debug`, `visual-recap`, `auto-push`, `visual-plan`, `system-design-planning`, `html-presentation` | "3-5 bullet points capturing the spirit" | 1c padding | Some are pinned by tests as a section order, others carry real rules; each needs its own read. | flag |
| L5 | `### 3. Write the architecture spec (MUST persist)` and similar headings in `plan`, `system-design-planning` | "(MUST persist to disk)" | 1a | A heading marker, not prose pressure; tests and cross-references use the headings. | flag |
| L6 | `.claude/AGENTS.md` | "Chain agents" guidance | 1d | Outside the loaded scope; its roster was updated for H5. | flag |

### Kept, and why

- **`/sync`**: its step sequence was kept as written. Nearly every step is a git, file-retirement or managed-block
  operation where one sequence is the only safe one (keep-list 3). Clean for 1c. Its word count still moved
  (5,776 → 5,785 → 5,865): its `project.md` migration note now says `### Surgical Changes` became § *Changing Code*, and the review
  follow-up added the Pi and Codex upgrade prerequisites to Step 6.
- **`/task-registry`** Iron Laws are already prose rules with reasons; its commands are tracker writes. Clean.
- **`/wrap-up-session`**, **`/quality-gate`**, **`/verify-deployment`**: receipts, the cached-suite wrapper, git and PR
  steps, deployment fix loops. Kept as exact sequences.
- **`MUST-FIX` / `SHOULD-FIX`** (most of the 105 capitals hits): a severity token parsed by scripts, not pressure.
- **Field incidents** in `subagent-resilience.md`: history, but each is the reason for the rule beside it.
- **Skill descriptions with trigger phrases** (keep-list 6): trigger text may carry urgency.
- **Hooks** (`.agents/hooks/*`, `codex/hooks/session_start.py`) and **`config/agent-policy.toml`**: no pressure
  language; the policy changed only for the builder role.
- **Group 3 (tool descriptions)**: the harness defines no API tools; not applicable.
- **`project-template/AGENTS.md`** carries no copy of the managed block — `/sync` appends it from the root file — so
  Part 2 item 4 needed no template edit.

## Counts

| Group | Fix | Flag | Keep |
|---|---|---|---|
| 1a pressure language | 3 (M1, M2, M3) | 2 (L1, L5) | 1 (`MUST-FIX` token) |
| 1c over-specification | 4 (H10, M5, M6, M7) | 1 (L4) | 4 (`/sync`, `/task-registry`, wrap-up/quality-gate, verify-deployment) |
| 1d fossils | 3 (H1, M4, M9) | 1 (L6) | 0 |
| 1g code ownership | 1 (H9) | 1 (L2) | 0 |
| 2 stale facts and conflicts | 7 (H2, H3, H4, H6, H7, H8, M8) | 1 (L3) | 1 (field incidents) |
| 3 tool descriptions | 0 | 0 | n/a |
| 4 sub-agent roster | 1 (H5) | 0 | 0 |
| keep-list 11 added text | 1 (M10) | 0 | 0 |
| **Total** | **20** | **6** | **6** |

## Part 2 decisions

1. **Delegation in `/build`** (`3f71f78`, its own commit for cost measurement). The session builds a slice itself by
   default and delegates for disjoint parallel slices or context risk; the rule states a sub-agent's cost first. The
   fresh-context reviewer in `/quality-gate` stays a dispatch.
2. **One rule for failed fixes; one builder** (`db0b9c6`). "When a fix fails twice, stop repeating it": escalate one
   tier (`ceiling (builder floor)` on Claude Code) or ask the user. `builder` replaces `backend-developer`,
   `frontend-developer` and `code-debugger` and takes the work type in the brief. Tiers stay as a cost policy.
3. **Outcomes over scripts** (`8a420a4`, `c537eae`, plus M7). `/build`, `/tidy` and `/verify-evidence` rewritten;
   `/sync` kept.
4. **Ownership** (`d483a3c`). `AGENTS.md` § *Changing Code*.
5. **Cautions** (`f163a2b`). `/memory-maintain` Phase 3.5 prunes cautions whose reason is gone and rewrites the rest
   with scope and reason; `/learn` writes them that way.

## Machine-side follow-up

`tests/test-pi-overrides-drift.sh` compares the repository's Pi overrides with the operator's own
`~/.pi/agent/settings.json`. That file now carries a `builder` override, added during this work after a backup. The
`backend-developer`, `frontend-developer` and `code-debugger` overrides stay there on purpose: projects still on
plugin 1.8.41 dispatch those names. Remove them once every project has synced past this release. `install.sh` now
names retired personas left in `~/.claude/agents/` and `~/.agents/agents/`. It prints a removal command only for a
file whose content matches a copy the template shipped, and tells you to keep even those until every project on the
machine has synced; a file it cannot verify is named and left alone, with no command.

## Follow-up changes after review

An independent review of `9b27a09` found places where the cleanup had loosened a safeguard, and stale text. These
commits are not audit findings; they restore or complete what the findings above changed.

| Review item | Commit | Change |
|---|---|---|
| 1. `/memory-maintain` confirmations | `f6bb723` | One rule covers every phase: a confirmation step is never archived or deleted, is carried verbatim through a merge, and is never weakened. |
| 2. Batch `fixed` marking | `b5592ad` | The coordinator names only the batch's own `verified` documents, checks the merged tree against the tested one (and re-runs the suite when they differ), and publishes through the record-only wrap-up with its PR gates. |
| 3. `/debug` Prove-It | `d784bbb`, `a6ec81b` | A failing regression test comes before any edit to source, on the inline and delegated paths and for issue intake; manual steps never replace it. |
| 4. Sync to existing projects | `41f8e7e`, `e27ca05` | `sync-template.yml` mirrors `.agents/agents`; a test syncs a project holding the old personas; `/sync` and the sync PR name the Pi and Codex prerequisites; the Codex policy resolves retired role names to `builder`. |
| 5. Install notices | `a2a0f77` | Retired personas are kept until every project syncs; no removal command for a file the installer cannot match to a shipped copy. |
| 6. `/build` inline path | `13a2688` | Blocker handovers and the UI approval recheck apply before the first inline edit, not only before a dispatch. |
| 7. Model routing | `a47830b` | The Planner-tier exceptions are named; after two failed attempts the next never runs on the model that failed; the session-viz mod recognises an escalated fix and keeps the retired names. |
| 8. Solo `fixed` marking | `b72588c` | Wrap-up marks only this branch's `verified` documents and names inherited ones. |
| 9. Stale `/build` descriptions | `bd71cd1` | README and four specs describe `/build` building in the session. |
| 10. This document | this commit | Counts at named revisions, the full list of edited specs, the `/sync` qualification and this section. |

A delta review of `72fdedf` tightened items 2, 3, 4, 5 and 7 further:

- A batch marks a bug `fixed` only when that bug's own regression test passes on the merged target (`5f67ab2`).
- A known fix from the learning store waits for the failing test (`809c3db`).
- The sync that brings `builder` is never auto-merged (`092eaa9`), and its test skips locally without rsync (`fddfc9f`).
- The Codex notice prints no removal command (`dcd19ac`).
- The escalation exception covers only `builder` and the retired `code-debugger` (`4190290`).
- The same-model ban starts after two failed attempts (`4a9fd15`).
- A malformed `[retired_roles]` successor is a policy error, not a crash (`c86cebd`).
