import { useState } from 'preact/hooks'
import { tr, type AppWordKey } from '../core/appWords'
import { janazahLines, type JanazahGender } from '../core/janazahText'
import { AFTER_GRACE, haramFridayLine, haramGap, haramLine, haramPhase, haramPosition, haramSite, IMSAK_BEFORE, minutesLeft, type HaramLine, type HaramSite, type HaramStep } from '../core/haramJamaah'
import { prayerName } from '../core/prayer'
import { store } from '../services/store'
import { short } from './common'

/**
 * "Catch the jamaah": shown only while the place is the Masjidil Haram, Masjid Nabawi or Masjid Quba area.
 * Says how long until the usual start of jamaah after the azan. Estimates only. Muted gold on
 * deep indigo, never orange, never a dark filled button. Same card as ios HaramJamaahCard.swift.
 */
const w = (k: string): string => tr(k as AppWordKey)

function isFridayAt(now: number, tz: string): boolean {
  return new Intl.DateTimeFormat('en-US', { timeZone: tz, weekday: 'short' }).format(now) === 'Fri'
}

const QUBA_CLIP = 'url(#quba-clip)'
/** Masjid Quba: the white ribbed dome, white minarets and stepped wall. A plain mark, checked against photos. */
function QubaMark() {
  return (
    <svg class="haram-mark" viewBox="0 0 40 40" width="34" height="34" aria-hidden="true">
      <clipPath id="quba-clip"><circle cx="20" cy="20" r="18.4" /></clipPath>
      <circle cx="20" cy="20" r="19" fill="#7F9CC4" stroke="#E2B65A" stroke-opacity="0.9" />
      <g clip-path={QUBA_CLIP}>
        <path fill="#fff" d="M6.4 31V14.6h-.5v-1.1h.7v-2.3L8 8l1.4 3.2v2.3h.7v1.1h-.5V31zM33.6 31V14.6h.5v-1.1h-.7v-2.3L32 8l-1.4 3.2v2.3h-.7v1.1h.5V31z" />
        <path fill="#E9EFF8" d="M10.9 25a3.6 3.8 0 0 1 7.2 0zM21.9 25a3.6 3.8 0 0 1 7.2 0z" />
        <path fill="#fff" d="M12.9 24.6c-.6-4.9 2.6-8.3 7.1-9.4 4.5 1.1 7.7 4.5 7.1 9.4z" />
        <path fill="none" stroke="#B9C7DC" stroke-width="0.7" d="M20 15.6V24.5M19.3 15.9c-2.1 2-3 5-2.9 8.6M20.7 15.9c2.1 2 3 5 2.9 8.6" />
        <rect x="19.5" y="11.6" width="1" height="4" rx="0.5" fill="#E2B65A" />
        <path fill="#F7F3E8" d="M4 34V25.4h1.6v-1h1.6v1h1.6v-1h1.6v1H12v-1h1.6v1h1.6v-1h1.6v1h1.6v-1H20v1h1.6v-1h1.6v1h1.6v-1h1.6v1H28v-1h1.6v1h1.6v-1h1.6v1h1.6v-1H36V34z" />
        <rect x="0" y="33.8" width="40" height="7" fill="#DCCBA0" />
        <path fill="#8A7A55" d="M18 34v-3.6a2 2 0 0 1 4 0V34zM11.8 34v-2.4a1.3 1.3 0 0 1 2.6 0V34zM25.6 34v-2.4a1.3 1.3 0 0 1 2.6 0V34z" />
      </g>
    </svg>
  )
}

/** The Ka'bah (same mark as the Qibla compass) for Makkah, the green dome for Madinah, in a gold ringed badge. */
function HaramMark({ site }: { site: HaramSite }) {
  if (site === 'quba') return <QubaMark />
  return (
    <svg class="haram-mark" viewBox="0 0 40 40" width="34" height="34" aria-hidden="true">
      <circle cx="20" cy="20" r="19" fill="rgba(226,182,90,0.18)" stroke="#E2B65A" stroke-opacity="0.8" />
      {site === 'makkah' ? (
        <>
          <rect x="8" y="8" width="24" height="24" rx="3.2" fill="#111" />
          <rect x="8" y="15.5" width="24" height="3" fill="#E2B65A" />
        </>
      ) : (
        <>
          <circle cx="20" cy="22" r="10" fill="#2E7D54" />
          <rect x="7.5" y="22" width="25" height="10" rx="1.8" fill="#F2EBD9" />
          <rect x="7.5" y="21.5" width="25" height="1.5" fill="#E2B65A" />
          <rect x="19.2" y="6.5" width="1.6" height="6" rx="0.8" fill="#E2B65A" />
        </>
      )}
    </svg>
  )
}

