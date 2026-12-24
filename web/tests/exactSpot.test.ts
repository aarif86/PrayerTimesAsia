import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { store } from '../src/services/store'

// "Use my location" on the Qibla screen with Makkah picked by hand and an old saved place in Singapore.
type Ok = (p: unknown) => void
type Bad = (e: unknown) => void
let ask: { ok: Ok; bad: Bad; options: PositionOptions } | null = null
let watch: { ok: Ok; bad: Bad } | null = null
const cleared: number[] = []

const at = (latitude: number, longitude: number, accuracy: number) => ({ coords: { latitude, longitude, accuracy }, timestamp: Date.now() })
const refused = { code: 1, PERMISSION_DENIED: 1 }
const timedOut = { code: 3, PERMISSION_DENIED: 1 }
const makkah = { id: 'mk', name: 'Makkah', countryCode: 'SA', countryName: 'Saudi Arabia', timeZoneID: 'Asia/Riyadh', coordinates: { latitude: 21.4225, longitude: 39.8262 } }
const singapore = { id: 'gps', name: 'Tampines', countryCode: 'SG', countryName: 'Singapore', timeZoneID: 'Asia/Singapore', coordinates: { latitude: 1.35, longitude: 103.94 } }

beforeEach(() => {
  ask = null; watch = null; cleared.length = 0
  vi.stubGlobal('navigator', Object.assign(Object.create(globalThis.navigator ?? {}), {
    geolocation: {
      getCurrentPosition: (ok: Ok, bad: Bad, options: PositionOptions) => { ask = { ok, bad, options } },
      watchPosition: (ok: Ok, bad: Bad) => { watch = { ok, bad }; return 7 },
      clearWatch: (id: number) => { cleared.push(id) },
    },
  }))
  store.choose(makkah)
  store.gpsPlace = singapore
  store.liveSpot = null
  store.spotAsk = 'idle'
  store.gpsStatus = 'idle'
})
afterEach(() => vi.unstubAllGlobals())

describe('use my location near the Kaaba', () => {
  it('keeps the picked place until a fix is here', () => {
    store.useExactSpot()
    expect(store.spotAsk).toBe('asking')
    expect(ask!.options.enableHighAccuracy).toBe(true)
    expect(store.activePlace!.name).toBe('Makkah')
    ask!.ok(at(21.4232, 39.8268, 12))
    expect(store.prefs.useGPS).toBe(true)
    expect(store.activePlace!.countryCode).toBe('SA')
    expect(store.activePlace!.coordinates.latitude).toBeCloseTo(21.4232)
    expect(store.liveSpot!.accuracy).toBe(12)
  })
  it('stays on the picked place when refused or when no fix comes', () => {
    store.useExactSpot()
    ask!.bad(refused)
    expect([store.prefs.useGPS, store.gpsStatus, store.activePlace!.name]).toEqual([false, 'denied', 'Makkah'])
    store.useExactSpot()
    ask!.bad(timedOut)
    expect([store.prefs.useGPS, store.spotAsk, store.activePlace!.name]).toEqual([false, 'failed', 'Makkah'])
  })
  it('a rough fix does not replace a good one, and walking does', () => {
    const stop = store.watchNearKaaba()
    watch!.ok(at(21.4232, 39.8268, 10))
    watch!.ok(at(21.4290, 39.8300, 1500))
    expect(store.liveSpot!.accuracy).toBe(10)
    watch!.ok(at(21.4260, 39.8268, 15))
    expect(store.liveSpot!.coordinates.latitude).toBeCloseTo(21.426)
    watch!.bad(refused)
    expect(store.liveSpot).toBeNull()
    stop()
    expect(cleared).toEqual([7])
  })
})
