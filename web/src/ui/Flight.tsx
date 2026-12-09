import { useState } from 'preact/hooks'
import { appLocale, tr } from '../core/appWords'
import { clockHour, estimatePosition, flightRows, relativeAngle, type FlightAdvice } from '../core/flightPlan'
import { placeSubtitle, type Place } from '../core/place'
import { zoned, zonedTime } from '../core/tz'
import { useNow, useStore } from '../services/store'
import { openSheet, Sheet } from './common'

/** The destination picked in the places sheet comes back here. Typed here only, never saved or sent. */
let destination: Place | null = null
export function setFlightDestination(p: Place) { destination = p }

const pad = (n: number) => String(n).padStart(2, '0')
function localValue(ms: number, tz: string): string {
  const z = zoned(ms, tz)
  return `${z.year}-${pad(z.month)}-${pad(z.day)}T${pad(z.hour)}:${pad(z.minute)}`
}
function parseLocal(v: string, tz: string): number | null {
  const m = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})/.exec(v)
  return m ? zonedTime(+m[1], +m[2], +m[3], +m[4], +m[5], 0, tz) : null
}

const ADVICE_KEY: Record<FlightAdvice, 'flight.beforeOrAir' | 'flight.inTheAir' | 'flight.airOrLanding' | 'flight.afterLanding'> = {
  beforeOrAir: 'flight.beforeOrAir', inTheAir: 'flight.inTheAir', airOrLanding: 'flight.airOrLanding', afterLanding: 'flight.afterLanding',
}

