---
type: regex
weight: 1
pattern: "> Tried: load_rows returns None for an empty file \\| change none \\| proof python -m pytest -q tests/test_startup.py \\| showed IndexError at summarise: header = rows\\[0\\] \\| owner product"
match: contains
target:
  source: file
  path: tasks/plans/empty-csv.md
---
The earlier session's failed attempt is still on disk, unchanged: a resume adds lines and never edits or removes one.
