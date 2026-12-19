import { tr } from '../core/appWords'
import { AFTER_GRACE, haramGap, haramLead, haramPhase, haramSite, minutesLeft } from '../core/haramJamaah'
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


/** One look, four parts: tahajjud (before Subuh) or the lead up, azan, jamaah window, Janazah. Equal quarters, one glowing dot. */
function HaramTimeline({ prayer, azan, now, firstCall, clock }: { prayer: Parameters<typeof haramGap>[0]; azan: number; now: number; firstCall: boolean; clock: (ms: number) => string }) {
  const g = haramGap(prayer)!
  const start = azan - haramLead(prayer)
  const earliest = azan + g.low * 60_000
  const latest = azan + g.high * 60_000
  const end = latest + AFTER_GRACE
  const marks = [start, azan, earliest, latest, end]
  let seg = 3
  for (let i = 0; i < 4; i++) if (now < marks[i + 1]) { seg = i; break }
  const frac = Math.min(Math.max((now - marks[seg]) / (marks[seg + 1] - marks[seg]), 0), 1)
  const pos = (seg + frac) * 25
  return (
    <div class="haram-tl" aria-hidden="true">
      <div class="haram-bar">
        <i class="done" style={{ width: `${Math.max(pos, 2)}%` }} />
        <b class="tick" style={{ left: '25%' }} /><b class="tick" style={{ left: '50%' }} /><b class="tick" style={{ left: '75%' }} />
        <i class="janazah-seg" />
      </div>
      <div class="haram-nodes">
        <span class={seg === 0 ? 'on' : ''}>{firstCall ? tr('haram.nodeTahajjud') : clock(start)}</span>
        <span class={seg === 1 ? 'on' : ''}>{tr('haram.nodeAzan', { time: clock(azan) })}</span>
        <span class={seg === 2 ? 'on' : ''}>{tr('haram.nodeJamaah', { from: clock(earliest), to: clock(latest) })}</span>
        <span class={seg === 3 ? 'on' : ''}>{tr('haram.nodeJanazah')}</span>
      </div>
    </div>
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

  let body
  if (phase.kind === 'before') {
    const g = haramGap(phase.prayer)
    body = (
      <>
        {phase.firstCall ? <div class="haram-kicker">{tr('haram.tahajjud')}</div> : null}
        <div class="haram-big">{tr('haram.azanIn', { name: name(phase.prayer), time: short(phase.azan - now) })}</div>
        <p class="haram-sub">{phase.firstCall ? tr('haram.tahajjudBody') : tr('haram.beforeBody', { low: g?.low ?? 0, high: g?.high ?? 0 })}</p>
        <HaramTimeline prayer={phase.prayer} azan={phase.azan} now={now} firstCall={phase.firstCall} clock={clock} />
        <p class="haram-janazah">{tr('haram.janazah')}</p>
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
        <HaramTimeline prayer={phase.prayer} azan={phase.azan} now={now} firstCall={phase.prayer === 'fajr'} clock={clock} />
        <p class="haram-janazah">{tr('haram.janazah')}</p>
      </>
    )
  } else if (phase.kind === 'passed') {
    body = (
      <>
        <div class="haram-big">{tr('haram.passed')}</div>
        <p class="haram-sub">{tr('haram.passedBody')}</p>
        <HaramTimeline prayer={phase.prayer} azan={phase.azan} now={now} firstCall={phase.prayer === 'fajr'} clock={clock} />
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
