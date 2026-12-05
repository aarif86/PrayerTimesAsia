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
