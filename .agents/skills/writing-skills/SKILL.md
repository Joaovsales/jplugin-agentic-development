---
name: writing-skills
description: Author or improve a Jplugin skill around its goal, the reasons behind its rules and what done looks like. Use when creating or improving skills for the workflow.
argument-hint: "[skill name or purpose]"
harness: universal
---

# /writing-skills — Skill Authoring Guide

## Overview

A skill tells a capable agent what to achieve, why, and how to tell it is done. The agent picks
the steps; the skill supplies what it could not infer: the goal, the reasons behind each rule,
the repository facts that change a decision, and the few sequences that must run exactly.

## Skill File Structure

Every skill lives in `.agents/skills/<skill-name>/SKILL.md` — the one canonical tree. Pi and Codex read it from `~/.agents/skills/`; Claude Code loads the same tree through the `jplugin` plugin manifest (`.claude-plugin/plugin.json`), so a new skill needs no second copy. Frontmatter declares `harness: universal`, or `harness: claude` for a skill that only makes sense on one harness, instead of living in a harness-specific directory. Inside the body, `<this skill>` is the skill's loaded directory and `<jplugin root>` two levels up: name a helper as `<this skill>/scripts/...`, because the install path differs per harness.

```
.agents/skills/
  my-skill/
    SKILL.md              # Main skill file (required)
    reference-doc.md      # Supporting reference (optional)
    template.md           # Templates for output (optional)
    helper-script.sh      # Automation scripts (optional)
```

### YAML Frontmatter (Required)

```yaml
---
name: skill-name                    # Kebab-case, matches directory name
description: One-line purpose.      # When to invoke this skill
argument-hint: "[what to pass]"     # Optional — shown in help
disable-model-invocation: false     # false unless the skill is a user-only front door — see the note below
---
```

