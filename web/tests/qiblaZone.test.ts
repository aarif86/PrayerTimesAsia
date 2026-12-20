import { describe, expect, it } from 'vitest'
import { nearMetres, qiblaZone } from '../src/core/geo'

describe('qibla near the Haram', () => {
  it('hides the arrow inside 400 m, notes it to 2 km, normal beyond', () => {
    expect(qiblaZone(0)).toBe('haram')
    expect(qiblaZone(0.399)).toBe('haram')
    expect(qiblaZone(0.4)).toBe('near')
    expect(qiblaZone(1.99)).toBe('near')
    expect(qiblaZone(2)).toBe('far')
    expect(qiblaZone(3000)).toBe('far')
  })
  it('rounds short distances to 10 m and never says 0', () => {
    expect(nearMetres(0)).toBe(10)
    expect(nearMetres(0.123)).toBe(120)
    expect(nearMetres(0.8)).toBe(800)
  })
})
