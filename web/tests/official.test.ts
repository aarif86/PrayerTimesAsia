import { readFileSync } from 'node:fs'
import { describe, expect, it } from 'vitest'
import { compute } from '../src/core/engine'
import { METHODS } from '../src/core/methods'
import {
  isMuftiZone, jakimDate, jakimZoneInYear, looksLikePrayerSpace, muftiFeed, sourceAuthority, sourceLabel, matchKemenagCity, jakimPin, jakimPinZone, nearestJakimZone, officialSourceFor,
  parseFeedICS, parseJAKIM, parseKemenag, parseMUIS,
} from '../src/core/official'
import type { Place } from '../src/core/place'
import { disagreements, jamaahTimes, mosqueMethod, mosqueNear, type MosqueDataset } from '../src/core/sources'
import { zoned } from '../src/core/tz'

/** Parsers use the exact response shapes seen from e-solat.gov.my, data.gov.sg and myquran (iOS OfficialTimetablesTests). */
describe('Official timetables', () => {
  it('parses JAKIM with Malay months', () => {
    const json = { prayerTime: [
      { hijri: '1447-07-11', date: '01-Jan-2026', day: 'Thursday', imsak: '05:56:00', fajr: '06:06:00', syuruk: '07:18:00', dhuha: '07:43:00', dhuhr: '13:19:00', asr: '16:42:00', maghrib: '19:17:00', isha: '20:31:00' },
      { hijri: '1447-09-12', date: '01-Mac-2026', day: 'Sunday', imsak: '06:02:00', fajr: '06:12:00', syuruk: '07:21:00', dhuha: '07:46:00', dhuhr: '13:25:00', asr: '16:35:00', maghrib: '19:26:00', isha: '20:35:00' },
    ], status: 'OK!', zone: 'WLY01' }
    const table = parseJAKIM(json, 2026)
    expect(table['2026-01-01']?.fajr).toBe('06:06')
    expect(table['2026-01-01']?.sunrise).toBe('07:18')
    expect(table['2026-03-01']?.isha).toBe('20:35')
    expect(jakimDate('15-Ogos-2026')).toBe('2026-08-15')
    expect(jakimDate('31-Dis-2026')).toBe('2026-12-31')
  })

  it('parses MUIS', () => {
    const json = { success: true, result: { records: [
      { _id: 1, Date: '2026-01-01', Day: 'Thurs', Subuh: '05:44', Syuruk: '07:08', Zohor: '13:10', Asar: '16:34', Maghrib: '19:11', Isyak: '20:25' },
    ] } }
    expect(parseMUIS(json)['2026-01-01']).toEqual({ fajr: '05:44', sunrise: '07:08', dhuhr: '13:10', asr: '16:34', maghrib: '19:11', isha: '20:25' })
  })

  it('parses Kemenag', () => {
    const json = { status: true, data: { id: 1301, lokasi: 'KOTA JAKARTA', jadwal: [
      { tanggal: 'Kamis, 01/10/2026', imsak: '04:13', subuh: '04:23', terbit: '05:35', dhuha: '06:02', dzuhur: '11:46', ashar: '14:51', maghrib: '17:50', isya: '18:59', date: '2026-10-01' },
    ] } }
    expect(parseKemenag(json)['2026-10-01']).toEqual({ fajr: '04:23', sunrise: '05:35', dhuhr: '11:46', asr: '14:51', maghrib: '17:50', isha: '18:59' })
  })

  it('parses the published MUIS calendar feed (feeds branch)', () => {
    const ics = readFileSync(new URL('./fixtures/sg-muis-sample.ics', import.meta.url), 'utf8')
    const table = parseFeedICS(ics, 480)
    // Same official values the iOS tests use for 1 Jan 2026.
    expect(table['2026-01-01']).toEqual({ fajr: '05:44', dhuhr: '13:10', asr: '16:34', maghrib: '19:11', isha: '20:25' })
    // 25 Oct 2026, as in the iOS screenshots (Subuh 5:28, Isyak 8:02).
    expect(table['2026-10-25']?.fajr).toBe('05:28')
    expect(table['2026-10-25']?.isha).toBe('20:02')
  })

  it('never puts the calculation earlier than the published MUIS feed (Oct 2026)', () => {
    const ics = readFileSync(new URL('./fixtures/sg-muis-sample.ics', import.meta.url), 'utf8')
    const table = parseFeedICS(ics, 480)
    const sg = { latitude: 1.3521, longitude: 103.8198 }
    let checked = 0
    for (const [date, row] of Object.entries(table)) {
      const [y, m, d] = date.split('-').map(Number)
      const day = compute(y, m, d, sg, METHODS.muis, 'standard')
      for (const p of ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'] as const) {
        const z = zoned(day.times[p], 'Asia/Singapore')
        const [h, mi] = row[p]!.split(':').map(Number)
        const diff = z.hour * 60 + z.minute - (h * 60 + mi)
        expect(diff, `${date} ${p}`).toBeGreaterThanOrEqual(0)
        expect(diff, `${date} ${p}`).toBeLessThanOrEqual(2)
        checked++
      }
    }
    expect(checked).toBeGreaterThan(30)
  })

  it('finds the nearest JAKIM zone', () => {
    expect(nearestJakimZone({ latitude: 3.1478, longitude: 101.6953 })).toBe('WLY01')
    expect(nearestJakimZone({ latitude: 1.4927, longitude: 103.7414 })).toBe('JHR02')
    expect(nearestJakimZone({ latitude: 5.4141, longitude: 100.3288 })).toBe('PNG01')
    expect(nearestJakimZone({ latitude: 1.5535, longitude: 110.3593 })).toBe('SWM12')
    expect(nearestJakimZone({ latitude: 5.9804, longitude: 116.0735 })).toBe('SBH07')
  })

  it("uses an official source only for the authority's own method", () => {
    const kl: Place = { id: 'kl', name: 'KL', countryCode: 'MY', countryName: 'Malaysia', timeZoneID: 'Asia/Kuala_Lumpur', coordinates: { latitude: 3.1478, longitude: 101.6953 } }
    expect(officialSourceFor(kl, METHODS.jakim, null)).toEqual({ kind: 'jakim', zone: 'WLY01' })
    expect(officialSourceFor(kl, METHODS.jakim, 'SGR01', 2026)).toEqual({ kind: 'jakim', zone: 'SGR01' })
    // A pinned zone is not used far from Malaysia (London would read Malaysian clock times as its own).
    const farAway: Place = { id: 'ldn', name: 'London', countryCode: 'GB', countryName: 'United Kingdom', timeZoneID: 'Europe/London', coordinates: { latitude: 51.5, longitude: -0.12 } }
    expect(officialSourceFor(farAway, METHODS.jakim, 'SGR01')).toBeNull()
    expect(officialSourceFor(kl, METHODS.mwl, null)).toBeNull()
    const sg: Place = { id: 'sg', name: 'SG', countryCode: 'SG', countryName: 'Singapore', timeZoneID: 'Asia/Singapore', coordinates: { latitude: 1.35, longitude: 103.82 } }
    expect(officialSourceFor(sg, METHODS.muis, null)).toEqual({ kind: 'muis' })
    // Choosing JAKIM in Singapore uses JAKIM's own nearest zone table (Johor), not only its formula.
    const pasirRis: Place = { ...sg, id: 'pr', coordinates: { latitude: 1.3721, longitude: 103.9474 } }
    expect(officialSourceFor(pasirRis, METHODS.jakim, null)).toEqual({ kind: 'jakim', zone: 'JHR02' })
    expect(officialSourceFor(pasirRis, METHODS.jakim, 'JHR01')).toEqual({ kind: 'jakim', zone: 'JHR01' })
    // Far from Malaysia or Singapore, choosing the method only uses the formula.
    const london: Place = { id: 'ldn', name: 'London', countryCode: 'GB', countryName: 'United Kingdom', timeZoneID: 'Europe/London', coordinates: { latitude: 51.5, longitude: -0.12 } }
    expect(officialSourceFor(london, METHODS.jakim, null)).toBeNull()
    expect(officialSourceFor(london, METHODS.muis, null)).toBeNull()
    // Johor Bahru choosing MUIS gets MUIS's table.
    const jb: Place = { id: 'jb', name: 'JB', countryCode: 'MY', countryName: 'Malaysia', timeZoneID: 'Asia/Kuala_Lumpur', coordinates: { latitude: 1.4927, longitude: 103.7414 } }
    expect(officialSourceFor(jb, METHODS.muis, null)).toEqual({ kind: 'muis' })
  })

  it('MUIS 2027 timetable file has every day, as MUIS printed it', async () => {
    const { readFileSync } = await import('node:fs')
    const doc = JSON.parse(readFileSync(new URL('../../data/muis/2027.json', import.meta.url), 'utf8')) as { days: Record<string, string[]> }
    expect(Object.keys(doc.days)).toHaveLength(365)
    expect(doc.days['2027-01-06']).toEqual(['05:47', '07:10', '13:12', '16:36', '19:13', '20:27'])
  })

  it('matches Kemenag cities by name', () => {
    const cities = [
      { id: '1201', name: 'KAB. BANDUNG' }, { id: '1202', name: 'KAB. BANDUNG BARAT' }, { id: '1219', name: 'KOTA BANDUNG' },
      { id: '1204', name: 'KAB. BOGOR' }, { id: '1222', name: 'KOTA BOGOR' }, { id: '1301', name: 'KOTA JAKARTA' },
      { id: '1638', name: 'KOTA SURABAYA' }, { id: '2622', name: 'KOTA MAKASSAR' },
    ]
    expect(matchKemenagCity(['Kota Bandung'], cities)).toBe('1219')
    expect(matchKemenagCity(['Bandung City'], cities)).toBe('1219')
    expect(matchKemenagCity(['Kabupaten Bandung Barat'], cities)).toBe('1202')
    expect(matchKemenagCity(['Bogor Regency'], cities)).toBe('1204')
    expect(matchKemenagCity(['Bogor'], cities)).toBe('1222')
    expect(matchKemenagCity(['Jakarta Selatan'], cities)).toBe('1301')
    expect(matchKemenagCity(['South Jakarta'], cities)).toBe('1301')
    expect(matchKemenagCity(['Nowhere', 'Surabaya'], cities)).toBe('1638')
    expect(matchKemenagCity(['Tokyo'], cities)).toBeNull()
  })

  it('keeps prayer spaces and drops lookalikes', () => {
    for (const n of ['Al-Istighfar Mosque', 'Musollah@Pasir Ris Mall', 'Surau Raudhatul Jannah', 'Masjid Kampong Siglap',
      'Prayer Room', 'Tokyo Camii', 'Seoul Central Masjid', 'Masjid Jalan Kebun', 'Masjid Jamek']) {
      expect(looksLikePrayerSpace(n), n).toBe(true)
    }
    for (const n of ['Darul Ghufran Mosque Stop', 'Mosque Street', 'Jalan Masjid', 'Masjid Jamek LRT Station',
      'Mosque Road Car Park', 'Bugis Mosque Bus Stop', 'Starbucks']) {
      expect(looksLikePrayerSpace(n), n).toBe(false)
    }
  })
})

