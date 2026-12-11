---
name: quality-gate
description: "The post-build review gate: run when all tasks in tasks/todo.md are done, before wrap-up or commit. One fresh-context reviewer reads five lenses — structure, deslop, security and load, APOSD design, test adequacy — and emits four-axis findings (severity, confidence, autofix_class, owner) with one line per lens; disputed findings go to a tie-break; then the affected tests and a quality receipt bound to the diff. Triggers on: 'review before I call it done', 'thorough review of what I just built', 'I finished the tasks, check the code', 'run the quality gate', 'post-build review'."
argument-hint: "[--scope <path> ...] [--parent <fingerprint>]"
---

# /quality-gate — Post-Build Quality Review

> **Dispatching sub-agents?** Apply `.agents/references/subagent-resilience.md` § *Dispatch checklist* first.

After all build tasks are complete, Phase 0's mechanical gate-integrity check
runs, then one fresh-context reviewer reads the diff through five lenses, the
builder applies or disputes its findings, a tie-break settles the disputes, and
the tests and the receipt close the run. This is the one review pass a diff gets — `/wrap-up-session` reuses its receipt instead of
reviewing again (`specs/quality-receipt-closure.md`).

## Scope

Determine files to review — **the gate's own file list**, which every phase uses:
1. If `--scope <path> ...` provided: review only those paths. `/wrap-up-session`
   passes the delta `receipt.py check` printed, with `--parent <fingerprint>`.
2. Otherwise: every file that differs between the merge-base and the working
   tree — committed, staged, unstaged and untracked, `tasks/**` excluded. The
   merge-base is the first field `receipt.py fingerprint` prints; call it with
   no `--base`, so the gate and wrap-up agree on one base:

   ```bash
   python3 .agents/skills/quality-gate/scripts/receipt.py fingerprint
   # <merge-base> <tree> <fingerprint>
   git diff --name-only <merge-base> -- . ':(exclude)tasks/**'
   git ls-files --others --exclude-standard -- . ':(exclude)tasks/**'
   ```

Skip: generated files, lock files, migration files, test fixtures.

---

## Finding Model

Every finding this gate produces or consumes carries the four axes of
`.agents/references/finding-model.md` § *Four axes*, written in its
§ *Emission format*, anchored by its § *Confidence anchors* and gated by its
§ *Gates*. That file is the one home of the anchors and the gates. Read it
before Phase 1, on every harness, in the lookup order *Claude Code Enhancements*
gives for the review dispatch. When it resolves nowhere, the gate stops before
Phase 1 with the refusal that paragraph gives.

### Apply Gate

Apply a finding in Phase 2 only when § *Gates* clears it — at
the least `gated_auto` **and** `confidence >= 75`; the home holds every rule.
Every other finding is reported with its `owner`, never dropped.

A `MUST-FIX` at `confidence` `50` is worth one verification attempt before you
report it: read the path it depends on. Evidence found → it is `75`+ and the gate
clears it. Refuted → say so, and drop it. Reporting an unverified `MUST-FIX`
onward makes the next gate solve a problem you were holding the context to solve.

A `MUST-FIX` that the gate will not auto-apply is still a `MUST-FIX`. Report it
under `owner` and let the caller's gate decide — do not downgrade it to make
the run come out clean.

---

## Phase 0 — Gate Integrity

**Mandate**: "Did this change edit the checks that judge it?" — mechanical, no reviewer.

```bash
python3 .agents/skills/quality-gate/scripts/gate-integrity.py --base <merge-base> [--spec <spec>]
```

`<merge-base>` is the one from *Scope*; pass the spec when the change has one,
so every slice's Surface may declare a protected file. The script compares each
protected file — the runners, the expected-failures list, CI and lint configs,
plus the `Protected paths:` globs below the `AGENTS.md` end marker, at the base
and now — with its blob at the base by content hash (`specs/gate-integrity.md`).
Each line it prints is a finding for `Reported, not applied`:

