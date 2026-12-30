/**
 * Fun prayer reminders, approved by Ustaz Aarif Raziff on 5 Dec 2026. Lines live
 * in data/fun-reminder-lines.json (English only for now, Malay and Indonesian
 * keep the plain lines until native writers have done their own).
 *
 * One theme for the whole day, picked from the date alone so it works offline
 * and every platform agrees. In Surprise me the day rotates Rhyme, Daily bulletin,
 * Sun talks, Barakah day and Arabic and English, never the same theme two days
 * running, and a line comes back only after about 120 days. Fridays use the Friday set at Jumaat, and Ramadan
 * uses the Ramadan rhyme set, one line for each day of the month. A chosen favourite
 * theme is used every day. Plain classic gives back the older lines.
 * Same rule in ios Core/FunLines.swift and android core FunLines.kt.
 */
import { FUN_LINES } from './funLinesData'
import { TONE_LINES } from './toneLinesData'
import { dayNumber, type AlertPrayer } from './alertLines'

export const FUN_MODES = ['surprise', 'plain', 'rhyme', 'bulletin', 'sun', 'barakah', 'arabic'] as const
export type FunMode = (typeof FUN_MODES)[number]

const THEMES = ['rhyme', 'bulletin', 'sun', 'barakah', 'arabic'] as const

const mod = (a: number, n: number) => ((a % n) + n) % n

/** The theme in Surprise me on this day (1970-01-01 is day 0). Never the same on two days in a row. */
export function surpriseTheme(day: number): (typeof THEMES)[number] {
  return THEMES[mod(day + Math.floor(day / THEMES.length), THEMES.length)]
}

/**
 * The fun line for this prayer on this date, or null when the plain line should
 * be used (Plain classic, or any language but English).
 */
export function funLine(
  mode: FunMode, lang: string, prayer: AlertPrayer, friday: boolean, ramadan: boolean, hijriDay: number,
  y: number, m: number, d: number, name: string,
): string | null {
  if (mode === 'plain' || lang !== 'en' || prayer === ('sunrise' as string)) return null
  const day = dayNumber(y, m, d)
  let line: string
  if (mode === 'surprise') {
    if (prayer === 'dhuhr' && friday) line = FUN_LINES.friday[mod(Math.floor(day / 7), FUN_LINES.friday.length)]
    else if (ramadan) { const pool = FUN_LINES.ramadan[prayer]; line = pool[mod(hijriDay - 1, pool.length)] }
    else { const pool = FUN_LINES.themes[surpriseTheme(day)][prayer]; line = pool[mod(Math.floor(day / THEMES.length), pool.length)] }
  } else {
    const pool = FUN_LINES.themes[mode][prayer]
    line = pool[mod(day, pool.length)]
  }
  return line.replaceAll('{p}', name)
}

// ---- Mix and match (30 Dec 2026): voices, styles and pet names ----

export const VOICES = ['classic', 'gentle', 'encouraging', 'mindful', 'loving', 'caring'] as const
export const STYLES = THEMES
export const REMIND_PICKS = [...VOICES, ...STYLES] as const
export type RemindPick = (typeof REMIND_PICKS)[number]
export const MAX_PET_NAMES = 3
export const MAX_PET_LENGTH = 20

export interface ReminderMix { mixOn: boolean; picks: string[]; petOn: boolean; pets: string[] }
export const DEFAULT_MIX: ReminderMix = { mixOn: false, picks: ['classic'], petOn: false, pets: [] }

/** Carry the older single choice over to the new settings. */
export function mixFromFun(mode: FunMode): ReminderMix {
  if (mode === 'surprise') return { ...DEFAULT_MIX, mixOn: true, picks: [...STYLES] }
  if (mode === 'plain') return { ...DEFAULT_MIX }
  return { ...DEFAULT_MIX, picks: [mode] }
}

/** Only known picks, no repeats. Mix off keeps one. Never empty. */
export function cleanPicks(picks: unknown, mixOn: boolean): string[] {
  const list = Array.isArray(picks) ? picks.filter((x): x is string => typeof x === 'string' && (REMIND_PICKS as readonly string[]).includes(x)) : []
  const out = [...new Set(list)]
  if (!out.length) return ['classic']
  return mixOn ? out : [out[0]]
}

