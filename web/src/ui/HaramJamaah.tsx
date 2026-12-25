import { useState } from 'preact/hooks'
import { tr, type AppWordKey } from '../core/appWords'
import { janazahLines, type JanazahGender } from '../core/janazahText'
import { AFTER_GRACE, haramGap, haramLead, haramPhase, haramSite, IMSAK_BEFORE, minutesLeft, TARAWEEH_STAY } from '../core/haramJamaah'
import { prayerName } from '../core/prayer'
import { store } from '../services/store'
import { short } from './common'

/**
 * "Catch the jamaah": shown only while the place is the Masjidil Haram or Masjid Nabawi area.
 * Says how long until the usual start of jamaah after the azan. Estimates only. Muted gold on
 * deep indigo, never orange, never a dark filled button. Same card as ios HaramJamaahCard.swift.
 */
const w = (k: string): string => tr(k as AppWordKey)

function isFridayAt(now: number, tz: string): boolean {
  return new Intl.DateTimeFormat('en-US', { timeZone: tz, weekday: 'short' }).format(now) === 'Fri'
}

/** The Ka'bah (same mark as the Qibla compass) for Makkah, the green dome for Madinah, in a gold ringed badge. */
function HaramMark({ site }: { site: 'makkah' | 'madinah' }) {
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


/** One look, four parts: tahajjud (before Subuh) or the lead up, azan, jamaah window, Janazah. Equal quarters, one glowing dot.
 * Ramadan Subuh starts with Sahur. Ramadan Isyak runs Azan, Jamaah, Janazah, then Taraweeh. */
function HaramTimeline({ prayer, azan, now, firstCall, ramadan, clock }: { prayer: Parameters<typeof haramGap>[0]; azan: number; now: number; firstCall: boolean; ramadan: boolean; clock: (ms: number) => string }) {
  const g = haramGap(prayer)!
  const earliest = azan + g.low * 60_000
  const latest = azan + g.high * 60_000
  const taraweeh = ramadan && prayer === 'isha'
  const start = azan - haramLead(prayer)
  const marks = taraweeh ? [azan, earliest, latest, latest + AFTER_GRACE, latest + TARAWEEH_STAY] : [start, azan, earliest, latest, latest + AFTER_GRACE]
  const nodes: Array<[string, string]> = taraweeh
    ? [[tr('haram.nodeAzanName'), clock(azan)], [tr('haram.nodeJamaahName'), tr('haram.nodeRange', { from: clock(earliest), to: clock(latest) })], [tr('haram.nodeJanazah'), tr('haram.nodeJanazahNote')], [tr('haram.nodeTaraweeh'), tr('haram.nodeAfterJanazah')]]
    : [[ramadan && prayer === 'fajr' ? tr('haram.nodeSahur') : firstCall ? tr('haram.nodeTahajjud') : tr('haram.nodeReady'), clock(start)], [tr('haram.nodeAzanName'), clock(azan)], [tr('haram.nodeJamaahName'), tr('haram.nodeRange', { from: clock(earliest), to: clock(latest) })], [tr('haram.nodeJanazah'), tr('haram.nodeJanazahNote')]]
  let seg = 3
  for (let i = 0; i < 4; i++) if (now < marks[i + 1]) { seg = i; break }
  const frac = Math.min(Math.max((now - marks[seg]) / (marks[seg + 1] - marks[seg]), 0), 1)
  const pos = (seg + frac) * 25
  return (
    <div class="haram-tl" aria-hidden="true">
      <div class="haram-rail">
        <span class="tail" />
        <span class="fill" style={{ width: `calc(${Math.max(pos, 1)}% - 7px)` }} />
        {[0, 1, 2, 3].map((i) => <span class={`dot${i < seg ? ' past' : ''}`} style={{ left: `${i * 25}%` }} />)}
        <span class="now" style={{ left: `${Math.max(pos, 1)}%` }} />
      </div>
      <div class="haram-nodes">
        {nodes.map(([n, sub], i) => <span class={seg === i ? 'on' : ''}><b>{n}</b><small>{sub}</small></span>)}
      </div>
    </div>
  )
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
  const phase = haramPhase(now, day.times, isFridayAt(now, store.timeZone), ramadan)
  if (!phase) return null
  const clock = (ms: number) => store.formatted(ms)
  const name = (p: Parameters<typeof prayerName>[0], friday = false) => prayerName(p, store.naming, friday)

  let body
  if (phase.kind === 'before') {
    const g = haramGap(phase.prayer)
    const imsak = phase.azan - IMSAK_BEFORE
    const sahur = ramadan && phase.prayer === 'fajr' && now < imsak
    body = (
      <>
        {sahur ? <div class="haram-kicker">{tr('haram.sahurTitle')}</div> : phase.firstCall && !ramadan ? <div class="haram-kicker">{tr('haram.tahajjud')}</div> : null}
        <div class="haram-big">{sahur ? tr('haram.sahurEnds', { time: short(imsak - now) }) : tr('haram.azanIn', { name: name(phase.prayer), time: short(phase.azan - now) })}</div>
        <p class="haram-sub">{sahur ? tr('haram.sahurBody', { imsak: clock(imsak), name: name(phase.prayer), azan: clock(phase.azan) }) : phase.firstCall && !ramadan ? tr('haram.tahajjudBody') : tr('haram.beforeBody', { low: g?.low ?? 0, high: g?.high ?? 0 })}</p>
        <HaramTimeline prayer={phase.prayer} azan={phase.azan} now={now} firstCall={phase.firstCall} ramadan={ramadan} clock={clock} />
        <JanazahLine />
      </>
    )
  } else if (phase.kind === 'waiting') {
    const g = haramGap(phase.prayer)!
    const highLeft = minutesLeft(phase.latest, now)
    const lowLeft = minutesLeft(phase.earliest, now)
    body = (
      <>
        <div class="haram-big">{now >= phase.earliest || phase.nearly ? tr('haram.upTo', { to: highLeft }) : tr('haram.minLeft', { from: lowLeft, to: highLeft })}</div>
        <p class="haram-sub">{phase.nearly ? tr('haram.nearBody') : tr('haram.waitBody', { low: g.low, high: g.high })}</p>
        <HaramTimeline prayer={phase.prayer} azan={phase.azan} now={now} firstCall={phase.prayer === 'fajr'} ramadan={ramadan} clock={clock} />
        <JanazahLine />
      </>
    )
  } else if (phase.kind === 'passed') {
    const tara = ramadan && phase.prayer === 'isha'
    const janazahTime = tara && now <= phase.latest + AFTER_GRACE
    body = (
      <>
        <div class="haram-big">{tara ? (janazahTime ? tr('haram.janazahThenTaraweeh') : tr('haram.taraweehNow')) : tr('haram.passed')}</div>
        <p class="haram-sub">{tara ? (janazahTime ? tr('haram.janazahThenTaraweehBody') : tr('haram.taraweehBody')) : tr('haram.passedBody')}</p>
        <HaramTimeline prayer={phase.prayer} azan={phase.azan} now={now} firstCall={phase.prayer === 'fajr'} ramadan={ramadan} clock={clock} />
        <JanazahLine />
      </>
    )
  } else {
    body = (
      <>
        <div class="haram-big">{phase.started ? tr('haram.fridayTitle') : tr('haram.azanIn', { name: name('dhuhr', true), time: short(phase.azan - now) })}</div>
        <p class="haram-sub">{tr('haram.fridayBody')}</p>
        <JanazahLine />
      </>
    )
  }

  const title = tr(`haram.title${site === 'makkah' ? 'Makkah' : 'Madinah'}`)
  return (
    <section class="haram-card" aria-label={title}>
      <div class="haram-head"><HaramMark site={site} /><span>{title}</span><em class="haram-tag">{tr('haram.tag')}</em>
        <button type="button" class="haram-x" aria-label={tr('haram.hide')} onClick={() => { try { localStorage.setItem(HIDE_KEY, new Date(now).toDateString()) } catch { /* private mode */ } setHidden(true) }}>×</button>
      </div>
      {body}
      {ramadan && store.hijriOf(now).day >= 21 && phase.kind !== 'before' && phase.kind !== 'friday' && phase.prayer === 'isha' ? <p class="haram-janazah">{tr('haram.qiyam')}</p> : null}
      <p class="haram-fine">{tr('haram.estimate')}</p>
    </section>
  )
}
