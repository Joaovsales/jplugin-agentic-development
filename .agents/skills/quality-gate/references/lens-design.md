# Lens: `design` — design quality (APOSD)

**Question**: "Are modules well-designed?" — deep or shallow, information leakage, where complexity flows.

Tag every finding from this lens `(lens: design)`. Read all changed files together, then check each module:

1. **Deep vs shallow**: is the interface simpler than the implementation? An interface as complex as its implementation is shallow → flag.
2. **Information leakage**: does one design decision appear in more than one file? → flag.
3. **Pull complexity down**: does the caller need internal knowledge to use this? → flag.
4. **Temporal decomposition**: is the module split by execution order rather than by responsibility? → flag.
5. **Pass-through methods**: a method that only forwards to another with the same signature? → flag.
6. **Vague names**: a public name that needs its body read to be understood? → flag.
7. **Conjoined methods**: methods so coupled one cannot be used without the other? → flag.
8. **Error design**: an error a caller must handle that the module could define out of existence → flag.
9. **Special-case interface**: an interface shaped around one caller's case where a general-purpose one costs no more complexity → flag.

The full red-flag catalogue, with severities, is `<this skill>/../software-design-expert-review/references/red-flags.md`; read it when a flag needs its threshold. `/software-design-expert-review` remains the standalone design review outside this gate.
