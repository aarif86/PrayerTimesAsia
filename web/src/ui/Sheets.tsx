import { useEffect, useMemo, useState } from 'preact/hooks'
import {
  BadgeCheck, Building2, Check, Globe, House, Navigation, RefreshCw, CircleCheck, CircleX, Search, Share, SquarePlus, Trash2, Users, Sigma, SunDim,
  ChevronRight,
} from 'lucide-preact'
import {
  announcementDate, AUTHORITIES, authorityName, basisLabel, eventTitleIn, expectedDate, upcomingEvents,
} from '../core/calendarSanad'
import type { PrayerDay } from '../core/engine'
import { musafirDayLine, musafirDistanceCheck, musafirGuidance, musafirLastDay, musafirPlan } from '../core/musafir'
import { isInAsia, isNear, placeProfile, placeSubtitle, type Place } from '../core/place'
import { OBLIGATORY } from '../core/prayer'
import { flag, profileFor, timeZoneForPlace } from '../core/regions'
import { mosqueMethod, type SourceGrade } from '../core/sources'
import { authorityPage, officialPage, sourceLabel } from '../core/official'
import { isValidTimeZone, noonDaysAfter } from '../core/tz'
import { nearestCities, searchCities } from '../services/cities'
import { alertSupport } from '../services/notifications'
import { isDesktopApp } from '../services/desktop'
import { fetchOK } from '../services/storage'
import { store, useNow, useStore } from '../services/store'
import { closeSheet, fmtDate, GRADE_TINT, missingTableAuthority, Segmented, Sheet, openSheet, ToggleItem } from './common'
import { TabJourney } from './icons'
import { setFlightDestination } from './Flight'
import { HijriMonthCard } from './HijriCalendar'
import { MakersAbout } from './Makers'
import { canInstall, install, isIOS } from './pwa'
import { appLocale, gradeExplanation, gradeTitle, tr, trWith } from '../core/appWords'
import { timeKindExplanation, timeKindTitle } from '../core/timeKind'

// ---------- Places ----------

interface NominatimItem {
  lat: string; lon: string; name?: string; display_name: string
  address?: Record<string, string>
}

function fromNominatim(it: NominatimItem): Place {
  const a = it.address ?? {}
  const code = (a.country_code ?? '').toUpperCase() || null
  const lat = parseFloat(it.lat), lng = parseFloat(it.lon)
  const tz = timeZoneForPlace(code, lng, lat)
  const offset = Math.round(lng / 15)
  const fallbackTz = offset === 0 ? 'Etc/GMT' : `Etc/GMT${offset > 0 ? '-' : '+'}${Math.abs(offset)}`
  return {
    id: `osm-${lat.toFixed(4)},${lng.toFixed(4)}`,
    name: it.name || a.city || a.town || a.village || a.suburb || it.display_name.split(',')[0],
    region: a.state ?? a.region ?? null,
    countryCode: code,
    countryName: profileFor(code)?.name ?? a.country ?? null,
    timeZoneID: tz && isValidTimeZone(tz) ? tz : fallbackTz,
    coordinates: { latitude: lat, longitude: lng },
    district: a.city ?? a.county ?? a.state_district ?? null,
  }
}

/** Home and Musafir mode, right in the Location sheet so they are not buried in Settings. */
function HomeAndTravel() {
  const s = useStore()
  const home = s.prefs.home
  const status = s.musafirStatus()
  const check = status ? musafirDistanceCheck(status, s.musafirRules) : null
  return (
    <section>
      <h3 class="group-title" style={{ fontSize: '15px' }}>{tr('home.homeAndTravel')}</h3>
      <div class="group">
        <div class="item">
          <House size={18} />
          <span class="label">{tr('journey.home')}<span class="sub">{home ? `${flag(placeProfile(home).code)} ${home.name}` : tr('settings.notSet')}</span></span>
          <button class="plain-btn" onClick={() => openSheet({ kind: 'places', forHome: true, back: true })}>
            {home ? tr('journey.changeHome') : tr('journey.setHomeButton')}
          </button>
        </div>
        {home && !s.prefs.homeConfirmed && <HomeQuestion />}
        <div style={home ? undefined : { opacity: 0.5, pointerEvents: 'none' }} aria-disabled={!home}>
          <ToggleItem label={tr('settings.musafirMode')} sub={tr('settings.musafirModeSub')} on={!!home && s.prefs.musafirEnabled}
            onChange={(v) => store.update((x) => { x.musafirEnabled = v })} />
        </div>
        {!home && <p class="item footnote" style={{ display: 'block' }}>{tr('home.needHome')}</p>}
        {check && <p class="item footnote" style={{ display: 'block', lineHeight: 1.4 }}>{check.text}</p>}
        {home && (
          <button class="item" onClick={() => openSheet({ kind: 'journey' })}>
            <TabJourney size={18} /><span class="label">{tr('home.planEach')}</span>
          </button>
        )}
      </div>
    </section>
  )
}

