import { describe, expect, it } from 'vitest'
import { planJourney, between, stepsOf, pathPoints, travelPlan, type Leg, type Stop } from '../src/core/journeyPlan'
import { CITIES } from '../src/services/cities'
import { profileFor, profileMethod } from '../src/core/regions'
import { zonedTime } from '../src/core/tz'

const stop = (cc: string, name: string): Stop => {
  const p = CITIES.find((c) => c.countryCode === cc && c.name === name)!
  const pr = profileFor(cc)!
  return { name, coords: p.coordinates, tz: p.timeZoneID, method: profileMethod(pr), asr: pr.asr }
}
const SIN = stop('SG', 'Singapore City'), LON = stop('GB', 'London'), DOH = stop('QA', 'Doha')

describe('journey planner', () => {
  it('great circle ends match', () => {
    const m = between(SIN.coords, LON.coords, 0.5)
    expect(m.latitude).toBeGreaterThan(SIN.coords.latitude)
    expect(between(SIN.coords, LON.coords, 0).latitude).toBeCloseTo(SIN.coords.latitude, 3)
  })
  it('overnight Singapore to London has Fajr in the air or on landing, in order, covering the whole trip', () => {
    const leg: Leg = { from: SIN, to: LON, departMs: zonedTime(2027, 3, 10, 23, 55, 0, SIN.tz), arriveMs: zonedTime(2027, 3, 11, 5, 50, 0, LON.tz) }
    const plan = planJourney([leg])
    expect(plan.airMs).toBe(leg.arriveMs - leg.departMs)
    expect(plan.runs.length).toBeGreaterThan(1)
    for (let i = 1; i < plan.runs.length; i++) {
      expect(plan.runs[i].startMs).toBe(plan.runs[i - 1].endMs)
      expect(plan.runs[i].startMs % 60000).toBe(0)
    }
    expect(plan.runs[0].startedBeforeTakeoff).toBe(true)
    expect(plan.runs[plan.runs.length - 1].endsAfterLanding).toBe(true)
    const names = plan.runs.map((r) => r.prayer)
    expect(names).toContain('fajr')
    expect(plan.runs.some((r) => r.airMs > 0)).toBe(true)
  })
  it('a daytime flight can hold a whole prayer time in the air', () => {
    const leg: Leg = { from: SIN, to: DOH, departMs: zonedTime(2027, 3, 10, 9, 0, 0, SIN.tz), arriveMs: zonedTime(2027, 3, 10, 12, 30, 0, DOH.tz) }
    const plan = planJourney([leg])
    expect(plan.runs.every((r) => r.parts.length > 0)).toBe(true)
  })
  it('a connection gives a layover part', () => {
    const a: Leg = { from: SIN, to: DOH, departMs: zonedTime(2027, 3, 10, 9, 0, 0, SIN.tz), arriveMs: zonedTime(2027, 3, 10, 12, 30, 0, DOH.tz) }
    const b: Leg = { from: DOH, to: LON, departMs: zonedTime(2027, 3, 10, 18, 0, 0, DOH.tz), arriveMs: zonedTime(2027, 3, 10, 22, 0, 0, LON.tz) }
    const plan = planJourney([a, b])
    expect(plan.runs.some((r) => r.parts.some((p) => p.kind === 'layover'))).toBe(true)
  })

  it('steps: Maghrib before an evening takeoff is an airport step, later times begin in the air', () => {
    const leg: Leg = { from: SIN, to: LON, departMs: zonedTime(2027, 3, 10, 19, 10, 0, SIN.tz), arriveMs: zonedTime(2027, 3, 11, 6, 0, 0, LON.tz) }
    const plan = planJourney([leg])
    const steps = stepsOf([leg], plan)
    expect(steps.length).toBeGreaterThan(0)
    expect(steps.some((s) => s.prayer === 'sunrise')).toBe(false)
    for (let i = 1; i < steps.length; i++) expect(steps[i].atMs).toBeGreaterThanOrEqual(steps[i - 1].atMs)
    for (const s of steps) {
      if (s.kind === 'airport') { expect(s.atMs).toBe(leg.departMs); expect(s.beginMs).toBeLessThan(leg.departMs) }
      if (s.kind === 'air') { expect(s.relMs).toBeGreaterThanOrEqual(0); expect(s.atMs).toBeGreaterThanOrEqual(leg.departMs); expect(s.atMs).toBeLessThan(leg.arriveMs) }
    }
    expect(steps.filter((s) => s.kind === 'airport').length).toBeLessThanOrEqual(2)
  })
  it('steps: a stopover prayer is a layover step', () => {
    const a: Leg = { from: SIN, to: DOH, departMs: zonedTime(2027, 3, 10, 8, 0, 0, SIN.tz), arriveMs: zonedTime(2027, 3, 10, 11, 30, 0, DOH.tz) }
    const b: Leg = { from: DOH, to: LON, departMs: zonedTime(2027, 3, 10, 21, 0, 0, DOH.tz), arriveMs: zonedTime(2027, 3, 11, 1, 30, 0, LON.tz) }
    const steps = stepsOf([a, b], planJourney([a, b]))
    expect(steps.some((s) => s.kind === 'layover' && s.stop?.name === 'Doha')).toBe(true)
  })
  it('path points stay continuous across the date line', () => {
    const tok = { latitude: 35.7, longitude: 139.7 }, lax = { latitude: 34, longitude: -118.4 }
    const pts = pathPoints(tok, lax)
    for (let i = 1; i < pts.length; i++) expect(Math.abs(pts[i][1] - pts[i - 1][1])).toBeLessThan(30)
  })

  it('travel plan: Maghrib and Isha can be joined on an evening flight, Hanafi never joins', () => {
    const leg: Leg = { from: SIN, to: LON, departMs: zonedTime(2027, 3, 10, 19, 30, 0, SIN.tz), arriveMs: zonedTime(2027, 3, 11, 1, 25, 0, LON.tz) }
    const tp = travelPlan([leg], { jamak: true, from: 'leave' })
    expect(tp.far).toBe(true)
    const pair = tp.items.find((i) => i.prayers[0] === 'maghrib')!
    expect(pair.prayers).toEqual(['maghrib', 'isha'])
    expect(pair.rakaat).toEqual([3, 2])
    expect(pair.late!.fromMs).toBeGreaterThanOrEqual(pair.early.toMs)
    const h = travelPlan([leg], { jamak: false, from: 'leave' })
    expect(h.items.every((i) => i.prayers.length === 1 && i.late === null)).toBe(true)
  })
  it('travel plan: Singapore to Kuala Lumpur is far enough and a same city trip is not', () => {
    const KUL = stop('MY', 'Kuala Lumpur')
    const leg: Leg = { from: SIN, to: KUL, departMs: zonedTime(2027, 3, 10, 19, 30, 0, SIN.tz), arriveMs: zonedTime(2027, 3, 10, 20, 30, 0, KUL.tz) }
    const tp = travelPlan([leg], { jamak: true, from: 'leave' })
    expect(tp.far).toBe(true)
    const near: Leg = { from: SIN, to: stop('SG', 'Singapore City'), departMs: leg.departMs, arriveMs: leg.arriveMs }
    expect(travelPlan([near], { jamak: true, from: 'leave' }).far).toBe(false)
  })

  it('travel plan: Dhuhr with Asr, windows meet, and an earlier leave time opens the window sooner', () => {
    const leg: Leg = { from: SIN, to: LON, departMs: zonedTime(2027, 3, 10, 14, 0, 0, SIN.tz), arriveMs: zonedTime(2027, 3, 10, 20, 0, 0, LON.tz) }
    const a = travelPlan([leg], { jamak: true, from: 'takeoff' }).items.find((i) => i.prayers[0] === 'dhuhr')!
    expect(a.prayers).toEqual(['dhuhr', 'asr'])
    expect(a.rakaat).toEqual([2, 2])
    expect(a.early.toMs).toBe(a.late!.fromMs)
    expect(a.early.fromMs).toBe(leg.departMs)
    const b = travelPlan([leg], { jamak: true, from: 'leave', leaveMs: leg.departMs - 1_800_000 }).items.find((i) => i.prayers[0] === 'dhuhr')!
    expect(b.early.fromMs).toBe(leg.departMs - 1_800_000)
  })
  it('travel plan: a prayer that ended before you count as a traveller is not listed', () => {
    const leg: Leg = { from: SIN, to: LON, departMs: zonedTime(2027, 3, 10, 21, 0, 0, SIN.tz), arriveMs: zonedTime(2027, 3, 11, 5, 0, 0, LON.tz) }
    const tp = travelPlan([leg], { jamak: true, from: 'takeoff' })
    expect(tp.items.some((i) => i.prayers.includes('asr'))).toBe(false)
    expect(tp.items.every((i) => i.early.toMs > leg.departMs)).toBe(true)
  })
  it('travel plan: a trip that ends back home gives no traveller windows after landing', () => {
    const KUL = stop('MY', 'Kuala Lumpur')
    const out: Leg = { from: SIN, to: KUL, departMs: zonedTime(2027, 3, 10, 8, 0, 0, SIN.tz), arriveMs: zonedTime(2027, 3, 10, 9, 0, 0, KUL.tz) }
    const back: Leg = { from: KUL, to: SIN, departMs: zonedTime(2027, 3, 10, 17, 0, 0, KUL.tz), arriveMs: zonedTime(2027, 3, 10, 18, 0, 0, SIN.tz) }
    const tp = travelPlan([out, back], { jamak: true, from: 'takeoff' })
    for (const i of tp.items) { expect(i.early.toMs).toBeLessThanOrEqual(back.arriveMs); if (i.late) expect(i.late.toMs).toBeLessThanOrEqual(back.arriveMs) }
  })
})
