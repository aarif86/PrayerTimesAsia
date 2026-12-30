import { useEffect, useState } from 'preact/hooks'
import { computeBlessed, type BlessedTime } from '../core/blessed'
import { defaultAuthority, type CalendarAnnouncement, type CalendarDataset, type HijriEvent } from '../core/calendarSanad'
import { computeFor, ordered, type PrayerDay } from '../core/engine'
import { openWindow, type PrayerWindow } from '../core/window'
import { betterFix, distanceKm, KAABA } from '../core/geo'
import { formatHijriDate, gregorianFromHijri, type HijriDate } from '../core/hijri'
import { MISSED, type FastMark } from '../core/ramadanContent'
import { endPauseLinked, fastMarkFor, pauseLinked, setFastLinked, toggleExcusedLinked } from '../core/womensDays'
import { BUNDLED_CALENDAR, withBundled } from '../core/bundledCalendar'
import { addDays, authorityDate, baseHijri, civilKey, communityHijri, daysApart, parseCivil, previewShift, publishedHijri, ramadanDays, seasonFor, type CivilDay, type Season } from '../core/season'
import { masjidProfile, MY_MASJID_RADIUS_KM, parseMasjidLink, type MasjidLink } from '../core/masjidLink'
import { methodWithId, type CalculationMethod } from '../core/methods'
import { longDaysKey, twilightLastsAllNight } from '../core/longDays'
import { musafirStatus, startsNewStay, type MusafirRules, type MusafirStatus } from '../core/musafir'
import { officialSourceFor, officialSummary, sourceLabel, type OfficialSource } from '../core/official'
import { isNear, newPlaceId, placeProfile, type Place } from '../core/place'
import { isActive, markAsked, markHere, newJourney, shouldAsk, shouldEnd, undoLast, type JourneyKind, type KaabaJourney } from '../core/kaabaJourney'
import { sunnahDayThreads, type SunnahId } from '../core/sunnah'
import { canSetRest, cappedThreads, countRamadanDays, dayState, dayThreads, effectiveToday, nextLastSeen, RAMADAN_EARNING_ENABLED, RAMADAN_REQUIRED_DAYS, startDay, type DayState, ramadanGrant, ramadanPickLocked, type RamadanRugState } from '../core/rugs'
import { OBLIGATORY, PRAYERS, prayerName, type AsrSchool, type NamingStyle, type Prayer } from '../core/prayer'
import { applyNudges, fajrAsCalculated, nudgeAllowed } from '../core/nudge'
import { awayFromMethodCountry, timeKind, type TimeKind } from '../core/timeKind'
import { countryForTimeZone, FALLBACK_PROFILE, methodHere, namingForLanguage, profileFor, profileMethod, sourceSummary, type CountryProfile } from '../core/regions'
import {
  disagreements, jamaahTimes, mosqueAsr, mosqueMethod, mosqueNear, type MosqueDataset, type MosqueProfile,
} from '../core/sources'
import { dayKey, daysBetween, deviceTimeZone, noonDaysAfter, ymdKey, zoned, zonedTime } from '../core/tz'
export { parseCivil, civilKey }
import { CITIES, nearestCity } from './cities'
import { ensureTable, rowFor, tableFor } from './officialTables'
import { appLang, contentLang, onAppWordsLoaded, resolveAppLang, setAppLang, type AppLang } from '../core/appWords'
import type { Lang3 } from '../core/ramadanContent'
import { APP_LANGUAGES, DEFAULT_PREFS, loadPreferences, savePreferences, TODAY_STYLES, type AppLanguage, type Preferences, type TodayStyle } from './prefs'
import { fetchOK, readJSON, readString, writeJSON, writeString } from './storage'
import { countAppOpen, countCard, tallyAction, tallyScreen, tallyStart, tallyStop, type CardFacts, type SettingsFacts } from './usage'
import { VERSION } from '../ui/version'

export type Tab = 'today' | 'qibla' | 'falak' | 'masjid' | 'settings'
export const TABS: Tab[] = ['today', 'qibla', 'falak', 'masjid', 'settings']

export type GpsStatus = 'idle' | 'locating' | 'denied' | 'unavailable' | 'ok'

/** Screenshot / demo mode, from the URL: ?demo&now=2026-10-25T00:49:00%2B08:00&style=centre&appearance=dark&tab=today */
export interface Demo {
  now: number | null
  variant: 'home' | 'travel' | 'visitor' | 'makkah' | 'madinah'
  more: boolean
  aligned: boolean
  /** Screenshots only: pretend the compass points this way (?heading=118). */
  heading: number | null
  tab: Tab | null
}

const DATA_BASE = 'https://raw.githubusercontent.com/aarif86/PrayerTimesAsia/main/data/'

/** The last place GPS found (stays in this browser). */
const LAST_GPS_KEY = 'ptasia.lastGpsPlace'
/** A fix rougher than this can be across a border, so it never changes the place from the Qibla screen. */
const ROUGH_METRES = 1000
/** Journeys to the Kaaba (stays in this browser, never sent). */
const KAABA_KEY = 'ptasia.kaabaJourneys'

class AppStore {
  prefs: Preferences
  demo: Demo | null
  gpsPlace: Place | null = null
  gpsStatus: GpsStatus = 'idle'
  /** The newest precise fix, only while the Qibla screen is open near the Kaaba. In memory only. */
  liveSpot: { coordinates: Place['coordinates']; accuracy: number; at: number } | null = null
  /** The "Use my location" button on the Qibla screen: waiting for a fix, or none came. */
  spotAsk: 'idle' | 'asking' | 'failed' = 'idle'
  /** The quiet "You are now in ..." line. Lives in memory only, never saved. */
  cityNotice: { name: string; at: number } | null = null
  private noticeBase: Place | null = null
  tab: Tab = 'today'
  showJourney = false
  /** Journeys to the Kaaba, newest first. */
  kaabaJourneys: KaabaJourney[] = []
  /** "Mark this stop?" for a journey under way, after arriving somewhere new. Memory only. */
  kaabaAsk: Place | null = null
  mosques: MosqueDataset = { version: 1, licence: 'CC-BY-4.0', mosques: [] }
  calendar: CalendarDataset = BUNDLED_CALENDAR
  /** A masjid from a screen's QR code, waiting for the user to say yes. */
  pendingMasjid: MasjidLink | null = null
  /** Bumped on every change, so views re-read. */
  revision = 0
  private listeners = new Set<() => void>()
  private dayCache = new Map<string, PrayerDay | null>()
  private watchId: number | null = null

  constructor() {
    this.demo = parseDemo()
    this.prefs = this.demo ? demoPreferences(this.demo) : loadPreferences()
    onAppWordsLoaded(() => this.emit())
    setAppLang(this.appWordsLang)
    if (this.demo?.tab) this.tab = this.demo.tab
    const m = readJSON<MosqueDataset>('ptasia.mosques')
    if (m?.mosques) this.mosques = m
    const c = readJSON<CalendarDataset>('ptasia.calendar')
    this.calendar = withBundled(c)
    // Open on the last place GPS found, so the times show at once instead of
    // "Finding where you are" while the browser gets a fresh fix.
    if (!this.demo) { this.gpsPlace = readJSON<Place>(LAST_GPS_KEY); this.noticeBase = this.prefs.useGPS ? this.gpsPlace : this.prefs.manualPlace }
    if (this.demo && new URLSearchParams(location.search).get('masjid') === 'link') this.pendingMasjid = DEMO_MASJID
    this.kaabaJourneys = this.demo ? demoKaaba(this.demo, new URLSearchParams(location.search).get('kaaba')) : (readJSON<KaabaJourney[]>(KAABA_KEY) ?? [])
    this.askKaabaStop(this.activePlace)
    if (typeof location !== 'undefined' && !this.demo) {
      this.readMasjidLink()
      window.addEventListener('hashchange', () => { this.readMasjidLink(); this.emit() })
    }
  }

  // MARK: Your masjid

  private readMasjidLink(): void {
    if (location.hash.startsWith('#masjid?')) this.pendingMasjid = parseMasjidLink(location.hash.slice(1))
  }

  private clearMasjidHash(): void {
    if (location.hash.startsWith('#masjid')) history.replaceState(null, '', location.pathname + location.search)
  }

  /** Yes to the masjid from the QR code: its iqamah times show on the Prayer screen from now on. */
  followMasjid(): void {
    const m = this.pendingMasjid
    this.pendingMasjid = null
    if (!this.demo) this.clearMasjidHash()
    if (m) this.update((p) => { p.myMasjid = m }); else this.emit()
  }

  dismissMasjid(): void {
    this.pendingMasjid = null
    if (!this.demo) this.clearMasjidHash()
    this.emit()
  }

  /** Picked from the Masjid tab: pinned at the top. Keeps iqamah times a QR code already gave it. */
  chooseMasjid(name: string, c: { latitude: number; longitude: number }): void {
    const old = this.prefs.myMasjid
    const same = old && Math.abs(old.lat - c.latitude) < 0.003 && Math.abs(old.lng - c.longitude) < 0.003
    this.update((p) => {
      p.myMasjid = same ? old : {
        name: name.slice(0, 80), lat: +c.latitude.toFixed(4), lng: +c.longitude.toFixed(4),
        tz: this.activePlace?.timeZoneID ?? deviceTimeZone(), cc: this.activePlace?.countryCode ?? null, jamaah: {}, jumuah: null,
      }
    })
  }

  forgetMasjid(): void {
    this.update((p) => { p.myMasjid = null })
  }

