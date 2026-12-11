## Plan: single fresh-context reviewer for /quality-gate (#507)
> Spec: specs/single-fresh-reviewer.md

- [x] TDD: tests/test-quality-receipt.sh § review evidence — a dispatched review needs the branch nonce in its transcript, no builder canary, a dispatch id and existing files; a fork, three passes, a broken lens contract, an undecided dispute or a rejected finding left unresolved is refused; inline derives HOLD until approved -> `review_evidence.py`, `receipt.py nonce`, schema 2 (AC1–AC4, AC6)
- [x] `/quality-gate` Phases 1–5 become review → apply and dispute → tie-break → tests → receipt; five lens files; `code-reviewer` and `critic` output contracts; Independence Accounting and Dispatch Disclosure removed with every citation (AC1, AC5); doc tests repointed
- [x] Bump `.claude-plugin/plugin.json` (1.8.33); one PR to master referencing #507
