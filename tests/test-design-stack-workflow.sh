#!/bin/bash
# Planning and build skills must carry the project-owned design contract.
. "$(dirname "$0")/lib.sh"

repo="$(cd "$(dirname "$0")/.." && pwd)"
assert_file_contains "$repo/.agents/skills/plan/SKILL.md" 'SelectionRequired' 'existing UI requires selection'
assert_file_contains "$repo/.agents/skills/plan/SKILL.md" 'spatial' 'new UI spatial default'
assert_file_contains "$repo/.agents/skills/plan/SKILL.md" 'non-UI work skips' 'non-UI bypass'
for planner in plan system-design-planning; do
  skill="$repo/.agents/skills/$planner/SKILL.md"
  assert_file_contains "$skill" 'DESIGN.md' "$planner reads project brief"
  assert_file_contains "$skill" 'design/concepts/<feature>.html' "$planner writes concept"
  assert_file_contains "$skill" 'SHA-256' "$planner binds concept digest"
  assert_file_contains "$skill" 'owner-started' "$planner requires owner review"
  assert_file_contains "$skill" 'localized UI' "$planner allows localized change"
done
build="$repo/.agents/skills/build/references/design-stack-gates.md"
assert_file_contains "$repo/.agents/skills/build/SKILL.md" 'references/design-stack-gates.md' 'build points at the design-stack gates reference'
assert_file_contains "$build" 'SelectionRequired' 'build rejects missing existing UI choice'
assert_file_contains "$build" 'ConceptReviewRequired' 'build requires concept approval'
assert_file_contains "$build" 'tasks/design-approvals/<feature>.json' 'build records approval receipt'
assert_file_contains "$build" 'prompt_sha256' 'receipt binds owner prompt'
assert_file_contains "$repo/.agents/skills/build/SKILL.md" 'references/delegated-slice.md' 'a delegated UI slice reads the delegated-slice brief'
slice_brief="$repo/.agents/skills/build/references/delegated-slice.md"
assert_file_contains "$slice_brief" 'DESIGN.md' "the delegated-slice brief reads the design brief"
assert_file_contains "$slice_brief" 'concept' "the delegated-slice brief reads the concept"
finish
