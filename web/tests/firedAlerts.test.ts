import { describe, expect, it } from 'vitest'
import { alreadyFired, claimAlert } from '../src/services/firedAlerts'

function fakeStorage() {
  const m = new Map<string, string>()
  return { getItem: (k: string) => m.get(k) ?? null, setItem: (k: string, v: string) => void m.set(k, v) }
}

describe('one alert, once', () => {
  it('lets only the first tab play an alert', () => {
    const s = fakeStorage()
    expect(claimAlert('2026-11-29-fajr', 1000, s, 'tabA')).toBe(true)
    expect(claimAlert('2026-11-29-fajr', 1001, s, 'tabB')).toBe(false)
  })
  it('stays quiet after a reload of the same tab', () => {
    const s = fakeStorage()
    expect(claimAlert('2026-11-29-asr', 1000, s, 'tabA')).toBe(true)
    // The reloaded page is a new tab to the code, and checks before arming.
    expect(alreadyFired('2026-11-29-asr', s)).toBe(true)
    expect(claimAlert('2026-11-29-asr', 2000, s, 'tabA-after-reload')).toBe(false)
  })
  it('keeps different alerts apart and forgets old notes', () => {
    const s = fakeStorage()
    expect(claimAlert('a', 0, s, 'x')).toBe(true)
    expect(claimAlert('b', 10, s, 'y')).toBe(true)
    expect(claimAlert('c', 4 * 86_400_000, s, 'z')).toBe(true)
    expect(alreadyFired('a', s)).toBe(false)
  })
  it('still plays when storage is not available', () => {
    expect(claimAlert('x', 1, null)).toBe(true)
  })
})
