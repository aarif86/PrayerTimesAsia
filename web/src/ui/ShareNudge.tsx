import { useEffect, useState } from 'preact/hooks'
import { X } from 'lucide-preact'
import { tr, type AppWordKey } from '../core/appWords'
import { rugAt, rugOrder, rugProgress, THREADS_PER_RUG, type RugInfo } from '../core/rugs'
import { afterShown, dueNudge, finished, isReminder, MAX_SHOWS, newMilestones, newNudge, QUIET_BEFORE_PRAYER_MS, quietNudge, DAY_MILESTONES, type ShareNudge } from '../core/shareNudge'
import { store } from '../services/store'
import { ALL_RUGS, pictureOf, Rug } from './Rugs'
import { rugShareCard, sharePicture, type RugCardInput } from './shareCard'

const DAY = 86_400_000

/** Notice the happy moments: a rug finished, a Ramadan rug earned, 30 or 100 days. Earlier ones are set aside quietly, so nothing old is ever offered. */
export function detectShareMoments(now: number): void {
  if (store.demo || store.isSeasonPreview) return
  const p = store.prefs
  const finishedRugs = rugProgress(store.rugThreads(now)).finished
  const streak = store.streak(now)
  const nudges: Record<string, ShareNudge> = { ...p.shareNudges }
  let changed = false
  if (!p.shareBaselined) {
    for (let n = 1; n <= finishedRugs; n++) nudges[`rug:${n}`] = quietNudge(`rug:${n}`, 'rug', now)
    for (const d of DAY_MILESTONES) if (streak >= d) nudges[`days:${d}`] = quietNudge(`days:${d}`, 'days', now)
    for (const y of Object.keys(p.ramadanEarned)) nudges[`ramadan:${y}`] = quietNudge(`ramadan:${y}`, 'ramadan', now)
    store.update((x) => { x.shareNudges = nudges; x.shareBaselined = true })
    return
  }
  const order = rugOrder(ALL_RUGS, store.rugCountry)
  let rugMoment = false
  for (let n = 1; n <= finishedRugs; n++) {
    const id = `rug:${n}`
    if (nudges[id]) continue
    changed = true
    // Only the latest finished rug is offered, any older one is set aside.
    nudges[id] = n === finishedRugs ? newNudge(id, 'rug', now, { rugId: rugAt(order, n - 1)?.id ?? null }) : quietNudge(id, 'rug', now)
    if (n === finishedRugs) rugMoment = true
  }
  for (const [year, rugId] of Object.entries(p.ramadanEarned)) {
    const id = `ramadan:${year}`
    if (!nudges[id]) { nudges[id] = newNudge(id, 'ramadan', now, { rugId }); changed = true }
  }
  const recentRug = rugMoment || Object.values(nudges).some((n) => n.kind === 'rug' && now - n.created < 3 * DAY && !n.done)
  for (const d of newMilestones(streak, (id) => !!nudges[id])) {
    const id = `days:${d}`
    // A rug finishing and a milestone usually land together: one happy card is enough.
    nudges[id] = recentRug ? quietNudge(id, 'days', now) : newNudge(id, 'days', now, { days: d, rugId: rugAt(order, rugProgress(store.rugThreads(now)).finished)?.id ?? null })
    changed = true
  }
  if (changed) store.update((x) => { x.shareNudges = nudges })
}

const BUTTON_KEYS: Record<ShareNudge['kind'], AppWordKey> = { rug: 'share.button', ramadan: 'share.button', days: 'share.buttonDays' }

const rugById = (id: string | null): RugInfo | undefined => ALL_RUGS.find((r) => r.id === id)

/** Share one card. Where the phone cannot share a picture it saves it and copies the words, so nothing is lost. */
export async function shareMoment(input: RugCardInput): Promise<'shared' | 'saved' | 'cancelled'> {
  const canvas = await rugShareCard(input)
  const key = input.kind === 'rug' ? 'share.postRug' : input.kind === 'ramadan' ? 'share.postRamadan' : 'share.postDays'
  const text = tr(key as AppWordKey, { n: input.days ?? 0 })
  const result = await sharePicture(canvas, 'prayer-times-asia-rug', text)
  if (result === 'saved') { try { await navigator.clipboard?.writeText(text) } catch { /* the picture is saved either way */ } }
  return result
}

export function inputFor(n: ShareNudge): RugCardInput | null {
  const rug = rugById(n.rugId)
  if (!rug) return null
  return { kind: n.kind, rugUrl: pictureOf(rug), rugName: rug.name, days: n.days ?? undefined, year: n.kind === 'ramadan' ? n.id.split(':')[1] : undefined, threads: THREADS_PER_RUG }
}

/**
 * The card on the Prayer screen while the moment is fresh: first ask right away, then a soft reminder
 * a day later and another three days after that, then it stops. Never close to the next prayer, never
 * two cards within 20 hours, and the switch in Settings turns it all off.
 */
export function ShareNudgeCard({ now, offset, nextAt }: { now: number; offset: number; nextAt: number | null }) {
  const [activeId, setActiveId] = useState<string | null>(null)
  const [note, setNote] = useState('')
  const p = store.prefs
  const quiet = offset !== 0 || (nextAt != null && nextAt - now < QUIET_BEFORE_PRAYER_MS)
  useEffect(() => { detectShareMoments(now) })
  const due = !activeId && !quiet ? dueNudge(p.shareNudges, now, p.shareLastPromptAt, p.shareSuggestions) : null
  useEffect(() => {
    if (!due || !inputFor(due)) return
    store.update((x) => { x.shareNudges[due.id] = afterShown(due, now); x.shareLastPromptAt = now })
    setActiveId(due.id)
  }, [due?.id])
  const n = activeId ? p.shareNudges[activeId] : null
  const input = n ? inputFor(n) : null
  if (!n || !input || quiet || !p.shareSuggestions) return null
  const rug = rugById(n.rugId)!
  const kind = n.kind === 'rug' ? 'rug' : n.kind === 'ramadan' ? 'ramadan' : 'days'
  const reminder = isReminder(n)
  const title = tr(`share.${kind}Title` as AppWordKey, { n: n.days ?? 0 })
  const body = tr(`share.${kind}${reminder ? 'Remind' : 'Body'}` as AppWordKey, { n: n.days ?? 0 })
  const buttonKey = BUTTON_KEYS[n.kind]
  const close = () => setActiveId(null)
  /** Not now ends this moment for good. Remind me later keeps the soft reminders coming. */
  const stop = () => { store.update((x) => { x.shareNudges[n.id] = finished(x.shareNudges[n.id] ?? n) }); close() }
  const share = async () => {
    const r = await shareMoment(input)
    if (r === 'cancelled') return
    store.update((x) => { x.shareNudges[n.id] = finished(x.shareNudges[n.id] ?? n) })
    if (r === 'saved') setNote(tr('share.saved')); else close()
  }
  return (
    <div class="share-nudge glass card" role="region" aria-label={title}>
      <Rug rug={rug} width={54} />
      <div class="share-nudge-text">
        <b>{title}</b>
        <span class="caption secondary">{note || body}</span>
        {!note && (
          <div class="share-nudge-actions">
            <button class="primary-btn" onClick={() => void share()}>{tr(buttonKey)}</button>
            {n.shown < MAX_SHOWS && <button class="ghost-btn" onClick={close}>{tr('share.remindLater')}</button>}
            <button class="ghost-btn" onClick={stop}>{tr('common.notNow')}</button>
          </div>
        )}
      </div>
      <button class="x" aria-label={tr('common.notNow')} onClick={close}><X size={15} strokeWidth={3} /></button>
    </div>
  )
}
