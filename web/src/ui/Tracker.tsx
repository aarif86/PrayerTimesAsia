import { useState } from 'preact/hooks'
import { Check, ChevronLeft, ChevronRight, CircleCheck, Droplet, Pause, Play } from 'lucide-preact'
import { OBLIGATORY } from '../core/prayer'
import { ymdKey } from '../core/tz'
import { useNow, useStore } from '../services/store'
import { closeSheet, openSheet, Sheet } from './common'
import { Hadith } from './Hadith'
import { appLocale, tr, trWith } from '../core/appWords'
import { RugCollection, RugPitch } from './Rugs'

/** The five arcs of today's ring, one for each prayer. */
function arc(i: number): string {
  const a0 = ((-90 + i * 72 + 7) * Math.PI) / 180
  const a1 = ((-90 + (i + 1) * 72 - 7) * Math.PI) / 180
  const r = 62, c = 75
  return `M${c + r * Math.cos(a0)} ${c + r * Math.sin(a0)}A${r} ${r} 0 0 1 ${c + r * Math.cos(a1)} ${c + r * Math.sin(a1)}`
}

const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December']
const WEEK = ['M', 'T', 'W', 'T', 'F', 'S', 'S']

/** The tracker's month view, the pause, and the streak. Everything here lives only on this device. */
export function TrackerSheet() {
  const s = useStore()
  const now = useNow(60_000)
  const today = s.dayKey(now)
  const [ty, tm] = today.split('-').map(Number)
  const [shown, setShown] = useState({ y: ty, m: tm })
  const first = new Date(Date.UTC(shown.y, shown.m - 1, 1))
  const daysInMonth = new Date(Date.UTC(shown.y, shown.m, 0)).getUTCDate()
  const lead = (first.getUTCDay() + 6) % 7 // Monday first
  const cells: (string | null)[] = [...Array(lead).fill(null), ...Array.from({ length: daysInMonth }, (_, i) => ymdKey(shown.y, shown.m, i + 1))]
  // Days before the count started are not counted at all, so nothing reads as unticked.
  const past = cells.filter((k): k is string => !!k && k <= today && s.fairState(k) !== 'beforeStart')
  const prayed = past.reduce((n, k) => { const d = s.trackerDay(k); return d.excused ? n : n + d.prayed }, 0)
  const excused = past.filter((k) => s.trackerDay(k).excused).length
  const counted = past.length - excused
  const move = (d: number) => setShown(({ y, m }) => { const t = new Date(Date.UTC(y, m - 1 + d, 1)); return { y: t.getUTCFullYear(), m: t.getUTCMonth() + 1 } })
  const todayPrayed = s.trackerDay(today).prayed
  const isThisMonth = shown.y === ty && shown.m === tm
  const since = s.prefs.trackerPausedSince
  const sinceLabel = since ? new Date(`${since}T12:00:00Z`).toLocaleDateString(appLocale(), { day: 'numeric', month: 'short', timeZone: 'UTC' }) : ''

  const startLabel = s.prefs.trackerStart ? new Date(`${s.prefs.trackerStart}T12:00:00Z`).toLocaleDateString(appLocale(), { day: 'numeric', month: 'short', timeZone: 'UTC' }) : ''

  if (!s.prefs.trackerEnabled) {
    return (
      <Sheet title={tr('settings.trackerOn')}>
        <div class="glass card tracker-off">
          <RugPitch country={s.rugCountry} fajr={s.name('fajr', Date.now())} fajrAt={s.day(Date.now())?.times.fajr ?? null} />
          <p class="caption secondary">{tr('rug.pitchPrivate')}</p>
          <button class="pill-btn tracker-on-btn" onClick={() => s.update((x) => { x.trackerEnabled = true })}>{tr('common.turnOn')}</button>
          <button class="pill-btn quiet" onClick={() => closeSheet()}>{tr('common.notNow')}</button>
        </div>
      </Sheet>
    )
  }

  return (
    <Sheet title={tr('settings.trackerOn')} full>
      <div style={{ marginTop: '10px' }} />
      <Hadith id="river" />
      <div class="glass card tracker-top">
        <div class="tracker-ring" role="img" aria-label={`${s.streak(now)} ${tr('tracker.streakLabel')}. ${tr('tracker.todayOfFive', { n: todayPrayed })}`}>
          <svg viewBox="0 0 150 150" aria-hidden="true">
            {OBLIGATORY.map((_, i) => <path class={`seg ${i < todayPrayed ? 'on' : ''}`} d={arc(i)} />)}
          </svg>
          <div class="mid" aria-hidden="true">
            <div>
              {s.trackerPaused ? <Pause size={22} /> : todayPrayed >= OBLIGATORY.length ? <Check size={22} /> : null}
              <b class="num mono">{s.streak(now)}</b>
              <span class="secondary">{tr('tracker.streakLabel')}</span>
              <span class="secondary">{tr('tracker.todayOfFive', { n: todayPrayed })}</span>
            </div>
          </div>
        </div>
        {todayPrayed >= OBLIGATORY.length && <p class="caption tracker-ring-note">{tr('tracker.allFiveToday')}</p>}
        {s.trackerPaused ? (
          <>
            <p class="caption secondary">{tr('tracker.pausedSince', { date: sinceLabel })}</p>
            <Hadith id="illness" variant="line" />
            <button class="pill-btn" onClick={() => s.endTrackerPause(now)}><Play size={16} />{tr('tracker.endPause')}</button>
          </>
        ) : (
          <>
            <p class="caption secondary">{tr('tracker.pauseHelp')}</p>
            <div class="tracker-actions">
              <button class="pill-btn" onClick={() => s.pauseTracker(now)}><Pause size={16} />{tr('tracker.pause')}</button>
              <button class={`pill-btn quiet ${s.isExcused(now) ? 'on' : ''}`} aria-pressed={s.isExcused(now)} onClick={() => s.toggleExcused(now)}>
                <Droplet size={16} />{s.isExcused(now) ? tr('tracker.excusedToday') : tr('tracker.justToday')}
              </button>
            </div>
          </>
        )}
      </div>

      <RugCollection threads={s.rugThreads(now)} country={s.rugCountry} ramadan={s.ramadanRug(now)} earned={s.prefs.ramadanEarned}
        chosen={s.prefs.rugChosen} onChoose={(next) => s.update((x) => { x.rugChosen = next })}
        onPick={(id) => s.pickRamadanRug(id)} onSettle={() => s.settleRamadanRug()} />

      <button class="glass card log-open" onClick={() => openSheet({ kind: 'log-catchup' })}>
        <CircleCheck size={20} class="accent" /><span>{tr('log.catchTitle')}</span><ChevronRight size={18} />
      </button>

      <div class="glass card">
        <div class="tracker-month-head">
          <button class="round-btn" aria-label={tr('tracker.prevMonth')} onClick={() => move(-1)}><ChevronLeft size={18} /></button>
          <h3>{MONTHS[shown.m - 1]} {shown.y}</h3>
          <button class="round-btn" aria-label={tr('tracker.nextMonth')} disabled={isThisMonth} onClick={() => move(1)}><ChevronRight size={18} /></button>
        </div>
        <div class="tracker-grid">
          {WEEK.map((w) => <span class="tracker-wd secondary" aria-hidden="true">{w}</span>)}
          {cells.map((k) => {
            if (!k) return <span />
            const d = s.trackerDay(k)
            const future = k > today
            const full = d.prayed >= OBLIGATORY.length
            const state = s.fairState(k)
            const before = state === 'beforeStart'
            const label = `${Number(k.slice(8))} ${MONTHS[shown.m - 1]}: ${future || before ? tr('tracker.notYet') : d.excused ? 'excused' : tr('tracker.ofFive', { n: d.prayed })}`
            const tappable = !future && !before
            const Cell = tappable ? 'button' : 'span'
            return (
              <Cell type={tappable ? 'button' : undefined} onClick={tappable ? () => openSheet({ kind: 'tracker-day', key: k }) : undefined} class={`tracker-day ${k === today ? 'is-today' : ''} ${state === 'open' && k !== today ? 'can-fix' : ''} ${before ? 'before-start' : ''} ${future ? 'future' : ''} ${full ? 'full' : ''} ${d.excused ? 'excused' : ''}`}
                style={{ '--fill': `${(d.prayed / OBLIGATORY.length) * 360}deg` }} role={tappable ? undefined : 'img'} aria-label={label}>
                {d.excused && !full ? <Droplet size={12} fill="currentColor" /> : <span class="mono">{Number(k.slice(8))}</span>}
              </Cell>
            )
          })}
        </div>
        <div class="tracker-legend caption secondary">
          <span><i class="tracker-key full" />{tr('tracker.allFive')}</span>
          <span><i class="tracker-key part" />{tr('tracker.some')}</span>
          <span><Droplet size={11} fill="#e06c8a" color="#e06c8a" />{tr('tracker.excused')}</span>
          <span><i class="tracker-key fix" />{tr('cal.canFix')}</span>
          <span><i class="tracker-key before" />{tr('cal.beforeStart')}</span>
        </div>
        {s.prefs.trackerStart && (
          <p class="tracker-start-note">{tr('cal.startNote', { date: startLabel })}</p>
        )}
        <p class="tracker-sum">
          {counted > 0 ? <>{trWith('tracker.tickedOf', { n: <b class="mono">{prayed}</b>, total: counted * OBLIGATORY.length })}</> : tr('tracker.nothing')}
          {excused > 0 && <span class="secondary"> · {tr('tracker.excusedDays', { n: excused })}</span>}
        </p>
      </div>
      {!s.trackerPaused && (
        <div class="glass card tracker-madeup">
          <h3>{tr('cal.madeUpTitle')}</h3>
          <button class="pill-btn" disabled={s.madeUpTodayCount(s.trackerToday(now)) >= OBLIGATORY.length} onClick={() => s.addMadeUpToday()}>{tr('cal.madeUpButton')}</button>
          {s.madeUpTodayCount(s.trackerToday(now)) > 0 && (
            <p class="caption secondary">{tr('cal.madeUpCount', { n: s.madeUpTodayCount(s.trackerToday(now)) })} · <button class="link-btn" onClick={() => s.removeMadeUpToday()}>{tr('cal.undo')}</button></p>
          )}
          <p class="caption secondary">{tr('cal.madeUpHelp')}</p>
        </div>
      )}
      <p class="caption secondary" style={{ padding: '0 20px 24px' }}>
        {tr('tracker.help')}
      </p>
    </Sheet>
  )
}


