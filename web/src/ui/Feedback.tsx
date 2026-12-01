import { useState } from 'preact/hooks'
import { Heart, Lightbulb, Clock, Wrench, Mail, Star, ChevronRight, MapPin } from 'lucide-preact'
import { NATIVE_APPS, phonePlatform } from '../core/nativeApps'
import { store, useStore } from '../services/store'
import { closeSheet, openSheet, Sheet, ToggleItem } from './common'
import { VERSION } from './version'
import { tr, trWith, type AppWordKey } from '../core/appWords'
import { deviceLines, deviceText, lastProblem } from '../core/deviceDetails'
import { isDesktopApp } from '../services/desktop'
import { deviceTimeZone } from '../core/tz'

/**
 * "A note to the makers": a short note to Ustaz Aarif and the Nasar Digital team.
 * No sign in and no server. The note is written here, then opens on the site's note page with the words
 * already filled in. Sending it there thanks the person and emails a confirmation.
 */
export const FEEDBACK_EMAIL = 'salam@prayertimes.asia'

export type NoteKind = 'kind' | 'idea' | 'time' | 'broke'

const KINDS: { id: NoteKind; label: AppWordKey; subject: string; icon: typeof Heart; hint: AppWordKey }[] = [
  { id: 'kind', label: 'feedback.kind', subject: 'A kind word', icon: Heart, hint: 'feedback.kindHint' },
  { id: 'idea', label: 'feedback.idea', subject: 'An idea', icon: Lightbulb, hint: 'feedback.ideaHint' },
  { id: 'time', label: 'feedback.time', subject: 'A prayer time looks wrong', icon: Clock, hint: 'feedback.timeHint' },
  { id: 'broke', label: 'feedback.broke', subject: 'Something is not working', icon: Wrench, hint: 'feedback.brokeHint' },
]

/** The note page on the site. It holds the form that thanks the sender and emails a confirmation. */
export const NOTE_PAGE = 'https://prayertimes.asia/note.html'

/** The note page with the form already filled in. Exported for tests. */
export function noteUrl(about: string, note: string, place = '', fields: Record<string, string> = {}): string {
  const q = new URLSearchParams({ note_is_about: about, note_to_the_makers: note })
  for (const [k, v] of Object.entries(fields)) q.set(k, v)
  if (place) q.set('note_masjid_or_place', place)
  return `${NOTE_PAGE}?${q.toString()}`
}

/** The note kinds become the form's "What is this about" choices. Exported for tests. */
export function noteLink(kind: NoteKind, text: string, details: string | null, mayShare: boolean, fields: Record<string, string> = {}, reply = false): string {
  const k = KINDS.find((x) => x.id === kind) ?? KINDS[0]
  const lines = [text.trim() || '(no words)']
  if (kind === 'kind') lines.push(mayShare ? 'You may share these words on the website, without my name.' : 'Please keep these words private.')
  lines.push(reply ? 'Please reply to me.' : 'No reply needed.')
  if (details) lines.push('', details)
  return noteUrl(k.subject, lines.join('\n').trim(), '', { ...fields, note_reply_wanted: reply ? 'Yes' : 'No', note_reply_line: reply ? 'We will write back soon.' : 'Your note has been passed to the team.' })
}

/** How alerts, times and the place are set up. Plain facts only, shown to the person before sending. */
function setupLines(s: ReturnType<typeof useStore>): { key: string; label: string; value: string }[] {
  const p = s.prefs
  const yn = (b: boolean) => (b ? 'Yes' : 'No')
  const deviceTz = deviceTimeZone()
  return [
    { key: 'device_alerts_on', label: 'Alerts switched on', value: yn(p.notificationsEnabled) },
    { key: 'device_alert_prayers', label: 'Prayers with alerts', value: String(p.notifyPrayers.length) },
    { key: 'device_azan', label: 'Azan', value: p.azanSound ? `${p.azanVoice}, ${p.azanFull ? 'full' : 'short'}` : 'Off' },
    { key: 'device_method', label: 'Calculation', value: s.method.shortName },
    { key: 'device_source', label: 'Times from', value: s.sourceShortIn('en') },
    { key: 'device_place_zone', label: 'Place time zone', value: s.timeZone },
    { key: 'device_phone_zone', label: 'Phone time zone', value: deviceTz },
    { key: 'device_tracker', label: 'Prayer tracker', value: yn(p.trackerEnabled) },
  ]
}

