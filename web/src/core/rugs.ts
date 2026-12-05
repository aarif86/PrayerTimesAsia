/**
 * The prayer rug: every prayer ticked weaves a thread, on time or made up. A rest day
 * (haid, nifas, illness) weaves a soft gold thread for each of the five. A missed prayer never
 * unweaves anything. 150 threads finish one rug, about 30 full days. Finished rugs go to a
 * private collection kept on the device. Pure functions only, so the phone apps can mirror them.
 */

export const THREADS_PER_RUG = 150
export const THREADS_PER_DAY = 5

export interface RugInfo { id: string; country: string; file: string; name: string; note: string; /** Ramadan editions are never part of the everyday order. */ ramadan?: boolean }

/** Countries with rugs ready, then the order the rest follow. Countries not listed come after, A to Z. */
export const COUNTRY_ORDER = ['SG', 'MY', 'ID', 'BN']

interface RugList { country: string; ramadan?: boolean; rugs: { file: string; name: string; note?: string }[] }

/** Turn the dropped-in rug lists into one flat list. `urls` maps "cc/file" to the picture's address. */
export function buildRugs(lists: RugList[]): RugInfo[] {
  return lists.flatMap((l) => l.rugs.map((r) => ({ id: `${l.country.toLowerCase()}/${r.file}`, country: l.country.toUpperCase(), file: r.file, name: r.name, note: r.note ?? '', ...(l.ramadan ? { ramadan: true } : {}) })))
}

/** The order rugs are woven in: the user's country first, then the rest by COUNTRY_ORDER. Stable, never reshuffled. */
export function rugOrder(all: RugInfo[], country: string | null | undefined): RugInfo[] {
  const cc = (country ?? '').toUpperCase()
  all = all.filter((r) => !r.ramadan)
  const rank = (c: string) => (c === cc ? -1 : COUNTRY_ORDER.includes(c) ? COUNTRY_ORDER.indexOf(c) : 100)
  const countries = [...new Set(all.map((r) => r.country))].sort((a, b) => rank(a) - rank(b) || a.localeCompare(b))
  return countries.flatMap((c) => all.filter((r) => r.country === c))
}

/** Threads one day weaves. Rest days weave all five. */
export function dayThreads(prayed: number, excused: boolean): number {
  return excused ? THREADS_PER_DAY : Math.min(THREADS_PER_DAY, Math.max(0, prayed))
}

export interface RugProgress {
  /** Rugs finished so far, which are in the collection. */
  finished: number
  /** Threads woven into the rug in progress, 0 to 149. */
  woven: number
  /** 0 to 1. */
  fraction: number
}

export function rugProgress(totalThreads: number): RugProgress {
  const t = Math.max(0, Math.floor(totalThreads))
  const woven = t % THREADS_PER_RUG
  return { finished: Math.floor(t / THREADS_PER_RUG), woven, fraction: woven / THREADS_PER_RUG }
}

/** Which rug sits at a position in the order. After the last one the collection starts over, so it never runs dry. */
export function rugAt(order: RugInfo[], index: number): RugInfo | null {
  return order.length ? order[index % order.length] : null
}

// MARK: Ramadan editions
//
// Ramadan rugs are not woven thread by thread. A user picks one to work toward, and it is
// unlocked only on the last day of Ramadan, like an achievement. A day counts when all five
// prayers are ticked (on time or made up) or it is a rest day (haid, nifas). Nothing here
// ever shames a miss: a user who falls short simply sees no new rug.

/** Days of Ramadan that must count to earn the rug (of 29 or 30). One easy number to change. */
export const RAMADAN_REQUIRED_DAYS = 20

/** From this Ramadan night on, the pick is locked in, so nobody swaps rugs at the finish line. */
export const RAMADAN_PICK_LOCK_NIGHT = 21

export interface RamadanRugState {
  /** Hijri year as text, the key for picks and earned rugs ("1448"). */
  year: string
  /** Days of this Ramadan that count so far. */
  counted: number
  /** Days needed. */
  required: number
  /** Day keys of this Ramadan. */
  days: string[]
  /** The last day of Ramadan, when the rug unlocks. */
  lastDay: string
  /** Today is the last day or later, so it can be settled. */
  ended: boolean
  /** The pick may still be changed. */
  canPick: boolean
  /** Rug id picked for this year, or null. */
  pick: string | null
  /** Rug id earned this year, or null. */
  earned: string | null
}

/** Does a day count toward the Ramadan rug. Rest days always count. */
export function ramadanDayCounts(prayed: number, excused: boolean): boolean {
  return excused || prayed >= THREADS_PER_DAY
}

export function countRamadanDays(days: string[], today: string, dayInfo: (key: string) => { prayed: number; excused: boolean }): number {
  return days.filter((k) => k <= today && (() => { const d = dayInfo(k); return ramadanDayCounts(d.prayed, d.excused) })()).length
}

/** Rug to grant when Ramadan ends: the pick, if it was made and enough days counted. Never grants twice. */
export function ramadanGrant(s: Pick<RamadanRugState, 'ended' | 'counted' | 'required' | 'pick' | 'earned'>): string | null {
  return s.ended && !s.earned && s.pick && s.counted >= s.required ? s.pick : null
}