  /** Your masjid, when the place shown is within reach of it (not while travelling). */
  get myMasjidHere(): MasjidLink | null {
    const m = this.prefs.myMasjid
    const place = this.activePlace
    if (!m || !place) return null
    return distanceKm({ latitude: m.lat, longitude: m.lng }, place.coordinates) <= MY_MASJID_RADIUS_KM ? m : null
  }

  // MARK: Change

  subscribe(fn: () => void): () => void {
    this.listeners.add(fn)
    return () => { this.listeners.delete(fn) }
  }

  emit(): void {
    setAppLang(this.appWordsLang)
    this.revision++
    this.dayCache.clear()
    for (const fn of this.listeners) fn()
  }

  now(): number {
    return this.demo?.now ?? Date.now()
  }

  /** Change preferences; saved unless in demo mode. */
  update(change: (p: Preferences) => void): void {
    const before = JSON.stringify({ ...this.prefs, prayedLog: null, excusedDays: null })
    const next = structuredClone(this.prefs)
    change(next)
    this.prefs = next
    if (!this.demo) savePreferences(next)
    this.emit()
    const after = JSON.stringify({ ...next, prayedLog: null, excusedDays: null })
    if (before !== after) this.refreshOfficial()
  }

  setTab(tab: Tab): void {
    this.tab = tab
    this.emit()
    if (this.usageOn) tallyScreen(tab === 'today' ? 'prayer' : tab)
  }

  // MARK: Where and which rules

  /** Counts separate days the app was opened, on this device only (for the one gentle note card). */
  countOpenDay(): void {
    // Also the moment to hand over a Ramadan rug earned while the tracker was closed.
    this.ensureTrackerStart()
    if (this.prefs.hasOnboarded) this.settleRamadanRug()
    if (this.demo || !this.prefs.hasOnboarded) return
    const d = new Date(), key = `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`
    if (this.prefs.lastOpenDay === key) return
    this.update((p) => { p.lastOpenDay = key; p.openDayCount += 1 })
  }

  /** Anonymous count of this open, once the place is known (see services/usage.ts). */
  countOpen(version: string): void {
    if (this.demo || !this.prefs.shareUsage || !this.prefs.hasOnboarded) return
    const p = this.activePlace
    countAppOpen(version, { city: p?.name, countryCode: p?.countryCode })
  }

  private get usageOn(): boolean { return !this.demo && this.prefs.shareUsage && this.prefs.hasOnboarded }

  /** The app came on screen or left it: minutes and opens per day (services/usage.ts, App.daySummary). */
  usageVisible(visible: boolean): void {
    if (!this.usageOn) return
    if (!visible) { tallyStop(); return }
    const p = this.activePlace
    tallyStart(VERSION.replace(' (web)', ''), { city: p?.name, countryCode: p?.countryCode }, this.settingsFacts())
    tallyScreen(this.tab === 'today' ? 'prayer' : this.tab)
  }

  /** Something done today worth counting (Qibla compass on, a Falak tool opened). Checks Settings first. */
  usageAction(action: string): void {
    if (this.usageOn) tallyAction(action)
  }

  /** How the app is set up, in short words and yes or no (services/usage.ts, SettingsFacts). */
  private settingsFacts(): SettingsFacts {
    const p = this.prefs
    return {
      look: p.todayStyle, theme: p.appearance, language: p.appLanguageOverride ?? 'auto', languageInUse: this.appWordsLang,
      alertPrayers: p.notificationsEnabled ? p.notifyPrayers.length : 0,
      azanSound: p.azanSound, azanVoice: p.azanVoice, azanLength: p.azanFull ? 'full' : 'short', ownAzan: false,
      alarms: [p.wakeUp, p.sahurAlarm, p.dhuhrAlarm, p.asrAlarm, p.maghribAlarm, p.ishaAlarm].filter((a) => a != null).length,
      largeText: p.largeText, tracker: p.trackerEnabled, myMasjid: p.myMasjid != null, widgets: 0,
    }
  }

  /** Anonymous count of a Barakah Picks card seen or tapped (docs/community-cards.md). */
  countCard(event: 'Card.seen' | 'Card.tapped', card: CardFacts): void {
    if (this.demo || !this.prefs.shareUsage) return
    const p = this.activePlace
    const d = new Date()
    const today = `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`
    countCard(event, VERSION.replace(' (web)', ''), { city: p?.name, countryCode: p?.countryCode }, card, today)
  }

  /** Showing the last known place while the browser checks where we are now. */
  get isCheckingLocation(): boolean {
    return this.prefs.useGPS && this.gpsStatus === 'locating' && this.gpsPlace != null
  }

  get activePlace(): Place | null {
    return this.prefs.useGPS ? (this.gpsPlace ?? this.prefs.manualPlace) : this.prefs.manualPlace
  }

  get profile(): CountryProfile {
    const p = this.activePlace
    return p ? placeProfile(p) : FALLBACK_PROFILE
  }

  get method(): CalculationMethod {
    const pinned = methodWithId(this.prefs.methodOverrideID)
    return pinned ? methodHere(pinned, this.profile) : profileMethod(this.profile)
  }

  get isMethodAutomatic(): boolean { return this.prefs.methodOverrideID == null }
  /** Whose times these are, in plain words (official timetable, the authority's method, or a standard one). */
  get sourceSummary(): string { return officialSummary(this.officialSource) ?? sourceSummary(this.profile, this.method, !this.isMethodAutomatic) }
  /** The same in one sentence or two, for the welcome card. */
  get sourceShort(): string { return this.sourceShortIn(appLang()) }
  /** The short source line in one language (Feedback always sends it in English). */
  sourceShortIn(lang: AppLang): string { return officialSummary(this.officialSource, true, lang) ?? sourceSummary(this.profile, this.method, !this.isMethodAutomatic, true, lang) }
  get asrSchool(): AsrSchool { return this.prefs.asrOverride ?? this.profile.asr }
  /** The language of the app's words: the user's pick in Settings, else the browser's language, never the prayer names (English unless Malay or Indonesian). */
  get appWordsLang(): AppLang {
    return resolveAppLang(this.prefs.appLanguageOverride, browserLocales())
  }
  /** The language for the longer content (Ramadan page, hadith, alert lines), which is only in English, Malay and Indonesian so far. */
  get appLang(): Lang3 { return contentLang(this.appWordsLang) }
  /** Follows the app language (the Settings pick, else the browser's), so switching the app to Arabic gives Arabic names. English when we have no names in it. */
  get personalNaming(): NamingStyle { return namingForLanguage(this.appWordsLang) ?? 'arabic' }
  /** Your names, from your browser's language (English unless it has names in it), not from where you are. */
  get naming(): NamingStyle { return this.prefs.namingOverride ?? this.personalNaming }
  /** The words used where you are (the masjid's signs). */
  get localNaming(): NamingStyle { return this.profile.naming }

  name(p: Prayer, at?: number): string {
    return prayerName(p, this.naming, at != null && this.isFriday(at))
  }

  /** The local word for a prayer, when it differs from yours. */
  localName(p: Prayer, at: number): string | null {
    if (!this.prefs.showLocalNames || this.localNaming === this.naming) return null
    // At home you already know the local words; the hint is for travel.
    if (this.prefs.home && placeProfile(this.prefs.home).code === this.profile.code) return null
    const friday = this.isFriday(at)
    const local = prayerName(p, this.localNaming, friday)
    return local === prayerName(p, this.naming, friday) ? null : local
  }

  get communityAuthority(): string | null {
    if (this.prefs.communityAuthority) return this.prefs.communityAuthority
    const code = (this.prefs.home ? placeProfile(this.prefs.home).code : '') || this.profile.code
    return defaultAuthority(code) ?? null
  }

  get timeZone(): string {
    return this.activePlace?.timeZoneID ?? deviceTimeZone()
  }

  get musafirRules(): MusafirRules {
    return { school: this.asrSchool, thresholdKm: this.asrSchool === 'hanafi' ? 78 : this.prefs.musafirThresholdKm }
  }