export function FeedbackSheet({ about }: { about?: NoteKind }) {
  const s = useStore()
  const [kind, setKind] = useState<NoteKind>(about ?? 'kind')
  const [text, setText] = useState('')
  const [sendDetails, setSendDetails] = useState(false)
  const [withCity, setWithCity] = useState(false)
  const [mayShare, setMayShare] = useState(false)
  const [reply, setReply] = useState(false)
  const place = s.activePlace
  const lines = deviceLines({
    version: VERSION, ua: navigator.userAgent, language: navigator.language || 'en',
    screen: `${screen.width} by ${screen.height}`,
    alerts: typeof Notification === 'undefined' ? undefined : Notification.permission,
    look: s.prefs.todayStyle, theme: s.prefs.appearance, largeText: s.prefs.largeText,
    countryCode: place?.countryCode, city: withCity ? place?.name : null,
    desktopApp: isDesktopApp(), installed: window.matchMedia?.('(display-mode: standalone)').matches ?? false,
    lastProblem: lastProblem(),
    more: setupLines(s),
  })
  const fields = sendDetails ? Object.fromEntries(lines.map((l) => [l.key, l.value])) : {}
  const details = sendDetails ? deviceText(lines) : null
  const href = noteLink(kind, text, details, mayShare, fields, reply)
  const hint = tr(KINDS.find((x) => x.id === kind)!.hint)


  return (
    <Sheet title={tr('feedback.title')}>
      <div class="help feedback">
        <p class="subhead">{tr('feedback.intro')}</p>
        <div class="feedback-kinds" role="radiogroup" aria-label={tr('feedback.about')}>
          {KINDS.map((k) => (
            <button class={`chip${kind === k.id ? ' on' : ''}`} role="radio" aria-checked={kind === k.id} onClick={() => setKind(k.id)}>
              <k.icon size={15} />{tr(k.label)}
            </button>
          ))}
        </div>
        <textarea class="feedback-text" rows={5} placeholder={hint} value={text} aria-label={tr('feedback.yourNote')}
          onInput={(e) => { setText((e.target as HTMLTextAreaElement).value) }} />
        <div class="group">
          <ToggleItem label={tr('feedback.deviceTitle')} sub={tr('feedback.deviceSub')} on={sendDetails} onChange={setSendDetails} />
          {sendDetails && <ToggleItem label={tr('feedback.deviceCity')} sub={tr('feedback.deviceCitySub')} on={withCity} onChange={setWithCity} />}
          <ToggleItem label={tr('feedback.replyTitle')} sub={tr('feedback.replySub')} on={reply} onChange={setReply} />
          {kind === 'kind' && <ToggleItem label={tr('feedback.mayShare')} sub={tr('feedback.mayShareSub')} on={mayShare} onChange={setMayShare} />}
        </div>
        <details class="device-see">
          <summary>{tr('feedback.deviceSee')}</summary>
          <p class="footnote secondary">{tr('feedback.deviceNever')}</p>
          {sendDetails
            ? <ul class="device-lines">{lines.map((l) => <li><b>{l.label}</b> {l.value}</li>)}</ul>
            : <p class="footnote secondary">{tr('feedback.deviceOff')}</p>}
        </details>
        <a class="primary-btn" href={href} target="_blank" rel="noopener" onClick={() => { store.usageAction('tapNote'); store.update((x) => { x.feedbackSentAt = Date.now() }); setTimeout(closeSheet, 400) }}><Mail size={16} /> {tr('feedback.sendNote')}</a>
        <p class="footnote secondary">{tr('feedback.goesToForm')}</p>
      </div>
    </Sheet>
  )
}

