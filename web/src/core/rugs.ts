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
