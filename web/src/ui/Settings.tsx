import { alertMode } from '../core/alertMode'
import { useEffect, useRef, useState } from 'preact/hooks'
import { House, Search, X, AlarmClock, ArrowDownToLine, ArrowRightLeft, BookOpen, Briefcase, CalendarPlus, Check, ChevronLeft, ChevronRight, CircleCheck, CircleHelp, Clock, Download, Gift, Globe, Hand, Info, Lightbulb, Sparkles, Mail, MapPin, MapPinned, MapPinOff, MoonStar, Printer, Share2, Smartphone, Star, TabletSmartphone, Type, UserPlus, Wrench } from 'lucide-preact'
import { JAKIM_ZONES } from '../core/jakimZones'
import { ALL_METHODS, CUSTOM_ANGLES, customAngles, customMethodID } from '../core/methods'
import { feedName, FEEDS_BASE, jakimPin, jakimPinZone, jakimZoneInYear, nearestJakimZone } from '../core/official'
import { NAMING_LABEL, NAMING_LANGUAGE, NAMING_STYLES, PRAYERS, type NamingStyle } from '../core/prayer'
import { flag, profileMethod } from '../core/regions'
import { downloadICS, anyAlarm, WORK_PRAYERS } from '../services/notifications'
import { APP_LANGUAGES, type AppLanguage, TODAY_STYLES, type Appearance, type TodayStyle } from '../services/prefs'
import { browserLocales, store, useNow, useStore } from '../services/store'
import { openSheet, Segmented, SelectItem, Switch, ToggleItem } from './common'
import { NowLineChip, nowLineWords } from './nowLine'
import { sunnahFor } from '../core/sunnah'
import { FunRemindersPage } from './FunReminders'
import { ourCards } from '../core/communityCards'
import { MakersCard, PICKS_NAME } from './Makers'
import { TabJourney } from './icons'
import { canInstall, install, isStandalone, phoneAppOffer } from './pwa'
import { getDesktopSettings, isDesktopApp, setKeepRunning, setStartOnLogin, type DesktopSettings } from '../services/desktop'
import { SEASON_PREVIEWS, type SeasonPreview } from '../core/season'
import { daysToRamadan } from './Ramadan'
import { BrandIcon, type Brand } from './brandIcons'

import { VERSION } from './version'
import { APP_LANGUAGE_LABEL, appLangFromLocales, methodNote, styleLabel, tr } from '../core/appWords'
import { cleanNudges, NUDGE_MAX, NUDGE_PRAYERS } from '../core/nudge'
export { VERSION }




function Group({ title, children, foot, id }: { title?: string; children: preact.ComponentChildren; foot?: preact.ComponentChildren; id?: string }) {
  return (
    <section id={id}>
      {title && <h2 class="group-title">{title}</h2>}
      <div class="group">{children}</div>
      {foot && <p class="group-foot">{foot}</p>}
    </section>
  )
}

const LINKS = {
  faq: 'https://prayertimes.asia/#faq',
  join: 'https://prayertimes.asia/join?from=web-app',
  verify: 'https://prayertimes.asia/verify.html?from=web-app',
  newLook: 'https://prayertimes.asia/new-look.html',
  whatsNew: 'https://prayertimes.asia/whatsnew.html',
  picksRules: 'https://prayertimes.asia/barakah-picks.html',
}

/** Our accounts, in the order the Follow us page shows them. Same list in iOS and Android SettingsLinks. */
const FOLLOW: { brand: Brand; name: string; handle: string; color: string; url: string }[] = [
  { brand: 'instagram', name: 'Instagram', handle: '@prayertimesasia', color: '#E1306C', url: 'https://www.instagram.com/prayertimesasia' },
  { brand: 'facebook', name: 'Facebook', handle: 'Prayer Times Asia', color: '#1877F2', url: 'https://www.facebook.com/profile.php?id=61597134915436' },
  { brand: 'threads', name: 'Threads', handle: '@prayertimesasia', color: '#000000', url: 'https://www.threads.com/@prayertimesasia' },
  { brand: 'tiktok', name: 'TikTok', handle: '@prayertimesasia', color: '#000000', url: 'https://www.tiktok.com/@prayertimesasia' },
  { brand: 'youtube', name: 'YouTube', handle: '@PrayerTimesAsia', color: '#FF0000', url: 'https://www.youtube.com/@PrayerTimesAsia' },
  { brand: 'whatsapp', name: 'WhatsApp', handle: '', color: '#25D366', url: 'https://wa.me/message/TZGPNQR3MDUVF1' },
]

type Page = 'location' | 'times' | 'accuracy' | 'look' | 'language' | 'ramadan' | 'tracker' | 'hadith' | 'fun' | 'move' | 'privacy' | 'help' | 'picks' | 'follow' | 'about' | 'whatsnew'

/** A main page row: a small coloured icon, the name, and the current choice on the right. */
function NavItem({ icon, color, label, value, onClick, id }: { icon: preact.ComponentChildren; color: string; label: string; value?: string; onClick: () => void; id?: string }) {
  return (
    <button class="item nav-item" id={id} onClick={onClick}>
      <span class="nav-icon" style={{ background: color }}>{icon}</span>
      <span class="label">{label}</span>
      {value && <span class="value">{value}</span>}
      <ChevronRight size={16} class="secondary" />
    </button>
  )
}

/**
 * Settings, laid out the way Apple lays out its own: a short main page of rows
 * that show the current choice, and every detail one tap deeper. Same groups as
 * iOS SettingsView.swift and Android SettingsScreen.kt.
 */
export function SettingsScreen() {
  const [page, setPage] = useState<Page | null>(null)
  const look = useStore().prefs.todayStyle
  const go = (next: Page | null) => { setPage(next); window.scrollTo({ top: 0 }) }
  useEffect(() => {
    if (store.demo && new URLSearchParams(location.search).get('settings') === 'makers') {
      setTimeout(() => document.getElementById('makers')?.scrollIntoView({ block: 'start' }), 300)
    }
  }, [])
  if (!page) return <SettingsMain go={go} />
  const back = page === 'accuracy' ? () => go('times') : () => go(null)
  const titles: Record<Page, string> = {
    location: tr('settings.location'), times: tr('settings.prayerTimes'), accuracy: tr('settings.howAccurate'), look: tr('settings.textTime'),
    language: tr('settings.language'), ramadan: tr('settings.ramadan'), tracker: tr('settings.trackerOn'), hadith: tr('settings.hadith'), fun: tr('settings.funReminders'),
    move: tr('settings.movePhone'), privacy: tr('settings.privacyStored'), help: tr('settings.helpQuestions'), picks: PICKS_NAME, follow: tr('settings.followUs'), about: tr('settings.aboutCredits'), whatsnew: tr('desktop.whatsNew'),
  }
  return (
    <div class={`page settings v12s v12st st-${look}`}>
      <button class="settings-back" onClick={back}><ChevronLeft size={20} />{page === 'accuracy' ? tr('settings.prayerTimes') : tr('settings.title')}</button>
      <h1 class="h-title settings-sub-title">{titles[page]}</h1>
      {page === 'location' && <LocationPage />}
      {page === 'times' && <PrayerTimesPage openAccuracy={() => go('accuracy')} />}
      {page === 'accuracy' && <Group><p class="item footnote" style={{ display: 'block', lineHeight: 1.4 }}>{tr('settings.accuracyFoot')}</p></Group>}
      {page === 'look' && <LookPage />}
      {page === 'language' && <LanguagePage />}
      {page === 'ramadan' && <RamadanPage />}
      {page === 'tracker' && <TrackerPage />}
      {page === 'hadith' && <HadithPage />}
      {page === 'fun' && <FunPage />}
      {page === 'move' && <MovePage />}
      {page === 'privacy' && <PrivacyPage />}
      {page === 'help' && <HelpPage />}
      {page === 'picks' && <PicksPage />}
      {page === 'follow' && <FollowPage />}
      {page === 'about' && <AboutPage />}
      {page === 'whatsnew' && <WhatsNewPage />}
    </div>
  )
}