describe('Masjid profiles (Grade B)', () => {
  const dataset: MosqueDataset = { version: 1, licence: 'CC-BY-4.0', mosques: [{
    id: 'test-hcm', name: 'Test Masjid', lat: 10.7626, lng: 106.6957, country: 'VN', radiusKm: 3,
    fingerprint: { fajrAngle: 18, ishaAngle: 17, ishaInterval: null, asrFactor: 1, offsets: { fajr: 2, dhuhr: 2, asr: 2, maghrib: 2, isha: 2 } },
    jamaah: { fajr: { afterMinutes: 20 }, dhuhr: { fixed: '13:00' }, isha: { beforeSunriseMinutes: null, afterMinutes: 15 } },
    jumuah: '13:15', source: 'unit test', verifiedAt: '2026-10-22', grade: 'B',
  }] }

  it('resolves within the radius only', () => {
    expect(mosqueNear(dataset, { latitude: 10.77, longitude: 106.70 })?.id).toBe('test-hcm')
    expect(mosqueNear(dataset, { latitude: 21.03, longitude: 105.85 })).toBeNull()
  })

  it('turns the fingerprint and jamaah rules into times', () => {
    const mosque = dataset.mosques[0]
    const method = mosqueMethod(mosque)!
    expect(method.fajrAngle).toBe(18)
    expect(method.offsets.maghrib).toBe(2)
    const tz = 'Asia/Ho_Chi_Minh'
    const day = compute(2026, 10, 21, { latitude: mosque.lat, longitude: mosque.lng }, method, 'standard')
    const j = jamaahTimes(mosque, day, tz, false)
    expect(j.fajr).toBe(day.times.fajr + 20 * 60_000)
    expect(j.isha).toBe(day.times.isha + 15 * 60_000)
    expect(zoned(j.dhuhr!, tz)).toMatchObject({ hour: 13, minute: 0 })
    expect(zoned(jamaahTimes(mosque, day, tz, true).dhuhr!, tz)).toMatchObject({ hour: 13, minute: 15 })
    expect(j.asr).toBeUndefined()
  })

  it('shows a second source only when it differs by more than 2 minutes', () => {
    const sg = { latitude: 1.3521, longitude: 103.8198 }
    const muis = compute(2026, 10, 22, sg, METHODS.muis, 'standard')
    const other = { ...muis, times: { ...muis.times, fajr: muis.times.fajr + 3 * 60_000, isha: muis.times.isha + 2 * 60_000 } }
    expect(Object.keys(disagreements(muis, other))).toEqual(['fajr'])
  })
})