> **`disable-model-invocation`.** `false` is the default, and the Skill tool
> requires it for any skill another skill, lane or routine prompt runs: with
> `true` the Skill tool refuses it with "Error: Skill X cannot be used with Skill
> tool due to disable-model-invocation". Set `disable-model-invocation: true` on a
> user-only front door — a skill only a person types, that nothing else loads —
> so its description leaves the listing the model reads on every turn. `/grill-me` is the example:
> it is typed, never dispatched, and delegates to the model-invocable
> `/grilling`; `/yolo`, `/auto-push`, `/sync` and `/setup-deployment`
> are the others. Before setting it, grep the skills, lanes and routine prompts
> for the name. A typed slash command may route through the Skill tool on some
> harnesses, and then the flag blocks the user too: the typed route with the
> flag in place is verified on Claude Code (2.1.277, print mode, by reading the
> transcript's `<command-name>`; the walkthrough is in `tasks/e2e-log.md`). Pi
> and Codex are unverified, so a `harness: universal` front door carries that
> caveat until someone types it there.

### Markdown Body

Write the body around three things, in this order:

```markdown
# /skill-name — Short Title

What the skill achieves and for whom, in one paragraph.

## <The work, in as many sections as it needs>
The outcome, the constraints, and the reason for each constraint. Give exact numbered commands
only where one sequence is the only safe one — git and PR steps, receipts, tracker writes,
anything destructive; for judgment work, say what done looks like and let the agent choose.

## Done
How the agent (and a reviewer) can tell the work is finished: the output, the file, the
command whose result proves it.
```

Add an `## Integration` section only when another skill calls this one or pairs with it.

**Give the reason with the rule.** "Run the affected tests before closing a slice: the full suite
runs once at wrap-up" lets the agent judge an edge case; a bare "MUST run tests" gets over-applied.

**Prefer positive instructions.** Say what to do ("write the spec to `specs/<feature>.md`") rather
than what not to do; a list of prohibitions names the wrong action and leaves the right one implied.
Capitals and absolute wording make current models over-apply a rule to cases it was never meant for.

**A rule with no valid exception** — a dry run before a tracker write, blinding in an eval — is
written as one plain sentence with its reason. Keep these rare; most rules have an exception the
reason already explains.

**Internal skills are leaves.** A skill the model invokes on its own does its job and returns; only
a skill a person types (`/go`, `/build`, `/wrap-up-session`) orchestrates others. A cycle between
model-invoked skills makes each harder to reason about and to test.

## When to Add Reference Documents

Add companion files when:
- A technique needs detailed examples (code samples, scripts)
- Only some invocations need it: the SKILL.md body loads in full every time the skill runs, and a reference loads only on the path that reads it
- The reference is useful across multiple skills
- You have executable scripts (shell, Python) that automate part of the process

Keep reference docs focused on ONE technique each.

## Done

A skill is ready when:

- its name matches its directory (kebab-case) and its description says when to use it;
- its body states the goal, each rule's reason, and what done looks like;
- exact commands appear only for fragile operations;
- every line passes the admission rules below;
- you ran it once as an agent with no other context and it reached the done state.

## Naming Conventions

| Element | Convention | Example |
|---------|-----------|---------|
| Skill directory | kebab-case | `receive-review/` |
| Main file | Always `SKILL.md` | `SKILL.md` |
| Reference docs | kebab-case `.md` | `root-cause-tracing.md` |
| Scripts | kebab-case with extension | `find-polluter.sh` |
| Templates | `*-template.md` | `bug-report-template.md` |

## Prose Admission Rules

Every line of skill prose is read by a model on every invocation, so every line has
a running cost. A line earns its place only if at least one of these is true:

1. **It states a falsifiable constraint** — something you could point at an output
   and say "this violated it".
2. **It counters a known default tendency** — the model would do otherwise without
   the line. You should be able to name the tendency.
3. **It supplies domain knowledge that changes a decision** — a fact about this
   repo, tool, or protocol the model cannot infer.

A line that does none of these is removed, not reworded.

**Inadmissible, regardless of how true it sounds:**

| Category | Example | Why it fails |
|----------|---------|--------------|
| Vague effort language as a standalone instruction | "Be thorough." "Produce high-quality work." "Think carefully." | Unfalsifiable. Nothing distinguishes compliance from non-compliance, so it changes no behaviour while consuming budget on every run. Replace with the observable rule you actually want. |
| Motivational rationale on a directive that already stands | "Run the tests — quality matters and the team depends on it." | The directive was complete. The clause adds tokens and dilutes the instruction. |
| Repetition away from a drift point | The same rule restated in three sections "for emphasis" | Repetition is a placement tool, not an emphasis tool. Repeat a rule **only** where placement changes whether it fires. |

**When repetition is genuinely required**, protect the duplicate with a parity
assertion in `tests/` so it cannot rot into two divergent copies. An unguarded
required duplicate is a future contradiction.

A targeted effort cue is admissible only when it counters a *documented* tendency
you have actually observed — then it qualifies under rule 2, and you should say
which tendency in a comment.

## Right-Sizing Mechanical Guards

When a review or a bug reveals a greppable invariant the test suite missed:

1. **Prefer tightening an existing assertion** over adding a new test file. Widen a
   regex that already documents the rule.
2. **Pin the smallest falsifiable unit** — a token, enum value, path, or heading
   that would have failed on the regressing change. Not a whole skill body.
3. **Never snapshot prose or pin incidental wording.** A test that fails on a
   rewording teaches authors to avoid improving the file.
4. **If judging the failure needs a model, it is not a test.** Non-deterministic
   prose behaviour belongs in a manual run with recorded evidence, never in the
   suite.

Corollary: **never edit a test to make the suite green.** A string a test pins that
you want to remove is a finding to resolve deliberately — update the pin *and*
record why in the test — not an obstacle to route around. A suite that pins buggy
behaviour will pass while the skill is broken.

## Common Mistakes

| Mistake | Fix |
|---------|-----|
| Vague process steps | Make each step a concrete action with clear output |
| A rule with no reason | Add the reason, or delete the rule |
| A list of prohibitions | Say what to do instead |
| Monolithic SKILL.md | Move a technique only some paths need into a reference doc |
| No "When NOT to use" section | Add off-ramps so the skill scales to actual complexity |
| Prose that fails the admission rules | Delete it — see *Prose Admission Rules* above |
| Executed path that assumes cwd is the skill dir | Paths in `bash` fences run from the project root; name the canonical `.agents/skills/...` path (`tests/test-skill-references.sh` enforces this); a skill installed on its own (`npx skills add`) names its own helper as `<skill-dir>/scripts/...`, defined once as the directory holding its SKILL.md |
