## Plan: implementation-paths-file-map
> Spec: specs/implementation-paths-file-map.md
- [ ] implementation-paths-file-map <!-- task-id: plan.specs-implementation-paths-file-map-md -->

### Slice 1/1 — File map
- [x] File map — The `tree` fence parses, renders Before and After, and the spec templates write it

> Handover: landed — `plan_tree.py` parses the `tree` fence (refusals with spec lines) and renders the Before | After figure; `plan_diagrams.parse_diagram` routes `tree`, `plan_figures.diagram_hook` draws it; theme styles `.file-map`/`.fm-*`; `/plan` and the architecture template write § Implementation Paths as a tree (the /plan template's outer fence is four backticks so the inner fence nests); spec-reconcile settles a landed tree.
> Do not re-derive: no script reads the marks; the heading `## Implementation Paths` is pinned by test-living-spec-reconciliation and test-doc-conventions.
