## Plan: tracker-owned-index
> Spec: specs/tracker-owned-index.md
> Issue: #550

### Slice 1/5 — Tracker-owned writes
- [ ] Tracker-owned writes — under a declared GitHub provider upsert adds no row, --plan links the feature issue, a published pending record loses its details file

### Slice 2/5 — One read for open work
- [ ] One read for open work — task-registry list prints the index from the tracker or the files, with pending records

### Slice 3/5 — Offline banner
- [ ] Offline banner — the hooks print the tracker line and pending count offline, and count local rows correctly

### Slice 4/5 — Readers use the index
- [ ] Readers use the index — every skill reads open work through list; ledgers move to the host checklist

### Slice 5/5 — Retire the index
- [ ] Retire the index — retire-index converts tasks/todo.md, /sync and doctor name it, this repository is retired