const LOOK_PICTURES = import.meta.glob('../assets/looks/*.webp', { eager: true, import: 'default', query: '?url' }) as Record<string, string>

/** Light or dark right now: the page sets it on the root, so Auto shows what is on screen. */
function useShownScheme(): 'light' | 'dark' {
  const read = () => (document.documentElement.dataset.theme === 'light' ? 'light' : 'dark')
  const [scheme, setScheme] = useState<'light' | 'dark'>(read)
  useEffect(() => {
    const watch = new MutationObserver(() => setScheme(read()))
    watch.observe(document.documentElement, { attributes: true, attributeFilter: ['data-theme'] })
    return () => watch.disconnect()
  }, [])
  return scheme
}

/**
 * Top of Settings: Light, Dark or Auto, and the five looks as pictures of their top two thirds.
 * Settings, then a look: two taps. The full Look and feel page stays below.
 */
function LookStrip() {
  const p = useStore().prefs
  const scheme = useShownScheme()
  const row = useRef<HTMLDivElement>(null)
  useEffect(() => {
    const on = row.current?.querySelector<HTMLElement>('[aria-checked="true"]')
    if (on && row.current) row.current.scrollLeft = Math.max(0, on.offsetLeft - 16)
  }, [])
  return (
    <section class="look-strip" aria-label={tr('settings.groupThemes')}>
      <div class="look-strip-head">
        <h2 class="group-title">{tr('settings.groupThemes')}</h2>
        <Segmented value={p.appearance} onChange={(v) => store.update((x) => { x.appearance = v as Appearance })}
          options={[{ value: 'system', label: tr('menu.auto') }, { value: 'light', label: tr('menu.light') }, { value: 'dark', label: tr('menu.dark') }]} />
      </div>
      <div class="look-row" ref={row} role="radiogroup" aria-label={tr('settings.prayerScreen')}>
        {TODAY_STYLES.map((t) => (
          <button class="look-tile" role="radio" aria-checked={p.todayStyle === t} aria-label={styleLabel(t)}
            onClick={() => store.update((x) => { x.todayStyle = t as TodayStyle })}>
            <span class="look-pic" style={{ backgroundImage: `url(${LOOK_PICTURES[`../assets/looks/${t}-${scheme}.webp`]})` }}>
              {p.todayStyle === t && <span class="look-tick"><Check size={13} strokeWidth={3.5} /></span>}
            </span>
            <span class="look-name">{styleLabel(t)}</span>
          </button>
        ))}
      </div>
    </section>
  )
}

interface SearchHit { title: string; page: string; icon: preact.ComponentChildren; color: string; dest: Page | 'alerts' | 'places'; words: string }

const fold = (t: string) => t.normalize('NFD').replace(/\p{M}+/gu, '').toLowerCase()

