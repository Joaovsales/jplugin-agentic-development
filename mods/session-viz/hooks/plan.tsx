import { atom, read, update } from 'claude-code'
import type { EngineInterface, On, RenderElement } from 'claude-code'

import type { PlanProgress, SliceRow } from '../types'
import { EVERY, INITIAL_PHASE, SPEC_PATH, fit, updateStatus } from './state'
import type { Draw } from './state'

const phase = atom({ plugin: 'session-viz', key: 'phase' } as const, INITIAL_PHASE)

/** `slice.py`, whose `active` command owns the active-plan rule every reader shares (specs/per-session-task-files.md). */
const SLICE = '.agents/skills/slice/scripts/slice.py'

/** The tools that change the file their `file_path` names. */
const WRITERS = /^(?:Edit|Write|MultiEdit)$/
/** A plan file, `tasks/plans/<feature>.md`, either slash. */
const PLAN_PATH = /tasks[\\/]plans[\\/][^\\/]+\.md$/

/** `## Plan: <feature>` — opens a block; any later line starting `## ` ends it. */
const PLAN_HEAD = /^## Plan:\s*(.*)$/
/** `> Spec: specs/<x>.md` — the spec the block was planned from. */
const SPEC_LINE = /^>\s*Spec:\s*(\S+)/
/** `### Slice 2/5 — <name>` (the dash is U+2014; a hyphen is accepted too). */
const SLICE_HEAD = /^### Slice\s+(\d+)\/\d+\s*[—-]\s*(.*)$/
/** `- [ ] <name> …` — the slice header row: open or done, never counted as a row. */
const HEADER_ROW = /^- \[([ xX])\]/
/** `  [x] TDD: …` / `  [ ] Verify: …` — the rows that are counted. */
const COUNTED_ROW = /^\s+\[([ xX])\]\s+(?:TDD|Verify):/
/** `> Handover: …` — closes the slice it sits under. */
const HANDOVER = /^>\s*Handover:/

type Block = { feature: string; spec?: string; slices: SliceRow[]; implicit: SliceRow; open: boolean }

const newSlice = (n: number, name: string): SliceRow => ({ n, total: 0, name, rowsDone: 0, rowsTotal: 0, handover: false })

const slashed = (path: string): string => path.replace(/\\/g, '/')

function toProgress(block: Block): PlanProgress {
  const found = block.slices.length === 0 ? [block.implicit] : block.slices
  const slices = found.map(row => ({ ...row, total: found.length }))
  return {
    feature: block.feature,
    ...(block.spec === undefined ? {} : { spec: block.spec }),
    slices,
    rowsDone: slices.reduce((sum, row) => sum + row.rowsDone, 0),
    rowsTotal: slices.reduce((sum, row) => sum + row.rowsTotal, 0),
    closed: slices.filter(row => row.handover).length,
    total: slices.length,
  }
}

/** The `## Plan:` block of a plan file (D9): the recorded spec's, else the last with an open row, else the last; null with none. A plan file holds one. */
export function parsePlan(text: string, spec?: string): PlanProgress | null {
  const blocks: Block[] = []
  let block: Block | undefined
  let slice: SliceRow | undefined
  for (const line of text.replace(/\r/g, '').split('\n')) {
    const opened = PLAN_HEAD.exec(line)
    if (opened !== null) {
      const feature = opened[1]!.trim()
      block = { feature, slices: [], implicit: newSlice(1, feature), open: false }
      blocks.push(block)
      slice = block.implicit
      continue
    }
    if (block === undefined) continue
    if (line.startsWith('## ')) {
      block = undefined
      continue
    }
    const named = SPEC_LINE.exec(line)
    const heading = SLICE_HEAD.exec(line)
    const header = HEADER_ROW.exec(line)
    const row = COUNTED_ROW.exec(line)
    if (named !== null && block.spec === undefined) block.spec = named[1]
    else if (heading !== null) {
      slice = newSlice(Number(heading[1]), heading[2]!.trim())
      block.slices.push(slice)
    } else if (header !== null) block.open ||= header[1] === ' '
    else if (row !== null && slice !== undefined) {
      slice.rowsTotal += 1
      if (row[1] === ' ') block.open = true
      else slice.rowsDone += 1
    } else if (HANDOVER.test(line) && slice !== undefined) slice.handover = true
  }

  const recorded = spec === undefined ? undefined : slashed(spec)
  const chosen =
    blocks.find(b => recorded !== undefined && b.spec !== undefined && slashed(b.spec) === recorded) ??
    blocks.findLast(b => b.open) ??
    blocks.at(-1)
  return chosen === undefined ? null : toProgress(chosen)
}

