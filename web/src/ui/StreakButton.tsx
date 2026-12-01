import { Check } from 'lucide-preact'
import { OBLIGATORY } from '../core/prayer'
import { store } from '../services/store'
import { openSheet } from './common'
import { tr } from '../core/appWords'

/** A round outline (or, in Colour Bands, a rounded square) cut into five arcs, starting at the top and going clockwise. */
const ROUND = (i: number): string => {
  const R = 19, C = 22, gap = 9, seg = 72
  const a = (deg: number) => ((deg - 90) * Math.PI) / 180
  const p = (deg: number) => `${(C + R * Math.cos(a(deg))).toFixed(2)} ${(C + R * Math.sin(a(deg))).toFixed(2)}`
  return `M${p(i * seg + gap / 2)}A${R} ${R} 0 0 1 ${p((i + 1) * seg - gap / 2)}`
}
const SQUARE = 'M22 3H30A11 11 0 0 1 41 14V30A11 11 0 0 1 30 41H14A11 11 0 0 1 3 30V14A11 11 0 0 1 14 3Z'

/**
 * The prayer tracker on the Prayer screen. One arc per prayer ticked today; when all five are done,
 * or the day is a rest day, the ring is whole and the tick lights up. Nothing here counts days or shows a miss.
 */
export function StreakButton({ now }: { now: number }) {
  if (!store.prefs.trackerEnabled) return null
  const key = store.dayKey(now)
  const ticked = new Set(store.prefs.prayedLog[key] ?? [])
  const rest = store.isExcusedKey(key)
  const done = OBLIGATORY.map((p) => rest || ticked.has(p))
  const count = done.filter(Boolean).length
  const all = count === OBLIGATORY.length
  const square = store.prefs.todayStyle === 'bands'
  const state = store.trackerPaused ? tr('today.trackerPaused').replace(/^,\s*/, '') : rest ? tr('today.trackerExcused').replace(/^,\s*/, '') : `${count}/${OBLIGATORY.length}`
  return (
    <button class={`round-btn streak-btn${all ? ' done' : ''}`} onClick={() => openSheet({ kind: 'tracker' })}
      aria-label={`${tr('settings.trackerOn')}, ${state}, ${tr('menu.streak')} ${tr('menu.days', { n: store.streak(now) })}`}>
      <svg class="ring" viewBox="0 0 44 44" aria-hidden="true">
        {OBLIGATORY.map((_, i) => (
          <path d={square ? SQUARE : ROUND(i)} pathLength={square ? 100 : undefined}
            stroke-dasharray={square ? '14 86' : undefined} stroke-dashoffset={square ? -(i * 20 + 3) : undefined}
            class={done[i] ? 'on' : 'off'} fill="none" stroke-width="3" stroke-linecap="round" />
        ))}
      </svg>
      <Check size={18} strokeWidth={2.6} class="tick" />
    </button>
  )
}