/** Settings search: every setting that matches by its name or by words people really use. */
function searchHits(query: string): SearchHit[] {
  const alertsPage = tr('settings.alertsAlarms'), timesPage = tr('settings.prayerTimes'), lookPage = tr('settings.textTime'), privacyPage = tr('settings.privacy')
  const prayerScreen = tr('phone.settings.prayerScreenLocation')
  const i = (n: preact.ComponentChildren) => n
  const A = <AlarmClock size={17} />, T = <Clock size={17} />, L = <Type size={17} />, P = <MapPin size={17} />, H = <Hand size={17} />
  const index: SearchHit[] = [
    { title: alertsPage, page: alertsPage, icon: A, color: '#ff453a', dest: 'alerts', words: 'azan adhan athan sound voice notify alarm silent reminder before prayer friday jumaat wake up subuh fajr sahur' },
    { title: tr('settings.azan'), page: alertsPage, icon: A, color: '#ff453a', dest: 'alerts', words: 'azan adhan athan sound voice tone muezzin' },
    { title: tr('settings.funReminders'), page: alertsPage, icon: <Sparkles size={17} />, color: '#e0a526', dest: 'alerts', words: 'fun rhyme bulletin surprise playful lines notification text' },
    { title: tr('settings.location'), page: tr('settings.location'), icon: P, color: '#0a84ff', dest: 'location', words: 'place city gps auto' },
    { title: tr('journey.home'), page: prayerScreen, icon: i(<House size={17} />), color: '#0a84ff', dest: 'places', words: 'where is my home postcode set change travel distance' },
    { title: tr('settings.musafirMode'), page: prayerScreen, icon: <TabJourney size={17} />, color: '#0a84ff', dest: 'places', words: 'travel traveller shorten jamak qasar journey 81 89 km marhalah' },
    { title: timesPage, page: timesPage, icon: T, color: '#2f9e8f', dest: 'times', words: 'calculation method authority jakim muis kemenag asr shafii hanafi timetable download' },
    { title: tr('settings.method'), page: timesPage, icon: T, color: '#2f9e8f', dest: 'times', words: 'calculation authority angles rules country' },
    { title: tr('settings.names'), page: timesPage, icon: T, color: '#2f9e8f', dest: 'times', words: 'subuh fajr zohor dhuhr asar isyak' },
    { title: tr('settings.hijriAdjust'), page: timesPage, icon: T, color: '#2f9e8f', dest: 'times', words: 'islamic calendar date moon sighting day' },
    { title: tr('settings.addToCalendar'), page: timesPage, icon: T, color: '#2f9e8f', dest: 'times', words: 'calendar export' },
    { title: lookPage, page: lookPage, icon: L, color: '#bf5af2', dest: 'look', words: 'look style picture theme' },
    { title: tr('settings.appearance'), page: lookPage, icon: L, color: '#bf5af2', dest: 'look', words: 'dark mode light auto night theme' },
    { title: tr('settings.biggerText'), page: lookPage, icon: L, color: '#bf5af2', dest: 'look', words: 'font size large readable accessibility' },
    { title: tr('settings.hour24'), page: lookPage, icon: L, color: '#bf5af2', dest: 'look', words: 'time format 12 hour am pm military' },
    { title: tr('settings.showNowPill'), page: lookPage, icon: L, color: '#bf5af2', dest: 'look', words: 'next prayer countdown left to pray top line banner hide other tabs' },
    { title: tr('settings.showSunnah'), page: lookPage, icon: L, color: '#bf5af2', dest: 'look', words: 'sunnah rawatib before after rakaat chips' },
    { title: tr('settings.openingDial'), page: lookPage, icon: L, color: '#bf5af2', dest: 'look', words: 'opening animation splash start moving dial' },
    { title: tr('settings.surprises'), page: lookPage, icon: L, color: '#bf5af2', dest: 'look', words: 'little surprises touches jumuah friday qibla glow' },
    { title: tr('settings.language'), page: tr('settings.language'), icon: <Globe size={17} />, color: '#0a84ff', dest: 'language', words: 'english malay bahasa indonesia french turkish arabic urdu bengali' },
    { title: tr('settings.ramadan'), page: tr('settings.ramadan'), icon: <MoonStar size={17} />, color: '#3a3480', dest: 'ramadan', words: 'fasting puasa sahur suhoor iftar berbuka imsak' },
    { title: tr('settings.trackerOn'), page: tr('settings.trackerOn'), icon: <CircleCheck size={17} />, color: '#30d158', dest: 'tracker', words: 'tick log prayed streak ring rest days rug haid nifas' },
    { title: tr('settings.hadith'), page: tr('settings.hadith'), icon: <BookOpen size={17} />, color: '#a2845e', dest: 'hadith', words: 'hadith' },
    { title: tr('settings.movePhone'), page: tr('settings.movePhone'), icon: <ArrowRightLeft size={17} />, color: '#32ade6', dest: 'move', words: 'transfer backup restore qr export import new phone' },
    { title: privacyPage, page: privacyPage, icon: H, color: '#0a84ff', dest: 'privacy', words: 'data analytics permission' },
    { title: tr('settings.usage'), page: privacyPage, icon: H, color: '#0a84ff', dest: 'privacy', words: 'anonymous usage counts analytics telemetry switch off' },
    { title: tr('settings.help'), page: tr('settings.help'), icon: <CircleHelp size={17} />, color: '#ff9f0a', dest: 'help', words: 'faq questions answers' },
    { title: tr('settings.followUs'), page: tr('settings.followUs'), icon: <UserPlus size={17} />, color: '#e1306c', dest: 'follow', words: 'social instagram facebook threads tiktok youtube whatsapp news' },
    { title: tr('settings.aboutCredits'), page: tr('settings.aboutCredits'), icon: <Info size={17} />, color: '#8e8e93', dest: 'about', words: 'version credits thanks terms privacy policy' },
  ]
  const tokens = fold(query).trim().split(/\s+/).filter(Boolean)
  if (!tokens.length) return []
  const seen = new Set<string>()
  const scored: { score: number; hit: SearchHit }[] = []
  for (const hit of index) {
    const name = fold(hit.title), words = fold(`${hit.words} ${hit.page}`)
    let score = 0, ok = true
    for (const t of tokens) {
      if (name.startsWith(t)) score += 6
      else if (name.includes(` ${t}`)) score += 5
      else if (name.includes(t)) score += 4
      else if (words.split(' ').some((w) => w.startsWith(t))) score += 2
      else if (words.includes(t)) score += 1
      else { ok = false; break }
    }
    if (!ok || seen.has(name + hit.page)) continue
    seen.add(name + hit.page)
    scored.push({ score, hit })
  }
  return scored.sort((a, b) => b.score - a.score).map((x) => x.hit)
}

function SettingsSearch({ go, cancel }: { go: (p: Page) => void; cancel: () => void }) {
  const [q, setQ] = useState('')
  const hits = searchHits(q)
  const suggestions = [tr('settings.azan'), tr('settings.appearance'), tr('journey.home'), tr('settings.language'), tr('settings.hour24'), tr('settings.trackerOn')]
  const pick = (h: SearchHit) => {
    if (h.dest === 'alerts') openSheet({ kind: 'wakeup' })
    else if (h.dest === 'places') openSheet({ kind: 'places' })
    else go(h.dest)
  }
  const chips = (
    <div class="search-chips">{suggestions.map((w) => <button class="search-chip" onClick={() => setQ(w)}>{w}</button>)}</div>
  )
  return (
    <>
      <div class="settings-search-bar">
        <label class="search-box">
          <Search size={17} class="secondary" />
          <input type="text" autoFocus placeholder={tr('search.settings')} value={q} aria-label={tr('search.settings')}
            onInput={(e) => setQ((e.target as HTMLInputElement).value)} />
          {q && <button class="search-clear" aria-label={tr('common.remove')} onClick={() => setQ('')}><X size={14} /></button>}
        </label>
        <button class="plain-btn" onClick={cancel}>{tr('phone.cancel')}</button>
      </div>
      {!q.trim() && (<><h3 class="group-title" style={{ fontSize: '13px' }}>{tr('search.try')}</h3>{chips}<p class="group-foot">{tr('search.help')}</p></>)}
      {q.trim() && hits.length === 0 && (
        <div class="search-empty"><Search size={26} /><b>{tr('search.none', { q: q.trim() })}</b><span>{tr('search.noneHelp')}</span>{chips}</div>
      )}
      {hits.length > 0 && (
        <>
          <h3 class="group-title" style={{ fontSize: '13px' }}>{tr('search.found', { n: hits.length })}</h3>
          <Group>
            {hits.map((h) => <NavItem icon={h.icon} color={h.color} label={h.title} value={h.page} onClick={() => pick(h)} />)}
          </Group>
        </>
      )}
    </>
  )
}

