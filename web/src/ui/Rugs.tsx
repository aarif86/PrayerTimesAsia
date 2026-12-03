import { useEffect, useState } from 'preact/hooks'
import { CheckCircle2, X } from 'lucide-preact'
import type { JSX } from 'preact'
import { tint } from './Dials'
import { TimeText } from './common'
import { buildRugs, ramadanRugs, rugAt, rugOrder, rugProgress, THREADS_PER_RUG, type RamadanRugState, type RugInfo } from '../core/rugs'
import { tr, trWith } from '../core/appWords'
import { shareMoment } from './ShareNudge'

const LISTS = Object.values(import.meta.glob('../assets/rugs/*/rugs.json', { eager: true, import: 'default' })) as Parameters<typeof buildRugs>[0]
const PICTURES = import.meta.glob('../assets/rugs/*/*.webp', { eager: true, import: 'default', query: '?url' }) as Record<string, string>
export const ALL_RUGS = buildRugs(LISTS).filter((r) => PICTURES[`../assets/rugs/${r.id}.webp`])

export const pictureOf = (r: RugInfo) => PICTURES[`../assets/rugs/${r.id}.webp`]

/** One rug. `fraction` weaves it from the bottom up: woven part in colour, the rest a quiet grey. Pictures carry no words. */
export function Rug({ rug, fraction = 1, locked = false, width }: { rug: RugInfo; fraction?: number; locked?: boolean; width?: number }) {
  const src = pictureOf(rug)
  const f = Math.max(0, Math.min(1, fraction))
  return (
    <div class={`rug ${locked ? 'locked' : ''}`} style={width ? { width: `${width}px` } : undefined}>
      <img class="rug-base" src={src} alt="" loading="lazy" decoding="async" />
      {!locked && f > 0 && <img class="rug-woven" src={src} alt="" loading="lazy" decoding="async" style={{ clipPath: `inset(${(1 - f) * 100}% 0 0 0)` }} />}
      {!locked && f > 0 && f < 1 && <i class="rug-weft" style={{ bottom: `${f * 100}%` }} />}
    </div>
  )
}

/** The rug in progress, the collection of finished rugs, and the rugs still to come. */
export function RugCollection({ threads, country, ramadan, earned, onPick, onSettle }: {
  threads: number
  country: string | null
  /** This Ramadan's state, or null outside Ramadan. */
  ramadan: RamadanRugState | null
  /** Ramadan rugs earned, by Hijri year. */
  earned: Record<string, string>
  onPick: (rugId: string) => void
  onSettle: () => void
}) {
  // On the last day of Ramadan the rug is unlocked as the tracker opens.
  useEffect(() => { if (ramadan?.ended) onSettle() }, [ramadan?.ended, ramadan?.counted, ramadan?.pick])
  const [open, setOpen] = useState<RugInfo | null>(null)
  const order = rugOrder(ALL_RUGS, country)
  const { finished, woven, fraction } = rugProgress(threads)
  const current = rugAt(order, finished)
  if (!current) return null
  const done = order.slice(0, Math.min(finished, order.length))
  const next = order.length > 1 ? order.filter((r) => !done.includes(r) && r !== current).slice(0, 4) : []
  const pct = Math.round(fraction * 100)
  const specials = ramadanRugs(ALL_RUGS)
  const wonRamadan = Object.entries(earned).sort(([a], [b]) => a.localeCompare(b))
    .map(([year, id]) => ({ year, rug: specials.find((r) => r.id === id) })).filter((x): x is { year: string; rug: RugInfo } => !!x.rug)
  return (
    <>
      {ramadan && specials.length > 0 && <RamadanCard state={ramadan} rugs={specials} onPick={onPick} onOpen={setOpen} />}
      <div class="glass card rug-card">
        <div class="rug-now">
          <Rug rug={current} fraction={fraction} width={104} />
          <div class="rug-text">
            <b>{tr('rug.yours')}</b>
            <span class="rug-name">{current.name}</span>
            <span class="caption secondary">{trWith('rug.woven', { n: <b class="mono">{pct}</b> })}</span>
            <div class="rug-bar" role="progressbar" aria-valuemin={0} aria-valuemax={THREADS_PER_RUG} aria-valuenow={woven} aria-label={tr('rug.progressLabel')}><i style={{ width: `${pct}%` }} /></div>
            <span class="caption secondary">{tr('rug.help')}</span>
          </div>
        </div>
      </div>
      <div class="glass card rug-shelf-card">
        <h3>{tr('rug.collection')}</h3>
        {finished === 0 && wonRamadan.length === 0 && <p class="caption secondary">{tr('rug.firstOne')}</p>}
        <div class="rug-shelf">
          {done.map((r) => (
            <button class="rug-item" aria-label={r.name} onClick={() => setOpen(r)}><Rug rug={r} /><span class="caption">{r.name}</span></button>
          ))}
          {wonRamadan.map(({ year, rug }) => (
            <button class="rug-item" aria-label={`${rug.name}, ${tr('rug.ramadanYear', { year })}`} onClick={() => setOpen(rug)}><Rug rug={rug} /><span class="caption">{rug.name}</span><span class="caption secondary">{tr('rug.ramadanYear', { year })}</span></button>
          ))}
          {next.map((r) => (
            <div class="rug-item" aria-label={tr('rug.locked')}><Rug rug={r} locked /><span class="caption secondary">{tr('rug.locked')}</span></div>
          ))}
        </div>
        {finished > 0 && <p class="caption secondary">{tr('rug.finishedCount', { n: finished })}</p>}
      </div>
      {open && (
        <div class="rug-view" role="dialog" aria-modal="true" aria-label={open.name} onClick={() => setOpen(null)}>
          <button class="round-btn rug-close" aria-label={tr('rug.close')} onClick={() => setOpen(null)}><X size={20} /></button>
          <Rug rug={open} width={Math.min(360, Math.round(window.innerWidth * 0.82))} />
          <b>{open.name}</b>
          <button class="primary-btn" onClick={(e) => { e.stopPropagation(); const year = Object.entries(earned).find(([, id]) => id === open.id)?.[0]
            void shareMoment({ kind: open.ramadan ? 'ramadan' : 'rug', rugUrl: pictureOf(open), rugName: open.name, year, threads: THREADS_PER_RUG }) }}>{tr('share.button')}</button>
        </div>
      )}
    </>
  )
}

