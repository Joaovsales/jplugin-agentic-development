# Review record: specs/standing-approval.md
> Run: 1 · general-purpose · dispatch a38226c8c95ed21e1 · spec d17cd93d202b

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 2 | readiness | MUST-FIX | 90 | manual | agent | applied | — |
| 3 | design | MUST-FIX | 90 | manual | agent | applied | — |
| 4 | zoom-out | SHOULD-FIX | 75 | manual | agent | applied | — |

## Report

~~~
review-nonce: 54f8758b0ceb6ad3791fd592ea9f12d9
What this proposes: The spec stops the harness asking the person again for approvals they already gave. Instead of adding an approval record, it puts a five-item stop list (paid spend, credentials or private data, destructive or outward steps, a change of scope, a change to a limit the person set) in one new reference, `.agents/references/asking-the-person.md`, which `/build`, `/debug`, `/verify-evidence`, `/refresh` and `/checkpoint` cite. Anything the person says mid-run that should outlast the turn is written as an append-only `> Owner:` line under the plan's `## Plan:` heading, where the newest line wins. The re-asks are removed: `/debug` Phase 0.5 no longer waits for confirmation, `/checkpoint` drops its y/n commit question, and `/verify-evidence` skips the "which verify-<app>" question when an Owner line answers it. Two headless `claude -p` runs on a fixture prove it: a resumed build asks nothing, and a paid step still stops.
How the existing system works, per this spec: Today the build prompt approves the whole plan, but skill text still asks again on retries, fresh contexts and resumes: `/debug` waits for confirmation, `/checkpoint` asks y/n, and `/refresh` writes chat-only decisions into the checkpoint's Open Questions. Every continuation (`/build`, `/refresh`'s and `/checkpoint`'s resumes, a rebuilt build prompt) reads the plan file. An unattended run records a step it cannot take as a `> Blocked:` line whose `needs:` field names who decides. A HOLD receipt is approved once per fingerprint in `/wrap-up-session`, and `/build`'s SKILL.md is 3 words under its 3,500-word limit.
comprehension: none
zoom-out: 1 finding
readiness: 2 findings
design: 1 finding

1. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/standing-approval.md:84 — The spec makes `> Blocked:` lines append-only, never edited or removed. In this repo, removing the line is the only way a slice gets unblocked. (lens: readiness)
  evidence: spec:84-86 "`> Tried:`, `> Blocked:` and `> Handover:` lines ... are append-only. A resume, an `> Owner:` line or a later pass adds a new line and never edits or removes an earlier one"; AC4 (spec:140) "the reference states they are append-only". Against: `.agents/skills/slice/references/plan-block.md:33-34` "A human unblocks the slice by deleting the line once the need is met." `slice.py` `has_blocked_line` (`.agents/skills/slice/scripts/slice.py:702-714`) counts a slice as blocked whenever its span holds any `> Blocked:` line, and has no notion of a later line clearing it.
  failure: In AC2's unattended path the run writes `> Blocked: ... needs: <paid call>`. The person then grants it with `> Owner: "up to five paid calls"`. `slice.py ready` still prints the slice as `blocked:` and its dependents as `waits:`. The new reference forbids deleting the line, so the slice can never resume. The builder has to choose between three things: weakening the rule for `> Blocked:`, teaching `slice.py` that an Owner line clears a block (slice.py is outside every Surface), or shipping a deadlock.

