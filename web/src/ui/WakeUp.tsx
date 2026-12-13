import { AlarmClock, AlarmClockCheck, Bell, BellOff, BellRing, Hourglass, Mic, Moon, MoonStar, Volume2, Check, ChevronLeft, ChevronRight, ChevronsUpDown, CircleAlert, CircleCheck, Download, Play, Smartphone, Square } from 'lucide-preact'
import { createPortal } from 'preact/compat'
import { useEffect, useRef, useState } from 'preact/hooks'
import { alertChoice, alertMode, ALL_LEVELS, applyToAllFive, choicesFor, fridayMode, type AllLevel, nextAlertChoice, notifies, setAlertChoice, setFridayMode, setNotify, type AlertChoice, type AlertMode } from '../core/alertMode'
import type { PrayerDay } from '../core/engine'
import { inSingapore } from '../core/friday'
import { JUMUAH_LEAVE_CHOICES, leaveChoiceLabel, SECOND_SESSION_FROM, type JumuahSession } from '../core/jumuahLeave'
import { PRAYERS, prayerName, type Prayer } from '../core/prayer'
import { noonDaysAfter } from '../core/tz'
import {
  ALARM_KEY, ALARM_PRAYERS, ALARM_SOUNDS, alarmSoundLabel, prayerAlarmChoices, prayerAlarmLabel, prayerAlarmTime,
  sahurDayLabel, SAHUR_DAYS, SAHUR_TIMINGS, sahurLabel, sahurTime, WAKE_UP_TIMINGS, wakeUpLabel, wakeUpTime,
  type AlarmPrayer, type AlarmSound, type PrayerAlarmTiming, type SahurTiming, type WakeUpTiming,
} from '../core/wakeup'
import { previewAlarm, stopAlarm } from '../services/alarmSound'
import { availableVoices, azanAvailable, azanUrl, type AzanVoice, hasFajr, hasFull, playAzan, stopAzan, voiceOrDefault } from '../services/azan'
import { isDesktopApp } from '../services/desktop'
import { alertSupport, anyAlarm, downloadWakeICS, nextJumuahLeave, nextWakeUp, permission, requestPermission, testAlert } from '../services/notifications'
import { REMINDER_CHOICES } from '../services/prefs'
import { AWAY_CHOICES, AWAY_PRAYERS, isAway } from '../core/away'
import { END_PRAYERS, endChoicesFor } from '../core/endReminder'
import { HomeQuestion } from './Sheets'
import { store, useNow, useStore } from '../services/store'
import { openSheet, Sheet, Switch, ToggleItem } from './common'
import { appLocale, tr, type AppWordKey } from '../core/appWords'
import { Hadith } from './Hadith'
import { phoneAppOffer } from './pwa'
import { FunRemindersPage, funLabel } from './FunReminders'

/** The alarm clock on the Prayer screen: a plain circle, and a lit circle when an alarm is set (the time is in its name for screen readers). */
export function WakeChip({ now, open }: { now: number; open: () => void }) {
  const next = nextWakeUp(now)
  if (!next) {
    return (
      <button class="round-btn" onClick={open} aria-label={tr('alerts.title')}>
        <AlarmClock size={18} />
      </button>
    )
  }
  return (
    <button class="round-btn lit" onClick={open} aria-label={tr('alerts.chipNext', { time: store.formatted(next.at) })}>
      <AlarmClockCheck size={18} />
    </button>
  )
}

/** The bell beside a prayer on the Prayer screen: shows Off, Notify or Alarm. */
export function ModeIcon({ mode, size = 16 }: { mode: AlertChoice; size?: number }) {
  if (mode === 'azan') return <Volume2 size={size} />
  if (mode === 'alarm') return <AlarmClock size={size} />
  if (mode === 'notify') return <Bell size={size} fill="currentColor" />
  return <BellOff size={size} style={{ opacity: 0.4 }} />
}

const MODE_KEY: Record<AlertChoice, AppWordKey> = { off: 'alerts.modeOff', notify: 'alerts.modeNotify', alarm: 'alerts.modeAlarm', azan: 'alerts.modeAzan' }
/** Azan, Notification, Alarm or Off, in the app's language. */
export const modeWord = (m: AlertChoice): string => tr(MODE_KEY[m])

/** Ask the browser once, the first time anything is turned on. */
async function ask(): Promise<void> {
  if (alertSupport() !== 'supported') return
  if (!(await requestPermission())) openSheet({ kind: 'alerts-help' })
}

/** "Asar is now an alarm. It rings even on silent." for a prayer's choice. */
function nowWords(prayer: Prayer, choice: AlertChoice): string {
  const name = store.name(prayer)
  return tr(choice === 'off' ? 'alerts.nowOff' : choice === 'alarm' ? 'alerts.nowAlarm' : choice === 'azan' ? 'alerts.nowAzan' : 'alerts.nowNotify', { name })
}

/** One prayer to its next choice, from the bell. Says what changed, for screen readers too. */
export function cycleAlert(prayer: Prayer): string {
  const next = nextAlertChoice(store.prefs, prayer, azanAvailable())
  store.update((x) => setAlertChoice(x, prayer, next))
  if (next === 'off') stopAlarm()
  else void ask()
  return nowWords(prayer, next)
}

/**
 * Before the bell changes a prayer: keep every setting the bell can touch, so Undo puts it back
 * exactly (the alarm's own time included). Undo saves through the store like any other change,
 * so the alerts are scheduled again the same way. It returns what the prayer is now, to read out.
 */
export function keepAlertForUndo(prayer: Prayer): () => string {
  const p = store.prefs
  const was = {
    notificationsEnabled: p.notificationsEnabled, notifyPrayers: [...p.notifyPrayers], azanSound: p.azanSound, quietPrayers: [...p.quietPrayers],
    wakeUp: p.wakeUp, dhuhrAlarm: p.dhuhrAlarm, asrAlarm: p.asrAlarm, maghribAlarm: p.maghribAlarm, ishaAlarm: p.ishaAlarm,
  }
  return () => {
    store.update((x) => { Object.assign(x, was, { notifyPrayers: [...was.notifyPrayers], quietPrayers: [...was.quietPrayers] }) })
    const back = alertChoice(store.prefs, prayer, azanAvailable())
    if (back === 'off') stopAlarm()
    return nowWords(prayer, back)
  }
}

/** When this choice would next ring: today if it is still ahead, else tomorrow. */
/** Which voice and how long. Tapping a choice picks it and plays it, tapping it again stops it. */
function AzanChoice({ voice, full, fajr }: { voice: AzanVoice; full: boolean; fajr: string }) {
  const [playing, setPlaying] = useState<string | null>(null)
  useEffect(() => () => stopAzan(), [])
  const play = (key: string, src: string | undefined) => {
    if (playing === key) { stopAzan(); setPlaying(null); return }
    setPlaying(key)
    playAzan(src, () => setPlaying((cur) => (cur === key ? null : cur)))
  }
  const voices = availableVoices()
  const note = (v: AzanVoice) => (!hasFull(v) ? tr('voice.shortOnly') : hasFajr(v) ? tr('voice.fajrToo') : null)
  const pickLength = (v: boolean) => { store.update((x) => { x.azanFull = v }); play(v ? 'full' : 'short', azanUrl(voice, v)) }
  return (
    <>
      {voices.length > 1 && (
        <>
          <div class="item azan-head"><span class="label">{tr('alerts.azanVoice')}</span></div>
          {voices.map((v) => (
            <div class="item choice azan-voice">
              <button class="azan-play" onClick={() => play(v, azanUrl(v, false))}
                aria-label={`${playing === v ? tr('alerts.azanStop') : tr('alerts.azanListen')}, ${voiceName(v)}`}>
                {playing === v ? <Square size={14} fill="currentColor" /> : <Play size={15} fill="currentColor" />}
              </button>
              <button class="azan-pick" onClick={() => store.update((x) => { x.azanVoice = v })} aria-pressed={voice === v}>
                <span class="label">{voiceName(v)}{note(v) && <span class="sub">{note(v)}</span>}</span>
                <Check size={18} class="choice-tick" style={{ opacity: voice === v ? 1 : 0 }} />
              </button>
            </div>
          ))}
        </>
      )}
      {hasFull(voice) && (
        <div class="item azan-length">
          <span class="label">{tr('alerts.azanLength')}</span>
          <div class="segmented" role="group">
            <button aria-pressed={!full} onClick={() => pickLength(false)}>{tr('alerts.azanShort')}</button>
            <button aria-pressed={full} onClick={() => pickLength(true)}>{tr('alerts.azanFull')}</button>
          </div>
        </div>
      )}
      {hasFull(voice) && <p class="group-foot azan-foot">{tr('alerts.azanLengthSub', { name: fajr })}</p>}
      <p class="group-foot azan-foot azan-free">{tr('alerts.azanVoiceSub')}</p>
    </>
  )
}

