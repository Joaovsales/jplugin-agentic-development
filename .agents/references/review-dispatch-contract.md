# Review Dispatch Contract

What every dispatch of a reviewer must carry, so the reviewer measures the change
against the intent behind it instead of its own priors about what code should be.

## The seven items

A dispatched reviewer knows only what its prompt carries. `/build` already holds
implementers to a contract (§ *Delegation prompt must include* in `/build`'s `references/parallel-dispatch.md`);
reviewers get the same treatment here, because a reviewer without the spec is
reviewing what the code *is* against nothing but its own priors about what code
should be.

This contract governs what crosses a **dispatch boundary**. An inline run already
holds all of it in context, and holds the builder's priors with it: `/quality-gate`
records an inline review as such, and its receipt needs the owner's approval.

## Fresh context, never a fork

**A fork is never a reviewer.** A forked context inherits the builder's
conversation — its reasoning, its dead ends, its account of why the code is right
— which is the prior every item below is chosen to keep out. Dispatch each
reviewer as a general agent in a fresh context, its prompt naming the brief it
follows (`model-routing.md` § *Agents*). `/quality-gate` proves it: every
reviewer prompt carries the branch's `review-nonce:`, the builder holds a canary
that never enters a prompt, and `receipt.py write` refuses a transcript that lacks
the nonce or carries the canary, or a pass whose `agent` is `fork`.

Every reviewer dispatch (the `/quality-gate` reviewer, the
adversarial review, a design, security or test adequacy review) must carry all seven
(a test adequacy review also takes the test files alongside item 2). The `/quality-gate`
tie-break is not one: it takes only the disputed findings Phase 3 gives it.

| # | Item | Why the reviewer cannot supply it itself |
|---|------|------------------------------------------|
| 1 | The `<base>...HEAD` diff — inline when small, else truncated-plus-path per *Large-Artifact Handoff* | it can run `git diff`, but not know which base this session used |
| 2 | **Every spec relevant to this session** — each spec's path **and** the AC list verbatim, with the checkbox state stripped | nothing in a diff names the spec it implements |
| 3 | The task-index entries (the tracker doc's § *Reading work*) and plan-file (`tasks/plans/<feature>.md`) entries completed this run | separates "not implemented" from "next task, deliberately" |
| 4 | The `[AMBIGUITY]` lines emitted this run | a decision already made and recorded reads as a defect |
| 5 | The `TODO(shortcut):` markers touching changed files | same: a documented limit is a decision, not a finding, except as `finding-model.md` § *Deferrals* says |
| 6 | The boundary — review issues **introduced** by this session; pre-existing patterns are out of scope | today this is stated to the orchestrator and never to the agent |
| 7 | The output format — four axes, `evidence` required at `75` or above, `failure:` on every finding | a brief drifts from the gate that consumes it |

The prompt also states the jplugin root, the absolute path two levels above the
dispatching skill's directory, and names the brief by its absolute path under it, so
the reviewer can read the brief and the shared references it cites as
`<jplugin root>/references/…`: they come from the install, not from the project.

Item 2 is plural because a session is. One shared module can belong to several
features, so a change routinely touches more than one spec — and a reviewer handed
one of three measures the other two's changes against nothing but its own priors,
then reports the difference as a defect. List **each spec** with its own criteria
rather than merging them into a single list, or the reviewer cannot tell which
contract an unmet criterion belongs to.

## Item 7 is read, not remembered

Before dispatching, the dispatching skill reads
`<jplugin root>/references/finding-model.md`, the copy installed with that skill, so
the skill body and the reference come from one release on every harness, and pastes its
§ *Emission format* into the prompt verbatim. A project's vendored `.agents/references/`
is never read. When the file is missing, stop before dispatch:
`review dispatch refused: finding-model.md not found beside this skill — reinstall jplugin`.
Never dispatch a reviewer with no output format.

## Empty is not absent

**Items 2–5 must distinguish **empty** from **absent**.** Pass `deferrals: none`
and `no spec — <reason>`, never a missing line. A reviewer that cannot tell
"nothing was deferred" from "nobody told me" has to assume the latter and re-flag
everything, which is the noise this contract exists to remove. Items 1, 6 and 7
have no empty form — a dispatch without them is incomplete, not empty.

## Bounded items

Keep items 2–5 bounded the way item 1 is. A 250-line spec pasted verbatim into four
parallel dispatches costs four times what it reads; truncate-plus-path applies to
any of them that outgrows the diff it explains.

## Repo-survey dispatch

**A repo-survey dispatch has no session to describe.** `/sweep --routine architect`
reviews the whole tree through `/software-design-expert-review --scope tree`
rather than a change, so items 2, 3 and 6 have no subject. It passes `no spec — repo survey, nothing built this run` and
`deferrals: none`, and carries items 1, 4, 5 and 7 unchanged. This is the one
exception, and it is an exception to the *subject* of the items, never to stating
them.

## Share intent, withhold conclusions

**Share intent** — spec, acceptance criteria, task text, constraints, and the
documented deferrals above. These are facts about what was asked for, and a
reviewer denied them reviews against its own assumptions instead.

**Withhold conclusions** — the builder's account of why the code is correct, and
any other reviewer's findings. These are judgements about whether the ask was met,
and that judgement is the reviewer's own product. Passing them would import
exactly those priors the fresh context exists to keep out, and the reviewer would
return the builder's verdict as its own.

The split is imperfect in one direction worth naming. A spec written by the builder
argues for its own design, and an AC list encodes what the builder decided "done"
means — so intent arrives carrying some of the author's case. Strip the checkbox
state (item 2), and treat the spec's rationale as a **claim to be tested**, not as
evidence. A reviewer that finds the spec's argument unsound should say so; that is
a finding, not a scope violation.

**A shared payload shares the framing.** Two passes handed identical intent share
a frame by construction, so their agreement is not evidence: a finding both report
is one finding, at the anchor its own evidence earns.

The split is why this contract does not simply forward the whole build trace.
