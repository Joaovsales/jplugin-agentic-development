---
title: Check a quality receipt with the receipt script that wrote it
date: 2026-12-22
problem_type: tooling
module: .agents/skills/quality-gate/scripts/receipt.py; /wrap-up-session § Quality receipt
tags: [quality-gate, receipt, policy-hash, wrap-up]
applies_when: a branch edits a file the gate's policy hash covers (finding-model.md, review-dispatch-contract.md, a lens file) and wrap-up checks the receipt
---

## What happened

On the tracker-owned index build (2026-12-22) the gate wrote its receipt with the
installed skill's `receipt.py` (`~/.jplugin/.agents/skills/quality-gate/scripts/`),
policy `qg1-3b2c637d`. The branch had edited `references/finding-model.md` and
`references/review-dispatch-contract.md` in its doc sweep. Running the repository's
own copy, `.agents/skills/quality-gate/scripts/receipt.py check`, printed
`receipt: stale policy-changed`, because `policy_hash()` hashes the files beside the
script it runs from (`POLICY_FILES`, receipt.py:72), and the branch's copies differ.
The installed script printed `receipt: valid GO`.

## Rule

Run `receipt.py check` from the same install that wrote the receipt: the skill's
`<this skill>/../quality-gate/scripts/receipt.py`, as `/wrap-up-session` names it.
A `policy-changed` from the repository copy on a branch that edits a policy file is
the branch's own edit, not a gate change, and does not need a second gate run.
