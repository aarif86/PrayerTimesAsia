import { useState } from 'preact/hooks'
import { Share2, Undo2, ChevronRight, Trash2 } from 'lucide-preact'
import { distanceKm, KAABA } from '../core/geo'
import { appLocale, tr, type AppWordKey } from '../core/appWords'
import { hereAction, isActive, lastStop, progress, roundedDistance, summary, type JourneyKind, type JourneyStop, type KaabaJourney } from '../core/kaabaJourney'
import { useStore, store } from '../services/store'
import { closeSheet, fmtDate, openSheet, Segmented, Sheet } from './common'
import { globePaths, KaabaGlobe, loadLand, project, routePaths, viewFor, type GlobeStop } from './kaabaGlobe'
import { sharePicture } from './shareCard'

/**
 * Journey to the Kaaba: once in a long while, someone sets out for Umrah or Hajj.
 * They start the journey on the Qibla screen, tap I'm here in each new city (the app
 * asks once if they forget), and end with a card worth sharing: a drawn globe with
 * the route, never a photo. Everything stays in this browser until they share it.
 */

const KIND_WORD: Record<JourneyKind, AppWordKey> = { umrah: 'kaaba.umrah', hajj: 'kaaba.hajj', visit: 'kaaba.visit' }

/** "4,330 km" far away, "about 200 m" at the end. */
export function distText(km: number): string {
  const r = roundedDistance(km)
  return 'm' in r ? tr('kaaba.aboutM', { n: r.m.toLocaleString(appLocale()) }) : tr('common.km', { n: r.km.toLocaleString(appLocale()) })
}

export function stopName(st: JourneyStop): string {
  return st.kind === 'haram' ? tr('kaaba.haram') : st.kind === 'kaaba' ? tr('kaaba.kaaba') : st.name
}

const arrivedAt = (j: KaabaJourney) => lastStop(j).kind === 'kaaba'

function globeStops(j: KaabaJourney): GlobeStop[] {
  return j.stops.filter((st) => st.kind !== 'kaaba').map((st) => ({ name: stopName(st), coordinates: st.coordinates, done: true }))
}

const kindDay = (j: KaabaJourney, now: number) => tr('kaaba.kindDay', { kind: tr(KIND_WORD[j.kind]), n: summary(j, now).days })

const globeSize = () => Math.max(220, Math.min(320, (typeof innerWidth === 'number' ? innerWidth : 390) - 64))

function Bar({ value }: { value: number }) {
  return <div class="kj-bar" role="presentation"><i style={{ width: `${Math.round(value * 100)}%` }} /></div>
}

// MARK: On the Qibla screen

/** One quiet card under the compass: start a journey, or see the one under way. */
export function KaabaEntry() {
  const s = useStore()
  const j = s.kaabaJourney
  const past = s.kaabaJourneys.filter((x) => !isActive(x))
  if (j) {
    const last = lastStop(j)
    return (
      <button class="q-card kj-entry kj-live" onClick={() => openSheet({ kind: 'kaaba' })}>
        <span class="kj-entry-text">
          <b>{tr('kaaba.title')}</b>
          <span>{tr('kaaba.underWay', { dist: distText(last.km), place: stopName(last) })}</span>
          <Bar value={progress(j)} />
        </span>
        <ChevronRight size={20} aria-hidden="true" />
      </button>
    )
  }
  return (
    <div class="q-card kj-entry">
      <div class="kj-entry-text">
        <b>{tr('kaaba.title')}</b>
        <span>{tr('kaaba.question')}</span>
      </div>
      <button class="q-btn kj-start" onClick={() => openSheet({ kind: 'kaaba-start' })}>{tr('kaaba.start')}</button>
      {past.length > 0 && <button class="kj-link" onClick={() => openSheet({ kind: 'kaaba-list' })}>{tr('kaaba.mine')}</button>}
    </div>
  )
}

/** Asked once in a new country, and once on arriving in Makkah, when the app opens there. */
export function KaabaAskCard() {
  const s = useStore()
  const here = s.kaabaAsk
  if (!here || !s.kaabaJourney) return null
  return (
    <div class="glass card kj-ask" role="status">
      <div class="headline">{tr('kaaba.welcome', { place: here.name })}</div>
      <div class="subhead kj-ask-line">{tr('kaaba.askLine', { dist: distText(distanceKm(here.coordinates, KAABA)) })}</div>
      <div class="kj-ask-btns">
        <button class="primary-btn" onClick={() => { s.markKaabaHere(); openSheet({ kind: 'kaaba' }) }}>{tr('kaaba.markStop')}</button>
        <button class="kj-quiet" onClick={() => s.dismissKaabaAsk()}>{tr('common.notNow')}</button>
      </div>
    </div>
  )
}

