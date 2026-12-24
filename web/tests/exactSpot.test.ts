import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { store } from '../src/services/store'

// "Use my location" on the Qibla screen with Makkah picked by hand and an old saved place in Singapore.
type Ok = (p: unknown) => void
type Bad = (e: unknown) => void
let ask: { ok: Ok; bad: Bad; options: PositionOptions } | null = null
let watch: { ok: Ok; bad: Bad } | null = null
let lastId = 0
let rough: Ok | null = null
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
      // The low accuracy request that follows once location is on.
      getCurrentPosition: (ok: Ok) => { rough = ok },
      watchPosition: (ok: Ok, bad: Bad, options: PositionOptions) => { ask = { ok, bad, options }; watch = ask; return ++lastId },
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
    ask!.ok(at(21.9, 39.5, 9000))
    expect([store.prefs.useGPS, store.spotAsk]).toEqual([false, 'asking'])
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
    expect(cleared).toEqual([lastId])
  })
  it('a rough answer right after does not replace the good fix', () => {
    store.useExactSpot()
    ask!.bad({ code: 2, PERMISSION_DENIED: 1 })
    expect(store.spotAsk).toBe('asking')
    ask!.ok(at(1.3521, 103.9448, 12))
    rough!(at(1.4655, 103.7578, 9000))
    expect([store.activePlace!.countryCode, store.gpsStatus]).toEqual(['SG', 'ok'])
  })
  it('a place picked while waiting wins over the late fix', () => {
    store.useExactSpot()
    store.choose({ ...makkah, id: 'tk', name: 'Tokyo', countryCode: 'JP', coordinates: { latitude: 35.68, longitude: 139.76 } })
    ask!.ok(at(21.4232, 39.8268, 12))
    expect([store.prefs.useGPS, store.spotAsk, store.activePlace!.name]).toEqual([false, 'idle', 'Tokyo'])
  })
  it('gives up after 20 seconds of rough fixes, and drops a spot with no news for two minutes', () => {
    vi.useFakeTimers()
    store.useExactSpot()
    ask!.ok(at(21.9, 39.5, 9000))
    vi.advanceTimersByTime(20_001)
    expect([store.prefs.useGPS, store.spotAsk]).toEqual([false, 'failed'])
    const stop = store.watchNearKaaba()
    watch!.ok(at(21.4232, 39.8268, 10))
    vi.advanceTimersByTime(136_000)
    expect(store.liveSpot).toBeNull()
    stop()
    vi.useRealTimers()
  })
})