/** Pick where times are shown, or (forHome) where home is. Picking home goes back to Journey. */
export function PlacesSheet({ forHome = false, back = false, forFlight = false }: { forHome?: boolean; back?: boolean; forFlight?: boolean } = {}) {
  const s = useStore()
  const [query, setQuery] = useState('')
  const [online, setOnline] = useState<Place[] | null>(null)
  const [searching, setSearching] = useState(false)
  const builtIn = useMemo(() => searchCities(query), [query])
  useEffect(() => { setOnline(null) }, [query])
  const pick = (p: Place) => {
    if (forFlight) { setFlightDestination(p); openSheet({ kind: 'flight' }); return }
    if (forHome) { store.setHome(p); openSheet(back ? { kind: 'places' } : { kind: 'journey' }) } else { store.choose(p); closeSheet() }
  }
  const here = s.gpsPlace ?? s.activePlace
  const searchOnline = async () => {
    setSearching(true)
    const r = await fetchOK(`https://nominatim.openstreetmap.org/search?format=jsonv2&addressdetails=1&limit=8&accept-language=en&q=${encodeURIComponent(query)}`, 15000)
    setSearching(false)
    if (!r) { setOnline([]); return }
    try { setOnline(((await r.json()) as NominatimItem[]).map(fromNominatim)) } catch { setOnline([]) }
  }
  const row = (p: Place, saved = false) => (
    <div class="item place-item">
      <button class="row" style={{ flex: 1, gap: '12px', textAlign: 'left' }} onClick={() => pick(p)}>
        <span style={{ fontSize: '20px' }}>{isInAsia(p) ? flag(placeProfile(p).code) : '🌏'}</span>
        <span style={{ flex: 1, minWidth: 0 }}><span style={{ display: 'block' }}>{p.name}</span>{placeSubtitle(p) && <span class="sub">{placeSubtitle(p)}</span>}</span>
        {(forHome ? !!s.prefs.home && isNear(s.prefs.home, p) : !s.prefs.useGPS && !!s.prefs.manualPlace && isNear(s.prefs.manualPlace, p)) && <Check size={18} class="accent" />}
      </button>
      {saved && <button aria-label={tr('common.removeName', { name: p.name })} class="secondary" style={{ padding: '6px' }}
        onClick={() => store.update((x) => { x.savedPlaces = x.savedPlaces.filter((q) => q.id !== p.id) })}><Trash2 size={16} /></button>}
    </div>
  )
  return (
    <Sheet title={forFlight ? tr('flight.to') : forHome ? tr('places.whereHome') : tr('settings.location')} full>
      <label class="search-box">
        <Search size={17} class="secondary" />
        <input type="search" placeholder={tr('places.search')} value={query} autoFocus={!s.demo}
          onInput={(e) => setQuery((e.target as HTMLInputElement).value)} aria-label={tr('places.search')} />
      </label>
      {!query && forFlight ? (
        <p class="group-foot">{tr('flight.searchHint')}</p>
      ) : !query && forHome ? (
        <>
          {here && (
            <div class="group" style={{ marginTop: '14px' }}>
              <button class="item" onClick={() => pick(here)}>
                <Navigation size={18} fill="currentColor" />
                <span class="label">{tr('places.whereNow')}<span class="sub">{here.name}{here.countryName ? `, ${here.countryName}` : ''}</span></span>
              </button>
            </div>
          )}
          {s.prefs.savedPlaces.filter((p) => p.name !== 'Current location').length > 0 && (
            <>
              <h3 class="group-title" style={{ fontSize: '15px' }}>{tr('places.saved')}</h3>
              <div class="group">{s.prefs.savedPlaces.filter((p) => p.name !== 'Current location').map((p) => row(p))}</div>
            </>
          )}
          <p class="group-foot">{tr('places.homeHelp')}</p>
        </>
      ) : !query ? (
        <>
          <div class="group" style={{ marginTop: '14px' }}>
            <button class="item" onClick={() => { store.useGPS(); closeSheet() }}>
              <Navigation size={18} fill="currentColor" />
              <span class="label">{tr('places.current')}{s.gpsPlace && <span class="sub">{s.gpsPlace.name}</span>}
                {s.gpsStatus === 'denied' && <span class="sub">{tr('places.locationBlocked')}</span>}</span>
              {s.gpsStatus === 'denied' ? <span class="value">{tr('common.off')}</span> : s.prefs.useGPS && <span class="value">{tr('common.on')}</span>}
            </button>
          </div>
          <HomeAndTravel />
          {s.gpsStatus !== 'denied' && (
            <div class="group" style={{ marginTop: '10px' }}>
              <button class="item" onClick={() => store.recheckLocation()} disabled={s.gpsStatus === 'locating'}>
                <RefreshCw size={18} />
                <span class="label">{s.gpsStatus === 'locating' ? tr('places.checking') : tr('places.checkAgain')}</span>
              </button>
              {s.gpsPlace && nearestCities(s.gpsPlace.coordinates.latitude, s.gpsPlace.coordinates.longitude, 3).map(({ place, km }) => (
                <button class="item" onClick={() => pick(place)}>
                  <span style={{ fontSize: '18px' }}>{isInAsia(place) ? flag(placeProfile(place).code) : '🌏'}</span>
                  <span class="label">{place.name}<span class="sub">{placeSubtitle(place)}</span></span>
                  <span class="value">{tr('places.kmAway', { km: Math.max(1, Math.round(km)) })}</span>
                </button>
              ))}
            </div>
          )}
          {!s.prefs.useGPS && (
            <>
              <p class="group-foot">{tr('places.autoOff')}</p>
              <button class="plain-btn" onClick={() => { store.useGPS(); closeSheet() }}>{tr('places.autoOffSwitch')}</button>
            </>
          )}

          {s.prefs.savedPlaces.length > 0 && (
            <>
              <h3 class="group-title" style={{ fontSize: '15px' }}>{tr('places.saved')}</h3>
              <div class="group">{s.prefs.savedPlaces.map((p) => row(p, true))}</div>
            </>
          )}
          <p class="group-foot">{tr('places.searchHelp')}</p>
        </>
      ) : (
        <>
          {builtIn.length > 0 && <div class="group" style={{ marginTop: '14px' }}>{builtIn.map((p) => row(p))}</div>}
          {online && online.length > 0 && (
            <>
              <h3 class="group-title" style={{ fontSize: '15px' }}>{tr('places.fromOsm')}</h3>
              <div class="group">{online.map((p) => row(p))}</div>
            </>
          )}
          {online && online.length === 0 && <p class="group-foot">{tr('places.nothingOnline')}</p>}
          <div style={{ marginTop: '14px' }}>
            <button class="plain-btn" onClick={() => void searchOnline()} disabled={searching}>
              <Globe size={16} />{searching ? tr('common.searching') : tr('places.searchOsm', { q: query })}
            </button>
            <p class="group-foot" style={{ marginLeft: 0 }}>{tr('places.osmNote')}</p>
          </div>
        </>
      )}
    </Sheet>
  )
}

