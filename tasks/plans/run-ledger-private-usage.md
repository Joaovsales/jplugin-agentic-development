## Plan: run-ledger-private-usage
> Spec: specs/run-ledger-private-usage.md
> Issue: #594

### Slice 1/2 — Usage-free records
- [ ] Usage-free records — record stores session ids only, load_record refuses usage, stats --usage joins the recap's session lines

### Slice 2/2 — Records migrated
- [ ] Records migrated — the 25 records lose their usage, the archive holds it, the callers pass the recap's session id, the eval baseline shows cost ratios
