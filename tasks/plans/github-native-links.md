## Plan: github-native-links
> Spec: specs/github-native-links.md
> Issue: #97

### Slice 1/2 — read-native-links
- [x] read-native-links — GitHub provider reads native parent and open blockers
> Handover: `GitHubProvider._with_native_links` fills `parent`/`depends_on` from `parent_issue_url` and open `dependencies/blocked_by` entries (fetched only when `issue_dependencies_summary` counts one); `_written_links` keeps body updates to the body's own link lines. Mock route `blocked-by-<n>.json`.
> Do not re-derive: `select` prints no limitations, so the degradation note is asserted through `show`.

### Slice 2/2 — drop-link-writes
- [x] drop-link-writes — `link_parent` makes native sub-issues; `add_dependency`, flags and the unread config key removed; docs updated
> Handover: `link_parent` posts `{"sub_issue_id": <REST id>}`; 404 falls back to `_update_task(..., write_links=True)`. `add_dependency`, capability flags `native_hierarchy`/`native_dependencies` and `dependency_strategy` gone. Mock knob `GH_MOCK_NO_SUB_ISSUES`.
> Do not re-derive: the #550 thread calls `link_parent` for deferral sub-issues; keep its signature and `LinkResult`.
