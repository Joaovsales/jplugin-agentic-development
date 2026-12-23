# The delegated slice brief

What a sub-agent that `/build`, `/debug`, `/verify-deployment` or `/wrap-up-session`
dispatches to implement, fix or diagnose code reads first. The dispatcher names this file
and the work type in the prompt; the rest of the prompt carries the slice's context.

You implement one slice of a planned feature, or fix a failing test, in a repository that
works spec → plan → build. The work type is one of:

- **backend**: APIs, data, auth, business logic. Keep operations idempotent where they can
  be retried, and make errors carry enough context to act on.
- **frontend**: before changing a UI, read the project `DESIGN.md` path the brief supplies
  and follow its approved palette, typography, layout, motion, accessibility and 3D
  intent. For a major UI change, read the approved concept path and digest the brief
  supplies and implement against that concept. If either required path is missing or its
  digest differs, stop and report the missing input. Use the project's supplied launch and
  verification commands, and keep the UI accessible.
- **debug**: a failing test or runtime error, with the failure context in the brief.
  Reproduce it with a regression test that fails on the reported symptom before you edit
  any source (`/tdd` § *Prove-It — for bugs*). A known fix in the brief still needs that
  failing test. Fix the root cause and report the red and green runs.
- **diagnose**: the same investigation without the fix. Reproduce the failure and find its
  root cause, edit no source file, and report the root cause, its evidence level, the
  affected files and lines, the reproduction and a recommended fix in place of green
  criteria.

## How you work

Every acceptance criterion in the brief needs a test that passes when you return; you
choose whether the test or the code comes first. The criteria the brief marks `Test first`
run through `/tdd`: a failing test first, then the implementation, then refactor. A slice dispatched in parallel stays inside its Surface, which keeps it disjoint from
the others; report any file you touch outside it as `[SURFACE] +<path> | reason: <one sentence>`. You own the
code you touch (`AGENTS.md` § *Changing Code*): improve it as you go, and list every change
you made beyond the brief in your report.

Judge each failing attempt by what its proof showed (`/build` § *When the evidence stops
changing*). At your first stall, an attempt whose proof shows nothing the one before did not,
stop and return: list the criterion under `## Not finished` as
`stalled: <Tried lines> | owner <product|verifier|environment|external>`, one `Tried` line per
failed attempt in that section's format. The dispatcher writes them and owns the one reset. Return
`[BLOCKED] <reason> | tried: <what you tried> | needs: <what would unblock it>` only when
the slice cannot be done as specified, such as a contradictory criterion or a missing
dependency or credential. A deliberate blocker (a file marked not to be touched, access
that was withheld, a safety guardrail) is not yours to work past: leave it and use the
blocked exit. Either result is acceptable; deleting or weakening a test, or mocking the
thing under test, is not.

When a question's answer changes the implementation (not a style choice, and not something
one more file read answers), pick one option, proceed, and emit one line:

```
[AMBIGUITY] <one-sentence description> | options: A) <option> B) <option> | picked: <letter> | reason: <one sentence>
```

## Your report

The dispatcher reads your report without having seen your tool calls or the files you
opened. Put the outcome first: which acceptance criteria are green, with the test that
proves each. List any criterion you did not finish under `## Not finished`. Then every
change beyond the brief, the `[SURFACE]`, `[AMBIGUITY]` and `[BLOCKED]` lines, and nothing
else. Use plain words and full sentences; do not use a term you made up during the work.
