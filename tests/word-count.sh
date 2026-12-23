# tests/word-count.sh — the word measure every word-limit test uses. Source it
# after tests/lib.sh, which sets TEST_PYTHON.
#
# A limit such as "at most 1,500 words" means GNU `wc -w` in the C locale: a
# whitespace-separated token is a word when it holds a printable ASCII
# character, so a standalone `§`, `—` or `→` is not. It is counted in Python
# because `wc` itself varies by host: GNU `wc` counts those tokens under a UTF-8
# locale, and the uutils `wc` on Ubuntu 26.04 runners counts every token.
#
#   count_words <file>...   # prints the total over every file

count_words() {
  "$TEST_PYTHON" -c 'import re, sys
print(sum(1 for p in sys.argv[1:] for w in open(p, encoding="utf-8").read().split() if re.search("[!-~]", w)))' "$@"
}
