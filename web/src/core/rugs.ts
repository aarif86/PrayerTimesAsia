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
