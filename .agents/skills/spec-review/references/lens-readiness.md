# Lens: `readiness` — can a fresh build session build this without deciding anything?

**Question**: "Could a `/build` session that has read only this spec write the code on the first attempt, without guessing, asking, or making a design choice?"

Tag every finding from this lens `(lens: readiness)`.

The zero-decision rule: the spec leaves no design choice to the builder. A
choice the builder must make — a signature, a file name, an error's wording, how
an edge case behaves, which of two readings a sentence means — is a finding.

## Check every claim against the tree

- **Every path and symbol the spec says exists**: open it. A path, function,
  line number or behaviour the code contradicts is a MUST-FIX quoting both the
  spec line and the repository line.
- **Do not report a path the spec marks `NEW`**, or lists only as a path to
  create (an Implementation Paths entry, a Surface glob, a "the change adds"
  sentence): it is meant not to exist yet.

## Check the build order

When the spec carries § Build Order, read its plan file, `tasks/plans/<feature>.md`,
too, and report:

- **A slice whose Surface cannot deliver its criteria**: a criterion that needs
  a file outside the slice's Surface.
- **A slice whose Verify does not run a test its criteria name**.
- **A blocker that is out of order**: a slice that needs a later slice's work.

## What else to report

- **A choice left to the builder**, as above, quoting the sentence that leaves
  it.
- **A vague step**: "update the planner" where the spec should say which step,
  which file and what the new text must state.
- **A missing test plan**: a criterion with no test a builder could write
  first.

`evidence:` quotes the spec line and, for a contradicted claim, the repository
line that contradicts it. `failure:` names what the builder does wrong because
of it.
