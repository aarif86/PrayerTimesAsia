/**
 * One alert, once. The web app arms its alerts with a timer in every open tab
 * and installed window, and a reload forgets what already rang, so without a
 * shared note the same alert (and the azan with it) could sound twice or more.
 * This keeps a small shared note in the browser's own storage: the first tab to
 * claim an alert plays it, every other tab and every reload stays quiet.
 * It never leaves the device.
 */

const KEY = 'pta.firedAlerts'
/** Notes older than this are dropped, so the list never grows. */
const KEEP_MS = 3 * 86_400_000

type Notes = Record<string, { at: number; by: string }>

/** Tells this tab apart from the others. */
const me = Math.random().toString(36).slice(2)

function read(storage: Pick<Storage, 'getItem'>): Notes {
  try {
    const raw = JSON.parse(storage.getItem(KEY) ?? '{}')
    return raw && typeof raw === 'object' ? raw : {}
  } catch { return {} }
}

/**
 * True when this tab should play the alert: nobody else has claimed it yet.
 * Claiming is write, then read back, so two tabs that fire in the same moment
 * cannot both win. Without usable storage (private mode) the tab plays it.
 */
export function claimAlert(id: string, now: number, storage: Pick<Storage, 'getItem' | 'setItem'> | null = safeStorage(), who = me): boolean {
  if (!storage) return true
  try {
    const notes = read(storage)
    if (notes[id]) return notes[id].by === who
    for (const k of Object.keys(notes)) if (now - notes[k].at > KEEP_MS) delete notes[k]
    notes[id] = { at: now, by: who }
    storage.setItem(KEY, JSON.stringify(notes))
    return read(storage)[id]?.by === who
  } catch { return true }
}

/** Has any tab already played this alert? */
export function alreadyFired(id: string, storage: Pick<Storage, 'getItem'> | null = safeStorage()): boolean {
  return !!storage && !!read(storage)[id]
}

function safeStorage(): Storage | null {
  try { return typeof localStorage === 'undefined' ? null : localStorage } catch { return null }
}
