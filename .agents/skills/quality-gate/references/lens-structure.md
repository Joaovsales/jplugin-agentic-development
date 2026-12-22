# Lens: `structure` — structural quality

**Question**: "Is this code structurally sound?" — function size, naming, reuse, SOLID.

Tag every finding from this lens `(lens: structure)`.

## Code reuse
- **Duplicated logic** across files → extract a shared function or module.
- **Existing utilities** that already do what new code does → replace. Grep for the helper before you report: a duplicate you can name is a `100`, a suspicion is a `50`.

## Clean code
- A function doing **several unrelated jobs** → split by job; never by line count, and never into helpers that exist only to make it shorter.
- A long parameter list signals a shallow interface → fix the interface (hide what callers need not pass), not the call site.
- A function that **mixes abstraction levels** (a policy step beside byte-level detail) → one level per function; move the detail into a function the policy step calls.
- **Poor naming**: generic names (`data`, `info`, `tmp`, `result`) → rename to reveal intent.
- **Dead code**: unreachable branches, unused imports → remove.

## SOLID
- **Single Responsibility**: a class or function does more than one thing → split.
- **Open/Closed**: new behavior added through `if/else` chains → strategy or registry.
- **Liskov Substitution**: a subtype that rejects, ignores or changes what its base promises (raises on a method the base supports, narrows an input) → fix the subtype or the hierarchy.
- **Interface Segregation**: callers forced to depend on methods they never use → split into small interfaces.
- **Dependency Inversion**: hard-coded dependencies → inject.

## Unnecessary complexity
- **Over-abstraction**: wrappers adding no value → inline.
- **Premature generalization**: configurable with only one config → simplify.
- **Defensive code for impossible cases** (internal values already guaranteed) → remove.

A removal this lens proposes counts toward the output's `Lean:` line.
