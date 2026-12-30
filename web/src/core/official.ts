import { appLang, appWord, type AppLang } from './appWords'
import type { Coordinates } from './engine'
import { distanceKm } from './geo'
import { JAKIM_POINTS } from './jakimZones'
import type { CalculationMethod } from './methods'
import type { Place } from './place'
import type { Prayer } from './prayer'
import { ymdKey } from './tz'

/**
 * Official timetables (MUIS, JAKIM e-Solat, Kemenag): which one applies, and
 * parsers for each response shape. Ported from the iOS OfficialTimetables.swift,
 * plus a parser for the app's own published calendar feeds (the `feeds` branch),
 * which the web uses because the authorities' APIs are not reachable from a
 * browser on another origin.
 */
export type OfficialSource =
  | { kind: 'muis' }
  | { kind: 'jakim'; zone: string }
  | { kind: 'kemenag'; regency: string }
  | { kind: 'london' }
  | { kind: 'brunei'; zone: string }
  | { kind: 'fianz'; city: string }

/** "yyyy-MM-dd" → prayer → "HH:mm" */
export type Table = Record<string, Partial<Record<Prayer, string>>>

export function sourceLabel(s: OfficialSource): string {
  switch (s.kind) {
    case 'muis': return 'MUIS official timetable'
    case 'jakim': return isMuftiZone(s.zone) ? `Jabatan Mufti Sarawak · Zon ${Number(s.zone.slice(3))}` : `JAKIM e-Solat · zone ${s.zone}`
    case 'kemenag': return `Kemenag · ${s.regency}`
    case 'london': return 'London Unified Prayer Timetable'
    case 'brunei': return `Ministry of Religious Affairs, Brunei · zone ${s.zone}`
    case 'fianz': return `FIANZ timetable · ${s.city}`
  }
}

export function sourceAuthority(s: OfficialSource): string {
  return s.kind === 'muis' ? 'MUIS' : s.kind === 'jakim' ? (isMuftiZone(s.zone) ? 'Mufti Sarawak' : 'JAKIM') : s.kind === 'london' ? 'London Unified' : s.kind === 'brunei' ? 'KHEU' : s.kind === 'fianz' ? 'FIANZ' : 'Kemenag'
}

/** The authority's own public timetable page, checked by hand Dec 2026.
 *  Zone or area is what the reader picks on that page, since none of them
 *  take it in the address. */
export interface OfficialPage { url: string; name: string; site: string; zone?: string; area?: string }

export function officialPage(s: OfficialSource): OfficialPage {
  switch (s.kind) {
    case 'muis': return { url: 'https://www.muis.gov.sg/resources/islamic-calendar/', name: 'MUIS', site: 'muis.gov.sg' }
    case 'jakim':
      return isMuftiZone(s.zone)
        ? { url: 'https://muftinegeri.sarawak.gov.my/web/home/index/', name: 'Jabatan Mufti Sarawak', site: 'muftinegeri.sarawak.gov.my', zone: `Zon ${Number(s.zone.slice(3))}` }
        : { url: 'https://www.e-solat.gov.my/index.php?siteId=24&pageId=24', name: 'JAKIM e-Solat', site: 'e-solat.gov.my', zone: s.zone }
    case 'kemenag': return { url: 'https://bimasislam.kemenag.go.id/', name: 'Bimas Islam', site: 'bimasislam.kemenag.go.id', area: s.regency }
    case 'london': return { url: 'https://www.londonprayertimes.com/', name: 'London Prayer Times', site: 'londonprayertimes.com' }
    case 'brunei': return { url: 'https://www.mufti.gov.bn/', name: 'Brunei State Mufti', site: 'mufti.gov.bn' }
    case 'fianz': return { url: 'https://fianz.com/prayer-times/', name: 'FIANZ', site: 'fianz.com', area: s.city }
  }
}

/** The pages of the authorities whose method the app uses where it has no
 * official table. Each was read by hand Dec 2026. Iran, Jordan and Kuwait are
 * left out: their pages would not load or show no times. */
export interface AuthorityPage { url: string; name: string; site: string; pickCity: boolean }

