---
title: Capture a real Codex rollout against a local stub model
date: 2026-12-22
problem_type: tooling
module: .agents/skills/eval/scripts/read_transcript.py
tags: [codex, fixtures, rollout, cloud-container]
applies_when: a test needs Codex's real on-disk session shape or its shell environment and no signed-in Codex is available
---

A cloud container has no Codex install and no OpenAI sign-in, yet the real
rollout shape is a download away (#574):

1. `npm pack @openai/codex@<version>-linux-x64` and untar it; the binary is
   `package/vendor/x86_64-unknown-linux-musl/bin/codex`.
2. Run a ~40-line Python `http.server` that answers `POST /v1/responses` with
   SSE events `response.created`, `response.output_item.done` (a
   `function_call` to `exec_command` with `{"cmd": ...}`, or an assistant
   `message`) and `response.completed` carrying `usage`.
3. Point a throwaway `CODEX_HOME/config.toml` at it: `model_provider = "mock"`,
   `[model_providers.mock] base_url = "http://127.0.0.1:<port>/v1"`,
   `wire_api = "responses"`, `requires_openai_auth = false`.
4. `NO_PROXY=127.0.0.1 codex exec --skip-git-repo-check
   --dangerously-bypass-approvals-and-sandbox "<prompt>"` writes
   `$CODEX_HOME/sessions/YYYY/MM/DD/rollout-<time>-<id>.jsonl`.

Findings on Codex CLI 0.179.0: shell commands see `CODEX_THREAD_ID` (and
`CODEX_SESSION_ID`) equal to the rollout's `session_meta.payload.id`; the
shell tool is `exec_command`, not `shell`; usage is logged per response as a
`token_usage_record` (with `model`) beside the older cumulative
`event_msg` `token_count`; the user's prompt is an `item_completed`
`UserMessage`, not a `user_message` event. The trimmed capture is
`tests/fixtures/codex/sessions/2026/12/09/`.

Kill the stub by its saved pid, not `pkill -f server.py`, which matches the
shell running it (`tooling/pkill-f-matches-the-shell-that-runs-it.md`).
