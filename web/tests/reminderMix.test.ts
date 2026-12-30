import { describe, expect, it } from 'vitest'
import { dayNumber, type AlertPrayer } from '../src/core/alertLines'
import { cleanPets, cleanPicks, dayPick, mixFromFun, reminderLine, withPetName, type ReminderMix } from '../src/core/funLines'
import { TONE_LINES } from '../src/core/toneLinesData'

const PRAYERS: AlertPrayer[] = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']
const day = (o: number): [number, number, number] => { const d = new Date(Date.UTC(2026, 11, 1 + o)); return [d.getUTCFullYear(), d.getUTCMonth() + 1, d.getUTCDate()] }
const mix = (over: Partial<ReminderMix>): ReminderMix => ({ mixOn: true, picks: ['gentle', 'loving'], petOn: false, pets: [], ...over })
const line = (m: ReminderMix, p: AlertPrayer, o: number, lang = 'en', friday = false, ramadan = false) => reminderLine(m, lang, p, friday, ramadan, 1, ...day(o), 'Zohor', () => 'Classic Zohor')

describe('reminder mix and match', () => {
  it('has 60 lines for every voice and prayer', () => {
    for (const v of Object.values(TONE_LINES)) for (const p of PRAYERS) expect(v[p].length).toBe(60)
  })
  it('uses a different pick on each day and never the same two days running', () => {
    const picks = ['gentle', 'mindful', 'loving']
    for (let n = 0; n < 3000; n++) expect(dayPick(picks, n)).not.toBe(dayPick(picks, n + 1))
  })
  it('keeps the older single choice working', () => {
    expect(mixFromFun('plain')).toMatchObject({ mixOn: false, picks: ['classic'] })
    expect(mixFromFun('rhyme')).toMatchObject({ mixOn: false, picks: ['rhyme'] })
    expect(mixFromFun('surprise')).toMatchObject({ mixOn: true, picks: ['rhyme', 'bulletin', 'sun', 'barakah', 'arabic'] })
  })
  it('cleans picks and pet names', () => {
    expect(cleanPicks(['nope', 'gentle', 'gentle', 'loving'], true)).toEqual(['gentle', 'loving'])
    expect(cleanPicks(['gentle', 'loving'], false)).toEqual(['gentle'])
    expect(cleanPicks(undefined, true)).toEqual(['classic'])
    expect(cleanPets([' Aarif ', 'aarif', 'My Heart', 'x'.repeat(40), 'Dear', 5])).toEqual(['Aarif', 'My Heart', 'x'.repeat(20)])
  })
  it('classic and non-English fall back to the older line', () => {
    expect(line(mix({ picks: ['classic'] }), 'dhuhr', 3)).toBe('Classic Zohor')
    expect(line(mix({ picks: ['gentle'] }), 'dhuhr', 3, 'ms')).toBe('Classic Zohor')
  })
  it('a voice line is used and holds the prayer name', () => {
    const t = line(mix({ picks: ['caring'], mixOn: false }), 'dhuhr', 5)
    expect(t).toContain('Zohor')
    expect(TONE_LINES.caring.dhuhr.some((l) => l.replaceAll('{p}', 'Zohor') === t)).toBe(true)
  })
  it('does not repeat a voice line within 50 days', () => {
    const last = new Map<string, number>()
    for (let i = 0; i < 300; i++) {
      const t = line(mix({ picks: ['gentle'], mixOn: false }), 'asr', i)
      if (last.has(t)) expect(i - last.get(t)!).toBeGreaterThan(50)
      last.set(t, i)
    }
  })
  it('puts a pet name first, and styles never get one', () => {
    const m = mix({ picks: ['gentle'], mixOn: false, petOn: true, pets: ['Aarif'] })
    expect(line(m, 'fajr', 4)).toMatch(/^Aarif, /)
    const s = mix({ picks: ['rhyme'], mixOn: false, petOn: true, pets: ['Aarif'] })
    expect(line(s, 'fajr', 4)).not.toMatch(/^Aarif/)
    expect(line(mix({ picks: ['classic'], mixOn: false, petOn: true, pets: ['Habibi'] }), 'dhuhr', 4)).toBe('Habibi, classic Zohor')
  })
  it('lowers the first letter, but not for the prayer name or I', () => {
    expect(withPetName('Dear', 'Take a calm breath. Zohor is in.', 'Zohor')).toBe('Dear, take a calm breath. Zohor is in.')
    expect(withPetName('Dear', 'Zohor is here.', 'Zohor')).toBe('Dear, Zohor is here.')
    expect(withPetName('Dear', 'I hope you are well.', 'Zohor')).toBe('Dear, I hope you are well.')
  })
  it('uses the Friday and Ramadan sets only when mixing styles', () => {
    const on = mix({ picks: ['rhyme'], mixOn: true })
    const off = mix({ picks: ['rhyme'], mixOn: false })
    expect(line(on, 'dhuhr', 1, 'en', true)).not.toBe(line(off, 'dhuhr', 1, 'en', true))
    expect(line(mix({ picks: ['gentle'], mixOn: true }), 'dhuhr', 1, 'en', true)).toContain('Zohor')
  })
  it('rotates pet names across prayers and days', () => {
    const m = mix({ picks: ['gentle'], mixOn: false, petOn: true, pets: ['A', 'B', 'C'] })
    const seen = new Set<string>()
    for (const p of PRAYERS) seen.add(line(m, p, 2).split(',')[0])
    expect(seen.size).toBeGreaterThan(1)
    expect(dayNumber(...day(0))).toBeGreaterThan(0)
  })
  it('the Iftar alert follows the pick: voice and pet name, Ramadan set, or its own words', () => {
    const at = (m: ReminderMix, ramadan: boolean) => reminderLine(m, 'en', 'maghrib', false, ramadan, 3, ...day(2), 'Maghrib', () => 'break fast', true)
    const voice = at(mix({ picks: ['loving'], mixOn: false, petOn: true, pets: ['Dear'] }), true)
    expect(voice).toMatch(/^Dear, /)
    expect(voice).toContain('Maghrib')
    expect(at(mix({ picks: ['classic'], mixOn: false }), true)).toBe('break fast')
    expect(at(mix({ picks: ['rhyme'], mixOn: false }), true)).toBe('break fast')
    expect(at(mix({ picks: ['rhyme'], mixOn: true }), true)).not.toBe('break fast')
    expect(at(mix({ picks: ['rhyme'], mixOn: true }), false)).toBe('break fast')
  })
})