/** Nasar Digital's Google review page (Google Business Profile). */
export const NASAR_GOOGLE_REVIEW = 'https://g.page/r/CSq5hZxhRs1BEBM/review'

export interface ReviewLink { id: 'appstore' | 'play' | 'google'; title: string; sub: string; href: string }

/**
 * Where someone can leave a public review. A store shows only once the app is live
 * there (NATIVE_APPS); on a phone only that phone's store shows. Exported for tests.
 */
export function reviewLinks(platform: 'ios' | 'android' | null, apps = NATIVE_APPS, showAllStores = false): ReviewLink[] {
  const out: ReviewLink[] = []
  const appStore = apps.ios.appStoreId || (showAllStores ? '0000000000' : '')
  const play = apps.android.onGooglePlay || showAllStores
  if (appStore && platform !== 'android') out.push({ id: 'appstore', title: tr('review.appStore'), sub: tr('review.appStoreSub'), href: `https://apps.apple.com/app/id${appStore}?action=write-review` })
  if (play && platform !== 'ios') out.push({ id: 'play', title: tr('review.play'), sub: tr('review.playSub'), href: `https://play.google.com/store/apps/details?id=${apps.packageName}&showAllReviews=true` })
  out.push({ id: 'google', title: tr('review.google'), sub: tr('review.googleSub'), href: NASAR_GOOGLE_REVIEW })
  return out
}

export function ReviewSheet() {
  const s = useStore()
  const links = reviewLinks(phonePlatform(navigator.userAgent, navigator.platform, navigator.maxTouchPoints), NATIVE_APPS, s.demo != null && new URLSearchParams(location.search).get('stores') === 'on')
  const [words, setWords] = useState(s.prefs.reviewDraft)
  const [copiedFor, setCopiedFor] = useState<string | null>(null)
  // Write once, use everywhere: each review button copies the words first, so they
  // only need a paste on the store page (no store lets an app fill the review in).
  const tapped = (id: string) => {
    store.usageAction('tapReview')
    store.update((x) => { x.reviewTappedAt = Date.now(); x.reviewDraft = words })
    if (words.trim()) { navigator.clipboard?.writeText(words.trim()).then(() => setCopiedFor(id), () => undefined) }
  }
  return (
    <Sheet title={tr('review.title')}>
      <div class="help feedback">
        <p class="subhead">{tr('review.intro')}</p>
        <ol class="review-steps">
          <li>{trWith('review.step1', { b: <b>{tr('review.step1b')}</b> })}</li>
          <li>{trWith('review.step2', { b: <b>{tr('review.step2b')}</b> })}</li>
          <li>{trWith('review.step3', { b: <b>{tr('review.step3b')}</b>, paste: <b>{tr('review.paste')}</b> })}</li>
        </ol>
        <textarea class="feedback-text review-words" rows={4} aria-label={tr('review.yourReview')}
          placeholder={tr('feedback.kindHint')}
          value={words} onInput={(e) => { setWords((e.target as HTMLTextAreaElement).value); setCopiedFor(null) }}
          onBlur={() => store.update((x) => { x.reviewDraft = words })} />
        <div class="group review-links">
          {links.map((l) => (
            <a class="item" href={l.href} target="_blank" rel="noopener noreferrer" onClick={() => tapped(l.id)}>
              {l.id === 'google' ? <MapPin size={20} class="accent" /> : <Star size={20} class="accent" />}
              <span class="label">{l.title}<span class="sub">{copiedFor === l.id ? tr('review.copiedHow') : l.sub}</span></span>
              <ChevronRight size={16} class="secondary" />
            </a>
          ))}
        </div>
        <button class="plain-btn" onClick={() => openSheet({ kind: 'feedback' })}><Mail size={16} /> {tr('review.private')}</button>
      </div>
    </Sheet>
  )
}
