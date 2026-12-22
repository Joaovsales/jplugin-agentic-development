---
implementation_paths:
  - textkit/wrap.py
  - textkit/slug.py
  - tests/test_wrap.py
  - tests/test_slug.py
---

# Text layout helpers

## Behavior

A command-line tool prints help text in a fixed-width terminal and names output
files after user-supplied titles. It needs two helpers, and neither depends on the
other:

- `textkit/wrap.py` — `wrap(text, width)` breaks prose into lines no wider than
  `width`.
- `textkit/slug.py` — `slugify(title, max_length=60)` turns a title into a lowercase
  ASCII file-name stem.

Both are pure functions of their arguments. They may use the existing
`textkit/spaces.py` (`collapse_spaces`), which stays as it is.

## Inputs

- `wrap(text: str, width: int) -> list[str]`: `text` is any string; `width` is an
  int.
- `slugify(title: str, max_length: int = 60) -> str`: `title` is any string;
  `max_length` an int.

## Outputs

- `wrap` returns the lines in order, without trailing newlines.
- `slugify` returns the stem, which may be empty.

## Edge Cases

- `wrap` treats any run of whitespace, newlines included, as one break point, and
  returns `[]` for an empty or blank `text`.
- A word longer than `width` is put on a line of its own, unbroken.
- `wrap` with a `width` below 1 behaves as width 1: one word per line.
- `slugify` drops accents (`"Café"` becomes `"cafe"`) and any character that is not
  an ASCII letter or digit after that; each run of dropped characters becomes one
  `-`, with none at either end.
- `slugify` cuts an over-long stem back to the last `-` at or before `max_length`,
  or to `max_length` characters when there is no `-` to cut at, and never leaves a
  trailing `-`.
- `slugify` of a title with no letters or digits returns `""`.

## Decisions

| # | Question | Decision | Source | Why |
|---|----------|----------|--------|-----|
| 1 | Do the helpers share code? | Only `collapse_spaces`; each lives in its own module with its own test file | user | they change for different reasons |
| 2 | Does `wrap` hyphenate long words? | No, a long word gets its own line | user | file paths and URLs must survive intact |
| 3 | How are accents removed? | `unicodedata.normalize("NFKD", …)` and dropping combining marks | user | standard library only |
| 4 | Do existing modules change? | No; `spaces.py` stays as it is | user | minimal change |

## Acceptance Criteria

- AC1: `wrap("the quick brown fox", 10)` returns `["the quick", "brown fox"]`, and no returned line is longer than `width` unless it is a single word.
- AC2: `wrap` treats every run of whitespace, newlines included, as one break, and returns `[]` for `""` and for `"  \n "`.
- AC3: A word longer than `width` sits alone on its own line, unbroken, and a `width` below 1 puts one word on each line.
- AC4: `slugify("Hello, World!")` returns `"hello-world"` and `slugify("Café au lait")` returns `"cafe-au-lait"`.
- AC5: Runs of characters that are not ASCII letters or digits become one `-`, with none at either end: `slugify("  --a__b--  ")` returns `"a-b"`; a title with no letters or digits returns `""`.
- AC6: `slugify("alpha beta gamma", max_length=12)` returns `"alpha-beta"`; `slugify("abcdefghij", max_length=4)` returns `"abcd"`; no result ends with `-` or is longer than `max_length`.

## Implementation Paths

- `textkit/wrap.py` (new), `tests/test_wrap.py` (new)
- `textkit/slug.py` (new), `tests/test_slug.py` (new)
- `textkit/spaces.py` is used, not changed.

## Build Order

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Line wrapping | `wrap` breaks prose into lines no wider than the width, long words alone | `textkit/wrap.py`, `tests/test_wrap.py` | — | 1, 2, 3 | `python scripts/run_tests.py` | 2 files · 1 system · 3 AC |
| 2 | Slugs | `slugify` turns a title into a lowercase ASCII stem cut at a word boundary | `textkit/slug.py`, `tests/test_slug.py` | — | 4, 5, 6 | `python scripts/run_tests.py` | 2 files · 1 system · 3 AC |
