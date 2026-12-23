# Plan block grammar

`/slice` writes one block per feature into its own file, `tasks/plans/<feature>.md`.
`/build` reads it top to bottom; `/wrap-up-session` reads its `> Spec:` line to reconcile
the spec against what was built.

```markdown
## Plan: <feature>
> Spec: specs/<feature>.md
- [ ] <feature> <!-- task-id: plan.<spec-id> -->

### Slice 1/<N> — <name>
- [ ] <name> — <delivers>
```

- The block links its feature exactly once: a `> Issue:` line, written when
  `--issue` is given or the spec's origin line names an issue, or one feature
  row carrying the id of a single dry-run `upsert --derive-id plan --spec
  <spec>`. The example shows the feature row; with an issue, the `> Issue:`
  line replaces it. Never both, never two of either, and the feature row
  always carries its id, and an `> Issue:` ref is one a provider can turn into
  a closing reference (a URL, `owner/repo#N`, `#N` or a bare number): `validate` reports a breach (exit 1), and `link` and
  `ready` refuse it (exit 2).
- The `- [ ]` row under each `### Slice` heading is the slice's header row:
  a name and what it delivers, no task id, no `(blocked-by:)`, no `TDD:`
  child. Blockers and the surface live once, in the spec's § Build Order
  table, and `/build` reads them there by slice number and name.
- A `> Blocked: <reason> | tried: <…> | needs: <…>` line under an open slice
  heading is `/build`'s record of a Builder's `[BLOCKED]` exit
  (`<this skill>/../build/references/harness-dispatch.md` § *Blocked exit*). `ready` prints
  that slice as `blocked: <n> <name>` and every open slice whose `Blocked by`
  chain reaches it as `waits: <n> <name> on blocked <m>`, never as `ready:`.
  A fenced example, or the line under an `[x]` header, is not a state. The slice
  is unblocked by deleting the line once the need is met: by a human, or by the
  session that reads an `> Owner:` line granting what `needs:` names. The
  `> Tried:` lines it summarised stay.
  The implicit slice in a flat block follows the same rule. All three fields
  must be nonempty; a malformed line makes `ready` refuse with exit 2.
- An `> Owner: "<the person's words>" | <YYYY-MM-DD> | supersedes <…>` line under
  the `## Plan:` heading carries an instruction the person gave during the run
  (`<this skill>/../../references/asking-the-person.md`). The newest wins, also over
  the spec's § Decisions row it names. `/slice` keeps every `> Owner:` line when
  it replaces a block in place.
- Slice names never start with `/` — Git Bash on Windows rewrites a leading
  `/name` into a path.
- `> Spec:` stands alone on its line. An existing `## Plan: <feature>`
  block with `[ ]` rows is replaced section by section, in place; a
  different feature is appended. Never two blocks for one feature:
  while one of them is open, `validate` reports a spec two blocks name (exit 1), and `link` and `ready` refuse it (exit 2); finished blocks are history.
- A `## Plan:` block with no `### Slice` headings is one **implicit slice**
  whose surface is the spec's `implementation_paths` frontmatter, so every
  plan written before slices existed still builds.
- A block with a `task-id:` marker on a slice header row is **legacy**: see
  § *Legacy block* below. No new block is written in that form.

## Legacy block

The one place this is stated; every other skill links here and keeps only the
action it performs itself.

A block is **legacy** when any slice header row carries a `task-id:` marker
(`<!-- task-id: … -->`): the slices were filed per row. `slice.py link` prints
`legacy` for it, testing only for that text on the header row, never for `TDD:`
children. `slice.py link --plans tasks/plans/` (no `--spec`) lists the state
of every block that names a spec.

| Step | Treatment |
|------|-----------|
| `/slice` | `validate` and `ready` accept it unchanged; no new block is written in this form |
| `/build` | pre-flight files nothing; each slice's `TDD:` rows ride in the delegation prompt and run through `/tdd`; only its rows are claimed through `/task-registry`; Slice Close fires when the last `TDD:` row passes; each `TDD:` row is marked `[x]` as it passes and, when unfinished, goes under `## Not finished`; an unfinished slice writes `unfinished: <rows>` in its handover; a header `[x]` with a `[ ]` child row is the forbidden state; the build report counts nested rows |
| `/debug`, `/tdd` | an open block whose rows carry a `TDD:` prefix runs like criterion rows |
| `/wrap-up-session` | keeps the per-row closure path: each slice header row carries its own task id and link |
| `/yolo` | resumes a legacy `TDD:` row like an open slice header |

**Sunset:** retire this section, the `legacy` link state and the per-row paths
above when no open plan file in `tasks/plans/` classifies as legacy.