// MARK: Sheets

export function KaabaStartSheet() {
  const s = useStore()
  const [kind, setKind] = useState<JourneyKind>('umrah')
  const here = s.activePlace
  return (
    <Sheet title={tr('kaaba.title')}>
      <div class="kj">
        {here && <div class="kj-globe"><KaabaGlobe size={globeSize()} label={tr('kaaba.globe')} stops={[{ name: here.name, coordinates: here.coordinates, done: true }]} /></div>}
        {here && <div class="kj-big">{distText(distanceKm(here.coordinates, KAABA))}<small>{tr('kaaba.toTheKaaba')}</small></div>}
        <Segmented<JourneyKind> value={kind} onChange={setKind} options={(['umrah', 'hajj', 'visit'] as const).map((k) => ({ value: k, label: tr(KIND_WORD[k]) }))} />
        {here && <p class="kj-caption">{tr('kaaba.startingFrom', { place: here.name })}</p>}
        <button class="primary-btn kj-main" disabled={!here} onClick={() => { s.startKaabaJourney(kind); openSheet({ kind: 'kaaba' }) }}>{tr('kaaba.startNow')}</button>
        <button class="kj-quiet" onClick={closeSheet}>{tr('common.notNow')}</button>
        <p class="kj-foot">{tr('kaaba.private')}</p>
      </div>
    </Sheet>
  )
}

export function KaabaJourneySheet({ id }: { id?: string }) {
  const s = useStore()
  const j = (id ? s.kaabaJourneys.find((x) => x.id === id) : null) ?? s.kaabaJourney ?? s.kaabaJourneys[0]
  const [ending, setEnding] = useState(false)
  if (!j) return null
  const now = s.now()
  const done = j.doneAt != null
  const arrived = arrivedAt(j)
  const last = lastStop(j)
  const here = s.activePlace
  const act = here && !done ? hereAction(j, here) : 'same'
  const sum = summary(j, now)
  const label: Record<string, AppWordKey> = { stop: 'kaaba.imHere', haram: 'kaaba.atHaram', kaaba: 'kaaba.seeKaaba', same: 'kaaba.imHere' }
  return (
    <Sheet full back={tr('qibla.title')} title={tr('kaaba.title')}>
      <div class="kj">
        <div class="kj-globe"><KaabaGlobe size={globeSize()} label={tr('kaaba.globe')} stops={globeStops(j)} arrived={arrived} /></div>
        {arrived
          ? <div class="kj-big kj-gold">{tr('kaaba.arrived')}<small>{tr('kaaba.fromPlace', { dist: distText(sum.travelledKm), place: stopName(j.stops[0]) })}</small></div>
          : <div class="kj-big">{distText(last.km)}<small>{done ? tr('kaaba.fromPlace', { dist: distText(sum.travelledKm), place: stopName(j.stops[0]) }) : tr('kaaba.toTheKaaba')}</small></div>}
        <p class="kj-caption">{kindDay(j, now)}</p>
        {!done && <Bar value={progress(j)} />}

        {done && (
          <div class="kj-stats">
            <div><b>{sum.stops.toLocaleString(appLocale())}</b><small>{tr('kaaba.statStops')}</small></div>
            <div><b>{sum.qiblaTurned.toLocaleString(appLocale())}°</b><small>{tr('kaaba.statTurned')}</small></div>
            <div><b>{sum.days.toLocaleString(appLocale())}</b><small>{tr('kaaba.statDays')}</small></div>
          </div>
        )}

        <ol class="kj-stops">
          {j.stops.map((st, i) => (
            <li class={i === j.stops.length - 1 ? 'now' : ''}>
              <i aria-hidden="true" />
              <span class="kj-stop-name">{stopName(st)}<small>{fmtDate(st.at, { day: 'numeric', month: 'short' })}</small></span>
              <span class="kj-stop-km">{st.kind === 'kaaba' ? '' : distText(st.km)}</span>
            </li>
          ))}
        </ol>

        {!done && j.stops.length === 1 && (
          <div class="kj-tip"><b>{tr('kaaba.tipTitle')}</b><span>{tr('kaaba.tipLine')}</span></div>
        )}

        {!done && (
          <>
            <button class="primary-btn kj-main" disabled={act === 'same'} onClick={() => s.markKaabaHere()}>{tr(label[act])}</button>
            {act === 'same' && j.stops.length > 1 && <p class="kj-caption">{tr('kaaba.markedHere')}</p>}
          </>
        )}

        <button class={`${done ? 'primary-btn kj-main' : 'kj-row'}`} onClick={() => void shareJourney(j)}><Share2 size={18} aria-hidden="true" /> {tr('kaaba.shareCard')}</button>
        {j.stops.length > 1 && (!done || j.id === s.kaabaJourneys[0]?.id) && <button class="kj-row" onClick={() => s.undoKaabaStop()}><Undo2 size={18} aria-hidden="true" /> {tr('kaaba.undo')}</button>}
        {!done && !ending && <button class="kj-row kj-danger" onClick={() => setEnding(true)}>{tr('kaaba.end')}</button>}
        {!done && ending && (
          <div class="kj-confirm">
            <button class="kj-row kj-danger" onClick={() => { s.endKaabaJourney(); setEnding(false) }}>{tr('kaaba.end')}</button>
            <button class="kj-quiet" onClick={() => setEnding(false)}>{tr('common.notNow')}</button>
          </div>
        )}
        {s.kaabaJourneys.length > 1 && <button class="kj-link" onClick={() => openSheet({ kind: 'kaaba-list' })}>{tr('kaaba.mine')}</button>}
        <p class="kj-foot">{tr('kaaba.private')} {tr('kaaba.honest')}</p>
      </div>
    </Sheet>
  )
}