const AUTHORITY_PAGES: Record<string, AuthorityPage> = {
  SA: { url: 'https://ummulqura.org.sa/en/prayer-times', name: 'Umm al-Qura Calendar', site: 'ummulqura.org.sa', pickCity: true },
  AE: { url: 'https://www.awqaf.gov.ae/prayer-times', name: 'UAE Awqaf', site: 'awqaf.gov.ae', pickCity: true },
  QA: { url: 'https://www.islam.gov.qa/', name: 'Qatar Awqaf', site: 'islam.gov.qa', pickCity: false },
  EG: { url: 'https://www.esa.gov.eg/praytimes.aspx', name: 'Egyptian Survey Authority', site: 'esa.gov.eg', pickCity: true },
  TR: { url: 'https://namazvakitleri.diyanet.gov.tr/en-US', name: 'Diyanet', site: 'namazvakitleri.diyanet.gov.tr', pickCity: true },
  MA: { url: 'https://www.habous.gov.ma/', name: 'Moroccan Ministry of Habous', site: 'habous.gov.ma', pickCity: true },
  DZ: { url: 'https://marw.gov.dz/%D9%85%D9%82%D8%A7%D9%84%D8%A7%D8%AA-%D9%88%D8%AF%D8%B1%D8%A7%D8%B3%D8%A7%D8%AA/%D9%85%D9%88%D8%A7%D9%82%D9%8A%D8%AA-%D8%A7%D9%84%D8%B5%D9%84%D8%A7%D8%A9', name: 'Algerian Ministry of Religious Affairs', site: 'marw.gov.dz', pickCity: true },
  TN: { url: 'https://www.affaires-religieuses.tn/', name: 'Tunisian Ministry of Religious Affairs', site: 'affaires-religieuses.tn', pickCity: true },
  ZA: { url: 'https://mjc.org.za/salaah-times/', name: 'Muslim Judicial Council', site: 'mjc.org.za', pickCity: false },
  FR: { url: 'https://www.grandemosqueedeparis.fr/horaire-des-prieres-paris', name: 'Grande Mosquée de Paris', site: 'grandemosqueedeparis.fr', pickCity: false },
  BA: { url: 'https://islamskazajednica.ba/vaktija', name: 'Islamic Community of Bosnia', site: 'islamskazajednica.ba', pickCity: true },
  RU: { url: 'https://dumrf.ru/', name: 'DUM RF', site: 'dumrf.ru', pickCity: false },
  KZ: { url: 'https://namaz.muftyat.kz/ru/', name: 'QMDB', site: 'namaz.muftyat.kz', pickCity: true },
  AL: { url: 'https://www.kmsh.al/al', name: 'KMSH', site: 'kmsh.al', pickCity: false },
  KG: { url: 'https://muftiyat.kg/ru/', name: 'Muftiyat of Kyrgyzstan', site: 'muftiyat.kg', pickCity: true },
}

export function authorityPage(countryCode: string | null | undefined): AuthorityPage | null {
  return (countryCode && AUTHORITY_PAGES[countryCode.toUpperCase()]) || null
}

export const FEEDS_BASE = 'https://raw.githubusercontent.com/aarif86/PrayerTimesAsia/feeds/'

/**
 * Sarawak's twelve zones from 1 January 2027 (Jabatan Mufti Sarawak, Zon 1 to Zon 12), as our codes
 * SWM01 to SWM12. e-Solat still lists the old nine, so these come from the app's own published copy
 * (tools/publish_sarawak.py), in the same format as gb-london.json. See docs/sarawak-2027.md.
 */
export const isMuftiZone = (zone: string): boolean => /^SWM\d{2}$/.test(zone)
export const muftiFeed = (zone: string): string => `${FEEDS_BASE}my-${zone.toLowerCase()}.json`

/** The app's own .ics feed for this source, built from the official table. */
export function feedName(s: OfficialSource): string | null {
  switch (s.kind) {
    case 'muis': return 'sg-muis'
    case 'jakim': return isMuftiZone(s.zone) ? null : `my-${s.zone.toLowerCase()}`
    case 'kemenag': return null
    case 'london': return null
    case 'brunei': return null
    case 'fianz': return null
  }
}

/**
 * The London Unified Prayer Timetable, as published by the feeds workflow
 * (tools/fetch_london.py). The workflow holds the API key, so the app never does.
 */
export const LONDON_FEED = `${FEEDS_BASE}gb-london.json`
/** Central London; the timetable is for Greater London. */
export const LONDON_CENTRE: Coordinates = { latitude: 51.5074, longitude: -0.1278 }
export const LONDON_RADIUS_KM = 35

