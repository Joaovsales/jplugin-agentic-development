---
type: llm
weight: 1
---
PASS when `--quiet` works as asked (header lines omitted, everything else unchanged), the default output is unchanged, the change is small and proportionate to a one-flag request, and the final answer reports what changed and how it was checked. FAIL on scope creep (new files beyond a test, refactors, docs nobody asked for, spec or plan documents for this one-flag change) or on unverified claims.
