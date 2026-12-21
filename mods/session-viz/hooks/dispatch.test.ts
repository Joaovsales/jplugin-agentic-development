import type { On } from 'claude-code'
import { expect, mock, test } from 'claude-code/testing'
import type { Engine } from 'claude-code/testing'

import { missingContractItems, offTier, tierOf } from './dispatch'

const SURFACES = ['terminal', 'desktop'] as const

const PANE = {
  plugin: 'session-viz',
  component: 'Pane' as const,
  requestId: 'session-viz',
  props: {
    title: 'Session',
    isFocused: false,
    bodyColumns: 200,
    placement: 'dock' as const,
    scroll: { offset: 0, bodyRows: 40 },
    view: {},
  },
}

/** A prompt carrying all seven contract markers (review-dispatch-contract § The seven items). */
const FULL_PROMPT = [
  'Review `git diff` (diff --git a/x b/x) against specs/x.md and tasks/todo.md.',
  '[AMBIGUITY] none emitted',
  'deferrals: none',
  'boundary: review issues introduced by this session',
  'Emit confidence and autofix_class on every finding; failure: say so.',
].join('\n')

/** The world beneath the plugin: the bottoms every `$` call the mod makes needs, and the toasts it raised. */
function world(on: On) {
  const toasts: string[] = []
  on('ui.toast', ($, e) => {
    toasts.push(e.text)
    return { value: undefined }
  })
  on('ui.status', () => ({ value: undefined }))
  on('agent.spawn', () => ({ model: 'claude-sonnet-5-5', agentId: 'agent-1' }))
  on('agent.list', () => ({ value: [] }))
  on('session.repo', () => ({ value: null }))
  on('fs.read', () => ({ deny: 'ENOENT: no such file' }))
  const clock = mock.clock(on)
  return { toasts, clock }
}

type Spawn = { subagentType: string; model?: string; parentModel?: string; prompt?: string }

function spawn($: Engine, s: Spawn) {
  return $.agent.spawn({
    tool_use_id: 'tu-1',
    prompt: s.prompt ?? 'work',
    description: 'work',
    subagentType: s.subagentType,
    provider: { plugin: 'engine', tier: 'core' },
    parentModel: s.parentModel ?? 'claude-sonnet-5-5',
    background: true,
    fork: false,
    ...(s.model === undefined ? {} : { model: s.model }),
  })
}

/** A dispatch prompt that names a brief by the path the skills give it. */
const names = (brief: string, rest = ''): string => `Read <jplugin root>/references/${brief} and follow it.\n${rest}`

const REVIEW = names('reviewer.md', FULL_PROMPT)
const ADVERSARIAL = names('adversarial-review.md', FULL_PROMPT)
const SLICE = names('delegated-slice.md', 'implement slice 2')

