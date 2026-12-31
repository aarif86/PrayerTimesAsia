import type { JoinChoice } from '../core/musafir'
import { JOIN_CHOICES } from '../core/musafir'
import { unifyAlerts } from '../core/alertMode'
import { FUN_MODES, STYLES, cleanPets, cleanPicks, mixFromFun, type FunMode } from '../core/funLines'
import type { ExtraAlerts } from '../core/extraAlerts'
import { JUMUAH_LEAVE_CHOICES, snapLeaveMinutes, type JumuahSession } from '../core/jumuahLeave'
import { TARAWIH_RAKAAT } from '../core/tarawih'
import type { MasjidLink } from '../core/masjidLink'
import type { Place } from '../core/place'
import type { Coordinates } from '../core/engine'
import type { ShareNudge } from '../core/shareNudge'
import type { FastMark } from '../core/ramadanContent'
import { SEASON_PREVIEWS, type SeasonPreview } from '../core/season'
import { NAMING_STYLES, OBLIGATORY, PRAYERS, type AsrSchool, type NamingStyle, type Prayer } from '../core/prayer'
import { cleanAwayMinutes, DEFAULT_AWAY_MINUTES } from '../core/away'
import { cleanEndMinutes, DEFAULT_END_MINUTES } from '../core/endReminder'
import {
  ALARM_SOUNDS, DEFAULT_SAHUR_DAYS, PRAYER_ALARM_TIMINGS, SAHUR_DAYS, SAHUR_TIMINGS, WAKE_UP_TIMINGS,
  type AlarmSound, type PrayerAlarmTiming, type SahurDay, type SahurTiming, type WakeUpTiming,
} from '../core/wakeup'

export type AppLanguage = 'en' | 'ms' | 'jawi' | 'id' | 'ar' | 'ur' | 'bn' | 'tr' | 'fr'
export const APP_LANGUAGES: readonly AppLanguage[] = ['en', 'ms', 'jawi', 'id', 'ar', 'ur', 'bn', 'tr', 'fr']

export type Appearance = 'system' | 'light' | 'dark'
export const APPEARANCES: Appearance[] = ['system', 'light', 'dark']
/** Where the Sections bar sits on bigger screens (laptop, tablet): the arrow on the bar moves it. Phones always keep it at the bottom. */
export const MENU_SIDES = ['auto', 'bottom', 'left', 'right'] as const
export type MenuSide = (typeof MENU_SIDES)[number]

export const APPEARANCE_LABEL: Record<Appearance, string> = {
  system: 'Automatic (follows the sky)', light: 'Light', dark: 'Dark',
}

/** How the Prayer screen shows the day (same order as the iOS TodayStyle). */
export type TodayStyle = 'centre' | 'sunPath' | 'bands' | 'simple' | 'gold'
export const TODAY_STYLES: TodayStyle[] = ['centre', 'sunPath', 'bands', 'simple', 'gold']
export const TODAY_STYLE_LABEL: Record<TodayStyle, string> = {
  centre: 'Centre Dial', sunPath: 'Sun Path', bands: 'Colour Bands', simple: 'Big and Simple', gold: 'Calm Gold',
}

export interface TripStop { countryCode: string; countryName: string; placeName: string; arrived: number }

/**
 * Everything the user chooses, kept in this browser only. `null` overrides mean
 * "automatic for the country I'm in" - the travel-mode behaviour.
 */
