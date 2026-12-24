import type { Coordinates } from './engine'
import { distanceKm } from './geo'
import { NAMES, isRightToLeft, type AsrSchool, type NamingStyle } from './prayer'
import { appLocale, tr } from './appWords'

/**
 * Traveller's concessions (rukhsah): shortening (qasar) and combining (jamak).
 * Guidance, not a fatwa. Two marhalah ≈ 81 km (Shafi'i; some use 89 km), ≈ 78 km Hanafi.
 */
export interface MusafirRules { school: AsrSchool; thresholdKm: number }

export const maxStayDays = (r: MusafirRules) => (r.school === 'hanafi' ? 15 : 3)
export const allowsJamak = (r: MusafirRules) => r.school !== 'hanafi'

export type MusafirStatus =
  | { kind: 'home' }
  | { kind: 'nearby'; distanceKm: number }
  | { kind: 'traveller'; distanceKm: number }
  | { kind: 'settled'; distanceKm: number; days: number }

/**
 * `daysHere` counts calendar days since arriving. Day 0 is the day you arrive and does not count. Days 1 to
 * maxStayDays are the full days of the stay. The day you leave does not count either, so the concession still
 * holds on day maxStayDays + 1 (5 calendar days in all in the Shafi'i school). `stayLonger` is the traveller
 * saying they will stay longer, which ends the concession at once.
 */
export function musafirStatus(home: Coordinates | null | undefined, current: Coordinates, daysHere: number,
  rules: MusafirRules, stayLonger = false): MusafirStatus | null {
  if (!home) return null
  const km = distanceKm(home, current)
  if (km < 2) return { kind: 'home' }
  if (km < rules.thresholdKm) return { kind: 'nearby', distanceKm: km }
  if (stayLonger || daysHere > maxStayDays(rules) + 1) return { kind: 'settled', distanceKm: km, days: daysHere }
  return { kind: 'traveller', distanceKm: km }
}

export function musafirGuidance(status: MusafirStatus, rules: MusafirRules, _naming: NamingStyle, stayLonger = false): { title: string; body: string } {
  switch (status.kind) {
    case 'home':
      return { title: tr('journey.homeTitle'), body: tr('journey.homeBody', { km: Math.trunc(rules.thresholdKm) }) }
    case 'nearby':
      return { title: tr('journey.nearbyTitle', { km: Math.trunc(rules.thresholdKm) }), body: tr('journey.nearbyBody') }
    case 'traveller':
      return { title: tr('journey.travellerTitle'), body: tr(allowsJamak(rules) ? 'journey.travellerBody' : 'journey.travellerHanafi') }
    case 'settled':
      if (stayLonger) return { title: tr('journey.settledTitle'), body: tr('journey.settledChosen', { max: maxStayDays(rules) }) }
      return { title: tr('journey.settledTitle'), body: tr('journey.settledBody', { n: status.days, max: maxStayDays(rules) }) }
  }
}

/**
 * A new trip inside the same country (Makkah to Taif): the stay count starts again when you are the travel distance
 * from where this stay began AND the travel distance from home. Home itself never changes.
 */
export function startsNewStay(home: Coordinates | null | undefined, stayFrom: Coordinates | null | undefined, current: Coordinates, rules: MusafirRules): boolean {
  if (!home || !stayFrom) return false
  return distanceKm(home, current) >= rules.thresholdKm && distanceKm(stayFrom, current) >= rules.thresholdKm
}

/** One prayer's line in the traveller's plan, so nobody has to work out from a sentence which prayers are shortened and which are joined. */
export interface PlanRow { prayer: 'fajr' | 'dhuhr' | 'asr' | 'maghrib' | 'isha'; name: string; rakaat: string; change: string; join: string }

