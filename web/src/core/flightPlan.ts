import { fix } from './astro'
import { compute, type Coordinates } from './engine'
import { bearing, distanceKm, EARTH_RADIUS_KM, qiblaBearing } from './geo'
import type { Place } from './place'
import { placeProfile } from './place'
import type { Prayer } from './prayer'
import { profileMethod } from './regions'
import { zoned } from './tz'

/**
 * Which prayers fall before, during and after a flight, so a traveller can plan them.
 * Pure maths on the typed flight times and the two places. Nothing is read from tickets.
 * Guidance, not a fatwa. Same rules as ios/Core/FlightPlan.swift.
 */
export type FlightAdvice = 'beforeOrAir' | 'inTheAir' | 'airOrLanding' | 'afterLanding'

export interface FlightRow {
  prayer: Prayer
  place: Place
  start: number
  end: number
  advice: FlightAdvice
}

const FIVE: readonly Prayer[] = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']
const DAY = 86_400_000

type Window = { prayer: Prayer; start: number; end: number }

function windows(place: Place, around: number): Window[] {
  const method = profileMethod(placeProfile(place))
  const asr = placeProfile(place).asr
  const out: Window[] = []
  for (let offset = -1; offset <= 1; offset++) {
    const ms = around + offset * DAY
    const z = zoned(ms, place.timeZoneID)
    const zn = zoned(ms + DAY, place.timeZoneID)
    const d = compute(z.year, z.month, z.day, place.coordinates, method, asr)
    const next = compute(zn.year, zn.month, zn.day, place.coordinates, method, asr)
    out.push({ prayer: 'fajr', start: d.times.fajr, end: d.times.sunrise })
    out.push({ prayer: 'dhuhr', start: d.times.dhuhr, end: d.times.asr })
    out.push({ prayer: 'asr', start: d.times.asr, end: d.times.maghrib })
    out.push({ prayer: 'maghrib', start: d.times.maghrib, end: d.times.isha })
    out.push({ prayer: 'isha', start: d.times.isha, end: next.times.fajr })
  }
  return out
}

/** Rows in time order. `departs` and `arrives` are exact instants (ms). */
export function flightRows(from: Place, to: Place, departs: number, arrives: number): FlightRow[] {
  if (!(arrives > departs)) return []
  const rows: FlightRow[] = []
  const seen = new Set<string>()
  const add = (r: FlightRow) => {
    const id = `${r.place.id}-${r.prayer}-${Math.floor(r.start / 1000)}`
    if (!seen.has(id)) { seen.add(id); rows.push(r) }
  }
  for (const w of windows(from, departs)) {
    if (!FIVE.includes(w.prayer)) continue
    if (!(w.end > departs && w.start < arrives)) continue
    add({ prayer: w.prayer, place: from, start: w.start, end: w.end, advice: w.start < departs ? 'beforeOrAir' : 'inTheAir' })
  }
  for (const w of windows(to, arrives)) {
    if (!FIVE.includes(w.prayer)) continue
    if (!(w.end > arrives && w.start < arrives + 10 * 3600_000 && w.end > departs)) continue
    if (!(w.start >= departs - 1000 || w.end > arrives)) continue
    add({ prayer: w.prayer, place: to, start: w.start, end: w.end, advice: w.start < arrives ? 'airOrLanding' : 'afterLanding' })
  }
  return rows.sort((a, b) => a.start - b.start)
}

const RAD = Math.PI / 180

/** A point `f` of the way along the great circle from a to b. */
export function intermediate(a: Coordinates, b: Coordinates, f: number): Coordinates {
  const p1 = a.latitude * RAD, l1 = a.longitude * RAD
  const p2 = b.latitude * RAD, l2 = b.longitude * RAD
  const d = distanceKm(a, b) / EARTH_RADIUS_KM
  if (d < 1e-9) return a
  const A = Math.sin((1 - f) * d) / Math.sin(d), B = Math.sin(f * d) / Math.sin(d)
  const x = A * Math.cos(p1) * Math.cos(l1) + B * Math.cos(p2) * Math.cos(l2)
  const y = A * Math.cos(p1) * Math.sin(l1) + B * Math.cos(p2) * Math.sin(l2)
  const z = A * Math.sin(p1) + B * Math.sin(p2)
  return { latitude: Math.atan2(z, Math.hypot(x, y)) / RAD, longitude: Math.atan2(y, x) / RAD }
}

/** Where the plane probably is and its heading, from the typed times. Null when not flying. */
export function estimatePosition(from: Coordinates, to: Coordinates, departs: number, arrives: number, now: number): { position: Coordinates; course: number } | null {
  if (!(arrives > departs) || now < departs || now > arrives) return null
  const f = Math.min(0.999, Math.max(0, (now - departs) / (arrives - departs)))
  const here = intermediate(from, to, f)
  const ahead = intermediate(from, to, Math.min(1, f + 0.01))
  return { position: here, course: bearing(here, ahead) }
}

/** The Qibla's angle from the front of the plane, degrees clockwise. */
export const relativeAngle = (position: Coordinates, course: number): number => fix(qiblaBearing(position) - course, 360)

/** The Qibla as an hour on a clock face, 12 being the front of the plane. */
export function clockHour(position: Coordinates, course: number): number {
  const h = Math.round(relativeAngle(position, course) / 30) % 12
  return h === 0 ? 12 : h
}