function voiceName(v: AzanVoice): string {
  switch (v) {
    case 'asim': return tr('voice.asim')
    case 'makkah': return tr('voice.makkah')
    case 'khalaf': return tr('voice.khalaf')
    case 'habib': return tr('voice.habib')
    case 'sudais': return tr('voice.sudais')
    case 'aqsa': return tr('voice.aqsa')
    case 'egypt': return tr('voice.egypt')
    case 'madinah': return tr('voice.madinah')
  }
}

function soon(now: number, at: (d: PrayerDay) => number): string | null {
  const t = soonAt(now, at)
  return t === null ? null : store.formatted(t)
}

/** The same, as a time. */
function soonAt(now: number, at: (d: PrayerDay) => number): number | null {
  for (let offset = 0; offset < 2; offset++) {
    const day = store.day(noonDaysAfter(now, offset, store.timeZone))
    if (!day) continue
    const t = at(day)
    if (t > now) return t
  }
  return null
}

/** "A notification at Maghrib. About 7:18 PM here." when the app knows the time. */
function withAbout(text: string, time: string | null): string {
  return time ? `${text} ${tr('alerts.aboutHere', { time })}` : text
}

/** When a prayer's alert next comes: the alarm's own time, or the prayer's start for Notify. */
function alertNext(now: number, prayer: Prayer): number | null {
  const p = store.prefs
  const mode = alertMode(p, prayer)
  if (mode === 'off') return null
  if (mode === 'notify') return soonAt(now, (d) => d.times[prayer])
  if (prayer === 'fajr') return p.wakeUp ? soonAt(now, (d) => wakeUpTime(p.wakeUp!, d)) : null
  const t = p[ALARM_KEY[prayer as AlarmPrayer]]
  if (!t) return null
  return soonAt(now, (d) => {
    const end = { dhuhr: d.times.asr, asr: d.times.maghrib, maghrib: d.times.isha, isha: d.times.isha }[prayer as AlarmPrayer]
    return prayerAlarmTime(t, d.times[prayer as AlarmPrayer], end)
  })
}

/** The bar under a prayer that is on: "Alarm 6:20 AM" in bold, then what it is. */
function chipWords(now: number, prayer: Prayer): [string, string] {
  const p = store.prefs
  const mode = alertChoice(p, prayer, azanAvailable())
  const at = alertNext(now, prayer)
  const time = at === null ? '' : store.formatted(at)
  if (mode === 'off') return [modeWord('off'), '']
  if (mode === 'notify' || mode === 'azan') {
    const lead = time ? tr(mode === 'azan' ? 'alerts.chipAzan' : 'alerts.chipNotify', { time }) : modeWord(mode)
    if (prayer === 'sunrise') return [lead, tr('alerts.whenEnds', { name: store.name('fajr') })]
    const parts: string[] = []
    if (mode === 'azan') parts.push(tr('alerts.withAzan'))
    if (p.reminderMinutesBefore > 0) parts.push(tr('alerts.earlyN', { n: p.reminderMinutesBefore }))
    return [lead, parts.length ? parts.join(', ') : tr('alerts.whenBegins')]
  }
  const timing = prayer === 'fajr' ? wakeUpLabel(p.wakeUp!, store.naming) : prayerAlarmLabel(p[ALARM_KEY[prayer as AlarmPrayer]]!)
  const atStart = prayer === 'fajr' ? p.wakeUp === 'atFajr' : p[ALARM_KEY[prayer as AlarmPrayer]] === 'atStart'
  let rest = timing.charAt(0).toLocaleLowerCase(appLocale()) + timing.slice(1)
  if (notifies(p, prayer) && !atStart) rest += `, ${tr('alerts.notifAtTime')}`
  return [time ? tr('alerts.chipAlarm', { time }) : modeWord('alarm'), rest]
}

/** One prayer in the list: its name and one button with the choice. The button opens the pick sheet, like the iPhone. Below it, a bar with the time and Change when it is on. */
function ModeBlock({ name, sub, mode, modes, words, open, pick, alarmHelp }: { name: string; sub?: string; mode: AlertChoice; modes: AlertChoice[]; words: [string, string]; open: () => void; pick: (m: AlertChoice) => void; alarmHelp?: string }) {
  const [sheet, setSheet] = useState(false)
  return (
    <div class="item mode-block">
      <div class="mode-row">
        <span class="label mode-row-name">{name}</span>
        <button type="button" class="mode-pick" onClick={() => setSheet(true)} aria-haspopup="dialog" aria-label={`${name}, ${modeWord(mode)}. ${tr('alerts.pickHint')}`}>
          {modeWord(mode)}<ChevronsUpDown size={13} />
        </button>
      </div>
      {mode !== 'off' && (
        <button class={`mode-chip mode-chip-${mode}`} onClick={open} aria-label={tr('alerts.changeAria', { name, summary: words.filter(Boolean).join(', ') })}>
          <ModeIcon mode={mode} size={15} />
          <span class="mode-chip-text"><b>{words[0]}</b>{words[1] && `, ${words[1]}`}</span>
          <span class="mode-chip-go">{tr('alerts.change')}<ChevronRight size={14} /></span>
        </button>
      )}
      {sheet && <ChoiceSheet name={name} sub={sub} modes={modes} value={mode} alarmHelp={alarmHelp} pick={pick} close={() => setSheet(false)} />}
    </div>
  )
}

/** The pop-up that opens from a prayer row: Azan, Notification, Alarm or Off, each with what it means, then Done. Same as the iPhone. */
function ChoiceSheet({ name, sub, modes, value, alarmHelp = tr(MODE_HELP.alarm), pick, close }: { name: string; sub?: string; modes: AlertChoice[]; value: AlertChoice; alarmHelp?: string; pick: (m: AlertChoice) => void; close: () => void }) {
  const box = useRef<HTMLDivElement>(null)
  useEffect(() => {
    const before = document.activeElement as HTMLElement | null
    box.current?.focus({ preventScroll: true })
    const onKey = (e: KeyboardEvent) => { if (e.key === 'Escape') { e.stopImmediatePropagation(); close() } }
    window.addEventListener('keydown', onKey, true)
    return () => { window.removeEventListener('keydown', onKey, true); if (before?.isConnected) before.focus({ preventScroll: true }) }
  }, [])
  return createPortal(
    <div class="sheet-backdrop choice-backdrop" onClick={(e) => { if (e.target === e.currentTarget) close() }}>
      <div ref={box} tabIndex={-1} class="sheet choice-sheet" role="dialog" aria-modal="true" aria-label={name}>
        <div class="grabber" />
        <div class="choice-sheet-head"><h2>{name}</h2>{sub && <span class="sub">{sub}</span>}</div>
        <div class="group" role="radiogroup" aria-label={name}>
          {modes.map((m) => (
            <button type="button" role="radio" aria-checked={value === m} class={`item choice-radio ${value === m ? 'on' : ''}`} onClick={() => pick(m)}>
              <span class="choice-dot" aria-hidden="true" />
              <span class="label"><b>{modeWord(m)}</b><span class="sub">{m === 'alarm' ? alarmHelp : tr(MODE_HELP[m])}</span></span>
            </button>
          ))}
        </div>
        <button class="choice-done" onClick={close}>{tr('common.done')}</button>
      </div>
    </div>,
    document.body,
  )
}

function whenText(now: number, at: number): string {
  const tz = store.timeZone
  const key = (ms: number) => new Date(ms).toLocaleDateString('en-CA', { timeZone: tz })
  if (key(at) === key(now)) return tr('alerts.today')
  if (key(at) === key(noonDaysAfter(now, 1, tz))) return tr('alerts.tomorrow')
  return new Date(at).toLocaleDateString(appLocale(), { weekday: 'long', timeZone: tz })
}


function Choice({ label, detail, on, pick }: { label: string; detail?: string | null; on: boolean; pick: () => void }) {
  return (
    <button class="item choice" onClick={pick} aria-pressed={on}>
      <span class="label">{label}</span>
      {detail && <span class="value mono">{detail}</span>}
      <Check size={18} class="choice-tick" style={{ opacity: on ? 1 : 0 }} />
    </button>
  )
}

/** What a choice means, written on the big cards of a prayer's page. */
const MODE_HELP: Record<AlertChoice, AppWordKey> = { off: 'alerts.helpOff', notify: 'alerts.helpNotify', alarm: 'alerts.helpAlarm', azan: 'alerts.helpAzan' }

