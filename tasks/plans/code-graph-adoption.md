## Plan: Code-graph adoption, gated by a measured A/B
> Spec: specs/code-graph-adoption.md
- [x] Code-graph adoption, gated by a measured A/B <!-- task-id: plan.specs-code-graph-adoption-md --> ([#401](https://github.com/Joaovsales/jplugin-agentic-development/issues/401))

### Slice 1/9 — graphify install policy
- [x] graphify install policy — pin file, `graphifyy` name, interactive y/N offer, stock hook stripped, budgeted rules text, ledger created

> Handover: landed c6aebd3 and 998b58b — graphifyy 0.9.109 pin, person-only install offer, stock hook removal, budgeted rules, source-resolved sync pin and ledger; affected tests: 65 files, 6481 passed.
> Do not re-derive: pinned CLI has --version and hook-guard read/search; old 0.4.23 lacks --version; source notes live in sync Step 7. No paid runs or package installs.
> Surface: initial per-commit check clean; final joint-range check lists only slice 3 plus the required .claude-plugin/plugin.json release bump to 1.8.10.


### Slice 2/9 — graph status reporting
- [x] graph status reporting — `AGENTS.md` § Code Graph matches the tree; the banner prints one line per broken state

> Handover: landed cd372bc and 0f31434 — bounded health/version probes, graph parsing, HEAD/tracked-code freshness, truthful repository description and copied-hook pin contract; affected tests before the copy repair: 67 files, 6522 passed.
> Do not re-derive: the pin resolves from the template root or adjacent graphify.pin; absent/empty pin is broken, never silently healthy. Slice 6 must provision that adjacent pin. CLI probes are bounded by 5 seconds; failures exit 0.
> Surface: check against 1167cf2 clean; copy-repair changes remain in the same surface; targeted session-start test 209 passed.


> [AMBIGUITY] The copied Codex banner needs the canonical pin before the installer surface is reached in slice 6 | options: A) add an adjacent-pin contract now and provision it in slice 6 B) expand Phase A into the Codex installer | picked: A | reason: explicit missing-resource reporting removes the silent failure while preserving the declared slice surfaces.

### Slice 3/9 — code-graph grader
- [x] code-graph grader — `grade-code-graph.py` with tool classification, paired means and the six-rule verdict

> Handover: landed 68ed02b and 506c1eb — shared-parser grader, metadata contract, paired means, six frozen rules, exact N=3 and shell invocation classification; affected tests: 65 files, 6481 passed.
> Do not re-derive: metadata.json records kind, integer seed, completed/errored status and cost_usd; retries stay outside run-*; parent plus delegated tokens count. Availability probes do not count as adoption. Classification tests use public CLI transcript fixtures, not private helper imports.
> Surface: initial per-commit check clean; final joint-range check lists only slice 1 plus the required plugin manifest release bump.


### Slice 4/9 — localization suite
- [x] localization suite — the runner spike in the suite README, seeded fixtures, 10+ cases, the arm-D stub, graders, rubric, one smoke run

> Handover: landed da5bb18 — ten seeded mixed-language cases, 150+ files/20000+ lines each, deterministic graders and four degraded modes; affected tests: 67 files, 6522 passed.
> Do not re-derive: sandbox probe succeeded on Linux/Claude Code 2.1.325; C is excluded because Serena in the runner workspace remains unproven. Paid smoke is deferred until the protocol is committed and PR 1 merged; installed graphify 0.4.23 fails the 0.9.109 runtime prerequisite without an agent upgrade.
> Surface: check against cd372bc clean. Suite tests enumerate public case manifests with independent expected targets, not the generator private dictionary.

> [AMBIGUITY] Slice 4 requests a paid smoke run before slice 8 commits the protocol | options: A) defer the paid smoke until the protocol is committed B) run the smoke before protocol freeze | picked: A | reason: AC4 requires a committed protocol before every paid run.

### Slice 5/9 — routing rule and hint hook
- [x] routing rule and hint hook — `code-navigation.md` with the ladder and fallback contract; a fail-open, working-tree-aware hint registered in the plugin

> Handover: landed c2c4826 — routing ladder, strict navigation fallback and file-only PreToolUse hints; affected tests:34 files,3489 assertions passed.
> Do not re-derive: hook output is one Claude-style PreToolUse JSON context line, only for normalized Grep/Glob. It never executes graphify. Codex must translate native search events, preserve this shell hook and provide its installed package reference; the adjacent banner pin also remains a slice6 obligation.
> Surface: initial check against c7360e4 clean. Parent integration additionally updated tests/test-hooks-json.sh for the fourth event and release metadata1.8.11.