function SettingsMain({ go }: { go: (p: Page) => void }) {
  const s = useStore()
  const [searching, setSearching] = useState(false)
  const p = s.prefs
  const appOffer = phoneAppOffer()
  const counts = { notify: 0, alarm: 0 }
  for (const pr of PRAYERS) { const m = alertMode(p, pr); if (m !== 'off') counts[m]++ }
  const alertsSummary = counts.notify + counts.alarm === 0 && !anyAlarm(p) ? tr('settings.nothingOn')
    : [counts.notify && tr('settings.nNotify', { n: counts.notify }), counts.alarm && tr('settings.nAlarms', { n: counts.alarm })].filter(Boolean).join(', ') || tr('common.on')
  const language = APP_LANGUAGE_LABEL[p.appLanguageOverride ?? appLangFromLocales(browserLocales())]
  const share = async () => {
    const text = tr('settings.shareText')
    const url = 'https://prayertimes.asia'
    try {
      if (navigator.share) { await navigator.share({ title: 'Prayer Times Asia', text, url }); return }
    } catch { return }
    try { await navigator.clipboard.writeText(`${text} ${url}`) } catch { /* nothing more to do */ }
  }
  const onOff = (on: boolean) => (on ? tr('common.on') : tr('common.off'))
  return (
    <div class={`page settings v12s v12st st-main st-${s.prefs.todayStyle}`}>
      {searching ? <SettingsSearch go={go} cancel={() => setSearching(false)} /> : (<>
      <h1 class="h-title" style={{ margin: '28px 0 4px' }}>{tr('settings.title')}</h1>
      <button class="search-box settings-search-open" onClick={() => setSearching(true)} aria-label={tr('search.settings')}>
        <Search size={17} class="secondary" /><span class="secondary">{tr('search.settings')}</span>
      </button>
      <LookStrip />
      <AppCard onClick={() => go('about')} />

      <Group title={tr('settings.groupPrayer')} foot={`${tr('settings.footPrayer')} ${tr('settings.funMoved')}`}>
        <NavItem icon={<MapPin size={17} />} color="#0a84ff" label={tr('settings.location')} value={s.activePlace?.name ?? tr('settings.notSet')} onClick={() => go('location')} />
        <NavItem icon={<Clock size={17} />} color="#2f9e8f" label={tr('settings.prayerTimes')} value={s.method.shortName} onClick={() => go('times')} />
        <NavItem icon={<AlarmClock size={17} />} color="#ff453a" label={tr('settings.alertsAlarms')} value={alertsSummary} onClick={() => openSheet({ kind: 'wakeup' })} />
      </Group>

      <Group title={tr('settings.groupTextLang')} foot={tr('settings.footTextLang')}>
        <NavItem icon={<Type size={17} />} color="#bf5af2" label={tr('settings.textTime')} value={p.largeText ? tr('settings.biggerText') : ''} onClick={() => go('look')} />
        <NavItem icon={<Globe size={17} />} color="#0a84ff" label={tr('settings.language')} value={language} onClick={() => go('language')} />
      </Group>

      <Group title={tr('settings.groupDevices')} foot={tr('settings.footDevices')}>
        {appOffer && (
          <a class="item nav-item" href={appOffer.href} target={appOffer.kind === 'ask' ? undefined : '_blank'} rel="noopener">
            <span class="nav-icon" style={{ background: '#5e5ce6' }}><Smartphone size={17} /></span><span class="label">{appOffer.title}</span><ChevronRight size={16} class="secondary" />
          </a>
        )}
        {!isStandalone() && (
          <NavItem icon={<TabletSmartphone size={17} />} color="#5e5ce6" label={tr('settings.addHome')}
            onClick={() => (canInstall() ? void install() : openSheet({ kind: 'install' }))} />
        )}
        <NavItem icon={<ArrowRightLeft size={17} />} color="#32ade6" label={tr('settings.movePhone')} onClick={() => go('move')} />
      </Group>

      {isDesktopApp() && <DesktopGroup go={go} />}

      <Group title={tr('settings.groupWorship')} foot={tr('settings.footWorship')}>
        <NavItem icon={<MoonStar size={17} />} color="#3a3480" label={tr('settings.ramadan')}
          value={p.seasonPreview === 'off' ? tr('settings.ramadanStarts') : tr('settings.pretendOn')} onClick={() => go('ramadan')} />
        <NavItem icon={<CircleCheck size={17} />} color="#30d158" label={tr('settings.trackerOn')} value={onOff(p.trackerEnabled)} onClick={() => go('tracker')} />
        <NavItem icon={<BookOpen size={17} />} color="#a2845e" label={tr('settings.hadith')} value={onOff(p.showHadith || p.hadithInAlerts)} onClick={() => go('hadith')} />
      </Group>

      <Group title={tr('settings.groupData')} foot={tr('settings.footData')}>
        <NavItem icon={<Hand size={17} />} color="#0a84ff" label={tr('settings.privacyStored')} onClick={() => go('privacy')} />
      </Group>

      <Group title={tr('settings.help')} foot={tr('helpfix.footer')}>
        <NavItem icon={<CircleHelp size={17} />} color="#ff9f0a" label={tr('settings.helpQuestions')} onClick={() => go('help')} />
        <NavItem icon={<Wrench size={17} />} color="#ff453a" label={tr('settings.sendNoteProblem')} onClick={() => openSheet({ kind: 'feedback' })} />
      </Group>

      <Group id="makers" title={tr('settings.groupShareAbout')}>
        <NavItem icon={<Share2 size={17} />} color="#30d158" label={tr('settings.share')} onClick={() => void share()} />
        <NavItem icon={<UserPlus size={17} />} color="#e1306c" label={tr('settings.followUs')} onClick={() => go('follow')} />
        <NavItem icon={<Star size={17} />} color="#ffb800" label={tr('settings.rateApp')} onClick={() => openSheet({ kind: 'review' })} />
        <NavItem icon={<Gift size={17} />} color="#e0634f" label={PICKS_NAME} value={onOff(p.showOffers)} onClick={() => go('picks')} />
        <NavItem icon={<Info size={17} />} color="#8e8e93" label={tr('settings.aboutCredits')} onClick={() => go('about')} />
      </Group>
      <p class="group-foot" style={{ textAlign: 'center', marginTop: '18px' }}>{tr('settings.versionN', { v: VERSION })}</p>
      </>)}
    </div>
  )
}

/** Only in the Windows app: open at start, keep running by the clock, and what's new. */
function DesktopGroup({ go }: { go: (p: Page) => void }) {
  const [d, setD] = useState<DesktopSettings | null>(null)
  useEffect(() => { void getDesktopSettings().then((v) => v && setD(v)) }, [])
  return (
    <Group title={tr('desktop.group')}>
      {d && <ToggleItem label={tr('desktop.startOnLogin')} sub={tr('desktop.startOnLoginSub')} on={d.startOnLogin}
        onChange={(v) => { setD({ ...d, startOnLogin: v }); void setStartOnLogin(v).then((r) => r !== undefined && setD((x) => x && { ...x, startOnLogin: r })) }} />}
      {d && <ToggleItem label={tr('desktop.keepRunning')} sub={tr('desktop.keepRunningSub')} on={d.keepRunning}
        onChange={(v) => { setD({ ...d, keepRunning: v }); void setKeepRunning(v) }} />}
      <NavItem icon={<Sparkles size={17} />} color="#ffb800" label={tr('desktop.whatsNew')} onClick={() => go('whatsnew')} />
    </Group>
  )
}

