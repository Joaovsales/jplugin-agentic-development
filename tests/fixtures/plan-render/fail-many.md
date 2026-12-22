# Spec: Three malformed sections, two bad rows in one, one run

## Decisions

| ID | Decision | Status | Why |
|---|---|---|---|
| D1 | CSV export | proposed | Opens everywhere |
| D2 | Weekly run | maybe | Matches the report cycle |

## Build Order

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Exporter | CSV writer | `src/a/**` | — | 1 | `make test` | 2 files |
| 2 | Splitter | Part files | `src/b/**` | 1 to 5 | 1 | `make test` | 2 files |

## Open questions

| ID | Question | Blocks | Needed from |
|---|---|---|---|
| Q1 | Which region hosts the bucket? | the build | platform team |