2. [MUST-FIX | confidence: 90 | autofix_class: manual | owner: agent] specs/standing-approval.md:133 — D8 targets `/refresh` and `/checkpoint` "as the #550 build (PR 616's plan) leaves them" and says "Both are merging now". PR 616 is only an open plan PR for #550 (`specs/tracker-owned-index.md`, `status: draft`, designed 2026-12-22), and no #550 build exists. PR 626 has already merged. (lens: readiness)
  evidence: spec:133 "`/refresh` and `/checkpoint` as the #550 build (PR 616's plan) leaves them ... Both are merging now"; build prompt spec:189 "keep the #550 build's edits to /refresh and /checkpoint". The GitHub REST API reports PR 616 as "Plan: the tracker is the task index under a declared GitHub provider", open and unmerged, branch `claude/project-thread-bf17z1`. That branch's spec lists `checkpoint/SKILL.md` and `refresh/SKILL.md` in its slice 4, which is not built. PR 626 is reported closed with merged=true.
  failure: The builder is told to keep edits that do not exist and to target file versions nobody has written. It either waits indefinitely for #550 to be built, or edits today's `/refresh` and `/checkpoint` and so collides later with #550 slice 4, which rewrites the same resume steps to read `task-registry list`.

3. [MUST-FIX | confidence: 90 | autofix_class: manual | owner: agent] specs/standing-approval.md:118 — The edge case stores Owner instructions in `tasks/checkpoint.md` under `## Owner`. D3 rejects the checkpoint for this purpose because every flush overwrites it, and the flush does overwrite it. (lens: design)
  evidence: spec:118-120 "the instruction goes into `tasks/checkpoint.md` under a `## Owner` heading, which both resumes read" vs spec:128 (D3) "The checkpoint is overwritten on every flush." `.agents/hooks/pre-compact.sh:85` `} > tasks/checkpoint.md`, which runs at `/refresh` step 1, at every `/build` task-boundary checkpoint and on PreCompact, and writes no `## Owner` section. No acceptance criterion covers this case, and `pre-compact.sh` is not in implementation_paths.
  failure: In a direct `/debug` run, the person's instruction (for example a new "no paid calls" limit) is written under `## Owner`. The next PreCompact or `/refresh` flush deletes it, and the resumed session crosses the limit or asks again. That is the exact failure this spec exists to prevent, and no test would catch it.

4. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/standing-approval.md:132 — D7 and slice 2 hand-roll a new `claude -p` harness at `tests/fixtures/standing-approval/run.sh`. The repo already has a `claude plugin eval` suite for exactly this resume-a-session question, with scaffolded fixtures, graders and a spend ceiling. (lens: zoom-out)
  evidence: spec:132 "Two headless `claude -p` runs on a fixture"; spec:173 Verify "`bash tests/fixtures/standing-approval/run.sh`". It already exists: `evals/resume/README.md` ("Does a fresh session pick the work up correctly from a bounded handoff ... (issue #589)", with `case.yaml`, `fixture.sh`, `graders/`, `prompt.md` per case, and `state.sh`). Also `.agents/skills/eval/SKILL.md:186-191`, which runs `claude plugin eval . --eval-dir evals/<suite> --scaffold --runs <N> --max-cost-usd <ceiling> --keep-temp --json` and arranges transcripts with `scripts/arrange-plugin-eval-results.py`.
  failure: The builder writes a second fixture builder, transcript reader and grader for "no question / no AskUserQuestion call / `> Tried:` unchanged", rather than adding cases beside `evals/resume/`. The new script also runs paid sessions with no `--max-cost-usd` bound, from a path under `tests/` that suite discovery and the next resume eval do not share.

## Not verified
- Whether `slice.py validate`, `link` or `ready` accept an unknown `> Owner:` blockquote between `> Spec:`/`> Issue:` and the first slice heading without refusing it. Only the Blocked and Issue regexes were read, not the whole header parser.
- Whether `/slice`'s in-place replacement of the plan block actually keeps extra lines under `## Plan:`. The replacement code path was not located.
- How `tests/test-lean-build-skill.sh` counts words. The 3,497 figure is `wc -w` on PR 626's `build/SKILL.md`.
- Whether AskUserQuestion can be called at all under `claude -p`. If it cannot, that half of AC1's check proves nothing.
- The local `master` (8a5b885) differs from `origin/master` (42089fd). Files were read from the working tree, and from `origin/claude/project-thread-pti0fu` for `build/SKILL.md`.
~~~