/**
 * Hear it under Azan and Alarm: the chosen voice's short call, or a few seconds of the chosen alarm sound.
 * The web has no notification sound of its own, so Notification has none. One sound at a time, and it
 * stops when the page goes away. Pressing it never changes the choice.
 */
function useHear(): { playing: AlertChoice | null; canHear: (m: AlertChoice) => boolean; toggle: (m: AlertChoice) => void } {
  const [playing, setPlaying] = useState<AlertChoice | null>(null)
  // What this button started, so leaving the page stops only its own sound.
  const mine = useRef<AlertChoice | null>(null)
  const timer = useRef<ReturnType<typeof setTimeout>>()
  const stop = () => {
    clearTimeout(timer.current)
    if (mine.current === 'azan') stopAzan()
    if (mine.current === 'alarm') stopAlarm()
    mine.current = null
    setPlaying(null)
  }
  const ended = (m: AlertChoice) => { if (mine.current === m) mine.current = null; setPlaying((cur) => (cur === m ? null : cur)) }
  useEffect(() => () => {
    clearTimeout(timer.current)
    if (mine.current === 'azan') stopAzan()
    if (mine.current === 'alarm') stopAlarm()
  }, [])
  const canHear = (m: AlertChoice) => (m === 'azan' && !!azanUrl(store.prefs.azanVoice, false)) || m === 'alarm'
  const toggle = (m: AlertChoice) => {
    if (playing === m) { stop(); return }
    stop()
    mine.current = m
    setPlaying(m)
    if (m === 'azan') {
      playAzan(azanUrl(store.prefs.azanVoice, false), () => ended('azan'))
    } else {
      // The preview plays about five seconds (services/alarmSound.ts), then the button reads Hear it again.
      previewAlarm(store.prefs.alarmSound)
      timer.current = setTimeout(() => ended('alarm'), 5000)
    }
  }
  return { playing, canHear, toggle }
}

function ModeCards({ modes, value, pick, alarmHelp = tr(MODE_HELP.alarm), hear = false }: { modes: AlertChoice[]; value: AlertChoice; pick: (m: AlertChoice) => void; alarmHelp?: string; hear?: boolean }) {
  const sound = useHear()
  return (
    <div class="mode-cards">
      {modes.map((m) => (
        <div class={`mode-card ${value === m ? 'on' : ''}`}>
          <button type="button" class="mode-card-pick" aria-pressed={value === m} onClick={() => pick(m)}>
            <span class="mode-card-head"><ModeIcon mode={m} size={18} /><b>{modeWord(m)}</b>{value === m && <Check size={18} class="mode-card-tick" />}</span>
            <span class="sub">{m === 'alarm' ? alarmHelp : tr(MODE_HELP[m])}</span>
          </button>
          {hear && sound.canHear(m) && (
            <button type="button" class="see-it mode-card-hear" aria-label={`${sound.playing === m ? tr('alerts.azanStop') : tr('alerts.hearIt')}, ${modeWord(m)}`}
              onClick={() => sound.toggle(m)}>
              {sound.playing === m ? <Square size={12} fill="currentColor" /> : <Play size={13} fill="currentColor" />}
              {sound.playing === m ? tr('alerts.azanStop') : tr('alerts.hearIt')}
            </button>
          )}
        </div>
      ))}
    </div>
  )
}

type View = { kind: 'main' } | { kind: 'prayer'; prayer: Prayer } | { kind: 'friday' } | { kind: 'check' } | { kind: 'early' } | { kind: 'fun' } | { kind: 'all' } | { kind: 'topic'; topic: Topic }

/** The six doors on the main page. Each opens one short page. Reminders opens the Early reminders page. */
type Topic = 'alerts' | 'azan' | 'alarms' | 'ramadan' | 'quiet'

/**
 * Alerts and alarms: one screen for every sound the app makes. Each prayer is
 * Off, Notify or Alarm, then the extras, then how it all sounds.
 * Opened from Settings, the alarm clock on the Prayer screen, and by holding a bell.
 */
export function WakeUpSheet({ start, view: startView }: { start?: Prayer | 'friday'; view?: 'check' }) {
  const [view, setView] = useState<View>(
    startView === 'check' ? { kind: 'check' } : start === 'friday' ? { kind: 'friday' } : start ? { kind: 'prayer', prayer: start } : { kind: 'main' })
  const back = () => setView({ kind: 'main' })
  // A prayer, Friday and Set for all prayers go back to the Alerts page they came from.
  const backToAlerts = () => setView({ kind: 'topic', topic: 'alerts' })
  if (view.kind === 'prayer') return <PrayerPage prayer={view.prayer} back={backToAlerts} />
  if (view.kind === 'friday') return <FridayPage back={backToAlerts} />
  if (view.kind === 'check') return <CheckPage back={back} />
  if (view.kind === 'early') return <EarlyPage back={back} openFun={() => setView({ kind: 'fun' })} />
  if (view.kind === 'fun') return <FunPage back={() => setView({ kind: 'early' })} />
  if (view.kind === 'all') return <AllPage back={backToAlerts} />
  return <MainPage open={setView} topic={view.kind === 'topic' ? view.topic : undefined} />
}

function BackBar({ back, label = tr('alerts.title') }: { back: () => void; label?: string }) {
  return (
    <button class="item sheet-back" onClick={back}>
      <ChevronLeft size={18} /><span class="label">{label}</span>
    </button>
  )
}

/** Things on this device that keep a sound from reaching you. */
function problems(): string[] {
  const out: string[] = []
  const support = alertSupport()
  if (support === 'needs-install') out.push(tr('alerts.needsInstall'))
  else if (support === 'unsupported') out.push(tr('alertsHelp.cant'))
  else if (permission() === 'denied') out.push(tr('alertsHelp.blocked'))
  return out
}

/** The time under a prayer's name in the pick sheet: when that prayer next starts. */
function prayerSub(now: number, prayer: Prayer): string | undefined {
  const t = soonAt(now, (d) => d.times[prayer])
  return t ? store.formatted(t) : undefined
}

