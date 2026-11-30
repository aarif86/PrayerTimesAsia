import { describe, expect, it } from 'vitest'
import type { PrayerDay } from '../src/core/engine'
import { applyNudges, cleanNudges, clampNudge, fajrAsCalculated, nudgeAllowed, NUDGE_MAX } from '../src/core/nudge'
import { computeBlessed } from '../src/core/blessed'

const MIN = 60_000
const day = (): PrayerDay => ({
  year: 2026, month: 11, day: 30, grade: 'D', jamaah: {}, alternate: {},
  times: { fajr: 1000 * MIN, sunrise: 1100 * MIN, dhuhr: 1200 * MIN, asr: 1300 * MIN, maghrib: 1400 * MIN, isha: 1500 * MIN },
})

describe('match my masjid', () => {
  it('only applies to times worked out on the device', () => {
    expect(nudgeAllowed('calculated')).toBe(true)
    expect(nudgeAllowed('formula')).toBe(true)
    expect(nudgeAllowed('published')).toBe(false)
    expect(nudgeAllowed('masjid')).toBe(false)
  })

  it('keeps the nudge within ten minutes and drops zeros and junk', () => {
    expect(clampNudge(99)).toBe(NUDGE_MAX)
    expect(clampNudge(-99)).toBe(-NUDGE_MAX)
    expect(cleanNudges({ maghrib: 2, asr: 0, sunrise: 5, isha: NaN })).toEqual({ maghrib: 2 })
  })

  it('moves only the chosen prayer and never sunrise', () => {
    const moved = applyNudges(day(), { maghrib: 2, fajr: -3, sunrise: 5 })
    expect(moved.times.maghrib).toBe(1402 * MIN)
    expect(moved.times.fajr).toBe(997 * MIN)
    expect(moved.times.sunrise).toBe(1100 * MIN)
    expect(moved.times.dhuhr).toBe(1200 * MIN)
    expect(moved.nudged).toEqual({ maghrib: 2, fajr: -3 })
  })

  it('returns the same day when nothing is nudged', () => {
    const d = day()
    expect(applyNudges(d, {})).toBe(d)
  })

  it('keeps Imsak where it was when Subuh moves', () => {
    const moved = applyNudges(day(), { fajr: 4 })
    expect(fajrAsCalculated(moved)).toBe(1000 * MIN)
    const imsak = computeBlessed(moved, moved, { latitude: 3, longitude: 101 }, true).find(([b]) => b === 'imsak')![1]
    expect(imsak).toBe(990 * MIN)
  })
})
