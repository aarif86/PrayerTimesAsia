import { useEffect, useState } from 'preact/hooks'
import type { Coordinates } from '../core/engine'
import { KAABA } from '../core/geo'
import { appLocale } from '../core/appWords'

/**
 * The globe on the Journey to the Kaaba screens: land, a light grid, the route
 * along the real great circle, a dot at each stop and the Ka'bah at Makkah.
 * Plain orthographic maths, no map library. The land outline (Natural Earth,
 * public domain, 110m, rounded to half a degree) loads only when a globe shows.
 */

type Rings = number[][]
let land: Rings | null = null
let loading: Promise<Rings> | null = null
function loadLand(): Promise<Rings> {
  if (land) return Promise.resolve(land)
  loading ??= import('../assets/landLow.json').then((m) => (land = m.default as Rings))
  return loading
}

const RAD = Math.PI / 180

export interface View { lon0: number; lat0: number; R: number; cx: number; cy: number }

/** Where a point lands on the globe, and whether it is on the near side. */
export function project(v: View, lon: number, lat: number): { x: number; y: number; front: number } {
  const p = lat * RAD, l = (lon - v.lon0) * RAD, p0 = v.lat0 * RAD
  const front = Math.sin(p0) * Math.sin(p) + Math.cos(p0) * Math.cos(p) * Math.cos(l)
  let x = Math.cos(p) * Math.sin(l)
  let y = Math.cos(p0) * Math.sin(p) - Math.sin(p0) * Math.cos(p) * Math.cos(l)
  if (front < 0) { const n = Math.hypot(x, y) || 1; x /= n; y /= n } // far side: pinned to the edge
  return { x: v.cx + v.R * x, y: v.cy - v.R * y, front }
}

/** Points along the great circle from a to b. */
export function greatCircle(a: Coordinates, b: Coordinates, steps = 48): Array<[number, number]> {
  const toV = (c: Coordinates) => {
    const p = c.latitude * RAD, l = c.longitude * RAD
    return [Math.cos(p) * Math.cos(l), Math.cos(p) * Math.sin(l), Math.sin(p)]
  }
  const A = toV(a), B = toV(b)
  const dot = Math.min(1, Math.max(-1, A[0] * B[0] + A[1] * B[1] + A[2] * B[2]))
  const w = Math.acos(dot)
  const out: Array<[number, number]> = []
  for (let i = 0; i <= steps; i++) {
    const t = i / steps
    const s1 = w < 1e-9 ? 1 - t : Math.sin((1 - t) * w) / Math.sin(w), s2 = w < 1e-9 ? t : Math.sin(t * w) / Math.sin(w)
    const x = s1 * A[0] + s2 * B[0], y = s1 * A[1] + s2 * B[1], z = s1 * A[2] + s2 * B[2]
    out.push([Math.atan2(y, x) / RAD, Math.atan2(z, Math.hypot(x, y)) / RAD])
  }
  return out
}

/** The globe turns so the whole route sits in the middle: its centre is the midpoint of the route's ends. */
export function viewFor(points: Coordinates[], size: number): View {
  const all = [...points, KAABA]
  let x = 0, y = 0, z = 0
  for (const c of all) {
    const p = c.latitude * RAD, l = c.longitude * RAD
    x += Math.cos(p) * Math.cos(l); y += Math.cos(p) * Math.sin(l); z += Math.sin(p)
  }
  const lon0 = Math.atan2(y, x) / RAD, lat0 = Math.atan2(z, Math.hypot(x, y)) / RAD
  return { lon0, lat0: lat0 + 6, R: size * 0.47, cx: size / 2, cy: size / 2 }
}

const pathOf = (pts: Array<{ x: number; y: number }>, close = false) =>
  pts.map((p, i) => `${i ? 'L' : 'M'}${p.x.toFixed(1)} ${p.y.toFixed(1)}`).join('') + (close ? 'Z' : '')

