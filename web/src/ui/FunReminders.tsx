import { Check } from 'lucide-preact'
import { alertLine, type AlertPrayer } from '../core/alertLines'
import { FUN_MODES, funLine, type FunMode } from '../core/funLines'
import { OBLIGATORY } from '../core/prayer'
import { tr } from '../core/appWords'
import { store, useNow, useStore } from '../services/store'

/** The name of each fun reminder style, as Settings and Alerts show it. */
export const funLabel = (m: FunMode) => {
  if (m === 'surprise') return tr('settings.funSurprise')
  if (m === 'plain') return tr('settings.funPlain')
  if (m === 'rhyme') return tr('settings.funRhyme')
  if (m === 'bulletin') return tr('settings.funBulletin')
  if (m === 'sun') return tr('settings.funSun')
  return m === 'barakah' ? tr('settings.funBarakah') : tr('settings.funArabic')
}

/** The words a prayer alert would carry for the next of the five still to come today (else Asar), built the same way the real alert builds them (services/notifications.ts). */
function sampleLines(now: number) {
  const day = store.day(now)
  if (!day) return null
  const prayer = (OBLIGATORY.find((x) => day.times[x] > now) ?? 'asr') as AlertPrayer
  const time = day.times[prayer]
  const name = store.name(prayer, time)
  const friday = store.isFriday(time)
  const ramadan = store.isRamadanConfirmed(time)
  const hijriDay = store.hijriOf(time).day
  const plain = alertLine(store.appLang, prayer, friday, day.year, day.month, day.day, name)
  // What the alert says with a style, in the app's language (other languages keep the plain lines).
  const real = (m: FunMode) => funLine(m, store.appLang, prayer, friday, ramadan, hijriDay, day.year, day.month, day.day, name) ?? plain
  // The sample under each theme is its English line, so every style can be read (the footer says why).
  const theme = (m: FunMode) => funLine(m, 'en', prayer, friday, ramadan, hijriDay, day.year, day.month, day.day, name) ?? plain
  return { name, plain, real, theme }
}

/**
 * The fun reminders page: what it changes, the next alert as it will look, and each style
 * with one real line under its name. In Alerts and alarms, under Reminders, and in Settings.
 */
export function FunRemindersPage() {
  const p = useStore().prefs
  const now = useNow(60_000)
  const lines = sampleLines(now)
  const sample = (m: FunMode): string | null => {
    if (m === 'surprise') return tr('settings.funSurpriseSample')
    if (!lines) return null
    return m === 'plain' ? lines.plain : lines.theme(m)
  }
  return (
    <>
      <p class="fun-lead">{tr('settings.funLead')}</p>
      {lines && (
        <section>
          <h2 class="group-title">{tr('settings.funNext')}</h2>
          <div class="fun-banner">
            <img src="icons/icon-192.png" alt="" class="fun-banner-icon" />
            <span class="fun-banner-text"><b>{lines.name}</b><span>{lines.real(p.funReminders)}</span></span>
          </div>
        </section>
      )}
      <section>
        <h2 class="group-title">{tr('settings.funReminders')}</h2>
        <div class="group">
          {FUN_MODES.map((m) => {
            const line = sample(m)
            const on = p.funReminders === m
            return (
              <button class="item choice fun-choice" aria-pressed={on} onClick={() => store.update((x) => { x.funReminders = m })}>
                <span class="label">{funLabel(m)}{line && <span class="sub">{line}</span>}</span>
                <Check size={18} class="choice-tick" style={{ opacity: on ? 1 : 0 }} />
              </button>
            )
          })}
        </div>
        <p class="group-foot">{tr('settings.funFoot')}</p>
      </section>
    </>
  )
}
