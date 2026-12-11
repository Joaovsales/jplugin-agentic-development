## Plan: Task Registry — Review Gate Remediation
> Spec: specs/task-registry.md
> Follows the `critic` and `security-reviewer` gates run against PR #76.
> Scope: fix every finding, add a regression test per fix, replace the PR.

[x] Security: strip `Authorization`/`Cookie` on cross-origin redirects — `_CredentialStrippingRedirectHandler` + a single built opener in `HttpTransport` -> `providers/jira.py`
[x] Security: reject a reference id that could become a second `gh` flag, and pass `--` before every positional -> `index.py` `REF_ID_RE`, `providers/github.py` `_number`
[x] Security: validate and percent-encode Jira issue keys before they become a request path -> `providers/jira.py` `_key`
[x] Security: redact the Jira base URL (which can carry userinfo) everywhere it is printed; mask the whole Authorization value, not just the scheme word -> `providers/jira.py`, `redaction.py`
[x] Security: a top-level handler that scrubs an unexpected traceback before printing it, and still exits 1 -> `task-registry.py`
[x] Security: confine the config pointer, `index_path`, and `local_detail_dir` to the project root -> `config.py` `confine`
[x] Security: `require_write_approval` is a floor — a repository file may raise it, only `TASK_REGISTRY_TRUSTED_CONFIG` lowers it -> `config.py`
[x] Security: refuse Basic auth over plain http to a remote host; loopback and an env override remain -> `config.py` `require_secure_transport`
[x] Correctness: a foreign vocabulary value defaults and reports instead of raising -> `model.py` `safe_task`
[x] Correctness: the local provider merges an incoming record with what is on disk — no more deleted Summary/Acceptance Criteria/kind, and loose prose survives -> `providers/local.py`
[x] Correctness: never overwrite a local `in_progress`/`blocked` from a provider that cannot express it -> `reconcile.py` `_reconciled_status`
[x] Correctness: a declared config section layers over the shipped defaults instead of replacing them -> `config.py`
[x] Correctness: migration rewrites `blocked-by:` prose to the id it minted, and reports what it could not resolve -> `migrate.py`
[x] Correctness: `publish` reports rows it skipped for having no id, and never claims agreement while skipping -> `reconcile.py`
[x] Correctness: minting is seeded with the ids already in the index, so it cannot collide -> `migrate.py`
[x] Correctness: approval gates external writes only; the offline provider is not blocked by a message about a tracker -> `providers/base.py` `WriteGate.authorize`
[x] Correctness: `allow_label_creation` actually creates the label through `gh label create`; AC-6 corrected -> `providers/github.py`, `specs/task-registry.md`
[x] Correctness: `migrate --apply` exits 1 when rows could not be read -> `task-registry.py`
[x] Correctness: a truncated provider read refuses to publish rather than duplicating -> `providers/github.py`, `providers/jira.py`, `reconcile.py`
[x] Correctness: `_link_dependencies` sees the tasks published this run, and skips links already recorded -> `reconcile.py`
[x] Correctness: `frontier` orders by dependency, reports cycles, and reports dependencies naming no task -> `reconcile.py` `_dependency_order`
[x] Correctness: an unbalanced metadata marker never eats the body — the innermost pair is the one replaced -> `model.py`
[x] Correctness: a title beginning with a dash is no longer trimmed -> `index.py`
[x] Design: URL and reference-label classification moves behind the provider registry -> `providers/base.py`, `providers/__init__.py`
[x] Design: row indentation is preserved on rewrite -> `index.py`, `reconcile.py`
[x] Design: the closed-plan marker is configurable and its absence is reported -> `migrate.py`, `config.py`
[x] Design: the spec lookback stops at its own heading block -> `migrate.py`
[x] Design: dead `Registry.backlog_index()` removed; `_note`/`limitations` pulled up to the base provider -> `reconcile.py`, `providers/base.py`
[x] Tests: the `gh` mock validates `--label` against `labels.json` and refuses a positional without `--`; the fake Jira site can redirect and echo auth
[x] Tests: weak assertions replaced — `missing-id` counted rather than pattern-excluded, idempotence proves the first apply changed something
[x] Tests: `tests/test-skill-parity.sh` skips git-ignored paths so build residue is not read as drift
[x] Tests: section 12 — one regression block per defect, each verified to fail without its fix
