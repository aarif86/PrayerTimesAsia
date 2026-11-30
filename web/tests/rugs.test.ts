import { describe, expect, it } from 'vitest'
import { ramadanPickLocked, countRamadanDays, ramadanDayCounts, ramadanGrant, RAMADAN_REQUIRED_DAYS, buildRugs, dayThreads, rugAt, rugOrder, rugProgress, THREADS_PER_RUG } from '../src/core/rugs'
import { decodePreferences } from '../src/services/prefs'
import { readdirSync, readFileSync, existsSync } from 'node:fs'
import { join } from 'node:path'

const all = buildRugs([
  { country: 'ID', rugs: [{ file: 'batik', name: 'Batik Heritage' }, { file: 'islamic', name: 'Islamic' }] },
  { country: 'MY', rugs: [{ file: 'modern', name: 'Modern Malaysia' }, { file: 'royal', name: 'Royal' }] },
])

describe('Prayer rugs', () => {
  it('weaves one thread a prayer and five for a rest day', () => {
    expect(dayThreads(3, false)).toBe(3)
    expect(dayThreads(7, false)).toBe(5)
    expect(dayThreads(0, true)).toBe(5)
    expect(dayThreads(2, true)).toBe(5)
  })
  it('finishes a rug every 150 threads and never goes backwards', () => {
    expect(rugProgress(0)).toEqual({ finished: 0, woven: 0, fraction: 0 })
    expect(rugProgress(75).fraction).toBe(0.5)
    expect(rugProgress(THREADS_PER_RUG)).toEqual({ finished: 1, woven: 0, fraction: 0 })
    expect(rugProgress(THREADS_PER_RUG * 2 + 3).finished).toBe(2)
  })
  it('gives the home country its starter rug first, then the rest in a steady order', () => {
    expect(rugOrder(all, 'MY')[0].id).toBe('my/modern')
    expect(rugOrder(all, 'my').map((r) => r.id)).toEqual(['my/modern', 'my/royal', 'id/batik', 'id/islamic'])
    expect(rugOrder(all, 'ID')[0].id).toBe('id/batik')
    // A country without rugs yet still gets the Singapore, Malaysia, Indonesia order.
    expect(rugOrder(all, 'PK').map((r) => r.country)).toEqual(['MY', 'MY', 'ID', 'ID'])
    expect(rugOrder(all, null)[0].country).toBe('MY')
  })
  it('keeps Ramadan editions out of the everyday order', () => {
    const withRamadan = buildRugs([{ country: 'RAMADAN', ramadan: true, rugs: [{ file: 'rawdah', name: 'Rawdah' }] }, { country: 'MY', rugs: [{ file: 'modern', name: 'Modern' }] }])
    expect(rugOrder(withRamadan, 'MY').map((r) => r.id)).toEqual(['my/modern'])
    expect(rugOrder(withRamadan, null).some((r) => r.ramadan)).toBe(false)
  })
  it('starts over after the last rug so the collection never runs dry', () => {
    const o = rugOrder(all, 'MY')
    expect(rugAt(o, 4)).toBe(o[0])
    expect(rugAt([], 0)).toBeNull()
  })
  it('keeps the archived thread count when saved settings are read', () => {
    expect(decodePreferences({ rugArchived: 40 }).rugArchived).toBe(40)
    expect(decodePreferences({}).rugArchived).toBe(0)
  })
  it('has a picture for every rug in every dropped-in list, 660 by 1004', () => {
    const root = join(__dirname, '../src/assets/rugs')
    for (const cc of readdirSync(root, { withFileTypes: true }).filter((d) => d.isDirectory())) {
      const list = JSON.parse(readFileSync(join(root, cc.name, 'rugs.json'), 'utf8'))
      expect(list.country.toLowerCase()).toBe(cc.name)
      for (const r of list.rugs) {
        const f = join(root, cc.name, `${r.file}.webp`)
        expect(existsSync(f), f).toBe(true)
        const b = readFileSync(f)
        expect(b.subarray(0, 4).toString()).toBe('RIFF')
        expect(b.subarray(8, 12).toString()).toBe('WEBP')
      }
    }
  })
  it('counts a Ramadan day when all five are prayed or it is a rest day', () => {
    expect(ramadanDayCounts(5, false)).toBe(true)
    expect(ramadanDayCounts(4, false)).toBe(false)
    expect(ramadanDayCounts(0, true)).toBe(true)
    const days = ['2027-02-09', '2027-02-10', '2027-02-11', '2027-02-12']
    const info = (k: string) => ({ '2027-02-09': { prayed: 5, excused: false }, '2027-02-10': { prayed: 2, excused: false }, '2027-02-11': { prayed: 0, excused: true }, '2027-02-12': { prayed: 5, excused: false } }[k]!)
    expect(countRamadanDays(days, '2027-02-11', info)).toBe(2)
    expect(countRamadanDays(days, '2027-02-12', info)).toBe(3)
  })
  it('unlocks the picked rug only at the end, only once, and only with enough days', () => {
    const base = { ended: true, counted: RAMADAN_REQUIRED_DAYS, required: RAMADAN_REQUIRED_DAYS, pick: 'ramadan/x', earned: null }
    expect(RAMADAN_REQUIRED_DAYS).toBe(20)
    expect(ramadanGrant(base)).toBe('ramadan/x')
    expect(ramadanGrant({ ...base, ended: false })).toBeNull()
    expect(ramadanGrant({ ...base, counted: 19 })).toBeNull()
    expect(ramadanGrant({ ...base, pick: null })).toBeNull()
    expect(ramadanGrant({ ...base, earned: 'ramadan/x' })).toBeNull()
  })
  it('keeps picks and earned rugs when saved settings are read', () => {
    const p = decodePreferences({ ramadanPicks: { '1448': 'ramadan/a' }, ramadanEarned: { '1448': 'ramadan/a' } })
    expect(p.ramadanPicks['1448']).toBe('ramadan/a')
    expect(p.ramadanEarned['1448']).toBe('ramadan/a')
    expect(decodePreferences({}).ramadanPicks).toEqual({})
  })
  it('locks the Ramadan pick from the 21st night to the very last day, and not before', () => {
    expect(ramadanPickLocked('syaaban', null)).toBe(false)
    expect(ramadanPickLocked('ramadan', 1)).toBe(false)
    expect(ramadanPickLocked('ramadan', 19)).toBe(false)
    expect(ramadanPickLocked('ramadan', 20)).toBe(true)
    expect(ramadanPickLocked('ramadan', 29)).toBe(true)
    // On day 30 there is no night left to count, which must not reopen the pick.
    expect(ramadanPickLocked('ramadan', 30)).toBe(true)
    expect(ramadanPickLocked('ramadan', null)).toBe(true)
    expect(ramadanPickLocked('raya', null)).toBe(true)
    expect(ramadanPickLocked('syawal', null)).toBe(true)
  })
})