> [AMBIGUITY] AC7 asks a file-only hook to detect a CLI hang without executing the CLI | options: A) keep file-only hints and prove the hook never waits for the hanging stub B) add a CLI health probe to every hint | picked: A | reason: the explicit no-CLI hook contract preserves bounded overhead and leaves CLI health to the banner and navigation fallback.

### Slice 6/9 — Codex hint adapter
- [x] Codex hint adapter — a probe of Codex PreToolUse support; the adapter registered only when it is supported

> Handover: landed 66f597d — schema-gated idempotent native Bash search adapter, context-only output, unsupported cleanup, copied banner pin and shared resources; affected55files/5331assertions green.
> Do not re-derive: codex-cli0.166.0 schema exposes preToolUse and typed matcher; native rg/grep/find normalize to shared Grep/Glob. Unsupported reruns retire only the installed Python callback and preserve personal hooks/path mentions. No global user configuration was changed.
> Surface: source check against f2bec3f clean; targeted 59 assertions passed.
> Open: no-go results retain only the independent adjacent-pin copy; public installer fresh/stale-pin regressions are 54 passed, 0 failed. Adapter and hint wiring stay unmerged.


### Slice 7/9 — skill wiring
- [x] skill wiring — one routing step with the `Grep` fallback in each of the `/how` explorer, `/debug`, `/plan` and `/quality-gate`; a bounded graph refresh at `/build` handover

> Handover: landed 1655f58 plus same-surface prose-budget repair — routing at four requested stages and guarded120-second handover refresh; affected55files/5331assertions green.
> Do not re-derive: project reference then plugin package fallback; missing capability/reference uses Grep; quality review confirms graph negatives with Grep. Build failure emits one fourth-line warning instead of Open; graph refresh skipped when no graph exists.
> Surface: source check against 66f597d clean; build remains 600 lines and all workflow pins pass; extracted snippet covers five stub states.


### Slice 8/9 — eval run and verdict
- [x] eval run and verdict — frozen protocol committed first; A/B/D at N=3, C excluded by spike; 90 complete selected runs graded; results.md records the measured no-go and harness scope

> Handover: landed registered A/B/D cohort: 90 completed selected runs, 91 paid attempts including the preserved original smoke; Verdict: no-go — rules 2, 4 and 6. Selected nominal $12.45952240; total nominal $12.60879440; accounted upper $20.58969660. Results and evidence index: tasks/eval-results/code-graph/2026-11-16/.
> Do not re-derive: all outcomes were 100%, B localization median tokens were 1.230145× A with 0/21 graph adoption, D tokens 1.270499× A. No rule-only retry applies. Keep protocol/manifest/prior attempts frozen; no further paid run is authorized by this result.
> Surface: slice worker edited only tasks/eval-results/code-graph/** and tasks/code-graph-run.md. Unchanged grader exited 0 with 90 complete inputs, rules 1/3/5 pass and 2/4/6 fail; each verdict input has a run-directory hash receipt.


### Slice 9/9 — outcome
- [x] outcome — go: PR 2 merged, downstream `/sync` PRs opened, Codex replication backlogged; no-go: PR 2 closed and PR 3 merged; the ledger reaches a terminal state

> Handover: landed no-go — treatment PR420 closed unmerged; results PR421 merged at c505dfa with valid GO edbae8e0, full98files/8246assertions and green Ubuntu CI43804890181. Optional wording, numerical/decoder learnings and independent pin transport are recorded; ledger ends NO-GO-RECORDED.
> Do not re-derive: all90selectedruns completed; failed smoke/retry preserved in91attempts, nominal$12.60879440/accounted$20.58969660. No rule-only retry, treatment promotion or downstream sync applies. Frozen protocol, manifests, source IDs and prior evidence stay unchanged.
> Surface: slice9 worker edited only AGENTS.md, tasks/solutions/**/code-graph-*.md and tasks/code-graph-run.md; pin-only carry-forward stayed within slice6 installer/test Surface. Parent-only todo/checkpoint/receipt bookkeeping is separate. Required affected command: env -u TASK_REGISTRY_TRUSTED_CONFIG bash tests/run.sh </dev/null (98files/8246assertions, exit0).