function MainPage({ open, topic }: { open: (v: View) => void; topic?: Topic }) {
  const s = useStore()
  const now = useNow(30_000)
  const p = s.prefs
  const next = nextWakeUp(now)
  const app = phoneAppOffer()
  const friday = prayerName('dhuhr', s.naming, true)
  const issues = problems()
  const setSahur = (t: SahurTiming | null) => { store.update((x) => { x.sahurAlarm = t }); if (t) void ask(); else stopAlarm() }
  const [justSet, setJustSet] = useState<Prayer | null>(null)
  useEffect(() => {
    if (!justSet) return
    const t = setTimeout(() => setJustSet(null), 6000)
    return () => clearTimeout(t)
  }, [justSet])
  const pick = (prayer: Prayer, m: AlertChoice) => {
    const was = alertMode(store.prefs, prayer)
    store.update((x) => setAlertChoice(x, prayer, m))
    if (m === 'off') stopAlarm(); else void ask()
    setJustSet(m === 'alarm' && was !== 'alarm' ? prayer : null)
  }
  const justAt = justSet ? alertNext(now, justSet) : null
  const pickFriday = (m: AlertMode) => { store.update((x) => setFridayMode(x, m)); if (m === 'off') stopAlarm(); else void ask() }
  const turnOffAll = () => {
    store.update((x) => {
      x.wakeUp = null
      x.sahurAlarm = null
      for (const prayer of ALARM_PRAYERS) x[ALARM_KEY[prayer]] = null
      x.jumuahLeaveAlarm = false
      // Dhuha and the night times can ring as alarms too (anyAlarm counts them), so they go off with the rest.
      // The Subuh tahajjud alarm is wakeUp on the web, cleared above.
      const extra = { ...x.extraAlerts }
      for (const b of Object.keys(extra) as (keyof typeof extra)[]) if (extra[b] === 'alarm') delete extra[b]
      x.extraAlerts = extra
    })
    stopAlarm()
  }
  const setSound = (sound: AlarmSound) => { store.update((x) => { x.alarmSound = sound }); previewAlarm(sound) }
  const ramadanSwitch = (label: string, sub: string, key: 'imsakAlert' | 'berbukaAlert' | 'qiyamAlert') => (
    <ToggleItem label={label} sub={sub} on={p[key]} onChange={(v) => { store.update((x) => { x[key] = v }); if (v) void ask() }} />
  )

  const titles: Record<Topic, string> = { alerts: tr('alerts.doorAlerts'), azan: tr('alerts.doorAzan'), alarms: tr('alerts.doorAlarms'), ramadan: tr('alerts.doorRamadan'), quiet: tr('settings.quietHours') }
  const door = (kind: View, topicName: string, Icon: typeof Bell, title: string, sub: string, value = '') => (
    <button class="item" data-topic={topicName} onClick={() => open(kind)}>
      <Icon size={20} />
      <span class="label">{title}<span class="sub">{sub}</span></span>
      {value && <span class="secondary">{value}</span>}
      <ChevronRight size={18} />
    </button>
  )
  const count = (n: number) => (n === 0 ? tr('common.off') : tr('alerts.doorOn', { n }))
  const onCount = PRAYERS.filter((x) => alertMode(p, x) !== 'off').length
  const alarmCount = PRAYERS.filter((x) => alertMode(p, x) === 'alarm').length + (p.sahurAlarm ? 1 : 0)

  if (topic) {
    return (
      <Sheet title={titles[topic]} full>
        <BackBar back={() => open({ kind: 'main' })} />
        {topic === 'alerts' && (
          <>
      {justSet && justAt !== null && (
        <div class="alarm-set-toast" role="status">
          <AlarmClock size={18} />
          <span>{tr('alerts.alarmSet', { name: s.name(justSet), time: s.formatted(justAt) })}</span>
          <button onClick={() => { const pr = justSet; setJustSet(null); open({ kind: 'prayer', prayer: pr }) }}>{tr('alerts.changeTime')}</button>
        </div>
      )}
      <section>
        <h2 class="group-title">{tr('alerts.eachPrayer')}</h2>
        <div class="group">
          <button class="item" onClick={() => open({ kind: 'all' })}>
            <BellRing size={20} />
            <span class="label">{tr('all.row')}<span class="sub">{tr('all.rowSub')}</span></span>
            <ChevronRight size={18} />
          </button>
          {PRAYERS.map((prayer) => (
            <ModeBlock name={s.name(prayer)} sub={prayerSub(now, prayer)} mode={alertChoice(p, prayer, azanAvailable())} modes={choicesFor(prayer, azanAvailable())} words={chipWords(now, prayer)}
              open={() => open({ kind: 'prayer', prayer })} pick={(m) => pick(prayer, m)} />
          ))}
          <ModeBlock name={tr('alerts.fridayLeave', { friday })} mode={fridayMode(p)} modes={['notify', 'alarm', 'off']}
            words={[modeWord(fridayMode(p)), tr('alerts.fridayStarts', { when: leaveChoiceLabel(p.jumuahReminderMinutes).toLocaleLowerCase(appLocale()) })]}
            open={() => open({ kind: 'friday' })} pick={(m) => pickFriday(m === 'azan' ? 'notify' : m)} />
        </div>
        <p class="group-foot">{tr('alerts.eachFoot')}</p>
      </section>

          </>
        )}
        {topic === 'azan' && (
          <section>
            <div class="group">
          {azanAvailable() && <ToggleItem label={tr('settings.azan')} sub={tr('alerts.azanSub', { name: s.name('fajr') })} on={p.azanSound} onChange={(v) => store.update((x) => { x.azanSound = v })} />}
          {azanAvailable() && p.azanSound && <AzanChoice voice={voiceOrDefault(p.azanVoice)!} full={p.azanFull} fajr={s.name('fajr')} />}
            </div>
            <p class="group-foot">{tr('alerts.soundFoot')}</p>
          </section>
        )}
        {topic === 'alarms' && (
          <>
      <section>
        <div class="group">
          <p class="item">
            <span class="label">{next ? (next.sahur ? tr('alerts.nextAlarmSahur', { when: whenText(now, next.at), time: s.formatted(next.at) })
              : next.prayer ? tr('alerts.nextAlarmFor', { when: whenText(now, next.at), time: s.formatted(next.at), name: s.name(next.prayer, next.at) })
              : tr('alerts.nextAlarm', { when: whenText(now, next.at), time: s.formatted(next.at) })) : <span class="secondary">{tr('wake.noneOn')}</span>}</span>
          </p>
          {anyAlarm(p) && (
            <button class="item" onClick={turnOffAll}><span class="label">{tr('wake.allOff')}</span></button>
          )}
        </div>
      </section>

      <section>
        <h2 class="group-title">{tr('wake.sound')}</h2>
        <div class="group">
          {ALARM_SOUNDS.filter((x) => x !== 'phone').map((sound) => {
            const on = (p.alarmSound === 'phone' ? 'classic' : p.alarmSound) === sound
            return (
              <button class="item choice" onClick={() => setSound(sound)} aria-pressed={on} aria-label={tr('wake.soundTap', { name: alarmSoundLabel(sound) })}>
                <Play size={14} class="secondary" />
                <span class="label">{alarmSoundLabel(sound)}</span>
                <Check size={18} class="choice-tick" style={{ opacity: on ? 1 : 0 }} />
              </button>
            )
          })}
        </div>
        <p class="group-foot">{tr('alerts.alarmSoundFoot')}</p>
      </section>

      <section>
        <div class="group">
          {anyAlarm(p) && (
            <button class="item" onClick={downloadWakeICS}>
              <Download size={20} /><span class="label">{tr('alerts.add30')}<span class="sub">{tr('wake.calendarRings')}</span></span>
            </button>
          )}
          {app && (
            <a class="item" href={app.href} target="_blank" rel="noopener">
              <Smartphone size={20} /><span class="label">{app.title}<span class="sub">{tr('wake.silent')}</span></span>
            </a>
          )}
        </div>
      </section>

      <div class="glass card wake-hadith">
        <p class="arabic" dir="rtl" lang="ar">اللَّهُمَّ بَارِكْ لِأُمَّتِي فِي بُكُورِهَا</p>
        <p class="quote">“{tr('alerts.morningsHadith')}”</p>
        <p class="caption secondary">{tr('alerts.morningsSource')}</p>
      </div>
          </>
        )}
        {topic === 'ramadan' && (
          <>
      <section>
        <h2 class="group-title" id="demo-extras">{tr('alerts.fasting')}</h2>
        <div class="group">
          <ToggleItem label={tr('wake.sahur')} sub={tr('wake.sahurSub', { name: s.name('fajr') })} on={!!p.sahurAlarm} onChange={(v) => setSahur(v ? SAHUR_TIMINGS[0] : null)} />
          {p.sahurAlarm && SAHUR_TIMINGS.map((t) => (
            <Choice label={sahurLabel(t, s.naming)} detail={soon(now, (d) => sahurTime(t, d))} on={p.sahurAlarm === t} pick={() => setSahur(t)} />
          ))}
        </div>
      </section>
      {p.sahurAlarm && (
        <section>
          <h2 class="group-title">{tr('wake.sahurOn')}</h2>
          <div class="group">
            {SAHUR_DAYS.map((d) => {
              const everyDay = p.sahurDays.includes('everyDay') && d !== 'everyDay'
              return (
                <ToggleItem label={sahurDayLabel(d)} on={p.sahurDays.includes(d) || everyDay}
                  onChange={(v) => {
                    if (everyDay) return
                    store.update((x) => {
                      const days = v ? [...x.sahurDays, d] : x.sahurDays.filter((y) => y !== d)
                      x.sahurDays = days.length ? SAHUR_DAYS.filter((y) => days.includes(y)) : ['everyDay']
                    })
                  }} />
              )
            })}
          </div>
          <p class="group-foot">{tr('wake.hijriNote')}</p>
        </section>
      )}
      <section>
        <h2 class="group-title">{tr('alerts.ramadanOnly')}</h2>
        <div class="group">
          {ramadanSwitch(tr('settings.imsakAlert'), withAbout(tr('settings.imsakAlertSub'), soon(now, (d) => store.imsak(d) - 10 * 60_000)), 'imsakAlert')}
          {ramadanSwitch(tr('settings.berbukaAlert'), withAbout(tr('settings.berbukaAlertSub', { name: s.name('maghrib') }), soon(now, (d) => d.times.maghrib)), 'berbukaAlert')}
          {ramadanSwitch(tr('settings.qiyam'), withAbout(tr('settings.qiyamSub'), soon(now, (d) => store.blessed(d).find(([b]) => b === 'lastThird')?.[1] ?? 0)), 'qiyamAlert')}
        </div>
        <p class="group-foot">{tr('alerts.ramadanFoot')}</p>
      </section>
      {p.sahurAlarm && (
        <div class="hadith-after-group">
          <Hadith id="monThu" variant="line" />
          <Hadith id="whiteDays" variant="line" />
        </div>
      )}
          </>
        )}
        {topic === 'quiet' && (
          <section>
            <div class="group">
          <ToggleItem label={tr('settings.buzzOnly')} sub={tr('alerts.buzzSub')} on={p.buzzOnly} onChange={(v) => store.update((x) => { x.buzzOnly = v })} />
          <ToggleItem label={tr('settings.quietHours')} sub={tr('alerts.quietSub', { name: s.name('fajr') })} on={p.quietHours} onChange={(v) => store.update((x) => { x.quietHours = v })} />
          {p.quietHours && (
            <>
              <label class="item"><span class="label">{tr('settings.from')}</span>
                <select class="inline-select" value={String(p.quietFrom)} onChange={(e) => { const v = parseInt((e.target as HTMLSelectElement).value, 10); store.update((x) => { x.quietFrom = v }) }}>
                  {HALF_HOURS.map((m) => <option value={String(m)}>{s.clock(m)}</option>)}
                </select>
              </label>
              <label class="item"><span class="label">{tr('settings.until')}</span>
                <select class="inline-select" value={String(p.quietTo)} onChange={(e) => { const v = parseInt((e.target as HTMLSelectElement).value, 10); store.update((x) => { x.quietTo = v }) }}>
                  {HALF_HOURS.map((m) => <option value={String(m)}>{s.clock(m)}</option>)}
                </select>
              </label>
            </>
          )}
            </div>
            <p class="group-foot">{tr('alerts.soundFoot')}</p>
          </section>
        )}
      </Sheet>
    )
  }

  return (
    <Sheet title={tr('alerts.title')} full>
      <button class={`glass card check-card ${issues.length ? 'warn' : ''}`} onClick={() => open({ kind: 'check' })}>
        <span class="check-card-head">
          {issues.length ? <CircleAlert size={18} /> : <CircleCheck size={18} />}
          <b>{issues.length ? issues[0] : isDesktopApp() ? tr('desktop.alertsOk') : tr('alerts.nfTitle')}</b>
        </span>
        <span class="sub">{issues.length ? tr('alerts.tapFix') : isDesktopApp() ? tr('desktop.alertsOkSub') : tr('alerts.nfCardSub')}</span>
        <span class="check-card-btn">{isDesktopApp() ? tr('desktop.checkPc') : tr('alerts.checkPhone')}</span>
      </button>

      <section>
        <div class="group">
          {door({ kind: 'topic', topic: 'alerts' }, 'alerts', Bell, tr('alerts.doorAlerts'), tr('alerts.doorAlertsSub'), count(onCount))}
          {azanAvailable() && door({ kind: 'topic', topic: 'azan' }, 'azan', Mic, tr('alerts.doorAzan'), tr('alerts.doorAzanSub'), p.azanSound ? '' : tr('common.off'))}
          {door({ kind: 'topic', topic: 'alarms' }, 'alarms', AlarmClock, tr('alerts.doorAlarms'), tr('alerts.doorAlarmsSub'), count(alarmCount))}
          {door({ kind: 'early' }, 'reminders', Hourglass, tr('alerts.doorReminders'), tr('alerts.doorRemindersSub'))}
        </div>
      </section>
      <section>
        <div class="group">
          {door({ kind: 'topic', topic: 'ramadan' }, 'ramadan', MoonStar, tr('alerts.doorRamadan'), tr('alerts.doorRamadanSub'))}
          {door({ kind: 'topic', topic: 'quiet' }, 'quiet', Moon, tr('settings.quietHours'), tr('alerts.doorQuietAndroidSub'))}
        </div>
      </section>
    </Sheet>
  )
}