  daysHere(now = this.now()): number {
    // Calendar days, so the day you arrive is day 0 and does not count.
    if (!this.prefs.arrivedAt) return 0
    const day = (t: number) => { const d = new Date(t); return Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) }
    return Math.max(0, Math.round((day(now) - day(this.prefs.arrivedAt)) / 86_400_000))
  }

  musafirStatus(now = this.now()): MusafirStatus | null {
    const place = this.activePlace
    // A guessed home never says "traveller" or "home" until the user confirms it.
    if (!place || !this.prefs.homeConfirmed) return null
    return musafirStatus(this.prefs.home?.coordinates, place.coordinates, this.daysHere(now), this.musafirRules, this.prefs.stayLonger)
  }

  get officialSource(): OfficialSource | null { return this.officialSourceIn(zoned(this.now(), this.timeZone).year) }

  /** The official table for a day in `year`. Selangor's zone codes change on 1 January 2027. */
  officialSourceIn(year: number): OfficialSource | null {
    const place = this.activePlace
    return place ? officialSourceFor(place, this.method, this.prefs.jakimZoneOverride, year) : null
  }

  /** Whether "Match my masjid" applies here: only where the times are worked out on the device. */
  get nudgeAvailable(): boolean {
    const place = this.activePlace
    if (!place || this.officialSource) return false
    const mosque = mosqueNear(this.mosques, place.coordinates)
    if (this.isMethodAutomatic && mosque && mosqueMethod(mosque)) return false
    return nudgeAllowed(timeKind(this.method.id === 'ummalqura' ? 'A' : 'D', false, this.method))
  }

  /** What kind of time a day's times are: published timetable, formula, masjid timetable or calculated. */
  timeKindOf(day: PrayerDay): TimeKind {
    return timeKind(day.grade, day.grade === 'A' && day.officialSource != null, this.method)
  }

  /** A method pinned in Settings, used in another country: the country the times still follow. */
  get awayFromSourceCountry() {
    return awayFromMethodCountry(!this.isMethodAutomatic, this.method, this.activePlace?.countryCode)
  }

  get nearbyMosque(): MosqueProfile | null {
    const place = this.activePlace
    return place ? mosqueNear(this.mosques, place.coordinates) : null
  }

  // MARK: Times

  /**
   * Resolver: official table (A) → nearby mosque's own timetable (B) →
   * calculation with the country's method (D; A for Umm al-Qura, whose
   * published method is exact).
   */
  day(ms: number): PrayerDay | null {
    const place = this.activePlace
    if (!place) return null
    const tz = place.timeZoneID
    const key = dayKey(ms, tz)
    if (this.dayCache.has(key)) return this.dayCache.get(key)!
    const result = this.resolve(ms, place)
    this.dayCache.set(key, result)
    return result
  }

  private resolve(ms: number, place: Place): PrayerDay {
    const tz = place.timeZoneID
    const mosque = mosqueNear(this.mosques, place.coordinates)
    const computed = computeFor(ms, tz, place.coordinates, this.method, this.asrSchool)
    const source = this.officialSourceIn(computed.year)
    const row = source ? rowFor(source, computed.year, computed.month, computed.day) : null
    let result: PrayerDay
    if (source && row && row.fajr && row.dhuhr && row.asr && row.maghrib && row.isha) {
      const times = { ...computed.times }
      for (const p of PRAYERS) {
        if (p === 'asr' && this.asrSchool === 'hanafi') continue // official tables are Shafi'i
        const v = row[p]
        if (!v) continue // the feed has no Syuruk: keep the calculation's
        const [h, m] = v.split(':').map(Number)
        times[p] = zonedTime(computed.year, computed.month, computed.day, h, m, 0, tz)
      }
      result = { ...computed, times, officialSource: sourceLabel(source), grade: 'A', sunriseCalculated: !row.sunrise }
      const mm = mosque ? mosqueMethod(mosque) : null
      if (mosque && mm) {
        const theirs = computeFor(ms, tz, place.coordinates, mm, this.prefs.asrOverride ?? mosqueAsr(mosque) ?? this.asrSchool)
        result.alternate = disagreements(result, theirs)
        result.alternateSource = Object.keys(result.alternate).length ? mosque.name : undefined
      }
    } else if (this.isMethodAutomatic && mosque && mosqueMethod(mosque)) {
      result = computeFor(ms, tz, place.coordinates, mosqueMethod(mosque)!, this.prefs.asrOverride ?? mosqueAsr(mosque) ?? this.asrSchool)
      result.grade = mosque.grade
      result.officialSource = `${mosque.name} timetable`
    } else {
      result = { ...computed, grade: this.method.id === 'ummalqura' ? 'A' : 'D' }
    }
    // "Match my masjid": only on times worked out on this device, never on a published timetable.
    if (nudgeAllowed(this.timeKindOf(result))) result = applyNudges(result, this.prefs.prayerNudge)
    // Jamaah: your own masjid first, else a published masjid profile here.
    const mine = this.myMasjidHere
    const jamaahFrom = mine ? masjidProfile(mine) : mosque
    if (jamaahFrom) {
      result.mosqueName = jamaahFrom.name
      result.jamaah = jamaahTimes(jamaahFrom, result, tz, this.isFriday(result.times.dhuhr))
    }
    return result
  }

  /** The day after the one containing `ms`. */
  nextDay(day: PrayerDay): PrayerDay | null {
    return this.day(day.times.dhuhr + 86_400_000)
  }

  /** The next obligatory prayer (or sunrise, which ends Subuh) after `now`. */
  next(now: number): { prayer: Prayer; time: number } | null {
    const today = this.day(now)
    if (!today) return null
    const upcoming = ordered(today).find((x) => x.time > now)
    if (upcoming) return upcoming
    const tomorrow = this.day(noonDaysAfter(now, 1, this.timeZone))
    return tomorrow ? { prayer: 'fajr', time: tomorrow.times.fajr } : null
  }

  /** The period we're in: the last time that has passed (Isha carries over past midnight). */
  current(now: number): { prayer: Prayer; time: number } | null {
    const today = this.day(now)
    if (!today) return null
    const passed = ordered(today).filter((x) => x.time <= now).pop()
    if (passed) return passed
    const yesterday = this.day(noonDaysAfter(now, -1, this.timeZone))
    return yesterday ? { prayer: 'isha', time: yesterday.times.isha } : null
  }

  /** The prayer open now and when its time runs out; null between sunrise and Zohor. */
  window(now: number): PrayerWindow | null {
    const today = this.day(now)
    const yesterday = this.day(noonDaysAfter(now, -1, this.timeZone))
    const tomorrow = this.day(noonDaysAfter(now, 1, this.timeZone))
    return today && yesterday && tomorrow ? openWindow(now, yesterday, today, tomorrow) : null
  }

  blessed(day: PrayerDay): [BlessedTime, number][] {
    const place = this.activePlace
    const nextDay = this.nextDay(day)
    if (!place || !nextDay) return []
    return computeBlessed(day, nextDay, place.coordinates, this.isRamadanDay(day.times.dhuhr))
  }

  /**
   * The long summer days note: its key when today's Fajr and Isha come from a
   * high latitude rule (twilight lasts all night) and the note for this place and
   * summer hasn't been closed. Only for calculated times; an official timetable
   * already sets its own.
   */
  longDaysNote(now: number): string | null {
    const place = this.activePlace
    if (!place || this.officialSource) return null
    const { latitude: lat, longitude: lng } = place.coordinates
    const d = this.civil(now)
    if (!twilightLastsAllNight(d.year, d.month, d.day, lat, this.method)) return null
    const key = longDaysKey(d.year, d.month, lat, lng, place.countryCode ?? '')
    return this.prefs.longDaysClosed.includes(key) ? null : key
  }

  /** The note for a pinned method used abroad, unless it was closed for this method and country. */
  sourceAwayNote(): { key: string; country: string; method: string } | null {
    const away = this.awayFromSourceCountry
    const here = this.activePlace?.countryCode
    if (!away || !here) return null
    const key = `${this.method.id}>${here.toUpperCase()}`
    return this.prefs.sourceAwayClosed.includes(key) ? null : { key, country: away.name, method: this.method.name }
  }

  closeSourceAwayNote(key: string): void {
    this.update((p) => { p.sourceAwayClosed = [...p.sourceAwayClosed.filter((k) => k !== key), key].slice(-30) })
  }

  /** The 1 Rajab dua note: its key (one per Hijri year) on 1 Rajab, unless it was closed. */
  rajabNote(now: number): string | null {
    const h = this.hijriOf(now)
    if (h.month !== 7 || h.day !== 1) return null
    const key = `rajab-${h.year}`
    return this.prefs.longDaysClosed.includes(key) ? null : key
  }

  closeLongDaysNote(key: string): void {
    this.update((p) => { p.longDaysClosed = [...p.longDaysClosed.filter((k) => k !== key), key].slice(-30) })
  }

  // MARK: Ramadan and Syawal

  /** The local calendar day containing `ms`. */
  civil(ms: number): CivilDay {
    const z = zoned(ms, this.timeZone)
    return { year: z.year, month: z.month, day: z.day }
  }

  /** Days the tester's "Try Ramadan" moves the calendar by (0 when off). */
  get seasonShift(): number {
    return previewShift(this.civil(this.now()), this.prefs.seasonPreview)
  }

  get isSeasonPreview(): boolean { return this.prefs.seasonPreview !== 'off' }

  /** The Hijri date of a civil day as this community counts it (see core/season.ts). */
  hijriOfCivil(g: CivilDay): HijriDate {
    if (this.isSeasonPreview) return baseHijri(addDays(g, this.seasonShift))
    return communityHijri(g, this.prefs.hijriAdjustment, this.calendar.announcements, this.communityAuthority, this.calendar.month_starts)
  }

  hijriOf(ms: number): HijriDate { return this.hijriOfCivil(this.civil(ms)) }

  hijriLabel(ms: number): string { return formatHijriDate(this.hijriOf(ms), this.naming) }

  isRamadanDay(ms: number): boolean { return this.hijriOf(ms).month === 9 }

  /** Ramadan on this day, and the user's authority has announced it (or published its calendar for it). The fun Ramadan lines wait for this. */
  isRamadanConfirmed(ms: number): boolean {
    if (!this.isRamadanDay(ms)) return false
    if (this.isSeasonPreview) return true
    if (publishedHijri(this.civil(ms), this.calendar.month_starts, this.communityAuthority)?.month === 9) return true
    return authorityDate(this.calendar.announcements, this.communityAuthority, '1_ramadan', this.hijriOf(ms).year)?.announced === true
  }

  season(ms: number): Season {
    const h = this.hijriOf(ms)
    let nextStart: Season['nextStart'] = null
    const event = h.month === 8 ? '1_ramadan' : h.month === 9 ? '1_syawal' : null
    if (event && h.day >= 27 && !this.isSeasonPreview) {
      const d = authorityDate(this.calendar.announcements, this.communityAuthority, event, h.year)
      if (d && daysApart(this.civil(ms), d.day) >= 0) nextStart = { event, ...d }
    }
    return seasonFor(h, nextStart)
  }

  /** The civil day `days` after the one containing `ms`. */
  civilAfter(ms: number, days: number): CivilDay { return addDays(this.civil(ms), days) }

  /** A civil day's prayer times (noon of that day). */
  dayOfCivil(g: CivilDay): PrayerDay | null {
    return this.day(zonedTime(g.year, g.month, g.day, 12, 0, 0, this.timeZone))
  }

  /** Imsak: 10 minutes before Subuh, as MUIS, JAKIM and Kemenag publish it. */
  imsak(day: PrayerDay): number { return fajrAsCalculated(day) - 10 * 60_000 }

  /**
   * In Ramadan, the moment to count down to: Imsak before dawn, Berbuka after it.
   * After Maghrib it points at tomorrow's Imsak (if tomorrow is a fast).
   */
  fastingMoment(now: number): { kind: 'imsak' | 'berbuka'; time: number } | null {
    const today = this.day(now)
    if (!today) return null
    if (this.isRamadanDay(now)) {
      const imsak = this.imsak(today)
      if (now < imsak) return { kind: 'imsak', time: imsak }
      if (now < today.times.maghrib) return { kind: 'berbuka', time: today.times.maghrib }
    }
    const tomorrow = this.day(noonDaysAfter(now, 1, this.timeZone))
    if (tomorrow && this.isRamadanDay(tomorrow.times.dhuhr)) return { kind: 'imsak', time: this.imsak(tomorrow) }
    return null
  }

  /** Where today's fast is: before Imsak (Sahur), until Maghrib (Fasting), then Iftar. Null outside a Ramadan day. */
  fastingStep(now: number): 'sahur' | 'fasting' | 'iftar' | null {
    const today = this.day(now)
    if (!today || !this.isRamadanDay(now)) return null
    if (now < this.imsak(today)) return 'sahur'
    return now < today.times.maghrib ? 'fasting' : 'iftar'
  }

  // Fasting log, kept on this device only.

  /** How a fast day went. An unmarked Ramadan day inside a tracker pause reads as "Period" (core/womensDays.ts). */
  fastMark(key: string): FastMark | null {
    return fastMarkFor(this.prefs, key, this.dayKey(this.now()), this.isRamadanKey)
  }

  /** Is this "yyyy-MM-dd" a Ramadan day for this community. */
  readonly isRamadanKey = (key: string): boolean => {
    const g = parseCivil(key)
    return !!g && this.hijriOfCivil(g).month === 9
  }

  /** Marking "Period" pauses the tracker too, and changing it back undoes both. */
  setFast(key: string, mark: FastMark | null): void {
    const today = this.dayKey(this.now())
    this.update((p) => {
      setFastLinked(p, key, mark, today, this.isRamadanKey)
      const keys = Object.keys(p.fastLog).sort()
      if (keys.length > 800) delete p.fastLog[keys[0]]
    })
  }

  toggleDay(list: 'tarawihLog' | 'quranLog', key: string): void {
    this.update((p) => { p[list] = p[list].includes(key) ? p[list].filter((k) => k !== key) : [...p[list], key].sort().slice(-400) })
  }

  /** Every civil day of a Hijri month for this community, from the 1st. */
  monthDays(year: number, month: number): CivilDay[] {
    const est = gregorianFromHijri(year, month, 1)
    if (!est) return []
    const guess = addDays(est, this.isSeasonPreview ? -this.seasonShift : 0)
    let first: CivilDay | null = null
    for (const delta of [0, 1, -1, 2, -2, 3, -3]) {
      const d = addDays(guess, delta)
      const h = this.hijriOfCivil(d)
      if (h.year === year && h.month === month && h.day === 1) { first = d; break }
    }
    if (!first) return []
    const out: CivilDay[] = []
    for (let i = 0; i < 30; i++) {
      const d = addDays(first, i)
      if (this.hijriOfCivil(d).month !== month) break
      out.push(d)
    }
    return out
  }

  /** This Ramadan's fasts: how many kept, missed (by reason) and still to replace. */
  fastSummary(hijriYear: number, now = this.now()): { days: CivilDay[]; fasted: number; missed: number; replaced: number; owed: number; syawal: number } {
    const days = this.monthDays(hijriYear, 9)
    const todayKey = civilKey(this.civil(now))
    let fasted = 0, missed = 0
    for (const d of days) {
      const k = civilKey(d)
      if (k > todayKey) break
      const m = this.fastMark(k)
      if (m === 'fasted') fasted++
      else if (m && MISSED.includes(m)) missed++
    }
    const last = days[days.length - 1]
    const after = last ? civilKey(last) : todayKey
    // Replaced fasts and Syawal fasts are counted after this Ramadan, until the next one.
    const nextStart = this.monthDays(hijriYear + 1, 9)[0]
    const until = nextStart ? civilKey(nextStart) : '9999'
    let replaced = 0, syawal = 0
    const syawalDays = new Set(this.monthDays(hijriYear, 10).map(civilKey))
    for (const [k, m] of Object.entries(this.prefs.fastLog)) {
      if (k <= after || k >= until) continue
      if (m === 'qadha') replaced++
      if (m === 'syawal' && syawalDays.has(k)) syawal++
    }
    return { days, fasted, missed, replaced, owed: Math.max(0, missed - replaced), syawal }
  }

  /** Raya prayer time at your masjid, when its screen has one. */
  get eidPrayer(): string | null {
    return this.myMasjidHere?.eid ?? null
  }

  formatted(ms: number): string {
    const p = this.timeParts(ms)
    return p.suffix ? `${p.time} ${p.suffix}` : p.time
  }

  /** A time of day given as minutes past midnight, "11:00 PM" or "23:00". */
  clock(minutes: number): string {
    const h = Math.floor(minutes / 60) % 24, m = String(minutes % 60).padStart(2, '0')
    if (this.prefs.use24Hour) return `${String(h).padStart(2, '0')}:${m}`
    return `${h % 12 === 0 ? 12 : h % 12}:${m} ${h < 12 ? 'AM' : 'PM'}`
  }

  /** "5:29" and "AM" separately, so the suffix can be set smaller on the same line. */
  timeParts(ms: number): { time: string; suffix: string | null } {
    const z = zoned(ms, this.timeZone)
    const mm = String(z.minute).padStart(2, '0')
    if (this.prefs.use24Hour) return { time: `${String(z.hour).padStart(2, '0')}:${mm}`, suffix: null }
    const h12 = z.hour % 12 === 0 ? 12 : z.hour % 12
    return { time: `${h12}:${mm}`, suffix: z.hour < 12 ? 'AM' : 'PM' }
  }

  isFriday(ms: number): boolean {
    return zoned(ms, this.timeZone).weekday === 5
  }

  // MARK: Fair calendar (core/rugs.ts)

  /** Today for the tracker: the clock's day, never earlier than a day already seen. */
  trackerToday(now = this.now()): string { return effectiveToday(this.dayKey(now), this.prefs.trackerLastSeen) }

  /** Sets the first day of the count, the day the 5 threads a day cap starts, and the latest day seen. Safe to call any time. */
  ensureTrackerStart(now = this.now()): void {
    const today = this.dayKey(now)
    const p = this.prefs
    const seen = nextLastSeen(today, p.trackerLastSeen)
    if (p.trackerStart && p.fairFrom && seen === p.trackerLastSeen) return
    this.update((q) => {
      if (!q.trackerStart) q.trackerStart = startDay([...Object.keys(q.prayedLog), ...q.excusedDays, ...Object.keys(q.sunnahLog)], today)
      if (!q.fairFrom) q.fairFrom = today
      q.trackerLastSeen = seen
    })
  }

  /** Where a day sits: before the count, open (today and the 2 before), closed, or in the future. */
  fairState(key: string): DayState {
    const today = this.trackerToday()
    const start = this.prefs.trackerStart
    return dayState(key, today, start && start < today ? start : today)
  }

  canEditDay(key: string): boolean { return this.fairState(key) === 'open' }

  /** "Made up today": one earlier prayer made up today. Weaves a thread only while today has room. Never shown as missed. */
  addMadeUpToday(): void {
    const key = this.trackerToday()
    if (!this.canEditDay(key)) return
    this.update((p) => { p.madeUpToday[key] = Math.min(OBLIGATORY.length, (p.madeUpToday[key] ?? 0) + 1) })
  }

  removeMadeUpToday(): void {
    const key = this.trackerToday()
    this.update((p) => { const n = p.madeUpToday[key] ?? 0; if (n > 1) p.madeUpToday[key] = n - 1; else delete p.madeUpToday[key] })
  }

  madeUpTodayCount(key: string): number { return this.prefs.madeUpToday[key] ?? 0 }

  // MARK: Prayer tracker

  dayKey(ms: number): string { return dayKey(ms, this.timeZone) }

  isPrayed(p: Prayer, ms: number): boolean {
    return this.prefs.prayedLog[this.dayKey(ms)]?.includes(p) ?? false
  }

  /** The time this prayer was ticked, as "6:15 AM", or null when it isn't known or the setting is off. */
  prayedTime(p: Prayer, ms: number): string | null {
    if (!this.prefs.trackerShowTime) return null
    const at = this.prefs.prayedAt[this.dayKey(ms)]?.[p]
    return at ? this.formatted(at) : null
  }

  /**
   * Has this prayer's time come? Earlier days yes, later days no, today once its start time has passed.
   * A prayer can only be ticked once it has started. Taking a tick off is always allowed.
   */
  hasStarted(p: Prayer, key: string, now = this.now()): boolean {
    const today = this.dayKey(now)
    if (key < today) return true
    if (key > today) return false
    const start = this.day(now)?.times[p]
    return start == null || start <= now
  }

  togglePrayed(p: Prayer, ms: number): void {
    const key = this.dayKey(ms)
    if (!this.canEditDay(key)) return
    if (!(this.prefs.prayedLog[key] ?? []).includes(p) && !this.hasStarted(p, key)) return
    this.update((prefs) => {
      const set = new Set(prefs.prayedLog[key] ?? [])
      const at = (prefs.prayedAt[key] ??= {})
      if (set.has(p)) { set.delete(p); delete at[p] } else { set.add(p); at[p] = this.now(); prefs.tickTipSeen = true }
      if (!Object.keys(at).length) delete prefs.prayedAt[key]
      if (set.size) prefs.prayedLog[key] = [...set]; else delete prefs.prayedLog[key]
      const keys = Object.keys(prefs.prayedLog).sort()
      if (keys.length > 400) {
        // A rest day stays counted through excusedDays, so only the ticks of an ordinary day move to the archive.
        if (!prefs.excusedDays.includes(keys[0])) prefs.rugArchived += dayThreads((prefs.prayedLog[keys[0]] ?? []).filter((x) => OBLIGATORY.includes(x)).length, false)
        delete prefs.prayedLog[keys[0]]; delete prefs.prayedAt[keys[0]]
      }
    })
  }

  /** Tick or untick a prayer on a day inside the window (the month page's day sheet). */
  setPrayedKey(p: Prayer, key: string, on: boolean): void {
    if (!this.canEditDay(key)) return
    if (on && !this.hasStarted(p, key)) return
    this.update((prefs) => {
      const set = new Set(prefs.prayedLog[key] ?? [])
      const at = (prefs.prayedAt[key] ??= {})
      if (on) { set.add(p); at[p] = this.now(); prefs.tickTipSeen = true } else { set.delete(p); delete at[p] }
      if (!Object.keys(at).length) delete prefs.prayedAt[key]
      if (set.size) prefs.prayedLog[key] = [...set]; else delete prefs.prayedLog[key]
    })
  }

  /** Set or clear a rest day on a day inside the window. */
  setRestKey(key: string, rest: boolean): void {
    if (!canSetRest(this.fairState(key)) || this.prefs.excusedDays.includes(key) === rest) return
    this.update((p) => { toggleExcusedLinked(p, key, this.isRamadanKey) })
  }

  /**
   * Log a prayer from the tap-circle sheet or the catch-up page. `at` is when it was prayed,
   * and we only note the time (no early or late). null takes the tick away.
   */
  setPrayed(p: Prayer, ms: number, at: number | null): void {
    const key = this.dayKey(ms)
    if (!this.canEditDay(key)) return
    if (at !== null && !this.hasStarted(p, key)) return
    this.update((prefs) => {
      const set = new Set(prefs.prayedLog[key] ?? [])
      const times = (prefs.prayedAt[key] ??= {})
      if (at === null) { set.delete(p); delete times[p] } else { set.add(p); times[p] = at; prefs.tickTipSeen = true }
      if (!Object.keys(times).length) delete prefs.prayedAt[key]
      if (set.size) prefs.prayedLog[key] = [...set]; else delete prefs.prayedLog[key]
    })
  }

  isSunnahDone(id: SunnahId, ms: number): boolean {
    return this.prefs.sunnahLog[this.dayKey(ms)]?.includes(id) ?? false
  }

  /** Tick or untick a sunnah. Only used while the tracker is on. Kept apart from prayedLog so streaks and the Ramadan count never see it. */
  setSunnah(id: SunnahId, ms: number, done: boolean): void {
    const key = this.dayKey(ms)
    if (!this.canEditDay(key)) return
    this.update((prefs) => {
      const set = new Set(prefs.sunnahLog[key] ?? [])
      if (done) set.add(id); else set.delete(id)
      if (set.size) prefs.sunnahLog[key] = [...set]; else delete prefs.sunnahLog[key]
      const keys = Object.keys(prefs.sunnahLog).sort()
      if (keys.length > 400) {
        prefs.rugArchived += sunnahDayThreads(prefs.sunnahLog[keys[0]].length, this.isRamadanKey(keys[0]))
        delete prefs.sunnahLog[keys[0]]
      }
    })
  }

  /** The instant of "hh:mm" on the same local day as `ms`, in the shown place's time zone. */
  timeOnDayOf(ms: number, hhmm: string): number | null {
    const m = /^(\d{1,2}):(\d{2})$/.exec(hhmm)
    if (!m) return null
    const [y, mo, d] = this.dayKey(ms).split('-').map(Number)
    return zonedTime(y, mo, d, Number(m[1]), Number(m[2]), 0, this.timeZone)
  }

  isExcused(ms: number): boolean { return this.isExcusedKey(this.dayKey(ms)) }

  /** Marked excused on its own, or inside a pause (from the day it began; days ahead aren't counted yet). */
  isExcusedKey(key: string): boolean {
    const since = this.prefs.trackerPausedSince
    return this.prefs.excusedDays.includes(key) || (!!since && key >= since && key <= this.dayKey(this.now()))
  }

  /** How a day went: prayers ticked and whether it was excused. */
  trackerDay(key: string): { prayed: number; excused: boolean } {
    return { prayed: (this.prefs.prayedLog[key] ?? []).filter((p) => OBLIGATORY.includes(p)).length, excused: this.isExcusedKey(key) }
  }

  get trackerPaused(): boolean { return !!this.prefs.trackerPausedSince }

  /** Every thread woven into prayer rugs so far: one per prayer ticked, five for a rest day, half a thread per sunnah (doubled in Ramadan). */
  rugThreads(now = this.now()): number {
    const today = this.dayKey(now)
    const days = new Set<string>([...Object.keys(this.prefs.prayedLog), ...this.prefs.excusedDays, ...Object.keys(this.prefs.madeUpToday)])
    const since = this.prefs.trackerPausedSince
    if (since && since <= today) for (const k of daysFrom(since, today)) days.add(k)
    const perDay = new Map<string, number>()
    for (const k of days) { const d = this.trackerDay(k); perDay.set(k, dayThreads(d.prayed + (d.excused ? 0 : this.madeUpTodayCount(k)), d.excused)) }
    for (const [k, ids] of Object.entries(this.prefs.sunnahLog)) perDay.set(k, (perDay.get(k) ?? 0) + sunnahDayThreads(ids.length, this.isRamadanKey(k)))
    // A day weaves at most 5 threads in all, from the day the fair calendar began. Older days keep what they wove.
    let total = this.prefs.rugArchived
    for (const [k, v] of perDay) total += cappedThreads(v, k, this.prefs.fairFrom)
    return total
  }

  /**
   * This Ramadan's rug: how many days count, whether the pick can still change, and what is picked or earned.
   * Null outside the stretch from mid Syaaban to the first days of Syawal.
   */
  ramadanRug(now = this.now()): RamadanRugState | null {
    const s = this.season(now)
    if (s.phase === 'none' || (s.phase === 'syawal' && (s.syawalDay ?? 99) > 7)) return null
    const days = ramadanDays(this.civil(now), (g) => this.hijriOfCivil(g)).map(civilKey)
    if (!days.length) return null
    const today = this.dayKey(now)
    const year = String(s.hijri.year)
    const lastDay = days[days.length - 1]
    // The pick locks from the 21st night (the evening of the 20th) and stays locked, including the last day.
    const lockedNight = ramadanPickLocked(s.phase, s.ramadanDay)
    return {
      year,
      counted: countRamadanDays(days, today, (k) => this.trackerDay(k)),
      required: RAMADAN_REQUIRED_DAYS,
      days,
      lastDay,
      ended: today >= lastDay,
      canPick: !lockedNight,
      pick: this.prefs.ramadanPicks[year] ?? null,
      earned: this.prefs.ramadanEarned[year] ?? null,
    }
  }

  pickRamadanRug(rugId: string, now = this.now()): void {
    // The tester's "Try Ramadan" shifts the Hijri date but not the real days, so it never saves a pick.
    if (this.isSeasonPreview || !RAMADAN_EARNING_ENABLED) return
    const r = this.ramadanRug(now)
    if (!r || !r.canPick || r.earned) return
    this.update((p) => { p.ramadanPicks[r.year] = rugId })
  }

  /** On the last day of Ramadan, the picked rug is added to the collection if enough days counted. Safe to call any time. */
  settleRamadanRug(now = this.now()): void {
    if (this.isSeasonPreview || !RAMADAN_EARNING_ENABLED) return
    const r = this.ramadanRug(now)
    const grant = r ? ramadanGrant(r) : null
    if (r && grant) this.update((p) => { p.ramadanEarned[r.year] = grant })
  }

  /** The country rugs follow: home if it is set, otherwise where the app is now. */
  get rugCountry(): string | null {
    return this.prefs.home?.countryCode ?? this.activePlace?.countryCode ?? null
  }

  /** Pause for haid, nifas or illness: today and every day until it's ended count as excused, so the streak waits. */
  /** In Ramadan the paused days read as "Period" in the fast record too. */
  pauseTracker(ms: number): void {
    const key = this.dayKey(ms)
    this.update((p) => { pauseLinked(p, key) })
  }

  /** End the pause: the paused days are kept as excused days, today included, and as "Period" fasts in Ramadan. */
  endTrackerPause(ms: number): void {
    if (!this.prefs.trackerPausedSince) return
    const today = this.dayKey(ms)
    this.update((p) => { endPauseLinked(p, today, this.isRamadanKey) })
  }

  toggleExcused(ms: number): void {
    const key = this.dayKey(ms)
    // A rest day can only be set inside the window or from today on, never far back.
    if (!canSetRest(this.fairState(key))) return
    this.update((p) => { toggleExcusedLinked(p, key, this.isRamadanKey) })
  }

  /** Consecutive days with all five prayers marked (or excused); an unfinished today doesn't break it. */
  streak(now = this.now()): number {
    let count = 0
    for (let i = 0; i < 400; i++) {
      const key = this.dayKey(noonDaysAfter(now, -i, this.timeZone))
      const complete = this.isExcusedKey(key) || (this.prefs.prayedLog[key]?.length ?? 0) >= OBLIGATORY.length
      if (complete) count++
      else if (i > 0) break
    }
    return count
  }

  // MARK: Places and travel

  /** Ask the browser for a position. The coordinates stay in this browser. */
  locate(): void {
    if (this.demo) return
    if (!('geolocation' in navigator)) { this.gpsStatus = 'unavailable'; this.emit(); return }
    this.gpsStatus = 'locating'
    this.emit()
    const onFix = (pos: GeolocationPosition) => {
      // A rough guess can land across a border, so it never replaces a good fix from the last two minutes.
      if (pos.coords.accuracy > 3000 && this.liveSpot && this.liveSpot.accuracy < ROUGH_METRES && Date.now() - this.liveSpot.at < 120_000) {
        this.gpsStatus = 'ok'
        this.emit()
        return
      }
      this.handleFix(pos.coords.latitude, pos.coords.longitude)
    }
    const onError = (err: GeolocationPositionError) => {
      this.gpsStatus = err.code === err.PERMISSION_DENIED ? 'denied' : 'unavailable'
      this.emit()
    }
    navigator.geolocation.getCurrentPosition(onFix, onError, { enableHighAccuracy: false, maximumAge: 300_000, timeout: 20_000 })
    if (this.watchId == null) {
      this.watchId = navigator.geolocation.watchPosition(onFix, () => { /* keep the last fix */ }, { maximumAge: 300_000 })
    }
  }

  /** "Check my location again" and pull to refresh: ask afresh, not from a saved answer. */
  recheckLocation(): void {
    if (this.demo || !('geolocation' in navigator)) return
    this.gpsStatus = 'locating'
    this.emit()
    navigator.geolocation.getCurrentPosition(
      (pos) => { this.forceFix = true; this.handleFix(pos.coords.latitude, pos.coords.longitude) },
      (err) => { this.gpsStatus = err.code === err.PERMISSION_DENIED ? 'denied' : (this.gpsPlace ? 'ok' : 'unavailable'); this.emit() },
      { enableHighAccuracy: true, maximumAge: 0, timeout: 20_000 })
  }

  /**
   * Near the Kaaba a few hundred metres matter, and the saved place only moves after about half a kilometre,
   * so the Qibla screen follows precise fixes while it is open. Returns the function that stops it.
   */
  watchNearKaaba(): () => void {
    if (this.demo || !('geolocation' in navigator)) return () => {}
    const start = () => navigator.geolocation.watchPosition(
      (pos) => {
        const { latitude, longitude, accuracy } = pos.coords
        this.takeSpot({ latitude, longitude }, accuracy)
        if (accuracy < ROUGH_METRES) this.handleFix(latitude, longitude)
      },
      (err) => {
        if (err.code !== err.PERMISSION_DENIED) return
        this.gpsStatus = 'denied'
        this.liveSpot = null
        this.emit()
      }, { enableHighAccuracy: true, maximumAge: 10_000 })
    const age = () => this.liveSpot ? Date.now() - this.liveSpot.at : 0
    const drop = () => { if (age() > 120_000) { this.liveSpot = null; this.emit() } }
    drop()
    let id = start()
    // Some browsers go quiet while the phone lies still, so ask again after a minute. After two minutes
    // with no answer the person may have walked on, and an old spot is worse than none.
    const timer = setInterval(() => {
      if (age() > 60_000) { navigator.geolocation.clearWatch(id); id = start() }
      drop()
    }, 15_000)
    return () => { clearInterval(timer); navigator.geolocation.clearWatch(id) }
  }

  private takeSpot(coordinates: Place['coordinates'], accuracy: number): void {
    const old = this.liveSpot, at = Date.now()
    if (old && !betterFix((at - old.at) / 1000, old.accuracy, accuracy, distanceKm(old.coordinates, coordinates) * 1000)) return
    this.liveSpot = { coordinates, accuracy, at }
    if (this.spotAsk === 'failed' && accuracy < ROUGH_METRES) this.spotAsk = 'idle'
    this.emit()
  }

  /**
   * "Use my location" on the Qibla screen near the Kaaba. The picked place stays in use until a precise fix is
   * here: an older saved place could be another country, and would change the prayer times and alerts.
   */
  useExactSpot(): void {
    if (this.demo || this.spotAsk === 'asking') return
    if (!('geolocation' in navigator)) { this.spotAsk = 'failed'; this.emit(); return }
    const { useGPS } = this.prefs, picked = this.prefs.manualPlace?.id
    this.spotAsk = 'asking'
    this.emit()
    let done = false
    const finish = (state: 'idle' | 'failed') => {
      done = true
      clearTimeout(timer)
      navigator.geolocation.clearWatch(id)
      this.spotAsk = state
    }
    let timer: ReturnType<typeof setTimeout> | undefined
    // A rough first fix can be across a border, so keep listening until a good one comes.
    const id = navigator.geolocation.watchPosition(
      (pos) => {
        if (done) return
        timer ??= setTimeout(giveUp, 20_000)
        const { latitude, longitude, accuracy } = pos.coords
        // Another place was picked while waiting. That choice wins.
        if (this.prefs.useGPS !== useGPS || this.prefs.manualPlace?.id !== picked) { finish('idle'); this.emit(); return }
        if (accuracy >= ROUGH_METRES) return
        finish('idle')
        this.liveSpot = null
        this.takeSpot({ latitude, longitude }, accuracy)
        this.forceFix = true
        this.handleFix(latitude, longitude)
        if (!useGPS) this.useGPS()
      },
      (err) => {
        if (done) return
        const denied = err.code === err.PERMISSION_DENIED
        // A passing "position unavailable" is common indoors, so keep waiting until the time is up.
        if (err.code === 2) { timer ??= setTimeout(giveUp, 20_000); return }
        finish(denied ? 'idle' : 'failed')
        if (denied) this.gpsStatus = 'denied'
        this.emit()
      }, { enableHighAccuracy: true, maximumAge: 0, timeout: 20_000 })
    const giveUp = () => { if (!done) { finish('failed'); this.emit() } }
  }

  dismissCityNotice(): void { this.cityNotice = null; this.emit() }

  // MARK: Journey to the Kaaba

  /** The journey under way, if any. */
  get kaabaJourney(): KaabaJourney | null { return this.kaabaJourneys.find((j) => isActive(j)) ?? null }

  private saveKaaba(list: KaabaJourney[]): void {
    this.kaabaJourneys = list
    if (!this.demo) writeJSON(KAABA_KEY, list)
    this.emit()
  }

  private replaceKaaba(j: KaabaJourney): void { this.saveKaaba(this.kaabaJourneys.map((x) => x.id === j.id ? j : x)) }

  startKaabaJourney(kind: JourneyKind): void {
    const here = this.activePlace
    if (!here || this.kaabaJourney) return
    this.kaabaAsk = null
    this.saveKaaba([newJourney(kind, here, this.now()), ...this.kaabaJourneys].slice(0, 20))
  }

  /** "I'm here": marks the place the app is showing now. */
  markKaabaHere(): void {
    const j = this.kaabaJourney, here = this.kaabaAsk ?? this.activePlace
    this.kaabaAsk = null
    if (j && here) this.replaceKaaba(markHere(j, here, this.now()))
    else this.emit()
  }

  /** Not now: asks again only in the next new country. */
  dismissKaabaAsk(): void {
    const j = this.kaabaJourney, code = this.kaabaAsk?.countryCode
    this.kaabaAsk = null
    if (j) this.replaceKaaba(markAsked(j, code))
    else this.emit()
  }

  undoKaabaStop(): void { const j = this.kaabaJourney ?? this.kaabaJourneys[0]; if (j) this.replaceKaaba(undoLast(j)) }

  /** Stops the journey where it is and keeps it in the list. */
  endKaabaJourney(): void { const j = this.kaabaJourney; if (j) this.replaceKaaba({ ...j, doneAt: this.now() }) }

  deleteKaabaJourney(id: string): void { this.saveKaaba(this.kaabaJourneys.filter((j) => j.id !== id)) }

  private askKaabaStop(place: Place | null): void {
    if (!place || place.name === 'Current location') return
    // Back home, or the journey went quiet: end it so it never asks again.
    if (shouldEnd(this.kaabaJourney, place, this.now())) { this.endKaabaJourney(); this.kaabaAsk = null; return }
    if (shouldAsk(this.kaabaJourney, place)) this.kaabaAsk = place
  }
  private forceFix = false

  private handleFix(lat: number, lng: number): void {
    const forced = this.forceFix
    this.forceFix = false
    if (!forced && this.gpsPlace && Math.abs(this.gpsPlace.coordinates.latitude - lat) < 0.005 &&
      Math.abs(this.gpsPlace.coordinates.longitude - lng) < 0.005 && this.gpsStatus === 'ok') return
    const tz = deviceTimeZone()
    const city = nearestCity(lat, lng, 25)
    const wide = nearestCity(lat, lng, 150)
    const code = wide?.countryCode ?? countryForTimeZone(tz) ?? null
    const place: Place = {
      id: 'gps',
      name: city?.name ?? 'Current location',
      region: city?.region ?? null,
      countryCode: code,
      countryName: profileFor(code)?.name ?? wide?.countryName ?? null,
      timeZoneID: tz,
      coordinates: { latitude: lat, longitude: lng },
      district: city?.district ?? null,
    }
    this.gpsPlace = place
    writeJSON(LAST_GPS_KEY, place)
    this.gpsStatus = 'ok'
    if (this.prefs.useGPS) this.arrived(place)
    else this.emit()
    this.refreshOfficial()
  }

  useGPS(): void {
    this.update((p) => { p.useGPS = true })
    this.locate()
    if (this.gpsPlace) this.arrived(this.gpsPlace)
  }

  choose(place: Place): void {
    const chosen = { ...place, id: place.id || newPlaceId() }
    this.update((p) => {
      p.manualPlace = chosen
      p.useGPS = false
      if (!p.savedPlaces.some((s) => isNear(s, chosen))) p.savedPlaces = [chosen, ...p.savedPlaces].slice(0, 20)
    })
    this.noticeBase = chosen
    this.cityNotice = null
    this.arrived(chosen)
  }

  /** Home, picked by the user. Also counts as saying "this is home". */
  setHome(place: Place): void {
    this.update((p) => { p.home = place; p.homeConfirmed = true })
  }

  /** "Yes, this is home" for the home the app guessed. */
  confirmHome(): void {
    this.update((p) => { p.homeConfirmed = true })
  }

  /** Travel mode: notice a new country, remember when we got here, show the welcome card. */
  private arrived(place: Place): void {
    this.noticeCityChange(place)
    this.askKaabaStop(place)
    this.update((p) => {
      if (!p.home && place.countryCode && place.name !== 'Current location') p.home = place
      const code = place.countryCode
      if (code && code !== p.lastCountryCode) {
        const firstEver = p.lastCountryCode == null
        p.lastCountryCode = code
        p.arrivedAt = this.now()
        p.stayFrom = place.coordinates
        p.musafirChipDismissed = false
        p.stayLonger = false
        p.wasTraveller = false
        p.arrivalBannerDismissed = firstEver
        p.trip = [{ countryCode: code, countryName: place.countryName ?? code, placeName: place.name, arrived: this.now() }, ...p.trip].slice(0, 30)
      } else if (p.arrivedAt != null && place.name !== 'Current location') {
        // Same country. Remember where this stay began, and start a new count after a trip of the travel distance (Makkah to Taif).
        if (!p.stayFrom) p.stayFrom = place.coordinates
        else if (startsNewStay(p.home?.coordinates, p.stayFrom, place.coordinates, this.musafirRules)) this.restartStay(p, place)
      }
    })
  }

  private restartStay(p: Preferences, place: Place): void {
    p.arrivedAt = this.now()
    p.stayFrom = place.coordinates
    p.musafirChipDismissed = false
    p.stayLonger = false
    p.wasTraveller = false
  }

  /** "Start a new journey from here": the stay count starts again where you are now. Home does not change. */
  startNewJourney(): void {
    const place = this.activePlace
    if (!place) return
    this.update((p) => this.restartStay(p, place))
  }

  /** One quiet line when the city changes, also inside the same country. */
  private noticeCityChange(place: Place): void {
    if (place.name === 'Current location') return
    const before = this.noticeBase
    this.noticeBase = place
    if (!before || before.name === 'Current location') return
    if (before.name === place.name && distanceKm(before.coordinates, place.coordinates) < 10) return
    this.cityNotice = { name: place.name, at: Date.now() }
  }

  /** Does the local authority publish today's Hijri date? Then there is nothing to correct by hand. */
  hijriIsPublished(ms: number): boolean {
    return publishedHijri(this.civil(ms), this.calendar.month_starts, this.communityAuthority) != null
  }

  // MARK: Data

  /** Downloads this year's official table for where you are (and next year's in December). */
  refreshOfficial(): void {
    if (!this.officialSource) return
    const z = zoned(this.now(), this.timeZone)
    const years = z.month === 12 ? [z.year, z.year + 1] : [z.year]
    for (const y of years) {
      const source = this.officialSourceIn(y)
      if (source) ensureTable(source, y, this.timeZone).then((changed) => { if (changed) this.emit() })
    }
  }

  hasTable(): boolean {
    const source = this.officialSource
    return !!source && !!tableFor(source, zoned(this.now(), this.timeZone).year)
  }

  tableVia(): 'authority' | 'feed' | null {
    const source = this.officialSource
    return source ? tableFor(source, zoned(this.now(), this.timeZone).year)?.via ?? null : null
  }

  /** Masjid timetables (Grade B) and Ramadan/Eid announcements from the public repo. */
  async refreshData(): Promise<void> {
    if (this.demo) return
    const stale = (key: string, maxAge: number) => Date.now() - parseInt(readString(key) ?? '0', 10) > maxAge
    if (stale('ptasia.mosques.at', 86_400_000)) {
      const r = await fetchOK(`${DATA_BASE}mosques.json`)
      if (r) {
        try {
          const data = (await r.json()) as MosqueDataset
          if (Array.isArray(data.mosques)) { this.mosques = data; writeJSON('ptasia.mosques', data); writeString('ptasia.mosques.at', String(Date.now())); this.emit() }
        } catch { /* keep the cached copy */ }
      }
    }
    // Around moon sighting nights, look for the announcement every 10 minutes.
    const h = this.hijriOf(this.now())
    const sighting = (h.month === 8 || h.month === 9) && h.day >= 28
    if (stale('ptasia.calendar.at', sighting ? 10 * 60_000 : 3 * 3_600_000)) {
      const r = await fetchOK(`${DATA_BASE}calendar.json`)
      if (r) {
        try {
          const data = (await r.json()) as CalendarDataset
          if (Array.isArray(data.announcements)) { this.calendar = withBundled(data); writeJSON('ptasia.calendar', data); writeString('ptasia.calendar.at', String(Date.now())); this.emit() }
        } catch { /* keep the cached copy */ }
      }
    }
  }

  announcements(event: HijriEvent, hijriYear: number): CalendarAnnouncement[] {
    return this.calendar.announcements.filter((a) => a.event === event && a.hijri_year === hijriYear)
  }

  /** Where the user lives, for which offer is relevant: home country, else where they are now. */
  get offerCountry(): string {
    return this.prefs.home?.countryCode ?? this.profile.code
  }
}

