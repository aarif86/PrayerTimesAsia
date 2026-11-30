import { useState } from 'preact/hooks'
import { X } from 'lucide-preact'
import { buildRugs, rugAt, rugOrder, rugProgress, THREADS_PER_RUG, type RugInfo } from '../core/rugs'
import { tr, trWith } from '../core/appWords'

const LISTS = Object.values(import.meta.glob('../assets/rugs/*/rugs.json', { eager: true, import: 'default' })) as Parameters<typeof buildRugs>[0]
const PICTURES = import.meta.glob('../assets/rugs/*/*.webp', { eager: true, import: 'default', query: '?url' }) as Record<string, string>
const ALL = buildRugs(LISTS).filter((r) => PICTURES[`../assets/rugs/${r.id}.webp`])

const pictureOf = (r: RugInfo) => PICTURES[`../assets/rugs/${r.id}.webp`]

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
export function RugCollection({ threads, country }: { threads: number; country: string | null }) {
  const [open, setOpen] = useState<RugInfo | null>(null)
  const order = rugOrder(ALL, country)
  const { finished, woven, fraction } = rugProgress(threads)
  const current = rugAt(order, finished)
  if (!current) return null
  const done = order.slice(0, Math.min(finished, order.length))
  const next = order.length > 1 ? order.filter((r) => !done.includes(r) && r !== current).slice(0, 4) : []
  const pct = Math.round(fraction * 100)
  return (
    <>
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
        {finished === 0 && <p class="caption secondary">{tr('rug.firstOne')}</p>}
        <div class="rug-shelf">
          {done.map((r) => (
            <button class="rug-item" aria-label={r.name} onClick={() => setOpen(r)}><Rug rug={r} /><span class="caption">{r.name}</span></button>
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
        </div>
      )}
    </>
  )
}