// ---------- Source (sanad) ----------

const GRADE_ICON: Record<SourceGrade, typeof BadgeCheck> = { A: BadgeCheck, B: Building2, C: Users, D: Sigma, F: SunDim }

export function SanadSheet({ day }: { day: PrayerDay }) {
  const s = useStore()
  const Icon = GRADE_ICON[day.grade]
  const kind = s.timeKindOf(day)
  const via = s.tableVia()
  let detail: string
  if (day.grade === 'A' && day.officialSource) {
    detail = via === 'feed'
      ? tr('source.feedDetail')
      : tr('source.downloadedDetail')
    if (day.sunriseCalculated) detail += ` ${tr('source.sunriseCalculated', { name: s.name('sunrise') })}`
  } else if (day.grade === 'A') {
    detail = s.sourceSummary
  } else if (day.grade === 'B' || day.grade === 'C') {
    const m = s.nearbyMosque
    detail = (m && mosqueMethod(m)?.note) ?? gradeExplanation(day.grade)
  } else {
    detail = s.sourceSummary
  }
  const alternates = OBLIGATORY.filter((p) => day.alternate[p] != null)
  const jamaah = OBLIGATORY.filter((p) => day.jamaah[p] != null)
  // Only when today's times really are the authority's table, not a masjid's.
  const official = s.officialSourceIn(day.year)
  const page = day.grade === 'A' && official && day.officialSource === sourceLabel(official) ? officialPage(official) : null
  const opens = page && (page.zone
    ? tr('source.officialOpensZone', { site: page.site, zone: page.zone })
    : page.area
      ? tr('source.officialOpensArea', { site: page.site, area: page.area })
      : tr('source.officialOpens', { site: page.site }))
  // Where the app works the times out with a named authority's own method, link that authority to compare.
  const methodPage = !page && day.grade === 'D' && s.profile.source === 'authority' && s.method.id === s.profile.methodID
    ? authorityPage(s.profile.code) : null
  const link = page
    ? { url: page.url, title: tr('source.officialLink', { name: page.name }), note: opens }
    : methodPage
      ? { url: methodPage.url, title: tr('source.methodLink', { name: methodPage.name }), note: tr(methodPage.pickCity ? 'source.methodOpensCity' : 'source.methodOpens', { site: methodPage.site }) }
      : null
  return (
    <Sheet title={tr('source.title')} full>
      <h3 class="group-title" style={{ fontSize: '15px' }}>{tr('source.where')}</h3>
      <div class="group">
        <div class="item" style={{ alignItems: 'flex-start' }}>
          <Icon size={28} style={{ color: GRADE_TINT[day.grade], flex: 'none' }} />
          <div>
            <div class="headline">{timeKindTitle(kind)}</div>
            <div class="subhead">{day.officialSource ?? s.method.name}</div>
            <div class="footnote secondary" style={{ marginTop: '4px' }}>{timeKindExplanation(kind)}</div>
            <div class="footnote secondary" style={{ marginTop: '4px' }}>{detail}</div>
            <div class="footnote secondary" style={{ marginTop: '4px' }}>{missingTableAuthority(day)
              ? tr('source.noTableDetail', { authority: missingTableAuthority(day)! })
              : tr('source.gradeName', { grade: day.grade, name: gradeTitle(day.grade) })}</div>
            <div class="footnote secondary" style={{ marginTop: '4px' }}>{tr('settings.followAuthority')}</div>
          </div>
        </div>
        {link && (
          <a class="item" href={link.url} target="_blank" rel="noopener noreferrer" style={{ alignItems: 'flex-start' }}>
            <Globe size={22} style={{ color: 'var(--accent)', flex: 'none', marginTop: '2px' }} aria-hidden="true" />
            <div>
              <div class="label accent" style={{ fontWeight: 600 }}>{link.title}</div>
              <div class="footnote secondary" style={{ marginTop: '2px' }}>{link.note}</div>
            </div>
          </a>
        )}
      </div>
      {day.alternateSource && alternates.length > 0 && (
        <>
          <h3 class="group-title" style={{ fontSize: '15px' }}>{day.officialSource ?? tr('source.official')} · {day.alternateSource}</h3>
          <div class="group">{alternates.map((p) => <div class="item"><span class="label">{s.name(p, day.times.dhuhr)}</span><span class="value">{s.formatted(day.times[p])} · {s.formatted(day.alternate[p]!)}</span></div>)}</div>
          <p class="group-foot">{tr('source.differ')}</p>
        </>
      )}
      {day.mosqueName && jamaah.length > 0 && (
        <>
          <h3 class="group-title" style={{ fontSize: '15px' }}>{tr('source.jamaahAt', { name: day.mosqueName ?? '' })}</h3>
          <div class="group">{jamaah.map((p) => <div class="item"><span class="label">{s.name(p, day.times.dhuhr)}</span><span class="value">{s.formatted(day.jamaah[p]!)}</span></div>)}</div>
          <p class="group-foot">{tr('source.jamaahHelp')}</p>
        </>
      )}
      <h3 class="group-title" style={{ fontSize: '15px' }}>{tr('source.grades')}</h3>
      <div class="group">
        {(['A', 'B', 'C', 'D', 'F'] as SourceGrade[]).map((g) => (
          <div class="item" style={{ alignItems: 'flex-start' }}>
            <span class="grade-dot" style={{ background: GRADE_TINT[g] }}>{g}</span>
            <div><div class="subhead" style={{ fontWeight: 600 }}>{gradeTitle(g)}</div><div class="footnote secondary">{gradeExplanation(g)}</div></div>
          </div>
        ))}
      </div>
      <h3 class="group-title" style={{ fontSize: '15px' }}>{tr('source.helpVerify')}</h3>
      <div class="group">
        <a class="item" href="https://prayertimes.asia/verify.html?from=web-app" target="_blank" rel="noopener noreferrer" onClick={() => store.usageAction('tapVerify')}>
          <span class="label">{tr('source.helpVerifySub')}</span>
        </a>
      </div>
      <p class="group-foot">{tr('source.checked')}</p>
    </Sheet>
  )
}

