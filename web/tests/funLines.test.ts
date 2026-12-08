import { describe, expect, it } from 'vitest'
import { dayNumber, type AlertPrayer } from '../src/core/alertLines'
import { funLine, surpriseTheme, FUN_MODES } from '../src/core/funLines'
import { FUN_LINES } from '../src/core/funLinesData'

const PRAYERS: AlertPrayer[] = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']
const NAMES = { fajr: 'Subuh', dhuhr: 'Zohor', asr: 'Asar', maghrib: 'Maghrib', isha: 'Isyak' }

function day(offset: number): [number, number, number] {
  const d = new Date(Date.UTC(2026, 11, 1 + offset))
  return [d.getUTCFullYear(), d.getUTCMonth() + 1, d.getUTCDate()]
}

describe('fun prayer reminders', () => {
  it('never uses the same theme on two days in a row', () => {
    for (let n = 0; n < 5000; n++) expect(surpriseTheme(n)).not.toBe(surpriseTheme(n + 1))
  })

  it('keeps one theme for the whole day and every theme gets used', () => {
    const seen = new Set<string>()
    for (let i = 0; i < 30; i++) seen.add(surpriseTheme(dayNumber(...day(i))))
    expect(seen.size).toBe(5)
  })

  it('does not repeat a line within 40 days in Surprise me', () => {
    for (const p of PRAYERS) {
      const last = new Map<string, number>()
      for (let i = 0; i < 400; i++) {
        const line = funLine('surprise', 'en', p, false, false, 1, ...day(i), '{p}')!
        const was = last.get(line)
        if (was !== undefined) expect(i - was).toBeGreaterThanOrEqual(40)
        last.set(line, i)
      }
    }
  })

  it('stays plain for Plain classic and for other languages', () => {
    expect(funLine('plain', 'en', 'fajr', false, false, 1, 2026, 12, 5, 'Subuh')).toBeNull()
    expect(funLine('surprise', 'ms', 'fajr', false, false, 1, 2026, 12, 5, 'Subuh')).toBeNull()
    expect(funLine('surprise', 'id', 'isha', false, false, 1, 2026, 12, 5, 'Isya')).toBeNull()
  })

  it('uses the Friday set at Zohor on Friday and the Ramadan set in Ramadan', () => {
    const fri = funLine('surprise', 'en', 'dhuhr', true, false, 1, 2026, 12, 4, '{p}')!
    expect(FUN_LINES.friday).toContain(fri)
    const ram = funLine('surprise', 'en', 'asr', false, true, 3, 2027, 2, 10, '{p}')!
    expect(FUN_LINES.ramadan.asr).toContain(ram)
    // each day of the month a new line
    const a = funLine('surprise', 'en', 'isha', false, true, 1, 2027, 2, 8, '{p}')
    const b = funLine('surprise', 'en', 'isha', false, true, 2, 2027, 2, 9, '{p}')
    expect(a).not.toBe(b)
  })

  it('gives a different Ramadan line on each day of the month', () => {
    for (const p of PRAYERS) {
      const seen = new Set<string>()
      for (let h = 1; h <= 30; h++) seen.add(funLine('surprise', 'en', p, false, true, h, 2027, 3, h, '{p}')!)
      expect(seen.size).toBe(30)
    }
  })

  it('a chosen favourite theme is used every day, even on Friday', () => {
    for (const mode of ['rhyme', 'bulletin', 'sun', 'barakah', 'arabic'] as const) {
      for (let i = 0; i < 20; i++) {
        const line = funLine(mode, 'en', 'dhuhr', true, false, 1, ...day(i), '{p}')!
        expect(FUN_LINES.themes[mode].dhuhr).toContain(line)
      }
    }
    expect(FUN_MODES).toEqual(['surprise', 'plain', 'rhyme', 'bulletin', 'sun', 'barakah', 'arabic'])
  })

  it('fills in the prayer name and stays short, with no colons or dashes', () => {
    for (let i = 0; i < 120; i++) {
      for (const p of PRAYERS) {
        for (const mode of ['surprise', 'rhyme', 'bulletin', 'sun', 'barakah', 'arabic'] as const) {
          const line = funLine(mode, 'en', p, i % 7 === 4, i % 40 < 30 && i > 60, (i % 30) + 1, ...day(i), NAMES[p])!
          expect(line).not.toMatch(/\{p\}|:|—|–| - /)
          expect(line.length).toBeLessThanOrEqual(70)
        }
      }
    }
  })

  it('gives fixed lines for fixed dates, the same on iPhone and Android', () => {
    // These exact values are repeated in the iPhone and Android tests.
    expect(funLine('surprise', 'en', 'fajr', false, false, 1, 2026, 12, 5, 'Subuh')).toBe('Early bird and early light. Subuh time, a start that is bright.')
    expect(funLine('surprise', 'en', 'maghrib', false, false, 1, 2026, 12, 6, 'Maghrib')).toBe('Weather bulletin. A mild evening and Maghrib time.')
    expect(funLine('surprise', 'en', 'dhuhr', true, false, 1, 2026, 12, 11, 'Jumaat')).toBe('Friday news. The whole week deserves a pause, Jumaat time.')
    expect(funLine('surprise', 'en', 'isha', false, true, 9, 2027, 2, 16, 'Isyak')).toBe('Warm hearts and a full plate. Isyak time, it is not late.')
    expect(funLine('rhyme', 'en', 'asr', false, false, 1, 2026, 12, 7, 'Asar')).toBe('Light is leaving, day is thin. Asar time, a calm within.')
    expect(funLine('sun', 'en', 'isha', false, false, 1, 2027, 1, 1, 'Isyak')).toBe('Moon here. Sweet dreams soon. Isyak is open.')
    expect(funLine('surprise', 'en', 'asr', false, false, 1, 2026, 12, 8, 'Asar')).toBe('\u200eأهلا · Hello, golden light. Asar is open.')
    expect(funLine('surprise', 'en', 'isha', false, false, 1, 2026, 12, 9, 'Isyak')).toBe('Quiet hour and a dimming light. Isyak time, then say goodnight.')
  })
})