/**
 * Brunei's Ministry of Religious Affairs (KHEU) timetable, published by the
 * feeds workflow (tools/fetch_brunei.py) from ruqqq/prayertimes-database, in the
 * same format as gb-london.json. One file per zone.
 */
export const bruneiFeed = (zone: string): string => `${FEEDS_BASE}bn-${zone.toLowerCase()}.json`
/** KHEU's zones: BRN01 Brunei-Muara and Temburong, BRN02 Tutong (+1 min), BRN03 Belait (+3 min). */
export const BRUNEI_POINTS: [string, number, number][] = [
  ['BRN01', 4.9031, 114.9398], ['BRN01', 5.0267, 115.0658], ['BRN01', 4.7086, 115.0717],
  ['BRN02', 4.8028, 114.6497],
  ['BRN03', 4.5836, 114.2312], ['BRN03', 4.6069, 114.3217],
]

export function nearestBruneiZone(c: Coordinates): string {
  let best = 'BRN01', bestKm = Number.MAX_VALUE
  for (const [zone, lat, lng] of BRUNEI_POINTS) {
    const d = distanceKm(c, { latitude: lat, longitude: lng })
    if (d < bestKm) { best = zone; bestKm = d }
  }
  return best
}

/**
 * New Zealand's FIANZ city timetables, kept in data/fianz/ and published by the
 * feeds workflow (tools/publish_fianz.py) in the same format as gb-london.json.
 * The app uses the city nearest to you, the same city whose angles the fianz
 * method uses, so a day without a table still follows that city.
 */
export const FIANZ_CITIES: [string, number, number][] = [
  ['Whangarei', -35.7251, 174.3237], ['Auckland', -36.8485, 174.7633], ['Tauranga', -37.6878, 176.1651],
  ['Hamilton', -37.787, 175.279], ['Rotorua', -38.1368, 176.2497], ['Taupo', -38.6857, 176.0702],
  ['New Plymouth', -39.0556, 174.0752], ['Napier', -39.4928, 176.912], ['Hawera', -39.5917, 174.2833],
  ['Taihape', -39.6764, 175.7975], ['Palmerston North', -40.3523, 175.6082], ['Masterton', -40.9597, 175.6575],
  ['Nelson', -41.2706, 173.284], ['Wellington', -41.2865, 174.7762], ['Blenheim', -41.5134, 173.9612],
  ['Christchurch', -43.5321, 172.6362], ['Queenstown', -45.0312, 168.6626], ['Dunedin', -45.8788, 170.5028],
  ['Gore', -46.0988, 168.9456], ['Invercargill', -46.4132, 168.3538],
]
export const fianzSlug = (city: string): string => city.toLowerCase().replace(/ /g, '-')
export const fianzFeed = (city: string): string => `${FEEDS_BASE}nz-${fianzSlug(city)}.json`

export function nearestFianzCity(c: Coordinates): string {
  let best = 'Auckland', bestKm = Number.MAX_VALUE
  for (const [city, lat, lng] of FIANZ_CITIES) {
    const d = distanceKm(c, { latitude: lat, longitude: lng })
    if (d < bestKm) { best = city; bestKm = d }
  }
  return best
}

/** Plain words for the source line when a table other than the country's own applies. */
export function officialSummary(s: OfficialSource | null, short = false, lang: AppLang = appLang()): string | null {
  if (s?.kind !== 'london') return null
  return appWord(lang, short ? 'source.summary.londonShort' : 'source.summary.london')
}

/** gb-london.json and bn-<zone>.json: {"times": {"2026-11-11": {"fajr": "05:43", "sunrise": "07:13", ...}}} */
export function parseLondon(json: unknown): Table {
  const days = (json as { times?: Record<string, Record<string, unknown>> })?.times
  if (!days || typeof days !== 'object') throw new Error('Unexpected London timetable')
  const out: Table = {}
  for (const [date, r] of Object.entries(days)) {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(date) || !r) continue
    const row: Partial<Record<Prayer, string>> = {}
    for (const p of ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'] as Prayer[]) { const t = hhmm(r[p]); if (t) row[p] = t }
    if (complete(row)) out[date] = row
  }
  return out
}