- `GATE_TAMPERED` is `[MUST-FIX | confidence: 100 | autofix_class: manual | owner: human]`,
  including an `AGENTS.md` line: a protection declared at the base was removed or retargeted.
- `EXPECTED_FAILURE_ADDED` is `[SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: human]`.
- `SKIP_ADDED` and `ASSERTION_DELETED` are pattern matches, so each starts at
  `[SHOULD-FIX | confidence: 50 | autofix_class: manual | owner: human]`: read
  its hunk once — a real skip or deletion rises to 75, and a marker that is test
  data inside a string is refuted and dropped with a word.
- `GATE_CHANGED` is `[NITPICK | confidence: 100 | autofix_class: advisory | owner: human]`:
  the Surface named the file.

Exit 3 means the check could not run in full: name it in `Not checked:`, never
report the phase clean.

---

## Phase 1 — Review

**Mandate**: "What is wrong with this diff?" — one reviewer in a fresh context,
five lenses, one output.

### 1.1 Mint the nonce

```bash
python3 .agents/skills/quality-gate/scripts/receipt.py nonce
# review-nonce: <32 hex>
# builder-canary: <32 hex>
```

Both lines land in your context. Put `review-nonce: <value>` in every reviewer
and tie-break prompt. Never put the canary in any prompt: it exists so that a
transcript carrying it proves the reviewer inherited your context.

### 1.2 Dispatch the reviewer

Dispatch the `code-reviewer` agent in a **fresh context**. A fork is never a
reviewer: it inherits the builder's conversation, which is exactly the prior the
review exists to keep out. The prompt carries:

- `review-nonce: <value>`, and the instruction to echo it as the output's first line;
- the seven items of `.agents/references/review-dispatch-contract.md` § *The seven items*:
  the diff, every relevant spec's path plus its acceptance criteria verbatim (or
  `no spec — <reason>`), the closed `tasks/todo.md` entries, the `[AMBIGUITY]`
  batch (the plan file's `> [AMBIGUITY]` lines in `tasks/plans/<feature>.md` when a build
  persisted them, else this run's lines) and `TODO(shortcut):` markers (or
  `deferrals: none`), the introduced-only boundary, and the § *Emission format* of
  `finding-model.md`, pasted verbatim;
- **the gate's own file list** from *Scope*, and the test files that cover it;
- the five lens files to read, in this order:
  `.agents/skills/quality-gate/references/lens-structure.md`, `lens-deslop.md`,
  `lens-security.md`, `lens-design.md`, `lens-tests.md`.

Share intent, withhold conclusions: no finding, verdict or worry of yours goes
into the prompt.

### 1.3 The output contract

`receipt.py write` refuses a review output that breaks it:

```
review-nonce: <value>
structure: none
deslop: 2 findings
security: none
design: 1 finding
tests: none

1. [SHOULD-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] x.py:12 — ... (lens: deslop)
  evidence: ...
  failure: ...
```

- One line per lens, each on its own line, even when it reports `none`, all
  before the first finding.
- Every finding numbered, and tagged with the lens that found it, `(lens: <name>)`.
- Each lens line's count equals the findings tagged with that lens.

Save the reviewer's final message to `review-1.md` beside the outcome (*Phase 5*).
Record the harness's dispatch id and the path of the reviewer's own transcript
(on Claude Code, `~/.claude/projects/<project>/<session>/subagents/agent-<id>.jsonl`).

### 1.4 Depth knob: a second pass

For a high-risk diff, dispatch a second `code-reviewer` the same way, in its own
fresh context, with the same prompt. Merge its findings with the first pass's and
deduplicate them: two findings on the same `file:line` with the same defect are
one finding. A finding keeps its pass-qualified id, `1.3` or `2.1`. Two passes
are the most the receipt accepts.

### 1.5 Inline review

