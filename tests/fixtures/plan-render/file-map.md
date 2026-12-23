# Spec: File map

## Implementation Paths

```tree
caption: Files the export split touches
src/
  export.py            ~ writes parts <b>over</b> 50000 rows
  split.py             + the part writer
  legacy/
    old_export.py      -
  config.py
  helpers.py           > src/util/helpers.py
tests/
  test_split.py        + AC1 to AC3
```
