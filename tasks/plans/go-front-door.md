## Plan: /go — natural-language front door over lane playbooks
> Spec: specs/go-front-door.md
> Approved by direct `build specs/go-front-door.md` request on 2026-09-16 (spec is v2, design-reviewed; the plan gate is the spec itself).

[x] TDD: test-go-lanes.sh pins the skill, five playbooks, no frontmatter, and skill resolution in both trees -> author `.agents/skills/go/SKILL.md` (lane table, precedence, `[ROUTE]` format, one Iron Law) and `lanes/{investigate,fix,refactor,perf,babysit}.md`; mirror to `.claude/skills/go/` (AC1, AC2)
[x] TDD: test-go-lanes.sh pins fix chain == DEFAULT_ROUTINE_SKILLS["fix"], investigate never names /wrap-up-session, refactor/babysit name /plan or /debug before /build, no routine host or hook invokes /go -> playbook step wording that satisfies each pin (AC3)
[x] TDD: test-doc-conventions.sh pins the CLAUDE.md entry-point sentence + `/go` row, the README `/go` row, and the banner closing line -> edit CLAUDE.md § Workflow, CLAUDE.md skills table, README.md skills table, session-start.sh (banner lists /go first; closing line "Use /go <goal> to start, or continue from tasks/todo.md.") (AC4, AC5)
[x] Live proof: run `/go` three times (investigate; issue-referenced; refactor) and record each `[ROUTE]` line, the lane block shape, and where the chain stopped in tasks/e2e-log.md (AC6)
[x] Eval: /eval mode A triggerability on four boundary prompts (fix-vs-perf, refactor-vs-feature, investigate-vs-fix, babysit), N=2, result table in tasks/e2e-log.md; a miss is a cue defect fixed in the lane table (AC7)
[x] Verify: `bash tests/run.sh` fully green with output recorded; `/quality-gate` on all changed files (AC8)