When the harness has no sub-agent dispatch, read the lens files yourself and
write the output in the same contract. Record `"dispatch": "inline"` with the
reason. An inline review is one context grading its own work: the receipt
derives at least HOLD for it, and only the owner's `receipt.py approve` makes it
valid. Never approve it yourself.

---

## Phase 2 — Apply and Dispute

**Mandate**: "Which findings change the tree?" — the builder's only edits.

Apply each finding the **Apply Gate** clears, then run the affected tests;
revert any fix that breaks them. Every other finding goes to `Reported, not
applied` with its `owner`.

A finding you believe is wrong is **disputed**, never silently dropped: record
its id and a written reason, one per finding. An undisputed finding you do not
apply stays in `unresolved`.

**No phase after 2 edits the tree.** Phase 2's applied fixes are the last edit;
Phases 3 to 5 only observe, so the receipt describes exactly the tree that was
reviewed.

---

## Phase 3 — Tie-break

**Mandate**: "Who is right about a disputed finding?" — runs only when Phase 2
disputed one.

Dispatch the `critic` agent in a fresh context, never a fork, with the
`review-nonce:` line, the disputed findings verbatim, each dispute's reason, and
the code they cite. Nothing else: the undisputed findings are not its business.
It answers one line per disputed finding:

```
1.3: UPHOLD — <why>
2.1: REJECT — <why>
```

An upheld finding goes back to Phase 2's rule: apply it if the Apply Gate clears
it, else it stays in `unresolved`. A rejected finding is dropped, and the receipt
refuses it in `unresolved`. Save the tie-break's output and record its dispatch
id and transcript, as for the reviewer.

---

## Phase 4 — Tests

**Mandate**: "Is the reviewed tree green?" — evidence for the receipt, run once
after every fix has landed.

Run the project's `Affected tests:` command (below the `AGENTS.md` end marker,
`{base}` replaced by the merge-base from *Scope*) through the cache:
`.agents/skills/build/scripts/cached-suite.sh -- <affected-test command>`. With
no declaration, run the test files that cover the gate's file list. Record
`{"command": "<command>", "exit": <status>, "tree": "<tree>"}`, where `"tree"`
is the second field `receipt.py fingerprint` prints immediately before the run.

A failure here is a red `tests` record that the receipt turns into STOP —
never a silent fix. Fixing it is a new edit, and a new edit means a new gate
run on the new tree. This phase never runs the full suite: `/wrap-up-session`
§ *Full suite* owns that, through the same cache.

## Phase 5 — Receipt

**Mandate**: "What exactly was reviewed, and what was left?" — a receipt bound
to the diff, which `/wrap-up-session` checks instead of reviewing again.

Write the outcome JSON, the review outputs and the transcripts' paths under the
git common dir, never in the worktree (a file there would change the fingerprint
it describes), then mint the receipt:

```bash
outcome="$(git rev-parse --path-format=absolute --git-common-dir)/quality-receipts/outcome.json"
python3 .agents/skills/quality-gate/scripts/receipt.py write --outcome "$outcome" [--parent <fingerprint>]
```

| Outcome field | Value |
|---------------|-------|
| `review` | `{"dispatch": "dispatched" \| "inline", "reason"?, "passes": [{"agent", "dispatch_id", "transcript", "output"}], "disputes"?: [{"finding", "reason"}], "tiebreak"?: {"agent", "dispatch_id", "transcript", "output"}}` — `reason` is required when inline; an inline pass needs only `agent` and `output` |
| `unresolved` | every finding in `Reported, not applied`, four-axis, with `location` (`file:line`), `summary` and, when it came from the review, its `id` |
| `tests` | Phase 4's record |
| `scope` | `"full"`, or the `--scope` path list — which requires `--parent <fingerprint>` |

`receipt.py write` checks the evidence before it writes: each dispatched
transcript exists, carries this branch's review nonce and **not** the builder
canary; each output keeps the contract and its lens lines appear in the
transcript; every dispute has a tie-break decision. It records each pass's agent,
dispatch id, the output's and transcript's sha256 and the per-lens counts.