/** Up to 3 names, trimmed, 20 characters at most, no repeats (any case). */
export function cleanPets(pets: unknown): string[] {
  if (!Array.isArray(pets)) return []
  const out: string[] = []
  for (const x of pets) {
    if (typeof x !== 'string') continue
    const t = [...x.replace(/[\r\n\t]+/g, ' ').trim()].slice(0, MAX_PET_LENGTH).join('').trim()
    if (t && !out.some((o) => o.toLowerCase() === t.toLowerCase())) out.push(t)
    if (out.length === MAX_PET_NAMES) break
  }
  return out.slice(0, MAX_PET_NAMES)
}

const PRAYER_INDEX: Record<string, number> = { fajr: 0, dhuhr: 1, asr: 2, maghrib: 3, isha: 4 }

/** Today's pick: one of the ticks, a different one each day. */
export function dayPick(picks: string[], day: number): string {
  return picks[mod(day, picks.length)]
}

/** The name goes first, so the first letter of the line drops to lower case, except for the prayer name and "I". */
export function withPetName(pet: string, line: string, prayerName: string): string {
  const keep = line.startsWith(prayerName) || /^I(\s|')/.test(line)
  const first = [...line][0] ?? ''
  const rest = line.slice(first.length)
  return `${pet}, ${keep ? line : first.toLowerCase() + rest}`
}

/**
 * The text of one reminder. classic() gives the older plain line.
 * A pick's line comes back after about 2 to 3 months (60 lines, one every few days).
 */
export function reminderLine(
  mix: ReminderMix, lang: string, prayer: AlertPrayer, friday: boolean, ramadan: boolean, hijriDay: number,
  y: number, m: number, d: number, name: string, classic: () => string, iftar = false,
): string {
  const picks = cleanPicks(mix.picks, mix.mixOn)
  const day = dayNumber(y, m, d)
  const n = picks.length
  const pick = dayPick(picks, day)
  const key = prayer as string
  const idx = PRAYER_INDEX[key]
  let line: string | null = null
  let styled = false
  if (lang === 'en' && idx !== undefined) {
    const slot = Math.floor(day / n)
    if ((STYLES as readonly string[]).includes(pick) && iftar && !(mix.mixOn && ramadan)) {
      // The Iftar alert keeps its own words unless the Ramadan set applies.
    } else if ((STYLES as readonly string[]).includes(pick)) {
      styled = true
      if (mix.mixOn && key === 'dhuhr' && friday) line = FUN_LINES.friday[mod(Math.floor(day / 7), FUN_LINES.friday.length)]
      else if (mix.mixOn && ramadan) { const pool = FUN_LINES.ramadan[prayer as keyof typeof FUN_LINES.ramadan]; line = pool[mod(hijriDay - 1, pool.length)] }
      else { const pool = FUN_LINES.themes[pick as (typeof THEMES)[number]][prayer as keyof (typeof FUN_LINES.themes)['rhyme']]; line = pool[mod(slot, pool.length)] }
    } else if (pick !== 'classic') {
      const pool = TONE_LINES[pick as keyof typeof TONE_LINES][prayer as 'fajr']
      line = pool[mod(slot, pool.length)]
    }
  }
  const text = line !== null ? line.replaceAll('{p}', name) : classic()
  if (styled || !mix.petOn || idx === undefined) return text
  const pets = cleanPets(mix.pets)
  if (!pets.length) return text
  return withPetName(pets[mod(day * 5 + idx, pets.length)], text, name)
}

/** The mix settings out of the saved preferences. */
export function mixOf(p: { reminderMixOn: boolean; reminderPicks: string[]; petNamesOn: boolean; petNames: string[] }): ReminderMix {
  return { mixOn: p.reminderMixOn, picks: p.reminderPicks, petOn: p.petNamesOn, pets: p.petNames }
}

/** Does the mix include at least one style (rhyme, bulletin, sun, barakah, arabic)? */
export const mixHasStyle = (m: ReminderMix) => m.mixOn && cleanPicks(m.picks, true).some((x) => (STYLES as readonly string[]).includes(x))
