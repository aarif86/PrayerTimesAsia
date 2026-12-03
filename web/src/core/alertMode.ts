import { AWAY_CHOICES } from './away'
import { OBLIGATORY, type Prayer } from './prayer'
import type { PrayerAlarmTiming, WakeUpTiming } from './wakeup'

/**
 * One choice per prayer in "Alerts and alarms": Off, Notify or Alarm.
 * Same rules in ios Core/AlertMode.swift and android core AlertMode.kt.
 *
 * Nothing new is saved. The choice is read from the settings the app already had:
 * Notify is a prayer in notifyPrayers (with notificationsEnabled), Alarm is that
 * prayer's alarm (wakeUp for Subuh). A prayer can have an alarm and a notification
 * when it begins, which the Alarm page shows as "Notification too".
 */
export type AlertMode = 'off' | 'notify' | 'alarm'
export const ALERT_MODES: readonly AlertMode[] = ['off', 'notify', 'alarm']

/** The settings this reads and changes, so tests can pass a plain object. */
export interface AlertPrefs {
  notificationsEnabled: boolean
  notifyPrayers: Prayer[]
  reminderMinutesBefore: number
  wakeUp: WakeUpTiming | null
  dhuhrAlarm: PrayerAlarmTiming | null
  asrAlarm: PrayerAlarmTiming | null
  maghribAlarm: PrayerAlarmTiming | null
  ishaAlarm: PrayerAlarmTiming | null
  jumuahReminderMinutes: number
  jumuahLeaveAlarm: boolean
  azanSound?: boolean
  /** Prayers whose notification stays quiet (a Notification, not the Azan) while the azan is on for the others. */
  quietPrayers?: Prayer[]
  awayMinutes?: Record<string, number>
}

/**
 * The three words people see, plus Off: Azan, Notification, Alarm. Azan and Notification are
 * both a notification at prayer time, one with the call to prayer and one quiet. Same rules as
 * ios AlertChoice. Nothing new is saved except quietPrayers (the prayers kept quiet).
 */
export type AlertChoice = 'azan' | 'notify' | 'alarm' | 'off'

/** Syuruk only says Subuh has ended, so it has no azan and no alarm. Azan is for the five prayers. */
export function choicesFor(prayer: Prayer, azanAvailable = true): AlertChoice[] {
  if (prayer === 'sunrise') return ['notify', 'off']
  return [...(azanAvailable ? ['azan' as const] : []), 'notify', 'alarm', 'off']
}

/** Does this prayer's notification play the azan? Needs the azan switch on and the prayer not kept quiet. */
export function azanPlays(p: AlertPrefs, prayer: Prayer): boolean {
  return !!p.azanSound && prayer !== 'sunrise' && !(p.quietPrayers ?? []).includes(prayer)
}

export function alertChoice(p: AlertPrefs, prayer: Prayer, azanAvailable = true): AlertChoice {
  const m = alertMode(p, prayer)
  if (m !== 'notify') return m
  return azanPlays(p, prayer) && azanAvailable ? 'azan' : 'notify'
}

/** Azan, Notification, Alarm or Off for one prayer. Azan and Notification change only this prayer. */
export function setAlertChoice(p: AlertPrefs, prayer: Prayer, choice: AlertChoice): void {
  if (choice === 'off' || choice === 'alarm') { setAlertMode(p, prayer, choice); return }
  setAlertMode(p, prayer, 'notify')
  const quiet = new Set(p.quietPrayers ?? [])
  if (choice === 'notify') {
    if (p.azanSound) quiet.add(prayer)
  } else {
    // The azan was off for the whole app: turning it on must not switch it on for the other prayers.
    if (!p.azanSound) { for (const x of PRAYER_LIST) quiet.add(x); p.azanSound = true }
    quiet.delete(prayer)
  }
  p.quietPrayers = PRAYER_LIST.filter((x) => quiet.has(x))
}

const PRAYER_LIST: Prayer[] = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha']