/** Land and grid as SVG path data, for the screen and for the share card's canvas. */
export function globePaths(v: View, rings: Rings): { land: string; grid: string } {
  let landD = ''
  for (const r of rings) {
    const pts = []
    let any = false
    for (let i = 0; i < r.length; i += 2) {
      const p = project(v, r[i], r[i + 1])
      if (p.front > 0) any = true
      pts.push(p)
    }
    if (any) landD += pathOf(pts, true)
  }
  let grid = ''
  const line = (pts: Array<[number, number]>) => {
    let run: Array<{ x: number; y: number }> = []
    for (const [lo, la] of pts) {
      const p = project(v, lo, la)
      if (p.front > 0.02) run.push(p)
      else { if (run.length > 1) grid += pathOf(run); run = [] }
    }
    if (run.length > 1) grid += pathOf(run)
  }
  for (let la = -60; la <= 60; la += 30) line(Array.from({ length: 73 }, (_, i) => [i * 5 - 180, la] as [number, number]))
  for (let lo = -180; lo < 180; lo += 30) line(Array.from({ length: 37 }, (_, i) => [lo, i * 5 - 90] as [number, number]))
  return { land: landD, grid }
}

/** The route as SVG path data: solid where the person has been, dashed where they are going. */
export function routePaths(v: View, stops: GlobeStop[], arrived: boolean): { been: string[]; toGo: string[] } {
  const been: string[] = [], toGo: string[] = []
  const all = [...stops.map((s) => s.coordinates), KAABA]
  for (let i = 1; i < all.length; i++) {
    const done = i < stops.length ? stops[i].done : arrived
    const pts = greatCircle(all[i - 1], all[i]).map(([lo, la]) => project(v, lo, la))
    ;(done ? been : toGo).push(pathOf(pts))
  }
  return { been, toGo }
}

/** Where to put a few country names, so the globe reads as a real map. Shown in the app's language. */
const COUNTRY_LABELS: Array<[string, number, number]> = [
  ['SA', 24.5, 44.5], ['IR', 32.5, 54], ['IQ', 33, 43.5], ['EG', 26.5, 30], ['TR', 39, 35], ['PK', 29.5, 69], ['IN', 22, 79],
  ['CN', 35, 103], ['TH', 15.5, 101], ['ID', -2, 117], ['MY', 4.5, 114], ['OM', 20.5, 56.5], ['YE', 15.5, 47.5], ['AF', 33.5, 66],
  ['SD', 15, 30], ['ET', 8.5, 39.5], ['KZ', 48, 67], ['MN', 46.5, 103], ['MM', 21, 96], ['VN', 14, 108], ['BD', 24, 90],
  ['PH', 12.5, 122], ['JP', 36.5, 138], ['AU', -25, 134], ['RU', 60, 95], ['UZ', 41.5, 64], ['LY', 27, 17], ['DZ', 28, 3],
  ['FR', 46.5, 2.5], ['GB', 53, -1.5], ['DE', 51, 10], ['SO', 6, 46], ['KE', 0.5, 38], ['LK', 7.8, 80.7], ['NG', 9, 8],
]

export interface GlobeStop { name: string; coordinates: Coordinates; done: boolean }

/**
 * The globe, `size` pixels square. `stops` in order from the first; the route
 * runs from stop to stop and on to the Ka'bah. Solid where the person has been,
 * dashed where they are going.
 */
