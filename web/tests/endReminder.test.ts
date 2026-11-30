import { describe, expect, it } from 'vitest'
import { cleanEndMinutes, endChoicesFor, endReminder, DEFAULT_END_MINUTES } from '../src/core/endReminder'

const H = 3_600_000
const win = (prayer: 'fajr' | 'asr' | 'maghrib' | 'isha', hours: number) => ({ prayer, start: 0, end: hours * H })

describe('before time ends', () => {
  it('is off for every prayer to start with', () => {
    expect(Object.values(DEFAULT_END_MINUTES).every((m) => m === 0)).toBe(true)
    expect(cleanEndMinutes(undefined)).toEqual(DEFAULT_END_MINUTES)
  })
  it('keeps only valid choices and gives Isyak only 30', () => {
    expect(cleanEndMinutes({ asr: 20, dhuhr: 7, isha: 20, fajr: 30, bogus: 10 })).toEqual({ fajr: 30, dhuhr: 0, asr: 20, maghrib: 0, isha: 0 })
    expect(cleanEndMinutes({ isha: 30 }).isha).toBe(30)
    expect(endChoicesFor('isha')).toEqual([30])
  })
  it('fires the chosen minutes before the end', () => {
    expect(endReminder(win('asr', 2.5), 20)).toEqual({ at: 2.5 * H - 20 * 60_000, left: 20 })
  })
  it('never fires earlier than a third into a short window', () => {
    const r = endReminder(win('maghrib', 1 + 5 / 60), 30)!
    expect(r.left).toBe(21)
  })
  it('does nothing when off', () => {
    expect(endReminder(win('asr', 2), 0)).toBeNull()
  })
  it('Isyak is 30 minutes before Subuh however long the night is', () => {
    expect(endReminder(win('isha', 9), 30)).toEqual({ at: 9 * H - 30 * 60_000, left: 30 })
  })
})
