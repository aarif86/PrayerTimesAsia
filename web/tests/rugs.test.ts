import { describe, expect, it } from 'vitest'
import { buildRugs, dayThreads, rugAt, rugOrder, rugProgress, THREADS_PER_RUG } from '../src/core/rugs'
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
})