/** Every half hour of the day, in minutes past midnight. */
const HALF_HOURS = Array.from({ length: 48 }, (_, i) => i * 30)

function PrayerPage({ prayer, back }: { prayer: Prayer; back: () => void }) {
  const s = useStore()
  const now = useNow(30_000)
  const p = s.prefs
  const name = s.name(prayer)
  const mode = alertChoice(p, prayer, azanAvailable())
  const pick = (m: AlertChoice) => { store.update((x) => setAlertChoice(x, prayer, m)); if (m === 'off') stopAlarm(); else void ask() }
  const setWake = (t: WakeUpTiming) => store.update((x) => { x.wakeUp = t })
  const setPrayerAlarm = (pr: AlarmPrayer, t: PrayerAlarmTiming) => store.update((x) => { x[ALARM_KEY[pr]] = t })
  const atStart = prayer === 'fajr' ? p.wakeUp === 'atFajr' : prayer !== 'sunrise' && p[ALARM_KEY[prayer as AlarmPrayer]] === 'atStart'
  const nextAt = alertNext(now, prayer)
  const bigLine = nextAt === null ? '' : tr(mode === 'alarm' ? 'alerts.bigAlarm' : 'alerts.bigNotify', { name, when: whenText(now, nextAt) })

  return (
    <Sheet title={name} full>
      <BackBar back={back} label={tr('alerts.doorAlerts')} />
      {mode !== 'off' && nextAt !== null && (
        <div class="glass card alert-big">
          <ModeIcon mode={mode} size={28} />
          <span><b class="mono">{s.formatted(nextAt)}</b>
            <span class="sub">{bigLine}</span></span>
        </div>
      )}
      <h2 class="group-title">{tr('alerts.howReach', { name })}</h2>
      <ModeCards modes={choicesFor(prayer, azanAvailable())} value={mode} pick={pick} hear
        alarmHelp={prayer === 'fajr' ? tr('alerts.helpAlarmFajr', { name }) : undefined} />

      {mode === 'alarm' && prayer === 'fajr' && (
        <section>
          <h2 class="group-title">{tr('alerts.whenAlarm')}</h2>
          <div class="group">
            {WAKE_UP_TIMINGS.map((t) => (
              <Choice label={wakeUpLabel(t, s.naming)} detail={soon(now, (d) => wakeUpTime(t, d))} on={p.wakeUp === t} pick={() => setWake(t)} />
            ))}
          </div>
          <p class="group-foot">{tr('alerts.movesWith', { name })}</p>
        </section>
      )}
      {mode === 'alarm' && prayer !== 'fajr' && prayer !== 'sunrise' && (
        <section>
          <h2 class="group-title">{tr('alerts.whenAlarm')}</h2>
          <div class="group">
            {prayerAlarmChoices(prayer as AlarmPrayer).map((t) => (
              <Choice label={prayerAlarmLabel(t)} on={p[ALARM_KEY[prayer as AlarmPrayer]] === t} pick={() => setPrayerAlarm(prayer as AlarmPrayer, t)}
                detail={soon(now, (d) => {
                  const end = { dhuhr: d.times.asr, asr: d.times.maghrib, maghrib: d.times.isha, isha: d.times.isha }[prayer as AlarmPrayer]
                  return prayerAlarmTime(t, d.times[prayer as AlarmPrayer], end)
                })} />
            ))}
          </div>
        </section>
      )}
      {mode === 'alarm' && !atStart && (
        <section>
          <div class="group">
            <ToggleItem label={tr('alerts.notifyToo')} sub={tr('alerts.notifyTooSub', { name })} on={notifies(p, prayer)}
              onChange={(v) => store.update((x) => setNotify(x, prayer, v))} />
          </div>
        </section>
      )}
      {mode === 'notify' && prayer !== 'sunrise' && (
        <section>
          <div class="group">
            <label class="item">
              <span class="label">{tr('alerts.headsUp')}<span class="sub">{tr('alerts.headsUpSame')}</span></span>
              <select class="inline-select" value={String(p.reminderMinutesBefore)} aria-label={tr('alerts.headsUp')}
                onChange={(e) => { const v = parseInt((e.target as HTMLSelectElement).value, 10); store.update((x) => { x.reminderMinutesBefore = v }) }}>
                <option value="0">{tr('common.off')}</option>
                {REMINDER_CHOICES.map((m) => <option value={String(m)}>{tr('common.minBefore', { n: m })}</option>)}
              </select>
            </label>
          </div>
        </section>
      )}
      {prayer !== 'sunrise' && mode !== 'off' && (
        <section>
          <div class="group">
            <label class="item">
              <span class="label">{tr('alerts.endReminder')}<span class="sub">{tr('alerts.endReminderSub')}</span></span>
              <select class="inline-select" value={String(p.endMinutes[prayer] ?? 0)} aria-label={tr('alerts.endReminder')}
                onChange={(e) => { const v = parseInt((e.target as HTMLSelectElement).value, 10); store.update((x) => { x.endMinutes = { ...x.endMinutes, [prayer]: v } }); if (v > 0) void ask() }}>
                <option value="0">{tr('common.off')}</option>
                {endChoicesFor(prayer).map((m) => <option value={String(m)}>{prayer === 'isha' ? tr('alerts.endBeforeSubuh', { name: s.name('fajr') }) : tr('common.minBefore', { n: m })}</option>)}
              </select>
            </label>
          </div>
        </section>
      )}
      {prayer === 'fajr' && p.wakeUp === 'fajrMinus30' && <div class="hadith-after-group"><Hadith id="nightPrayer" variant="line" /></div>}
    </Sheet>
  )
}