/** Subuh and Maghrib keep their rakaat; Zohor, Asar and Isyak go from 4 to 2. Zohor joins Asar, Maghrib joins Isyak (not Hanafi). */
export function musafirPlan(rules: MusafirRules, naming: NamingStyle): PlanRow[] {
  // Right-to-left names would scramble an English sentence, so use International there.
  const n = NAMES[isRightToLeft(naming) ? 'arabic' : naming]
  const j = allowsJamak(rules)
  const join = (other: string) => (j ? tr('journey.canJoin', { name: other }) : tr('journey.notJoined'))
  const short = tr('journey.shortened')
  const same = tr('journey.noChange')
  const rakaat = (k: number) => tr('journey.rakaat', { n: k })
  return [
    { prayer: 'fajr', name: n.fajr, rakaat: rakaat(2), change: same, join: j ? tr('journey.neverJoinedShort') : tr('journey.notJoined') },
    { prayer: 'dhuhr', name: n.dhuhr, rakaat: rakaat(2), change: short, join: join(n.asr) },
    { prayer: 'asr', name: n.asr, rakaat: rakaat(2), change: short, join: join(n.dhuhr) },
    { prayer: 'maghrib', name: n.maghrib, rakaat: rakaat(3), change: same, join: join(n.isha) },
    { prayer: 'isha', name: n.isha, rakaat: rakaat(2), change: short, join: join(n.maghrib) },
  ]
}

/** Plain words on how the chosen travel distance decides the result, so switching 81 km and 89 km visibly does something. */
export function musafirDistanceCheck(status: MusafirStatus, rules: MusafirRules): { counts: boolean; text: string } | null {
  const limit = Math.trunc(rules.thresholdKm)
  if (status.kind === 'home') return null
  const km = Math.round(status.distanceKm).toLocaleString(appLocale())
  // Round down when short of the limit, so 80.6 km never reads "81 km, less than 81 km".
  const shortKm = Math.floor(status.distanceKm).toLocaleString(appLocale())
  if (status.kind === 'nearby') return { counts: false, text: tr('journey.notTravel', { km: shortKm, limit }) }
  return { counts: true, text: tr('journey.isTravel', { km, limit }) }
}

/** The last day the concession can hold: the day after the last full day, when you may be leaving. */
export function musafirLastDay(arrivedAt: number, rules: MusafirRules): Date {
  const d = new Date(arrivedAt)
  return new Date(d.getFullYear(), d.getMonth(), d.getDate() + maxStayDays(rules) + 1)
}

/** "Arrival day in X", "Day 2 of 3 in X" or "Leaving day in X". */
export function musafirDayLine(daysHere: number, rules: MusafirRules, place: string): string {
  const max = maxStayDays(rules)
  if (daysHere <= 0) return tr('journey.arrivalDayIn', { place })
  if (daysHere > max) return tr('journey.leavingDayIn', { place })
  return tr('journey.dayOfIn', { n: daysHere, max, place })
}

// ---------- Joining two prayers (jamak): fewer alerts ----------

export type JoinChoice = 'none' | 'early' | 'later'
export const JOIN_CHOICES: readonly JoinChoice[] = ['none', 'early', 'later']

/**
 * What a joined pair does to the alerts, once the traveller has chosen (the caller only asks while the concession holds
 * and the school is not Hanafi).
 * Early: one "joined early" alert at the first prayer (Zohor, Maghrib), none at the second.
 * Later: a "make your niat to delay" alert at the first prayer, then the "pray both now" alert at the second.
 * Friday Zohor and Maghrib in Ramadan (breaking the fast) keep their own alert. The "time is running out" reminder is
 * not part of this, so a prayer is not missed by mistake.
 */
export type JoinKind = 'early' | 'niat' | 'drop' | 'later'
export function joinPlan(prayer: string, choice: JoinChoice, friday: boolean, ramadan: boolean): JoinKind | null {
  if (choice === 'none') return null
  if (prayer !== 'dhuhr' && prayer !== 'asr' && prayer !== 'maghrib' && prayer !== 'isha') return null
  if (prayer === 'dhuhr' && friday) return null
  if ((prayer === 'maghrib' || prayer === 'isha') && ramadan) return null
  const first = prayer === 'dhuhr' || prayer === 'maghrib'
  if (first) return choice === 'early' ? 'early' : 'niat'
  return choice === 'early' ? 'drop' : 'later'
}
