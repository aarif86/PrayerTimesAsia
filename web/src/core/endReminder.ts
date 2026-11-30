import type { Prayer } from './prayer'
import type { PrayerWindow } from './window'

/**
 * "Before time ends": one quiet reminder shortly before a prayer's time runs out.
 * Optional, Off for every prayer until the person picks a time. Same rules in
 * ios Core/EndReminder.swift and android core EndReminder.kt.
 *
 * It only says when the time ends by the chosen timetable. Isyak runs through the
 * night, so its one choice is 30 minutes before Subuh.
 */
export const END_CHOICES = [10, 15, 20, 30] as const
/** What a prayer switches to the first time the person turns this on. */
export const END_DEFAULT = 20
/** Isyak's only choice, in minutes before Subuh. */
export const END_ISHA_MINUTES = 30
export const END_PRAYERS: readonly Prayer[] = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']
export type EndMinutes = Record<string, number>

export function endChoicesFor(prayer: Prayer): readonly number[] {
  return prayer === 'isha' ? [END_ISHA_MINUTES] : END_CHOICES
}

/** Off (0) for everyone to start with. */
export const DEFAULT_END_MINUTES: EndMinutes = { fajr: 0, dhuhr: 0, asr: 0, maghrib: 0, isha: 0 }

/** Keep only the five prayers, each with Off or one of its own choices. */
export function cleanEndMinutes(raw: unknown): EndMinutes {
  const out: EndMinutes = { ...DEFAULT_END_MINUTES }
  if (!raw || typeof raw !== 'object') return out
  const r = raw as Record<string, unknown>
  for (const p of END_PRAYERS) {
    const v = r[p]
    if ((endChoicesFor(p) as readonly unknown[]).includes(v)) out[p] = v as number
  }
  return out
}

/**
 * When the reminder fires and how many minutes are left then, or null for none.
 * A short window (Maghrib can be just over an hour) never gets a reminder earlier
 * than a third of the way through it, so it cannot arrive right after the prayer begins.
 */
export function endReminder(w: PrayerWindow, minutes: number): { at: number; left: number } | null {
  if (!(minutes > 0)) return null
  const third = Math.floor((w.end - w.start) / 3 / 60_000)
  const left = w.prayer === 'isha' ? minutes : Math.min(minutes, third)
  if (left < 1) return null
  return { at: w.end - left * 60_000, left }
}
