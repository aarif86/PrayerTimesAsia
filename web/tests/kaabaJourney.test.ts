import { describe, expect, it } from 'vitest'
import { KAABA } from '../src/core/geo'
import { hereAction, isActive, markAsked, markHere, newJourney, progress, roundedDistance, shouldAsk, shouldEnd, summary, undoLast } from '../src/core/kaabaJourney'

const SG = { name: 'Singapore', countryCode: 'SG', coordinates: { latitude: 1.3521, longitude: 103.8198 } }
const DOHA = { name: 'Doha', countryCode: 'QA', coordinates: { latitude: 25.2731, longitude: 51.6081 } }
const JEDDAH = { name: 'Jeddah', countryCode: 'SA', coordinates: { latitude: 21.6796, longitude: 39.1565 } }
const MAKKAH = { name: 'Makkah', countryCode: 'SA', coordinates: { latitude: 21.4229, longitude: 39.8262 } }
const HOTEL = { name: 'Makkah', countryCode: 'SA', coordinates: { latitude: 21.43, longitude: 39.85 } }
const DAY = 86_400_000

describe('Journey to the Kaaba', () => {
  it('runs from home to the Kaaba', () => {
    let j = newJourney('umrah', SG, 0)
    expect(isActive(j)).toBe(true)
    expect(j.stops[0].km).toBeGreaterThan(7000)
    expect(hereAction(j, SG)).toBe('same')
    j = markHere(j, DOHA, DAY / 2)
    j = markHere(j, JEDDAH, DAY)
    expect(j.stops.map((s) => s.kind)).toEqual(['start', 'stop', 'stop'])
    expect(hereAction(j, HOTEL)).toBe('stop')
    j = markHere(j, HOTEL, DAY * 1.2)
    expect(hereAction(j, MAKKAH)).toBe('haram')
    j = markHere(j, MAKKAH, DAY * 1.3)
    expect(hereAction(j, MAKKAH)).toBe('kaaba')
    j = markHere(j, MAKKAH, DAY * 1.4)
    expect(j.doneAt).toBe(DAY * 1.4)
    expect(j.stops[j.stops.length - 1]).toMatchObject({ kind: 'kaaba', km: 0, coordinates: KAABA })
    expect(progress(j)).toBe(1)
    const sum = summary(j)
    expect(sum.stops).toBe(5)
    expect(sum.countries).toBe(3)
    expect(sum.days).toBe(2)
    expect(sum.qiblaTurned).toBeGreaterThan(100)
    expect(sum.travelledKm).toBeGreaterThan(j.stops[0].km)
  })

  it('ends itself when forgotten for a week, or when back in the start country', () => {
    const JB = { name: 'Ulu Tiram', countryCode: 'MY', coordinates: { latitude: 1.6, longitude: 103.8 } }
    const j = newJourney('umrah', SG, 0)
    expect(shouldEnd(j, JB, 3 * DAY)).toBe(false)
    expect(shouldEnd(j, JB, 8 * DAY)).toBe(true)
    // Went abroad, then is back home: finished.
    const trip = markHere(j, JEDDAH, DAY)
    expect(shouldEnd(trip, JEDDAH, 2 * DAY)).toBe(false)
    expect(shouldEnd(trip, SG, 3 * DAY)).toBe(true)
    // Never left the start country: not ended by that rule.
    expect(shouldEnd(j, SG, 3 * DAY)).toBe(false)
    // Already done stays done.
    expect(shouldEnd({ ...trip, doneAt: 5 }, SG, 9 * DAY)).toBe(false)
  })

  it('takes back the last stop, but never the start', () => {
    let j = markHere(newJourney('hajj', SG, 0), DOHA, 1)
    j = undoLast(j)
    expect(j.stops).toHaveLength(1)
    expect(undoLast(j)).toBe(j)
  })

  it('asks once per new country and once on reaching Makkah', () => {
    let j = newJourney('umrah', SG, 0)
    expect(shouldAsk(j, SG)).toBe(false)
    expect(shouldAsk(j, DOHA)).toBe(true)
    j = markAsked(j, 'QA')
    expect(shouldAsk(j, DOHA)).toBe(false)
    j = markHere(j, JEDDAH, 1)
    expect(shouldAsk(j, HOTEL)).toBe(true)
    expect(shouldAsk(null, DOHA)).toBe(false)
  })

  it('rounds distances honestly', () => {
    expect(roundedDistance(7234.4)).toEqual({ km: 7230 })
    expect(roundedDistance(73.6)).toEqual({ km: 74 })
    expect(roundedDistance(1.26)).toEqual({ km: 1.3 })
    expect(roundedDistance(0.213)).toEqual({ m: 200 })
    expect(roundedDistance(0.001)).toEqual({ m: 50 })
  })
})
