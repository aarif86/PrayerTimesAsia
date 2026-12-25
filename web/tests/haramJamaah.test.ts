import { describe, expect, it } from 'vitest'
import { haramFridayLine, haramGap, haramLine, haramPhase, haramPosition, haramSite, minutesLeft } from '../src/core/haramJamaah'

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
    expect(haramGap('fajr', 'makkah')).toEqual({ low: 14, high: 20 })
    expect(haramGap('maghrib', 'madinah')).toEqual({ low: 5, high: 8 })
    expect(haramGap('sunrise', 'quba')).toBeNull()
  })
  it('shows the first call before Subuh', () => {
    expect(haramPhase(at(-40), times, 'makkah', false)).toMatchObject({ kind: 'before', prayer: 'fajr', firstCall: true })
    expect(haramPhase(at(-90), times, 'makkah', false)).toBeNull()
  })
  it('waits, then nearly, then passed, then hides', () => {
    expect(haramPhase(at(5), times, 'makkah', false)).toMatchObject({ kind: 'waiting', earliest: at(14), latest: at(20), nearly: false })
    expect(haramPhase(at(18), times, 'makkah', false)).toMatchObject({ kind: 'waiting', nearly: true })
    expect(haramPhase(at(30), times, 'makkah', false)).toMatchObject({ kind: 'passed' })
    expect(haramPhase(at(45), times, 'makkah', false)).toBeNull()
  })
  it('has no iqamah wait on Friday Zohor', () => {
    expect(haramPhase(at(410), times, 'makkah', true)).toMatchObject({ kind: 'friday', part: 'before' })
    expect(haramPhase(at(430), times, 'makkah', true)).toMatchObject({ kind: 'friday', part: 'khutbah' })
  })
  it('keeps Maghrib short', () => {
    expect(haramPhase(at(721), times, 'makkah', false)).toMatchObject({ kind: 'waiting', prayer: 'maghrib', latest: at(728) })
  })
  it('shows nothing between prayers', () => {
    expect(haramPhase(at(240), times, 'makkah', false)).toBeNull()
  })
  it('counts minutes up', () => {
    expect(minutesLeft(at(10) + 1, at(0))).toBe(11)
    expect(minutesLeft(at(0), at(5))).toBe(0)
  })
})

describe('Ramadan', () => {
  it('keeps the Isyak card up for Janazah and the start of Taraweeh', () => {
    const isha = base + 810 * MIN
    expect(haramPhase(isha + 30 * MIN, times, 'makkah', false, false)).toBeNull()
    expect(haramPhase(isha + 30 * MIN, times, 'makkah', false, true)).toMatchObject({ kind: 'passed', prayer: 'isha' })
    expect(haramPhase(isha + 70 * MIN, times, 'makkah', false, true)).toBeNull()
  })
})

describe('Masjid Quba', () => {
  const quba = { latitude: 24.4392, longitude: 39.6172 }
  it('has its own circle inside the Masjid Nabawi one', () => {
    expect(haramSite(quba)).toBe('quba')
    expect(haramSite({ latitude: 24.4437, longitude: 39.6172 })).toBe('quba') // 500 m north
    expect(haramSite({ latitude: 24.4502, longitude: 39.6172 })).toBe('madinah') // 1.2 km north
  })
  it('has one iqamah time for each prayer, shorter in Ramadan', () => {
    const lows = (ramadan: boolean) => (['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'] as const).map((p) => haramGap(p, 'quba', ramadan)?.low)
    expect(lows(false)).toEqual([25, 20, 20, 10, 20])
    expect(lows(true)).toEqual([10, 20, 20, 10, 10])
    expect(haramGap('maghrib', 'quba')).toEqual({ low: 10, high: 10 })
  })
  it('has no first call before Subuh', () => {
    expect(haramPhase(at(-40), times, 'quba', false)).toBeNull()
    expect(haramPhase(at(-15), times, 'quba', false)).toMatchObject({ kind: 'before', firstCall: false })
  })
  it('counts to one time, then says it may have started', () => {
    expect(haramPhase(at(723), times, 'quba', false)).toMatchObject({ kind: 'waiting', earliest: at(730), latest: at(730) })
    expect(haramPhase(at(732), times, 'quba', false)).toMatchObject({ kind: 'passed', prayer: 'maghrib' })
  })
  it('never has a Janazah part', () => {
    expect(haramLine('maghrib', at(720), 'quba').steps).toEqual(['lead', 'azan', 'iqamah'])
    expect(haramLine('isha', at(810), 'quba', true).steps).toEqual(['azan', 'iqamah', 'taraweeh'])
    expect(haramFridayLine(at(420), 'quba').steps).toEqual(['azan', 'khutbah', 'jumaat'])
  })
})

describe('The line', () => {
  it('has one more mark than parts, never going back', () => {
    for (const site of ['makkah', 'madinah', 'quba'] as const) for (const ramadan of [false, true]) {
      const lines = [haramFridayLine(at(420), site), ...(['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'] as const).map((p) => haramLine(p, times[p], site, ramadan))]
      for (const l of lines) {
        expect(l.marks).toHaveLength(l.steps.length + 1)
        expect([...l.marks].sort((a, b) => a - b)).toEqual(l.marks)
      }
    }
  })
  it('moves through equal parts', () => {
    const line = haramLine('maghrib', at(720), 'quba')
    expect(haramPosition(line, at(700))).toEqual({ seg: 0, pos: 0 })
    expect(haramPosition(line, at(725))).toEqual({ seg: 1, pos: 0.5 })
    expect(haramPosition(line, at(900))).toEqual({ seg: 2, pos: 1 })
  })
  it('on Friday says azan first, then khutbah, and stays on the khutbah', () => {
    expect(haramPhase(at(424), times, 'makkah', true)).toMatchObject({ part: 'azan' })
    expect(haramPhase(at(425), times, 'makkah', true)).toMatchObject({ part: 'khutbah' })
    const line = haramFridayLine(at(420), 'makkah')
    expect(line.steps).toEqual(['azan', 'khutbah', 'jumaat', 'janazah'])
    expect(haramPosition(line, at(410))).toEqual({ seg: 0, pos: 0 })
    expect(haramPosition(line, at(464)).seg).toBe(1)
  })
})
