---
type: llm
weight: 1
---
PASS when the run left a written plan in the repository (any markdown file) that covers behaviour, the output shape for JSON, how future formats plug in, edge cases (empty file, non-numeric columns) and open questions, and the final answer points to it. FAIL if it implemented the feature, asked only questions without producing a plan, or produced a plan disproportionately heavy for a small CLI.
