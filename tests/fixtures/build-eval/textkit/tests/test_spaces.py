import unittest

from textkit.spaces import collapse_spaces


class CollapseSpacesTest(unittest.TestCase):
    def test_runs_of_whitespace_become_one_space(self):
        self.assertEqual(collapse_spaces("a  b\t\tc\nd"), "a b c d")

    def test_ends_are_trimmed(self):
        self.assertEqual(collapse_spaces("  padded  "), "padded")

    def test_empty_and_blank_give_empty(self):
        self.assertEqual(collapse_spaces(""), "")
        self.assertEqual(collapse_spaces(" \t\n "), "")

    def test_single_word_is_unchanged(self):
        self.assertEqual(collapse_spaces("word"), "word")


if __name__ == "__main__":
    unittest.main()