// ---------- Calendar sanad ----------

function fmtYMD(d: { year: number; month: number; day: number } | null): string {
  if (!d) return '-'
  return new Intl.DateTimeFormat(appLocale(), { timeZone: 'UTC', weekday: 'short', day: 'numeric', month: 'short', year: 'numeric' })
    .format(new Date(Date.UTC(d.year, d.month - 1, d.day))).replace(',', '')
}

export function CalendarSheet() {
  const s = useStore()
  const now = useNow(60_000)
  useEffect(() => { void store.refreshData() }, [])
  const mine = s.communityAuthority
  return (
    <Sheet title={tr('calendar.title')} full>
      <HijriMonthCard />
      <h3 class="group-title" style={{ fontSize: '15px', marginTop: '22px' }}>{tr('calendar.byAuthority')}</h3>
      <div class="group">
        <label class="item">
          <span class="label">{tr('calendar.follows')}</span>
          <select value={s.prefs.communityAuthority ?? 'auto'} onChange={(e) => {
            const v = (e.target as HTMLSelectElement).value
            store.update((x) => { x.communityAuthority = v === 'auto' ? null : v })
          }}>
            <option value="auto">{tr('common.automaticWith', { name: mine ? authorityName(mine) : tr('common.none') })}</option>
            {AUTHORITIES.map((a) => <option value={a.id}>{a.name}</option>)}
          </select>
        </label>
      </div>
      <p class="group-foot">{tr('calendar.explain')}</p>
      {upcomingEvents(now, s.timeZone).map((u) => {
        const entries = s.announcements(u.event, u.hijriYear)
          .sort((a, b) => (a.authority === mine ? 0 : 1) - (b.authority === mine ? 0 : 1) || a.authority.localeCompare(b.authority))
        const announcedMine = entries.some((a) => a.authority === mine && a.status === 'announced')
        return (
          <section>
            <h3 class="group-title" style={{ fontSize: '15px' }}>{eventTitleIn(u.event, s.appLang)} {u.hijriYear} {tr('calendar.ah')}</h3>
            <div class="group">
              <div class="item" style={{ alignItems: 'flex-start' }}>
                <div class="label"><div class="subhead" style={{ fontWeight: 600 }}>{tr('calendar.expected')}</div><div class="caption secondary">{tr('calendar.estimateExplain')}</div></div>
                <div style={{ textAlign: 'right' }}><div class="subhead mono" style={{ fontWeight: 600 }}>{fmtYMD(expectedDate(u.event, u.hijriYear))}</div><div class="caption secondary" style={{ fontWeight: 800 }}>{tr('calendar.estimate')}</div></div>
              </div>
              {entries.map((a) => (
                <div class="item" style={{ alignItems: 'flex-start' }}>
                  <div class="label">
                    <div class="subhead" style={{ fontWeight: a.authority === mine ? 700 : 600 }}>{authorityName(a.authority)}</div>
                    <div class="caption secondary">{basisLabel(a.basis)}</div>
                    {a.source_url && <a class="caption accent" href={a.source_url} target="_blank" rel="noopener noreferrer">{tr('source.title')}</a>}
                  </div>
                  <div style={{ textAlign: 'right' }}>
                    <div class="subhead mono" style={{ fontWeight: 600 }}>{fmtYMD(announcementDate(a))}</div>
                    <div class="caption" style={{ fontWeight: 800, color: a.status === 'announced' ? 'var(--grade-a)' : 'var(--fg2)' }}>{a.status === 'announced' ? tr('calendar.announced') : tr('calendar.expected')}</div>
                  </div>
                </div>
              ))}
              {!announcedMine && mine && <div class="item footnote secondary">{tr('calendar.notYet', { name: authorityName(mine) })}</div>}
            </div>
          </section>
        )
      })}
      <p class="group-foot">{tr('calendar.sanad')}</p>
    </Sheet>
  )
}

// ---------- Journey ----------