The gate never supplies a verdict: `receipt.py` derives it from `unresolved`,
`tests` and the review dispatch, and ignores a `verdict` key. On exit 2 the
receipt was refused and nothing was written — report `Receipt: none —` with its
stderr. The caller treats that as a stale receipt, never as GO. `write` and
`check` print `receipt: inline review — <reason>` for an inline review — and, on
a delta receipt, for each ancestor's, ending `(inherited from <fp8>)`.

## Claude Code Enhancements

Dispatch the reviewer with the Agent tool, `subagent_type: code-reviewer`, and
the tie-break with `subagent_type: critic`. Both are Ceiling tier: pass no
`model`, so they inherit the session model. Never pass `subagent_type: fork`.
The Agent tool's result names the agent id; the transcript is
`subagents/agent-<id>.jsonl` under the session's project directory.

**Item 7 is read, not remembered.** Before dispatching, resolve `finding-model.md` in
order — the project's `.agents/references/`, then `${CLAUDE_PLUGIN_ROOT}/.agents/references/`
on Claude Code (the skill body and the reference then come from the same plugin version),
then `~/.agents/references/` on Pi and Codex — and paste its § *Emission format* into the
prompt verbatim. When all three are missing, stop before dispatch:
`review dispatch refused: finding-model.md not found in .agents/references/, ${CLAUDE_PLUGIN_ROOT}/.agents/references/, ~/.agents/references/ — run /sync`. Never dispatch a reviewer with no output format.

---

## Task Reporting

Findings that outlive this run belong on the task, not in the transcript. When
the project tracks tasks externally, report them through `/task-registry`
(comment on the task) rather than calling a provider directly. Findings that were
auto-applied need no report; the ones that matter here are `owner: human` and
`owner: release`.

## Output

```
══════════════════════════════════════════
  QUALITY GATE — [N] files reviewed
══════════════════════════════════════════

What this change does: [two or three sentences]
Load assumed: [who and how many run this] (source: [path | none found])

Phase 0 — Gate Integrity: [clean / N findings / not checked — <reason>]

Phase 1 — Review: [dispatched code-reviewer <id> / 2 passes <id>, <id> / inline — <reason>]
  structure: [none | N findings]   deslop: [...]   security: [...]   design: [...]   tests: [...]

Phase 2 — Applied: [N fixes — list with file:line and finding id]   Disputed: [ids | none]
  Tests: [PASS / FAIL — N reverted]

Phase 3 — Tie-break: [critic <id>: 1.3 UPHOLD, 2.1 REJECT | not run — no dispute]

Phase 4 — Tests: [<affected-test command> exit N on tree <tree8>]

Reported, not applied: [N findings, numbered]
  1. [SEVERITY | confidence | autofix_class | owner] file:line — description. If skipped, [consequence].
     failure: [the input or situation, and the wrong result]

Receipt: <GO|HOLD|STOP> <fp8> policy <qg1-xxxxxxxx> [parent <fp8>]
   or:   Receipt: none — <receipt.py stderr>
Verdict: <GO|HOLD|STOP> — the receipt verdict, restated
Lean: -<N> lines possible [only when a structure or deslop finding held back a removal]
Not checked: [what mattered but could not be read or run | none]

══════════════════════════════════════════
```

The human layer — the opener, the numbering, `Lean:` and `Not checked:` — is
presentation only. Each `Not checked:` item reads `not checked: <check> — <reason>`: a check
that did not run is never reported as clean, and never omitted. `Lean:` sums the lines that the
structure and deslop findings in `Reported, not applied` would remove; applied
removals are already in the diff. `Verdict:` restates what `receipt.py` derived
and never makes a new decision; with no receipt it reads `Verdict: none — no
receipt`. Nothing here waits for an answer.

The `Reported, not applied` line is not optional. A finding the Apply Gate held
back is the one most likely to be lost, and an output that lists only what was
fixed reads as though nothing else was found.