describe('Selangor from 1 January 2027 (nine districts, three codes reused)', () => {
  const my = (latitude: number, longitude: number): Place => ({
    id: 't', name: 'T', countryCode: 'MY', countryName: 'Malaysia', timeZoneID: 'Asia/Kuala_Lumpur', coordinates: { latitude, longitude },
  })
  const zone = (p: Place, year: number, pin: string | null = null) => {
    const s = officialSourceFor(p, METHODS.jakim, pin, year)
    return s?.kind === 'jakim' ? s.zone : null
  }
  // place, zone until 31 Dec 2026, zone from 1 Jan 2027
  const towns: [string, number, number, string, string][] = [
    ['Kuala Kubu Bharu', 3.5667, 101.6583, 'SGR01', 'SGR01'], ['Rawang', 3.3213, 101.5767, 'SGR01', 'SGR02'],
    ['Shah Alam', 3.0733, 101.5185, 'SGR01', 'SGR03'], ['Petaling Jaya', 3.1073, 101.6067, 'SGR01', 'SGR03'],
    ['Kajang', 2.9935, 101.7874, 'SGR01', 'SGR04'], ['Cyberjaya', 2.9213, 101.6559, 'SGR01', 'SGR05'],
    ['Sabak', 3.7667, 100.9833, 'SGR02', 'SGR06'], ['Kuala Selangor', 3.3397, 101.25, 'SGR02', 'SGR07'],
    ['Klang', 3.0449, 101.4456, 'SGR03', 'SGR08'], ['Banting', 2.8167, 101.5, 'SGR03', 'SGR09'],
    ['Kuala Lumpur', 3.139, 101.6869, 'WLY01', 'WLY01'], ['Putrajaya', 2.9264, 101.6964, 'WLY01', 'WLY01'],
  ]
  it('asks for the old zone in 2026 and the district in 2027', () => {
    for (const [name, lat, lng, before, after] of towns) {
      expect(zone(my(lat, lng), 2026), `${name} 2026`).toBe(before)
      expect(zone(my(lat, lng), 2027), `${name} 2027`).toBe(after)
    }
  })
  it('keeps what an old pin meant: the district of that zone nearest to you', () => {
    const sabak = my(3.7667, 100.9833), shahAlam = my(3.0733, 101.5185)
    expect(zone(sabak, 2026, 'SGR02')).toBe('SGR02')
    expect(zone(sabak, 2027, 'SGR02')).toBe('SGR06') // not Gombak, the new SGR02
    expect(zone(shahAlam, 2027, 'SGR01')).toBe('SGR03')
    expect(zone(shahAlam, 2027, 'WLY01')).toBe('WLY01')
  })
  it('a district picked from the new list is that district', () => {
    const shahAlam = my(3.0733, 101.5185)
    expect(jakimPin('SGR02')).toBe('SGR02-2027')
    expect(jakimPin('SGR06')).toBe('SGR06')
    expect(jakimPinZone('SGR02-2027', shahAlam.coordinates)).toBe('SGR02')
    expect(zone(shahAlam, 2026, 'SGR02-2027')).toBe('SGR01') // Gombak was in the old SGR01
    expect(zone(shahAlam, 2027, 'SGR02-2027')).toBe('SGR02')
    expect(zone(shahAlam, 2026, 'SGR08')).toBe('SGR03')
  })
})