/** The Ramadan edition: pick a rug to work toward, see the days that count, and it unlocks on the last day. */
function RamadanCard({ state, rugs, onPick, onOpen }: { state: RamadanRugState; rugs: RugInfo[]; onPick: (id: string) => void; onOpen: (r: RugInfo) => void }) {
  const picked = rugs.find((r) => r.id === state.pick) ?? null
  const earnedRug = rugs.find((r) => r.id === state.earned) ?? null
  const pct = Math.min(100, Math.round((state.counted / state.required) * 100))
  return (
    <div class="glass card rug-ramadan">
      <h3>{tr('rug.ramadanTitle')}</h3>
      {earnedRug ? (
        <div class="rug-now">
          <button class="rug-item" aria-label={earnedRug.name} onClick={() => onOpen(earnedRug)}><Rug rug={earnedRug} width={104} /></button>
          <div class="rug-text"><span class="rug-name">{earnedRug.name}</span><span class="caption secondary">{tr('rug.ramadanEarned')}</span></div>
        </div>
      ) : (
        <>
          <p class="caption secondary">{state.canPick ? tr('rug.ramadanPick') : tr('rug.ramadanLocked')}</p>
          <div class="rug-shelf" role="radiogroup" aria-label={tr('rug.ramadanTitle')}>
            {rugs.map((r) => (
              <button class={`rug-item rug-choice ${r.id === state.pick ? 'on' : ''}`} role="radio" aria-checked={r.id === state.pick} disabled={!state.canPick && r.id !== state.pick}
                aria-label={r.name} onClick={() => onPick(r.id)}>
                <Rug rug={r} />
                <span class="caption">{r.name}</span>
              </button>
            ))}
          </div>
          {picked && (
            <>
              <div class="rug-bar" role="progressbar" aria-valuemin={0} aria-valuemax={state.required} aria-valuenow={Math.min(state.counted, state.required)} aria-label={tr('rug.ramadanProgress', { done: state.counted, n: state.required })}><i style={{ width: `${pct}%` }} /></div>
              <span class="caption secondary">{tr('rug.ramadanProgress', { done: Math.min(state.counted, state.required), n: state.required })}</span>
            </>
          )}
          <p class="caption secondary">{tr('rug.ramadanRule', { n: state.required })}</p>
        </>
      )}
    </div>
  )
}


/**
 * The invitation shown while the tracker is off: the tracker comes first, and a sample rug weaving itself
 * shows the reward for staying consistent. Short on purpose. Nothing here is saved.
 */
export function RugPitch({ country, fajr, fajrAt }: { country: string | null; fajr: string; fajrAt: number | null }) {
  const order = rugOrder(ALL_RUGS, country)
  const [f, setF] = useState(0.06)
  const [ticked, setTicked] = useState(false)
  useEffect(() => {
    const a = setTimeout(() => setTicked(true), 900)
    const b = setTimeout(() => setF(0.62), 1300)
    return () => { clearTimeout(a); clearTimeout(b) }
  }, [])
  const first = order[0]
  if (!first) return null
  return (
    <div class="rug-pitch">
      <div class="rug-pitch-stage rug-sample">
        <Rug rug={first} fraction={f} width={104} />
      </div>
      <div class="rug-pitch-text">
        <p>{tr('rug.pitchTick')}</p>
        {fajrAt != null && (
          <div class="rug-pitch-row" aria-hidden="true" style={{ '--tint': tint('fajr'), '--tint-soft': tint('fajr', 0.16), '--tint-line': tint('fajr', 0.45) } as JSX.CSSProperties}>
            <div class="prayer-row current">
              <span class="bar" />
              <div class="names">
                <div class="name-line">
                  <span class="pname">{fajr}</span>
                  {ticked && <CheckCircle2 size={16} class="check" fill="var(--accent)" color="var(--bg-check, #fff)" />}
                </div>
              </div>
              <TimeText ms={fajrAt} size={20} />
            </div>
          </div>
        )}
        <p>{tr('rug.pitchEarn')}</p>
      </div>
    </div>
  )
}
