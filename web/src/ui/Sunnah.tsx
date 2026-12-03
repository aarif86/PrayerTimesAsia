import { Check } from 'lucide-preact'
import { type Prayer } from '../core/prayer'
import { SUNNAH, hadithForSunnah, sunnahFor, type SunnahGroup } from '../core/sunnah'
import { tr, type AppWordKey } from '../core/appWords'
import { store, useNow, useStore } from '../services/store'
import { openSheet, Sheet } from './common'

const DESC: Record<string, AppWordKey> = {
  'fajr-before': 'sunnah.fajrBefore', 'dhuhr-before': 'sunnah.dhuhrBefore', 'dhuhr-after': 'sunnah.dhuhrAfter',
  'maghrib-after': 'sunnah.maghribAfter', 'isha-after': 'sunnah.ishaAfter',
}
const chipWord = (g: SunnahGroup) => tr(g.when === 'before' ? 'sunnah.before' : 'sunnah.after', { n: g.rakaat })

/** Only while Show more is open and the setting is on. */
export function sunnahShown(showMore: boolean): boolean {
  return showMore && store.prefs.showSunnah
}

/** The quiet line under a prayer: "Sunnah  Before 2  After 2". Tap for the card. A tick shows once it is prayed. */
export function SunnahLine({ p, t, band }: { p: Prayer; t: number; band?: boolean }) {
  const s = useStore()
  const groups = sunnahFor(p)
  if (!groups.length) return null
  const ticks = s.prefs.trackerEnabled
  return (
    <button class={`sunnah-line ${band ? 'band-sunnah' : ''}`} aria-label={tr('sunnah.aria', { name: s.name(p, t) })}
      onClick={(e) => { e.stopPropagation(); openSheet({ kind: 'sunnah', prayer: p, t }) }}>
      <span class="sn-tag">{tr('sunnah.tag')}</span>
      {groups.map((g) => {
        const done = ticks && s.isSunnahDone(g.id, t)
        return <span class={`sn-chip ${done ? 'done' : ''}`}>{done && <Check size={11} strokeWidth={3.4} />}{chipWord(g)}</span>
      })}
    </button>
  )
}

/** The card: what it is, the count, the hadith, and (tracker on) "I prayed it". */
export function SunnahSheet({ prayer, t }: { prayer: Prayer; t: number }) {
  const s = useStore()
  const now = useNow(60_000)
  const groups = SUNNAH.filter((g) => g.prayer === prayer)
  const h = hadithForSunnah(prayer)
  const lang = s.appLang
  const tickable = s.prefs.trackerEnabled && t <= now
  const ramadan = s.isRamadanKey(s.dayKey(t))
  return (
    <Sheet title={tr('sunnah.title', { name: s.name(prayer, t) })}>
      <p class="secondary sn-optional">{tr('sunnah.optional')}</p>
      <div class="sn-groups">
        {groups.map((g) => {
          const done = s.isSunnahDone(g.id, t)
          return (
            <div class="sn-group">
              <div class="sn-group-head">
                <div>
                  <b>{chipWord(g)}</b>
                  <div class="caption secondary">{tr(DESC[g.id])}</div>
                </div>
                <b class="sn-count">{tr('sunnah.rakaat', { n: g.rakaat })}</b>
              </div>
              {tickable && (done
                ? <button class="sn-undo" onClick={() => s.setSunnah(g.id, t, false)}><Check size={15} strokeWidth={3} /> {tr('sunnah.prayed')} <span class="secondary">{tr('sunnah.takeAway')}</span></button>
                : <button class="primary-btn sn-tick" onClick={() => s.setSunnah(g.id, t, true)}>{tr('sunnah.prayedIt')}</button>)}
            </div>
          )
        })}
      </div>
      {s.prefs.trackerEnabled && <p class="caption secondary sn-weave">{tr('sunnah.weaves')}{ramadan ? ' ' + tr('sunnah.weavesRamadan') : ''}</p>}
      {s.prefs.showHadith && (
        <div class="sn-hadith">
          <div class="hadith-tag">{tr('sunnah.fromProphet')}</div>
          <p class="arabic" dir="rtl" lang="ar">{h.arabic}</p>
          <p class="quote">{'“'}{h.quote[lang]}{'”'}</p>
          {h.plain[lang] && <p class="sn-plain">{h.plain[lang]}</p>}
          <p class="caption secondary">{h.source[lang]}</p>
        </div>
      )}
      <p class="caption secondary sn-note">{tr('sunnah.note')}</p>
    </Sheet>
  )
}