function FridayPage({ back }: { back: () => void }) {
  const s = useStore()
  const now = useNow(60_000)
  const p = s.prefs
  const place = s.activePlace
  const friday = prayerName('dhuhr', s.naming, true)
  const sg = !!place && inSingapore(place.coordinates, place.countryCode)
  const mode = fridayMode(p)
  const next = nextJumuahLeave(now)
  const [h, m] = SECOND_SESSION_FROM.split(':').map((x) => parseInt(x, 10))
  const twoPM = s.clock(h * 60 + m)
  const pick = (c: AlertChoice) => { const md: AlertMode = c === 'azan' ? 'notify' : c; store.update((x) => setFridayMode(x, md)); if (md === 'off') stopAlarm(); else void ask() }
  const nextText = next ? tr(s.dayKey(next.leave) === s.dayKey(now) ? 'jumuah.nextToday' : 'jumuah.nextFriday', { leave: s.formatted(next.leave), friday, start: s.formatted(next.start) }) : null
  const firstFrom = sg && p.jumuahSession === 'second' ? twoPM : s.myMasjidHere?.jumuah ? tr('jumuah.ownTime', { friday }) : tr('jumuah.startOf', { dhuhr: s.name('dhuhr') })

  return (
    <Sheet title={tr('jumuah.leaveFor', { friday })} full>
      <BackBar back={back} label={tr('alerts.doorAlerts')} />
      <h2 class="group-title">{tr('alerts.howReminder')}</h2>
      <ModeCards modes={['notify', 'alarm', 'off']} value={mode} pick={pick} />
      {mode !== 'off' && (
        <section>
          <div class="group">
            <label class="item">
              <span class="label">{tr('alerts.when')}{nextText && <span class="sub mono">{nextText}</span>}</span>
              <select class="inline-select" value={String(p.jumuahReminderMinutes)} aria-label={tr('alerts.whenLeave', { friday })}
                onChange={(e) => { const v = parseInt((e.target as HTMLSelectElement).value, 10); store.update((x) => { x.jumuahReminderMinutes = v }) }}>
                {JUMUAH_LEAVE_CHOICES.filter((v) => v > 0).map((v) => <option value={String(v)}>{leaveChoiceLabel(v)}</option>)}
              </select>
            </label>
            {sg && (
              <label class="item">
                <span class="label">{tr('jumuah.session')}<span class="sub">{tr('jumuah.sessionSub', { dhuhr: s.name('dhuhr'), time: twoPM })}</span></span>
                <select class="inline-select" value={p.jumuahSession} aria-label={tr('jumuah.sessionAria', { friday })}
                  onChange={(e) => { const v = (e.target as HTMLSelectElement).value as JumuahSession; store.update((x) => { x.jumuahSession = v }) }}>
                  <option value="first">{tr('jumuah.first')}</option>
                  <option value="second">{tr('jumuah.second')}</option>
                </select>
              </label>
            )}
          </div>
        </section>
      )}
      <p class="group-foot">
        {tr('jumuah.foot', { from: firstFrom })}
        {sg && ` ${tr('jumuah.footSg')}`}
        {` ${tr('jumuah.footWho', { friday, dhuhr: s.name('dhuhr') })}`}
      </p>
    </Sheet>
  )
}

/** Check my phone, on the web: what the browser allows, and what only the phone app can do. */
function CheckPage({ back }: { back: () => void }) {
  const s = useStore()
  const [, refresh] = useState(0)
  const support = alertSupport()
  const perm = permission()
  const app = phoneAppOffer()
  const notifyFriday = fridayMode(s.prefs) === 'notify'
  const Row = ({ ok, title, sub, children }: { ok: boolean; title: string; sub?: string; children?: preact.ComponentChildren }) => (
    <div class="item check-row">
      <span class={`check-dot ${ok ? 'ok' : 'warn'}`} aria-hidden="true">{ok ? <Check size={13} /> : '!'}</span>
      <span class="label">{title}{sub && <span class="sub">{sub}</span>}{children}</span>
    </div>
  )
  return (
    <Sheet title={tr('alerts.checkTitle')} full>
      <BackBar back={back} />
      <TestStep />
      <section>
        <div class="group">
          {support === 'supported' && perm === 'granted' && <Row ok title={tr('alerts.allowed')} />}
          {support === 'supported' && perm !== 'granted' && (
            <Row ok={false} title={perm === 'denied' ? tr('alerts.blockedShort') : tr('alerts.notAllowedYet')}
              sub={perm === 'denied' ? tr('alerts.allowHow') : undefined}>
              {perm !== 'denied' && <button class="pill-btn check-fix" onClick={() => void requestPermission().then(() => refresh((x) => x + 1))}>{tr('alerts.allowButton')}</button>}
            </Row>
          )}
          {support === 'needs-install' && (
            <Row ok={false} title={tr('alerts.addHome')} sub={tr('alerts.addHomeSub')}>
              <button class="pill-btn check-fix" onClick={() => openSheet({ kind: 'install' })}>{tr('alerts.showMe')}</button>
            </Row>
          )}
          {support === 'unsupported' && <Row ok={false} title={tr('alertsHelp.cant')} />}
          {!isDesktopApp() && <Row ok={false} title={tr('alerts.stayOpen')} sub={tr('alerts.stayOpenSub')} />}
          <Row ok={false} title={tr('alerts.silent')} sub={tr('alerts.silentSub')} />
          {notifyFriday && (
            <Row ok={false} title={tr('alerts.fridayIsNotify', { friday: prayerName('dhuhr', s.naming, true) })} sub={tr('alerts.makeAlarmSub')}>
              <button class="pill-btn check-fix" onClick={() => store.update((x) => setFridayMode(x, 'alarm'))}>{tr('alerts.makeAlarm')}</button>
            </Row>
          )}
        </div>
      </section>
      {app && (
        <section>
          <div class="group">
            <a class="item" href={app.href} target="_blank" rel="noopener">
              <Smartphone size={20} /><span class="label">{app.title}<span class="sub">{tr('alerts.appSub')}</span></span><ChevronRight size={16} class="secondary" />
            </a>
          </div>
        </section>
      )}
    </Sheet>
  )
}

type HearPhase = 'start' | 'coming' | 'saw' | 'heard' | 'good' | 'noSound' | 'noBanner' | 'blocked'
type HearReason = { id: string; title: string; steps: string[]; tip?: string }

const SOUND_REASONS = (): HearReason[] => [
  { id: 'silent', title: tr('hear.aSilent'), steps: [tr('hear.aSilentS1'), tr('hear.aSilentS2')], tip: tr('hear.rSilentTip') },
  { id: 'dnd', title: tr('hear.aDnd'), steps: [tr('hear.aDndS1'), tr('hear.aDndS2')], tip: tr('hear.rFocusTip') },
]
const BANNER_REASONS = (): HearReason[] => [
  { id: 'dnd', title: tr('hear.aDnd'), steps: [tr('hear.aDndS1'), tr('hear.aDndS2')], tip: tr('hear.rFocusTip') },
]

/** Make sure you hear it: send a real test, ask what happened one question at a time, and walk
 *  through the usual reasons when there was no banner or no sound. Test again is always one tap away. */
