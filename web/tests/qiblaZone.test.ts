import { describe, expect, it } from 'vitest'
import { betterFix, nearMetres, NOT_LIVE_METRES, qiblaZone } from '../src/core/geo'

describe('qibla near the Haram', () => {
  it('hides the arrow inside 400 m, notes it to 2 km, normal beyond', () => {
    expect(qiblaZone(0)).toBe('haram')
    expect(qiblaZone(0.399)).toBe('haram')
    expect(qiblaZone(0.4)).toBe('near')
    expect(qiblaZone(1.99)).toBe('near')
    expect(qiblaZone(2)).toBe('far')
    expect(qiblaZone(3000)).toBe('far')
  })
  it('never says you are in the Haram for a place that is not a live fix', () => {
    expect(qiblaZone(0, NOT_LIVE_METRES)).toBe('unsure')
    expect(qiblaZone(1.9, NOT_LIVE_METRES)).toBe('unsure')
    expect(qiblaZone(2.1, NOT_LIVE_METRES)).toBe('near')
    expect(qiblaZone(8.1, NOT_LIVE_METRES)).toBe('far')
  })
  it('shows no arrow when the fix is rougher than the distance', () => {
    expect(qiblaZone(0.1, 65)).toBe('haram')
    expect(qiblaZone(0.1, 1500)).toBe('unsure')
    expect(qiblaZone(1, 300)).toBe('near')
    expect(qiblaZone(1, 1000)).toBe('unsure')
    expect(qiblaZone(3, 5000)).toBe('unsure')
  })
  it('keeps a good recent fix when a rough one agrees with it', () => {
    expect(betterFix(10, 10, 1500, 600)).toBe(false)
    expect(betterFix(10, 1500, 10, 600)).toBe(true)
    expect(betterFix(10, 10, 45, 5)).toBe(true)
    expect(betterFix(10, 10, 1500, 1600)).toBe(true)
    expect(betterFix(121, 10, 1500, 600)).toBe(true)
  })
  it('rounds short distances to 10 m and never says 0', () => {
    expect(nearMetres(0)).toBe(10)
    expect(nearMetres(0.123)).toBe(120)
    expect(nearMetres(0.8)).toBe(800)
  })
})
