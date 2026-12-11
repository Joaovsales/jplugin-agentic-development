# Lens: `comprehension` — can a fresh reader follow this spec?

**Question**: "Could someone who just joined this project say, in their own words, what this spec proposes and how the system it changes works today?"

Tag every finding from this lens `(lens: comprehension)`.

This lens runs first. Until both paraphrases below are written, open nothing
beyond the spec, `AGENTS.md` and `tasks/concepts.md`: the paraphrase tests what
the spec says, and a reader who has already read the code fills its gaps
without noticing.

## Paraphrase first

Write, in your own words and before any lens line, two lines of two to five
sentences each:

```text
What this proposes: <what the spec will change, and why>
How the existing system works, per this spec: <the current behaviour, as the spec describes it>
```

The author compares both with what the spec is meant to say; a wrong
paraphrase is itself a finding the author acts on. A section you cannot
paraphrase is a MUST-FIX on that section: a list of undefined terms does not
find a spec whose terms are all defined but whose parts do not connect, and the
paraphrase does.

## What to report

- **An undefined term.** Flag a term only when it is specific to this project
  and defined neither in the spec (inline, in an earlier section, or in a table
  it links) nor in `tasks/concepts.md`. You do not know this project; you do
  know software, so never flag a general engineering term.
- **Assumed prerequisites.** A step or workflow that assumes setup, an earlier
  command or a side effect the spec never states.
- **A vague explanation.** "The script handles this" with no statement of how,
  or a link that does not say what the reader will find there.

A section the spec leaves for the builder to infer is a readiness finding, not
a comprehension one: report it there.