/** Syuruk is only a note that Subuh has ended: no alarm for it. */
export function modesFor(prayer: Prayer): AlertMode[] {
  return prayer === 'sunrise' ? ['off', 'notify'] : ['off', 'notify', 'alarm']
}

export function hasAlarm(p: AlertPrefs, prayer: Prayer): boolean {
  switch (prayer) {
    case 'fajr': return p.wakeUp != null
    case 'dhuhr': return p.dhuhrAlarm != null
    case 'asr': return p.asrAlarm != null
    case 'maghrib': return p.maghribAlarm != null
    case 'isha': return p.ishaAlarm != null
    default: return false
  }
}

/** A notification when the prayer begins. */
export function notifies(p: AlertPrefs, prayer: Prayer): boolean {
  return p.notificationsEnabled && p.notifyPrayers.includes(prayer)
}

export function alertMode(p: AlertPrefs, prayer: Prayer): AlertMode {
  if (hasAlarm(p, prayer)) return 'alarm'
  return notifies(p, prayer) ? 'notify' : 'off'
}

function setAlarm(p: AlertPrefs, prayer: Prayer, on: boolean): void {
  switch (prayer) {
    case 'fajr': p.wakeUp = on ? (p.wakeUp ?? 'atFajr') : null; break
    case 'dhuhr': p.dhuhrAlarm = on ? (p.dhuhrAlarm ?? 'atStart') : null; break
    case 'asr': p.asrAlarm = on ? (p.asrAlarm ?? 'atStart') : null; break
    case 'maghrib': p.maghribAlarm = on ? (p.maghribAlarm ?? 'atStart') : null; break
    case 'isha': p.ishaAlarm = on ? (p.ishaAlarm ?? 'atStart') : null; break
  }
}

/** Turn the notification when a prayer begins on or off, leaving its alarm alone. */
export function setNotify(p: AlertPrefs, prayer: Prayer, on: boolean): void {
  if (on) {
    // Alerts were never turned on: the old list (all five) was only a default, so start from this one prayer.
    if (!p.notificationsEnabled) { p.notificationsEnabled = true; p.notifyPrayers = [] }
    if (!p.notifyPrayers.includes(prayer)) p.notifyPrayers = [...p.notifyPrayers, prayer]
  } else {
    p.notifyPrayers = p.notifyPrayers.filter((x) => x !== prayer)
  }
}

/**
 * Change one prayer. Off clears both. Notify clears the alarm. Alarm keeps a
 * notification the prayer already had, so a 30 min tahajjud alarm still leaves the
 * Subuh notification at Subuh. An alarm at the very start takes its place anyway.
 */
export function setAlertMode(p: AlertPrefs, prayer: Prayer, mode: AlertMode): void {
  if (mode === 'off') { setAlarm(p, prayer, false); setNotify(p, prayer, false); return }
  if (mode === 'notify') { setAlarm(p, prayer, false); setNotify(p, prayer, true); return }
  if (prayer === 'sunrise') { setNotify(p, prayer, true); return }
  setAlarm(p, prayer, true)
}

/** All five main prayers are on Notify (no Off, no Alarm). Sunrise does not count. */
export function allFiveNotify(p: AlertPrefs): boolean {
  return OBLIGATORY.every((x) => alertMode(p, x) === 'notify')
}

/**
 * "Notify me for all 5 prayers": every main prayer that is Off goes to Notify.
 * A prayer on Alarm stays on Alarm. Sunrise is not touched.
 */
export function notifyAllFive(p: AlertPrefs): void {
  // Alerts were never turned on: an old saved list is only a leftover, so start clean (same as setNotify).
  if (!p.notificationsEnabled) { p.notificationsEnabled = true; p.notifyPrayers = [] }
  for (const x of OBLIGATORY) if (!p.notifyPrayers.includes(x)) p.notifyPrayers = [...p.notifyPrayers, x]
}