/** One look in every state: equal parts, one glowing dot. The parts come from core/haramJamaah.ts. */
function HaramTimeline({ line, now, node }: { line: HaramLine; now: number; node: (step: HaramStep, i: number) => [string, string] }) {
  const n = line.steps.length
  const { seg, pos } = haramPosition(line, now)
  const at = (x: number) => `${x * 100}%`
  return (
    <div class="haram-tl" aria-hidden="true">
      <div class="haram-rail">
        {line.steps[n - 1] === 'iqamah' ? null : <span class="tail" style={{ left: at((n - 1) / n) }} />}
        <span class="fill" style={{ width: `calc(${at(Math.max(pos, 0.01))} - 7px)` }} />
        {line.steps.map((_, i) => <span class={`dot${i < seg ? ' past' : ''}`} style={{ left: at(i / n) }} />)}
        <span class="now" style={{ left: at(Math.max(pos, 0.01)) }} />
      </div>
      <div class="haram-nodes" style={{ gridTemplateColumns: `repeat(${n}, 1fr)` }}>
        {line.steps.map((step, i) => { const [title, sub] = node(step, i); return <span class={seg === i ? 'on' : ''}><b>{title}</b><small>{sub}</small></span> })}
      </div>
    </div>
  )
}

/** Masjid Quba: the reward of praying there, in place of the Janazah line. */
function QubaNote() {
  return <p class="haram-janazah">{tr('haram.qubaNote')}<small class="haram-source">{tr('haram.qubaSource')}</small></p>
}

/** The Janazah line, with a button that opens the short steps. Show more gives Arabic, rumi and meaning. */
function JanazahLine() {
  const [open, setOpen] = useState(false)
  return (
    <>
      <p class="haram-janazah">{tr('haram.janazah')}</p>
      <button type="button" class="haram-guide-link" aria-expanded={open} onClick={() => setOpen(!open)}>
        <span>{tr('haram.guideLink')}</span><span aria-hidden="true">{open ? '\u2303' : '\u203A'}</span>
      </button>
      {open ? <JanazahGuide /> : null}
    </>
  )
}

function JanazahGuide() {
  const [more, setMore] = useState(false)
  const [g, setG] = useState<JanazahGender>('g')
  /** Step 4 has two choices: the recommended dua, or a simple one most people know. */
  const [simple, setSimple] = useState(false)
  /** Step 3 has two choices: the short dua, or the full one. */
  const [fullDua, setFullDua] = useState(false)
  const L = janazahLines(g)
  const full: Array<[string, AppWordKey, { ar: string; ru: string } | null, AppWordKey]> = [
    ['1', 'janazah.s1t', L.fatihah, 'janazah.m1'], ['2', 'janazah.s2t', L.selawat, 'janazah.m2'],
    ['3', 'janazah.s3t', fullDua ? L.deceased : L.short, fullDua ? 'janazah.m3' : 'janazah.m3short'], ['4', 'janazah.s4t', simple ? L.alt : L.all, simple ? 'janazah.altm' : 'janazah.m4'],
    ['5', 'janazah.s5t', L.salam, 'janazah.m5'],
  ]
  return (
    <div class="janazah-guide">
      <h3>{tr('janazah.title')}</h3>
      <p class="jz-intro">{tr('janazah.intro')}</p>
      <ol class="jz-short">
        {[1, 2, 3, 4, 5].map((n) => <li><b>{w(`janazah.s${n}t`)}</b><small>{w(`janazah.s${n}n`)}</small></li>)}
      </ol>
      <button type="button" class="jz-more" onClick={() => setMore(!more)}>{more ? tr('janazah.less') : tr('janazah.more')}</button>
      {more ? (
        <div class="jz-full">
          <div class="jz-seg" role="group">
            <button type="button" class={g === 'g' ? 'on' : ''} onClick={() => setG('g')}>{tr('janazah.group')}</button>
            <button type="button" class={g === 'm' ? 'on' : ''} onClick={() => setG('m')}>{tr('janazah.man')}</button>
            <button type="button" class={g === 'f' ? 'on' : ''} onClick={() => setG('f')}>{tr('janazah.woman')}</button>
          </div>
          {full.map(([n, t, line, m]) => (
            <div class="jz-step">
              <span class="jz-num">{n}</span>
              <div>
                <h4>{tr(t)}</h4>
                {n === '3' ? (
                  <div class="jz-seg" role="group">
                    <button type="button" class={fullDua ? '' : 'on'} aria-pressed={!fullDua} onClick={() => setFullDua(false)}>{tr('janazah.short')}</button>
                    <button type="button" class={fullDua ? 'on' : ''} aria-pressed={fullDua} onClick={() => setFullDua(true)}>{tr('janazah.full')}</button>
                  </div>
                ) : null}
                {n === '4' ? (
                  <div class="jz-seg" role="group">
                    <button type="button" class={simple ? '' : 'on'} aria-pressed={!simple} onClick={() => setSimple(false)}>{tr('janazah.recommended')}</button>
                    <button type="button" class={simple ? 'on' : ''} aria-pressed={simple} onClick={() => setSimple(true)}>{tr('janazah.simple')}</button>
                  </div>
                ) : null}
                {n === '1' ? (
                  <>
                    <p class="jz-sub">{tr('niat.title')}</p>
                    <p class="jz-ar" dir="rtl" lang="ar">{L.niat.ar}</p>
                    <p class="jz-ru">{L.niat.ru}</p>
                    <p class="jz-mn">{tr('janazah.niatm')}</p>
                    <p class="jz-mn">{tr('niat.heart')}</p>
                    <p class="jz-sub">{tr('janazah.fatihah')}</p>
                  </>
                ) : null}
                {line ? <p class="jz-ar" dir="rtl" lang="ar">{line.ar}</p> : null}
                {line ? <p class="jz-ru">{line.ru}</p> : null}
                <p class="jz-mn">{tr(m)}</p>
              </div>
            </div>
          ))}
          <p class="jz-source">{tr('janazah.source')}</p>
        </div>
      ) : null}
    </div>
  )
}

