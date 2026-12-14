## Plan: spec-review-trigger
> Spec: specs/spec-review-trigger.md
- [ ] spec-review-trigger <!-- task-id: plan.specs-spec-review-trigger-md --> ([#573](https://github.com/Joaovsales/jplugin-agentic-development/issues/573))

### Slice 1/5 — Trigger command
- [ ] Trigger command — `slice.py review-trigger` reads the heading, section, slice-count and `--unattended` criteria, writes the skip line through the now-public `with_review_line`, and reports a done review

### Slice 2/5 — Component and import rules
- [ ] Component and import rules — the trigger counts components by the container rule and finds Surface scripts another skill imports, and names every criterion that holds

### Slice 3/5 — Readiness gate
- [ ] Readiness gate — `readiness` appends `review missing` for a required review without a run line, and `/slice` forwards `--unattended`

### Slice 4/5 — Planner wiring
- [ ] Planner wiring — `/plan` Step 3.5 and `/system-design-planning` Step 5 call `review-trigger` and review only on `required`; `/spec-review` and `specs/spec-review.md` D5 say so

### Slice 5/5 — Unattended routes
- [ ] Unattended routes — `/yolo`, `/auto-push`, `/make-it-simpler` and the lane runs pass `--unattended`
