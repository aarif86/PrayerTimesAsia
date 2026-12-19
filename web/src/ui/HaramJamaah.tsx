import { tr } from '../core/appWords'
import { haramGap, haramLead, haramPhase, haramSite, minutesLeft } from '../core/haramJamaah'
import { prayerName } from '../core/prayer'
import { store } from '../services/store'
import { short } from './common'

/**
 * "Catch the jamaah": shown only while the place is the Masjidil Haram or Masjid Nabawi area.
 * Says how long until the usual start of jamaah after the azan. Estimates only. Muted gold on
 * deep indigo, never orange, never a dark filled button. Same card as ios HaramJamaahCard.swift.
 */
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

export function HaramJamaahCard({ now }: { now: number }) {
  const place = store.activePlace
  if (!place) return null
  const site = haramSite(place.coordinates)
  if (!site) return null
  const day = store.day(now)
  if (!day) return null
  const phase = haramPhase(now, day.times, isFridayAt(now, store.timeZone))
  if (!phase) return null
  const clock = (ms: number) => store.formatted(ms)
  const name = (p: Parameters<typeof prayerName>[0], friday = false) => prayerName(p, store.naming, friday)
  const range = (azan: number, p: Parameters<typeof haramGap>[0]) => {
    const g = haramGap(p)
    return g ? tr('haram.stepJamaah', { from: clock(azan + g.low * 60_000), to: clock(azan + g.high * 60_000) }) : ''
  }

  let body
  if (phase.kind === 'before') {
    const g = haramGap(phase.prayer)
    const start = phase.azan - haramLead(phase.prayer)
    const done = Math.min(Math.max((now - start) / (phase.azan - start), 0), 1)
    body = (
      <>
        {phase.firstCall ? <div class="haram-kicker">{tr('haram.tahajjud')}</div> : null}
        <div class="haram-big">{tr('haram.azanIn', { name: name(phase.prayer), time: short(phase.azan - now) })}</div>
        <p class="haram-sub">{phase.firstCall ? tr('haram.tahajjudBody') : tr('haram.beforeBody', { low: g?.low ?? 0, high: g?.high ?? 0 })}</p>
        <div class="haram-bar" aria-hidden="true">
          <i class="done" style={{ width: `${Math.max(done * 100, 3)}%` }} />
        </div>
        <div class="haram-scale" aria-hidden="true">
          <span>{phase.firstCall ? tr('haram.tahajjud') : clock(start)}</span><span>{tr('haram.azanAt', { time: clock(phase.azan) })}</span>
        </div>
        <p class="haram-janazah gold-line">{range(phase.azan, phase.prayer)}. {tr('haram.janazah')}</p>
      </>
    )
  } else if (phase.kind === 'waiting') {
    const g = haramGap(phase.prayer)!
    const highLeft = minutesLeft(phase.latest, now)
    const lowLeft = minutesLeft(phase.earliest, now)
    const span = phase.latest - phase.azan
    const done = Math.min(Math.max((now - phase.azan) / span, 0), 1)
    const from = (phase.earliest - phase.azan) / span
    body = (
      <>
        <div class="haram-big">{now >= phase.earliest || phase.nearly ? tr('haram.upTo', { to: highLeft }) : tr('haram.minLeft', { from: lowLeft, to: highLeft })}</div>
        <p class="haram-sub">{phase.nearly ? tr('haram.nearBody') : tr('haram.waitBody', { low: g.low, high: g.high })}</p>
        <div class="haram-bar" aria-hidden="true">
          <i class="likely" style={{ left: `${from * 100}%`, width: `${(1 - from) * 100}%` }} />
          <i class="done" style={{ width: `${Math.max(done * 100, 3)}%` }} />
        </div>
        <div class="haram-scale" aria-hidden="true">
          <span>{tr('haram.azanAt', { time: clock(phase.azan) })}</span><span>{clock(phase.earliest)}</span><span>{clock(phase.latest)}</span>
        </div>
        <p class="haram-janazah">{tr('haram.janazah')}</p>
      </>
    )
  } else if (phase.kind === 'passed') {
    body = (
      <>
        <div class="haram-big">{tr('haram.passed')}</div>
        <p class="haram-sub">{tr('haram.passedBody')}</p>
        <p class="haram-janazah">{tr('haram.janazah')}</p>
      </>
    )
  } else {
    body = (
      <>
        <div class="haram-big">{phase.started ? tr('haram.fridayTitle') : tr('haram.azanIn', { name: name('dhuhr', true), time: short(phase.azan - now) })}</div>
        <p class="haram-sub">{tr('haram.fridayBody')}</p>
        <p class="haram-janazah">{tr('haram.janazah')}</p>
      </>
    )
  }

  const title = tr(`haram.title${site === 'makkah' ? 'Makkah' : 'Madinah'}`)
  return (
    <section class="haram-card" aria-label={title}>
      <div class="haram-head"><HaramMark site={site} /><span>{title}</span></div>
      {body}
      <p class="haram-fine">{tr('haram.estimate')}</p>
    </section>
  )
}