export interface Preferences {
  hasOnboarded: boolean
  useGPS: boolean
  manualPlace: Place | null
  savedPlaces: Place[]
  home: Place | null
  /** The user said this is home (or picked it). Until then home is only a guess and Journey asks about it. */
  homeConfirmed: boolean
  methodOverrideID: string | null
  asrOverride: AsrSchool | null
  namingOverride: NamingStyle | null
  /** The language of the app's words. null = from the browser's language (English unless Malay or Indonesian). */
  appLanguageOverride: AppLanguage | null
  use24Hour: boolean
  hijriAdjustment: number
  /** "Match my masjid": minutes per prayer, only used where times are calculated on the device. */
  prayerNudge: Partial<Record<Prayer, number>>
  notificationsEnabled: boolean
  notifyPrayers: Prayer[]
  /** Minutes before each chosen prayer for "Reminder before prayer"; 0 = off. Separate from the alert at the time itself. */
  reminderMinutesBefore: number
  /** Early reminder when the phone is away from the confirmed home (core/away.ts). On by default, 1 hour, Fajr off. */
  awayReminder: boolean
  awayMinutes: Record<string, number>
  /** "Before time ends": minutes before each prayer's time ends for one quiet reminder; 0 = off (core/endReminder.ts). */
  endMinutes: Record<string, number>
  /** Prayer time alerts play the azan (a Subuh azan at Subuh) when the app has the recordings - see services/azan.ts. */
  azanSound: boolean
  /** Prayers whose notification stays quiet (a Notification, not the Azan) while the azan is on for the others. Empty = the azan plays for every notified prayer. */
  quietPrayers: Prayer[]
  /** Full azan instead of the short call (opening takbir only). Fajr always uses the short call. */
  azanFull: boolean
  /** Which azan voice plays (services/azan.ts). Defaults to Al-Aqsa. */
  azanVoice: string
  /** Set once the one-time move from Asim to Al-Aqsa (30 Nov 2026) has been done. */
  azanAqsaDefault: boolean
  musafirThresholdKm: number
  jakimZoneOverride: string | null
  lastCountryCode: string | null
  arrivedAt: number | null
  /** Where the current stay began, so a trip of the travel distance from here (Makkah to Taif) starts a new stay count. Home never changes. */
  stayFrom: Coordinates | null
  arrivalBannerDismissed: boolean
  /** The big "Musafir" line was closed for this trip; the luggage button stays with the other buttons. Reset on each new arrival. */
  musafirChipDismissed: boolean
  /** "I will stay longer than the travel days here": ends the concession for this trip. Reset on each new arrival. */
  stayLonger: boolean
  /** Was a traveller last time we checked, so coming home can say Welcome home once. */
  wasTraveller: boolean
  /** How a traveller joins Zohor with Asar and Maghrib with Isyak. Fewer alerts when early or later is chosen. */
  joinChoice: JoinChoice
  /** Long summer days notes closed, one per place and summer (core/longDays.ts longDaysKey). Stays on this device. */
  longDaysClosed: string[]
  /** "Your times follow another country" notes closed, one per method and country ("jakim>SG"). Stays on this device. */
  sourceAwayClosed: string[]
  trip: TripStop[]
  trackerEnabled: boolean
  prayedLog: Record<string, Prayer[]>
  excusedDays: string[]
  /** "yyyy-MM-dd" the tracker was paused (haid, nifas, illness); every day from then until it is ended counts as excused. */
  trackerPausedSince: string | null
  /** When each prayer was ticked (ms), by day. Only used to show the small "6:15 AM" after the tick. */
  prayedAt: Record<string, Partial<Record<Prayer, number>>>
  /** Sunnah rawatib ticked, by day: ids like "fajr-before" (core/sunnah.ts). Kept apart from prayedLog so the streak and the Ramadan count only ever see the five. */
  sunnahLog: Record<string, string[]>
  /** The quiet sunnah line under each prayer when Show more is open. */
  showSunnah: boolean
  /** The small next-prayer line at the top of the other tabs (Qibla, Falak, Masjid, Settings). */
  showNowPill: boolean
  /** The one-time tip under that line ("Tap to go back to Prayer. Touch and hold to hide.") was shown. */
  nowLineTipSeen: boolean
  /** The one-time tip on the Prayer screen ("Prayed Zohor? Tap it to tick it off.") was closed, or a prayer was ticked. */
  tickTipSeen: boolean
  /** Rug threads from days older than the kept history, so the collection never shrinks. See core/rugs.ts. */
  rugArchived: number
  /** Ramadan rug picked to work toward, by Hijri year: {"1448": "ramadan/rawdah-green"}. */
  ramadanPicks: Record<string, string>
  /** Ramadan rugs earned, by Hijri year. Kept on this device like the rest of the tracker. */
  ramadanEarned: Record<string, string>
  /** Fair calendar: the day the count starts ("yyyy-MM-dd"), "" until the tracker is first used. See core/rugs.ts. */
  trackerStart: string
  /** The latest day the clock has shown the tracker, so a clock set back cannot reopen closed days. "" until set. */
  trackerLastSeen: string
  /** From this day on a day weaves at most 5 threads in all. Earlier days keep what they wove. "" until set. */
  fairFrom: string
  /** Earlier prayers made up on a day with "Made up today", by day. */
  madeUpToday: Record<string, number>
  /** Rugs the person picked to weave, in order, by id. Empty until the first pick. */
  rugChosen: string[]
  /** Share cards for happy moments (rug finished, Ramadan rug, 30 and 100 days), by moment. See core/shareNudge.ts. */
  shareNudges: Record<string, ShareNudge>
  /** When a share card was last put in front of the person (ms). */
  shareLastPromptAt: number
  /** Switch for share suggestions in Settings. */
  shareSuggestions: boolean
  /** Moments that were already in the past when this started, so they are never offered. */
  shareBaselined: boolean
  /** Show that time after the tick. Off keeps just the tick. */
  trackerShowTime: boolean
  /** The Subuh alarm; null = off. On the web it rings only while the app is open (or through the calendar file). */
  wakeUp: WakeUpTiming | null
  /** The earlier sahur alarm; null = off. Rings only on `sahurDays`. */
  sahurAlarm: SahurTiming | null
  sahurDays: SahurDay[]
  /** Alarms for the other prayers (null = off), and the sound every alarm plays. */
  dhuhrAlarm: PrayerAlarmTiming | null
  asrAlarm: PrayerAlarmTiming | null
  maghribAlarm: PrayerAlarmTiming | null
  ishaAlarm: PrayerAlarmTiming | null
  alarmSound: AlarmSound
  communityAuthority: string | null
  appearance: Appearance
  todayStyle: TodayStyle
  showOffers: boolean
  musafirEnabled: boolean
  showLocalNames: boolean
  alertsPromptDismissed: boolean
  appPromptDismissed: boolean
  /** The masjid whose iqamah times show on the Prayer screen, from its screen's QR code. */
  myMasjid: MasjidLink | null
  /** Anonymous usage counts (city and country, never coordinates). See services/usage.ts. */
  shareUsage: boolean
  // Ramadan and Syawal
  /** For testers: pretend today is a day in Ramadan or Syawal. Never moved to another phone. */
  seasonPreview: SeasonPreview
  /** "Imsak in 10 minutes" in Ramadan. */
  imsakAlert: boolean
  /** "Time to berbuka" at Maghrib in Ramadan. */
  berbukaAlert: boolean
  /** The last ten nights: a gentle alert at the last third of the night. */
  qiyamAlert: boolean
  /** Off, Notify or Alarm for Dhuha, the middle of the night and the last third (core/extraAlerts.ts). */
  extraAlerts: ExtraAlerts
  /** Ramadan screen: a juz a day to finish the Quran in the month. */
  khatamPlan: boolean
  /** "yyyy-MM-dd" to how that day's fast went (fasted, a reason it was missed, a replaced or Syawal fast). */
  fastLog: Record<string, FastMark>
  /** Days Tarawih was prayed. */
  tarawihLog: string[]
  /** How many rakaat of Tarawih the user prays, for the counter; null until they choose. */
  tarawihRakaat: 8 | 20 | null
  /** Days the day's juz was read. */
  quranLog: string[]
  /** Hijri years zakat fitrah was paid. */
  zakatPaid: number[]
  /** Tracker users: one nudge before a prayer's time runs out, if it isn't ticked. */
  windowNudge: boolean
  /** Alerts go silent (buzz only) between these minutes past midnight; Subuh still rings. */
  quietHours: boolean
  quietFrom: number
  quietTo: number
  /** Every alert buzzes only, never a sound. */
  buzzOnly: boolean
  /** Bigger text everywhere, for older eyes. */
  largeText: boolean
  /** Web only: where the Sections bar sits on bigger screens. */
  menuSide: MenuSide
  /** The moving opening screen. Off goes straight to the app; it still shows the first time. */
  showOpening: boolean
  /** Small quiet touches (a soft glow when the qibla is found, a warm dial at Iftar). Off means none. */
  littleSurprises: boolean
  /** The quick guide (seven swipe cards) was seen or skipped. Settings opens it again. */
  guideShown: boolean
  /** The "You are all set" summary was shown once to a new user. */
  allSetShown: boolean
  /** Fridays: a reminder this many minutes before Jumaat (0 = off). */
  jumuahReminderMinutes: number
  /** Singapore only: leave for the first Jumaat (at Zohor) or the second one some masjids hold from 2 PM. */
  jumuahSession: JumuahSession
  /** The leave reminder rings like the prayer alarms instead of a quiet notification. */
  jumuahLeaveAlarm: boolean
  /** Short hadith and ayat on some screens (see core/hadith.ts). */
  showHadith: boolean
  /** One hadith line under prayer alerts and the Subuh alarm. */
  hadithInAlerts: boolean
  /** Fun reminder lines under prayer alerts (English only): Surprise me, Plain classic or one favourite theme. */
  funReminders: FunMode
  /** How should we remind you (30 Dec 2026). Mix it up on: one of the ticked picks each day. Off: just the first pick. Picks are voices and styles (core/funLines.ts). */
  reminderMixOn: boolean
  reminderPicks: string[]
  /** Pet names go first in voice lines (never styles). Up to 3, saved with the other settings (so they sync to the person's own iCloud where that is on, and are never sent to us). */
  petNamesOn: boolean
  petNames: string[]
  /** Hadith closed with their ✕, by id. Turning Show hadith back on brings them all back. */
  hiddenHadith: string[]
  /** Separate days the app was opened, for the one gentle "note to the makers" card. */
  openDayCount: number
  /** "yyyy-MM-dd" of the last counted open. */
  lastOpenDay: string
  /** When a note to the makers was last started (ms), 0 = never. */
  feedbackSentAt: number
  /** The one gentle "note to the makers" card was closed or used; it never comes back. */
  noteCardDone: boolean
  /** When a public review link was last tapped (ms), 0 = never. */
  reviewTappedAt: number
  /** The review words written once in Rate and review, kept on this device to paste in each store. */
  reviewDraft: string
}