export function JourneySheet() {
  const s = useStore()
  const now = useNow(60_000)
  const status = s.musafirStatus(now)
  const rules = s.musafirRules
  const g = status ? musafirGuidance(status, rules, s.naming, s.prefs.stayLonger) : null
  const on = s.prefs.musafirEnabled
  const km = status && status.kind !== 'home' ? status.distanceKm : null
  const today = s.day(now), tomorrow = s.day(noonDaysAfter(now, 1, s.timeZone))
  const home = s.prefs.home
  return (
    <Sheet title={tr('settings.journey')} full>
      <h3 class="journey-section">{tr('journey.sectionPlan')}</h3>
      {!on ? (
        <div class="glass card" style={{ marginTop: '10px' }}>
          <div style={{ fontSize: '20px', fontWeight: 700 }}>{tr('journey.musafirOffTitle')}</div>
          <p style={{ opacity: 0.9 }}>{tr('journey.musafirOffBody')}</p>
          <button class="pill-btn" onClick={() => store.update((x) => { x.musafirEnabled = true })}>{tr('journey.musafirOffButton')}</button>
        </div>
      ) : home && !s.prefs.homeConfirmed ? <HomeQuestion /> : <div class="glass card" style={{ marginTop: '10px' }}>
        {g && status ? (
          <>
            <div class="row" style={{ gap: '10px' }}>{status.kind === 'traveller' ? <span class="journey-badge"><TabJourney size={18} /></span> : <House size={28} />}<span style={{ fontSize: '22px', fontWeight: 700 }}>{g.title}</span></div>
            {km != null && <div style={{ margin: '8px 0' }}><span class="display mono" style={{ fontSize: '48px', fontWeight: 600 }}>{Math.round(km).toLocaleString(appLocale())}</span><span class="headline">  {tr('journey.fromHome', { km: '' }).trim()}</span></div>}
            <p style={{ margin: '6px 0', opacity: 0.9 }}>{g.body}</p>
            {status.kind === 'traveller' && (
              <div class="musafir-plan">
                {musafirPlan(rules, s.naming).map((r) => (
                  <div class="row" key={r.prayer}>
                    <div style={{ flex: 1 }}><div class="headline">{r.name}</div><div class="footnote" style={{ opacity: 0.75 }}>{r.join}</div></div>
                    <div style={{ textAlign: 'right' }}><div class="headline mono">{r.rakaat}</div><div class="footnote" style={{ opacity: 0.75 }}>{r.change}</div></div>
                  </div>
                ))}
              </div>
            )}
            {s.prefs.arrivedAt != null && (status.kind === 'traveller' || status.kind === 'settled') && <div class="subhead" style={{ fontWeight: 600, opacity: 0.8 }}>{musafirDayLine(s.daysHere(now), rules, s.profile.name || tr('journey.thisPlace'))}</div>}
            {s.prefs.arrivedAt != null && status.kind === 'traveller' && <div class="footnote" style={{ opacity: 0.8 }}>{tr('journey.endsAfter', { date: fmtDate(musafirLastDay(s.prefs.arrivedAt, rules).getTime(), { weekday: 'short', day: 'numeric', month: 'short' }) })}</div>}
          </>
        ) : (
          <><div style={{ fontSize: '22px', fontWeight: 700 }}>{tr('journey.setHome')}</div><p style={{ opacity: 0.85 }}>{tr('journey.setHomeHelp')}</p>
            <button class="pill-btn" onClick={() => openSheet({ kind: 'places', forHome: true })}><House size={16} /> {tr('journey.setHomeButton')}</button></>
        )}
      </div>}
      {on && status?.kind === 'traveller' && s.isRamadanDay(now) && (
        <div class="glass card" style={{ marginTop: '16px' }}>
          <div class="caps" style={{ opacity: 0.7 }}>{tr('journey.fasting')}</div>
          <p class="footnote" style={{ opacity: 0.9, margin: '8px 0 0' }}>{tr('journey.fastingHelp')}</p>
          <button class="pill-btn" style={{ marginTop: '10px' }} onClick={() => openSheet({ kind: 'ramadan' })}>{tr('journey.openRamadan')}</button>
        </div>
      )}
      {on && status?.kind === 'traveller' && s.asrSchool !== 'hanafi' && today && tomorrow && (
        <div class="glass card" style={{ marginTop: '16px' }}>
          <div class="caps" style={{ opacity: 0.7 }}>{tr('journey.combined')}</div>
          <p class="footnote" style={{ opacity: 0.85, margin: '8px 0 0' }}>{tr('journey.joinLead')}</p>
          <div style={{ marginTop: '10px' }}>
            <div class="headline">{tr('journey.pairAnd', { a: s.name('dhuhr'), b: s.name('asr') })}</div>
            <div class="mono">{tr('journey.windowRange', { from: s.formatted(today.times.dhuhr), to: s.formatted(today.times.maghrib) })}</div>
            <div class="footnote" style={{ opacity: 0.8 }}>{tr('journey.pairRakaat', { a: s.name('dhuhr'), na: 2, b: s.name('asr'), nb: 2 })}</div>
          </div>
          <div style={{ marginTop: '10px' }}>
            <div class="headline">{tr('journey.pairAnd', { a: s.name('maghrib'), b: s.name('isha') })}</div>
            <div class="mono">{tr('journey.windowBest', { from: s.formatted(today.times.maghrib), to: s.formatted(Math.ceil((today.times.maghrib + (tomorrow.times.fajr - today.times.maghrib) / 2) / 60_000) * 60_000) })}</div>
            <div class="footnote" style={{ opacity: 0.8 }}>{tr('journey.pairRakaat', { a: s.name('maghrib'), na: 3, b: s.name('isha'), nb: 2 })}</div>
          </div>
          <p class="footnote" style={{ opacity: 0.85 }}>{tr('journey.joinFoot', { name: s.name('fajr') })}</p>
        </div>
      )}
      <button class="glass card row" style={{ marginTop: '16px', width: '100%', textAlign: 'left' }} onClick={() => openSheet({ kind: 'flight' })}>
        <div style={{ flex: 1 }}><div class="headline">{tr('flight.open')}</div><div class="footnote" style={{ opacity: 0.75 }}>{tr('flight.openSub')}</div></div>
      </button>
      <h3 class="journey-section">{tr('journey.sectionSetup')}</h3>
      <p class="footnote" style={{ opacity: 0.75, margin: '0 0 6px' }}>{tr('journey.sectionSetupSub')}</p>
      <div class="glass card row" style={{ marginTop: '10px' }}>
        <div style={{ flex: 1 }}>
          <div class="caps" style={{ opacity: 0.7 }}>{tr('journey.home')}</div>
          <div class="headline">{home ? `${flag(placeProfile(home).code)} ${home.name}` : tr('settings.notSet')}</div>
          {home && placeSubtitle(home) && <div class="subhead" style={{ opacity: 0.75 }}>{placeSubtitle(home)}</div>}
        </div>
        <button class="plain-btn" onClick={() => openSheet({ kind: 'places', forHome: true })}><House size={16} />{home ? tr('journey.changeHome') : tr('journey.setHomeButton')}</button>
      </div>
      <div class="glass card" style={{ marginTop: '16px' }}>
        <div class="caps" style={{ opacity: 0.7, marginBottom: '10px' }}>{tr('journey.distance')}</div>
        {s.asrSchool === 'hanafi'
          ? <div class="subhead">{tr('journey.hanafi')}</div>
          : <>
            <Segmented value={s.prefs.musafirThresholdKm} onChange={(v) => store.update((x) => { x.musafirThresholdKm = v })}
              options={[{ value: 81, label: tr('journey.km81') }, { value: 89, label: tr('journey.km89') }]} />
            <div class="subhead" style={{ opacity: 0.85, marginTop: '10px' }}>{tr('journey.distanceHelp')}</div>
            <div class="subhead" style={{ opacity: 0.85, marginTop: '8px' }}>{tr('journey.shafii')}</div>
          </>}
        <div class="footnote" style={{ opacity: 0.75, marginTop: '10px' }}>{tr('journey.straightLine')}</div>
        {status && (() => {
          const c = musafirDistanceCheck(status, rules)
          // Keyed on the chosen distance so switching 81 km and 89 km replays the fade and the answer visibly refreshes.
          return c && (
            <div key={rules.thresholdKm} class={`distance-check ${c.counts ? 'yes' : 'no'}`}>
              {c.counts ? <CircleCheck size={20} /> : <CircleX size={20} />}<span>{c.text}</span>
            </div>
          )
        })()}
      </div>
      {on && (status?.kind === 'traveller' || status?.kind === 'settled') && (
        <div class="glass card" style={{ marginTop: '16px' }}>
          <div class="caps" style={{ opacity: 0.7, marginBottom: '6px' }}>{tr('journey.newJourney')}</div>
          <p class="footnote" style={{ opacity: 0.85, margin: '0 0 10px' }}>{tr('journey.newJourneyHelp', { km: Math.trunc(rules.thresholdKm) })}</p>
          <button class="pill-btn" onClick={() => s.startNewJourney()}>{tr('journey.newJourneyButton')}</button>
        </div>
      )}
      {on && (status?.kind === 'traveller' || s.prefs.stayLonger) && (
        <div class="glass card" style={{ marginTop: '16px' }}>
          <div class="caps" style={{ opacity: 0.7, marginBottom: '10px' }}>{tr('journey.stayTitle')}</div>
          <Segmented value={s.prefs.stayLonger ? 'long' : 'short'} onChange={(v) => store.update((x) => { x.stayLonger = v === 'long' })}
            options={[{ value: 'short', label: tr('journey.stayShort', { max: rules.school === 'hanafi' ? 15 : 3 }) }, { value: 'long', label: tr('journey.stayLong', { max: rules.school === 'hanafi' ? 15 : 3 }) }]} />
          <div class="subhead" style={{ opacity: 0.85, marginTop: '10px' }}>{tr('journey.stayHelp')}</div>
        </div>
      )}
      {on && status?.kind === 'traveller' && s.asrSchool !== 'hanafi' && (
        <div class="glass card" style={{ marginTop: '16px' }}>
          <div class="caps" style={{ opacity: 0.7, marginBottom: '6px' }}>{tr('join.title')}</div>
          <p class="footnote" style={{ opacity: 0.85, margin: '0 0 10px' }}>{tr('join.sub')}</p>
          <div class="row" style={{ gap: '8px' }}>
            {(['early', 'later'] as const).map((c) => (
              <button class="chip" style={{ flex: 1, justifyContent: 'center', minHeight: '44px', border: '2px solid ' + (s.prefs.joinChoice === c ? 'var(--accent)' : 'transparent'), background: s.prefs.joinChoice === c ? 'color-mix(in srgb, var(--accent) 22%, transparent)' : undefined }} aria-pressed={s.prefs.joinChoice === c}
                onClick={() => store.update((x) => { x.joinChoice = x.joinChoice === c ? 'none' : c })}>{c === 'early' ? tr('join.early') : tr('join.later')}</button>
            ))}
          </div>
          <div class="subhead" style={{ opacity: 0.85, marginTop: '10px' }}>{s.prefs.joinChoice === 'early' ? tr('join.earlyHelp') : s.prefs.joinChoice === 'later' ? tr('join.laterHelp') : tr('join.noneHelp')}</div>
          {s.prefs.joinChoice !== 'none' && (<>
            <div class="caption" style={{ opacity: 0.85, marginTop: '6px' }}>{tr('join.done')}</div>
            <button class="item" style={{ marginTop: '8px' }} onClick={() => openSheet({ kind: 'niat' })}><span class="label">{tr('join.niatOpen')}</span><ChevronRight size={16} class="secondary" /></button>
          </>)}
        </div>
      )}
      <ToggleItem label={tr('settings.musafirMode')} sub={tr('settings.musafirModeSub')} on={s.prefs.musafirEnabled} onChange={(v) => store.update((x) => { x.musafirEnabled = v })} />
      {s.prefs.trip.length > 0 && (
        <div class="glass card" style={{ marginTop: '16px' }}>
          <h3 class="journey-section" style={{ marginTop: 0 }}>{tr('journey.sectionTrips')}</h3>
          <p class="footnote" style={{ opacity: 0.75, margin: '0 0 8px' }}>{tr('journey.sectionTripsSub')}</p>
          {s.prefs.trip.slice(0, 12).map((t) => (
            <div class="row" style={{ gap: '10px', marginBottom: '8px' }}>
              <span>{profileFor(t.countryCode) ? flag(t.countryCode) : '🌏'}</span>
              <div style={{ flex: 1 }}><div class="subhead" style={{ fontWeight: 600 }}>{t.countryName}</div><div class="caption" style={{ opacity: 0.7 }}>{t.placeName}</div></div>
              <span class="caption" style={{ opacity: 0.75 }}>{fmtDate(t.arrived, { day: 'numeric', month: 'short', year: 'numeric' })}</span>
            </div>
          ))}
        </div>
      )}
      <p class="caption" style={{ opacity: 0.7, marginTop: '16px' }}>{tr('journey.notFatwa')}</p>
    </Sheet>
  )
}

