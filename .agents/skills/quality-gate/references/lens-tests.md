# Lens: `tests` — test adequacy

**Question**: "Do the tests test the right things?" — judged against the acceptance criteria, the edge cases and the interface, not against coverage numbers.

Tag every finding from this lens `(lens: tests)`. With no spec, judge against the interfaces in the diff. Exactly three kinds:

1. **An AC with no test**: an acceptance criterion no test exercises, or exercises only on the happy path the criterion's wording rules out. `MUST-FIX`.
2. **An edge case neither tested nor defined away**: the spec's § Edge Cases or the interface's own contract names it, no test covers it, and no type or invariant removes it. `SHOULD-FIX` when the spec lists it; `NITPICK` when inferred from the contract only.
3. **A test that reaches past the interface**: it imports a private name, asserts on internal state, mocks the module under test or depends on a call order the interface does not promise. `SHOULD-FIX` when it would break on a refactor that keeps the interface, else `NITPICK`.

Findings from this lens are `manual` or `advisory`: a missing test is written by the builder, never patched by the reviewer. A missing test is evidenced by the criterion's spec line and the absence of any test naming it — say which test files you searched. The `test-engineer` persona (`<this skill>/../../agents/test-engineer.md`) holds the same model for `/build`'s slice reviews.
