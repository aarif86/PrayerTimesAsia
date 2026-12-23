import { describe, expect, it } from 'vitest'
import type { OfficialSource } from '../src/core/official'
import { zonedTime } from '../src/core/tz'
import { parseMasjidLink } from '../src/core/masjidLink'
import { configFromHash, DEFAULT_CONFIG, decodeConfig, encodeConfig, masjidAppLink, parseIqamah, sanitize, type ScreenConfig } from '../src/screen/config'
import { countdown, phaseAt, screenDay, type Row } from '../src/screen/model'

const TZ = 'Asia/Singapore'
const at = (y: number, mo: number, d: number, h: number, mi: number, s = 0) => zonedTime(y, mo, d, h, mi, s, TZ)

const SG: ScreenConfig = {
  ...DEFAULT_CONFIG,
  name: 'Masjid Ujian',
  place: { name: 'Pasir Ris', lat: 1.3721, lng: 103.9474, tz: TZ, cc: 'SG', district: null },
  jumuah: '13:00',
}

/** A MUIS-shaped row for every day, so the tests don't depend on the network. */
const muisRow: Row = { fajr: '05:35', sunrise: '06:53', dhuhr: '12:52', asr: '16:10', maghrib: '18:56', isha: '20:07' }
const lookup = (s: OfficialSource): Row => (s.kind === 'muis' ? muisRow : null)
const noTable = (): Row => null

describe('Duha on the screen', () => {
  it('starts after Syuruk, within about 10 to 30 minutes, and on a whole minute', () => {
    const d = screenDay(at(2026, 10, 26, 9, 0), SG, lookup)!
    expect(d.duha).not.toBeNull()
    expect(d.duha! - d.day.times.sunrise).toBeGreaterThanOrEqual(0)
    expect(d.duha! - d.day.times.sunrise).toBeLessThan(40 * 60_000)
    expect(d.duha! % 60_000).toBe(0)
  })
})

describe('screen config', () => {
  it('round-trips through the link, including non-Latin text', () => {
    const c = { ...SG, name: 'مسجد Al-Falah', notices: ['Kuliah Maghrib · Ustaz Ahmad'] }
    const text = encodeConfig(c)
    expect(text).toMatch(/^[A-Za-z0-9_-]+$/)
    expect(decodeConfig(text)).toEqual(c)
    expect(configFromHash(`#c=${text}`)).toEqual(c)
  })

  it('rejects garbage and repairs bad fields', () => {
    expect(decodeConfig('!!!')).toBeNull()
    const c = sanitize({ name: 5, place: { lat: 200, lng: 0, tz: 'x' }, hijriAdj: 9, notices: ['a', 7, '', 'b'], jumuah: '25:00', iqamah: { fajr: { after: 999 }, asr: { fixed: '16:20' } } })
    expect(c.place).toBeNull()
    expect(c.hijriAdj).toBe(2)
    expect(c.notices).toEqual(['a', 'b'])
    expect(c.jumuah).toBeNull()
    expect(c.iqamah).toEqual({ asr: { fixed: '16:20' } })
  })

  it('defaults to English and the Big and Simple look, and keeps a chosen look', () => {
    expect(DEFAULT_CONFIG.lang).toBe('en')
    expect(DEFAULT_CONFIG.look).toBe('simple')
    expect(DEFAULT_CONFIG.mode).toBe('dark')
    expect(sanitize({ look: 'day' })).toMatchObject({ look: 'simple', mode: 'light' })
    // Retired looks open as Big and Simple and keep their saved Light or Dark
    expect(sanitize({ look: 'night', mode: 'dark' })).toMatchObject({ look: 'simple', mode: 'dark' })
    expect(sanitize({ look: 'night', mode: 'light' })).toMatchObject({ look: 'simple', mode: 'light' })
    expect(sanitize({ look: 'constructor' }).look).toBe('simple')
    expect(sanitize({ look: 'bands', mode: 'light' })).toMatchObject({ look: 'bands', mode: 'light' })
    expect(sanitize({ look: 'simple' }).look).toBe('simple')
    expect(DEFAULT_CONFIG.showIqamah).toBe(false)
    expect(sanitize({ showIqamah: true }).showIqamah).toBe(true)
    expect(sanitize({ look: 'board' }).look).toBe('simple')
    expect(sanitize({ look: 'dial' }).look).toBe('dial')
    expect(sanitize({ look: 'disco' }).look).toBe('simple')
  })

  it('reads iqamah as minutes or a time', () => {
    expect(parseIqamah('10')).toEqual({ after: 10 })
    expect(parseIqamah(' 7 ')).toEqual({ after: 7 })
    expect(parseIqamah('13,15')).toEqual({ fixed: '13:15' })
    expect(parseIqamah('13:15')).toEqual({ fixed: '13:15' })
    expect(parseIqamah('6.05')).toEqual({ fixed: '06:05' })
    expect(parseIqamah('')).toBeNull()
    expect(parseIqamah('soon')).toBeNull()
  })
})