/** Ramadan rugs, in the order they were dropped in. */
export function ramadanRugs(all: RugInfo[]): RugInfo[] { return all.filter((r) => r.ramadan) }

/**
 * Is the Ramadan pick locked. It locks from the 21st night (the evening of the 20th) and stays locked
 * to the end, including the last day, when the night is no longer given. Locked after Ramadan, open in Syaaban.
 */
export function ramadanPickLocked(phase: 'none' | 'syaaban' | 'ramadan' | 'raya' | 'syawal', ramadanDay: number | null): boolean {
  if (phase === 'syaaban' || phase === 'none') return false
  if (phase === 'ramadan') return (ramadanDay ?? RAMADAN_PICK_LOCK_NIGHT) >= RAMADAN_PICK_LOCK_NIGHT - 1
  return true
}

// MARK: Fair calendar (count starts on install day). Same rules as ios/PrayerTimesAsia/Core/Rugs.swift.

/** Days a person can still tick or fix: today and the 2 before. */
export const EDIT_WINDOW_DAYS = 3

/**
 * Holy-site Ramadan rugs (Makkah, Madinah, Rawdah) can be previewed any time. Earning them is for the Ramadan
 * special only, and stays off until the owner says so.
 */
export const RAMADAN_EARNING_ENABLED = false

export type DayState = 'beforeStart' | 'open' | 'closed' | 'future'

const addToKey = (key: string, days: number): string => {
  const [y, m, d] = key.split('-').map(Number)
  const t = new Date(Date.UTC(y, m - 1, d + days))
  return `${t.getUTCFullYear()}-${String(t.getUTCMonth() + 1).padStart(2, '0')}-${String(t.getUTCDate()).padStart(2, '0')}`
}

/** Where a day sits in the fair calendar. Keys are "yyyy-MM-dd", so text order is date order. */
export function dayState(key: string, today: string, start: string | null | undefined): DayState {
  if (key > today) return 'future'
  if (start && key < start) return 'beforeStart'
  return key >= addToKey(today, -(EDIT_WINDOW_DAYS - 1)) ? 'open' : 'closed'
}

/** The clock's day, but never earlier than a day already seen (at most a day ahead of the clock, so one wrong clock cannot lock days). */
export function effectiveToday(clock: string, lastSeen: string | null | undefined): string {
  if (!lastSeen || lastSeen > addToKey(clock, 1)) return clock
  return lastSeen > clock ? lastSeen : clock
}

/** The latest day seen to keep: never more than a day ahead of the clock. */
export function nextLastSeen(clock: string, lastSeen: string | null | undefined): string {
  if (!lastSeen || lastSeen > addToKey(clock, 1)) return clock
  return lastSeen > clock ? lastSeen : clock
}

/** First day of the count: the first tick already made, or today for a new person. */
export function startDay(existingKeys: string[], today: string): string {
  const first = [...existingKeys].sort()[0]
  return first && first < today ? first : today
}

/** One day's threads after the cap of 5 (only from `from`; earlier days keep what they wove). */
export function cappedThreads(raw: number, day: string, from: string | null | undefined): number {
  return from && day >= from ? Math.min(THREADS_PER_DAY, raw) : raw
}

/** Can a rest day be set on this day: inside the window or from today on. */
export const canSetRest = (state: DayState): boolean => state === 'open'

// MARK: Choosing the next rug

/** The rug at a position: the person's own choice first, then the usual order skipping rugs already chosen. */
export function rugAtChosen(index: number, order: RugInfo[], chosen: string[], all: RugInfo[]): RugInfo | null {
  if (index < chosen.length) { const r = all.find((x) => x.id === chosen[index]); if (r) return r }
  if (!order.length) return null
  if (!chosen.length) return order[index % order.length]
  const used = new Set(chosen.slice(0, index))
  const rest = order.filter((r) => !used.has(r.id))
  const slot = Math.max(0, index - chosen.length)
  return rest.length ? rest[slot % rest.length] : order[index % order.length]
}

/** Home country rugs are open. Finishing one home country rug opens every country. A country with no rugs is all open. */
export function isRugOpen(rug: RugInfo, home: string | null | undefined, finished: RugInfo[], order: RugInfo[]): boolean {
  const cc = (home ?? '').toUpperCase()
  if (!order.some((r) => r.country === cc)) return true
  if (finished.some((r) => r.country === cc)) return true
  return rug.country === cc
}

/** New choices after picking `pick` for position `index`. Earlier positions are frozen as they are now. */
export function chooseRugAt(pick: string, index: number, order: RugInfo[], chosen: string[], all: RugInfo[]): string[] {
  const out: string[] = []
  for (let i = 0; i < index; i++) { const r = rugAtChosen(i, order, chosen, all); if (r) out.push(r.id) }
  out.push(pick)
  return out
}

/** A random open rug that is not finished and not weaving now. Null when nothing is left. */
export function surpriseRug(open: RugInfo[], finished: RugInfo[], current: RugInfo | null, pick: (n: number) => number): RugInfo | null {
  const done = new Set(finished.map((r) => r.id))
  const pool = open.filter((r) => !done.has(r.id) && r.id !== current?.id)
  return pool.length ? pool[Math.min(Math.max(0, pick(pool.length)), pool.length - 1)] : null
}
