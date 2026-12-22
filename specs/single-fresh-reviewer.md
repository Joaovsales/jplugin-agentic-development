# Single fresh-context reviewer for /quality-gate

Issue #507. Evidence: the A/B study comments on #507 (the first study, then a follow-up
run with Arm B at Arm A's budget and harder seeded defects).

## Behavior

`/quality-gate` replaces its five review phases with one review dispatch. The new
pipeline:

1. Phase 0, gate integrity, is unchanged.
2. One `code-reviewer`, fresh context, reads all six lens files (structure, deslop,
   security, design, tests, and `feedback` since `specs/feedback-lens.md`) and reports one line per lens plus numbered findings.
   An optional second independent pass is the depth knob. Its findings are merged
   and deduplicated.
3. The builder applies the findings the Apply Gate clears. It disputes a finding only
   in writing, one reason per finding.
4. A `critic` tie-break runs only when a finding is disputed. It sees just those
   findings and decides UPHOLD or REJECT.
5. The affected tests run.
6. The receipt is written.

The receipt accepts a dispatched review only with verifiable separate-dispatch
evidence. An inline review derives at best HOLD, so it needs the owner's approval
(`receipt.py approve`). Independence accounting and agreement promotion are gone.

## Inputs

- `receipt.py nonce` mints, per branch, a `review-nonce` (goes into every reviewer
  prompt) and a `builder-canary` (printed into the builder's context only, never
  passed to a reviewer).
- The outcome's `review` object:

  ```json
  {"dispatch": "dispatched" | "inline", "reason": "<why inline>",
   "passes": [{"agent": "code-reviewer", "dispatch_id": "<harness id>",
               "transcript": "<path>", "output": "<path>"}],
   "disputes": [{"finding": "1.3", "reason": "<builder's reason>"}],
   "tiebreak": {"agent": "critic", "dispatch_id": "...", "transcript": "...", "output": "..."}}
  ```

- An `unresolved` entry may carry `"id": "<pass>.<n>"`.

## Outputs

- The receipt is `quality-receipt/2`. It records the review dispatch, every pass's
  agent, dispatch id, transcript and output sha256 and per-lens counts, and each
  dispute with its decision.
- `reviewers` and `design_verdict` are gone.

## Edge Cases

| Case | Result |
|------|--------|
| `agent` is `fork` (or empty), or there is no `dispatch_id` | refused |
| Transcript or output file missing | refused |
| Transcript lacks the review nonce | refused: not this gate's dispatch |
| Transcript contains the builder canary | refused: the reviewer inherited the builder's context |
| A lens line is missing, duplicated, or collapsed onto one line | refused: missing lens line |
| A finding has no number, or no `(lens: <name>)` tag | refused |
| A lens line count differs from the findings tagged with that lens | refused |
| More than two passes | refused |
| A dispute with no `tiebreak`, or a tie-break output that does not decide every dispute | refused |
| A rejected finding still listed in `unresolved` | refused |
| Inline review with no `reason` | refused |
| Inline review that is otherwise clean | verdict HOLD |
| Receipt of schema 1 | `check` reports `stale schema`, so the gate re-runs |

## Decisions

| # | Decision | Status |
|---|----------|--------|
| 1 | The reviewer is the existing `code-reviewer` persona (Ceiling tier, already "dispatched by /quality-gate"), not a new agent | settled |
| 2 | The lenses are reference files under `quality-gate/references/lens-*.md`, read by the reviewer (the `/sweep` lens-file pattern), not five catalog skills | settled |
| 3 | Separate dispatch is shown by the nonce in the reviewer's own transcript plus the absence of the builder canary there. A fork inherits the canary; a fresh context cannot know it | settled |
| 4 | The canary check holds only when the harness writes inherited context into the child transcript. The `agent: fork` refusal covers a self-declared fork. The contract forbids forks outright | settled |
| 5 | Inline review is allowed but derives HOLD; only `receipt.py approve` clears it | settled |
| 6 | Verification-promotion of an anchor-75 finding stays; agreement promotion goes | settled |
| 7 | Wrap-up (#506) is untouched; it keeps reading `unresolved` and HOLD approval exactly as before | settled |

## Acceptance Criteria

- [x] AC1: `/quality-gate` Phases 1–5 are replaced by one fresh-context reviewer whose output carries one line per lens, even when empty; `receipt.py` refuses an output missing a lens line or a numbered, lens-tagged finding.
- [x] AC2: an inline review is not accepted without explicit owner approval: it derives HOLD, and only `receipt.py approve` makes it valid.
- [x] AC3: `receipt.py write` refuses a dispatched review without verifiable separate-dispatch evidence (nonce present, canary absent, dispatch id, existing transcript and output); the review-dispatch contract forbids forks as reviewers.
- [x] AC4: the tie-break runs for disputed findings only; the receipt refuses a dispute without a tie-break decision and a rejected finding left in `unresolved`.
- [x] AC5: independence accounting is removed from `finding-model.md`, `receipt.py` and every citation of it.
- [x] AC6: a second independent pass is the documented depth knob, merged and deduplicated; the receipt accepts one or two passes.

## Implementation Paths

- `.agents/skills/quality-gate/scripts/review_evidence.py` (new: evidence and output-contract checks), `receipt.py` (`nonce`, schema 2, verdict).
- `.agents/skills/quality-gate/SKILL.md` and `references/lens-*.md`.
- `.agents/agents/code-reviewer.md` and its `.claude/agents/` copy (output contract).
- `.agents/references/finding-model.md`, `.agents/references/review-dispatch-contract.md`, plus the skills citing *Independence Accounting* or *Dispatch Disclosure*.
- Tests: `tests/test-quality-receipt.sh` and the doc and convention tests that pin the old phases.