/** What "Set for all prayers" can do: Off, Notification, Short azan (a notification that plays it) or Alarm. */
export type AllLevel = 'off' | 'notify' | 'azan' | 'alarm'
export const ALL_LEVELS: readonly AllLevel[] = ['off', 'notify', 'azan', 'alarm']

/**
 * "Set for all prayers": one choice for the five main prayers at once.
 * Sunrise and Jumu'ah are not touched. Short azan is a notification, and the
 * azan sound is one setting for the whole app, so Notification turns it off and
 * Short azan turns it on. Fajr (Subuh) is left alone when includeFajr is false,
 * so a Fajr alarm someone set up carefully is never replaced by accident.
 * early: minutes for the single early reminder, or null to leave it as it is.
 */
export function applyToAllFive(p: AlertPrefs, level: AllLevel, early: number | null, includeFajr = true): void {
  for (const x of OBLIGATORY) {
    if (x === 'fajr' && !includeFajr) continue
    setAlertMode(p, x, level === 'azan' ? 'notify' : level)
  }
  if (level === 'notify') p.azanSound = false
  // A Fajr left alone keeps its own quiet choice.
  if (level === 'azan') { p.azanSound = true; p.quietPrayers = includeFajr ? [] : (p.quietPrayers ?? []).filter((x) => x === 'fajr') }
  if (early !== null) {
    p.reminderMinutesBefore = early
    // Away from home the app uses its own minutes for each prayer, so they follow the same choice.
    // A Fajr that has an alarm keeps its own (Off), so the two never ring together.
    const away = early === 0 ? 0 : AWAY_CHOICES.reduce((best, c) => (Math.abs(c - early) < Math.abs(best - early) ? c : best), AWAY_CHOICES[0] as number)
    const next = { ...(p.awayMinutes ?? {}) }
    for (const x of OBLIGATORY) {
      if (x === 'fajr' && (!includeFajr || hasAlarm(p, 'fajr'))) continue
      next[x] = away
    }
    p.awayMinutes = next
  }
}

/** The bell on the Prayer screen: Off, then Azan, Notification, Alarm, then Off again. */
export function nextAlertChoice(p: AlertPrefs, prayer: Prayer, azanAvailable = true): AlertChoice {
  const order: AlertChoice[] = ['off', ...choicesFor(prayer, azanAvailable).filter((c) => c !== 'off')]
  return order[(order.indexOf(alertChoice(p, prayer, azanAvailable)) + 1) % order.length]
}

/** The bell on the Prayer screen: Off, then Notify, then Alarm, then Off again. */
export function nextAlertMode(p: AlertPrefs, prayer: Prayer): AlertMode {
  const modes = modesFor(prayer)
  return modes[(modes.indexOf(alertMode(p, prayer)) + 1) % modes.length]
}

/** Leave for Jumaat, the Friday row: Off, Notify or Alarm, 30 min before unless already set. */
export function fridayMode(p: AlertPrefs): AlertMode {
  if (p.jumuahReminderMinutes <= 0) return 'off'
  return p.jumuahLeaveAlarm ? 'alarm' : 'notify'
}

export const DEFAULT_FRIDAY_MINUTES = 30

export function setFridayMode(p: AlertPrefs, mode: AlertMode): void {
  if (mode === 'off') { p.jumuahReminderMinutes = 0; p.jumuahLeaveAlarm = false; return }
  if (p.jumuahReminderMinutes <= 0) p.jumuahReminderMinutes = DEFAULT_FRIDAY_MINUTES
  p.jumuahLeaveAlarm = mode === 'alarm'
}

/**
 * The one case the single screen could not show truthfully: "Reminder before
 * prayer" on while "Prayer time alerts" was off. Those people were told before each
 * prayer, so the screen shows those prayers as Notify and they now also get the
 * notification at the time. Run on every load; it does nothing a second time.
 */
export function unifyAlerts(p: AlertPrefs): void {
  if (!p.notificationsEnabled && p.reminderMinutesBefore > 0 && p.notifyPrayers.length > 0) p.notificationsEnabled = true
}