describe('Sarawak from 1 January 2027 (twelve mufti zones, SWM01 to SWM12)', () => {
  const my = (latitude: number, longitude: number): Place => ({
    id: 't', name: 'T', countryCode: 'MY', countryName: 'Malaysia', timeZoneID: 'Asia/Kuala_Lumpur', coordinates: { latitude, longitude },
  })
  const zone = (p: Place, year: number, pin: string | null = null) => {
    const s = officialSourceFor(p, METHODS.jakim, pin, year)
    return s?.kind === 'jakim' ? s.zone : null
  }
  // place, e-Solat zone until 31 Dec 2026, mufti zone from 1 Jan 2027
  const towns: [string, number, number, string, string][] = [
    ['Bario', 3.7339, 115.4789, 'SWK02', 'SWM01'], ['Merapok', 4.93, 115.572, 'SWK01', 'SWM02'], ['Limbang', 4.7541, 115.0, 'SWK01', 'SWM03'],
    ['Belaga', 2.6837, 113.7737, 'SWK03', 'SWM04'], ['Miri', 4.3995, 113.9914, 'SWK02', 'SWM05'], ['Bintulu', 3.1739, 113.0419, 'SWK03', 'SWM06'],
    ['Kapit', 2.0167, 112.9333, 'SWK04', 'SWM07'], ['Sibu', 2.2873, 111.8305, 'SWK04', 'SWM08'], ['Sarikei', 2.1269, 111.5185, 'SWK05', 'SWM09'],
    ['Sri Aman', 1.2376, 111.4621, 'SWK06', 'SWM10'], ['Serian', 1.1678, 110.5667, 'SWK07', 'SWM11'], ['Kuching', 1.5535, 110.3593, 'SWK08', 'SWM12'],
    ['Kuala Lumpur', 3.139, 101.6869, 'WLY01', 'WLY01'],
  ]
  it('asks e-Solat for the old zone in 2026 and the mufti zone in 2027', () => {
    for (const [name, lat, lng, before, after] of towns) {
      expect(zone(my(lat, lng), 2026), `${name} 2026`).toBe(before)
      expect(zone(my(lat, lng), 2027), `${name} 2027`).toBe(after)
    }
  })
  it('keeps what an old pin meant: the mufti zone of that zone nearest to you', () => {
    expect(zone(my(2.2873, 111.8305), 2027, 'SWK04')).toBe('SWM08') // Sibu, not Kapit
    expect(zone(my(2.0167, 112.9333), 2027, 'SWK04')).toBe('SWM07') // Kapit
    expect(zone(my(1.5535, 110.3593), 2027, 'SWK08')).toBe('SWM12')
    expect(zone(my(4.93, 115.572), 2027, 'SWK09')).toBe('SWM02') // Kampung Patarikan
    expect(zone(my(1.5535, 110.3593), 2027, 'SWM11')).toBe('SWM11') // a pick from the new list
    expect(zone(my(1.5535, 110.3593), 2026, 'SWM11')).toBe('SWK07')
  })
  it('names the mufti, and reads its zones from our own feed', () => {
    const s = { kind: 'jakim' as const, zone: 'SWM05' }
    expect(isMuftiZone('SWM05')).toBe(true)
    expect(isMuftiZone('SWK05')).toBe(false)
    expect(sourceAuthority(s)).toBe('Mufti Sarawak')
    expect(sourceLabel(s)).toBe('Jabatan Mufti Sarawak · Zon 5')
    expect(muftiFeed('SWM05')).toBe('https://raw.githubusercontent.com/aarif86/PrayerTimesAsia/feeds/my-swm05.json')
    expect(jakimZoneInYear('SWM05', 2026)).toBe('SWK02')
  })
  it('has the same data the feed publishes (12 zones, whole 2027, in order)', () => {
    const doc = JSON.parse(readFileSync(new URL('../../data/sarawak/2027.json', import.meta.url), 'utf8')) as { zones: Record<string, Record<string, string[]>> }
    expect(Object.keys(doc.zones)).toHaveLength(12)
    for (const [z, days] of Object.entries(doc.zones)) {
      expect(Object.keys(days), z).toHaveLength(365)
      for (const [d, row] of Object.entries(days)) expect([...row].sort(), `${z} ${d}`).toEqual(row)
    }
  })
})

