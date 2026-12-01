import { describe, expect, it } from 'vitest'
import { browserName, deviceLines, deviceText, osName } from '../src/core/deviceDetails'
import { noteLink } from '../src/ui/Feedback'

const base = { version: '1.0.0 (web)', ua: 'Mozilla/5.0 (Windows NT 10.0) Chrome/130.0 Safari/537', language: 'en-SG', screen: '1920 by 1080', look: 'sunPath', theme: 'dark', largeText: false, desktopApp: false, installed: false }

describe('device details', () => {
  it('reads system and browser from the user agent', () => {
    expect(osName(base.ua)).toBe('Windows')
    expect(browserName(base.ua)).toBe('Chrome 130')
    expect(osName('Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X)')).toBe('iOS 18.2')
  })
  it('names the product, and adds the city only when asked', () => {
    expect(deviceLines({ ...base, desktopApp: true })[0].value).toBe('Windows app')
    expect(deviceLines({ ...base, countryCode: 'sg' }).some((l) => l.key === 'device_city')).toBe(false)
    expect(deviceLines({ ...base, countryCode: 'sg', city: 'Singapore' }).find((l) => l.key === 'device_city')?.value).toBe('Singapore')
  })
  it('never carries a name, email, location or id', () => {
    const t = deviceText(deviceLines({ ...base, countryCode: 'SG', lastProblem: 'Error on 1 Dec' }))
    expect(t).not.toMatch(/email|latitude|longitude|advertis/i)
    expect(t).toContain('Last problem: Error on 1 Dec')
  })
  it('puts the fields in the note link only when given', () => {
    expect(new URL(noteLink('broke', 'hi', null, false)).searchParams.has('device_product')).toBe(false)
    const u = new URL(noteLink('broke', 'hi', 'Device details', false, { device_product: 'Web app' }))
    expect(u.searchParams.get('device_product')).toBe('Web app')
  })
})
