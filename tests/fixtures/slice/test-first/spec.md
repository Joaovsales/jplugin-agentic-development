---
implementation_paths:
  - src/one/**
  - src/two/**
  - tests/test-x.sh
---

# Fixture: a Build Order with a Test first column

## Build Order

Sizing: 2 slices. Ceiling: files > 8, systems > 2, ACs > 3. Over: none.

| # | Slice | Delivers | Surface | Blocked by | ACs | Test first | Verify | Size |
|---|-------|----------|---------|------------|-----|------------|--------|------|
| 1 | one | first half | `src/one/**` | — | 1, 2 | 2 | `bash tests/test-x.sh` | 1 files · 1 system · 2 ACs |
| 2 | two | second half | `src/two/**`, `tests/test-x.sh` | 1 | 3 | — | `bash tests/test-x.sh` | 2 files · 1 system · 1 AC |
