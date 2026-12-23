import { fix } from './astro'
import type { Coordinates } from './engine'

export const KAABA: Coordinates = { latitude: 21.422487, longitude: 39.826206 }
export const EARTH_RADIUS_KM = 6371.0088

const RAD = Math.PI / 180

/** Initial great-circle bearing, degrees clockwise from true north. */
export function bearing(a: Coordinates, b: Coordinates): number {
  const p1 = a.latitude * RAD, p2 = b.latitude * RAD
  const dl = (b.longitude - a.longitude) * RAD
  const y = Math.sin(dl) * Math.cos(p2)
  const x = Math.cos(p1) * Math.sin(p2) - Math.sin(p1) * Math.cos(p2) * Math.cos(dl)
  return fix(Math.atan2(y, x) / RAD, 360)
}

export const qiblaBearing = (from: Coordinates) => bearing(from, KAABA)

/** Haversine distance in kilometres. */
export function distanceKm(a: Coordinates, b: Coordinates): number {
  const p1 = a.latitude * RAD, p2 = b.latitude * RAD
  const dp = p2 - p1
  const dl = (b.longitude - a.longitude) * RAD
  const h = Math.sin(dp / 2) ** 2 + Math.cos(p1) * Math.cos(p2) * Math.sin(dl / 2) ** 2
  return 2 * EARTH_RADIUS_KM * Math.asin(Math.min(1, Math.sqrt(h)))
}

const POINTS = ['N', 'NNE', 'NE', 'ENE', 'E', 'ESE', 'SE', 'SSE', 'S', 'SSW', 'SW', 'WSW', 'W', 'WNW', 'NW', 'NNW']

/** "NW", "WNW"... for the compass caption. */
export function compassPoint(degrees: number): string {
  return POINTS[Math.trunc((fix(degrees, 360) + 11.25) / 22.5) % 16]
}

/** Signed smallest difference a - b in (-180, 180]. */
export function angleDelta(a: number, b: number): number {
  let d = fix(a - b, 360)
  if (d > 180) d -= 360
  return d
}

/** Inside this many km of the Kaaba a phone cannot point at it: location and compass errors are as big as the distance. */
export const HARAM_CLOSE_KM = 0.4
/** Out to here the arrow still shows, with a note that it is less exact. */
export const HARAM_NEAR_KM = 2

/**
 * How the Qibla screen treats a distance to the Kaaba: no arrow, arrow with a note, or the normal compass.
 * `picked` means the place was chosen by hand: "Makkah" in the city list is the Kaaba itself, so it says
 * nothing about where the person stands. A fix rougher than the Haram ring cannot say they are inside it.
 */
export function qiblaZone(km: number, picked = false, accuracyMetres = 0): 'haram' | 'picked' | 'near' | 'far' {
  if (km >= HARAM_NEAR_KM) return 'far'
  if (picked) return 'picked'
  return km < HARAM_CLOSE_KM && accuracyMetres <= HARAM_CLOSE_KM * 1000 ? 'haram' : 'near'
}

/** Metres to show for a short distance, in steps of 10 (never 0). */
export function nearMetres(km: number): number {
  return Math.max(10, Math.round(km * 100) * 10)
}