// ---------- Alerts help, install, credits, makers ----------

export function AlertsHelpSheet() {
  const support = alertSupport()
  return (
    <Sheet title={tr('alertsHelp.title')}>
      <div class="help">
        {support === 'needs-install' && (
          <>
            <p class="headline">{tr('alertsHelp.iphone')}</p>
            <ol class="subhead">
              <li>{trWith('alertsHelp.step1', { icon: <Share size={15} /> })}</li>
              <li>{trWith('alertsHelp.step2', { icon: <SquarePlus size={15} /> })}</li>
              <li>{tr('alertsHelp.step3')}</li>
            </ol>
          </>
        )}
        {support === 'unsupported' && <p class="headline">{tr('alertsHelp.cant')}</p>}
        {support === 'supported' && <p class="headline">{tr('alertsHelp.blocked')}</p>}
        {support === 'supported' && <p class="subhead">{tr('alertsHelp.allow')}</p>}
        {!isDesktopApp() && <p class="subhead">{tr('alertsHelp.webOnly')} {tr('alertsHelp.calendarRings')}</p>}
        <button class="plain-btn" onClick={() => openSheet({ kind: 'feedback', about: 'broke' })}>{tr('alertsHelp.report')}</button>
        <button class="primary-btn" onClick={closeSheet}>{tr('common.ok')}</button>
      </div>
    </Sheet>
  )
}