function TestStep() {
  const [phase, setPhase] = useState<HearPhase>('start')
  const [seconds, setSeconds] = useState(4)
  const [open, setOpen] = useState<string | null>(null)
  const run = useRef(0)
  useEffect(() => () => { run.current++ }, [])

  const begin = () => {
    const mine = ++run.current
    setOpen(null)
    setSeconds(4)
    setPhase('coming')
    void testAlert().then(async (r) => {
      if (mine !== run.current) return
      if (r === 'blocked') { setPhase('blocked'); return }
      for (let n = 4; n > 0; n--) {
        await new Promise((res) => setTimeout(res, 1000))
        if (mine !== run.current) return
        setSeconds(n - 1)
      }
      setPhase('saw')
    })
  }
  const restart = <button class="pill-btn quiet test-card-btn" onClick={begin}>{tr('hear.restart')}</button>
  const step = (n: number) => <span class="sub"><b>{tr('hear.stepN', { n }).toUpperCase()}</b></span>
  const reasons = (list: HearReason[]) => list.map((r, i) => {
    const isOpen = open === r.id
    return (
      <div key={r.id} class="hear-reason">
        <button class="hear-reason-head" aria-expanded={isOpen} onClick={() => setOpen(isOpen ? null : r.id)}>
          <span class="hear-reason-n" aria-hidden="true">{i + 1}</span>
          <b>{r.title}</b>
        </button>
        {isOpen && (
          <div class="hear-reason-body">
            <ol>{r.steps.map((s) => <li key={s}>{s}</li>)}</ol>
            {r.tip && <span class="sub">{r.tip}</span>}
            <button class="check-card-btn test-card-btn" onClick={begin}>{tr('hear.didThis')}</button>
          </div>
        )}
      </div>
    )
  })
  const yesNo = (yes: string, onYes: () => void, onNo: () => void) => (
    <div class="test-ask-row">
      <button class="pill-btn quiet on" onClick={onYes}>{yes}</button>
      <button class="pill-btn quiet" onClick={onNo}>{tr('alerts.nfNo')}</button>
    </div>
  )
  return (
    <div class="glass card test-card">
      {phase === 'start' && (<>
        {step(1)}
        <b>{tr('hear.sendTitle')}</b>
        <span class="sub">{tr('hear.sendSub')}</span>
        <button class="check-card-btn test-card-btn" onClick={begin}>{tr('settings.testAlert')}</button>
      </>)}
      {phase === 'blocked' && (<>
        <span class="sub test-card-msg" role="status">{tr('test.blocked')}</span>
        <button class="check-card-btn test-card-btn" onClick={begin}>{tr('hear.testAgain')}</button>
      </>)}
      {phase === 'coming' && (<>
        {step(1)}
        <b role="status">{tr('hear.comingTitle', { n: seconds })}</b>
        <span class="sub">{tr('hear.comingSub')}</span>
        <button class="pill-btn quiet test-card-btn" onClick={() => { run.current++; setPhase('start') }}>{tr('hear.restart')}</button>
      </>)}
      {phase === 'saw' && (<>
        {step(2)}
        <b>{tr('hear.sawTitle')}</b>
        <span class="sub">{tr('hear.sawSub')}</span>
        {yesNo(tr('hear.yesSaw'), () => setPhase('heard'), () => { setOpen('dnd'); setPhase('noBanner') })}
        {restart}
      </>)}
      {phase === 'heard' && (<>
        {step(3)}
        <b>{tr('hear.heardTitle')}</b>
        <span class="sub">{tr('hear.heardSub')}</span>
        {yesNo(tr('hear.yesHeard'), () => setPhase('good'), () => { setOpen('silent'); setPhase('noSound') })}
        {restart}
      </>)}
      {phase === 'good' && (<>
        <span class="sub" role="status">{tr('hear.allGood')}</span>
        <button class="pill-btn quiet test-card-btn" onClick={begin}>{tr('hear.testAgain')}</button>
      </>)}
      {(phase === 'noSound' || phase === 'noBanner') && (<>
        <b>{phase === 'noSound' ? tr('hear.noSoundTitle') : tr('hear.noAlertTitle')}</b>
        <span class="sub">{phase === 'noSound' ? tr('hear.noSoundSub') : tr('hear.noAlertSub')}</span>
        {reasons(phase === 'noSound' ? SOUND_REASONS() : BANNER_REASONS())}
        {phase === 'noBanner' && <span class="sub" role="status">{tr('alerts.nfNoBannerAndroid')}</span>}
        {restart}
      </>)}
    </div>
  )
}

const ALL_WORDS: Record<AllLevel, { name: () => string; desc: () => string }> = {
  off: { name: () => tr('alerts.modeOff'), desc: () => tr('all.offDesc') },
  notify: { name: () => tr('all.notifyName'), desc: () => tr('all.notifyDesc') },
  azan: { name: () => tr('all.azanName'), desc: () => tr('all.azanDesc') },
  alarm: { name: () => tr('alerts.modeAlarm'), desc: () => tr('all.alarmDesc') },
}

/** Set for all prayers: one level and an optional early reminder, applied to the five prayers. */
function AllPage({ back }: { back: () => void }) {
  const s = useStore()
  const p = s.prefs
  const levels = ALL_LEVELS.filter((l) => l !== 'azan' || azanAvailable())
  const [level, setLevel] = useState<AllLevel>((() => { const c = alertChoice(p, 'dhuhr', azanAvailable()); return c === 'alarm' ? 'alarm' : c === 'azan' ? 'azan' : c === 'notify' ? 'notify' : 'off' })())
  const [early, setEarly] = useState<string>('keep')
  const fajrOwn = p.wakeUp != null
  const [fajrToo, setFajrToo] = useState(!fajrOwn)
  const [done, setDone] = useState(false)
  const apply = async () => {
    // The early reminder choice is only shown for Notification and Short azan, so it only counts there.
    const mins = (level === 'notify' || level === 'azan') && early !== 'keep' ? parseInt(early, 10) : null
    store.update((x) => applyToAllFive(x, level, mins, fajrToo))
    if (level === 'off') { stopAlarm(); setDone(true); return }
    if (alertSupport() === 'supported' && !(await requestPermission())) { openSheet({ kind: 'alerts-help' }); return }
    setDone(true)
  }
  return (
    <Sheet title={tr('all.row')} full>
      <BackBar back={back} label={tr('alerts.doorAlerts')} />
      <section>
        <h2 class="group-title">{tr('all.step1')}</h2>
        <div class="group">
          {levels.map((l) => (
            <button class="item choice" aria-pressed={level === l} onClick={() => { setLevel(l); setDone(false) }}>
              <span class="label">{ALL_WORDS[l].name()}<span class="sub">{ALL_WORDS[l].desc()}</span></span>
              <Check size={18} class="choice-tick" style={{ opacity: level === l ? 1 : 0 }} />
            </button>
          ))}
        </div>
        <p class="group-foot">{tr('all.iphoneNote')}</p>
        {(level === 'azan' || level === 'notify') && <p class="group-foot">{tr('all.azanFoot')}</p>}
      </section>
      {level !== 'off' && level !== 'alarm' && (
        <section>
          <h2 class="group-title">{tr('all.step2')}</h2>
          <div class="group">
            <label class="item">
              <span class="label">{tr('early.row')}</span>
              <select class="inline-select" value={early} aria-label={tr('all.step2')} onChange={(e) => { setEarly((e.target as HTMLSelectElement).value); setDone(false) }}>
                <option value="keep">{tr('all.keep')}</option>
                <option value="0">{tr('alerts.modeOff')}</option>
                {REMINDER_CHOICES.map((m) => <option value={String(m)}>{tr('common.minBefore', { n: m })}</option>)}
              </select>
            </label>
          </div>
        </section>
      )}
      {fajrOwn && (
        <section>
          <div class="group">
            <ToggleItem label={tr('all.fajrToo', { name: s.name('fajr') })} sub={tr('all.fajrTooSub')} on={fajrToo} onChange={(v) => { setFajrToo(v); setDone(false) }} />
          </div>
        </section>
      )}
      <section>
        <div class="group">
          <button class="item all-five-btn" onClick={() => void apply()}>
            {done ? <CircleCheck size={20} /> : <BellRing size={20} />}
            <span class="label">{done ? tr('all.applied') : tr('all.apply')}</span>
          </button>
        </div>
      </section>
    </Sheet>
  )
}

function awayWord(n: number): string {
  return n === 60 ? tr('early.hour') : tr('early.min', { n })
}

/** Which reminder's timeline is open on the Reminders page. One at a time, so the page stays calm. */
type ReminderPreview = 'end' | 'nudge' | 'away'

/**
 * Reminders: Before time ends, If I haven't ticked it, When I am away from home, then Fun reminders.
 * The first three each have See it, a small drawing of where the reminder lands in today's Asar time.
 */
