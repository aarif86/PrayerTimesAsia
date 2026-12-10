import { tr } from '../core/appWords'
import { niatDelay, niatPrayers, pairOf, type NiatPair, type NiatWhen } from '../core/niat'
import { store, useStore } from '../services/store'
import { Sheet } from './common'

/** The niat for a joined pair, for a traveller who chose Join early or Join later. Words only, no audio. */
export function NiatCard({ pair, when }: { pair: NiatPair; when: NiatWhen }) {
  const s = useStore()
  const [a, b] = niatPrayers(pair, when)
  const names = { first: s.name(a.prayer), second: s.name(b.prayer) }
  const delay = niatDelay(pair)
  const line = (n: ReturnType<typeof niatPrayers>[0], label: string) => (
    <div style={{ marginTop: '12px' }}>
      <div class="caption" style={{ fontWeight: 600 }}>{label}</div>
      <div dir="rtl" lang="ar" style={{ fontSize: '22px', lineHeight: 1.7, marginTop: '4px' }}>{n.arabic}</div>
      <div class="subhead" style={{ marginTop: '2px' }}>{n.rumi}</div>
      <div class="caption" style={{ opacity: 0.75, marginTop: '2px' }}>{tr('niat.meaning', { prayer: s.name(n.prayer), rakaat: n.rakaat, when: when === 'early' ? tr('niat.whenEarly') : tr('niat.whenLater') })}</div>
    </div>
  )
  return (
    <div class="glass card" style={{ marginTop: '12px' }}>
      {when === 'later' && (
        <div style={{ marginBottom: '8px' }}>
          <div class="caps" style={{ opacity: 0.7 }}>{tr('niat.delayTitle')}</div>
          <div class="caption" style={{ opacity: 0.8, margin: '4px 0' }}>{tr('niat.delayHint', names)}</div>
          <div dir="rtl" lang="ar" style={{ fontSize: '22px', lineHeight: 1.7 }}>{delay.arabic}</div>
          <div class="subhead">{delay.rumi}</div>
          <div class="caption" style={{ opacity: 0.75 }}>{tr('niat.delayMeaning', names)}</div>
        </div>
      )}
      <div class="caps" style={{ opacity: 0.7 }}>{tr('niat.prayersTitle')}</div>
      {line(a, tr('niat.first', { name: names.first }))}
      {line(b, tr('niat.second', { name: names.second }))}
      <p class="caption" style={{ opacity: 0.7, marginTop: '12px' }}>{tr('niat.heart')}</p>
    </div>
  )
}

/** True when this traveller has chosen how to join, so the niat can be shown. */
export function niatWhen(): NiatWhen | null {
  const p = store.prefs
  if (!p.musafirEnabled || p.joinChoice === 'none' || store.asrSchool === 'hanafi') return null
  return store.musafirStatus()?.kind === 'traveller' ? p.joinChoice : null
}

/** Shown on a prayer's own sheet (Zohor, Asar, Maghrib, Isyak) when a choice is set. */
export function NiatForPrayer({ prayer }: { prayer: string }) {
  useStore()
  const pair = pairOf(prayer)
  const when = niatWhen()
  if (!pair || !when) return null
  return <NiatCard pair={pair} when={when} />
}

/** "See my niat" from the Joining prayers card. Both pairs, one under the other. */
export function NiatSheet() {
  useStore()
  const when = niatWhen()
  return (
    <Sheet title={tr('niat.title')}>
      {when ? (<><NiatCard pair="zuhr" when={when} /><NiatCard pair="maghrib" when={when} /></>) : <p class="secondary" style={{ padding: '12px 20px' }}>{tr('niat.none')}</p>}
    </Sheet>
  )
}