/** One toast slot, so a refusal repeated on every re-read replaces itself. */
const TOAST = 'session-viz-plan'

/**
 * Where `slice.py` is: the project's own harness, else the template checkout that holds this mod
 * (`mods/session-viz/` two levels under it). Null when neither has one: no harness, no plan to draw.
 */
async function sliceScript($: EngineInterface, root: string): Promise<string | null> {
  for (const path of [`${root}/${SLICE}`, `${$.plugin.root}/../../${SLICE}`]) {
    if (await $.fs.exists(path).catch(() => false)) return path
  }
  return null
}

/**
 * The plan file to draw: `slice.py active --display`, the one rule every reader shares, plus the pane's own
 * fallback to the newest plan. Null when there is none, or when no harness or interpreter runs here; a refusal of
 * slice.py is toasted, never drawn as "no plan".
 */
async function planFile($: EngineInterface, spec?: string): Promise<string | null> {
  const root = await $.session.root()
  const script = await sliceScript($, root)
  if (script === null) return null
  const args = [script, 'active', '--display', '--repo', root, '--plans', `${root}/tasks/plans`, ...(spec === undefined ? [] : ['--spec', spec])]
  // The hooks try `python3`, then `python`; so does the pane.
  const ran =
    (await $.process.run(['python3', ...args]).catch(() => null)) ??
    (await $.process.run(['python', ...args]).catch(() => null))
  // Neither interpreter could start: this host runs no processes for the pane.
  if (ran === null) return null
  if (ran.exitCode !== 0) {
    $.ui.toast(`session-viz: active plan unknown — ${ran.stderr.trim().split('\n')[0] ?? ''}`, { place: 'bar', key: TOAST })
    return null
  }
  const path = ran.stdout.trim()
  return path === '' ? null : path
}

/** Reads the active plan file, parses it against the recorded spec and stores the result; no plan file stores null. */
async function reload($: EngineInterface): Promise<void> {
  const { spec } = await read($, phase)
  const path = await planFile($, spec)
  const parsed =
    path === null
      ? null
      : await $.fs.read(path).then(
          text => parsePlan(text, spec),
          () => null,
        )
  await updateStatus($, 'plan', () => parsed)
}

export function registerPlan(on: On): void {
  on('session.start', { cwd: EVERY }, async ($, e, next) => {
    const result = await next(e)
    await reload($)

    return result
  })

  on('tool.call', { tool: WRITERS, file_path: PLAN_PATH }, async ($, e, next) => {
    const ran = await next(e)
    await reload($)

    return ran
  })

  // The one writer of the recorded spec (spec D9): the Phase section draws it, and the plan is re-read against it here, in order.
  on('prompt.submit', { text: SPEC_PATH }, async ($, e, next) => {
    const result = await next(e)
    const spec = SPEC_PATH.exec(e.text)?.[0]
    if (spec !== undefined) await update($, phase, current => ({ ...current, spec }))
    await reload($)

    return result
  })
}

export function PlanSection(d: Draw, progress: PlanProgress | null): RenderElement {
  const { Box, Text } = d.t
  return (
    <Box flexDirection="column" marginBottom={1}>
      <Text bold>PLAN</Text>
      {progress === null ? (
        <Text dimColor>no plan block</Text>
      ) : (
        <Text>{fit(`${progress.feature} · slice ${progress.closed}/${progress.total} · rows ${progress.rowsDone}/${progress.rowsTotal}`, d.width)}</Text>
      )}
      {progress?.slices.map(row => (
        <Text key={String(row.n)} dimColor={row.handover}>
          {fit(`${row.n}/${row.total} ${row.name} · rows ${row.rowsDone}/${row.rowsTotal}${row.handover ? ' · ✓ handover' : ''}`, d.width)}
        </Text>
      ))}
    </Box>
  )
}
