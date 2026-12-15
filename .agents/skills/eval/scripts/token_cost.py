#!/usr/bin/env python3
"""token_cost.py — an estimate in USD of billed tokens, from one price table.

`estimate(usage_by_model)` takes what `read_transcript.session_usage` returns,
`{model: {billing class: tokens}}`, and returns `(usd, unpriced)`: `usd` is None
exactly when `unpriced` names a model the table has no price for, so a partial
total is never reported as the whole.

Prices are Anthropic first-party API list prices in USD per million tokens, as
of PRICES_AS_OF. A cache write costs 1.25x input for the five-minute lifetime
and 2x for the one-hour lifetime. Not modelled, so an estimate is high or low
by them: batch and priority tiers, long-context surcharges (Claude Haiku 5.5
above 100K input), and any negotiated rate. A fast-mode model
(`<id>/fast`, see read_transcript.FAST_SUFFIX) has no row and is unpriced.
"""

from __future__ import annotations

import re
from typing import Dict, List, Mapping, Optional, Tuple

PRICES_AS_OF = "2026-11-03"

# model id: (input, cache read, output) in USD per million tokens.
_RATES = {
    "claude-fable-5-2": (8.00, 0.20, 40.00),
    "claude-mythos-5-2": (8.00, 0.20, 40.00),
    "claude-fable-5-1": (10.00, 0.25, 50.00),
    "claude-mythos-5-1": (10.00, 0.25, 50.00),
    "claude-fable-5": (10.00, 1.00, 50.00),
    "claude-mythos-5": (10.00, 1.00, 50.00),
    "claude-opus-5-5": (4.00, 0.20, 20.00),
    "claude-opus-5": (5.00, 0.50, 25.00),
    "claude-opus-4-8": (5.00, 0.50, 25.00),
    "claude-opus-4-7": (5.00, 0.50, 25.00),
    "claude-opus-4-6": (5.00, 0.50, 25.00),
    "claude-sonnet-5-5": (2.00, 0.10, 10.00),
    "claude-sonnet-5": (2.00, 0.20, 10.00),
    "claude-sonnet-4-6": (3.00, 0.30, 15.00),
    "claude-haiku-5-5": (0.10, 0.01, 0.50),
    "claude-haiku-4-5": (1.00, 0.10, 5.00),
}
# A dated snapshot id (`claude-haiku-4-5-20251001`) is priced as its model.
_SNAPSHOT = re.compile(r"-\d{8}$")


def price(model: str) -> Optional[Dict[str, float]]:
    """USD per million tokens of each billing class, or None for an unpriced model."""
    rates = _RATES.get(_SNAPSHOT.sub("", model))
    if rates is None:
        return None
    base, read, out = rates
    return {"input": base, "cache_write_5m": base * 1.25, "cache_write_1h": base * 2,
            "cache_read": read, "output": out}


def estimate(usage_by_model: Mapping[str, Mapping[str, int]]) -> Tuple[Optional[float], List[str]]:
    """(USD, unpriced models): the cost of the tokens, or (None, the models with no price)."""
    total, unpriced = 0.0, []
    for model in sorted(usage_by_model):
        rates = price(model)
        if rates is None:
            unpriced.append(model)
            continue
        total += sum(rates[cls] * count for cls, count in usage_by_model[model].items()) / 1_000_000
    return (None, unpriced) if unpriced else (total, [])