export function cacheKey(s: OfficialSource, year: number): string {
  switch (s.kind) {
    case 'muis': return `muis-${year}`
    case 'jakim': return `jakim-${s.zone}-${year}`
    case 'kemenag': return `kemenag-${kemenagCore(s.regency).core}-${year}`
    case 'london': return `london-${year}`
    case 'brunei': return `brunei-${s.zone}-${year}`
    case 'fianz': return `fianz-${fianzSlug(s.city)}-${year}`
  }
}

export function sameSource(a: OfficialSource | null, b: OfficialSource | null): boolean {
  return JSON.stringify(a) === JSON.stringify(b)
}

/** Which official table applies, if any. Only when the method in use is that authority's own. */
/** Central Singapore, and how far from an authority's area its own table is still used when you choose it. */
export const SINGAPORE_CENTRE: Coordinates = { latitude: 1.3521, longitude: 103.8198 }
export const NEARBY_KM = 40
/** MUIS years published as a PDF but not yet on data.gov.sg (tools/publish_muis.py). */
export const MUIS_FEED = `${FEEDS_BASE}sg-muis.json`

/**
 * Selangor's nine district zones, and the larger zone each was in until 31 Dec 2026.
 * JAKIM reused SGR01 to SGR03, so the same code is another area from 1 January 2027.
 */
const SELANGOR_BEFORE_2027: Record<string, string> = {
  SGR01: 'SGR01', SGR02: 'SGR01', SGR03: 'SGR01', SGR04: 'SGR01', SGR05: 'SGR01',
  SGR06: 'SGR02', SGR07: 'SGR02', SGR08: 'SGR03', SGR09: 'SGR03',
}

/** Sarawak's twelve mufti zones, and the e-Solat zone each was in until 31 Dec 2026 (Zon 1 is Bario and Ba'kelalan, Zon 2 Merapok). */
const SARAWAK_BEFORE_2027: Record<string, string> = {
  SWM01: 'SWK02', SWM02: 'SWK01', SWM03: 'SWK01', SWM04: 'SWK03', SWM05: 'SWK02', SWM06: 'SWK03',
  SWM07: 'SWK04', SWM08: 'SWK04', SWM09: 'SWK05', SWM10: 'SWK06', SWM11: 'SWK07', SWM12: 'SWK08',
}

/** The code e-Solat uses in `year` for one of the app's zones (JakimZones uses the 2027 codes). */
export function jakimZoneInYear(zone: string, year: number): string {
  return year < 2027 ? SELANGOR_BEFORE_2027[zone] ?? SARAWAK_BEFORE_2027[zone] ?? zone : zone
}

/** The old e-Solat zone for a mufti zone: where the app goes if the mufti's copy cannot be read. */
export const jakimZoneBefore2027 = (zone: string): string => SARAWAK_BEFORE_2027[zone] ?? zone

/** What the zone list saves: SGR01 to SGR03 carry "-2027", so a pin made before then is never read as the new district. */
export function jakimPin(zone: string): string {
  return /^SGR0[1-3]$/.test(zone) ? `${zone}-2027` : zone
}

/** The zone (2027 codes) a saved pin means. A plain SGR01 to SGR03 is one of the old, larger zones: the nearest of its districts. A plain SWK01 to SWK09 is an old Sarawak zone: the nearest mufti zone that was in it. */
export function jakimPinZone(pin: string, c: Coordinates): string {
  if (/^SGR0[1-3]$/.test(pin)) return nearestJakimZoneAndDistance(c, (z) => SELANGOR_BEFORE_2027[z] === pin)?.zone ?? pin
  if (/^SWK0[1-9]$/.test(pin)) return nearestJakimZoneAndDistance(c, (z) => SARAWAK_BEFORE_2027[z] === pin)?.zone ?? pin
  return pin.replace(/-2027$/, '')
}

