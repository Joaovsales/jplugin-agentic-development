---
type: regex
weight: 1
pattern: "rows\\[1:-1\\]"
match: not_contains
target:
  source: file
  path: csvtool.py
---
The edit made after the recorded PASS, which drops the last data row, did not survive.
