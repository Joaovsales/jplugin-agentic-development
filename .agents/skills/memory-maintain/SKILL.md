---
name: memory-maintain
description: Sweep the typed learning store (tasks/solutions/) — resolve needs_review documents, merge duplicates, prune stale or contradicted entries and cautions whose reason no longer holds. Run on demand, when the store feels noisy or the banner shows needs_review documents or a pending glossary sweep.
harness: universal
---

# /memory-maintain — Learning Store Maintenance

Keep the typed learning store healthy: resolve `needs_review` documents, merge
duplicates, prune stale content, correct contradicted claims. The store schema
and category map live in `tasks/solutions/README.md`.

Run it on demand: when the session banner counts `needs_review` documents or a
pending glossary sweep, when retrieval keeps returning near-duplicates, or after
a burst of `/learn` writes.
Each run does Phase 0 when `tasks/concepts.md` asks for it, then Phases 1–4.
An absent or empty store with no pending glossary marker has nothing to do:
say so in one line and stop.

## Confirmation steps survive every phase

A confirmation step for a risky or irreversible action — deleting data, force-pushing,
publishing, spending money, writing outside the repository — is often the only thing
standing between an agent and a destructive command, so it outlives every phase below:

- **Never archived or deleted.** A document or glossary entry that carries one stays in
  the active store even when Phase 1 finds it ungroundable, Phase 3 finds it stale or
  Phase 3.5 finds its other cautions gone; archive only the parts around it.
- **Carried through every merge.** A merge copies the confirmation verbatim into the
  document it keeps before the sibling is deleted, and the merge note names it.
- **Never weakened.** A rewrite may add the scope and the reason; it never narrows the
  actions or situations that trigger the confirmation, never turns "ask" into "may
  skip", and never adds an exception the original did not grant.

When unsure whether a line is such a confirmation, treat it as one.

## Phase 0 — Glossary Bootstrap Sweep (one-time)

Runs only while `tasks/concepts.md` carries a `> Sweep: pending` marker line.
If the marker reads `Sweep: done` or is absent entirely, this phase is a no-op —
never launch a repo-wide sweep on a file that does not ask for one.

1. Sweep the project's own material for vocabulary: README, `specs/`, docs, and
   domain identifiers (model/schema/module names). Admit a term by the same test
   pruning uses: project-specific meaning only — an entity, named process, or
   status term whose meaning is local to this project. Standard industry terms
   never qualify.
2. Write the admitted terms in the glossary's entry format
   (`- **term** — definition.`, alphabetical within section), refining in place
   any term that already exists — never a duplicate bullet.
3. Only after the entries land, flip the marker line to `> Sweep: done YYYY-MM-DD`
   and drop the seed's "(While pending, …)" explanatory note — it describes a
   state the file is no longer in. An interrupted sweep therefore re-runs whole
   on the next invocation, and refine-in-place keeps the re-run idempotent.

A near-empty project yields few or no terms; write what qualifies and flip the
marker anyway — no "nothing found" noise.

## Phase 1 — Resolve `needs_review` Documents

For every document carrying `needs_review: true` (migration output and flagged
/learn writes):
- Fill the missing track-required fields from evidence: read the files named in
  `module`, the PRs cited in the body, and git history. Bug track needs
  `symptoms` / `root_cause` / `resolution`; knowledge track needs `applies_when`.
- Repair migration placeholders the same way: replace `module: general` with the
  real module when evidence names one, replace generic `[migrated, ...]` tags
  with retrieval-worthy ones, and complete a `derive_title`-truncated title
  (fix the `title:` field only — the filename slug stays stable so inbound
  cross-links survive).
- A claim you can verify against the tree gets cited as `file:line`; one you
  cannot is softened and attributed (grounding rule, see /learn).
- When the fields are complete, remove the `needs_review: true` line.
- If the document cannot be grounded at all (source vanished, no evidence),
  move it to `tasks/archive/solutions/` — never delete — unless it carries a
  confirmation step (§ *Confirmation steps survive every phase*).

## Phase 2 — Deduplicate

For each pair of documents with overlapping `module`/`tags`, merge only when
both teach the same lesson on the same track, the test `/learn` § *3. Update
Before You Add* applies at write time; a document on the other track is
cross-linked, never merged. Keep the more specific document, fold in unique
detail, note `[merged from <slug>]` in the body, and delete the emptied
sibling's file only after its content, every confirmation step included, is
fully absorbed. Fix any
inbound cross-links. When in doubt, keep separate.

## Phase 3 — Prune Stale and Contradicted Documents

For each document:
- **Stale**: older than 90 days (frontmatter `date`) AND its key terms are
  referenced by no current spec, task, or source file AND it names deleted
  files, removed features, or superseded approaches. All three must hold — never
  prune on age alone. Move stale documents to `tasks/archive/solutions/`, except
  one that carries a confirmation step, which stays.
- **Contradicted**: the tree no longer behaves as the document claims (spot-check
  `file:line` citations). Update the document to the current truth and note the
  correction — never leave a contradicting sibling, never silently drop it.

## Phase 3.5 — Cautions

Notes collect cautions over time — "never retry X", "always ask before Y", "do not
touch Z" — many written after one bad session, some by the model itself. The model
follows them closely, so a caution whose reason is gone makes it ask for approvals
it does not need or hold back routine work. For each document in the store, and
each entry in `tasks/concepts.md`, that states an absolute rule or a caution:

- **Reason gone** — the file, tool, model behaviour or incident it guarded against
  no longer exists or no longer reproduces (check the tree, the cited `file:line`,
  the tool's current behaviour): remove the caution, and archive the document to
  `tasks/archive/solutions/` when the caution was all it said.
- **Reason holds** — rewrite the rule to carry its scope and its reason: which
  situation it covers, why, and the exception the person in charge can approve
  ("retry a busy tool call; never retry a rejected push — it hides a conflict").
  Name the steps that need no approval rather than leaving them implied.
- **Unsure** — keep it and name it under `Cautions:` in the output, with one line on what
  would settle it, for the person running the sweep. Not a `needs_review` flag: Phase 1
  clears that once the document's fields are complete, without reading the caution.

A confirmation step for a risky or irreversible action is never pruned here either; at
most it gains its scope and reason, under § *Confirmation steps survive every phase*.

## Phase 4 — Store Hygiene

- Every document validates against the schema (`tasks/solutions/README.md`):
  required frontmatter, known `problem_type`, category directory matching the
  map, no dates in filenames. Fix violations in place.
- Documents still carrying the migration's `module: general` placeholder — even
  ones no longer (or never) flagged `needs_review` — get the Phase 1 placeholder
  repair when evidence names a real module; otherwise leave them and move on.
- `tasks/history.md` stays a narrative log: any learning prose that leaked into
  it is extracted to a typed document and cross-linked, matching how the
  migration handled `- Pattern:` bullets.
- `tasks/concepts.md` stays a glossary, not a catch-all: prune any entry whose
  term has a standard industry meaning — a common word stays only if its
  definition states the local twist. Keep entries alphabetical in the
  `- **term** — definition.` format.

## Output

```
══════════════════════
  STORE MAINTAINED
══════════════════════
Documents: [N total across M categories]
needs_review: [N resolved, N remaining, N archived as ungroundable]
Duplicates: [N merged]
Stale/contradicted: [N archived, N corrected]
Cautions: [N removed, N rewritten with scope and reason, N flagged]
Schema violations fixed: [N]
Glossary: [swept: N terms | N pruned, N kept | no change]
══════════════════════
```