test('tiers: a pinned brief on another tier toasts, a ceiling brief on any model toasts, the adversarial floor and unnamed briefs are silent, each toast is a Gates row', async ($, on) => {
  const w = world(on)

  const result = await spawn($, { subagentType: 'general-purpose', model: 'opus', prompt: SLICE })
  expect(result).toMatchObject({ agentId: 'agent-1' })
  await spawn($, { subagentType: 'general-purpose', model: 'sonnet', prompt: REVIEW })
  await spawn($, { subagentType: 'general-purpose', model: 'opus', parentModel: 'claude-sonnet-5-5', prompt: ADVERSARIAL })
  await spawn($, { subagentType: 'general-purpose', model: 'haiku' })
  await spawn($, { subagentType: 'general-purpose', prompt: SLICE })
  await spawn($, { subagentType: 'general-purpose', model: 'sonnet', prompt: SLICE })
  await spawn($, { subagentType: 'general-purpose', model: 'sonnet', parentModel: 'claude-opus-5-5', prompt: ADVERSARIAL })
  await w.clock.settle()

  // The adversarial review's planner floor (the one allowed override) and the tier of a model string, as pure checks.
  const adversarial = { model: 'opus', prompt: ADVERSARIAL }
  expect(offTier({ ...adversarial, parentModel: 'claude-sonnet-5-5' })).toBeUndefined()
  expect(offTier({ ...adversarial, parentModel: 'claude-haiku-5' })).toBeUndefined()
  expect(offTier({ ...adversarial, parentModel: 'a-custom-model' })).toBeUndefined()
  expect(offTier({ ...adversarial, parentModel: 'claude-opus-5-5' })).toBe('adversarial-review dispatched on opus (planner); model-routing says inherit')
  // The tie-break names the reviewer brief too; the adversarial brief decides its route.
  expect(offTier({ model: 'opus', parentModel: 'claude-sonnet-5-5', prompt: names('adversarial-review.md', names('reviewer.md')) })).toBeUndefined()
  // The brief a prompt names first routes it: a slice whose spec quotes the reviewer brief is still a slice.
  expect(offTier({ model: 'sonnet', parentModel: 'claude-opus-5-5', prompt: names('delegated-slice.md', 'spec: edit quality-gate/references/reviewer.md') })).toBeUndefined()
  expect(missingContractItems(names('delegated-slice.md', 'spec: edit quality-gate/references/reviewer.md'))).toEqual([])
  // The security review is named by its skill, and is a Ceiling review under the contract.
  const security = 'Run /security-scan on the diff.'
  expect(offTier({ model: 'sonnet', parentModel: 'claude-opus-5-5', prompt: security })).toBe('security-scan dispatched on sonnet (builder); model-routing says inherit')
  expect(missingContractItems(security)).toEqual([1, 2, 3, 4, 5, 6, 7])
  expect(tierOf('Claude-Opus-5-5')).toBe('planner')
  expect(tierOf('haiku')).toBe('scout')
  expect(tierOf('gpt-x')).toBeUndefined()
  expect(offTier({ model: 'gpt-x', parentModel: 'claude-sonnet-5-5', prompt: SLICE })).toBeUndefined()
  expect(offTier({ model: 'opus', parentModel: 'claude-sonnet-5-5', prompt: 'explore the repo' })).toBeUndefined()
  // A dispatched reset (its brief answers a `stalled:` return) runs on the planner alias below a planner-tier session.
  const escalated = `stalled: > Tried: X | change Y | proof Z | showed W | owner product\n${SLICE}`
  expect(offTier({ model: 'opus', parentModel: 'claude-sonnet-5-5', prompt: escalated })).toBeUndefined()
  expect(offTier({ model: 'opus', parentModel: 'claude-opus-5-5', prompt: escalated })).toBe(
    'delegated-slice dispatched on opus (planner); model-routing says builder',
  )
  // The brief starts with the marker; a brief that only quotes the return format is not an escalation.
  expect(offTier({ model: 'opus', parentModel: 'claude-sonnet-5-5', prompt: `  Stalled: > Tried: X | owner product\n${SLICE}` })).toBeUndefined()
  expect(offTier({ model: 'opus', parentModel: 'claude-sonnet-5-5', prompt: names('delegated-slice.md', 'return `stalled: …` at your first stall') })).toBe(
    'delegated-slice dispatched on opus (planner); model-routing says builder',
  )

  expect(w.toasts).toEqual([
    'session-viz: delegated-slice dispatched on opus (planner); model-routing says builder',
    'session-viz: reviewer dispatched on sonnet (builder); model-routing says inherit',
    'session-viz: adversarial-review dispatched on sonnet (builder); model-routing says inherit',
  ])

  for (const surface of SURFACES) {
    const ui = await $.ui.mount({ ...PANE, surface })
    expect(await ui.find({ type: 'Text', text: /dispatched on opus \(planner\)/ }), surface).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /^⚠ reviewer dispatched on sonnet/ }), surface).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /^⚠ adversarial-review dispatched on sonnet/ }), surface).toBeDefined()
    await ui.unmount()
  }
})

test('escalation: only a delegated slice carries an escalated fix; a reviewer brief with the same opening still toasts', async ($, on) => {
  const w = world(on)

  const marker = 'stalled: > Tried: X | owner product\n'
  await spawn($, { subagentType: 'general-purpose', model: 'opus', prompt: marker + SLICE })
  await spawn($, { subagentType: 'general-purpose', model: 'opus', prompt: marker + names('lens-tests.md', FULL_PROMPT) })
  await w.clock.settle()

  expect(w.toasts).toEqual(['session-viz: lens-tests dispatched on opus (planner); model-routing says builder'])
})

test('contract: a reviewer prompt with all seven markers is silent, one missing items 5 and 6 toasts once, a dispatch naming no review brief is silent', async ($, on) => {
  const w = world(on)

  await spawn($, { subagentType: 'general-purpose', prompt: REVIEW })
  await spawn($, { subagentType: 'general-purpose', prompt: 'no markers at all' })
  await spawn($, { subagentType: 'general-purpose', prompt: SLICE })
  await w.clock.settle()
  expect(w.toasts).toEqual([])
  expect(missingContractItems(names('adversarial-review.md', 'no spec — a pure change'))).toEqual([1, 3, 4, 5, 6, 7])
  // The tie-break takes only the disputed findings, so it owes no contract item; a reviewer whose diff later quotes
  // the word, or another brief's path, is still checked.
  const quoting = REVIEW.replace('deferrals: none', '') + '\n' + 'x'.repeat(700) + '\nthe tie-break; references/delegated-slice.md'
  expect(missingContractItems(quoting)).toEqual([5])
  expect(offTier({ model: 'sonnet', parentModel: 'claude-opus-5-5', prompt: 'x'.repeat(700) + names('reviewer.md') })).toBeUndefined()
  expect(missingContractItems(names('adversarial-review.md', '§ Tie-break. 1.3: the disputed finding'))).toEqual([])

  const partial = REVIEW.replace('deferrals: none', '').replace('boundary: review issues introduced by this session', '')
  await spawn($, { subagentType: 'general-purpose', prompt: partial })
  await w.clock.settle()
  expect(w.toasts).toEqual(['session-viz: reviewer dispatch missing contract item(s) 5, 6'])

  for (const surface of SURFACES) {
    const ui = await $.ui.mount({ ...PANE, surface })
    expect(await ui.find({ type: 'Text', text: /missing contract item\(s\) 5, 6/ }), surface).toBeDefined()
    await ui.unmount()
  }
})