export const DEFAULT_PREFS: Preferences = {
  hasOnboarded: false,
  useGPS: true,
  manualPlace: null,
  savedPlaces: [],
  home: null,
  homeConfirmed: false,
  methodOverrideID: null,
  asrOverride: null,
  namingOverride: null,
  appLanguageOverride: null,
  use24Hour: false,
  hijriAdjustment: 0,
  prayerNudge: {},
  // New installs are told when each prayer begins. Alerts only go out once the browser or phone allows them.
  notificationsEnabled: true,
  notifyPrayers: [...OBLIGATORY],
  reminderMinutesBefore: 0,
  awayReminder: true,
  awayMinutes: { ...DEFAULT_AWAY_MINUTES },
  endMinutes: { ...DEFAULT_END_MINUTES },
  azanSound: true,
  quietPrayers: [],
  azanFull: false,
  azanVoice: 'aqsa',
  azanAqsaDefault: true,
  musafirThresholdKm: 81,
  jakimZoneOverride: null,
  lastCountryCode: null,
  arrivedAt: null,
  stayFrom: null,
  arrivalBannerDismissed: true,
  musafirChipDismissed: false,
  stayLonger: false,
  wasTraveller: false,
  joinChoice: 'none',
  longDaysClosed: [],
  sourceAwayClosed: [],
  trip: [],
  trackerEnabled: true,
  prayedLog: {},
  excusedDays: [],
  trackerPausedSince: null,
  prayedAt: {},
  sunnahLog: {},
  showSunnah: true,
  showNowPill: true,
  nowLineTipSeen: false,
  tickTipSeen: false,
  rugArchived: 0,
  ramadanPicks: {},
  ramadanEarned: {},
  trackerStart: '',
  trackerLastSeen: '',
  fairFrom: '',
  madeUpToday: {},
  rugChosen: [],
  shareNudges: {},
  shareLastPromptAt: 0,
  shareSuggestions: true,
  shareBaselined: false,
  trackerShowTime: true,
  wakeUp: null,
  sahurAlarm: null,
  sahurDays: [...DEFAULT_SAHUR_DAYS],
  dhuhrAlarm: null,
  asrAlarm: null,
  maghribAlarm: null,
  ishaAlarm: null,
  alarmSound: 'classic',
  communityAuthority: null,
  appearance: 'system',
  todayStyle: 'centre',
  showOffers: true,
  musafirEnabled: false,
  showLocalNames: true,
  alertsPromptDismissed: false,
  appPromptDismissed: false,
  myMasjid: null,
  shareUsage: true,
  seasonPreview: 'off',
  imsakAlert: true,
  berbukaAlert: true,
  qiyamAlert: false,
  extraAlerts: {},
  khatamPlan: false,
  fastLog: {},
  tarawihLog: [],
  tarawihRakaat: null,
  quranLog: [],
  zakatPaid: [],
  windowNudge: true,
  quietHours: false,
  quietFrom: 23 * 60,
  quietTo: 6 * 60,
  buzzOnly: false,
  largeText: false,
  menuSide: 'auto',
  showOpening: true,
  littleSurprises: true,
  guideShown: false,
  allSetShown: false,
  jumuahReminderMinutes: 0,
  jumuahSession: 'first',
  jumuahLeaveAlarm: false,
  showHadith: true,
  hadithInAlerts: true,
  funReminders: 'surprise',
  reminderMixOn: true,
  reminderPicks: [...STYLES],
  petNamesOn: false,
  petNames: [],
  hiddenHadith: [],
  openDayCount: 0,
  lastOpenDay: '',
  feedbackSentAt: 0,
  noteCardDone: false,
  reviewTappedAt: 0,
  reviewDraft: '',
}

