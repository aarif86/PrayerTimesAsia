import type { ComponentChildren, JSX } from 'preact'
import { useEffect, useRef, useState } from 'preact/hooks'
import { ChevronLeft, Info, X } from 'lucide-preact'
import type { Coordinates, PrayerDay } from '../core/engine'
import type { Prayer } from '../core/prayer'
import { NUDGE_PRAYERS } from '../core/nudge'
import { sourceAuthority } from '../core/official'
import type { SourceGrade } from '../core/sources'
import { store } from '../services/store'
import { appLocale, gradeTitle, methodName, tr } from '../core/appWords'
import { timeKindTitle } from '../core/timeKind'

/** A time with its AM/PM set smaller on the same baseline. Never wraps. */
export function TimeText({ ms, size = 28, weight = 600, class: cls, style }: { ms: number; size?: number; weight?: number; class?: string; style?: JSX.CSSProperties }) {
  const p = store.timeParts(ms)
  return (
    <span class={`time ${cls ?? ''}`} style={{ fontSize: `${size}px`, fontWeight: weight, ...style }} aria-label={store.formatted(ms)}>
      <span>{p.time}</span>
      {p.suffix && <span class="sfx" style={{ fontSize: `${size * 0.5}px` }}>{p.suffix}</span>}
    </span>
  )
}

