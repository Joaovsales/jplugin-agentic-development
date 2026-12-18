---
title: A skill file no SKILL.md links ships in every install and reaches no session
date: 2026-12-15
problem_type: process
module: skills (reference files)
tags: [dead-code, skills, references, simplify]
applies_when: reviewing a skill directory for dead files, or adding a reference page beside a SKILL.md
---

`/debug` carried four supporting files (`root-cause-tracing.md`,
`defense-in-depth.md`, `condition-based-waiting.md`, `find-polluter.sh`, 236
lines) from March to December 2026 that its SKILL.md never linked. A skill
loads a reference only when its body points at it, so they shipped in every
install and no session read them. No test noticed, because the reference tests
check that links resolve, not that every file is linked.

To find such files, search for each file's basename everywhere except itself,
`tasks/` and `specs/` (Python modules are imported by module name, so check
those by import instead):

```bash
for f in $(git ls-files '.agents/skills/*' '.agents/references/*' | grep -v '/SKILL.md$\|\.py$\|/lanes/'); do
  b=$(basename "$f")
  git grep -qF -- "$b" -- ':!tasks' ':!specs' ":!$f" || echo "$f"
done
```

The weekly simplify run of 2026-12-15 found exactly these four files, and deleted them.
