---
title: A file a skill script reads at runtime lives in the jplugin root
date: 2026-12-22
problem_type: architecture-decision
module: .agents/references/jplugin-theme.css, .agents/skills/visual-plan/scripts/plan_page.py, .agents/skills/visual-recap/scripts/visual-render.py, install.sh, scripts/install-codex.sh
tags: [distribution, install, pi, codex, jplugin-root, runtime-asset]
applies_when: a skill's script opens a file by a path relative to its own location, especially one outside .agents/
---

## The rule

Claude Code runs skills from the plugin, which is the whole repository. Pi and
Codex run them from `~/.agents`, which `install.sh` and
`scripts/install-codex.sh` fill with `.agents/` only (skills, references, hooks,
git-hooks). So a script that reads a file outside `.agents/` works in the
template and on Claude Code, and fails on every Pi and Codex machine.

Put a shared runtime asset under `<jplugin root>/references/` (resolve it as
`Path(__file__).parents[2] / "references" / ...` from `skills/<skill>/scripts/`),
and cover it with an install test that runs the installed script, not only one
that checks the file was copied.

## What happened

#283 found the visual-plan theme at `design/plan-theme/plan.css`, read through
`HERE.parents[3]`. From `~/.agents/skills/visual-plan/scripts` that resolves to
`~/design/...`, so visual-plan could not render on Pi or Codex, and no test
noticed: `tests/test-syncable-paths.sh` scans skill documents, not the paths a
Python script builds. The theme moved to `.agents/references/jplugin-theme.css`,
and `tests/test-codex-install.sh` now renders a plan and a recap from the
installed tree.
