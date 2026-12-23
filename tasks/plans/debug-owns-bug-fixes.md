## Plan: debug-owns-bug-fixes
> Spec: specs/debug-owns-bug-fixes.md
> Issue: #161

### Slice 1/3 — Fix-routine blockers go to debug
- [ ] Fix-routine blockers go to debug — `/build` loses its `routine/fix/` reference; `/debug` § Phase 3 carries the practical-obstacle rule and its report names the gate

### Slice 2/3 — Slow paths fixed by debug
- [ ] Slow paths fixed by debug — the `perf` lane and `/perf` Debug mode drop `/build`; one `/plan`-before-`/build` lane rule replaces the two lane loops; living specs updated

### Slice 3/3 — Lanes name skills without describing them
- [ ] Lanes name skills without describing them — every lane's `/quality-gate` step keeps only where it runs and that it is non-skippable; `specs/lane-catalogue.md`'s `fix` example shows the current chain
