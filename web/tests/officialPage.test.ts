import { describe, expect, it } from 'vitest'
import { officialPage, type OfficialSource } from '../src/core/official'

const ALL: OfficialSource[] = [
  { kind: 'muis' }, { kind: 'jakim', zone: 'SGR01' }, { kind: 'kemenag', regency: 'Kota Bandung' },
  { kind: 'london' }, { kind: 'brunei', zone: 'BN1' }, { kind: 'fianz', city: 'Auckland' },
]

describe('officialPage', () => {
  it('sends every official source to an https page on its own site', () => {
    for (const s of ALL) {
      const p = officialPage(s)
      const host = new URL(p.url).hostname
      expect(p.url.startsWith('https://')).toBe(true)
      expect(host === p.site || host.endsWith(`.${p.site}`)).toBe(true)
    }
  })

  it('names the zone or area the reader picks on the page', () => {
    expect(officialPage({ kind: 'jakim', zone: 'SGR01' }).zone).toBe('SGR01')
    expect(officialPage({ kind: 'fianz', city: 'Auckland' }).area).toBe('Auckland')
    expect(officialPage({ kind: 'kemenag', regency: 'Kota Bandung' }).area).toBe('Kota Bandung')
    expect(officialPage({ kind: 'muis' }).zone).toBeUndefined()
  })
})
