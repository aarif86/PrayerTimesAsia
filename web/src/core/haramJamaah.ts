import { distanceKm, KAABA } from './geo'
import type { Coordinates } from './engine'
import type { Prayer } from './prayer'

/**
 * The wait between the azan and the start of jamaah at Masjidil Haram (Makkah) and Masjid
 * Nabawi (Madinah). Shown only when the place is in one of the two Harams, or at Masjid Quba,
 * which has its own card and its own iqamah times.
 *
 * These gaps are ESTIMATES from reports. No official table for the two Harams was found and
 * the sources disagree, so each prayer is a range and the words always say "about".
 * See docs/iqamah-haram.md. Same rules in ios Core/HaramJamaah.swift.
 */
export type HaramSite = 'makkah' | 'madinah' | 'quba'

export const MADINAH_CENTRE: Coordinates = { latitude: 24.46727, longitude: 39.61098 }
/** How far from the middle of each Haram still counts as "in the Haram area". */
export const HARAM_RADIUS_KM = 4
/** Masjid Quba is about 3 km from Masjid Nabawi, inside its circle, so it is checked first and its own circle is small. */
export const QUBA_CENTRE: Coordinates = { latitude: 24.43917, longitude: 39.61722 }
export const QUBA_RADIUS_KM = 1

export function haramSite(c: Coordinates): HaramSite | null {
  if (distanceKm(KAABA, c) <= HARAM_RADIUS_KM) return 'makkah'
  if (distanceKm(QUBA_CENTRE, c) <= QUBA_RADIUS_KM) return 'quba'
  if (distanceKm(MADINAH_CENTRE, c) <= HARAM_RADIUS_KM) return 'madinah'
  return null
}

export interface Gap { low: number; high: number }

/**
 * Minutes after the azan. Ranges from reports, not an official table. Masjid Quba uses the Saudi ministry
 * times for all mosques (Subuh 25, Maghrib 10, others 20; Subuh and Isyak 10 in Ramadan), one time each.
 */
export function haramGap(p: Prayer, site: HaramSite, ramadan = false): Gap | null {
  if (site === 'quba') {
    if (p === 'sunrise') return null
    const n = p === 'maghrib' || (ramadan && (p === 'fajr' || p === 'isha')) ? 10 : p === 'fajr' ? 25 : 20
    return { low: n, high: n }
  }
  switch (p) {
    case 'fajr': return { low: 14, high: 20 }
    case 'dhuhr': return { low: 8, high: 13 }
    case 'asr': return { low: 8, high: 15 }
    case 'maghrib': return { low: 5, high: 8 }
    case 'isha': return { low: 8, high: 13 }
    default: return null
  }
}

const MIN = 60_000
/** How early the card appears. Subuh starts earlier so the first call before dawn is covered. No first call is known for Masjid Quba. */
export const haramLead = (p: Prayer, site: HaramSite): number => (p === 'fajr' && site !== 'quba' ? 75 : 20) * MIN
export const AFTER_GRACE = 15 * MIN
/** Ramadan Isyak: the card stays this long after the usual latest time, to cover the Janazah and the start of Taraweeh. */
export const TARAWEEH_STAY = 45 * MIN
/** Imsak is 10 minutes before Subuh, as the app shows it everywhere else. */
export const IMSAK_BEFORE = 10 * MIN
/** Friday: no iqamah wait, the khutbah starts at the azan. */
export const FRIDAY_STAY = 45 * MIN
/** Friday: about how long the azan lasts. After this the card says the khutbah is on. */
export const FRIDAY_AZAN = 5 * MIN

export type HaramPhase =
  | { kind: 'before'; prayer: Prayer; azan: number; firstCall: boolean }
  | { kind: 'waiting'; prayer: Prayer; azan: number; earliest: number; latest: number; nearly: boolean }
  | { kind: 'passed'; prayer: Prayer; azan: number; latest: number }
  | { kind: 'friday'; azan: number; part: 'before' | 'azan' | 'khutbah' }

const ORDER: Prayer[] = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']