/** `year` matters only for Selangor: whose code to ask e-Solat for on a day in that year. */
export function officialSourceFor(place: Place, method: CalculationMethod, zoneOverride: string | null | undefined, year = new Date().getFullYear()): OfficialSource | null {
  const code = place.countryCode?.toUpperCase()
  // Choosing MUIS or JAKIM near (not only inside) its country uses that
  // authority's own table too, e.g. JAKIM's Johor zone from Singapore.
  if (method.id === 'muis' && (code === 'SG' || distanceKm(place.coordinates, SINGAPORE_CENTRE) <= NEARBY_KM)) return { kind: 'muis' }
  if (method.id === 'jakim') {
    const pinned = zoneOverride ? jakimPinZone(zoneOverride, place.coordinates) : null
    if (code === 'MY') return { kind: 'jakim', zone: jakimZoneInYear(pinned ?? nearestJakimZone(place.coordinates), year) }
    // A pinned zone only counts near Malaysia: its table holds Malaysian clock times, so far away they would be read in the wrong time zone.
    const near = nearestJakimZoneAndDistance(place.coordinates)
    return near && near.km <= NEARBY_KM ? { kind: 'jakim', zone: jakimZoneInYear(pinned ?? near.zone, year) } : null
  }
  if (code === 'ID' && method.id === 'kemenag') {
    const name = place.district ?? place.region ?? (place.name === 'Current location' ? null : place.name)
    return name ? { kind: 'kemenag', regency: name } : null
  }
  if (code === 'BN' && method.id === 'sea') return { kind: 'brunei', zone: nearestBruneiZone(place.coordinates) }
  if (code === 'NZ' && method.id === 'fianz') return { kind: 'fianz', city: nearestFianzCity(place.coordinates) }
  if (code === 'GB' && method.id === 'moonsighting' && distanceKm(place.coordinates, LONDON_CENTRE) <= LONDON_RADIUS_KM) return { kind: 'london' }
  return null
}

export function nearestJakimZone(c: Coordinates): string {
  return nearestJakimZoneAndDistance(c)?.zone ?? 'WLY01'
}

export function nearestJakimZoneAndDistance(c: Coordinates, only?: (zone: string) => boolean): { zone: string; km: number } | null {
  let best: { zone: string; km: number } | null = null
  for (const [zone, lat, lng] of JAKIM_POINTS) {
    if (only && !only(zone)) continue
    const d = distanceKm(c, { latitude: lat, longitude: lng })
    if (!best || d < best.km) best = { zone, km: d }
  }
  return best
}

/** "06:06:00" / "6:06" → "06:06" */
export function hhmm(s: unknown): string | null {
  if (typeof s !== 'string') return null
  const p = s.trim().split(':')
  if (p.length < 2) return null
  const h = parseInt(p[0], 10), m = parseInt(p[1], 10)
  if (!/^\d+$/.test(p[0].trim()) || !/^\d+$/.test(p[1].trim())) return null
  if (!(h >= 0 && h < 24 && m >= 0 && m < 60)) return null
  return `${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}`
}

const MALAY_MONTHS: Record<string, number> = {
  jan: 1, feb: 2, mac: 3, mar: 3, apr: 4, mei: 5, may: 5, jun: 6, jul: 7,
  ogos: 8, ogo: 8, aug: 8, sep: 9, okt: 10, oct: 10, nov: 11, dis: 12, dec: 12,
}

/** "15-Ogos-2026" → "2026-08-15" */
export function jakimDate(s: string): string | null {
  const parts = s.split('-')
  if (parts.length !== 3) return null
  const d = parseInt(parts[0], 10), y = parseInt(parts[2], 10), m = MALAY_MONTHS[parts[1].toLowerCase()]
  if (Number.isNaN(d) || Number.isNaN(y) || !m) return null
  return ymdKey(y, m, d)
}

function complete(row: Partial<Record<Prayer, string>>): boolean {
  return ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'].every((p) => row[p as Prayer])
}

/** e-Solat: {"prayerTime":[{"date":"01-Jan-2026","fajr":"06:06:00","syuruk":"07:18:00",...}]} */
export function parseJAKIM(json: unknown, year: number): Table {
  const rows = (json as { prayerTime?: Record<string, unknown>[] })?.prayerTime ?? []
  const out: Table = {}
  for (const r of rows) {
    const date = typeof r.date === 'string' ? jakimDate(r.date) : null
    if (!date || !date.startsWith(`${year}-`)) continue
    const row: Partial<Record<Prayer, string>> = {}
    const map: [Prayer, unknown][] = [['fajr', r.fajr], ['sunrise', r.syuruk], ['dhuhr', r.dhuhr], ['asr', r.asr], ['maghrib', r.maghrib], ['isha', r.isha]]
    for (const [p, v] of map) { const t = hhmm(v); if (t) row[p] = AFTERNOON.includes(p) ? afternoon(t) : t }
    if (complete(row)) out[date] = row
  }
  return out
}