const NULLABLE = new Set<keyof Preferences>(['tarawihRakaat', 
  'manualPlace', 'home', 'methodOverrideID', 'asrOverride', 'namingOverride', 'appLanguageOverride', 'jakimZoneOverride',
  'lastCountryCode', 'arrivedAt', 'stayFrom', 'communityAuthority', 'myMasjid', 'trackerPausedSince', 'wakeUp', 'sahurAlarm',
  'dhuhrAlarm', 'asrAlarm', 'maghribAlarm', 'ishaAlarm',
])

const ENUMS: Partial<Record<keyof Preferences, readonly string[]>> = {
  appearance: ['system', 'light', 'dark'],
  menuSide: MENU_SIDES,
  todayStyle: ['centre', 'sunPath', 'bands', 'simple', 'gold'],
  asrOverride: ['standard', 'hanafi'],
  namingOverride: NAMING_STYLES,
  appLanguageOverride: APP_LANGUAGES,
  seasonPreview: SEASON_PREVIEWS,
  wakeUp: WAKE_UP_TIMINGS,
  sahurAlarm: SAHUR_TIMINGS,
  dhuhrAlarm: PRAYER_ALARM_TIMINGS,
  asrAlarm: PRAYER_ALARM_TIMINGS,
  maghribAlarm: PRAYER_ALARM_TIMINGS,
  ishaAlarm: PRAYER_ALARM_TIMINGS,
  alarmSound: ALARM_SOUNDS,
}

