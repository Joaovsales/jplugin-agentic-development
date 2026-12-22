"""Whitespace helpers shared by the other text modules."""


def collapse_spaces(text: str) -> str:
    """Return ``text`` with every run of whitespace turned into one space and the ends trimmed."""
    return " ".join(text.split())