export function navigatorLocale(): string {
  // A language picked on our website (same address) comes first, then the browser's.
  try {
    const site = localStorage.getItem('pta-lang')
    if (site && site !== 'en') return site
  } catch { /* storage blocked */ }
  try { return navigator.language || 'en' } catch { return 'en' }
}

/** The browser's languages in order, with a language picked on our website (same address) first. */
export function browserLocales(): string[] {
  const out: string[] = []
  try {
    const site = localStorage.getItem('pta-lang')
    if (site) out.push(site)
  } catch { /* storage blocked */ }
  try { out.push(...(navigator.languages?.length ? navigator.languages : [navigator.language || 'en'])) } catch { out.push('en') }
  return out
}

/** Screenshots only (?demo&kaaba=start|doha|jeddah|haram|done): a made-up Umrah from Singapore, in memory. */
function demoKaaba(demo: Demo, step: string | null): KaabaJourney[] {
  const order = ['start', 'doha', 'jeddah', 'haram', 'done']
  const upto = order.indexOf(step ?? '')
  if (upto < 0) return []
  const t0 = (demo.now ?? Date.UTC(2026, 11, 17, 12)) - 2 * 86_400_000
  const places = [
    { name: 'Singapore', countryCode: 'SG', coordinates: { latitude: 1.3521, longitude: 103.8198 } },
    { name: 'Doha', countryCode: 'QA', coordinates: { latitude: 25.2731, longitude: 51.6081 } },
    { name: 'Jeddah', countryCode: 'SA', coordinates: { latitude: 21.6796, longitude: 39.1565 } },
    { name: 'Makkah', countryCode: 'SA', coordinates: { latitude: 21.4229, longitude: 39.8262 } },
  ]
  let j = newJourney('umrah', places[0], t0, 'demo')
  for (let i = 1; i <= Math.min(upto, 3); i++) j = markHere(j, places[i], t0 + i * 12 * 3600_000)
  if (upto === 4) j = markHere(j, places[3], t0 + 40 * 3600_000)
  return [j]
}

