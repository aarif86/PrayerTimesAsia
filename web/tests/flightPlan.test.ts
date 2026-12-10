import { describe, expect, it } from 'vitest'
import { clockHour, estimatePosition, flightRows, intermediate } from '../src/core/flightPlan'
import { distanceKm, qiblaBearing } from '../src/core/geo'
import type { Place } from '../src/core/place'
import { zonedTime } from '../src/core/tz'

const place = (id: string, name: string, cc: string, tz: string, latitude: number, longitude: number): Place =>
  ({ id, name, countryCode: cc, timeZoneID: tz, coordinates: { latitude, longitude } })
const SIN = place('s', 'Singapore', 'SG', 'Asia/Singapore', 1.3521, 103.8198)
const LON = place('l', 'London', 'GB', 'Europe/London', 51.5074, -0.1278)
const KL = place('k', 'Kuala Lumpur', 'MY', 'Asia/Kuala_Lumpur', 3.139, 101.6869)

describe('flight prayers', () => {
  it('midpoint is between the cities', () => {
    const m = intermediate(SIN.coordinates, LON.coordinates, 0.5)
    expect(Math.abs(distanceKm(SIN.coordinates, m) - distanceKm(m, LON.coordinates))).toBeLessThan(5)
  })
  it('estimate only while flying', () => {
    const t = 1_800_000_000_000
    expect(estimatePosition(SIN.coordinates, LON.coordinates, t, t + 3600_000, t - 10)).toBeNull()
    expect(estimatePosition(SIN.coordinates, LON.coordinates, t, t + 3600_000, t + 1800_000)).not.toBeNull()
  })
  it('clock hour is 12 facing the Qibla, 3 when it is to the right', () => {
    const q = qiblaBearing(SIN.coordinates)
    expect(clockHour(SIN.coordinates, q)).toBe(12)
    expect(clockHour(SIN.coordinates, q - 90)).toBe(3)
    expect(clockHour(SIN.coordinates, q + 90)).toBe(9)
  })
  it('a short Singapore to Kuala Lumpur hop has rows in order and none in the wrong place', () => {
    const dep = zonedTime(2027, 3, 10, 12, 0, 0, SIN.timeZoneID)
    const arr = zonedTime(2027, 3, 10, 13, 5, 0, KL.timeZoneID)
    const rows = flightRows(SIN, KL, dep, arr)
    expect(rows.length).toBeGreaterThan(0)
    for (let i = 1; i < rows.length; i++) expect(rows[i].start).toBeGreaterThanOrEqual(rows[i - 1].start)
    expect(rows.some((r) => r.prayer === 'dhuhr')).toBe(true)
  })
  it('night flight Singapore to London meets Fajr on the way or after landing', () => {
    const dep = zonedTime(2027, 3, 10, 23, 55, 0, SIN.timeZoneID)
    const arr = zonedTime(2027, 3, 11, 5, 50, 0, LON.timeZoneID)
    const rows = flightRows(SIN, LON, dep, arr)
    expect(rows.some((r) => r.prayer === 'fajr')).toBe(true)
  })
  it('landing before take off gives nothing', () => {
    expect(flightRows(SIN, KL, 2000, 1000)).toEqual([])
  })
})
