---
name: grilling
description: Interview the user relentlessly about a plan, decision, or idea until a shared understanding is reached, working the design tree in frontier rounds with a recommended answer on every question. Use when the user wants to stress-test their thinking, uses any 'grill' phrasing, or when another skill needs the decisions behind a piece of work settled before it acts.
argument-hint: "[plan, decision, or idea to grill]"
disable-model-invocation: false
harness: universal
---

# /grilling — Frontier-Round Interview

## Overview

Interview the user until you reach a shared understanding. Map the subject as a
**design tree**: every decision branches into the decisions that hang off it.
The product is the settled tree, held in the conversation. Ordinary single-session
grilling writes nothing; the caller decides what to record. To resume in a fresh
session, explicitly invoke `/grilling` and name the intended feature or draft. A
pause alone is not a save request. During grilling, write to that existing draft
only on an explicit save or handoff request for the known target.

## The Process

### 1. Root the tree

The argument is the root. When another skill invokes this, the surrounding task
is the root. List the decisions that hang off it before answering any of them.
A caller may hand you seed questions along with the root; fold them into the
first frontier under the same prerequisite rule as every other question, never
ahead of it.

### 2. Compute the frontier

The **frontier** is every decision whose prerequisites are already settled: the
questions you can ask now without guessing at answers you have not heard yet. A
question whose answer depends on another question still open in this round
belongs to a later round, not this one.

### 3. Ask the whole frontier in one round

Number each question and give your recommended answer on its own line:

```
❓ **Q1** - **<question title>**: <question body, may run several paragraphs and include multiple choices>

➡️ <your recommended answer>

---

❓ **Q2** - **<question title>**: <question body>

➡️ <your recommended answer>
```

Every question carries a recommendation, and is worded so that "yes" accepts
it. A question without one is either a
fact you should have looked up or a decision you are handing back unframed.
Prefer multiple-choice bodies: they are faster to answer and leave less room
for ambiguity.

### 4. Facts are yours, decisions are the user's

When a frontier question needs a fact from the environment (filesystem, tools,
documentation), dispatch a read-only Scout-tier lookup (the `Explore` agent
on Claude Code, per `<this skill>/../../references/model-routing.md` § *Tiers*; the `scout`
builtin on Pi) rather than asking the user for anything you could look up.
On Codex, use the managed `explorer` role for that read-only lookup; its model
and effort come from `config/agent-policy.toml`.
The lookup reads; it never edits, so "writes nothing" holds whatever it
finds. Do not block on it: a running lookup is an
unsettled prerequisite, so only the questions downstream of it wait for the
sub-agent to report. Ask the rest of the frontier now.

Decisions are the user's. Put each to them and wait for the answer.

### 5. Recompute and repeat

Each round of answers reshapes the tree: settled decisions push the frontier
outward and unblock the questions that depended on them. Recompute the
frontier and ask the next round.

The frontier is your judgement, not a computed graph. When the user says two
questions in one round depended on each other, reopen that branch and
recompute the next round from the reopened state.

### 6. End condition

The session is done when the frontier is empty: every branch of the design
tree visited, every fact looked up, nothing left silently assumed. Do not act on the outcome until
the user confirms you have reached a shared understanding.

### Resumable planning

Only save when the user explicitly asks to save or hand off the interview for a
feature or draft they identified in the current request or conversation. If the
feature or draft is unidentified or ambiguous, ask which one they mean and make
no writes; a sole candidate file does not establish the target. The identified
feature's existing `specs/<feature>.md` draft is eligible only if it has a
`## Decisions` table with existing `Source` and `Why` columns. If it is missing,
mismatched, lacks that table, or lacks either column, ask for a compatible draft
and make no writes. Do not create a second draft, add columns, convert its schema,
or write to another feature's spec. Save the goal and settled answers in its
existing Decisions table, preserving its columns and content. Keep undecided
questions open; put a material prerequisite in the existing Why column. Mark user
choices separately from agent assumptions in the existing Source field; never
present an assumption as a user decision. If the interview began through
`/grill-me`, it remains read-only; the user must explicitly start `/grilling`
before any save or handoff can write.

On resume, read that draft as the handoff. Carry settled decisions forward
without asking again. Ask only open questions whose prerequisites are settled;
leave dependent questions open until their prerequisites resolve. End grilling
at its existing confirmation gate. Do not start `/plan` merely because the
frontier is settled or the user confirms the shared understanding. If the user
explicitly asks to plan, the caller can then start the existing `/plan` flow and
carry forward the draft's Decisions table. A normal one-session interview
remains conversational and does not write a draft unless the user explicitly
asks to save or hand off.

## Opt-out

A user who prefers the sequential rhythm adds the line
`When grilling, ask one question at a time.` to `CLAUDE.local.md` (Claude Code)
or `~/.pi/agent/AGENTS.md` (Pi). Honour it: one question per turn, each still
carrying its ➡️ recommendation.

## Integration

- Called by: `/grill-me` (typed by the user, writes nothing) and `/brainstorm`
  Step 3 (with its domain-modeling layer active).
- Writes: nothing for ordinary single-session interviews; resumable planning
  records decisions in the existing draft spec as described above.

## Provenance

Adapted from `skills/productivity/grilling/SKILL.md` in
[mattpocock/skills](https://github.com/mattpocock/skills) at revision
`5bcbabacf49c8158152a05ce361e0b5b846dd888`. The design tree, frontier rounds,
the round format and the facts-versus-decisions split are upstream's. The
Scout-tier dispatch, the opt-out line and the dependency-reopen rule are local.
The upstream MIT notice is bundled as `LICENSE.mattpocock`; repository-level
provenance is in `THIRD_PARTY_NOTICES.md`.
