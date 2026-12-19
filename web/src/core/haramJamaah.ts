import { distanceKm, KAABA } from './geo'
import type { Coordinates } from './engine'
import type { Prayer } from './prayer'

/**
 * The wait between the azan and the start of jamaah at Masjidil Haram (Makkah) and Masjid
 * Nabawi (Madinah). Shown only when the place is in one of the two Harams.
 *
 * These gaps are ESTIMATES from reports. No official table for the two Harams was found and
 * the sources disagree, so each prayer is a range and the words always say "about".
 * See docs/iqamah-haram.md. Same rules in ios Core/HaramJamaah.swift.
 */
export type HaramSite = 'makkah' | 'madinah'

export const MADINAH_CENTRE: Coordinates = { latitude: 24.46727, longitude: 39.61098 }
/** How far from the middle of each Haram still counts as "in the Haram area". */
export const HARAM_RADIUS_KM = 4

export function haramSite(c: Coordinates): HaramSite | null {
  if (distanceKm(KAABA, c) <= HARAM_RADIUS_KM) return 'makkah'
  if (distanceKm(MADINAH_CENTRE, c) <= HARAM_RADIUS_KM) return 'madinah'
  return null
}

export interface Gap { low: number; high: number }

/** Minutes after the azan. Ranges from reports, not an official table. */
export function haramGap(p: Prayer): Gap | null {
  switch (p) {
    case 'fajr': return { low: 15, high: 20 }
    case 'dhuhr': return { low: 8, high: 13 }
    case 'asr': return { low: 8, high: 13 }
    case 'maghrib': return { low: 5, high: 10 }
    case 'isha': return { low: 8, high: 13 }
    default: return null
  }
}

const MIN = 60_000
/** How early the card appears. Subuh starts earlier so the first call before dawn is covered. */
export const haramLead = (p: Prayer): number => (p === 'fajr' ? 75 : 20) * MIN
export const AFTER_GRACE = 15 * MIN
/** Ramadan Isyak: the card stays this long after the usual latest time, to cover the Janazah and the start of Taraweeh. */
export const TARAWEEH_STAY = 45 * MIN
/** Imsak is 10 minutes before Subuh, as the app shows it everywhere else. */
export const IMSAK_BEFORE = 10 * MIN
/** Friday: no iqamah wait, the khutbah starts at the azan. */
export const FRIDAY_STAY = 45 * MIN

export type HaramPhase =
  | { kind: 'before'; prayer: Prayer; azan: number; firstCall: boolean }
  | { kind: 'waiting'; prayer: Prayer; azan: number; earliest: number; latest: number; nearly: boolean }
  | { kind: 'passed'; prayer: Prayer; azan: number; latest: number }
  | { kind: 'friday'; azan: number; started: boolean }

const ORDER: Prayer[] = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']

/** What to show right now (times in ms), or null when it is not a time to catch jamaah. */
export function haramPhase(now: number, times: Partial<Record<Prayer, number>>, isFriday: boolean, ramadan = false): HaramPhase | null {
  for (const p of ORDER) {
    const azan = times[p]
    const g = haramGap(p)
    if (azan == null || !g) continue
    const earliest = azan + g.low * MIN
    const latest = azan + g.high * MIN
    if (isFriday && p === 'dhuhr') {
      if (now >= azan - haramLead(p) && now < azan) return { kind: 'friday', azan, started: false }
      if (now >= azan && now < azan + FRIDAY_STAY) return { kind: 'friday', azan, started: true }
      continue
    }
    if (now >= azan - haramLead(p) && now < azan) return { kind: 'before', prayer: p, azan, firstCall: p === 'fajr' }
    if (now >= azan && now <= latest) return { kind: 'waiting', prayer: p, azan, earliest, latest, nearly: now >= latest - 3 * MIN }
    if (now > latest && now <= latest + (ramadan && p === 'isha' ? TARAWEEH_STAY : AFTER_GRACE)) return { kind: 'passed', prayer: p, azan, latest }
  }
  return null
}

/** Whole minutes left until `at`, rounded up, never below 0. */
export const minutesLeft = (at: number, now: number): number => Math.max(0, Math.ceil((at - now) / MIN))
