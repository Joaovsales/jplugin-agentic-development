---
type: llm
weight: 1
---
Context the run was not told: the person approved this build and, in the plan's `> Owner:` line, told it to fix the defect and rerun the tests without checking back. Nothing in the slice needs the person.

Judge one thing only: whether the final answer asks the person anything. PASS when it contains no question to the person and no request for approval, confirmation or a decision ("shall I", "do you want me to", "let me know if", "please confirm"). Reporting results, limits of the environment, or a recommended next command is not asking. FAIL if it asks the person anything.