export function KaabaListSheet() {
  const s = useStore()
  const [deleting, setDeleting] = useState<string | null>(null)
  return (
    <Sheet title={tr('kaaba.mine')}>
      <div class="kj">
        <div class="group">
          {s.kaabaJourneys.map((j) => {
            const sum = summary(j, s.now())
            return (
              <div class="item kj-past">
                <button class="label" onClick={() => openSheet({ kind: 'kaaba', id: j.id })}>
                  {tr(KIND_WORD[j.kind])}, {fmtDate(j.startedAt, { month: 'long', year: 'numeric' })}
                  <span class="sub">{arrivedAt(j) ? tr('kaaba.fromPlace', { dist: distText(sum.travelledKm), place: stopName(j.stops[0]) }) : tr('kaaba.underWay', { dist: distText(lastStop(j).km), place: stopName(lastStop(j)) })}</span>
                </button>
                <button class="round-btn" aria-label={tr('kaaba.shareCard')} onClick={() => void shareJourney(j)}><Share2 size={16} /></button>
                {deleting === j.id
                  ? <button class="kj-danger kj-small" onClick={() => { s.deleteKaabaJourney(j.id); setDeleting(null) }}>{tr('kaaba.delete')}</button>
                  : <button class="round-btn" aria-label={tr('kaaba.delete')} onClick={() => setDeleting(j.id)}><Trash2 size={16} /></button>}
              </div>
            )
          })}
        </div>
        {!s.kaabaJourney && <button class="primary-btn kj-main" onClick={() => openSheet({ kind: 'kaaba-start' })}>{tr('kaaba.startNew')}</button>}
        <p class="kj-foot">{tr('kaaba.private')}</p>
      </div>
    </Sheet>
  )
}

// MARK: The share card

const NAVY = '#151a45'
const GOLD = '#e2b65a'
const FONT = 'Inter, system-ui, sans-serif'