function WhatsNewPage() {
  return (
    <Group title={tr('desktop.whatsNewIntro')} foot={tr('settings.versionN', { v: VERSION })}>
      <p class="item footnote" style={{ display: 'block', lineHeight: 1.4 }}>{tr('desktop.whatsNew1')}</p>
      <p class="item footnote" style={{ display: 'block', lineHeight: 1.4 }}>{tr('desktop.whatsNew2')}</p>
      <p class="item footnote" style={{ display: 'block', lineHeight: 1.4 }}>{tr('desktop.whatsNew3')}</p>
      <p class="item footnote" style={{ display: 'block', lineHeight: 1.4 }}>{tr('desktop.whatsNew4')}</p>
    </Group>
  )
}

function LocationPage() {
  const s = useStore()
  const p = s.prefs
  return (
    <>
      <Group foot={tr('settings.placeFoot')}>
        <button class="item" onClick={() => openSheet({ kind: 'places' })}>
          <span class="label">{tr('settings.place')}</span><span class="value">{s.activePlace?.name ?? tr('settings.notSet')}</span><ChevronRight size={16} class="secondary" />
        </button>
      </Group>
      <Group title={tr('settings.travel')} foot={tr('settings.travelAsk')}>
        <ToggleItem label={tr('settings.musafirMode')} sub={tr('settings.musafirModeSub')} on={p.musafirEnabled} onChange={(v) => store.update((x) => { x.musafirEnabled = v })} />
        {p.musafirEnabled && (
          <button class="item" onClick={() => openSheet({ kind: 'journey' })}><TabJourney size={20} /><span class="label">{tr('settings.myJourneys')}</span><ChevronRight size={16} class="secondary" /></button>
        )}
      </Group>
    </>
  )
}

function PrayerTimesPage({ openAccuracy }: { openAccuracy: () => void }) {
  const s = useStore()
  const p = s.prefs
  const place = s.activePlace
  const source = s.officialSource
  const feed = source ? feedName(source) : null
  const timetable = !source ? tr('settings.calculated')
    : s.hasTable() ? (s.tableVia() === 'feed' ? tr('settings.officialFeed') : tr('settings.officialDownloaded')) : tr('settings.officialLater')
  return (
    <>
      <Group foot={<>{s.sourceSummary} {tr('settings.followAuthority')}</>}>
        <div class="item"><span class="label">{tr('settings.countryRules')}</span><span class="value">{s.profile.code ? `${flag(s.profile.code)} ${s.profile.name}` : s.profile.name}</span></div>
        <div class="item"><span class="label">{tr('settings.timesFrom')}</span><span class="value">{s.method.shortName}</span></div>
        <div class="item"><span class="label">{tr('settings.timetable')}</span><span class="value">{timetable}</span></div>
        {source && (
          <button class="item" onClick={() => store.refreshOfficial()}><Download size={20} /><span class="label">{tr('settings.downloadAgain')}</span></button>
        )}
        <button class="item" onClick={openAccuracy}><span class="label">{tr('settings.howAccurate')}</span><ChevronRight size={16} class="secondary" /></button>
      </Group>

      <Group title={tr('settings.calculation')} foot={<>{tr('settings.calcFootShort')} {customAngles(p.methodOverrideID) ? tr('settings.customFoot') : methodNote(s.method)}</>}>
        <SelectItem label={tr('settings.method')} value={customAngles(p.methodOverrideID) ? 'custom' : p.methodOverrideID ?? 'auto'}
          options={[{ value: 'auto', label: tr('common.automaticWith', { name: profileMethod(s.profile).shortName }) }, ...ALL_METHODS.map((m) => ({ value: m.id, label: m.name })), { value: 'custom', label: tr('settings.methodCustom') }]}
          onChange={(v) => store.update((x) => {
            if (v === 'custom') {
              // Start from the angles the person uses now (snapped to half degrees).
              const m = s.method
              x.methodOverrideID = customMethodID(m.fajrAngle, m.ishaAngle ?? 17)
            } else x.methodOverrideID = v === 'auto' ? null : v
          })} />
        {customAngles(p.methodOverrideID) && (() => {
          const [fa, ia] = customAngles(p.methodOverrideID)!
          const degrees = CUSTOM_ANGLES.map((d) => ({ value: String(d), label: tr('settings.customDegrees', { n: d }) }))
          return <>
            <SelectItem label={tr('settings.customFajr')} value={String(fa)} options={degrees}
              onChange={(v) => store.update((x) => { x.methodOverrideID = customMethodID(Number(v), ia) })} />
            <SelectItem label={tr('settings.customIsha')} value={String(ia)} options={degrees}
              onChange={(v) => store.update((x) => { x.methodOverrideID = customMethodID(fa, Number(v)) })} />
          </>
        })()}
        <SelectItem label={tr('settings.asr')} value={p.asrOverride ?? 'auto'}
          options={[{ value: 'auto', label: tr('common.automaticWith', { name: s.profile.asr === 'hanafi' ? tr('settings.hanafi') : tr('settings.shafii') }) }, { value: 'standard', label: tr('settings.shafiiStandard') }, { value: 'hanafi', label: tr('settings.hanafi') }]}
          onChange={(v) => store.update((x) => { x.asrOverride = v === 'auto' ? null : (v as 'standard' | 'hanafi') })} />
        {s.method.id === 'jakim' && place && (
          <SelectItem label={tr('settings.jakimZone')} value={p.jakimZoneOverride ? jakimPin(jakimPinZone(p.jakimZoneOverride, place.coordinates)) : 'auto'}
            options={[{ value: 'auto', label: tr('common.automaticWith', { name: jakimZoneInYear(nearestJakimZone(place.coordinates), s.civil(s.now()).year) }) }, ...JAKIM_ZONES.map((z) => ({ value: jakimPin(z.id), label: `${z.id} · ${z.areas}` }))]}
            onChange={(v) => store.update((x) => { x.jakimZoneOverride = v === 'auto' ? null : v })} />
        )}
      </Group>

      {s.nudgeAvailable && (
        <Group title={tr('nudge.title')} foot={tr('nudge.foot')}>
          {NUDGE_PRAYERS.map((pr) => {
            const v = p.prayerNudge?.[pr] ?? 0
            const set = (n: number) => store.update((x) => { x.prayerNudge = cleanNudges({ ...x.prayerNudge, [pr]: n }) })
            return (
              <div class="item">
                <span class="label">{s.name(pr)}</span>
                <span class="value">{v === 0 ? tr('nudge.zero') : tr('nudge.min', { n: `${v > 0 ? '+' : '\u2212'}${Math.abs(v)}` })}</span>
                <span class="stepper">
                  <button aria-label={tr('nudge.earlier', { name: s.name(pr) })} disabled={v <= -NUDGE_MAX} onClick={() => set(v - 1)}>−</button>
                  <button aria-label={tr('nudge.later', { name: s.name(pr) })} disabled={v >= NUDGE_MAX} onClick={() => set(v + 1)}>+</button>
                </span>
              </div>
            )
          })}
          {Object.keys(cleanNudges(p.prayerNudge)).length > 0 && (
            <button class="item" onClick={() => store.update((x) => { x.prayerNudge = {} })}><span class="label">{tr('nudge.reset')}</span></button>
          )}
        </Group>
      )}

      <Group title={tr('settings.dates')} foot={tr('settings.hijriFoot')}>
        <div class="item">
          <span class="label">{tr('settings.hijriDate')}</span>
          <span class="value">{p.hijriAdjustment === 0 ? tr('settings.sameDay') : `${p.hijriAdjustment > 0 ? '+' : ''}${tr('settings.days', { n: p.hijriAdjustment })}`}</span>
          <span class="stepper">
            <button aria-label={tr('settings.dayEarlier')} disabled={p.hijriAdjustment <= -2} onClick={() => store.update((x) => { x.hijriAdjustment = Math.max(-2, x.hijriAdjustment - 1) })}>−</button>
            <button aria-label={tr('settings.dayLater')} disabled={p.hijriAdjustment >= 2} onClick={() => store.update((x) => { x.hijriAdjustment = Math.min(2, x.hijriAdjustment + 1) })}>+</button>
          </span>
        </div>
      </Group>

      <Group>
        <NavItem icon={<Clock size={17} />} color="#ff453a" label={tr('settings.timeWrong')} onClick={() => openSheet({ kind: 'feedback', about: 'time' })} />
      </Group>

      <Group title={tr('settings.addToCalendar')}>
        {feed && (
          <a class="item" href={`webcal://${FEEDS_BASE.replace('https://', '')}${feed}.ics`}>
            <CalendarPlus size={20} /><span class="label">{tr('settings.subscribe')}<span class="sub">{tr('settings.subscribeSub', { name: source?.kind === 'muis' ? 'MUIS' : 'JAKIM' })}</span></span>
          </a>
        )}
        <button class="item" onClick={() => downloadICS()}>
          <Download size={20} /><span class="label">{tr('settings.add30')}<span class="sub">{tr('settings.add30Sub', { place: place?.name ?? tr('settings.yourPlace') })}</span></span>
        </button>
        <button class="item" id="demo-work" onClick={() => downloadICS(WORK_PRAYERS)}>
          <Briefcase size={20} /><span class="label">{tr('settings.workCalendar', { names: `${s.name('dhuhr')} ${tr('common.and')} ${s.name('asr')}` })}<span class="sub">{tr('settings.workCalendarSub')}</span></span>
        </button>
        <a class="item" href="print/">
          <Printer size={20} /><span class="label">{tr('settings.print')}<span class="sub">{tr('settings.printSub')}</span></span>
        </a>
        <a class="item" href="print/#sheet=letter">
          <Mail size={20} /><span class="label">{tr('settings.letter')}<span class="sub">{tr('settings.letterSub')}</span></span>
        </a>
      </Group>
    </>
  )
}

