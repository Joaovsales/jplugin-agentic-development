---
implementation_paths:
  - .agents/skills/quality-gate/references/lens-feedback.md
  - .agents/skills/quality-gate/scripts/feedback-probe.py
  - .agents/skills/quality-gate/scripts/review_evidence.py
  - .agents/skills/quality-gate/scripts/receipt.py
  - .agents/skills/quality-gate/references/reviewer.md
  - .agents/skills/quality-gate/SKILL.md
  - tests/test-feedback-lens.sh
  - tests/fixtures/feedback-lens/**
---

# Spec: the feedback lens in `/quality-gate`

Origin: the maintainer's request to turn four findings of a study of Oppi, a plugin
for the Pi harness, into a review lens. The study's thesis is that much agent failure is
feedback design, not model intelligence. Its figures were not re-checked here, and no
Oppi code or text is used.

## Behavior

The gate's one reviewer reads a sixth lens, `feedback`. For each tool, command, hook or
sub-agent boundary the diff touches, it asks what comes back to the calling agent on four
paths. A finding is an uninformative return:

| Path | Uninformative | Informative |
|------|---------------|-------------|
| success | a bare status word, or a missing diff | the diff |
| truncation | the start of the output kept, its end lost | the start cut, the end kept |
| timeout | a process the agent started and needs was killed | that process still runs |
| wrong argument | the expected argument or its values unnamed | both named |

`feedback-probe.py` runs a command on one path and prints the verdict. A finding cites
that run, or another command or test, as its reproduction.

## Inputs

- `feedback-probe.py success --changes FILE | truncation --full FILE | timeout --port N |
  wrong-argument --argument NAME [--accepts V ...]`, each with an optional
  `--limit SECONDS`, then `-- <command>`. The command inherits stdin and the directory.

## Outputs

- One verdict line, the command, and the last lines it returned. Exit 0 `QUIET`,
  1 `FIRES`, 2 `NOT JUDGED`.
- A `feedback:` line in every review output, which `receipt.py write` requires.

## Edge Cases

- The command never reaches the path (it changed nothing, cut nothing, refused nothing, or
  no server ever answered): `NOT JUDGED`, never `QUIET`.
- A server left running holds the command's stdout open: output goes to a file, so the
  probe returns when the command does.
- The command cannot start, or outlasts `--limit`: `NOT JUDGED`.
- The last line of an output (`}`, `done`) can also occur near its start, so the end is
  judged by the fewest last lines that occur only once. When the last ten repeat:
  `NOT JUDGED`.
- A hook replies in JSON, alone or beside a log line: the probe reads the strings inside it.
- A command that exits 0 on the timeout path did not time out: `NOT JUDGED`.
- A changed line that appears only inside a longer word does not count as shown.
- A dispatch or a process with no port cannot be probed: the finding needs another
  reproduction, or the path is listed under `Not checked:`.

## Decisions

| # | Decision | Status |
|---|----------|--------|
| D1 | A lens of the existing reviewer, not a new reviewer, phase or skill | settled |
| D2 | The check is a script with paired fixtures; the lens file holds only what a script cannot decide | settled |
| D3 | No reproduction means no finding at any confidence, stricter than the other lenses, because the probe makes one cheap | settled |
| D4 | The timeout probe watches a port, not a pid: one check that works on Linux, macOS and Windows | settled |
| D5 | The probe is one of the receipt's policy files, so a change to it stales a receipt as a lens change does | settled |
| D6 | `receipt.py` takes the lens set from `review_evidence.LENSES` instead of repeating it | settled |

## Acceptance Criteria

- [x] AC1: on each of the four paths the probe exits 1 for the uninformative fixture and 0 for its informative twin.
- [x] AC2: the probe exits 2 when the command never reached the path.
- [x] AC3: `receipt.py write` refuses a review output with no `feedback:` line, and SKILL.md, the reviewer's brief and the lens files name the same set of lenses.
- [x] AC4: the lens's prose is in a reference file; `AGENTS.md` and the skill descriptions do not grow.
