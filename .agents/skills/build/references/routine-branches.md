# /build on a `routine/fix/` branch

Read this when the build runs on a `routine/fix/` branch: an unattended fix whose
reproduction `/debug` has already confirmed. A build on any other branch never opens it.
In each case below the build hands the evidence back to `/debug`'s
§ *Canonical unattended escalation owner* instead of stopping on its own, because that
owner invokes the registry once.

## Phase 1.5 — a blocked verification map

When `/maintain-verification-skill` returns `blocked`, return the exact blocked
evidence to `/debug`'s § *Canonical unattended escalation owner*; that owner invokes
the registry once.

## Phase 2 — a test that cannot start

A failing assertion is a regression and stays in Phase 2's repair loop. If the test cannot start because of a practical
obstacle (missing service, credential, runtime, or fixture) after reproduction was confirmed on a `routine/fix/`
branch, return the exact command and evidence to `/debug`'s canonical owner as `verification-blocked` with
`reproduction-state=reproduced`; do not treat the environment as broken product code.

## Phase 4 — a verification that cannot run

On a `routine/fix/` branch, a verification tool or environment that cannot run
is a practical obstacle: return its command, evidence, and the already-confirmed
reproduction verdict to `/debug`'s canonical owner as `verification-blocked`.
An AC that ran and failed remains in the normal loop.