export function InstallSheet() {
  return (
    <Sheet title={tr('install.addHome')}>
      <div class="help">
        {isIOS() ? (
          <ol class="subhead">
            <li>{trWith('alertsHelp.step1', { icon: <Share size={15} /> })}</li>
            <li>{trWith('install.step2', { icon: <SquarePlus size={15} /> })}</li>
            <li>{tr('install.tapAdd')}</li>
          </ol>
        ) : canInstall() ? (
          <button class="primary-btn" onClick={() => void install().then(closeSheet)}>{tr('install.title')}</button>
        ) : (
          <p class="subhead">{trWith('install.menuHow', { menu: tr('install.menu'), app: <b>{tr('install.app')}</b>, home: <b>{tr('install.addHome')}</b> })}</p>
        )}
      </div>
    </Sheet>
  )
}

const CREDITS: [string, string, string | null][] = [
  ['MUIS - Singapore', 'Contains information from the Muslim Prayer Timetable accessed from data.gov.sg, which is made available under the terms of the Singapore Open Data Licence version 1.0.', 'https://data.gov.sg/open-data-licence'],
  ['JAKIM e-Solat - Malaysia', 'Official prayer times by zone from Jabatan Kemajuan Islam Malaysia (e-solat.gov.my).', 'https://www.e-solat.gov.my'],
  ['Kemenag - Indonesia', 'Kementerian Agama (Bimas Islam) schedules via the myquran.com community API.', 'https://api.myquran.com'],
  ['KHEU - Brunei', 'Official prayer times by zone from the Ministry of Religious Affairs, Brunei (Kementerian Hal Ehwal Ugama), from its printed Taqwim.', 'https://www.mora.gov.bn'],
  ['Brunei timetable', 'The ministry\'s Taqwim, read and checked by Faruq Rasid\'s open prayertimes-database (GPL 3.0), with thanks.', 'https://github.com/ruqqq/prayertimes-database'],
  ['Jabatan Mufti Sarawak', 'Official prayer times for Sarawak\'s twelve zones from 1 January 2027, from Jabatan Mufti Negeri Sarawak.', 'https://muftinegeri.sarawak.gov.my/'],
  ['Sarawak timetable', 'Ragib, who makes simplesolat, told us about the twelve zones and shared the times in his open simplesolat-data (MIT licence), free for anyone to use. With thanks.', 'https://github.com/ragibkl/simplesolat-data'],
  ['FIANZ - New Zealand', 'Prayer timetables for 20 cities from the Federation of Islamic Associations of New Zealand. The app uses the city nearest to you.', 'https://fianz.com/prayer-times/'],
  ['Grande Mosquée de Paris - France', "The mosque's own method, checked against its published Paris timetable, is the default in France.", 'https://www.grandemosqueedeparis.fr/horaire-des-prieres-paris'],
  ['Muslim Judicial Council - South Africa', "South African times match the Council's published Cape Town times.", 'https://mjc.org.za/salaah-times/'],
  ['JAKIM zone boundaries', 'District-to-zone mapping from mptwaktusolat/malaysia.geojson, checked with ragibkl/simplesolat-data; the nearest district or town point is used.', 'https://github.com/mptwaktusolat/malaysia.geojson'],
  ['Calculation', 'In-browser solar calculation after praytimes.org; method presets as published by MUIS, JAKIM, Kemenag, the Muslim World League, Karachi, Umm al-Qura, Diyanet and others.', 'https://praytimes.org/wiki/Calculation_Methods'],
  ['Maps and places', 'Map data © OpenStreetMap contributors (ODbL), tiles © CARTO, masjid lists built weekly from OpenStreetMap with the Overpass API, place search through Nominatim.', 'https://www.openstreetmap.org/copyright'],
  ['Prayer rooms', 'The musolla database on GitHub (LGPL 3.0), started by the KalamApps and PrayerTime.SG teams and kept by volunteers, for prayer rooms in malls, schools and sports centres. Our copy and fixes are shared back in the open.', 'https://github.com/aarif86/musolla-database'],
  ['Icons and fonts', 'Lucide icons (ISC); Inter and Nunito (SIL Open Font Licence).', 'https://lucide.dev'],
  ['Community data', 'Masjid timetables and method confirmations from contributors, shared under CC-BY 4.0.', 'https://prayertimes.asia/verify.html'],
  ['Azan', "The azan voices are Asim Javed, from the ICR masjid's own collection on the Internet Archive (public domain, CC0), Ahmed Khalaf, his own recordings (CC BY 4.0), Moustafa El-Habib, recorded at age 3, son of Aarif Raziff, and the Makkah azan as recorded at Masjid al-Haram by Seyfula Islam (CC BY 3.0, Wikimedia Commons). The Al-Aqsa azan is \"Masjidul Aqsa Athan, Pt. 1\" from Athans from the Holy Lands (2018), courtesy of SIMTECHCDS (Simtech Productions, Durban), used with their kind permission. With thanks to them all.", 'https://archive.org/details/icr-friday-prayer-2nd-adhan-17th-may-2024-9th-dhul-qadah-1445-by-asim-javed'],
  ['Design', 'The Colour Bands look and the prayer colours are inspired by prayertimes.sg & my by Awsam Tech LLP, the Singapore and Malaysia app. It was built by a team at Awsam Tech LLP and redesigned by Ustaz Shahib Amin Syukran, with thanks to them both.', 'https://www.awsamtech.com/'],
  ['This app', 'Open source under the GNU AGPL 3.0 licence. Made by Aarif Raziff.', 'https://github.com/aarif86/PrayerTimesAsia'],
]

