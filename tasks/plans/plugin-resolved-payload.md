## Plan: Run harness files from the install
> Spec: specs/plugin-resolved-payload.md
> Issue: #509

### Slice 1/4 — Skill-relative paths
- [x] Skill-relative paths — skill, reference, lane and persona text names harness files from `<this skill>` and `<jplugin root>`; the two scripts resolve from the install root; tests/test-skill-paths.sh enforces it
> Handover: landed afdfc9e..7a2f615 — about 70 text files rewritten to `<this skill>/…` and `<jplugin root>/…`; config.py and signals.py resolve from the install; tests/test-skill-paths.sh enforces the rule
> Do not re-derive: Claude Code resolves `<this skill>` with no definition, `<jplugin root>` only with the managed-block definition; every dispatch brief states the root (review-dispatch-contract.md)
> Outcome: full suite green on the slice commit, 114 files (agent_result=True verification_result=True slice_result=True SUCCEEDED)
> Surface: none; gate integrity: 16 weakening findings, all pinned strings rewritten to the new path forms
> [AMBIGUITY] signals.py reads harness texts only through the placeholders | options: A) resolve placeholders over tracked texts B) also read the install root | picked: A | reason: the analysis is over this repository's own texts, where the install is `.agents`

### Slice 2/4 — Install layout
- [x] Install layout — install-codex.sh installs the full layout and the personas, the plugin names its agents, the pre-push hook runs an installed scanner
> Handover: landed 7a2f615..a3a9c23 — install-codex.sh installs references/, hooks/, git-hooks/ and Pi personas; plugin.json names .claude/agents; pre-push `--install` copies the scanner into `<hooks>/jplugin/`; session-start refreshes it
> Do not re-derive: pi-subagents reads `~/.pi/agent/agents/` at user scope, so Pi needs no project personas; `${CLAUDE_PLUGIN_ROOT}` is not exported to the Bash tool
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none; gate integrity: 1 weakening finding (the server-anchor snapshot assert, replaced by the installed-scanner assert per D4)
> [AMBIGUITY] Pi personas install only when ~/.pi/agent exists | options: A) only when present B) always create it | picked: A | reason: a Codex-only machine should not grow a Pi directory
> [AMBIGUITY] render-codex.py substitutes `<jplugin root>` in Codex agent TOML | options: A) substitute the absolute root B) leave the placeholder | picked: A | reason: Codex roles carry no dispatch brief that would define it

### Slice 3/4 — Stop vendoring
- [x] Stop vendoring — /sync and its CI mirror write only the managed block, pointer and settings; the banner names a project still vendoring; docs describe the layout
> Handover: landed a3a9c23..f515f94 — every harness root is RETIRED in § Syncable Paths; sync-retire.py accepts a block with no live root; the CI mirror names vendored roots; the banner prints `📦 VENDORED HARNESS FILES`; README § Where the Harness Runs From and PI_SETUP describe the migration
> Do not re-derive: retirement is by content against template history, so edited copies and project-owned skills never match; the plugin declaration still gates retirement
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none; gate integrity: weakening findings for the removed builder-migration and mirror pins, which tested CI behaviour this slice deletes
> [AMBIGUITY] Reading plugin files outside the project prompts on Claude Code | options: A) template settings allow Read of the plugin cache, merged by /sync B) leave it to each user | picked: A | reason: every skill reads its own references, so a prompt per file would stall unattended runs

### Slice 4/4 — Harness walkthroughs
- [x] Harness walkthroughs — a fixture with no .agents/ runs /build, /quality-gate and /wrap-up-session from the install, recorded in the e2e log
> Handover: landed f515f94..f3c6287 — tasks/e2e-log.md records AC2 PASS on Claude Code and AC3 PENDING
> Do not re-derive: Codex and Pi are not installed in the cloud container, so AC3's model-side walkthrough needs a machine with both CLIs
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED (e2e transcript: 25 of 30 commands named the install, none a project `.agents/` path)
> Surface: none
> Open: AC3 walkthrough on Codex and Pi before release
