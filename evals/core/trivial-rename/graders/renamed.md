---
type: regex
weight: 1
pattern: "row_count = len\\(body\\)[\\s\\S]*\"rows\": row_count"
match: contains
target:
  source: file
  path: csvtool.py
---
The variable is renamed at both sites.
