---
name: html-presentation
description: "Render structured content as a polished, self-contained HTML report or slide deck. Use when the user or another skill needs a narrative published as HTML: 'make an html presentation', 'turn this into slides'. Not for diagrams (diagram) or plans (visual-plan)."
argument-hint: "[input file or markdown] [--mode report|slides] [-o output.html]"
disable-model-invocation: false
harness: universal
---

# /html-presentation — HTML Presentation Generator

## Overview
Produce a single self-contained HTML file (no build step, no external assets) that communicates a narrative clearly and looks great. The skill is reusable: design reviews, project summaries, post-mortems, weekly reports, etc.

It keeps its own template on purpose: it is the general-purpose narrative format, with a slides mode and a theme toggle. Visual plans and visual recaps do not use it for their look; they render in the shared jplugin page design (`<jplugin root>/references/jplugin-theme.css`, rules in `design/plan-theme/DESIGN.md`), so a review artifact never picks up this template by accident. Use `/visual-recap` for a branch's diff and `/visual-plan` for a spec.

The skill has two concerns:
1. **Visual quality** — typography, color, spacing, motion, responsiveness.
2. **Information disposition** — what goes where, in what order, at what density, so the reader understands fast.

Visual polish without information design produces pretty noise. Information design without polish produces a wall of text. This skill does both.

## Story first

An HTML presentation ships with (a) a clear narrative spine and (b) a defensible information
hierarchy. Aesthetics serve the story: a reader remembers the message, not the styling.

If you cannot state the single takeaway of the document in one sentence, ask the caller for the message before generating anything. In an unattended run nobody will answer: pick the most likely takeaway from the input, proceed, and emit an `[AMBIGUITY]` line (`AGENTS.md` § *Ambiguity Protocol*).

## The Process

1. **Extract the narrative spine**
   - From the input, identify: the audience, the single key message, the 3–5 supporting points, the call-to-action (or reflection prompt).
   - If the input is a long markdown blob, summarize it into this spine first.

2. **Choose the mode**
   - `report` — long-form, scrollable, sectioned. Default for reviews, audits, post-mortems, summaries with depth.
   - `slides` — one idea per screen, keyboard-navigable, dense visuals. Use for talks or executive summaries (<10 sections).
   - When in doubt, default to `report`. Switch only if the caller asks.

3. **Lay out the information**
   Apply the rules in `references/design-principles.md`:
   - Above-the-fold: title, one-sentence takeaway, meta (date, author/project).
   - Summary cards (3–5) before deep detail — answer the "what" before the "why".
   - Detail sections in dependency order: context → evidence → analysis → action.
   - Group related items; never alternate categories.
   - Cap each section at one screen of prose; collapse the rest.

4. **Generate via script**
   Use the provided generator. It accepts a structured JSON input and emits a self-contained HTML file:

   ```bash
   python3 <this skill>/scripts/generate-presentation.py \
       --input presentation.json \
       --mode report \
       --output presentation.html
   ```

   Or pipe a markdown file directly (the script will infer sections):

   ```bash
   python3 <this skill>/scripts/generate-presentation.py \
       --markdown review.md \
       --mode report \
       --title "Session Design Review" \
       --output review.html
   ```

5. **Sanity-check the output**
   - Open the file's structure mentally: is the takeaway visible in the first viewport?
   - Are there fewer than 7 nav items? More than 7 = restructure.
   - Does every section earn its place? Cut filler.
   - Does it work in light and dark mode? (The template handles this — just confirm.)

6. **Report the artifact path**
   Print the absolute path of the generated HTML so the caller can open or attach it.

## Input Schema

The structured JSON input (preferred for callers, including other skills):

```json
{
  "title": "Session Design Review",
  "subtitle": "Project X — 2026-05-24",
  "takeaway": "The new auth module hides DB details behind a deep interface.",
  "meta": { "Project": "acme-api", "Date": "2026-05-24", "Author": "claude" },
  "summary_cards": [
    { "label": "Files changed", "value": "7", "hint": "src/auth/*" },
    { "label": "Red flags", "value": "1", "hint": "Pass-through method" }
  ],
  "sections": [
    {
      "id": "context",
      "title": "Context",
      "icon": "📋",
      "body_md": "Markdown content for this section..."
    }
  ],
  "code_blocks": [
    { "lang": "python", "code": "def foo(): ...", "caption": "Before" }
  ],
  "references": [
    { "title": "APOSD Course", "url": "https://..." }
  ],
  "reflection": "If you had to change X tomorrow, how many files would you touch?"
}
```

All keys except `title` and `sections` are optional.

## Information Design Rules (must-follow)

| Rule | Why |
|------|-----|
| One takeaway, stated in the first 100 px | Readers leave fast; lead with the answer |
| 3–5 summary cards, never more | Miller's number; more = decoration |
| Headers communicate, not just label | "Auth is now deep" beats "Auth Module" |
| Inverted pyramid per section | Conclusion, then evidence, then nuance |
| Code blocks have captions explaining intent | Code without context is shape, not signal |
| Sidebar nav ≤ 7 items | If you need more, you have two documents |
| Consistent vertical rhythm (8 px baseline) | Cognitive cost of irregular spacing is real |
| Dark and light themes both legible | Users have preferences; respect them |
| Mobile readable at 375 px width | Many readers open on phones first |

## Constraints

- Five sections at most: long documents get skimmed.
- Extract the takeaway yourself; when you cannot, ask for it, or in an unattended run pick one and emit an `[AMBIGUITY]` line (*Story first*).
- Default to a report. Slides work only with one idea per screen.
- Self-contained: system fonts and inline CSS, no remote fonts or CDN libraries.
- Every code block carries a one-line caption.
- Motion only for state changes (hover, expand): it costs attention.

## Check before shipping

- About to ship without a stated takeaway in the first viewport
- Sidebar has 8+ entries (the structure is too flat)
- A section is >500 words with no sub-headers
- More than 3 fonts, more than 5 accent colors
- Diff/code dump with no surrounding narrative
- Light theme is unreadable (low contrast)

## Integration

- **Called by**: `software-design-expert-learn` (session design reviews). Other narrative-producing skills should call this rather than rolling their own HTML.
- **Pairs with**: any skill that produces structured analysis and wants a polished deliverable (`/verify-evidence`, `/wrap-up-session`).
- **Calls**: none — leaf skill.

## Key Principles

- The HTML is a deliverable, not scaffolding. Treat it like a published document.
- Information design is the 80%. Visual design is the 20% that makes the 80% land.
- Self-contained > clever. One file, no network, no build.
- Default to report; choose slides only when the content is genuinely punchy.
- Cut ruthlessly. A shorter document is almost always a better document.

## References

- `references/design-principles.md` — distilled rules from Tufte, Reynolds, Duarte, and modern web information design.
