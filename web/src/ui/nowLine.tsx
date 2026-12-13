import { useEffect, useRef, useState } from 'preact/hooks'
import { tr } from '../core/appWords'
import { store, useNow, useStore, type AppStore } from '../services/store'
import { countdown } from './Today'

/** The words on the next-prayer line, shared by the line itself and its preview in Settings. */
export function nowLineWords(s: AppStore, now: number): { lead: string; text: string; label: string } | null {
  const next = s.next(now)
  const c = countdown(now)
  if (!next || !c.text) return null
  const w = s.window(now)
  // The text already names the prayer after "until"; otherwise lead with the name ("Zohor 19m left to pray", "Zohor in 53m").
  const lead = c.toNext ? (c.label ? '' : s.name(next.prayer, next.time)) : w ? s.name(w.prayer, w.start) : ''
  return { lead, text: c.text, label: lead ? `${lead} ${c.text}` : c.text }
}

/** The calm chip: a small gold dot and one line on a thin glass capsule with a hairline edge. */
export function NowLineChip({ lead, text }: { lead: string; text: string }) {
  return <><span class="now-dot" aria-hidden="true" />{lead && <b>{lead}</b>}<span>{text}</span></>
}

// The keyboard's menu key, or Shift+F10, opens the same menu as touch and hold.
const opensMenu = (e: KeyboardEvent) => e.key === 'ContextMenu' || (e.shiftKey && e.key === 'F10')

/**
 * The next prayer on every tab but Prayer: one quiet line in its own row above the page.
 * Tap to go back to Prayer; touch and hold (or right-click) for Go to Prayer or Hide this line.
 * The first time it shows, a small tip says both.
 */
export function NowPill() {
  const s = useStore()
  const now = useNow(30_000)
  const [menu, setMenu] = useState(false)
  const held = useRef<number | undefined>(undefined)
  const longPressed = useRef(false)
  const tipShown = !s.prefs.nowLineTipSeen
  // One time only: once the tip has been on screen and the person moves on, it never comes back.
  useEffect(() => () => { if (tipShown) store.update((x) => { x.nowLineTipSeen = true }) }, [tipShown])
  if (!s.prefs.showNowPill) return null
  const words = nowLineWords(s, now)
  if (!words) return null
  const goToPrayer = () => {
    setMenu(false)
    store.update((x) => { x.nowLineTipSeen = true })
    s.setTab('today')
    document.getElementById('main')?.scrollTo({ top: 0 })
  }
  const hide = () => { setMenu(false); store.update((x) => { x.nowLineTipSeen = true; x.showNowPill = false }) }
  const startHold = () => { longPressed.current = false; held.current = window.setTimeout(() => { longPressed.current = true; setMenu(true) }, 550) }
  const endHold = () => { window.clearTimeout(held.current) }
  return (
    <div class="now-line">
      <button class="now-pill" aria-label={words.label} aria-haspopup="menu" aria-expanded={menu}
        onClick={() => { if (longPressed.current) { longPressed.current = false; return } goToPrayer() }}
        onContextMenu={(e) => { e.preventDefault(); endHold(); setMenu(true) }}
        onPointerDown={startHold} onPointerUp={endHold} onPointerLeave={endHold} onPointerCancel={endHold}
        onKeyDown={(e) => { if (opensMenu(e)) { e.preventDefault(); setMenu(true) } }}>
        <NowLineChip lead={words.lead} text={words.text} />
      </button>
      {menu && (
        <>
          <div class="now-menu-scrim" onClick={() => setMenu(false)} />
          <div class="now-menu" role="menu">
            <button role="menuitem" onClick={goToPrayer}>{tr('nowLine.goPrayer')}</button>
            <button role="menuitem" onClick={hide}>{tr('nowLine.hide')}</button>
            <p>{tr('nowLine.backIn')}</p>
          </div>
        </>
      )}
      {tipShown && <p class="now-tip">{tr('nowLine.tip')}</p>}
    </div>
  )
}