function LookPage() {
  const p = useStore().prefs
  // One preview open at a time under its switch, so the page stays calm.
  const [open, setOpen] = useState<LookPreviewKind | null>(null)
  const row = (kind: LookPreviewKind) => ({ kind, open, setOpen })
  return (
    <>
      <Group>
        <ToggleItem label={tr('settings.biggerText')} on={p.largeText} onChange={(v) => store.update((x) => { x.largeText = v })}
          sub={tr('settings.biggerTextSub')} />
        <ToggleItem label={tr('settings.hour24')} on={p.use24Hour} onChange={(v) => store.update((x) => { x.use24Hour = v })} />
      </Group>
      <Group title={tr('settings.groupOtherTabs')}>
        <PreviewToggle {...row('now')} label={tr('settings.showNowPill')} sub={tr('settings.showNowPillSub')} on={p.showNowPill}
          onChange={(v) => store.update((x) => { x.showNowPill = v })} />
      </Group>
      <Group title={tr('settings.groupOnScreen')} foot={tr('settings.lookTip')}>
        <PreviewToggle {...row('sunnah')} label={tr('settings.showSunnah')} sub={tr('settings.showSunnahSub')} on={p.showSunnah}
          onChange={(v) => store.update((x) => { x.showSunnah = v })} />
        <PreviewToggle {...row('dial')} label={tr('settings.openingDial')} sub={tr('settings.openingDialSub')} on={p.showOpening}
          onChange={(v) => store.update((x) => { x.showOpening = v })} />
        <PreviewToggle {...row('surprises')} label={tr('settings.surprises')} sub={tr('settings.surprisesSub')} on={p.littleSurprises}
          onChange={(v) => store.update((x) => { x.littleSurprises = v })} />
      </Group>
    </>
  )
}

type LookPreviewKind = 'now' | 'sunnah' | 'dial' | 'surprises'

/** A switch with its short line, a See it button, and (when open) what the switch shows. */
function PreviewToggle({ kind, open, setOpen, label, sub, on, onChange }: {
  kind: LookPreviewKind; open: LookPreviewKind | null; setOpen: (k: LookPreviewKind | null) => void
  label: string; sub: string; on: boolean; onChange: (v: boolean) => void
}) {
  const isOpen = open === kind
  return (
    <>
      <div class="item">
        <span class="label">{label}<span class="sub">{sub}</span>
          <button class="see-it" aria-expanded={isOpen} onClick={() => setOpen(isOpen ? null : kind)}>{isOpen ? tr('settings.hidePreview') : tr('settings.seeIt')}</button>
        </span>
        <Switch on={on} onChange={onChange} label={label} />
      </div>
      {isOpen && (
        <div class="look-preview">
          {kind === 'now' && <NowLinePreview />}
          {kind === 'sunnah' && <SunnahPreview />}
          {kind === 'dial' && <DialPreview />}
          {kind === 'surprises' && <SurprisesPreview />}
        </div>
      )}
    </>
  )
}

// The real line, ticking.
function NowLinePreview() {
  const s = useStore()
  const now = useNow(30_000)
  const words = nowLineWords(s, now)
  return (
    <div class="look-preview-page" aria-hidden="true">
      <span class="now-pill">{words ? <NowLineChip lead={words.lead} text={words.text} /> : tr('tab.prayer')}</span>
      <i /><i />
    </div>
  )
}

// A Zohor row as it looks with Show more open: the time, and the sunnah chips under it.
function SunnahPreview() {
  const s = useStore()
  const day = s.day(Date.now())
  return (
    <div class="look-preview-card">
      <div class="look-preview-row"><b>{s.name('dhuhr')}</b>{day && <span class="mono">{s.formatted(day.times.dhuhr)}</span>}</div>
      <div class="look-preview-chips">
        {sunnahFor('dhuhr').map((g) => <span>{g.when === 'before' ? tr('sunnah.before', { n: g.rakaat }) : tr('sunnah.after', { n: g.rakaat })}</span>)}
      </div>
    </div>
  )
}