describe('screen day', () => {
  it('uses the official table and adds iqamah', () => {
    const d = screenDay(at(2026, 10, 26, 9, 0), SG, lookup)!
    expect(d.source).toBe('MUIS official timetable')
    expect(d.day.times.asr).toBe(at(2026, 10, 26, 16, 10))
    expect(d.iqamah.asr).toBe(at(2026, 10, 26, 16, 20))
    expect(d.iqamah.maghrib).toBe(at(2026, 10, 26, 19, 1))
    expect(d.friday).toBe(false)
  })

  it('falls back to calculation without a table', () => {
    const d = screenDay(at(2026, 10, 26, 9, 0), SG, noTable)!
    expect(d.source).toMatch(/^Calculated/)
    // Calibrated never to be earlier than MUIS, at most a couple of minutes later.
    expect(Math.abs(d.day.times.asr - at(2026, 10, 26, 16, 10))).toBeLessThan(6 * 60_000)
  })

  it('uses the khutbah time on Friday', () => {
    const d = screenDay(at(2026, 10, 30, 9, 0), SG, lookup)!
    expect(d.friday).toBe(true)
    expect(d.iqamah.dhuhr).toBe(at(2026, 10, 30, 13, 0))
  })

  it('never puts a fixed iqamah before the azan', () => {
    const c = { ...SG, iqamah: { asr: { fixed: '15:00' } } }
    expect(screenDay(at(2026, 10, 26, 9, 0), c, lookup)!.iqamah.asr).toBe(at(2026, 10, 26, 16, 10))
  })
})

describe('screen phases', () => {
  it('counts down to the next prayer', () => {
    const p = phaseAt(at(2026, 10, 26, 15, 27, 45), SG, lookup)!
    expect(p.kind).toBe('waiting')
    if (p.kind !== 'waiting') return
    expect(p.next).toBe('asr')
    expect(p.current).toBe('dhuhr')
    expect(countdown(p.at - at(2026, 10, 26, 15, 27, 45))).toBe('42:15')
  })

  it('shows the iqamah countdown after the azan, then dims for the prayer', () => {
    const azan = phaseAt(at(2026, 10, 26, 16, 12), SG, lookup)!
    expect(azan.kind).toBe('azan')
    if (azan.kind === 'azan') expect(azan.iqamah).toBe(at(2026, 10, 26, 16, 20))
    const prayer = phaseAt(at(2026, 10, 26, 16, 25), SG, lookup)!
    expect(prayer.kind).toBe('prayer')
    expect(phaseAt(at(2026, 10, 26, 16, 31), SG, lookup)!.kind).toBe('waiting')
  })

  it('dims longer on Friday', () => {
    expect(phaseAt(at(2026, 10, 30, 13, 35), SG, lookup)!.kind).toBe('prayer')
    expect(phaseAt(at(2026, 10, 30, 13, 41), SG, lookup)!.kind).toBe('waiting')
  })

  it('shows "azan now" briefly when there is no iqamah', () => {
    const c = { ...SG, iqamah: {} }
    expect(phaseAt(at(2026, 10, 26, 16, 11), c, lookup)!.kind).toBe('azan')
    expect(phaseAt(at(2026, 10, 26, 16, 14), c, lookup)!.kind).toBe('waiting')
  })

  it('counts Syuruk as the end of Subuh', () => {
    const p = phaseAt(at(2026, 10, 26, 6, 30), SG, lookup)!
    expect(p.kind === 'waiting' && p.next).toBe('sunrise')
  })

  it('highlights nothing between Syuruk and Zohor', () => {
    const p = phaseAt(at(2026, 10, 26, 9, 0), SG, lookup)!
    expect(p.kind === 'waiting' && p.current).toBeNull()
  })

  it("shows tomorrow's times after Isyak, with nothing highlighted", () => {
    const p = phaseAt(at(2026, 10, 26, 23, 0), SG, lookup)!
    expect(p.kind).toBe('waiting')
    if (p.kind !== 'waiting') return
    expect(p.next).toBe('fajr')
    expect(p.current).toBeNull()
    expect(p.day.day.day).toBe(27)
  })

  it('carries an Isyak iqamah past midnight', () => {
    const c = { ...SG, iqamah: { isha: { fixed: '23:58' } }, dimMinutes: 10 }
    expect(phaseAt(at(2026, 10, 27, 0, 3), c, lookup)!.kind).toBe('prayer')
  })

  it('adds Imsak in Ramadan', () => {
    // 1 Ramadan 1448 is around 8 February 2027 (Umm al-Qura).
    const d = screenDay(at(2027, 2, 15, 9, 0), SG, lookup)!
    expect(d.ramadan).toBe(true)
    expect(d.imsak).toBe(d.day.times.fajr - 10 * 60_000)
  })
})

