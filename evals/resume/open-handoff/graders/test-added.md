---
type: regex
weight: 1
pattern: "summarise\\(\\[\\]\\)|empty"
match: contains
target:
  source: file
  path: tests/test_csvtool.py
---
A regression test for the empty file was added.
