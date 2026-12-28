import { useEffect, useRef, useState } from 'preact/hooks'
import { BellRing, ChevronRight, CircleCheck, CircleDot, Palette, Plane, Pointer, Printer } from 'lucide-preact'
import { GUIDE_MORE, GUIDE_STEPS, GUIDE_TOUR, guideWord, type GuideCardId } from '../core/guideWords'
import { type Lang3 } from '../core/ramadanContent'
import { store } from '../services/store'
import { TabFalak, TabJourney, TabMasjid, TabPrayer, TabQibla, TabSettings } from './icons'

/** Real app screens for the little phone, by name (made by scripts/guide-shots.mjs). */
const SHOTS = Object.fromEntries(Object.entries(import.meta.glob('../assets/guide/steps/*.webp', { eager: true, import: 'default' }))
  .map(([path, url]) => [path.split('/').pop()!.replace('.webp', ''), url as string]))

const LANGS: { id: Lang3; label: string }[] = [{ id: 'en', label: 'EN' }, { id: 'ms', label: 'BM' }, { id: 'id', label: 'ID' }]
/** The icon beside each guide on the last page. */
const FEATURE_ICON = {
  prayer: TabPrayer, buttons: CircleDot, looks: Palette, alerts: BellRing, qibla: TabQibla, masjid: TabMasjid,
  travel: TabJourney, falak: TabFalak, print: Printer, yours: TabSettings, tracker: CircleCheck, trips: Plane,
} satisfies Record<GuideCardId, unknown>
type Say = (k: Parameters<typeof guideWord>[1], a?: Record<string, number>) => string

/**
 * The quick guide: a short tour a new user sees once, right after choosing their
 * location. Four cards (prayer times, alerts, Qibla, looks), each a small phone showing
 * the real app with a finger that taps the exact button, then a last page that lists the
 * other guides to open on request. Skip at any time; Settings opens it again.
 */
export function Guide({ onClose }: { onClose: () => void }) {
  const [lang, setLang] = useState<Lang3>(() => store.appLang)
  const [i, setI] = useState(0)
  const [drag, setDrag] = useState(0)
  const start = useRef<{ x: number; y: number; w: number; moved: boolean } | null>(null)
  const [topic, setTopic] = useState<GuideCardId | null>(null)
  const t: Say = (k, a) => guideWord(lang, k, a)
  const pages = GUIDE_TOUR.length + 1
  const last = i === pages - 1
  /** While one guide is open on top, the tour behind it is out of reach of the keyboard and screen readers. */
  const behind = (topic ? { inert: true } : {}) as Record<string, unknown>

  const go = (n: number) => { setI(Math.max(0, Math.min(pages - 1, n))); setDrag(0) }
  const finish = () => { store.update((p) => { p.guideShown = true }); onClose() }

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') { if (topic) setTopic(null); else finish() }
      else if (topic) return
      else if (e.key === 'ArrowRight') go(i + 1)
      else if (e.key === 'ArrowLeft') go(i - 1)
    }
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  }, [i, topic])

  const onDown = (e: PointerEvent) => {
    swiped.current = false
    start.current = { x: e.clientX, y: e.clientY, w: (e.currentTarget as HTMLElement).clientWidth, moved: false }
  }
  const onMove = (e: PointerEvent) => {
    if (!start.current) return
    const dx = e.clientX - start.current.x
    if (Math.abs(dx) < Math.abs(e.clientY - start.current.y)) return
    if (Math.abs(dx) > 8) start.current.moved = true
    // A little resistance past the first and last card.
    setDrag((i === 0 && dx > 0) || (last && dx < 0) ? dx / 3 : dx)
  }
  const onUp = () => {
    if (!start.current) return
    const limit = start.current.w * 0.18
    swiped.current = start.current.moved
    start.current = null
    if (drag < -limit) go(i + 1)
    else if (drag > limit) go(i - 1)
    else setDrag(0)
  }
  /** A swipe should not also count as a tap on the phone. */
  const swiped = useRef(false)

  return (
    <div class="guide" role="dialog" aria-modal="true" aria-label={t('label')}>
      <div class="guide-top" {...behind}>
        <div class="guide-langs" role="group" aria-label="Language">
          {LANGS.map((l) => (
            <button aria-pressed={lang === l.id} onClick={() => setLang(l.id)} lang={l.id}>{l.label}</button>
          ))}
        </div>
        {!last && <button class="guide-skip" onClick={finish}>{t('skip')}</button>}
      </div>

      <div {...behind} aria-hidden={last ? true : undefined} class={`guide-progress ${last ? 'gone' : ''}`} role="img" aria-label={t('of', { n: Math.min(i, GUIDE_TOUR.length - 1) + 1, t: GUIDE_TOUR.length })}>
        <div class="guide-bars">{GUIDE_TOUR.map((_, n) => <i class={n <= i ? 'on' : ''} />)}</div>
        <span>{t('of', { n: Math.min(i, GUIDE_TOUR.length - 1) + 1, t: GUIDE_TOUR.length })}</span>
      </div>

      <div {...behind} class="guide-viewport" onPointerDown={onDown} onPointerMove={onMove} onPointerUp={onUp} onPointerCancel={onUp} onPointerLeave={onUp}>
        <div class={`guide-track ${drag ? 'dragging' : ''}`} style={{ transform: `translateX(calc(${-i * 100}% + ${drag}px))` }}>
          {GUIDE_TOUR.map((id, n) => (
            <section class={`guide-card ${n === i ? 'on' : ''}`} aria-hidden={n !== i} key={id} lang={lang}>
              {n === 0 && <p class="guide-hello">{t('hello')}</p>}
              <h2 class="guide-title">{t(`${id}_title`)}</h2>
              {Math.abs(n - i) <= 1
                ? <PhoneDemo id={id} on={n === i} t={t} swiped={swiped} />
                : <div class="guide-demo" />}
            </section>
          ))}
          <section class={`guide-card guide-more ${last ? 'on' : ''}`} aria-hidden={!last} lang={lang}>
            <h2 class="guide-title">{t('done_title')}</h2>
            <p class="guide-more-body">{t('done_body')}</p>
            <div class="guide-more-list">
              {GUIDE_MORE.map((id) => {
                const Icon = FEATURE_ICON[id]
                return (
                  <button onClick={() => setTopic(id)} tabIndex={last ? 0 : -1}>
                    <Icon size={20} />
                    <span><b>{t(`${id}_title`)}</b><small>{t(`${id}_short`)}</small></span>
                    <ChevronRight size={18} />
                  </button>
                )
              })}
            </div>
          </section>
        </div>
      </div>

      <div {...behind} class="guide-foot">
        <button class="guide-back" onClick={() => go(i - 1)} style={{ visibility: i === 0 ? 'hidden' : 'visible' }}>{t('back')}</button>
        <button class="guide-next" onClick={() => (last ? finish() : go(i + 1))}>{last ? t('start') : t('next')}</button>
      </div>
      {topic && (
        <div class="guide guide-topic" role="dialog" aria-modal="true" aria-label={t(`${topic}_title`)}>
          <div class="guide-top"><span /><button class="guide-skip" ref={(el) => el?.focus()} onClick={() => setTopic(null)}>{t('close')}</button></div>
          <section class="guide-card on guide-topic-card" lang={lang}>
            <h2 class="guide-title">{t(`${topic}_title`)}</h2>
            <PhoneDemo id={topic} on t={t} swiped={swiped} />
          </section>
        </div>
      )}
    </div>
  )
}