describe('countdown', () => {
  it('rounds up and keeps hours', () => {
    expect(countdown(0)).toBe('0:00')
    expect(countdown(59_001)).toBe('1:00')
    expect(countdown(3_725_000)).toBe('1:02:05')
  })
})

describe('QR code for worshippers', () => {
  it('is on unless the committee turns it off', () => {
    expect(DEFAULT_CONFIG.showQr).toBe(true)
    expect(sanitize({}).showQr).toBe(true)
    expect(sanitize({ showQr: false }).showQr).toBe(false)
  })

  it("opens the web app next to the screen with the masjid's iqamah rules", () => {
    const c = { ...SG, iqamah: { fajr: { after: 15 }, dhuhr: { fixed: '13:15' }, maghrib: { after: 5 } } }
    const link = masjidAppLink(c, 'https://aarif86.github.io/PrayerTimesAsia/app/screen/#c=abc')!
    expect(link.startsWith('https://aarif86.github.io/PrayerTimesAsia/app/#masjid?n=Masjid+Ujian&')).toBe(true)
    expect(parseMasjidLink(link)).toEqual({
      name: 'Masjid Ujian', lat: 1.3721, lng: 103.9474, tz: TZ, cc: 'SG',
      jamaah: { fajr: { after: 15 }, dhuhr: { fixed: '13:15' }, maghrib: { after: 5 } }, jumuah: '13:00',
    })
    expect(masjidAppLink({ ...SG, place: null }, 'https://x/app/screen/')).toBeNull()
  })
})

describe('screen on clock-change nights', () => {
  const LDN: ScreenConfig = { ...DEFAULT_CONFIG, name: 'Masjid London', place: { name: 'London', lat: 51.5074, lng: -0.1278, tz: 'Europe/London', cc: 'GB', district: null } }
  const ldn = (y: number, mo: number, d: number, h: number, mi: number) => zonedTime(y, mo, d, h, mi, 0, 'Europe/London')
  const dayOf = (ms: number) => new Intl.DateTimeFormat('en-CA', { timeZone: 'Europe/London' }).format(new Date(ms))

  it('after Isyak on the night the clocks go forward, counts down to the next morning', () => {
    const now = ldn(2027, 3, 27, 23, 30)
    const p = phaseAt(now, LDN, noTable)!
    expect(p.kind).toBe('waiting')
    if (p.kind !== 'waiting') return
    expect(p.next).toBe('fajr')
    expect(dayOf(p.at)).toBe('2027-03-28')
    expect(p.at - now).toBeLessThan(12 * 3600_000)
  })

  it('after Isyak on the night the clocks go back, counts down to the next morning', () => {
    const now = ldn(2026, 10, 24, 23, 30)
    const p = phaseAt(now, LDN, noTable)!
    if (p.kind !== 'waiting') throw new Error(p.kind)
    expect(dayOf(p.at)).toBe('2026-10-25')
  })
})

describe('Masjid screen links', () => {
  it('reads the short code, the pairing code and the TV address from the hash', async () => {
    const { shortCodeFromHash, pairCodeFromHash, isTvHash } = await import('../src/screen/config')
    expect(shortCodeFromHash('#k=k3x9Qm2aB')).toBe('k3x9Qm2aB')
    expect(shortCodeFromHash('#k=short')).toBeNull()
    expect(pairCodeFromHash('#pair=k7m3qx')).toBe('K7M3QX')
    expect(pairCodeFromHash('#pair=K7M3Q')).toBeNull()
    expect(isTvHash('#tv')).toBe(true)
    expect(isTvHash('#c=abc')).toBe(false)
  })
})

describe('One address for TVs and phones', () => {
  it('tells smart TVs and TV boxes from phones and computers', async () => {
    const { looksLikeTv } = await import('../src/screen/config')
    expect(looksLikeTv('Mozilla/5.0 (SMART-TV; Linux; Tizen 6.0) AppleWebKit/537.36')).toBe(true)
    expect(looksLikeTv('Mozilla/5.0 (Web0S; Linux/SmartTV) AppleWebKit/537.36')).toBe(true)
    expect(looksLikeTv('Mozilla/5.0 (Linux; Android 9; AFTMM Build/PS7233) AppleWebKit/537.36 Silk')).toBe(true)
    expect(looksLikeTv('Mozilla/5.0 (Linux; Android 11; SHIELD Android TV) AppleWebKit/537.36')).toBe(true)
    expect(looksLikeTv('Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15')).toBe(false)
    expect(looksLikeTv('Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 Chrome/120 Safari/537.36')).toBe(false)
  })
})