function parseDemo(): Demo | null {
  if (typeof location === 'undefined') return null
  const q = new URLSearchParams(location.search)
  if (!q.has('demo')) return null
  const nowParam = q.get('now')
  const parsed = nowParam ? Date.parse(nowParam) : NaN
  const variant = q.get('demo')
  const tab = q.get('tab') as Tab | null
  return {
    now: Number.isNaN(parsed) ? null : parsed,
    variant: variant === 'travel' || variant === 'visitor' || variant === 'makkah' || variant === 'madinah' ? variant : 'home',
    more: q.get('more') === '1',
    aligned: q.get('aligned') === '1',
    heading: q.has('heading') && Number.isFinite(Number(q.get('heading'))) ? Number(q.get('heading')) : null,
    tab: tab && ['today', 'qibla', 'falak', 'masjid', 'settings'].includes(tab) ? tab : null,
  }
}

/** For screenshots only: a made-up masjid in Pasir Ris with typical iqamah gaps. */
const DEMO_MASJID: MasjidLink = {
  name: 'Example Masjid, Pasir Ris', lat: 1.3735, lng: 103.9490, tz: 'Asia/Singapore', cc: 'SG',
  jamaah: { fajr: { after: 15 }, dhuhr: { after: 10 }, asr: { after: 10 }, maghrib: { after: 5 }, isha: { after: 10 } },
  jumuah: '13:00',
}