// The app's dial on Night Navy, turning in once the way it does as the app opens, with Play again.
function DialPreview() {
  const [round, setRound] = useState(0)
  const [playing, setPlaying] = useState(true)
  useEffect(() => {
    setPlaying(true)
    const id = window.setTimeout(() => setPlaying(false), 1400)
    return () => window.clearTimeout(id)
  }, [round])
  return (
    <div class="look-preview-dial">
      <img key={round} src="icons/dial.svg" alt="" class={playing ? 'play' : ''} />
      {!playing && <button class="look-preview-again" onClick={() => setRound(round + 1)}>{tr('settings.playAgain')}</button>}
    </div>
  )
}

// One little surprise at a time, moving on every few seconds, with dots to tap.
function SurprisesPreview() {
  const s = useStore()
  const [index, setIndex] = useState(0)
  const fajr = s.name('fajr')
  const items: [string, string][] = [
    [tr('settings.surpriseQibla'), tr('qibla.lockedLine')],
    [tr('settings.surpriseFriday'), tr('today.jumuahLine')],
    [tr('settings.surpriseAlert', { name: fajr }), tr('alerts.fajrSet', { name: fajr })],
    [tr('settings.surpriseRamadan'), tr('settings.surpriseIftar', { name: s.name('maghrib') })],
  ]
  useEffect(() => {
    const id = window.setTimeout(() => setIndex((index + 1) % items.length), 3500)
    return () => window.clearTimeout(id)
  }, [index])
  return (
    <div class="look-preview-card look-preview-surprise">
      <small>{items[index][0]}</small>
      <p>{items[index][1]}</p>
      <div class="look-preview-dots">
        {items.map((it, i) => <button aria-label={it[0]} aria-current={i === index} onClick={() => setIndex(i)}><i /></button>)}
      </div>
    </div>
  )
}

function LanguagePage() {
  const s = useStore()
  const p = s.prefs
  return (
    <>
      <Group foot={tr('settings.languageFoot')}>
        <SelectItem label={tr('settings.language')} value={p.appLanguageOverride ?? 'auto'}
          options={[{ value: 'auto', label: tr('common.automaticWith', { name: APP_LANGUAGE_LABEL[appLangFromLocales(browserLocales())] }) },
            ...APP_LANGUAGES.map((l) => ({ value: l, label: APP_LANGUAGE_LABEL[l] }))]}
          onChange={(v) => store.update((x) => { x.appLanguageOverride = v === 'auto' ? null : (v as AppLanguage) })} />
      </Group>
      <Group title={tr('settings.names')} foot={tr('settings.namesFoot')}>
        <SelectItem label={tr('settings.names')} value={p.namingOverride ?? 'auto'}
          options={[{ value: 'auto', label: tr('common.automaticWith', { name: NAMING_LANGUAGE[s.personalNaming] }) }, ...NAMING_STYLES.map((n) => ({ value: n, label: NAMING_LABEL[n] }))]}
          onChange={(v) => store.update((x) => { x.namingOverride = v === 'auto' ? null : (v as NamingStyle) })} />
        <ToggleItem label={tr('settings.localNames')} on={p.showLocalNames} onChange={(v) => store.update((x) => { x.showLocalNames = v })} />
      </Group>
    </>
  )
}

function RamadanPage() {
  const s = useStore()
  const p = s.prefs
  // Testers only (the demo, or ?tester in the address), or if it is still on, so it can be turned off.
  const tester = s.demo || p.seasonPreview !== 'off' || new URLSearchParams(location.search).has('tester')
  const days = daysToRamadan(s.now())
  return (
    <>
      <Group foot={<>{tr('settings.ramadanFootShort')} {days != null && days > 0 && !s.isSeasonPreview ? tr('settings.aboutDays', { n: days }) : ''}</>}>
        <button class="item" onClick={() => openSheet({ kind: 'ramadan' })}>
          <MoonStar size={20} /><span class="label">{tr('settings.ramadanPage')}<span class="sub">{tr('settings.ramadanPageSub')}</span></span><ChevronRight size={16} class="secondary" />
        </button>
      </Group>
      {tester && (
        <Group title={tr('settings.forTesters')} foot={tr('settings.tryRamadanFoot', { where: s.demo ? tr('settings.demo') : tr('settings.browser') })}>
          <SelectItem label={tr('settings.tryRamadan')} value={p.seasonPreview}
            options={SEASON_PREVIEWS.map((v) => ({ value: v, label: tr(`preview.${v}`) }))}
            onChange={(v) => store.update((x) => { x.seasonPreview = v as SeasonPreview })} />
        </Group>
      )}
    </>
  )
}

function TrackerPage() {
  const p = useStore().prefs
  return (
    <>
      <Group foot={tr('settings.trackerFoot')}>
        <ToggleItem label={tr('settings.trackerOn')} on={p.trackerEnabled} onChange={(v) => store.update((x) => { x.trackerEnabled = v })} />
        {p.trackerEnabled && <ToggleItem label={tr('share.settingSwitch')} sub={tr('share.settingSub')} on={p.shareSuggestions} onChange={(v) => store.update((x) => { x.shareSuggestions = v })} />}
        {p.trackerEnabled && <ToggleItem label={tr('settings.trackerShowTime')} sub={tr('settings.trackerShowTimeSub')} on={p.trackerShowTime} onChange={(v) => store.update((x) => { x.trackerShowTime = v })} />}
      </Group>
    </>
  )
}

function FunPage() {
  return <FunRemindersPage />
}

function HadithPage() {
  const p = useStore().prefs
  return (
    <Group foot={tr('settings.hadithFoot')}>
      <ToggleItem label={tr('settings.showHadith')} sub={tr('settings.showHadithSub')} on={p.showHadith}
        onChange={(v) => store.update((x) => { x.showHadith = v; if (v) x.hiddenHadith = [] })} />
      <ToggleItem label={tr('settings.wakeHadith')} sub={tr('settings.wakeHadithSub')} on={p.hadithInAlerts}
        onChange={(v) => store.update((x) => { x.hadithInAlerts = v })} />
    </Group>
  )
}

function MovePage() {
  return (
    <Group foot={tr('settings.movingFoot')}>
      <button class="item" onClick={() => openSheet({ kind: 'move-out' })}>
        <ArrowRightLeft size={20} /><span class="label">{tr('move.title')}</span><ChevronRight size={16} class="secondary" />
      </button>
      <button class="item" onClick={() => openSheet({ kind: 'move-in' })}>
        <ArrowDownToLine size={20} /><span class="label">{tr('move.bringIn')}</span><ChevronRight size={16} class="secondary" />
      </button>
    </Group>
  )
}