function EarlyPage({ back, openFun }: { back: () => void; openFun: () => void }) {
  const s = useStore()
  const p = s.prefs
  const away = isAway(p.home, p.homeConfirmed, s.activePlace)
  const on = p.awayReminder || p.reminderMinutesBefore > 0
  const num = (e: Event) => parseInt((e.target as HTMLSelectElement).value, 10)
  const [open, setOpen] = useState<ReminderPreview | null>(null)
  const seeIt = (kind: ReminderPreview) => {
    const isOpen = open === kind
    return <button class="see-it" aria-expanded={isOpen} onClick={() => setOpen(isOpen ? null : kind)}>{isOpen ? tr('settings.hidePreview') : tr('settings.seeIt')}</button>
  }
  const preview = (kind: ReminderPreview) => open === kind && <div class="look-preview"><ReminderTimeline kind={kind} /></div>
  // A switch with its short line and See it, like the switches on Settings, Text and time.
  const seeItSwitch = (kind: ReminderPreview, label: string, sub: string, value: boolean, onChange: (v: boolean) => void) => (
    <>
      <div class="item">
        <span class="label">{label}<span class="sub">{sub}</span>{seeIt(kind)}</span>
        <Switch on={value} onChange={onChange} label={label} />
      </div>
      {preview(kind)}
    </>
  )
  return (
    <Sheet title={tr('alerts.doorReminders')} full>
      <BackBar back={back} />
      <h2 class="group-title">{tr('alerts.endReminder')}</h2>
      <section>
        <div class="group">
          {END_PRAYERS.map((prayer) => (
            <label class="item">
              <span class="label">{s.name(prayer)}</span>
              <select class="inline-select" value={String(p.endMinutes[prayer] ?? 0)} aria-label={`${tr('alerts.endReminder')}, ${s.name(prayer)}`}
                onChange={(e) => { const v = num(e); store.update((x) => { x.endMinutes = { ...x.endMinutes, [prayer]: v } }); if (v > 0) void ask() }}>
                <option value="0">{tr('common.off')}</option>
                {endChoicesFor(prayer).map((m) => <option value={String(m)}>{prayer === 'isha' ? tr('alerts.endBeforeSubuh', { name: s.name('fajr') }) : tr('common.minBefore', { n: m })}</option>)}
              </select>
            </label>
          ))}
        </div>
        <div class="group-foot reminder-foot">{tr('alerts.endReminderSub')}{' '}{seeIt('end')}</div>
        {preview('end')}
      </section>

      {p.trackerEnabled && (
        <section>
          <div class="group">
            {seeItSwitch('nudge', tr('settings.nudge'), tr('alerts.nudgeSub', { name: s.name('isha') }), p.windowNudge,
              (v) => store.update((x) => { x.windowNudge = v }))}
          </div>
        </section>
      )}

      <section>
        <div class="group">
          <ToggleItem label={tr('early.master')} sub={tr('early.masterSub')} on={on}
            onChange={(v) => { store.update((x) => { x.awayReminder = v; if (!v) x.reminderMinutesBefore = 0 }); if (v) void ask() }} />
        </div>
      </section>
      {on && (
        <>
          <h2 class="group-title">{tr('early.awayHead')}</h2>
          <section>
            <div class="group">
              {seeItSwitch('away', tr('early.awaySwitch'), tr('early.awaySwitchSub'), p.awayReminder,
                (v) => { store.update((x) => { x.awayReminder = v }); if (v) void ask() })}
              {p.home && p.homeConfirmed && (
                <button class="item" onClick={() => openSheet({ kind: 'places', forHome: true })}>
                  <span class="label">{tr('early.home')}<span class="sub">{p.home.name}</span></span>
                  <ChevronRight size={18} />
                </button>
              )}
            </div>
            {!p.home && <p class="group-foot">{tr('early.noHome')}</p>}
            <HomeQuestion />
            {p.awayReminder && p.homeConfirmed && <p class="group-foot">{away ? tr('early.openAway') : tr('early.openHome')}</p>}
          </section>
          {p.awayReminder && (
            <>
              <h2 class="group-title">{tr('early.howEarly')}</h2>
              <section>
                <div class="group">
                  {AWAY_PRAYERS.map((prayer) => (
                    <label class="item">
                      <span class="label">{s.name(prayer)}</span>
                      <select class="inline-select" value={String(p.awayMinutes[prayer] ?? 0)} aria-label={s.name(prayer)}
                        onChange={(e) => { const v = num(e); store.update((x) => { x.awayMinutes = { ...x.awayMinutes, [prayer]: v } }) }}>
                        <option value="0">{tr('common.off')}</option>
                        {AWAY_CHOICES.map((m) => <option value={String(m)}>{awayWord(m)}</option>)}
                      </select>
                    </label>
                  ))}
                </div>
                <p class="group-foot">{tr('early.howEarlyFoot')}</p>
              </section>
            </>
          )}
          <h2 class="group-title">{tr('early.atHomeHead')}</h2>
          <section>
            <div class="group">
              <label class="item">
                <span class="label">{tr('alerts.headsUp')}<span class="sub">{tr('early.atHomeSub')}</span></span>
                <select class="inline-select" value={String(p.reminderMinutesBefore)} aria-label={tr('alerts.headsUp')}
                  onChange={(e) => { const v = num(e); store.update((x) => { x.reminderMinutesBefore = v }); if (v > 0) void ask() }}>
                  <option value="0">{tr('common.off')}</option>
                  {REMINDER_CHOICES.map((m) => <option value={String(m)}>{tr('common.minBefore', { n: m })}</option>)}
                </select>
              </label>
            </div>
          </section>
        </>
      )}

      <p class="group-foot">{tr('early.privacy')}</p>

      <h2 class="group-title">{tr('alerts.extras')}</h2>
      <section>
        <div class="group">
          <button class="item" onClick={openFun}>
            <span class="label">{tr('settings.funReminders')}</span>
            <span class="secondary">{funLabel(p.funReminders)}</span>
            <ChevronRight size={18} />
          </button>
        </div>
      </section>
    </Sheet>
  )
}

/** Fun reminders, opened from Reminders. */
function FunPage({ back }: { back: () => void }) {
  return (
    <Sheet title={tr('settings.funReminders')} full>
      <BackBar back={back} label={tr('alerts.doorReminders')} />
      <FunRemindersPage />
    </Sheet>
  )
}

/**
 * See it on the Reminders page: today's Asar time as a bar from Asar to Maghrib, and a pin where
 * this reminder lands. Away from home shows two pins before Asar begins, at home and away.
 * Only a drawing; what is scheduled is decided in services/notifications.ts.
 */
function ReminderTimeline({ kind }: { kind: ReminderPreview }) {
  const s = useStore()
  const now = useNow(60_000)
  const day = s.day(now)
  if (!day) return null
  const p = s.prefs
  const MIN = 60_000
  const start = day.times.asr
  const end = day.times.maghrib
  const asr = s.name('asr', start)
  const maghrib = s.name('maghrib', end)
  type Pin = { at: number; label: string; hollow?: boolean }
  const pins: Pin[] = kind === 'end' ? [{ at: end - ((p.endMinutes.asr ?? 0) || 20) * MIN, label: tr('alerts.seeThis') }]
    : kind === 'nudge' ? [{ at: end - 30 * MIN, label: tr('alerts.seeThis') }]
    : [
      { at: start - ((p.awayMinutes.asr ?? 0) || 30) * MIN, label: tr('alerts.seeAway') },
      { at: start - p.reminderMinutesBefore * MIN, label: tr('alerts.seeHome'), hollow: true },
    ]
  // Away from home: the bar starts a little before the earliest pin, so both fit.
  const first = Math.min(start, ...pins.map((x) => x.at))
  const left = kind === 'away' ? first - Math.max(5 * MIN, (end - first) * 0.04) : start
  const pct = (t: number) => Math.max(0, Math.min(100, ((t - left) / (end - left)) * 100))
  // Labels near an edge grow inward, so none is cut off.
  const anchor = (x: number) => (x < 25 ? 'start' : x > 75 ? 'end' : 'mid')
  const rows = pins.length
  const label = `${pins.map((x) => `${x.label}, ${s.formatted(x.at)}`).join('. ')}. ${tr('widget.range', { from: `${asr} ${s.formatted(start)}`, to: `${maghrib} ${s.formatted(end)}` })}`
  return (
    <div class="look-preview-card reminder-timeline" role="img" aria-label={label}>
      <div class="rt-labels" aria-hidden="true" style={{ height: `${rows * 20}px` }}>
        {pins.map((x, i) => (
          <span class={`rt-pin-label rt-${anchor(pct(x.at))}`} style={{ left: `${pct(x.at)}%`, top: `${i * 20}px` }}>
            <b>{x.label}</b> <span class="mono">{s.formatted(x.at)}</span>
          </span>
        ))}
      </div>
      <div class="rt-bar" aria-hidden="true">
        <span class="rt-window" style={{ left: `${pct(start)}%` }} />
        {pins.map((x, i) => <span class="rt-stem" style={{ left: `${pct(x.at)}%`, height: `${(rows - i - 1) * 20 + 12}px` }} />)}
        {pins.map((x) => <span class={`rt-pin ${x.hollow ? 'hollow' : ''}`} style={{ left: `${pct(x.at)}%` }} />)}
      </div>
      <div class="rt-ends" aria-hidden="true">
        <span class={`rt-end-label rt-${anchor(pct(start))}`} style={{ left: `${pct(start)}%` }}>{asr} <span class="mono">{s.formatted(start)}</span></span>
        <span class="rt-end-label rt-end" style={{ left: '100%' }}>{maghrib} <span class="mono">{s.formatted(end)}</span></span>
      </div>
    </div>
  )
}
