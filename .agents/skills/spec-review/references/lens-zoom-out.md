# Lens: `zoom-out` — is this the simplest change that solves the problem?

**Question**: "Does this spec solve the root problem with the least new machinery, reusing what the repository already has?"

Tag every finding from this lens `(lens: zoom-out)`.

## Search before you report reuse

Before any reuse finding, search the tree (Grep and Glob) for an existing
helper, script, skill or pattern that does what the spec proposes to build. A
reuse finding names the path and line of what already exists: a duplicate you
can name is confidence `100`, a suspicion is `50`.

## Judge against the Code Economy ladder

`AGENTS.md` § *Code Economy* is the standard. Walk its seven rungs against each
new component the spec proposes and report the first rung the spec skips:

1. **Necessity (YAGNI)** — a feature, knob or abstraction no acceptance
   criterion asks for, or one built for a speculative future need.
2. **Existing code** — a helper, type or pattern already in this repository.
3. **Standard library** — before a hand-rolled equivalent.
4. **Native platform** — the OS, runtime or browser primitive.
5. **Existing dependency** — before a new one.
6. **One line** — a correct one-liner exists.
7. **Minimal viable code** — the least code that satisfies the criteria.

## What else to report

- **A symptom fix.** The spec patches where a defect shows, not where it starts,
  or diverges from the design the repository's own documents describe.
- **Premature complexity.** Caching, queues, extra stores or extra passes with
  no measured need named in the spec.
- **Altitude drops.** Helper names, loop variables or pseudocode in a section
  that should state interfaces, ownership and data flow.
- **A dead end.** A coupling that blocks the next obvious change, or a
  speculative interface built now to avoid one.

`evidence:` quotes the spec line and the repository line that already provides
or contradicts it.