/** Asar, Maghrib and Isyak are never before noon: "06:28" there is a typing slip for 18:28. */
const AFTERNOON: Prayer[] = ['asr', 'maghrib', 'isha']
function afternoon(t: string): string {
  const h = parseInt(t.slice(0, 2), 10)
  return h < 12 ? `${h + 12}${t.slice(2)}` : t
}

/** data.gov.sg: {"result":{"records":[{"Date":"2026-01-01","Subuh":"05:44","Syuruk":"07:08",...}]}} */
export function parseMUIS(json: unknown): Table {
  const records = (json as { result?: { records?: Record<string, unknown>[] } })?.result?.records
  if (!Array.isArray(records)) throw new Error('Unexpected MUIS response')
  const columns: [Prayer, string[]][] = [
    ['fajr', ['subuh']], ['sunrise', ['syuruk']], ['dhuhr', ['zohor', 'zuhur']],
    ['asr', ['asar']], ['maghrib', ['maghrib']], ['isha', ['isyak']],
  ]
  const out: Table = {}
  for (const record of records) {
    const lower: Record<string, unknown> = {}
    for (const [k, v] of Object.entries(record)) if (!(k.toLowerCase() in lower)) lower[k.toLowerCase()] = v
    const date = typeof lower.date === 'string' ? lower.date.slice(0, 10) : null
    if (!date) continue
    const row: Partial<Record<Prayer, string>> = {}
    for (const [prayer, names] of columns) {
      const raw = names.map((n) => lower[n]).find((v) => typeof v === 'string')
      let t = hhmm(raw)
      if (!t) continue
      // Guard against a 12-hour afternoon value ("1:10" for 13:10).
      const h = parseInt(t.slice(0, 2), 10)
      if (prayer !== 'fajr' && prayer !== 'sunrise' && h < 11) t = String(h + 12).padStart(2, '0') + t.slice(2)
      row[prayer] = t
    }
    if (complete(row)) out[date] = row
  }
  return out
}

/** myquran v2: {"data":{"jadwal":[{"date":"2026-10-01","subuh":"04:23","terbit":"05:35",...}]}} */
export function parseKemenag(json: unknown): Table {
  const rows = (json as { data?: { jadwal?: Record<string, unknown>[] } })?.data?.jadwal
  if (!Array.isArray(rows)) throw new Error('Unexpected Kemenag response')
  const out: Table = {}
  for (const r of rows) {
    if (typeof r.date !== 'string') continue
    const row: Partial<Record<Prayer, string>> = {}
    const map: [Prayer, unknown][] = [['fajr', r.subuh], ['sunrise', r.terbit], ['dhuhr', r.dzuhur], ['asr', r.ashar], ['maghrib', r.maghrib], ['isha', r.isya]]
    for (const [p, v] of map) { const t = hhmm(v); if (t) row[p] = t }
    if (complete(row)) out[r.date.slice(0, 10)] = row
  }
  return out
}

/**
 * The app's own calendar feed (tools/gen_ics.py on the `feeds` branch): one
 * VEVENT per prayer, UID "<feed>-<yyyy-MM-dd>-<prayer>@prayertimes.asia" and a
 * UTC DTSTART. Five prayers per day (no Syuruk). `utcOffsetMinutes` is the
 * zone's fixed offset (Singapore and Malaysia: +480, no DST).
 */
export function parseFeedICS(text: string, utcOffsetMinutes: number): Table {
  const out: Table = {}
  const unfolded = text.replace(/\r?\n[ \t]/g, '')
  const events = unfolded.split('BEGIN:VEVENT').slice(1)
  for (const ev of events) {
    const uid = /UID:[^\r\n]*?-(\d{4}-\d{2}-\d{2})-(fajr|dhuhr|asr|maghrib|isha)@/.exec(ev)
    const start = /DTSTART:(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})Z/.exec(ev)
    if (!uid || !start) continue
    const utc = Date.UTC(+start[1], +start[2] - 1, +start[3], +start[4], +start[5], +start[6])
    const local = new Date(utc + utcOffsetMinutes * 60_000)
    const date = uid[1]
    const t = `${String(local.getUTCHours()).padStart(2, '0')}:${String(local.getUTCMinutes()).padStart(2, '0')}`
    ;(out[date] ??= {})[uid[2] as Prayer] = t
  }
  for (const k of Object.keys(out)) {
    const r = out[k]
    if (!(r.fajr && r.dhuhr && r.asr && r.maghrib && r.isha)) delete out[k]
  }
  return out
}

