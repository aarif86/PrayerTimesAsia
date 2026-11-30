import type { PrayerDay } from './engine'
import { OBLIGATORY, type Prayer } from './prayer'
import type { TimeKind } from './timeKind'

/**
 * "Match my masjid": a few minutes earlier or later for one prayer, only where
 * the times are worked out on the device (formula or calculated). Where the
 * app copies an authority's published timetable, or a masjid's own timetable,
 * the times are never edited. Imsak and sunrise are never moved.
 */
export const NUDGE_MAX = 10
export const NUDGE_PRAYERS: readonly Prayer[] = OBLIGATORY

export type Nudges = Partial<Record<Prayer, number>>

/** Which kinds of time may be nudged. */
export function nudgeAllowed(kind: TimeKind): boolean {
  return kind === 'formula' || kind === 'calculated'
}

export function clampNudge(n: number): number {
  return Math.max(-NUDGE_MAX, Math.min(NUDGE_MAX, Math.round(n)))
}

/** Only the prayers with a non-zero nudge, clamped. */
export function cleanNudges(n: Nudges | null | undefined): Nudges {
  const out: Nudges = {}
  for (const p of NUDGE_PRAYERS) {
    const v = clampNudge(Number(n?.[p] ?? 0))
    if (Number.isFinite(v) && v !== 0) out[p] = v
  }
  return out
}

/** The day with each nudged prayer moved. Returns the same day when there is nothing to move. */
export function applyNudges(day: PrayerDay, nudges: Nudges): PrayerDay {
  const moved = cleanNudges(nudges)
  const keys = Object.keys(moved) as Prayer[]
  if (keys.length === 0) return day
  const times = { ...day.times }
  for (const p of keys) times[p] += moved[p]! * 60_000
  return { ...day, times, nudged: moved }
}

/** Fajr as calculated, before any nudge, so Imsak stays where it was. */
export function fajrAsCalculated(day: PrayerDay): number {
  return day.times.fajr - (day.nudged?.fajr ?? 0) * 60_000
}
