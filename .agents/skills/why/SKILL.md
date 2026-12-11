---
name: why
description: "Use for 'why does X work this way', 'why we picked Y', design rationale, regressions, postmortems, or data-backed thresholds. Returns a cited read on decisions and tradeoffs. Use how for runtime behavior."
disable-model-invocation: false
harness: universal
---

# Why

Answer from the record, not the code: read the commits and PR discussions that introduced the target and each later change, and other sources if the trail is thin. Cite what the authors wrote, mark your own inferences as inferences, and say what the record does not answer.

## Provenance

Adapted from pstack's `why` skill — `pstack/skills/why/SKILL.md` in `cursor/plugins`,
revision `8b41f6814e682e6c9614ab8537724a0dc72bdc3a`. The body is upstream's; only `disable-model-invocation` changes,
to `false`, so `/go`'s investigate lane can run it. The upstream MIT notice is
bundled as `LICENSE.pstack`; repository-level provenance is in
`THIRD_PARTY_NOTICES.md`.
