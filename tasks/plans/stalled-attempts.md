## Plan: Detect stalled attempts
> Spec: specs/stalled-attempts.md
> Issue: #588

### Slice 1/3 — Evidence rule
- [ ] Evidence rule — `/build`'s rule judges progress by evidence, defines a stall, one reset, owners and waits

### Slice 2/3 — Tried record and reset
- [ ] Tried record and reset — `Tried` lines, the resume read, the delegated `stalled:` return, `/debug`'s use, reviewer at the reset

### Slice 3/3 — Callers follow the rename
- [ ] Callers follow the rename — every caller, the mod and the docs cite the new section and the `stalled:` marker