function PrivacyPage() {
  const s = useStore()
  const p = s.prefs
  const [geo, setGeo] = useState<string>('')
  useEffect(() => {
    navigator.permissions?.query({ name: 'geolocation' as PermissionName }).then((r) => setGeo(r.state)).catch(() => setGeo(''))
  }, [])
  const notif = typeof Notification === 'undefined' ? '' : Notification.permission
  const word = (state: string) => state === 'granted' ? tr('settings.allowed') : state === 'denied' ? tr('common.off') : tr('settings.notAsked')
  return (
    <>
      <Group title={tr('settings.promise')}>
        <div class="item footnote"><Hand size={18} />{tr('settings.privacy1')}</div>
        <div class="item footnote"><MapPinOff size={18} />{tr('settings.privacy2')}</div>
        <div class="item footnote"><MapPinned size={18} />{tr('settings.osm')}</div>
      </Group>
      <Group>
        <ToggleItem label={tr('settings.usage')} on={p.shareUsage} onChange={(v) => store.update((x) => { x.shareUsage = v })}
          sub={tr('settings.usageSub')} />
      </Group>
      <Group title={tr('settings.browserPermissions')} foot={tr('settings.permissionsFoot')}>
        <div class="item"><span class="label">{tr('settings.location')}</span><span class="value">{p.useGPS ? word(geo) : tr('settings.pickedPlace')}</span></div>
        <div class="item"><span class="label">{tr('settings.notificationsWord')}</span><span class="value">{word(notif)}</span></div>
      </Group>
      <Group>
        <a class="item" href="../privacy.html"><span class="label">{tr('settings.privacyPolicy')}</span><ChevronRight size={16} class="secondary" /></a>
      </Group>
    </>
  )
}

function HelpPage() {
  return (
    <Group foot={<>{tr('settings.helpFoot')}<br /><br />{tr('settings.helpOffline')}</>}>
      <button class="item" onClick={() => openSheet({ kind: 'guide' })}>
        <Lightbulb size={20} /><span class="label">{tr('settings.showGuide')}</span><ChevronRight size={16} class="secondary" />
      </button>
      <a class="item" href={LINKS.faq} target="_blank" rel="noopener noreferrer"><span class="label">{tr('settings.faq')}</span><ChevronRight size={16} class="secondary" /></a>
      <a class="item" href={LINKS.verify} target="_blank" rel="noopener noreferrer" onClick={() => store.usageAction('tapVerify')}><span class="label">{tr('settings.helpVerify')}</span><ChevronRight size={16} class="secondary" /></a>
    </Group>
  )
}

function PicksPage() {
  const p = useStore().prefs
  return (
    <Group foot={<>{tr('settings.picksFoot')} <a href={LINKS.picksRules} target="_blank" rel="noopener noreferrer">{tr('settings.picksRules')}</a></>}>
      <div class="makers-list">{ourCards(store.offerCountry, new Date()).map((c) => <MakersCard card={c} placement="settings" />)}</div>
      <ToggleItem label={tr('settings.showPicks')} on={p.showOffers} onChange={(v) => store.update((x) => { x.showOffers = v })} />
    </Group>
  )
}

function FollowPage() {
  return (
    <Group foot={tr('settings.followFoot')}>
      {FOLLOW.map((f) => (
        <a class="item follow-item" href={f.url} target="_blank" rel="noopener noreferrer">
          <span class="brand-icon" style={{ background: f.color }}><BrandIcon name={f.brand} /></span>
          <span class="label">{f.name}</span>
          <span class="value">{f.handle || tr('settings.messageUs')}</span>
          <ChevronRight size={16} class="secondary" />
        </a>
      ))}
    </Group>
  )
}

function AboutPage() {
  return (
    <>
      <Group foot={tr('settings.motto')}>
        <a class="item" href="../"><span class="label">{tr('settings.aboutApp')}</span><ChevronRight size={16} class="secondary" /></a>
        <button class="item" onClick={() => openSheet({ kind: 'credits' })}><span class="label">{tr('settings.sources')}</span><ChevronRight size={16} class="secondary" /></button>
        <a class="item" href={LINKS.whatsNew} target="_blank" rel="noopener noreferrer"><span class="label">{tr('settings.whatsNew')}</span><ChevronRight size={16} class="secondary" /></a>
        <a class="item" href={LINKS.newLook} target="_blank" rel="noopener noreferrer"><span class="label">{tr('settings.designLook')}</span><ChevronRight size={16} class="secondary" /></a>
      </Group>
      <Group title={tr('settings.community')} foot={tr('settings.joinTimekeepersLine')}>
        <a class="item" href={LINKS.join} target="_blank" rel="noopener" onClick={() => store.usageAction('tapJoin')}><span class="label">{tr('settings.joinTimekeepers')}</span><ChevronRight size={16} class="secondary" /></a>
      </Group>
      <Group foot={tr('settings.freeLine')}>
        <a class="item" href="../privacy.html"><span class="label">{tr('settings.privacyPolicy')}</span><ChevronRight size={16} class="secondary" /></a>
        <a class="item" href="../terms.html"><span class="label">{tr('settings.terms')}</span><ChevronRight size={16} class="secondary" /></a>
        <div class="item"><span class="label">{tr('settings.version')}</span><span class="value">{VERSION}</span></div>
      </Group>
    </>
  )
}

/** The app's own card: the icon on the navy compass-ring colour, kawung batik and cream stitching. */
function AppCard({ onClick }: { onClick: () => void }) {
  return (
    <button class="app-card" onClick={onClick} aria-label={tr('settings.aboutVersion', { v: VERSION })}>
      <svg class="app-card-batik" aria-hidden="true">
        <defs>
          <pattern id="kawung-card" width="40" height="40" patternUnits="userSpaceOnUse" patternTransform="rotate(45) scale(0.45)">
            <g fill="none" stroke="#FFFFFF" stroke-width="1.8">
              <ellipse cx="20" cy="10" rx="5.6" ry="9.2" /><ellipse cx="20" cy="30" rx="5.6" ry="9.2" />
              <ellipse cx="10" cy="20" rx="9.2" ry="5.6" /><ellipse cx="30" cy="20" rx="9.2" ry="5.6" />
            </g>
            <circle cx="20" cy="20" r="1.8" fill="#FFFFFF" />
          </pattern>
        </defs>
        <rect width="100%" height="100%" fill="url(#kawung-card)" />
      </svg>
      <img src={`${import.meta.env.BASE_URL}icons/icon-192.png`} alt="" width="64" height="64" />
      <span class="app-card-text">
        <span class="app-card-name">Prayer Times Asia</span>
        <span class="app-card-line">{tr('settings.builtIn')}</span>
        <span class="app-card-version">{tr('settings.versionN', { v: VERSION })}</span>
      </span>
      <ChevronRight size={18} class="app-card-chevron" />
    </button>
  )
}

