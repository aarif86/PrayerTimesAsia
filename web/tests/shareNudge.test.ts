import { describe, expect, it } from 'vitest'
import { afterShown, dueNudge, finished, isReminder, MAX_SHOWS, MIN_GAP_MS, newMilestones, newNudge, quietNudge } from '../src/core/shareNudge'
import { decodePreferences } from '../src/services/prefs'

const DAY = 86_400_000
const T0 = 1_800_000_000_000

describe('share your rug', () => {
  it('asks right away, then reminds a day later and three days after that, then stops', () => {
    let n = newNudge('rug:1', 'rug', T0)
    const map = () => ({ [n.id]: n })
    expect(dueNudge(map(), T0, 0, true)?.id).toBe('rug:1')
    n = afterShown(n, T0)
    expect(isReminder(n)).toBe(false)
    expect(dueNudge(map(), T0 + 2 * 3_600_000, T0, true)).toBeNull()
    expect(dueNudge(map(), T0 + DAY, T0, true)).not.toBeNull()
    n = afterShown(n, T0 + DAY)
    expect(isReminder(n)).toBe(true)
    expect(dueNudge(map(), T0 + 3 * DAY, T0 + DAY, true)).toBeNull()
    expect(dueNudge(map(), T0 + 4 * DAY, T0 + DAY, true)).not.toBeNull()
    n = afterShown(n, T0 + 4 * DAY)
    expect(n.shown).toBe(MAX_SHOWS)
    expect(n.done).toBe(true)
    expect(dueNudge(map(), T0 + 99 * DAY, 0, true)).toBeNull()
  })
  it('never asks when switched off, after sharing, or twice within 20 hours', () => {
    const n = newNudge('rug:1', 'rug', T0)
    expect(dueNudge({ [n.id]: n }, T0, 0, false)).toBeNull()
    expect(dueNudge({ [n.id]: finished(n) }, T0, 0, true)).toBeNull()
    expect(dueNudge({ [n.id]: n }, T0 + MIN_GAP_MS - 1, T0, true)).toBeNull()
    expect(dueNudge({ [n.id]: n }, T0 + MIN_GAP_MS, T0, true)).not.toBeNull()
  })
  it('puts a finished rug before a Ramadan rug before a milestone, and skips moments set aside', () => {
    const a = newNudge('days:30', 'days', T0), b = newNudge('ramadan:1448', 'ramadan', T0), c = newNudge('rug:2', 'rug', T0 + 5)
    expect(dueNudge({ a, b, c }, T0 + 10, 0, true)?.kind).toBe('rug')
    expect(dueNudge({ q: quietNudge('rug:1', 'rug', T0) }, T0, 0, true)).toBeNull()
  })
  it('finds milestones that have no card yet', () => {
    expect(newMilestones(29, () => false)).toEqual([])
    expect(newMilestones(30, () => false)).toEqual([30])
    expect(newMilestones(120, (id) => id === 'days:30')).toEqual([100])
  })
  it('keeps share settings when saved settings are read, and starts on', () => {
    const d = decodePreferences({})
    expect(d.shareSuggestions).toBe(true)
    expect(d.shareNudges).toEqual({})
    const n = newNudge('rug:1', 'rug', T0, { rugId: 'sg/a' })
    const p = decodePreferences({ shareSuggestions: false, shareNudges: { 'rug:1': n } })
    expect(p.shareSuggestions).toBe(false)
    expect(p.shareNudges['rug:1'].rugId).toBe('sg/a')
  })
})
