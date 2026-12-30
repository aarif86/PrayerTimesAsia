import { useState } from 'preact/hooks'
import { Check, ChevronRight, X } from 'lucide-preact'
import { alertLine, type AlertPrayer } from '../core/alertLines'
import { MAX_PET_LENGTH, MAX_PET_NAMES, STYLES, VOICES, cleanPets, cleanPicks, mixOf, reminderLine, type FunMode } from '../core/funLines'
import { OBLIGATORY } from '../core/prayer'
import { tr } from '../core/appWords'
import { store, useNow, useStore } from '../services/store'
import { Switch } from './common'

/** The name of each fun reminder style, as Settings and Alerts show it. */
export const funLabel = (m: FunMode) => {
  if (m === 'surprise') return tr('settings.funSurprise')
  if (m === 'plain') return tr('settings.funPlain')
  if (m === 'rhyme') return tr('settings.funRhyme')
  if (m === 'bulletin') return tr('settings.funBulletin')
  if (m === 'sun') return tr('settings.funSun')
  return m === 'barakah' ? tr('settings.funBarakah') : tr('settings.funArabic')
}

const VOICE_KEYS = {
  classic: 'reminder.voice.classic', gentle: 'reminder.voice.gentle', encouraging: 'reminder.voice.encouraging',
  mindful: 'reminder.voice.mindful', loving: 'reminder.voice.loving', caring: 'reminder.voice.caring',
} as const
const TABS = [['voices', 'reminder.tabVoices'], ['styles', 'reminder.tabStyles']] as const
const ENTER = 'Enter'
const PRESETS = ['Habibi', 'Sayang', 'Dear', 'Mon cœur', 'Canım', 'Priyo', 'Jaan']
const styleLabel = (m: string) => funLabel(m as FunMode)
const pickLabel = (k: string) => ((VOICES as readonly string[]).includes(k) ? tr(VOICE_KEYS[k as (typeof VOICES)[number]]) : styleLabel(k))

/** What the Reminders row says: the one pick, or Mix it up every day. */
export const reminderSummary = (p: { reminderMixOn: boolean; reminderPicks: string[] }) =>
  p.reminderMixOn && cleanPicks(p.reminderPicks, true).length > 1 ? tr('reminder.mix') : pickLabel(cleanPicks(p.reminderPicks, p.reminderMixOn)[0])

/** The notification text for a given mix, built the way the real alert is built. */
function mixSample(now: number, mix: ReturnType<typeof mixOf>, lang = store.appLang) {
  const day = store.day(now)
  if (!day) return null
  const prayer = (OBLIGATORY.find((x) => day.times[x] > now) ?? 'asr') as AlertPrayer
  const time = day.times[prayer]
  const name = store.name(prayer, time)
  const friday = store.isFriday(time)
  const classic = () => alertLine(lang, prayer, friday, day.year, day.month, day.day, name)
  const text = reminderLine(mix, lang, prayer, friday, store.isRamadanConfirmed(time), store.hijriOf(time).day, day.year, day.month, day.day, name, classic)
  return { name, text, prayer, time, day, friday, classic }
}

