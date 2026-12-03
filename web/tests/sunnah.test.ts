import { describe, expect, it } from 'vitest'
import { SUNNAH, SUNNAH_HADITH, SUNNAH_THREAD, hadithForSunnah, sunnahDayThreads, sunnahFor } from '../src/core/sunnah'
import { decodePreferences } from '../src/services/prefs'
import { rugProgress } from '../src/core/rugs'
import { appWord } from '../src/core/appWords'

describe('Sunnah rawatib', () => {
  it('is only the ten stressed rakaat: Fajr 2 before, Dhuhr 2 before and 2 after, Maghrib 2 after, Isha 2 after', () => {
    expect(SUNNAH.map((g) => g.id)).toEqual(['fajr-before', 'dhuhr-before', 'dhuhr-after', 'maghrib-after', 'isha-after'])
    expect(SUNNAH.reduce((n, g) => n + g.rakaat, 0)).toBe(10)
    expect(sunnahFor('asr')).toEqual([])
    expect(sunnahFor('dhuhr').map((g) => g.when)).toEqual(['before', 'after'])
  })
  it('weaves half a thread each, doubled in Ramadan, and never more than the five', () => {
    expect(SUNNAH_THREAD).toBe(0.5)
    expect(sunnahDayThreads(0, false)).toBe(0)
    expect(sunnahDayThreads(5, false)).toBe(2.5)
    expect(sunnahDayThreads(5, true)).toBe(5)
    expect(sunnahDayThreads(9, false)).toBe(2.5)
    expect(sunnahDayThreads(-1, true)).toBe(0)
  })
  it('half threads still give whole threads on the rug', () => {
    expect(rugProgress(149.5).woven).toBe(149)
    expect(rugProgress(150.5).finished).toBe(1)
  })
  it('is on by default and starts with nothing ticked', () => {
    const p = decodePreferences({})
    expect(p.showSunnah).toBe(true)
    expect(p.sunnahLog).toEqual({})
    expect(decodePreferences({ showSunnah: false }).showSunnah).toBe(false)
  })
  it('cites checked sources and has the Arabic', () => {
    expect(SUNNAH_HADITH.fajr.ref).toBe('Sahih Muslim 725a')
    expect(SUNNAH_HADITH.ten.ref).toContain('Sahih al-Bukhari 1180')
    expect(hadithForSunnah('fajr')).toBe(SUNNAH_HADITH.fajr)
    for (const p of ['dhuhr', 'maghrib', 'isha'] as const) expect(hadithForSunnah(p)).toBe(SUNNAH_HADITH.ten)
    for (const h of Object.values(SUNNAH_HADITH)) expect(h.arabic).toMatch(/[؀-ۿ]/)
  })
  it('has words in English, Malay and Indonesian', () => {
    expect(appWord('en', 'sunnah.before', { n: 2 })).toBe('Before 2')
    expect(appWord('ms', 'sunnah.before', { n: 2 })).toBe('Qabliyah 2')
    expect(appWord('id', 'sunnah.after', { n: 2 })).toContain('Ba')
  })
})