const PASIR_RIS: Place = {
  id: 'demo-pasir-ris', name: 'Pasir Ris', region: null, countryCode: 'SG', countryName: 'Singapore',
  timeZoneID: 'Asia/Singapore', coordinates: { latitude: 1.3721, longitude: 103.9474 },
}

/** The iOS demo launch modes: home in Singapore, a visitor in KL, just landed in Hanoi, or Makkah. */
function demoPreferences(demo: Demo): Preferences {
  const q = new URLSearchParams(location.search)
  const p: Preferences = structuredClone(DEFAULT_PREFS)
  const now = demo.now ?? Date.now()
  p.hasOnboarded = true
  p.useGPS = false
  p.home = PASIR_RIS
  p.homeConfirmed = true
  p.manualPlace = PASIR_RIS
  p.lastCountryCode = 'SG'
  p.trackerEnabled = true
  // ?sunnah=done shows one sunnah already ticked today (screenshots).
  if (q.get('sunnah') === 'done') p.sunnahLog[dayKey(now, 'Asia/Singapore')] = ['fajr-before']
  // ?sunnah=all ticks all five (the widest the chips get).
  if (q.get('sunnah') === 'all') p.sunnahLog[dayKey(now, 'Asia/Singapore')] = ['fajr-before', 'dhuhr-before', 'dhuhr-after', 'maghrib-after', 'isha-after']
  if (q.get('sunnah') === 'off') p.showSunnah = false
  // Screenshots skip the quick guide unless they ask for it (?guide=1).
  p.guideShown = q.get('guide') !== '1'
  // ?guide=1 opens the quick guide straight away, without the "You are all set" card first
  // (the website's "First time in the app" button promises the guide).
  if (q.get('guide') === '1') p.allSetShown = true
  for (let back = 1; back <= 3; back++) {
    p.prayedLog[dayKey(now - back * 86_400_000, 'Asia/Singapore')] = [...OBLIGATORY]
  }
  // ?tracker=month (a month of history) or ?tracker=paused (the same, paused two days ago).
  const tracker = q.get('tracker')
  if (tracker === 'off') p.trackerEnabled = false
  if (tracker === 'month' || tracker === 'paused' || tracker === 'long') {
    const pattern = [5, 5, 4, 5, 5, 3, 5, 5, 5, 2, 5, 5, 4, 5, 5, 5, 5, 4, 5, 5, 5, 3, 5, 5, 5, 5]
    for (let back = 1; back <= 30; back++) {
      const key = dayKey(now - back * 86_400_000, 'Asia/Singapore')
      if (back >= 12 && back <= 17) { p.excusedDays.push(key); continue }
      const n = pattern[back % pattern.length]
      p.prayedLog[key] = OBLIGATORY.slice(0, n)
    }
    if (tracker === 'long') {
      // ?tracker=long adds two months of full days before that, so the collection has finished rugs in it.
      for (let back = 31; back <= 100; back++) p.prayedLog[dayKey(now - back * 86_400_000, 'Asia/Singapore')] = [...OBLIGATORY]
    }
    p.prayedLog[dayKey(now, 'Asia/Singapore')] = OBLIGATORY.slice(0, 1)
    if (tracker === 'paused') p.trackerPausedSince = dayKey(now - 2 * 86_400_000, 'Asia/Singapore')
  }
  // ?season=ramadan (or sighting, lastTen, raya, syawal): the tester's Ramadan preview, with some fasts marked.
  const season = q.get('season') as Exclude<Preferences['seasonPreview'], 'off'> | null
  if (season && ['sighting', 'ramadan', 'lastTen', 'raya', 'syawal'].includes(season)) {
    p.seasonPreview = season
    const marks: FastMark[] = ['fasted', 'fasted', 'fasted', 'fasted', 'fasted', 'fasted', 'period', 'period', 'fasted', 'fasted', 'fasted', 'fasted', 'fasted', 'travel', 'fasted', 'fasted', 'fasted', 'fasted', 'fasted', 'fasted', 'fasted', 'fasted', 'fasted', 'fasted', 'fasted', 'fasted', 'fasted', 'fasted', 'fasted']
    const back = { sighting: 0, ramadan: 11, lastTen: 25, raya: 30, syawal: 37 }[season]
    for (let i = 1; i <= back && i <= 30; i++) {
      const k = dayKey(now - i * 86_400_000, 'Asia/Singapore')
      const m = marks[(back - i) % marks.length]
      if (season === 'syawal' && i < 7) { if (i === 2 || i === 4) p.fastLog[k] = 'syawal'; continue }
      p.fastLog[k] = m
    }
    p.tarawihLog = [dayKey(now - 86_400_000, 'Asia/Singapore')]
    p.khatamPlan = season === 'ramadan' || season === 'lastTen'
    // &preview=off: a real Ramadan date is in ?now, so keep the marks but not the tester's preview (website pictures).
    if (q.get('preview') === 'off') p.seasonPreview = 'off'
  }
  const appearance = q.get('appearance')
  p.appearance = appearance === 'light' || appearance === 'dark' || appearance === 'system' ? appearance : 'dark'
  const style = q.get('style') as TodayStyle | null
  if (style && TODAY_STYLES.includes(style)) p.todayStyle = style
  if (q.get('alerts') === 'on') { p.notificationsEnabled = true; p.alertsPromptDismissed = true }
  p.appPromptDismissed = q.get('appprompt') !== 'on'
  if (q.get('masjid') === 'on') p.myMasjid = DEMO_MASJID
  if (q.get('large') === '1') p.largeText = true
  // ?lang=ms, ?lang=ar and so on: the app's words in that language (screenshots stay English otherwise).
  const lang = q.get('lang') as AppLanguage | null
  p.appLanguageOverride = lang && APP_LANGUAGES.includes(lang) ? lang : 'en'
  // ?note=on: ten days of use, so the one gentle "note to the makers" line shows (screenshots).
  if (q.get('note') === 'on') p.openDayCount = 10
  const naming = q.get('naming') as NamingStyle | null
  if (naming) p.namingOverride = naming
  if (demo.variant === 'visitor') {
    p.homeConfirmed = true
    p.home = { id: 'demo-sydney', name: 'Sydney', countryCode: 'AU', countryName: 'Australia', timeZoneID: 'Australia/Sydney', coordinates: { latitude: -33.8688, longitude: 151.2093 } }
    p.manualPlace = { id: 'demo-kl', name: 'Kuala Lumpur', countryCode: 'MY', countryName: 'Malaysia', timeZoneID: 'Asia/Kuala_Lumpur', coordinates: { latitude: 3.139, longitude: 101.6869 } }
    p.lastCountryCode = 'MY'
    p.trackerEnabled = false
  }
  if (demo.variant === 'makkah') {
    p.manualPlace = { id: 'demo-makkah', name: 'Makkah', countryCode: 'SA', countryName: 'Saudi Arabia', timeZoneID: 'Asia/Riyadh', coordinates: KAABA }
    p.lastCountryCode = 'SA'
    p.musafirEnabled = true
  }
  // ?demo=madinah: standing at Masjid Nabawi, for the website pictures.
  if (demo.variant === 'madinah') {
    p.manualPlace = { id: 'demo-madinah', name: 'Madinah', countryCode: 'SA', countryName: 'Saudi Arabia', timeZoneID: 'Asia/Riyadh', coordinates: { latitude: 24.46727, longitude: 39.61098 } }
    p.lastCountryCode = 'SA'
    p.musafirEnabled = true
  }
  if (demo.variant === 'travel') {
    p.manualPlace = { id: 'demo-hanoi', name: 'Hoàn Kiếm', region: 'Hanoi', countryCode: 'VN', countryName: 'Vietnam', timeZoneID: 'Asia/Ho_Chi_Minh', coordinates: { latitude: 21.0285, longitude: 105.8542 } }
    p.lastCountryCode = 'VN'
    p.musafirEnabled = true
    p.arrivedAt = now
    p.musafirChipDismissed = false
        p.stayLonger = false
        p.wasTraveller = false
    p.arrivalBannerDismissed = false
    p.trip = [
      { countryCode: 'VN', countryName: 'Vietnam', placeName: 'Hoàn Kiếm', arrived: now },
      { countryCode: 'SG', countryName: 'Singapore', placeName: 'Pasir Ris', arrived: now - 86_400_000 * 30 },
    ]
  }
  // ?city=city-gb-london: just landed in any built-in city (worldwide screenshots).
  const city = CITIES.find((c) => c.id === q.get('city'))
  if (city) {
    p.manualPlace = city
    p.lastCountryCode = city.countryCode ?? null
    p.musafirEnabled = true
    p.arrivedAt = now
    p.musafirChipDismissed = false
        p.stayLonger = false
        p.wasTraveller = false
    p.arrivalBannerDismissed = false
    // ?home=1: show that city as the person's own place, with no welcome card (website demo).
    if (q.get('home') === '1') {
      p.musafirEnabled = false
      p.musafirChipDismissed = true
      p.arrivalBannerDismissed = true
    }
  }
  return p
}

export const store = new AppStore()

/** Re-render when the store changes. */
export function useStore(): AppStore {
  const [, setRev] = useState(store.revision)
  useEffect(() => store.subscribe(() => setRev(store.revision)), [])
  return store
}

/** The clock: real time, or the demo's fixed instant. Ticks every second. */
export function useNow(intervalMs = 1000): number {
  const [now, setNow] = useState(store.now())
  useEffect(() => {
    if (store.demo?.now != null) return
    const id = setInterval(() => setNow(Date.now()), intervalMs)
    return () => clearInterval(id)
  }, [intervalMs])
  return store.demo?.now ?? now
}

export type { AppStore }
export { daysBetween }

/** Every "yyyy-MM-dd" from `from` to `to`, both included (at most a year). */
export function daysFrom(from: string, to: string): string[] {
  const out: string[] = []
  const [y, m, d] = from.split('-').map(Number)
  for (let i = 0; i < 366; i++) {
    const t = new Date(Date.UTC(y, m - 1, d + i))
    const key = ymdKey(t.getUTCFullYear(), t.getUTCMonth() + 1, t.getUTCDate())
    if (key > to) break
    out.push(key)
  }
  return out
}
