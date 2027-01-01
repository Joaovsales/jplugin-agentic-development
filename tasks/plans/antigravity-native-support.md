## Plan: Native Antigravity support
> Spec: specs/antigravity-native-support.md
- [ ] Native Antigravity support <!-- task-id: plan.specs-antigravity-native-support-md --> ([plan.specs-antigravity-native-support-md](tasks/details/plan.specs-antigravity-native-support-md.md))

> Register: all eight build slices are closed; the overall task remains open for the AC10 live discovery and hook-delivery evidence gap recorded in Slice 8 and `tasks/e2e-log.md`. Strict real package validation passed with zero errors and warnings.
> Spec reconciliation: `specs/antigravity-native-support.md` unchanged; D2, D4 and D8 are captured as architecture decisions in `tasks/solutions/architecture/`.

### Slice 1/8 — Complete native skill bodies
- [x] Complete native skill bodies — Moves the complete sync tail into its reference, preserves parsed early blocks and updates every affected existing reader
> Dispatched: attempt 1 · gate base 0f2c4e0e479c0e0ae36b5f6900bd131f73602c36 · 2027-01-01 18:09 UTC · returned 2027-01-01 18:09 UTC
> Tried: assertion trailer was missing | change added finish calls to the two new test files | proof slice_outcome.py with cached affected suite | showed the tests lacked required result summaries | owner verifier
> Handover: landed 23c6485..88b2351 — extracted the complete post-sync tail and added native payload checks
> Do not re-derive: Step 6 through EOF stays fully available in references/post-sync.md; heading stubs remain in SKILL.md for existing section links
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: specs/antigravity-native-support.md, specs/antigravity-native-support.plan.html, specs/antigravity-native-support.review.md, tasks/plans/antigravity-native-support.md; gate integrity: ASSERTION_DELETED in tests/test-sync-managed-block.sh and tests/test-task-files-migration.sh (retargeted readers)

### Slice 2/8 — Native hook transport
- [x] Native hook transport — Exposes exact event JSON, validated project CWD and normalized shared input without consuming an ownership record
> Dispatched: attempt 1 · gate base 0f2c4e0e479c0e0ae36b5f6900bd131f73602c36 · 2027-01-01 18:09 UTC · returned 2027-01-01 18:22 UTC
> Handover: landed 68ec684..68ec684 — added flat native event declarations and validated shared hook transport
> Do not re-derive: root hook JSON owns both native events; SessionStart maps conversationId to normalized session_id and Stop remains advisory
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none; gate integrity: ASSERTION_DELETED findings are from slice 1 reader retargets in tests/test-sync-managed-block.sh and tests/test-task-files-migration.sh

### Slice 3/8 — Relocatable native package
- [x] Relocatable native package — Exposes package mode with projected metadata, exact ownership record, correct hook-sibling pin and stubbed validator contract
> Dispatched: attempt 1 · gate base 9f58b5a9eb7afdee1cf89ff21a97716de45cf0fe · 2027-01-01 18:23 UTC · returned 2027-01-01 18:30 UTC
> Handover: landed 3ba8c22..3ba8c22 — added self-contained package mode and strict stubbed validator checks
> Do not re-derive: plugin.json is projected from the existing release manifest; ownership hashes cover all bundle files, and both graphify pins match canonical source
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none; gate integrity: clean

### Slice 4/8 — Safe scoped adoption
- [x] Safe scoped adoption — Adds exact installation transactions, prerequisite/CLI/inventory errors and record-derived native adoption after its producer exists
> Dispatched: attempt 1 · gate base cf4b6a477cc3ea8f69485e0d1fa65f32324944a2 · 2027-01-01 18:27 UTC · returned 2027-01-01 18:38 UTC
> Tried: explicit scope tests reached the CLI before `--workspace` existed | change added scoped parser and target selection | proof `REQUIRE_ALL=1 bash tests/test-antigravity-install.sh` | showed argparse rejected scoped mode as missing `--package` | owner product
> Tried: rollback test patched a nonmatching stage prefix | change aligned the injected path with `.<target>.jplugin-stage-*` | proof `REQUIRE_ALL=1 bash tests/test-antigravity-install.sh` | showed the failure hook never reached promotion | owner verifier
> Handover: landed 2f4d9ba..2f4d9ba — added explicit scoped installs, ownership validation, conservative inventory warnings, rollback, and adoption split
> Do not re-derive: Antigravity adopts only the managed block or a structurally valid owned workspace record; shared non-Antigravity adoption remains the existing .agents/skills and enabledPlugins behavior
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none; gate integrity: clean