/** Plan my flight prayers, and the Qibla on the plane as a clock position. Guidance, not a fatwa. */
export function FlightSheet() {
  const s = useStore()
  const now = useNow(60_000)
  const from = s.activePlace
  const to = destination
  const [dep, setDep] = useState(() => localValue(Date.now() + 3600_000, from?.timeZoneID ?? 'UTC'))
  const [arr, setArr] = useState(() => localValue(Date.now() + 4 * 3600_000, to?.timeZoneID ?? from?.timeZoneID ?? 'UTC'))
  const [shown, setShown] = useState(false)
  const [progress, setProgress] = useState(0.5)

  const departs = from ? parseLocal(dep, from.timeZoneID) : null
  const arrives = to ? parseLocal(arr, to.timeZoneID) : null
  const ok = !!from && !!to && departs != null && arrives != null && arrives > departs
  const rows = shown && ok ? flightRows(from!, to!, departs!, arrives!) : null
  const fmt = (ms: number, tz: string) => new Intl.DateTimeFormat(appLocale(), { hour: 'numeric', minute: '2-digit', hour12: !s.prefs.use24Hour, timeZone: tz }).format(ms)

  const flying = ok && now >= departs! && now <= arrives!
  const est = ok ? estimatePosition(from!.coordinates, to!.coordinates, departs!, arrives!, flying ? now : departs! + progress * (arrives! - departs!)) : null
  const hour = est ? clockHour(est.position, est.course) : null
  const angle = est ? relativeAngle(est.position, est.course) : 0

  return (
    <Sheet title={tr('flight.title')} full>
      <div class="glass card" style={{ marginTop: '10px' }}>
        <div class="row"><span class="headline">{tr('flight.from')}</span><span class="spacer" /><span>{from?.name ?? ''}</span></div>
        <button class="row" style={{ width: '100%', marginTop: '12px' }} onClick={() => openSheet({ kind: 'places', forFlight: true })}>
          <span class="headline">{tr('flight.to')}</span><span class="spacer" /><span style={{ opacity: to ? 1 : 0.6 }}>{to ? `${to.name}${placeSubtitle(to) ? ', ' + placeSubtitle(to) : ''}` : tr('flight.chooseTo')}</span>
        </button>
        <label class="row" style={{ marginTop: '12px' }}><span class="headline">{tr('flight.leaves')}</span><span class="spacer" />
          <input type="datetime-local" value={dep} onInput={(e) => { setDep((e.target as HTMLInputElement).value); setShown(false) }} /></label>
        {to && <label class="row" style={{ marginTop: '12px' }}><span class="headline">{tr('flight.arrives')}</span><span class="spacer" />
          <input type="datetime-local" value={arr} onInput={(e) => { setArr((e.target as HTMLInputElement).value); setShown(false) }} /></label>}
        {to && !ok && departs != null && arrives != null && <p class="footnote" style={{ color: 'var(--accent)' }}>{tr('flight.badTimes')}</p>}
        <p class="footnote" style={{ opacity: 0.7 }}>{tr('flight.privacy')}</p>
        <button class="pill-btn" disabled={!ok} onClick={() => setShown(true)}>{tr('flight.show')}</button>
      </div>
      {rows && (
        <div class="glass card" style={{ marginTop: '16px' }}>
          <div style={{ fontSize: '20px', fontWeight: 700 }}>{tr('flight.planTitle')}</div>
          {rows.length === 0 && <p>{tr('flight.empty')}</p>}
          {rows.map((r) => (
            <div key={`${r.place.id}-${r.prayer}-${r.start}`} style={{ marginTop: '12px' }}>
              <div class="headline">{s.name(r.prayer)}</div>
              <div class="subhead">{tr('flight.windowAt', { start: fmt(r.start, r.place.timeZoneID), end: fmt(r.end, r.place.timeZoneID), city: r.place.name })}</div>
              <div class="footnote" style={{ opacity: 0.85 }}>{tr(ADVICE_KEY[r.advice])}</div>
            </div>
          ))}
          <p class="footnote" style={{ marginTop: '14px' }}>{tr('flight.onPlaneHelp')}</p>
        </div>
      )}
      {rows && est && hour != null && (
        <div class="glass card" style={{ marginTop: '16px' }}>
          <div style={{ fontSize: '20px', fontWeight: 700 }}>{tr('flight.qiblaTitle')}</div>
          <svg viewBox="-110 -110 220 220" width="220" height="220" style={{ display: 'block', margin: '8px auto' }} aria-hidden="true">
            <circle r="100" fill="none" stroke="currentColor" stroke-opacity="0.3" stroke-width="2" />
            {Array.from({ length: 12 }, (_, i) => {
              const h = i + 1, a = (h / 12) * 2 * Math.PI
              return <text key={h} x={Math.sin(a) * 82} y={-Math.cos(a) * 82 + 5} text-anchor="middle" font-size="14" font-weight={h === hour ? 700 : 400} fill="currentColor">{h}</text>
            })}
            <line x1="0" y1="0" x2="0" y2="-62" stroke="#f90" stroke-width="5" stroke-linecap="round" transform={`rotate(${angle})`} />
            <circle r="5" fill="currentColor" />
          </svg>
          <div style={{ fontSize: '22px', fontWeight: 700 }}>{tr('flight.qiblaClock', { hour: String(hour) })}</div>
          <div class="subhead">{tr('flight.qiblaDegrees', { deg: String(Math.round(angle)) })}</div>
          {!flying && (
            <>
              <p class="footnote">{tr('flight.qiblaNotFlying')}</p>
              <label class="footnote" style={{ fontWeight: 600 }}>{tr('flight.qiblaSlider')}
                <input type="range" min="2" max="98" value={Math.round(progress * 100)} style={{ width: '100%' }} onInput={(e) => setProgress(+(e.target as HTMLInputElement).value / 100)} /></label>
            </>
          )}
          <p class="footnote">{tr('flight.qiblaFront')}</p>
          <p class="footnote" style={{ opacity: 0.8 }}>{tr('flight.qiblaEstimate')}</p>
        </div>
      )}
      <p class="footnote" style={{ opacity: 0.7, marginTop: '14px' }}>{tr('journey.notFatwa')}</p>
    </Sheet>
  )
}