describe('JAKIM zones that follow e-Solat\'s own list', () => {
  it('puts these towns in the zone e-Solat names for them', () => {
    const towns: [string, number, number, string][] = [
      ['Ipoh', 4.5975, 101.0901, 'PRK02'], ['Batu Gajah', 4.469, 101.041, 'PRK02'], ['Teluk Intan', 4.0259, 101.0213, 'PRK05'],
      ['Bagan Serai', 5.01, 100.541, 'PRK06'], ['Parit Buntar', 5.127, 100.493, 'PRK06'], ['Tanjung Malim', 3.685, 101.519, 'PRK01'],
      ['Kuala Rompin', 2.8, 103.486, 'PHG07'], ['Muadzam Shah', 3.062, 103.083, 'PHG02'], ['Genting Highlands', 3.4236, 101.7932, 'PHG06'],
      ['Tampin', 2.4708, 102.23, 'NGS01'], ['Sik', 5.815, 100.736, 'KDH03'],
    ]
    for (const [name, latitude, longitude, zone] of towns) expect(nearestJakimZone({ latitude, longitude }), name).toBe(zone)
  })
  it('reads an afternoon time typed without 12 hours', () => {
    const row = { date: '20-Mei-2027', fajr: '04:45:00', syuruk: '06:03:00', dhuhr: '12:18:00', asr: '15:41:00', maghrib: '06:28:00', isha: '19:41:00' }
    expect(parseJAKIM({ prayerTime: [row] }, 2027)['2027-05-20'].maghrib).toBe('18:28')
  })
})
