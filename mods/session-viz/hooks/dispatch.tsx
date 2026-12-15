import { atom, update } from 'claude-code'
import type { EngineInterface, On, RenderElement } from 'claude-code'

import type { DispatchIssue } from '../types'
import { GATES_KEPT, SPEC_PATH, emptyGates, fit, lastSegment } from './state'
import type { Draw } from './state'

const gates = atom({ plugin: 'session-viz', key: 'gates' } as const, emptyGates())

type Tier = 'planner' | 'builder' | 'scout'

type Route = Tier | 'inherit' | 'planner-floor'

/**
 * The briefs a dispatch prompt names and how each is routed (`.agents/references/model-routing.md` § Agents, § Floors):
 * a pinned tier, `inherit` the session model, or the adversarial review's planner floor. `reviewer` marks the briefs
 * whose dispatch must carry the seven contract items (review-dispatch-contract § The seven items). A brief is named by
 * its path (`references/<brief>`), the security review by its skill.
 */
const BRIEFS: ReadonlyArray<{ label: string; needle: string; route: Route; reviewer: boolean }> = [
  { label: 'adversarial-review', needle: 'references/adversarial-review.md', route: 'planner-floor', reviewer: true },
  { label: 'red-flags', needle: 'references/red-flags.md', route: 'inherit', reviewer: true },
  { label: 'reviewer', needle: 'references/reviewer.md', route: 'inherit', reviewer: true },
  { label: 'security-scan', needle: '/security-scan', route: 'inherit', reviewer: true },
  { label: 'lens-tests', needle: 'references/lens-tests.md', route: 'builder', reviewer: true },
  { label: 'delegated-slice', needle: 'references/delegated-slice.md', route: 'builder', reviewer: false },
]

type Brief = (typeof BRIEFS)[number]

/** How much of a prompt's opening names the brief it follows (and a tie-break). */
const OPENING = 600

/**
 * The brief a dispatch prompt's opening names first, undefined when it names none. A prompt opens with the brief to
 * follow, so a later mention, such as a diff or spec quoting another brief's path, does not decide the route.
 */
function briefOf(prompt: string | undefined): Brief | undefined {
  const text = (prompt ?? '').slice(0, OPENING).toLowerCase()
  let first: { brief: Brief; at: number } | undefined
  for (const brief of BRIEFS) {
    const at = text.indexOf(brief.needle)
    if (at >= 0 && (first === undefined || at < first.at)) first = { brief, at }
  }
  return first?.brief
}

/** Each contract item as the test over a lower-cased prompt that says it is present, in item order 1..7. */
const ITEM_PRESENT: ReadonlyArray<(text: string) => boolean> = [
  text => ['diff --git', '...head', 'git diff'].some(marker => text.includes(marker)),
  text => SPEC_PATH.test(text) || text.includes('no spec —') || text.includes('no spec -'),
  text => text.includes('tasks/todo.md') || text.includes('tasks/plans/'),
  text => text.includes('ambiguit'),
  text => text.includes('todo(shortcut)') || text.includes('deferrals: none'),
  text => ['introduced', 'pre-existing', 'boundary'].some(marker => text.includes(marker)),
  text => (text.includes('confidence') && text.includes('autofix_class')) || text.includes('failure:'),
]

/** The tier a model string names (an alias or a full id), undefined when it names none. */
export function tierOf(model: string): Tier | undefined {
  const name = model.toLowerCase()
  if (name.includes('opus')) return 'planner'
  if (name.includes('sonnet')) return 'builder'
  if (name.includes('haiku')) return 'scout'
  return undefined
}

/** The line an escalated fix's brief carries (`/build` § *When a fix fails twice*): the delegated slice's own return it answers. */
const ESCALATION_MARKER = 'fix failed twice:'

/** The off-tier issue text for one spawn (toasted with the mod's prefix), undefined when the dispatch follows model-routing (spec D11). */
export function offTier(e: { model?: string; parentModel: string; prompt?: string }): string | undefined {
  const brief = briefOf(e.prompt)
  if (brief === undefined || e.model === undefined) return undefined
  const tier = tierOf(e.model)
  const says = (expected: string): string => `${brief.label} dispatched on ${e.model} (${tier ?? 'unknown'}); model-routing says ${expected}`
  if (brief.route === 'inherit') return says('inherit')
  if (brief.route === 'planner-floor') {
    const parent = tierOf(e.parentModel)
    return tier === 'planner' && parent !== 'planner' ? undefined : says('inherit')
  }
  if (tier === undefined || tier === brief.route) return undefined
  // An escalated fix runs at `ceiling (builder floor)`: the planner alias on a session below planner tier.
  // /build starts the escalated brief with the `fix failed twice:` line it answers; a quote elsewhere is not one.
  const escalated = brief.label === 'delegated-slice' && tier === 'planner' && (e.prompt ?? '').trimStart().toLowerCase().startsWith(ESCALATION_MARKER)
  return escalated && tierOf(e.parentModel) !== 'planner' ? undefined : says(brief.route)
}

/**
 * The numbers (1..7) of the contract items a reviewer dispatch prompt lacks; none for any other dispatch, nor for the
 * `/quality-gate` tie-break, which takes only the disputed findings (review-dispatch-contract § The seven items).
 */
export function missingContractItems(prompt: string): number[] {
  const text = prompt.toLowerCase()
  if (briefOf(prompt)?.reviewer !== true || text.slice(0, OPENING).includes('tie-break')) return []
  return ITEM_PRESENT.flatMap((present, index) => (present(text) ? [] : [index + 1]))
}

/** Toasts each dispatch issue of one spawn and records it as a row under Gates. */
async function raise($: EngineInterface, issues: DispatchIssue[]): Promise<void> {
  for (const issue of issues) {
    $.ui.toast(`session-viz: ${issue.text}`)
    await update($, gates, current => ({ ...current, dispatch: [...current.dispatch, issue].slice(-GATES_KEPT) }))
  }
}

export function registerDispatch(on: On): void {
  // Every spawn names a type; the matcher keeps this registration distinct from the agents section's.
  on('agent.spawn', { subagentType: /./ }, async ($, e, next) => {
    const started = await next(e)
    const brief = briefOf(e.prompt)
    const type = brief === undefined ? lastSegment(e.subagentType) : brief.label
    const issues: DispatchIssue[] = []
    const tierText = offTier(e)
    if (tierText !== undefined) issues.push({ kind: 'off-tier', type, text: tierText })
    const missing = missingContractItems(e.prompt)
    if (missing.length > 0) {
      issues.push({ kind: 'contract', type, text: `${type} dispatch missing contract item(s) ${missing.join(', ')}` })
    }
    await raise($, issues)

    return started
  })
}

/** The dispatch issues drawn under the Gates section; nothing while there are none. */
export function DispatchIssues(d: Draw, issues: DispatchIssue[]): RenderElement | null {
  if (issues.length === 0) return null
  const { Box, Text } = d.t

  return (
    <Box flexDirection="column" marginBottom={1}>
      {issues.map((issue, index) => (
        <Text key={String(index)} color="yellow">
          {fit(`⚠ ${issue.text}`, d.width)}
        </Text>
      ))}
    </Box>
  )
}