/**
 * Field by field with defaults, so adding a preference in an update never throws
 * away the ones a user already set (same rule as the iOS Preferences decoder).
 */
export function decodePreferences(raw: unknown): Preferences {
  const out: Preferences = structuredClone(DEFAULT_PREFS)
  if (!raw || typeof raw !== 'object') return out
  const r = { ...(raw as Record<string, unknown>) }
  // Saved settings without this choice come from before the default changed: keep them Off.
  if (!('notificationsEnabled' in r)) r.notificationsEnabled = false
  // One time: anyone still on Asim moves to Al-Aqsa, the new default. A pick made later sticks.
  if (!('azanAqsaDefault' in r) && r.azanVoice === 'asim') r.azanVoice = 'aqsa'
  // Side Dial and Day Dial are retired: anyone on them moves to Centre Dial.
  if (r.todayStyle === 'list' || r.todayStyle === 'dial') r.todayStyle = 'centre'
  for (const key of Object.keys(DEFAULT_PREFS) as (keyof Preferences)[]) {
    if (!(key in r)) continue
    const v = r[key]
    const d = DEFAULT_PREFS[key]
    if (v === null) { if (NULLABLE.has(key)) (out as unknown as Record<string, unknown>)[key] = null; continue }
    const allowed = ENUMS[key]
    if (allowed && !(typeof v === 'string' && allowed.includes(v))) continue
    if (NULLABLE.has(key) && d === null) {
      // Nullable values: accept the right primitive or an object (places).
      if ((key === 'manualPlace' || key === 'home') && !isPlace(v)) continue
      if (key === 'arrivedAt' && typeof v !== 'number') continue
      if (key === 'stayFrom' && !(typeof v === 'object' && typeof (v as Coordinates).latitude === 'number' && typeof (v as Coordinates).longitude === 'number')) continue
      if (key === 'myMasjid' && !isMasjid(v)) continue
      if (['methodOverrideID', 'jakimZoneOverride', 'lastCountryCode', 'communityAuthority'].includes(key) && typeof v !== 'string') continue
      if (key === 'tarawihRakaat' && !TARAWIH_RAKAAT.includes(v as 8 | 20)) continue
      if (key === 'trackerPausedSince' && !(typeof v === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(v))) continue
      ;(out as unknown as Record<string, unknown>)[key] = v
      continue
    }
    if (Array.isArray(d)) {
      if (!Array.isArray(v)) continue
      if (key === 'savedPlaces') (out as unknown as Record<string, unknown>)[key] = v.filter(isPlace)
      else if (key === 'longDaysClosed' || key === 'sourceAwayClosed') (out as unknown as Record<string, unknown>)[key] = v.filter((x) => typeof x === 'string').slice(-30)
      else if (key === 'quietPrayers') (out as unknown as Record<string, unknown>)[key] = v.filter((x) => typeof x === 'string' && PRAYERS.includes(x as Prayer))
      else if (key === 'sahurDays') (out as unknown as Record<string, unknown>)[key] = SAHUR_DAYS.filter((d) => v.includes(d))
      else (out as unknown as Record<string, unknown>)[key] = v
      continue
    }
    if (typeof d === 'object') { if (typeof v === 'object' && !Array.isArray(v)) (out as unknown as Record<string, unknown>)[key] = v; continue }
    if (typeof v === typeof d) (out as unknown as Record<string, unknown>)[key] = v
  }
  // Minutes past midnight must be a real time of day.
  for (const k of ['quietFrom', 'quietTo'] as const) if (!Number.isInteger(out[k]) || out[k] < 0 || out[k] >= 1440) out[k] = DEFAULT_PREFS[k]
  out.jumuahReminderMinutes = snapLeaveMinutes(out.jumuahReminderMinutes)
  if (out.jumuahSession !== 'second') out.jumuahSession = 'first'
  if (!FUN_MODES.includes(out.funReminders)) out.funReminders = 'surprise'
  // Settings saved before the mix page carry over from the single older choice.
  if (!('reminderPicks' in r) && !('reminderMixOn' in r)) {
    const m = mixFromFun(out.funReminders)
    out.reminderMixOn = m.mixOn
    out.reminderPicks = m.picks
    out.funReminders = DEFAULT_PREFS.funReminders // the older choice is used up, so it cannot override the new one later
  }
  out.reminderPicks = cleanPicks(out.reminderPicks, out.reminderMixOn)
  out.petNames = cleanPets(out.petNames)
  if (!JOIN_CHOICES.includes(out.joinChoice)) out.joinChoice = 'none'
  // Isyak is open until Subuh: it has no "before it ends" alarm.
  if (out.ishaAlarm === 'endMinus30') out.ishaAlarm = null
  // One Off, Notify or Alarm per prayer in Alerts and alarms (core/alertMode.ts).
  unifyAlerts(out)
  out.awayMinutes = cleanAwayMinutes(out.awayMinutes)
  out.endMinutes = cleanEndMinutes(out.endMinutes)
  // Dhuha and night time alerts: keep only the three known times with Notify or Alarm.
  const extra: ExtraAlerts = {}
  for (const b of ['dhuha', 'midnight', 'lastThird'] as const) { const m = out.extraAlerts?.[b]; if (m === 'notify' || m === 'alarm') extra[b] = m }
  out.extraAlerts = extra
  return out
}