export function KaabaGlobe({ stops, size, labels = true, label, arrived = false }: { stops: GlobeStop[]; size: number; labels?: boolean; label: string; arrived?: boolean }) {
  const [rings, setRings] = useState<Rings | null>(land)
  const [uid] = useState(() => `kg${Math.random().toString(36).slice(2, 8)}`)
  useEffect(() => { if (!rings) void loadLand().then(setRings) }, [])
  const v = viewFor(stops.map((s) => s.coordinates), size)
  const paths = rings ? globePaths(v, rings) : { land: '', grid: '' }
  const P = (c: Coordinates) => project(v, c.longitude, c.latitude)
  const { been, toGo } = routePaths(v, stops, arrived)
  const k = P(KAABA)
  // Names: stops first, then countries where there is room.
  const taken: Array<[number, number, number, number]> = []
  const fits = (x: number, y: number, w: number, h: number) => {
    if (x < 4 || x + w > size - 4 || y - h < 4 || y > size - 4) return false
    // Every corner inside the globe, so no name is cut at the edge.
    for (const [px, py] of [[x, y], [x + w, y], [x, y - h], [x + w, y - h]]) if (Math.hypot(px - v.cx, py - v.cy) > v.R - 6) return false
    const pad = 4
    for (const [a, b, c, d] of taken) if (x - pad < a + c && x + w + pad > a && y - h - pad < b && y + pad > b - d) return false
    taken.push([x, y, w, h]); return true
  }
  // Keep the Ka'bah mark clear of names.
  taken.push([k.x - size / 30, k.y + size / 30, size / 15, size / 15])
  const fs = Math.max(10, Math.round(size / 26))
  const stopLabels = stops.map((s) => {
    const p = P(s.coordinates)
    const w = s.name.length * fs * 0.64, left = p.x > v.cx
    const x = left ? p.x - 8 - w : p.x + 8
    return fits(x, p.y + fs * 0.35, w, fs) ? <text x={left ? p.x - 8 : p.x + 8} y={p.y + fs * 0.35} text-anchor={left ? 'end' : 'start'} class="kg-city" font-size={fs}>{s.name}</text> : null
  })
  let countryText: preact.JSX.Element[] = []
  let countryCount = 0
  if (labels && rings) {
    let names: Intl.DisplayNames | null = null
    try { names = new Intl.DisplayNames([appLocale()], { type: 'region' }) } catch { names = null }
    const cfs = Math.max(8, Math.round(size / 34))
    // A few names only, so the route stays the thing you see.
    countryText = COUNTRY_LABELS.flatMap(([code, la, lo]) => {
      const p = project(v, lo, la)
      if (p.front < 0.45 || countryCount >= 8) return []
      const name = (names?.of(code) ?? code).toUpperCase()
      const w = name.length * cfs * 0.8
      if (!fits(p.x - w / 2, p.y + cfs * 0.35, w, cfs)) return []
      countryCount++
      return [<text x={p.x} y={p.y + cfs * 0.35} text-anchor="middle" class="kg-country" font-size={cfs}>{name}</text>]
    })
  }
  return (
    <svg class="kg" width={size} height={size} viewBox={`0 0 ${size} ${size}`} role="img" aria-label={label}>
      <defs>
        <radialGradient id={`${uid}-sea`} cx="38%" cy="32%" r="75%"><stop offset="0" class="kg-sea0" /><stop offset="1" class="kg-sea1" /></radialGradient>
        <clipPath id={`${uid}-clip`}><circle cx={v.cx} cy={v.cy} r={v.R} /></clipPath>
      </defs>
      <circle cx={v.cx} cy={v.cy} r={v.R + 6} class="kg-halo" />
      <circle cx={v.cx} cy={v.cy} r={v.R} fill={`url(#${uid}-sea)`} />
      <g clip-path={`url(#${uid}-clip)`}>
        <path d={paths.grid} class="kg-grid" fill="none" />
        <path d={paths.land} class="kg-land" fill-rule="evenodd" />
        {toGo.map((d) => <path d={d} class="kg-togo" fill="none" />)}
        {been.map((d) => <path d={d} class="kg-been" fill="none" />)}
        {countryText}
        {stops.map((s) => { const p = P(s.coordinates); return <circle cx={p.x} cy={p.y} r={size / 70} class={s.done ? 'kg-dot' : 'kg-dot next'} /> })}
        {stopLabels}
        <g transform={`translate(${k.x},${k.y})`}>
          <rect x={-size / 44} y={-size / 44} width={size / 22} height={size / 22} rx={size / 160} fill="#111" stroke="#fff" stroke-width="1" />
          <rect x={-size / 44} y={-size / 120} width={size / 22} height={size / 110} fill="#E2B65A" />
        </g>
      </g>
    </svg>
  )
}

export { loadLand }
