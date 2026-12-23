---
name: learn
description: Extract durable learnings from the current session and persist them as typed documents in tasks/solutions/.
argument-hint: "[--cleanup]"
disable-model-invocation: false
harness: universal
---

# /learn — Capture Session Learnings

Extract durable learnings from this session and persist each as a typed document
under `tasks/solutions/<category>/<slug>.md`, plus one narrative entry in
`tasks/history.md`. The schema, `problem_type` enum, and category map live in
`tasks/solutions/README.md` — documents must validate against it
(`tests/test-solutions-schema.sh` enforces this in the template repo).

## Steps

Write or update one cited document per durable learning. Most sessions
yield zero to three.

### 1. Find the Learnings
Look back over the session (`git log --oneline -10`, the active plan, the
corrections the user made, the surprises) for what would prevent a future
mistake or speed up future work: a mistake and its root cause goes on the
**bug track**; an approach, decision, edge case or workflow pattern goes on the
**knowledge track**. A one-off observation with no reuse value is not a learning.

A rule or caution ("never…", "always…", "ask before…") is written with its scope
and its reason — which situation, why, and what exception is allowed — and only
when it would help most future sessions, not just the one that hit the problem:
an unscoped caution outlives its reason and makes later sessions hold back work
they could do (`/memory-maintain` § *Phase 3.5 — Cautions* prunes the ones that do).

### 2. Ground Every Claim
A claim about how code behaves must be **verified against the tree and cited as
`file:line`**, or softened and attributed ("this session observed…"). Cite PR
numbers, not bare commit SHAs — rebase and squash merges rewrite SHAs. A learning
with no verifiable code claim goes on the knowledge track with its claims
attributed to the session rather than stated as fact.

### 3. Update Before You Add
grep `tasks/solutions/` frontmatter (`problem_type`, `module`, `tags`) for a
document that already teaches the same lesson on the same track, and update it
in place; when it is wrong, correct it and say so, never add a contradicting
sibling. A related document, or one on the other track, is cross-linked, never
merged. Anything else is a new document.

### 4. Write the Documents
Create `tasks/solutions/` (and the category directory) if absent — first write
bootstraps the store. Filename is a stable ASCII kebab-case slug from the title;
**the date goes in frontmatter, never in the filename**. Frontmatter per track:

- both tracks: `title`, `date`, `problem_type`, `module`, `tags`
- bug track: `symptoms`, `root_cause`, `resolution`
- knowledge track: `applies_when`

A document with an inferred or missing required field gets `needs_review: true`
so `/memory-maintain` sweeps it later.

### 5. Append the Session Entry to `tasks/history.md`
The narrative log records what happened, not learnings:

```
### [YYYY-MM-DD] — [2-3 word summary]
- Key changes: [bullet list of what was built/changed]
- Learnings captured: [links to the tasks/solutions/ documents, or "none"]
```

### 6. Capture New Concepts (side effect — never a separate prompt)
If a learning surfaced project-specific vocabulary — an entity, named process,
or status term whose meaning is local to this project — add it to
`tasks/concepts.md` under the matching section, keeping the entry format
(`- **term** — definition.`, alphabetical). A term that already exists gets its
definition refined in place, never a duplicate bullet. Standard industry terms
do not qualify — `/memory-maintain` prunes them.

Read the session's spec too (the plan's `> Spec:` line): a project-specific
term the spec uses that `tasks/concepts.md` lacks is added the same way. No
interview writes the glossary; this is where its terms arrive.

If `tasks/concepts.md` is absent (project predates the seed), recreate the
template seed in full — the format header, a `> Sweep: pending` marker line,
the `## Harness vocabulary` section **with its six entries** (tier, gate,
register, drift, ceiling, store — Phase 0 sweeps only the project's own
material and will not refill them), and the `## Project vocabulary` section —
so the next `/memory-maintain` run still performs its one-time bootstrap sweep
and later writers find the sections they file under.

Most sessions surface no new vocabulary; write nothing in that case.

### 7. Confirm
Reply: "Learnings captured: [N] documents in `tasks/solutions/` ([updated/created]), history entry appended[, [M] glossary terms added/refined]."

---

## Optional: `--cleanup`

When invoked as `/learn --cleanup`, after completing Steps 1–7, run a folder sweep to surface legacy or unused files for archival.

For each directory that has accumulated session artifacts:
1. List all files and check creation dates via `git log --follow --oneline -- <file>`
2. Flag files that:
   - Were created more than 30 days ago and have never been read in recent sessions
   - Are referenced by no current spec, task, or source file
   - Appear to be one-off experiments (scratch files, test outputs, temporary logs)
3. Propose archival:
   > "These files appear unused: [list]. Archive to `archive/` or delete? (archive/delete/keep each)"
4. Act on user response. Do not delete without confirmation.

Skip: `tasks/`, `specs/`, `.claude/`, `.agents/` — these are always kept.
