## Plan: Variant-lift holdout and two-baseline promotion
> Spec: specs/eval-holdout.md
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/443

### Slice 1/1 — variant-lift holdout
- [x] variant-lift holdout — `variant-holdout.py` split and verdict, and § Mode B steps that use them

> Handover: `variant-holdout.py` (split / verdict, refusals exit 2 through `read_transcript.run`) and § Mode B steps 2–5 landed in c38c166; `bash tests/test-eval-variant-holdout.sh` 40 passed, 0 failed. Surface check: only the three Surface files changed. No later slice.
