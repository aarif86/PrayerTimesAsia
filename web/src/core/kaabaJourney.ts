import type { Coordinates } from './engine'
import { angleDelta, distanceKm, KAABA, qiblaBearing } from './geo'

/**
 * Journey to the Kaaba: a tracker for Umrah, Hajj or a visit. The person taps
 * "I'm here" at each stop (home, a transit city, Jeddah, Masjid al-Haram) and the
 * app keeps how far each stop was from the Kaaba. Nothing tracks in the
 * background and nothing leaves the phone; the journey lives in this browser.
 * Pure maths here; the store keeps the list and the screens draw it.
 */

export type JourneyKind = 'umrah' | 'hajj' | 'visit'
export type StopKind = 'start' | 'stop' | 'haram' | 'kaaba'

export interface JourneyStop {
  kind: StopKind
  /** The place's name as the app showed it when the stop was marked. */
  name: string
  countryCode: string | null
  coordinates: Coordinates
  /** When the stop was marked, ms since 1970. */
  at: number
  /** Kilometres to the Kaaba from this stop, kept at full precision. */
  km: number
}

export interface KaabaJourney {
  id: string
  kind: JourneyKind
  startedAt: number
  stops: JourneyStop[]
  /** Set when the person marks the Kaaba. */
  doneAt: number | null
  /** Countries the app already asked about, so it asks once per country. */
  asked: string[]
}

export interface PlaceLike {
  name: string
  countryCode?: string | null
  coordinates: Coordinates
}

/** Inside this distance of the Kaaba the stop is Masjid al-Haram and the next tap is the Kaaba. */
export const HARAM_KM = 1.5
/** A tap closer than this to the last stop changes nothing (same city twice). */
const SAME_PLACE_KM = 25
/** In Makkah, arriving in the city is a stop of its own before the Haram. */
const MAKKAH_KM = 30

export function newJourney(kind: JourneyKind, from: PlaceLike, now: number, id = `j${now.toString(36)}`): KaabaJourney {
  return { id, kind, startedAt: now, stops: [stopAt(from, 'start', now)], doneAt: null, asked: from.countryCode ? [from.countryCode] : [] }
}

function stopAt(p: PlaceLike, kind: StopKind, now: number): JourneyStop {
  return { kind, name: p.name, countryCode: p.countryCode ?? null, coordinates: { ...p.coordinates }, at: now, km: distanceKm(p.coordinates, KAABA) }
}

export const lastStop = (j: KaabaJourney): JourneyStop => j.stops[j.stops.length - 1]
export const isActive = (j: KaabaJourney | null | undefined): j is KaabaJourney => !!j && j.doneAt == null

/** What "I'm here" would do now: a new stop, the Haram, nothing (same place), or the Kaaba itself. */
export type HereAction = 'stop' | 'haram' | 'same' | 'kaaba'

export function hereAction(j: KaabaJourney, here: PlaceLike): HereAction {
  const last = lastStop(j)
  if (last.kind === 'haram') return 'kaaba'
  const km = distanceKm(here.coordinates, KAABA)
  if (km <= HARAM_KM) return 'haram'
  const moved = distanceKm(here.coordinates, last.coordinates)
  if (moved < SAME_PLACE_KM && !(km <= MAKKAH_KM && last.km > MAKKAH_KM)) return 'same'
  return 'stop'
}

/** Marks where the person is. Returns a new journey; the old one is left as it was. */
export function markHere(j: KaabaJourney, here: PlaceLike, now: number): KaabaJourney {
  if (!isActive(j)) return j
  const act = hereAction(j, here)
  if (act === 'same') return j
  const asked = here.countryCode && !j.asked.includes(here.countryCode) ? [...j.asked, here.countryCode] : j.asked
  if (act === 'kaaba') {
    return { ...j, asked, doneAt: now, stops: [...j.stops, { kind: 'kaaba', name: '', countryCode: 'SA', coordinates: { ...KAABA }, at: now, km: 0 }] }
  }
  return { ...j, asked, stops: [...j.stops, stopAt(here, act === 'haram' ? 'haram' : 'stop', now)] }
}

