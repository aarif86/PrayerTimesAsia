import { useEffect, useState } from 'preact/hooks'
import { CheckCircle2, Lock, X } from 'lucide-preact'
import type { JSX } from 'preact'
import { tint } from './Dials'
import { TimeText } from './common'
import { buildRugs, chooseRugAt, isRugOpen, RAMADAN_EARNING_ENABLED, ramadanRugs, rugAtChosen, rugOrder, rugProgress, surpriseRug, THREADS_PER_RUG, type RamadanRugState, type RugInfo } from '../core/rugs'
import { appLocale, tr } from '../core/appWords'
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

/** What a tapped rug shows in the big viewer. */
interface Viewing { rug: RugInfo; note?: string; share: boolean; canWeave: boolean }

/** My rugs: the rug weaving now, what comes next, the Ramadan rugs as previews, and the collection of finished rugs. */
export function RugCollection({ threads, country, ramadan, earned, chosen, onChoose, onPick, onSettle }: {
  threads: number
  country: string | null
  /** This Ramadan's state, or null outside Ramadan. */
  ramadan: RamadanRugState | null
  /** Ramadan rugs earned, by Hijri year. */
  earned: Record<string, string>
  /** Rugs the person picked to weave, in order. */
  chosen: string[]
  onChoose: (next: string[]) => void
  onPick: (rugId: string) => void
  onSettle: () => void
}) {
  // On the last day of Ramadan the rug is unlocked as the tracker opens.
  useEffect(() => { if (RAMADAN_EARNING_ENABLED && ramadan?.ended) onSettle() }, [ramadan?.ended, ramadan?.counted, ramadan?.pick])
  const [open, setOpen] = useState<Viewing | null>(null)
  const order = rugOrder(ALL_RUGS, country)
  const { finished, woven, fraction } = rugProgress(threads)
  const current = rugAtChosen(finished, order, chosen, ALL_RUGS)
  if (!current) return null
  const done = Array.from({ length: Math.min(finished, 500) }, (_, i) => rugAtChosen(i, order, chosen, ALL_RUGS)).filter((r): r is RugInfo => !!r)
  const doneIds = new Set(done.map((r) => r.id))
  const isOpen = (r: RugInfo) => isRugOpen(r, country, done, order)
  const nextId = chosen.length > finished + 1 ? rugAtChosen(finished + 1, order, chosen, ALL_RUGS)?.id : undefined
  const choose = (id: string) => onChoose(chooseRugAt(id, finished + 1, order, chosen, ALL_RUGS))
  const surprise = () => { const r = surpriseRug(order.filter(isOpen), done, current, (n) => Math.floor(Math.random() * n)); if (r) choose(r.id) }
  const countries = [...new Set(order.map((r) => r.country))]
  const home = (country ?? '').toUpperCase()
  const countryName = (cc: string) => { try { return new Intl.DisplayNames([appLocale()], { type: 'region' }).of(cc) ?? cc } catch { return cc } }
  const pct = Math.round(fraction * 100)
  const specials = ramadanRugs(ALL_RUGS)
  const wonRamadan = Object.entries(earned).sort(([a], [b]) => a.localeCompare(b))
    .map(([year, id]) => ({ year, rug: specials.find((r) => r.id === id) })).filter((x): x is { year: string; rug: RugInfo } => !!x.rug)
  const ownDrawing = tr('rug.ownDrawing')
  return (
    <>
      {RAMADAN_EARNING_ENABLED && ramadan && specials.length > 0 && <RamadanCard state={ramadan} rugs={specials} onPick={onPick} onOpen={(r) => setOpen({ rug: r, share: true, canWeave: false })} />}
      <div class="glass card rug-card">
        <span class="caption secondary rug-kicker">{tr('rug.weavingNow')}</span>
        <div class="rug-now">
          <button class="rug-item rug-big" aria-label={tr('rug.tapToSee')} onClick={() => setOpen({ rug: current, share: true, canWeave: false })}><Rug rug={current} fraction={fraction} width={150} /></button>
          <div class="rug-text">
            <span class="rug-name">{current.name}</span>
            <span class="caption secondary">{tr('rug.threadsOf', { n: woven })}</span>
            <div class="rug-bar" role="progressbar" aria-valuemin={0} aria-valuemax={THREADS_PER_RUG} aria-valuenow={woven} aria-label={tr('rug.progressLabel')}><i style={{ width: `${pct}%` }} /></div>
            <span class="caption secondary">{tr('rug.help')}</span>
            <button class="pill-btn" onClick={() => setOpen({ rug: current, share: true, canWeave: false })}>{tr('rug.previewShare')}</button>
          </div>
        </div>
      </div>
      <div class="glass card rug-next-card">
        <h3>{tr('rug.chooseNext')}</h3>
        <p class="caption secondary">{tr('rug.chooseHelp')}</p>
        <button class="pill-btn" onClick={surprise}>{tr('rug.surprise')}</button>
        {countries.map((cc) => {
          const rugs = order.filter((r) => r.country === cc && !doneIds.has(r.id))
          if (!rugs.length) return null
          return (
            <div class="rug-country">
              <div class="rug-country-head"><b>{countryName(cc)}</b><span class="caption secondary">{cc === home ? tr('rug.homeCountry') : !isOpen(rugs[0]) ? tr('rug.finishToOpen', { country: countryName(home) }) : ''}</span></div>
              <div class="rug-shelf">
                {rugs.map((r) => {
                  const isCurrent = r.id === current.id
                  const openRug = isOpen(r)
                  const status = isCurrent ? tr('rug.weavingNow') : !openRug ? tr('rug.lockedLabel') : r.id === nextId ? tr('rug.nextChosen') : tr('rug.readyToWeave')
                  return (
                    <button class={`rug-item ${r.id === nextId || isCurrent ? 'rug-pick' : ''}`} aria-label={`${r.name}, ${status}`}
                      onClick={() => setOpen({ rug: r, note: openRug ? undefined : tr('rug.lockedNote'), share: false, canWeave: openRug && !isCurrent })}>
                      <Rug rug={r} locked={!openRug} />
                      <span class="caption">{r.name}</span><span class="caption secondary">{status}</span>
                    </button>
                  )
                })}
              </div>
            </div>
          )
        })}
      </div>
      {specials.length > 0 && !(RAMADAN_EARNING_ENABLED && ramadan) && (
        <div class="glass card rug-ramadan">
          <h3>{tr('rug.ramadanPreviewTitle')}</h3>
          <p class="caption secondary">{tr('rug.ramadanPreviewNote')}</p>
          <div class="rug-shelf">
            {specials.map((r) => (
              <button class="rug-item" aria-label={r.name} onClick={() => setOpen({ rug: r, note: ownDrawing, share: false, canWeave: false })}><span class="rug-lockwrap"><Rug rug={r} /><span class="rug-lockbadge" aria-hidden="true"><Lock size={11} /></span></span><span class="caption">{r.name}</span></button>
            ))}
          </div>
          <p class="caption secondary">{ownDrawing}</p>
        </div>
      )}
      <div class="glass card rug-shelf-card">
        <h3>{tr('rug.collection')}</h3>
        {finished === 0 && wonRamadan.length === 0 ? <div class="rug-empty-frame caption secondary">{tr('rug.collectionEmpty')}</div> : (
          <div class="rug-shelf">
            {done.map((r) => (
              <button class="rug-item" aria-label={r.name} onClick={() => setOpen({ rug: r, share: true, canWeave: false })}><Rug rug={r} /><span class="caption">{r.name}</span></button>
            ))}
            {wonRamadan.map(({ year, rug }) => (
              <button class="rug-item" aria-label={`${rug.name}, ${tr('rug.ramadanYear', { year })}`} onClick={() => setOpen({ rug, share: true, canWeave: false })}><Rug rug={rug} /><span class="caption">{rug.name}</span><span class="caption secondary">{tr('rug.ramadanYear', { year })}</span></button>
            ))}
          </div>
        )}
        {finished > 0 && <p class="caption secondary">{tr('rug.finishedCount', { n: finished })}</p>}
        <p class="caption secondary">{tr('rug.privateNote')}</p>
      </div>
      {open && (
        <div class="rug-view" role="dialog" aria-modal="true" aria-label={open.rug.name} onClick={() => setOpen(null)}>
          <button class="round-btn rug-close" aria-label={tr('rug.close')} onClick={() => setOpen(null)}><X size={20} /></button>
          <Rug rug={open.rug} width={Math.min(360, Math.round(window.innerWidth * 0.82))} />
          <b>{open.rug.name}</b>
          {open.note && <p class="caption rug-view-note">{open.note}</p>}
          {open.canWeave && <button class="primary-btn" onClick={(e) => { e.stopPropagation(); choose(open.rug.id); setOpen(null) }}>{tr('rug.weaveNext')}</button>}
          {open.share && <button class="primary-btn" onClick={(e) => { e.stopPropagation(); const year = Object.entries(earned).find(([, id]) => id === open.rug.id)?.[0]
            void shareMoment({ kind: open.rug.ramadan ? 'ramadan' : 'rug', rugUrl: pictureOf(open.rug), rugName: open.rug.name, year, threads: THREADS_PER_RUG }) }}>{tr('share.button')}</button>}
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