const quiet = () => typeof matchMedia === 'function' && matchMedia('(prefers-reduced-motion: reduce)').matches

/**
 * A small phone playing the real app: a gold box lights the button, a finger
 * glides to it and taps, and the next screen shows what the tap does. It plays
 * by itself; tapping the phone moves on a step.
 */
function PhoneDemo({ id, on, t, swiped }: { id: GuideCardId; on: boolean; t: Say; swiped: { current: boolean } }) {
  const steps = GUIDE_STEPS[id]
  const [k, setK] = useState(0)
  const [press, setPress] = useState(false)
  const s = steps[k]

  useEffect(() => { if (!on) { setK(0); setPress(false) } }, [on])
  useEffect(() => {
    if (!on) return
    setPress(false)
    const slow = quiet() ? 1.8 : 1
    const tap = s.tap ? setTimeout(() => setPress(true), 1250 * slow) : 0
    const next = setTimeout(() => setK((k + 1) % steps.length), (s.tap ? 2300 : 2700) * slow)
    return () => { clearTimeout(tap); clearTimeout(next) }
  }, [on, k])

  // The fingertip rests just under the box, so the button itself stays in sight;
  // on the tab bar at the very bottom it rests on the button instead.
  const low = s.y + s.h > 0.9
  const cx = (s.x + s.w / 2) * 100, cy = (low ? s.y + s.h / 2 : s.y + s.h) * 100 + (low ? 0 : 0.6)
  const step = () => { if (swiped.current) { swiped.current = false; return } setK((k + 1) % steps.length) }
  return (
    <div class="guide-demo">
      <button class="guide-phone" onClick={step} aria-label={t('next')} tabIndex={on ? 0 : -1}>
        {steps.map((st, n) => (
          <img src={SHOTS[st.shot]} alt="" draggable={false} class={n === k || (n === 0 && !on) ? 'on' : ''} />
        ))}
        <span class={`guide-spot ${press ? 'press' : ''}`} style={{ left: `${s.x * 100}%`, top: `${s.y * 100}%`, width: `${s.w * 100}%`, height: `${s.h * 100}%` }}><i class="guide-ripple" /></span>
        <span class={`guide-finger ${press ? 'press' : ''}`} style={{ left: `${cx}%`, top: `${cy}%` }}>
          <Pointer size={34} strokeWidth={1.6} fill="#fff" />
        </span>
      </button>
      <p class="guide-say" aria-live="polite" key={`${k}-${s.say}`}>{t(s.say)}</p>
      <div class="guide-steps" role="group" aria-label={t('step', { n: k + 1, t: steps.length })}>
        {steps.map((_, n) => (
          <button class={n === k ? 'on' : n < k ? 'seen' : ''} onClick={() => setK(n)} tabIndex={on ? 0 : -1} aria-label={t('step', { n: n + 1, t: steps.length })}><i /></button>
        ))}
      </div>
    </div>
  )
}