function isMasjid(v: unknown): v is MasjidLink {
  const m = v as MasjidLink
  return !!m && typeof m === 'object' && typeof m.name === 'string' && typeof m.lat === 'number' &&
    typeof m.lng === 'number' && typeof m.tz === 'string' && !!m.jamaah && typeof m.jamaah === 'object'
}

function isPlace(v: unknown): v is Place {
  const p = v as Place
  return !!p && typeof p === 'object' && typeof p.name === 'string' && typeof p.timeZoneID === 'string' &&
    !!p.coordinates && typeof p.coordinates.latitude === 'number' && typeof p.coordinates.longitude === 'number'
}

const KEY = 'ptasia.preferences.v1'

/** A new visitor's 24 hour setting follows the device's own clock; after that it is their choice. */
export function deviceUses24Hour(): boolean {
  try {
    const cycle = new Intl.DateTimeFormat(undefined, { hour: 'numeric' }).resolvedOptions().hourCycle
    return cycle === 'h23' || cycle === 'h24'
  } catch {
    return false
  }
}

export function loadPreferences(): Preferences {
  try {
    const s = localStorage.getItem(KEY)
    return s ? decodePreferences(JSON.parse(s)) : { ...structuredClone(DEFAULT_PREFS), use24Hour: deviceUses24Hour() }
  } catch {
    return structuredClone(DEFAULT_PREFS)
  }
}

export function savePreferences(p: Preferences): void {
  try { localStorage.setItem(KEY, JSON.stringify(p)) } catch { /* private mode: keep in memory */ }
}

/** "Reminder before prayer": on at 15 minutes, any of these to choose from. */
export const DEFAULT_REMINDER_MINUTES = 15
export const REMINDER_CHOICES = [5, 10, 15, 20, 30, 45, 60]

/** "Leave for Jumaat": how long before the khutbah. 0 is off. */
export const JUMUAH_REMINDER_CHOICES = JUMUAH_LEAVE_CHOICES