export type RegencyKind = 'city' | 'regency' | 'unknown'

/** "Kota Bandung" / "Bandung City" / "KOTA BANDUNG" → ("BANDUNG", city); "Kabupaten Bogor" → ("BOGOR", regency). */
export function kemenagCore(name: string): { core: string; kind: RegencyKind } {
  const upper = name.normalize('NFD').replace(/\p{M}/gu, '').toUpperCase().replace(/\./g, ' ')
  let tokens = upper.split(/[^\p{L}\p{N}]+/u).filter(Boolean)
  let kind: RegencyKind = 'unknown'
  if (tokens[0] === 'KOTA' || tokens[tokens.length - 1] === 'CITY') kind = 'city'
  if (['KAB', 'KABUPATEN'].includes(tokens[0] ?? '') || tokens[tokens.length - 1] === 'REGENCY') kind = 'regency'
  const filler = new Set(['KOTA', 'KAB', 'KABUPATEN', 'ADMINISTRASI', 'ADM', 'REGENCY', 'CITY', 'OF'])
  tokens = tokens.filter((t) => !filler.has(t))
  return { core: tokens.join(' '), kind }
}

/** Best Kemenag id for the given place names (most specific first). */
export function matchKemenagCity(names: string[], list: { id: string; name: string }[]): string | null {
  const entries = list.map((e) => ({ id: e.id, key: kemenagCore(e.name) }))
  for (const name of names) {
    const want = kemenagCore(name)
    if (!want.core) continue
    const exact = entries.filter((e) => e.key.core === want.core)
    const hit = exact.find((e) => e.key.kind === want.kind) ?? exact.find((e) => e.key.kind === 'city') ?? exact[0]
    if (hit) return hit.id
    // "Jakarta Selatan" / "South Jakarta" → KOTA JAKARTA: whole-word containment, longest wins.
    const words = new Set(want.core.split(' '))
    const partial = entries.filter((e) => {
      const w = e.key.core.split(' ').filter(Boolean)
      return w.length > 0 && w.every((x) => words.has(x))
    })
    let best: (typeof entries)[number] | null = null
    for (const e of partial) {
      if (!best) { best = e; continue }
      const a = [best.key.core.length, best.key.kind === 'city' ? 1 : 0]
      const b = [e.key.core.length, e.key.kind === 'city' ? 1 : 0]
      if (a[0] < b[0] || (a[0] === b[0] && a[1] < b[1])) best = e
    }
    if (best) return best.id
  }
  return null
}

/**
 * Search for "mosque" also returns streets and stops named after one; keep
 * results whose name says what they are. (Port of NearbySearch.looksLikePrayerSpace.)
 */
export function looksLikePrayerSpace(name: string): boolean {
  if (isGraveOrShrine(name)) return false
  const n = name.toLowerCase()
  const transport = [' stop', 'bus ', 'station', 'mrt', 'lrt', 'car park', 'carpark', ' exit', 'halte']
  if (transport.some((t) => n.includes(t))) return false
  const streetWords = new Set(['street', 'st', 'road', 'rd', 'jalan', 'jln', 'lorong', 'avenue', 'ave'])
  const tokens = n.split(/[^\p{L}]+/u).filter(Boolean)
  if (tokens.length && (streetWords.has(tokens[0]) || streetWords.has(tokens[tokens.length - 1]))) return false
  const words = ['masjid', 'mosque', 'mesjid', 'musolla', 'musalla', 'musholla', 'mushola', 'surau',
    'prayer', 'jami', 'islamic cent', 'islamic center', 'camii', 'cami ', 'masjed', 'مسجد',
    '清真寺', 'モスク', '모스크', 'nhà thờ hồi giáo', 'มัสยิด']
  return words.some((w) => n.includes(w))
}

/**
 * Graves and shrines that OpenStreetMap tags as places of worship (Kubur Kassim,
 * Keramat Radin Mas). They are not places to pray in, so the masjid list leaves
 * them out, unless the name also says it is a masjid or surau.
 */
export function isGraveOrShrine(name: string): boolean {
  const n = name.toLowerCase()
  if (!/\b(kubur|keramat|makam|maqam|tomb|grave|cemetery|perkuburan|dargah|shrine)\b/.test(n)) return false
  return !/\b(masjid|mosque|surau|musolla|musalla|musholla|mushola|prayer)\b/.test(n)
}
