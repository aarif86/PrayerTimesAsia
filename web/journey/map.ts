/**
 * Journey map, loaded only when a route is shown (a separate small file, so the planner page stays light).
 * Draws the flight path and a dot where each prayer time begins. Tiles come from openstreetmap.org, which sees the
 * area being looked at and nothing else. Exposes window.JourneyMap.draw.
 */
import L from 'leaflet'
import 'leaflet/dist/leaflet.css'
import { pathPoints } from '../src/core/journeyPlan'

export interface MapPin { lat: number; lon: number; title: string; sub?: string; color?: string; kind: 'city' | 'prayer' | 'airport' }
export interface MapData { legs: { from: [number, number]; to: [number, number] }[]; pins: MapPin[]; dark: boolean; aria: string }
type Host = HTMLElement & { _jm?: L.Map }

const esc = (s: string) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;')

function draw(el: Host, d: MapData) {
  el._jm?.remove()
  const map = L.map(el, { zoomControl: false, scrollWheelZoom: false, worldCopyJump: false, attributionControl: true })
  el._jm = map
  el.setAttribute('role', 'group'); el.setAttribute('aria-label', d.aria)
  L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
    maxZoom: 12, className: d.dark ? 'jm-night' : '',
    attribution: '&copy; <a href="https://www.openstreetmap.org/copyright" target="_blank" rel="noopener">OpenStreetMap</a>',
  }).addTo(map)
  map.attributionControl.setPrefix(false)
  L.control.zoom({ position: 'bottomright' }).addTo(map)

  const all: [number, number][] = []
  // Pins are placed on the unwrapped path so a flight over the date line stays in one piece.
  const shift = (lat: number, lon: number): [number, number] => {
    let best = lon, bd = Infinity
    for (const k of [-360, 0, 360]) {
      for (const p of all) { const dd = Math.abs(p[1] - (lon + k)); if (dd < bd) { bd = dd; best = lon + k } }
    }
    return [lat, all.length ? best : lon]
  }
  for (const l of d.legs) {
    const pts = pathPoints({ latitude: l.from[0], longitude: l.from[1] }, { latitude: l.to[0], longitude: l.to[1] })
    // Keep the next leg on the same side of the world as the last one.
    if (all.length) {
      const off = Math.round((all[all.length - 1][1] - pts[0][1]) / 360) * 360
      if (off) pts.forEach((p) => { p[1] += off })
    }
    all.push(...pts)
    L.polyline(pts, { color: '#f2c063', weight: 7, opacity: 0.22, lineCap: 'round' }).addTo(map)
    L.polyline(pts, { color: '#f2c063', weight: 3, opacity: 0.95, dashArray: '1 8', lineCap: 'round' }).addTo(map)
  }
  for (const p of d.pins) {
    const [lat, lon] = shift(p.lat, p.lon)
    const cls = `jm-pin jm-${p.kind}`
    const html = `<i class="jm-dot" style="${p.color ? `--c:${p.color}` : ''}"></i><span class="jm-lbl"><b>${esc(p.title)}</b>${p.sub ? `<small>${esc(p.sub)}</small>` : ''}</span>`
    L.marker([lat, lon], { icon: L.divIcon({ className: cls, html, iconSize: [14, 14], iconAnchor: [7, 7] }), keyboard: false, interactive: false, zIndexOffset: p.kind === 'prayer' ? 500 : 0 }).addTo(map)
  }
  map.fitBounds(L.latLngBounds(all), { paddingTopLeft: [50, 44], paddingBottomRight: [130, 44], maxZoom: 7 })
  setTimeout(() => map.invalidateSize(), 0)
}

;(window as unknown as { JourneyMap: { draw: typeof draw } }).JourneyMap = { draw }