/** "9h 22m", "22m"; in the last 5 minutes a live "4:59", "0:45" (m:ss) so nobody misses the prayer. Malay "9j 22min", Indonesian "9j 22mnt". */
export function short(ms: number): string {
  const s = Math.max(0, Math.ceil(ms / 1000))
  if (s <= 300) return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`
  return units(s)
}

/** The coarse wording ("22m", "45s") for lines that refresh only every 30 seconds (Ramadan). */
export function shortCoarse(ms: number): string {
  const s = Math.max(0, Math.ceil(ms / 1000))
  if (s < 60) return `${s}${tr('common.unitSec')}`
  return units(s)
}

function units(s: number): string {
  const uh = tr('common.unitHour'), um = tr('common.unitMin')
  const minutes = Math.floor((s + 59) / 60)
  const h = Math.floor(minutes / 60), m = minutes % 60
  return h > 0 ? `${h}${uh} ${m}${um}` : `${m}${um}`
}

/** short() for screen readers: "3 hours 8 minutes", read once when focused rather than every second. */
export function spokenShort(ms: number): string {
  const s = Math.max(0, Math.ceil(ms / 1000))
  if (s < 60) return 'less than a minute'
  const minutes = Math.floor((s + 59) / 60)
  const h = Math.floor(minutes / 60), m = minutes % 60
  const hours = h ? `${h} hour${h === 1 ? '' : 's'}` : ''
  const mins = m ? `${m} minute${m === 1 ? '' : 's'}` : ''
  return [hours, mins].filter(Boolean).join(' ')
}

export const GRADE_TINT: Record<SourceGrade, string> = {
  A: 'var(--grade-a)', B: 'var(--grade-b)', C: 'var(--grade-c)', D: 'var(--grade-d)', F: 'var(--accent)',
}

// ---------- Sheets: one at a time, like iOS ----------

export type SheetKind =
  | { kind: 'places'; forHome?: boolean; back?: boolean; forFlight?: boolean } | { kind: 'flight' } | { kind: 'sanad'; day: PrayerDay } | { kind: 'calendar' } | { kind: 'makers'; placement: string }
  | { kind: 'journey' } | { kind: 'niat' } | { kind: 'level' } | { kind: 'ar' } | { kind: 'falak-expert' } | { kind: 'shadow-steps' } | { kind: 'shadow-camera' } | { kind: 'alerts-help' } | { kind: 'credits' } | { kind: 'install' }
  | { kind: 'move-out' } | { kind: 'move-in'; code?: string } | { kind: 'tracker' } | { kind: 'log-prayer'; prayer: Prayer; t: number } | { kind: 'log-catchup' } | { kind: 'tracker-day'; key: string } | { kind: 'sunnah'; prayer: Prayer; t: number } | { kind: 'ramadan' } | { kind: 'wakeup'; prayer?: Prayer | 'friday'; view?: 'check' }
  | { kind: 'guide' } | { kind: 'feedback'; about?: 'kind' | 'idea' | 'time' | 'broke' } | { kind: 'review' } | { kind: 'suggest-room'; near?: Coordinates }
  | { kind: 'kaaba-start' } | { kind: 'kaaba'; id?: string } | { kind: 'kaaba-list' }

let current: SheetKind | null = null
const listeners = new Set<() => void>()
export function openSheet(s: SheetKind) { current = s; listeners.forEach((f) => f()) }
export function closeSheet() { current = null; listeners.forEach((f) => f()) }
/** Ask the Prayer screen to show the day `offset` days from today (from the Hijri calendar). */
const dayListeners = new Set<(offset: number) => void>()
export function showDayOnPrayerScreen(offset: number) { dayListeners.forEach((f) => f(offset)) }
export function useDayRequests(set: (offset: number) => void) {
  useEffect(() => { dayListeners.add(set); return () => { dayListeners.delete(set) } }, [set])
}

export function useSheet(): SheetKind | null {
  const [, set] = useState(0)
  useEffect(() => { const f = () => set((x) => x + 1); listeners.add(f); return () => { listeners.delete(f) } }, [])
  return current
}

/** `label` names the sheet for screen readers when it has no visible title. */
export function Sheet({ title, label, children, full, onDone, back }: { title?: string; label?: string; children: ComponentChildren; full?: boolean; onDone?: () => void; back?: string }) {
  const done = onDone ?? closeSheet
  const box = useRef<HTMLDivElement>(null)
  // Keyboard and screen reader users land in the sheet, and go back where they were when it closes.
  useEffect(() => {
    const before = document.activeElement as HTMLElement | null
    box.current?.focus({ preventScroll: true })
    return () => { if (before?.isConnected) before.focus({ preventScroll: true }) }
  }, [])
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') { done(); return }
      // Keep Tab inside the sheet while it is open.
      if (e.key !== 'Tab' || !box.current) return
      const items = [...box.current.querySelectorAll<HTMLElement>('button, [href], input, select, textarea, [tabindex]:not([tabindex="-1"])')]
        .filter((el) => !el.hasAttribute('disabled') && el.offsetParent !== null)
      if (!items.length) return
      const first = items[0], last = items[items.length - 1]
      if (e.shiftKey && (document.activeElement === first || document.activeElement === box.current)) { e.preventDefault(); last.focus() }
      else if (!e.shiftKey && document.activeElement === last) { e.preventDefault(); first.focus() }
    }
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  }, [done])
  return (
    <div class="sheet-backdrop" onClick={(e) => { if (e.target === e.currentTarget) done() }}>
      <div ref={box} tabIndex={-1} class={`sheet ${full ? 'full' : ''}`} role="dialog" aria-modal="true" aria-label={title || label}>
        {back ? (
          <>
            <div class="sheet-back"><button onClick={done}><ChevronLeft size={24} />{back}</button></div>
            {title && <h1 class="sheet-pagetitle">{title}</h1>}
          </>
        ) : (
          <>
            <div class="grabber" />
            <div class="sheet-head">
              <span style={{ width: '64px' }} />
              {title ? <h2>{title}</h2> : <span />}
              <button class="done" onClick={done}>{tr('common.done')}</button>
            </div>
          </>
        )}
        {children}
      </div>
    </div>
  )
}

// ---------- Controls ----------

export function Switch({ on, onChange, label }: { on: boolean; onChange: (v: boolean) => void; label: string }) {
  return <button class="switch" role="switch" aria-checked={on} aria-label={label} onClick={() => onChange(!on)} />
}

export function ToggleItem({ label, sub, on, onChange }: { label: string; sub?: string; on: boolean; onChange: (v: boolean) => void }) {
  return (
    <div class="item">
      <span class="label">{label}{sub && <span class="sub">{sub}</span>}</span>
      <Switch on={on} onChange={onChange} label={label} />
    </div>
  )
}

export function SelectItem<T extends string>({ label, value, options, onChange, sub }: {
  label: string; value: T; options: { value: T; label: string }[]; onChange: (v: T) => void; sub?: string
}) {
  return (
    <label class="item">
      <span class="label">{label}{sub && <span class="sub">{sub}</span>}</span>
      <select value={value} onChange={(e) => onChange((e.target as HTMLSelectElement).value as T)}>
        {options.map((o) => <option value={o.value}>{o.label}</option>)}
      </select>
    </label>
  )
}

export function Segmented<T extends string | number>({ value, options, onChange }: { value: T; options: { value: T; label: string }[]; onChange: (v: T) => void }) {
  return (
    <div class="segmented" role="group">
      {options.map((o) => <button aria-pressed={o.value === value} onClick={() => onChange(o.value)}>{o.label}</button>)}
    </div>
  )
}

/** "Every time has a source. We show it." The badge by the prayer list. */
export function SourceBadge({ day, compact }: { day: PrayerDay; compact?: boolean }) {
  const grade = day.grade
  const kind = timeKindTitle(store.timeKindOf(day))
  const shortSource = grade === 'A'
    ? `${kind} · ${store.officialSource && day.officialSource ? sourceAuthority(store.officialSource) : store.method.shortName}`
    : grade === 'B' || grade === 'C' ? day.mosqueName ?? kind : `${kind} · ${store.method.shortName}`
  const sourceName = day.officialSource ?? methodName(store.method)
  return (
    <button class={`source-badge ${compact ? 'compact' : 'full'}`} onClick={() => openSheet({ kind: 'sanad', day })}
      aria-label={tr('common.sourceBadge', { grade, name: kind, detail: sourceName })}>
      <span class="grade" style={{ background: GRADE_TINT[grade] }}>{grade}</span>
      <span class="src">{compact ? shortSource : `${kind} · ${sourceName}`}</span>
      {!compact && <span class="spacer" />}
      <Info size={compact ? 12 : 15} style={{ opacity: 0.7, flex: 'none' }} />
    </button>
  )
}

/**
 * The plain source line under the prayer list: "Times from JAKIM, 2026 timetable · Grade A, Official".
 * Where the person has matched their masjid it adds which prayers they moved.
 */
export function sourceLineText(day: PrayerDay): string {
  const kind = store.timeKindOf(day)
  const authority = day.grade === 'A' && store.officialSource && day.officialSource
    ? sourceAuthority(store.officialSource)
    : day.grade === 'B' || day.grade === 'C' ? day.mosqueName ?? store.method.shortName : store.method.shortName
  const base = kind === 'published' ? tr('source.line.published', { authority, year: day.year })
    : kind === 'masjid' ? tr('source.line.masjid', { authority })
    : tr('source.line.worked', { authority: kind === 'calculated' ? store.method.name : authority })
  const missing = missingTableAuthority(day)
  return missing
    ? `${base} · ${tr('source.noTable', { authority: missing })}`
    : day.grade === 'D' ? `${base} · ${tr('source.notChecked')}`
    : `${base} · ${tr('source.gradeWord', { grade: day.grade, name: gradeTitle(day.grade) })}`
}

/**
 * The authority whose published timetable doesn't cover this day yet (not published,
 * or not downloaded), so the day is worked out with its method. Null otherwise.
 */
export function missingTableAuthority(day: PrayerDay): string | null {
  return day.grade === 'D' && store.officialSource ? sourceAuthority(store.officialSource) : null
}

/** "Maghrib +2 min, set by you" for each moved prayer, or an empty list. */
export function nudgeNotes(day: PrayerDay): string[] {
  return NUDGE_PRAYERS.filter((p) => day.nudged?.[p]).map((p) => tr('nudge.line', {
    name: store.name(p), n: `${day.nudged![p]! > 0 ? '+' : '\u2212'}${Math.abs(day.nudged![p]!)}`,
  }))
}

export function SourceLine({ day }: { day: PrayerDay }) {
  const grade = day.grade
  const sourceName = day.officialSource ?? methodName(store.method)
  const kind = timeKindTitle(store.timeKindOf(day))
  const notes = nudgeNotes(day)
  return (
    <button class="source-line" onClick={() => openSheet({ kind: 'sanad', day })}
      aria-label={tr('common.sourceBadge', { grade, name: kind, detail: sourceName })}>
      <span>{sourceLineText(day)}</span>
      {notes.length > 0 && <span class="nudge-note">{notes.join(', ')}</span>}
    </button>
  )
}

export function CloseButton({ onClick, label = tr('common.close') }: { onClick: () => void; label?: string }) {
  return <button class="round-btn" onClick={onClick} aria-label={label}><X size={16} /></button>
}

/** Formats a date in the place's zone. */
export function fmtDate(ms: number, opts: Intl.DateTimeFormatOptions): string {
  return new Intl.DateTimeFormat(appLocale(), { timeZone: store.timeZone, ...opts }).format(new Date(ms)).replace(',', '')
}