/**
 * One day of the month: its five prayers. Days inside the window (today and the 2 before) can be ticked and fixed.
 * Older days are closed: the ticks are kept and nothing new can be added. Never red, never "missed".
 */
export function TrackerDaySheet({ dayKey }: { dayKey: string }) {
  const s = useStore()
  useNow(60_000)
  const state = s.fairState(dayKey)
  const open = state === 'open'
  const excused = s.trackerDay(dayKey).excused
  const label = new Date(`${dayKey}T12:00:00Z`).toLocaleDateString(appLocale(), { weekday: 'long', day: 'numeric', month: 'long', timeZone: 'UTC' })
  return (
    <Sheet title={label} back={tr('settings.trackerOn')}>
      <div class="glass card log-list">
        {OBLIGATORY.map((p) => {
          const on = s.prefs.prayedLog[dayKey]?.includes(p) ?? false
          const started = s.hasStarted(p, dayKey)
          return (
            <button type="button" class="log-item tracker-day-row" disabled={!open || excused || (!on && !started)} aria-pressed={on} onClick={() => s.setPrayedKey(p, dayKey, !on)}>
              <b>{s.name(p, Date.now())}</b>
              {!on && !started && open && <span class="caption secondary">{tr('tracker.notYet')}</span>}
              <span class="spacer" />
              {on ? <CircleCheck size={20} class="accent" /> : <span class="tracker-empty-tick" aria-hidden="true" />}
            </button>
          )
        })}
      </div>
      {state === 'closed' && <p class="caption secondary" style={{ padding: '0 20px' }}>{tr('cal.closedNote')}</p>}
      {open && !s.trackerPaused && (
        <div style={{ padding: '14px 20px 24px' }}>
          <button class="pill-btn quiet" onClick={() => s.setRestKey(dayKey, !excused)}><Droplet size={16} />{excused ? tr('tracker.excusedToday') : tr('tracker.justToday')}</button>
        </div>
      )}
    </Sheet>
  )
}