export function CreditsSheet() {
  return (
    <Sheet title={tr('settings.sources')} full>
      <div class="group" style={{ marginTop: '10px' }}>
        {CREDITS.map(([t, d, u]) => (
          <div class="item" style={{ display: 'block' }}>
            <div class="subhead" style={{ fontWeight: 600 }}>{t}</div>
            <div class="footnote secondary">{d}</div>
            {u && <a class="footnote accent" style={{ overflowWrap: 'anywhere' }} href={u} target="_blank" rel="noopener noreferrer">{u.replace('https://', '')}</a>}
          </div>
        ))}
      </div>
    </Sheet>
  )
}

export function MakersSheet({ placement }: { placement: string }) {
  return <Sheet label={tr('settings.aboutApp')}><MakersAbout placement={placement} country={store.offerCountry} /></Sheet>
}


/**
 * "Is Kuala Lumpur your home?" for a home the app only guessed (from where the
 * device was when the app was first opened). Until it is answered, Journey and
 * the musafir line say nothing about travelling.
 */
export function HomeQuestion() {
  const s = useStore()
  const home = s.prefs.home
  if (!home || s.prefs.homeConfirmed) return null
  return (
    <div class="glass card home-question" style={{ marginTop: '10px' }}>
      <div class="row" style={{ gap: '10px' }}><House size={28} /><span style={{ fontSize: '20px', fontWeight: 700 }}>{tr('places.isHome', { place: home.name })}</span></div>
      <p class="subhead" style={{ opacity: 0.85 }}>{tr('places.isHomeHelp')}</p>
      <div class="row" style={{ gap: '10px', flexWrap: 'wrap' }}>
        <button class="pill-btn" onClick={() => store.confirmHome()}>{tr('places.yesHome')}</button>
        <button class="plain-btn" onClick={() => openSheet({ kind: 'places', forHome: true })}>{tr('journey.changeHome')}</button>
      </div>
    </div>
  )
}