### Slice 5/8 — Workspace bootstrap
- [x] Workspace bootstrap — Proves structural runtime and ownership-preserving bootstrap without claiming native discovery
> Dispatched: attempt 1 · gate base 14a5edf6c6a417f4e49c7f86a2a82405c40bc1ed · 2027-01-01 18:38 UTC · returned 2027-01-01 18:51 UTC
> Tried: native setup references were absent | change added scoped ownership and explicit install guidance | proof `REQUIRE_ALL=1 bash tests/test-antigravity-workspace.sh` | showed sync, post-sync and template instructions lacked the promised boundary | owner product
> Tried: workspace test used an unavailable assertion helper | change asserted that the native note precedes the parsed roots block | proof `REQUIRE_ALL=1 bash tests/test-antigravity-workspace.sh` | showed the helper was not part of tests/lib.sh | owner verifier
> Handover: landed afc6740..afc6740 — documented native AGENTS discovery and tested relocated runtime plus preservation
> Do not re-derive: installation writes only `.agents/plugins/jplugin`; structural tests cover runtime and preservation and make no native discovery claim
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none; gate integrity: clean

### Slice 6/8 — Conservative native dispatch
- [x] Conservative native dispatch — Adds native guidance at exact existing heading anchors and preserves routing, citation and session contracts
> Dispatched: attempt 1 · gate base 14a5edf6c6a417f4e49c7f86a2a82405c40bc1ed · 2027-01-01 18:38 UTC · returned 2027-01-01 18:45 UTC
> Tried: Antigravity routing and ledger guidance were absent | change added anchored dispatch policy and session identity paragraph | proof `REQUIRE_ALL=1 bash tests/test-antigravity-routing.sh` | showed all three native anchors and their contracts were missing | owner product
> Tried: routing test expected regex markers through a literal ordering helper | change used literal heading text and matched the documented phrase `fresh CLI process` | proof `REQUIRE_ALL=1 bash tests/test-antigravity-routing.sh` | showed three test needles did not match the actual guidance | owner verifier
> Handover: landed 7210a74..7210a74 — added model-floor-safe dispatch instructions and ledger session identity rules
> Do not re-derive: the existing four-column tier mapping and fixed H2 set remain intact; unprovable model floors return BLOCKED
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none; gate integrity: clean

### Slice 7/8 — Public native setup guide
- [x] Public native setup guide — Documents native effective names, both scopes and the single-active-scope policy while retaining instruction budgets
> Dispatched: attempt 1 · gate base 39c1308d3bff608b65fccf428bf222d20d0cdfdf · 2027-01-01 18:48 UTC · returned 2027-01-01 18:53 UTC
> Tried: the affected suite found a PATH export and new Git fixture tests outside its explicit Git allowlist | change used a scoped PATH assignment and registered Git-subject fixture tests | proof tests/test-lib.sh and the full affected suite | showed new test conventions were part of the affected file surface | owner verifier
> Handover: landed 98a7a4bf..98a7a4bf — documented setup and rollback for user and workspace scopes
> Do not re-derive: trust and enablement remain Antigravity-owned; use native effective names and enable one scope per session
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: slice check reported prior slice files undeclared and README.md/AGENTS.md untouched due stale patterns; repaired test convention allowlist in tests/test-lib.sh and PATH setup in tests/test-antigravity-install.sh after affected suite exposed them

### Slice 8/8 — Native release evidence
- [x] Native release evidence — Runs the explicit real-harness gate separately from CI and records sanitized results plus shared-registry preservation assertions
> Dispatched: attempt 1 · gate base 4c70271da1670ab1462f54765e2d1190a8e1658c · 2027-01-01 18:55 UTC
> Handover: landed 9811a968..9811a968 — added the isolated live driver and registry preservation checks
> Do not re-derive: the live driver requires four prepared fixture entries, explicit verified model and effort, and never uses host home state
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Open: AC10 live Antigravity discovery and hook delivery is BLOCKED because the fresh fixture had no prepared isolated homes; no native session was run
> Surface: earlier-slice files are outside this slice; the declared verifier, install test and sanitized e2e log carry the slice evidence

## Planning handoff (historical)

Goldfish Run 1: 13 findings applied, none declined and none left open; the verbatim report and answer bases remain in `specs/antigravity-native-support.review.md`. Paraphrase: matches.

The owner settles D8 on Option A: one active scope per session, user or project, with no additional deduplication layer. Every decision is settled, and the feature ID remains the original dry-run ID; no issue is filed in planning.

The recorded review and its spec line remain unchanged after this owner-approved settlement. Attended readiness has empty stdout and exit 0. The next session starts with the exact Build prompt in the spec, with eight slices and ready set 1, 2. This planning revision starts no build, push or PR.