/** What to show right now (times in ms), or null when it is not a time to catch jamaah. */
export function haramPhase(now: number, times: Partial<Record<Prayer, number>>, site: HaramSite, isFriday: boolean, ramadan = false): HaramPhase | null {
  for (const p of ORDER) {
    const azan = times[p]
    const g = haramGap(p, site, ramadan)
    if (azan == null || !g) continue
    const earliest = azan + g.low * MIN
    const latest = azan + g.high * MIN
    if (isFriday && p === 'dhuhr') {
      if (now >= azan - haramLead(p, site) && now < azan) return { kind: 'friday', azan, part: 'before' }
      if (now >= azan && now < azan + FRIDAY_STAY) return { kind: 'friday', azan, part: now < azan + FRIDAY_AZAN ? 'azan' : 'khutbah' }
      continue
    }
    if (now >= azan - haramLead(p, site) && now < azan) return { kind: 'before', prayer: p, azan, firstCall: p === 'fajr' && site !== 'quba' }
    if (now >= azan && now <= latest) return { kind: 'waiting', prayer: p, azan, earliest, latest, nearly: now >= latest - 3 * MIN }
    if (now > latest && now <= latest + (ramadan && p === 'isha' ? TARAWEEH_STAY : AFTER_GRACE)) return { kind: 'passed', prayer: p, azan, latest }
  }
  return null
}

export type HaramStep = 'lead' | 'azan' | 'iqamah' | 'janazah' | 'taraweeh' | 'khutbah' | 'jumaat'
/** The parts of the line in order, with one more mark than steps: where each part starts, then the end. */
export interface HaramLine { steps: HaramStep[]; marks: number[] }

/** Lead up, azan, iqamah, Janazah. Ramadan Isyak ends with Taraweeh. No Janazah prayer at Masjid Quba, it is taken to Masjid Nabawi. */
export function haramLine(p: Prayer, azan: number, site: HaramSite, ramadan = false): HaramLine {
  const g = haramGap(p, site, ramadan) ?? { low: 14, high: 20 }
  const earliest = azan + g.low * MIN
  const latest = azan + g.high * MIN
  const after = latest + AFTER_GRACE
  const quba = site === 'quba'
  if (ramadan && p === 'isha') {
    const end = latest + TARAWEEH_STAY
    return quba ? { steps: ['azan', 'iqamah', 'taraweeh'], marks: [azan, earliest, after, end] }
      : { steps: ['azan', 'iqamah', 'janazah', 'taraweeh'], marks: [azan, earliest, latest, after, end] }
  }
  const start = azan - haramLead(p, site)
  return quba ? { steps: ['lead', 'azan', 'iqamah'], marks: [start, azan, earliest, after] }
    : { steps: ['lead', 'azan', 'iqamah', 'janazah'], marks: [start, azan, earliest, latest, after] }
}

/** Friday: azan, khutbah, the prayer, Janazah. No time is known for the end of the khutbah, so the line never moves past it. */
export function haramFridayLine(azan: number, site: HaramSite): HaramLine {
  const steps: HaramStep[] = site === 'quba' ? ['azan', 'khutbah', 'jumaat'] : ['azan', 'khutbah', 'jumaat', 'janazah']
  return { steps, marks: [azan, azan + FRIDAY_AZAN, ...steps.slice(1).map(() => azan + FRIDAY_STAY)] }
}

/** Which part `now` is in, and how far along the whole line (0 to 1). All parts are drawn the same width. */
export function haramPosition(line: HaramLine, now: number): { seg: number; pos: number } {
  const n = line.steps.length
  let seg = n - 1
  for (let i = 0; i < n; i++) if (now < line.marks[i + 1]) { seg = i; break }
  const frac = Math.min(Math.max((now - line.marks[seg]) / Math.max(line.marks[seg + 1] - line.marks[seg], 1), 0), 1)
  return { seg, pos: (seg + frac) / n }
}

/** Whole minutes left until `at`, rounded up, never below 0. */
export const minutesLeft = (at: number, now: number): number => Math.max(0, Math.ceil((at - now) / MIN))
