import { describe, expect, it } from 'vitest'
import { haramGap, haramPhase, haramSite, minutesLeft } from '../src/core/haramJamaah'

const MIN = 60_000
const base = 1_800_000_000_000
const times = {
  fajr: base, sunrise: base + 80 * MIN, dhuhr: base + 420 * MIN, asr: base + 600 * MIN,
  maghrib: base + 720 * MIN, isha: base + 810 * MIN,
}
const at = (m: number) => base + m * MIN

describe('Haram jamaah estimate', () => {
  it('finds the two Harams and nothing else', () => {
    expect(haramSite({ latitude: 21.4225, longitude: 39.8262 })).toBe('makkah')
    expect(haramSite({ latitude: 24.4672, longitude: 39.6111 })).toBe('madinah')
    expect(haramSite({ latitude: 1.3521, longitude: 103.8198 })).toBeNull()
    expect(haramSite({ latitude: 21.5433, longitude: 39.1728 })).toBeNull() // Jeddah
  })
  it('has a range for each prayer and none for sunrise', () => {
    expect(haramGap('fajr')).toEqual({ low: 15, high: 20 })
    expect(haramGap('maghrib')).toEqual({ low: 5, high: 10 })
    expect(haramGap('sunrise')).toBeNull()
  })
  it('shows the first call before Subuh', () => {
    expect(haramPhase(at(-40), times, false)).toMatchObject({ kind: 'before', prayer: 'fajr', firstCall: true })
    expect(haramPhase(at(-90), times, false)).toBeNull()
  })
  it('waits, then nearly, then passed, then hides', () => {
    expect(haramPhase(at(5), times, false)).toMatchObject({ kind: 'waiting', earliest: at(15), latest: at(20), nearly: false })
    expect(haramPhase(at(18), times, false)).toMatchObject({ kind: 'waiting', nearly: true })
    expect(haramPhase(at(30), times, false)).toMatchObject({ kind: 'passed' })
    expect(haramPhase(at(45), times, false)).toBeNull()
  })
  it('has no iqamah wait on Friday Zohor', () => {
    expect(haramPhase(at(410), times, true)).toMatchObject({ kind: 'friday', started: false })
    expect(haramPhase(at(430), times, true)).toMatchObject({ kind: 'friday', started: true })
  })
  it('keeps Maghrib short', () => {
    expect(haramPhase(at(721), times, false)).toMatchObject({ kind: 'waiting', prayer: 'maghrib', latest: at(730) })
  })
  it('shows nothing between prayers', () => {
    expect(haramPhase(at(240), times, false)).toBeNull()
  })
  it('counts minutes up', () => {
    expect(minutesLeft(at(10) + 1, at(0))).toBe(11)
    expect(minutesLeft(at(0), at(5))).toBe(0)
  })
})

describe('Ramadan', () => {
  it('keeps the Isyak card up for Janazah and the start of Taraweeh', () => {
    const isha = base + 810 * MIN
    expect(haramPhase(isha + 30 * MIN, times, false, false)).toBeNull()
    expect(haramPhase(isha + 30 * MIN, times, false, true)).toMatchObject({ kind: 'passed', prayer: 'isha' })
    expect(haramPhase(isha + 70 * MIN, times, false, true)).toBeNull()
  })
})