/** How should we remind you? A live preview, Mix it up every day, voices and styles, and pet names. In Alerts and alarms, under Reminders, and in Settings. */
export function FunRemindersPage() {
  const p = useStore().prefs
  const now = useNow(60_000)
  const [tab, setTab] = useState<'voices' | 'styles'>('voices')
  const [names, setNames] = useState(false)
  const mix = mixOf(p)
  const live = mixSample(now, mix)
  if (names) return <PetNames back={() => setNames(false)} />
  const picks = cleanPicks(p.reminderPicks, p.reminderMixOn)
  const setPicks = (next: string[]) => store.update((x) => { x.reminderPicks = cleanPicks(next, x.reminderMixOn) })
  const toggle = (k: string) => {
    if (!p.reminderMixOn) return setPicks([k])
    if (picks.includes(k)) { if (picks.length > 1) setPicks(picks.filter((x) => x !== k)) } else setPicks([...picks, k])
  }
  const sample = (k: string) => {
    const m = { ...mix, mixOn: false, picks: [k], petOn: false }
    return mixSample(now, m)?.text ?? null
  }
  const list = tab === 'voices' ? VOICES : STYLES
  return (
    <>
      {live && (
        <section>
          <h2 class="group-title">{tr('settings.funNext')}</h2>
          <div class="fun-banner">
            <img src="icons/icon-192.png" alt="" class="fun-banner-icon" />
            <span class="fun-banner-text"><b>{live.name}</b><span>{live.text}</span></span>
          </div>
        </section>
      )}
      <section>
        <div class="group">
          <div class="item">
            <span class="label">{tr('reminder.mix')}<span class="sub">{p.reminderMixOn ? tr('reminder.mixOnSub') : tr('reminder.mixOffSub')}</span></span>
            <Switch on={p.reminderMixOn} onChange={(v) => store.update((x) => { x.reminderMixOn = v; x.reminderPicks = cleanPicks(x.reminderPicks, v) })} label={tr('reminder.mix')} />
          </div>
        </div>
      </section>
      <section>
        <div class="fun-tabs" role="tablist">
          {TABS.map(([t, word]) => (
            <button role="tab" class="fun-tab" aria-selected={tab === t} onClick={() => setTab(t)}>{tr(word)}</button>
          ))}
        </div>
        <div class="group">
          {list.map((k) => {
            const on = picks.includes(k)
            const line = sample(k)
            return (
              <button class="item choice fun-choice" aria-pressed={on} onClick={() => toggle(k)}>
                <span class="label">{pickLabel(k)}{line && <span class="sub">{line}</span>}</span>
                <Check size={18} class="choice-tick" style={{ opacity: on ? 1 : 0 }} />
              </button>
            )
          })}
        </div>
        <p class="group-foot">{tr('settings.funFoot')}</p>
      </section>
      <section>
        <div class="group">
          <div class="item">
            <span class="label">{tr('reminder.pets')}<span class="sub">{p.petNames.length ? p.petNames.join(', ') : tr('reminder.petsSub')}</span></span>
            <Switch on={p.petNamesOn} onChange={(v) => store.update((x) => { x.petNamesOn = v })} label={tr('reminder.pets')} />
          </div>
          <button class="item" onClick={() => setNames(true)}>
            <span class="label">{tr('reminder.choosePets')}</span>
            <ChevronRight size={18} />
          </button>
        </div>
      </section>
    </>
  )
}

/** The names page: a live preview, a list to pick from, your own words in any language, up to 3. */
function PetNames({ back }: { back: () => void }) {
  const p = useStore().prefs
  const now = useNow(60_000)
  const [text, setText] = useState('')
  const pets = cleanPets(p.petNames)
  const full = pets.length >= MAX_PET_NAMES
  const setPets = (next: string[]) => store.update((x) => { x.petNames = cleanPets(next); x.petNamesOn = x.petNames.length ? true : x.petNamesOn })
  const toggle = (n: string) => setPets(pets.some((x) => x.toLowerCase() === n.toLowerCase()) ? pets.filter((x) => x.toLowerCase() !== n.toLowerCase()) : full ? pets : [...pets, n])
  const live = mixSample(now, { ...mixOf(p), petOn: pets.length > 0, pets })
  const custom = pets.filter((n) => !PRESETS.some((x) => x.toLowerCase() === n.toLowerCase()))
  const add = () => { const t = text.trim(); if (t && !full) { setPets([...pets, t]); setText('') } }
  return (
    <>
      <button class="item" onClick={back}><span class="label">{tr('reminder.title')}</span></button>
      {live && (
        <section>
          <h2 class="group-title">{tr('settings.funNext')}</h2>
          <div class="fun-banner">
            <img src="icons/icon-192.png" alt="" class="fun-banner-icon" />
            <span class="fun-banner-text"><b>{live.name}</b><span>{live.text}</span></span>
          </div>
        </section>
      )}
      <section>
        <h2 class="group-title">{tr('reminder.petsPresets')}</h2>
        <div class="fun-chips">
          {PRESETS.map((n) => {
            const on = pets.some((x) => x.toLowerCase() === n.toLowerCase())
            return <button class="fun-chip" aria-pressed={on} disabled={!on && full} onClick={() => toggle(n)}>{n}</button>
          })}
        </div>
      </section>
      <section>
        <h2 class="group-title">{tr('reminder.petsOwn')}</h2>
        <div class="group">
          {custom.map((n) => (
            <div class="item">
              <span class="label" dir="auto">{n}</span>
              <button class="fun-remove" aria-label={`${tr('reminder.petsRemove')} ${n}`} onClick={() => toggle(n)}><X size={16} /> {tr('reminder.petsRemove')}</button>
            </div>
          ))}
          <div class="item">
            <input class="fun-input" dir="auto" maxLength={MAX_PET_LENGTH} value={text} placeholder={tr('reminder.petsPlaceholder')} disabled={full}
              onInput={(e) => setText((e.target as HTMLInputElement).value)} onKeyDown={(e) => { if (e.key === ENTER) add() }} />
            <button class="fun-add" disabled={full || !text.trim()} onClick={add}>{tr('reminder.petsAdd')}</button>
          </div>
        </div>
        <p class="group-foot">{tr('reminder.petsCount', { n: pets.length })} {tr('reminder.petsRotate')} {tr('reminder.petsFoot')}</p>
      </section>
    </>
  )
}