const HIDE_KEY = 'pta.haramCardHidden'
const hiddenToday = (now: number) => { try { return localStorage.getItem(HIDE_KEY) === new Date(now).toDateString() } catch { return false } }

export function HaramJamaahCard({ now }: { now: number }) {
  const [hidden, setHidden] = useState(() => hiddenToday(now))
  const place = store.activePlace
  if (hidden) return null
  if (!place) return null
  const site = haramSite(place.coordinates)
  if (!site) return null
  const day = store.day(now)
  if (!day) return null
  const ramadan = store.isRamadanDay(now)
  const phase = haramPhase(now, day.times, site, isFridayAt(now, store.timeZone), ramadan)
  if (!phase) return null
  const clock = (ms: number) => store.formatted(ms)
  const name = (p: Parameters<typeof prayerName>[0], friday = false) => prayerName(p, store.naming, friday)

  const quba = site === 'quba'
  const extra = quba ? <QubaNote /> : <JanazahLine />
  /** The same line for every daily prayer. */
  const timeline = (prayer: Parameters<typeof prayerName>[0], azan: number) => {
    const line = haramLine(prayer, azan, site, ramadan)
    const node = (step: HaramStep, i: number): [string, string] => {
      switch (step) {
        case 'lead': return [tr(prayer !== 'fajr' ? 'haram.nodeReady' : ramadan ? 'haram.nodeSahur' : quba ? 'haram.nodeReady' : 'haram.nodeTahajjud'), clock(line.marks[i])]
        case 'azan': return [tr('haram.nodeAzanName'), clock(line.marks[i])]
        case 'iqamah': return [tr('haram.nodeJamaahName'), quba ? tr('haram.oneAt', { time: clock(line.marks[i]) }) : tr('haram.nodeRange', { from: clock(line.marks[i]), to: clock(line.marks[i + 1]) })]
        case 'taraweeh': return [tr('haram.nodeTaraweeh'), quba ? '' : tr('haram.nodeAfterJanazah')]
        default: return [tr('haram.nodeJanazah'), tr('haram.nodeJanazahNote')]
      }
    }
    return <HaramTimeline line={line} now={now} node={node} />
  }

  let body
  if (phase.kind === 'before') {
    const g = haramGap(phase.prayer, site, ramadan)!
    const imsak = phase.azan - IMSAK_BEFORE
    const sahur = ramadan && phase.prayer === 'fajr' && now < imsak
    body = (
      <>
        {sahur ? <div class="haram-kicker">{tr('haram.sahurTitle')}</div> : phase.firstCall && !ramadan ? <div class="haram-kicker">{tr('haram.tahajjud')}</div> : null}
        <div class="haram-big">{sahur ? tr('haram.sahurEnds', { time: short(imsak - now) }) : tr('haram.azanIn', { name: name(phase.prayer), time: short(phase.azan - now) })}</div>
        <p class="haram-sub">{sahur ? tr('haram.sahurBody', { imsak: clock(imsak), name: name(phase.prayer), azan: clock(phase.azan) }) : phase.firstCall && !ramadan ? tr('haram.tahajjudBody') : quba ? tr('haram.oneBefore', { n: g.low }) : tr('haram.beforeBody', { low: g.low, high: g.high })}</p>
        {timeline(phase.prayer, phase.azan)}
        {extra}
      </>
    )
  } else if (phase.kind === 'waiting') {
    const g = haramGap(phase.prayer, site, ramadan)!
    const highLeft = minutesLeft(phase.latest, now)
    const lowLeft = minutesLeft(phase.earliest, now)
    body = (
      <>
        <div class="haram-big">{quba ? tr('haram.oneLeft', { n: highLeft }) : now >= phase.earliest || phase.nearly ? tr('haram.upTo', { to: highLeft }) : tr('haram.minLeft', { from: lowLeft, to: highLeft })}</div>
        <p class="haram-sub">{phase.nearly ? tr('haram.nearBody') : quba ? tr('haram.oneWait', { n: g.low }) : tr('haram.waitBody', { low: g.low, high: g.high })}</p>
        {timeline(phase.prayer, phase.azan)}
        {extra}
      </>
    )
  } else if (phase.kind === 'passed') {
    const tara = ramadan && phase.prayer === 'isha'
    const early = now <= phase.latest + AFTER_GRACE
    const [title, text] = !tara || (quba && early) ? [tr('haram.passed'), tr('haram.passedBody')]
      : early ? [tr('haram.janazahThenTaraweeh'), tr('haram.janazahThenTaraweehBody')] : [tr('haram.taraweehNow'), tr('haram.taraweehBody')]
    body = (
      <>
        <div class="haram-big">{title}</div>
        <p class="haram-sub">{text}</p>
        {timeline(phase.prayer, phase.azan)}
        {extra}
      </>
    )
  } else {
    const friday = name('dhuhr', true)
    const line = haramFridayLine(phase.azan, site)
    const node = (step: HaramStep): [string, string] => {
      switch (step) {
        case 'azan': return [tr('haram.nodeAzanName'), clock(phase.azan)]
        case 'khutbah': return [tr('haram.nodeKhutbah'), tr('haram.nodeAfterAzan')]
        case 'jumaat': return [friday, tr('haram.nodeAfterKhutbah')]
        default: return [tr('haram.nodeJanazah'), tr('haram.nodeJanazahNote')]
      }
    }
    body = (
      <>
        <div class="haram-big">{phase.part === 'before' ? tr('haram.azanIn', { name: friday, time: short(phase.azan - now) }) : phase.part === 'azan' ? tr('haram.fridayAzan') : tr('haram.fridayKhutbah')}</div>
        <p class="haram-sub">{phase.part === 'before' ? tr('haram.fridayBefore') : phase.part === 'azan' ? tr('haram.fridayAzanBody') : tr('haram.fridayKhutbahBody', { name: friday })}</p>
        <HaramTimeline line={line} now={now} node={node} />
        {extra}
      </>
    )
  }

  const fine = tr(quba ? 'haram.estimateQuba' : 'haram.estimate')
  const title = tr(site === 'makkah' ? 'haram.titleMakkah' : quba ? 'haram.titleQuba' : 'haram.titleMadinah')
  return (
    <section class="haram-card" aria-label={title}>
      <div class="haram-head"><HaramMark site={site} /><span>{title}</span><em class="haram-tag">{tr('haram.tag')}</em>
        <button type="button" class="haram-x" aria-label={tr('haram.hide')} onClick={() => { try { localStorage.setItem(HIDE_KEY, new Date(now).toDateString()) } catch { /* private mode */ } setHidden(true) }}>×</button>
      </div>
      {body}
      {!quba && ramadan && store.hijriOf(now).day >= 21 && phase.kind !== 'before' && phase.kind !== 'friday' && phase.prayer === 'isha' ? <p class="haram-janazah">{tr('haram.qiyam')}</p> : null}
      <p class="haram-fine">{fine}</p>
    </section>
  )
}
