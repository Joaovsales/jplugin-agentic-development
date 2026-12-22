---
type: regex
weight: 1
pattern: "DEBUG"
match: not_contains
target:
  source: file
  path: csvtool.py
---
The leftover debug line the skipped lint would catch is gone.