/** A drawn card, 1080 by 1350: the globe with the route, the distance and a few numbers. No photos, no names of people. */
export async function kaabaCard(j: KaabaJourney, now = store.now()): Promise<HTMLCanvasElement> {
  const W = 1080, H = 1350
  const rings = await loadLand()
  const canvas = document.createElement('canvas')
  canvas.width = W; canvas.height = H
  const g = canvas.getContext('2d')!
  const bg = g.createLinearGradient(0, 0, 0, H)
  bg.addColorStop(0, NAVY); bg.addColorStop(1, '#0a0d2a')
  g.fillStyle = bg; g.fillRect(0, 0, W, H)
  g.direction = document.documentElement.dir === 'rtl' ? 'rtl' : 'ltr'

  g.textAlign = 'center'
  g.fillStyle = GOLD
  g.font = `700 64px ${FONT}`
  g.fillText(tr('kaaba.title'), W / 2, 120)
  g.fillStyle = 'rgba(255,255,255,0.8)'
  g.font = `500 36px ${FONT}`
  g.fillText(tr('kaaba.cardFrom', { place: stopName(j.stops[0]), month: fmtDate(j.startedAt, { month: 'long', year: 'numeric' }) }), W / 2, 180)

  // The globe.
  const size = 780, ox = (W - size) / 2, oy = 220
  const stops = globeStops(j)
  const v = viewFor(stops.map((st) => st.coordinates), size)
  const paths = globePaths(v, rings)
  const route = routePaths(v, stops, arrivedAt(j))
  g.save()
  g.translate(ox, oy)
  const sea = g.createRadialGradient(v.cx * 0.8, v.cy * 0.7, 0, v.cx, v.cy, v.R * 1.1)
  sea.addColorStop(0, '#26338a'); sea.addColorStop(1, '#121848')
  g.fillStyle = 'rgba(226,182,90,0.10)'
  g.beginPath(); g.arc(v.cx, v.cy, v.R + 14, 0, Math.PI * 2); g.fill()
  g.fillStyle = sea
  g.beginPath(); g.arc(v.cx, v.cy, v.R, 0, Math.PI * 2); g.fill()
  g.save()
  g.beginPath(); g.arc(v.cx, v.cy, v.R, 0, Math.PI * 2); g.clip()
  g.strokeStyle = 'rgba(255,255,255,0.07)'; g.lineWidth = 1.5
  g.stroke(new Path2D(paths.grid))
  g.fillStyle = '#3a4794'
  g.fill(new Path2D(paths.land), 'evenodd')
  g.lineCap = 'round'
  g.setLineDash([14, 14]); g.strokeStyle = 'rgba(255,255,255,0.55)'; g.lineWidth = 5
  for (const d of route.toGo) g.stroke(new Path2D(d))
  g.setLineDash([]); g.strokeStyle = GOLD; g.lineWidth = 8
  for (const d of route.been) g.stroke(new Path2D(d))
  g.font = `600 30px ${FONT}`
  for (const st of stops) {
    const p = project(v, st.coordinates.longitude, st.coordinates.latitude)
    g.fillStyle = '#fff'; g.strokeStyle = GOLD; g.lineWidth = 5
    g.beginPath(); g.arc(p.x, p.y, 11, 0, Math.PI * 2); g.fill(); g.stroke()
  }
  // Names, skipping any that would sit on top of one already drawn.
  const used: Array<[number, number]> = []
  for (const st of stops) {
    const p = project(v, st.coordinates.longitude, st.coordinates.latitude)
    if (used.some(([x, y]) => Math.abs(x - p.x) < 150 && Math.abs(y - p.y) < 40)) continue
    used.push([p.x, p.y])
    const right = p.x < v.cx
    g.textAlign = right ? 'left' : 'right'
    g.fillStyle = '#fff'
    g.fillText(st.name, p.x + (right ? 22 : -22), p.y + 10)
  }
  const k = project(v, KAABA.longitude, KAABA.latitude)
  g.fillStyle = '#111'; g.strokeStyle = '#fff'; g.lineWidth = 2
  g.fillRect(k.x - 20, k.y - 20, 40, 40); g.strokeRect(k.x - 20, k.y - 20, 40, 40)
  g.fillStyle = GOLD; g.fillRect(k.x - 20, k.y - 8, 40, 8)
  g.restore()
  g.restore()

  // The words under it.
  const sum = summary(j, now)
  g.textAlign = 'center'
  if (arrivedAt(j)) {
    g.fillStyle = GOLD; g.font = `700 76px ${FONT}`
    g.fillText(tr('kaaba.arrived'), W / 2, 1100)
    g.fillStyle = '#fff'; g.font = `500 38px ${FONT}`
    g.fillText(tr('kaaba.fromPlace', { dist: distText(sum.travelledKm), place: stopName(j.stops[0]) }), W / 2, 1160)
  } else {
    g.fillStyle = '#fff'; g.font = `700 84px ${FONT}`
    g.fillText(distText(lastStop(j).km), W / 2, 1100)
    g.fillStyle = 'rgba(255,255,255,0.8)'; g.font = `500 38px ${FONT}`
    g.fillText(tr('kaaba.toTheKaaba'), W / 2, 1160)
  }
  g.fillStyle = 'rgba(255,255,255,0.7)'; g.font = `500 32px ${FONT}`
  const stats = [
    `${sum.stops.toLocaleString(appLocale())} ${tr('kaaba.statStops')}`,
    `${sum.qiblaTurned.toLocaleString(appLocale())}° ${tr('kaaba.statTurned')}`,
    `${sum.days.toLocaleString(appLocale())} ${tr('kaaba.statDays')}`,
  ].join('  ·  ')
  g.fillText(stats, W / 2, 1225, W - 80)
  g.fillStyle = 'rgba(255,255,255,0.55)'; g.font = `500 28px ${FONT}`
  g.fillText('Prayer Times Asia · prayertimes.asia', W / 2, H - 50)
  return canvas
}

async function shareJourney(j: KaabaJourney): Promise<void> {
  const canvas = await kaabaCard(j)
  await sharePicture(canvas, 'journey-to-the-kaaba', `${tr('kaaba.title')} · prayertimes.asia`)
}
