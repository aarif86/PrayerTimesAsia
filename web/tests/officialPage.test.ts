import { describe, expect, it } from 'vitest'
import { authorityPage, officialPage, type OfficialSource } from '../src/core/official'
import { profileFor, profileMethod } from '../src/core/regions'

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

describe('authorityPage', () => {
  it('links every country that uses its authority method, on that authority site', () => {
    for (const code of ['SA', 'AE', 'QA', 'EG', 'TR', 'MA', 'DZ', 'TN', 'ZA', 'FR', 'BA', 'RU', 'KZ', 'AL', 'KG']) {
      const p = profileFor(code)!
      expect(p.source).toBe('authority')
      expect(profileMethod(p).id).toBe(p.methodID)
      const page = authorityPage(code)!
      const host = new URL(page.url).hostname
      expect(page.url.startsWith('https://')).toBe(true)
      expect(host === page.site || host.endsWith(`.${page.site}`)).toBe(true)
    }
  })

  it('has no link where no authority page could be read', () => {
    for (const code of ['IR', 'JO', 'KW', 'MY', 'TH', null]) expect(authorityPage(code)).toBeNull()
  })
})