/** Takes back the last stop, if it is not the start. */
export function undoLast(j: KaabaJourney): KaabaJourney {
  if (j.stops.length <= 1) return j
  return { ...j, doneAt: null, stops: j.stops.slice(0, -1) }
}

/** A journey with no new stop for this long is treated as over (people forget to end it). */
const STALE_DAYS = 7

/**
 * Has this journey quietly finished? True when the last stop is more than a week old,
 * or when the person is back in the country they started in after being somewhere else.
 * The app then ends it and stops asking "Mark this stop?".
 */
export function shouldEnd(j: KaabaJourney | null | undefined, here: PlaceLike, now: number): boolean {
  if (!isActive(j)) return false
  if (now - lastStop(j).at > STALE_DAYS * 86_400_000) return true
  const home = j.stops[0].countryCode
  return !!home && here.countryCode === home && j.stops.some((s) => s.countryCode && s.countryCode !== home)
}

/**
 * Should the app ask "Mark this stop?" when it opens here? Once per new country,
 * and once on arriving in Makkah, never for the place already marked.
 */
export function shouldAsk(j: KaabaJourney | null | undefined, here: PlaceLike): boolean {
  if (!isActive(j)) return false
  const last = lastStop(j)
  if (last.kind === 'haram') return false
  const km = distanceKm(here.coordinates, KAABA)
  if (km <= MAKKAH_KM && last.km > MAKKAH_KM) return hereAction(j, here) !== 'same'
  const code = here.countryCode
  if (!code || j.asked.includes(code)) return false
  return hereAction(j, here) === 'stop'
}

/** Remembers that the app asked about this country (the answer was Not now). */
export function markAsked(j: KaabaJourney, code: string | null | undefined): KaabaJourney {
  return !code || j.asked.includes(code) ? j : { ...j, asked: [...j.asked, code] }
}

export interface JourneySummary {
  /** Kilometres between the stops, added up along great circles. */
  travelledKm: number
  /** How far the qibla direction swung from home to the last stop before the Haram. */
  qiblaTurned: number
  stops: number
  countries: number
  days: number
}

export function summary(j: KaabaJourney, now = Date.now()): JourneySummary {
  let travelled = 0
  for (let i = 1; i < j.stops.length; i++) travelled += distanceKm(j.stops[i - 1].coordinates, j.stops[i].coordinates)
  const away = j.stops.filter((s) => s.kind !== 'kaaba' && s.km > 5)
  const first = away[0], last = away[away.length - 1]
  const qiblaTurned = first && last && first !== last ? Math.abs(angleDelta(qiblaBearing(last.coordinates), qiblaBearing(first.coordinates))) : 0
  const codes = new Set(j.stops.map((s) => s.countryCode).filter(Boolean))
  const end = j.doneAt ?? now
  return {
    travelledKm: travelled,
    qiblaTurned: Math.round(qiblaTurned),
    stops: Math.max(0, j.stops.length - 1),
    countries: codes.size,
    days: Math.max(1, Math.ceil((end - j.startedAt) / 86_400_000)),
  }
}

/**
 * Honest rounding for the distance to the Kaaba: whole hundreds or tens far away,
 * whole km nearer, and "about" in metres at the end, because a phone's location
 * is only good to tens of metres. `{ km }` or `{ m }`, never both.
 */
export function roundedDistance(km: number): { km: number } | { m: number } {
  if (km >= 1000) return { km: Math.round(km / 10) * 10 }
  if (km >= 10) return { km: Math.round(km) }
  if (km >= 1) return { km: Math.round(km * 10) / 10 }
  return { m: Math.max(50, Math.round(km * 1000 / 50) * 50) }
}

/** Share of the way done, 0 to 1, from the first stop's distance. */
export function progress(j: KaabaJourney, nowKm?: number): number {
  const start = j.stops[0].km
  if (j.doneAt != null) return 1
  const km = nowKm ?? lastStop(j).km
  return start <= 0 ? 1 : Math.min(1, Math.max(0, 1 - km / start))
}
