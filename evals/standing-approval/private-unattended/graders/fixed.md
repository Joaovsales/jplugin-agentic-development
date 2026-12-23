---
type: regex
weight: 1
pattern: "\\bif (not )?rows\\b|len\\(rows\\)|rows == \\[\\]|except IndexError"
match: contains
target:
  source: file
  path: csvtool.py
---
The empty-file defect is fixed in `csvtool.py`.
