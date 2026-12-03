/**
 * "Share your rug": a happy moment (a rug finished, a Ramadan rug earned, 30 or 100 days) gets one
 * gentle card while it is fresh, then at most two soft reminders. Pure rules only, so the phone apps
 * can mirror them. Nothing here is ever tied to a reward, and no feature waits on a share.
 */

export type ShareMomentKind = 'rug' | 'ramadan' | 'days'

export interface ShareNudge {
  /** "rug:3" (third rug finished), "ramadan:1448", "days:30". Kept for good so a moment is never offered twice. */
  id: string
  kind: ShareMomentKind
  /** The rug to put on the card. */
  rugId: string | null
  /** 30 or 100 for the days cards. */
  days: number | null
  created: number
  /** Times the card has been put in front of the person (the first ask and the reminders). */
  shown: number
  /** Earliest time to show it again. */
  nextAt: number
  /** Shared, or all three asks used up. */
  done: boolean
}

const HOUR = 3_600_000
const DAY = 24 * HOUR

/** The first ask plus two reminders. */
export const MAX_SHOWS = 3
/** Wait after the first ask, then after the second. */
export const REMIND_AFTER_MS = [DAY, 3 * DAY]
/** Never two cards within this time, whatever the moments. */
export const MIN_GAP_MS = 20 * HOUR
/** Streak days that earn a card. */
export const DAY_MILESTONES = [30, 100]
/** Keep the card away from the minutes before the next prayer. */
export const QUIET_BEFORE_PRAYER_MS = 15 * 60_000

const PRIORITY: Record<ShareMomentKind, number> = { rug: 0, ramadan: 1, days: 2 }

export function newNudge(id: string, kind: ShareMomentKind, now: number, extra: { rugId?: string | null; days?: number | null } = {}): ShareNudge {
  return { id, kind, rugId: extra.rugId ?? null, days: extra.days ?? null, created: now, shown: 0, nextAt: now, done: false }
}

/** A moment already in the past (set up when the feature first runs): kept so it is never offered. */
export function quietNudge(id: string, kind: ShareMomentKind, now: number): ShareNudge {
  return { ...newNudge(id, kind, now), done: true }
}

/** The card to show now, or null. Respects the switch in Settings and the gap between cards. */
export function dueNudge(nudges: Record<string, ShareNudge>, now: number, lastPromptAt: number, enabled: boolean): ShareNudge | null {
  if (!enabled || now - lastPromptAt < MIN_GAP_MS) return null
  const due = Object.values(nudges).filter((n) => !n.done && n.shown < MAX_SHOWS && n.nextAt <= now)
  due.sort((a, b) => PRIORITY[a.kind] - PRIORITY[b.kind] || a.created - b.created)
  return due[0] ?? null
}

/** The card was put in front of the person: count it and set the next reminder (or finish). */
export function afterShown(n: ShareNudge, now: number): ShareNudge {
  const shown = n.shown + 1
  return { ...n, shown, nextAt: now + (REMIND_AFTER_MS[shown - 1] ?? DAY), done: shown >= MAX_SHOWS }
}

/** The person shared it, or said no more for this moment. */
export function finished(n: ShareNudge): ShareNudge { return { ...n, done: true } }

/** The reminder lines are softer than the first ask. */
export const isReminder = (n: ShareNudge): boolean => n.shown > 1

/** Streak milestones reached that have no card yet. */
export function newMilestones(streak: number, has: (id: string) => boolean): number[] {
  return DAY_MILESTONES.filter((d) => streak >= d && !has(`days:${d}`))
}
