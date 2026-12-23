import { useEffect, useMemo, useState } from 'preact/hooks'
import { countSetupStep, type SetupStep } from '../services/usage'
import { sourceLabel } from '../core/official'
import { NAMING_LABEL, NAMING_STYLES, type NamingStyle } from '../core/prayer'
import { profileFor, timeZoneForLocated } from '../core/regions'
import { deviceTimeZone, zoned } from '../core/tz'
import { nearestCity, searchCities } from '../services/cities'
import { ensureTable } from '../services/officialTables'
import {
  encodeConfig, iqamahText, pairCodeFromHash, isHHMM, LAYOUTS_WITH_NOTICE_BAR, LAYOUTS_WITH_SLIDES, MAX_FRIDAY_NOTE, MAX_NOTICE_LENGTH, MAX_NOTICES, MAX_SLIDE_IMG, MAX_SLIDE_TEXT, MAX_SLIDE_TITLE,
  MAX_SLIDES, OBLIGATORY_PRAYERS, PORTRAIT_LAYOUTS, parseIqamah, READY_NOTICES, safeImageUrl, sanitize, SLIDE_TONES,
  type Obligatory, type ScreenConfig, type ScreenHide, type ScreenLanguage, type ScreenLayout, type ScreenLook, type ScreenPlace, type ScreenSlide, type SlideTone,
} from './config'
import { Display } from './Display'
import { fallbackPlace } from './place'
import { readJSON, writeJSON } from '../services/storage'
import { Frame } from './Frame'
import { jakimPin } from '../core/official'
import { name, officialSourceForScreen } from './model'
import { SEASON_PREVIEW_LABEL, SEASON_PREVIEWS, type SeasonPreview } from '../core/season'
import { PAIR_CODE_RE, pairClaim, pairUpdate, saveShortLink, tidyPairCode, useLiveScreenCount } from './live'
import { ModeButton, Sky, useSiteTheme } from './sky'
import { LOOK_TEXT, LOOK_WORDS } from './lookText'
import './setup.css'

const EDITOR_KEY = 'ptasia.screen.editor'

const LOOK_IDS: ScreenLook[] = ['dial', 'sunpath', 'bands', 'simple', 'surau']

const LAYOUT_CHOICES: { id: ScreenLayout; label: string; hint: string }[] = [
  { id: 'full', label: 'Full clock', hint: 'The clock and the times across the whole screen. No slides.' },
  { id: 'splitN', label: 'Split with notice below', hint: 'Times on one side, slides on the other, and a slim notice bar at the bottom.' },
  { id: 'split', label: 'Split, no notice bar', hint: 'Times and slides. Notices take turns with the slides.' },
  { id: 'mirror', label: 'Slides on the left', hint: 'The same as the first split, with the slides on the left.' },
  { id: 'strip', label: 'Slide with times strip', hint: 'A big slide, with the clock and the times along the bottom.' },
  { id: 'big', label: 'Big notice, time below', hint: 'Notices in big letters, with the clock and times below.' },
  { id: 'port', label: 'Portrait with slides', hint: 'For a TV turned on its side: times on top, slides below.' },
  { id: 'portT', label: 'Portrait, times only', hint: 'For a TV turned on its side: tall, easy times.' },
  { id: 'haram', label: 'Portrait, English and Arabic', hint: 'For a TV turned on its side: big clock, both dates, each prayer in English and Arabic, Sunrise and Duha, and the time to the next azan.' },
]

const TONE_LABEL: Record<SlideTone, string> = { navy: 'Navy', gold: 'Gold', green: 'Green', light: 'Light' }

/** The page is served at /app/screen/ and at /tv/, so links to other pages start from the app's own folder. */
const BASE = import.meta.env.BASE_URL
const SITE = `${BASE}../`

/** A tiny drawing of a layout: the clock (c), the times (t), the slides (s) and the notice bar (n). */
function LayoutThumb({ layout }: { layout: ScreenLayout }) {
  return (
    <span class={`lt lt-${layout}${PORTRAIT_LAYOUTS.includes(layout) ? ' lt-portrait' : ''}`} aria-hidden="true">
      <i class="c" /><i class="t" />{layout !== 'full' && layout !== 'portT' && layout !== 'haram' && <i class="s" />}{LAYOUTS_WITH_NOTICE_BAR.includes(layout) && layout !== 'full' && <i class="n" />}
    </span>
  )
}

/** What the committee can switch off. Shown as "Show" switches, so on means it is on the TV. */
const SHOW_CHOICES: { key: keyof ScreenHide; label: string; example: string }[] = [
  { key: 'date', label: "Today's date", example: 'The day and the month' },
  { key: 'hijri', label: 'Islamic date', example: 'The Islamic day, month and year' },
  { key: 'clock', label: 'Clock', example: 'The time now, in big numbers' },
  { key: 'times', label: 'Prayer times', example: 'All five prayers and Syuruk' },
  { key: 'countdown', label: 'Time left', example: 'Like in 6h 59m' },
  { key: 'source', label: 'Where the times come from', example: 'Like Official MUIS' },
  { key: 'occasion', label: 'Next big date', example: 'Like Eid al-Adha in 12 days, from 100 days before' },
  { key: 'kaaba', label: 'Sun over the Kaaba', example: 'The time, on the two days a year it happens' },
]

/**
 * The committee's page, in three steps: which masjid, what shows on the TV, and how to open it there.
 * Everything else sits under "More settings", which most masjids never need to open.
 * The settings live in the link; the only thing sent is the anonymous check-in (`report`), if left on.
 */
export function Setup({ initial, now, onOpen }: { initial: ScreenConfig; now: number; onOpen: (c: ScreenConfig) => void }) {
  const [c, setC] = useState<ScreenConfig>(initial)
  const [iqText, setIqText] = useState<Record<Obligatory, string>>(() =>
    Object.fromEntries(OBLIGATORY_PRAYERS.map((p) => [p, iqamahText(initial.iqamah[p])])) as Record<Obligatory, string>)
  const [notices, setNotices] = useState(initial.notices.join('\n'))
  const [query, setQuery] = useState('')
  const [gps, setGps] = useState<'idle' | 'busy' | 'failed'>('idle')
  const [copied, setCopied] = useState<'copied' | 'shared' | null>(null)
  const [, setTables] = useState(0)
  const [theme, flipTheme] = useSiteTheme()
  const live = useLiveScreenCount()
  // Pairing: the TV's code (typed, or from the QR code the TV shows), and the TV this phone paired with before.
  const [pairInput, setPairInput] = useState(() => pairCodeFromHash(location.hash) ?? '')
  const [editor, setEditor] = useState(() => readJSON<{ code: string; editKey: string }>(EDITOR_KEY))
  const [pairMsg, setPairMsg] = useState<{ ok: boolean; text: string } | null>(null)
  const [pairBusy, setPairBusy] = useState(false)
  const fromQr = pairCodeFromHash(location.hash)

  const set = (change: Partial<ScreenConfig>) => setC((old) => ({ ...old, ...change }))
  const setHide = (key: keyof ScreenHide, hidden: boolean) => setC((old) => ({ ...old, hide: { ...old.hide, [key]: hidden } }))
  const setRamadan = (change: Partial<ScreenConfig['ramadan']>) => setC((old) => ({ ...old, ramadan: { ...old.ramadan, ...change } }))
  const results = useMemo(() => searchCities(query, 6), [query])
  const official = officialSourceForScreen(c)
  // What goes to the TV is the cleaned-up copy: empty slides dropped, unsafe picture links removed.
  const final = useMemo(() => sanitize(c), [c])
  const encoded = encodeConfig(final)
  const tooBig = encoded.length > 5800
  const longLink = `${location.origin}${location.pathname}#c=${encoded}`
  // The short link (#k=...) is made when the committee asks for the link, not on every change. If it can't be made, the long link still works.
  const [short, setShort] = useState<{ encoded: string; link: string } | null>(null)
  const shortOk = short?.encoded === encoded ? short.link : null
  const link = shortOk ?? longLink
  // A step on this page, counted anonymously unless the committee unticked counting (never the masjid's name).
  const step = (s: SetupStep) => { if (c.report && !new URLSearchParams(location.search).has('demo')) countSetupStep('1.0.0', s) }
  useEffect(() => { step('opened') }, [])
  const getLink = async (): Promise<string> => {
    if (shortOk) return shortOk
    const code = await saveShortLink(encoded)
    if (!code) return longLink
    step('linkMade')
    const made = `${location.origin}${location.pathname}#k=${code}`
    setShort({ encoded, link: made })
    return made
  }

  useEffect(() => {
    if (!official || !c.place) return
    const year = zoned(now, c.place.tz).year
    ensureTable(official, year, c.place.tz).then((changed) => { if (changed) setTables((n) => n + 1) })
  }, [JSON.stringify(official)])

  const choose = (p: ScreenPlace) => { set({ place: p, zone: null }); setQuery('') }

  const locate = () => {
    if (!('geolocation' in navigator)) { setGps('failed'); return }
    setGps('busy')
    navigator.geolocation.getCurrentPosition((pos) => {
      const lat = +pos.coords.latitude.toFixed(4), lng = +pos.coords.longitude.toFixed(4)
      const near = nearestCity(lat, lng, 25), wide = nearestCity(lat, lng, 200)
      const cc = wide?.countryCode ?? null
      choose({ name: near?.name ?? 'Masjid', lat, lng, tz: timeZoneForLocated(cc, lat, lng) ?? deviceTimeZone(), cc, district: near?.district ?? null })
      setGps('idle')
    }, () => setGps('failed'), { enableHighAccuracy: true, timeout: 20_000 })
  }

  const setIqamah = (p: Obligatory, text: string) => {
    setIqText((old) => ({ ...old, [p]: text }))
    const rule = parseIqamah(text)
    setC((old) => {
      const iqamah = { ...old.iqamah }
      if (rule) iqamah[p] = rule
      else delete iqamah[p]
      return { ...old, iqamah }
    })
  }

  const setNoticeText = (text: string) => {
    setNotices(text)
    set({ notices: text.split('\n').map((s) => s.trim().slice(0, MAX_NOTICE_LENGTH)).filter(Boolean).slice(0, MAX_NOTICES) })
  }

  const setSlide = (i: number, change: Partial<ScreenSlide>) => setC((old) => ({ ...old, slides: old.slides.map((x, j) => (j === i ? { ...x, ...change } : x)) }))
  const moveSlide = (i: number, by: -1 | 1) => setC((old) => {
    const slides = [...old.slides], j = i + by
    if (j < 0 || j >= slides.length) return old
    ;[slides[i], slides[j]] = [slides[j], slides[i]]
    return { ...old, slides }
  })
  const removeSlide = (i: number) => setC((old) => ({ ...old, slides: old.slides.filter((_, j) => j !== i) }))
  const addSlide = () => setC((old) => old.slides.length >= MAX_SLIDES ? old : { ...old, slides: [...old.slides, { title: '', text: '', img: '', tone: 'navy' }] })

  const flash = (what: 'copied' | 'shared') => { setCopied(what); setTimeout(() => setCopied(null), 2500) }
  const copy = async () => {
    try { await navigator.clipboard.writeText(await getLink()); flash('copied') } catch {
      const box = document.getElementById('screen-link-box') as HTMLDetailsElement | null
      if (box) box.open = true
      await getLink()
      ;(document.getElementById('screen-link') as HTMLTextAreaElement | null)?.select()
    }
  }
  // Phones: the share sheet, so the link goes straight into WhatsApp or email.
  const canShare = typeof navigator !== 'undefined' && typeof navigator.share === 'function'
  const share = async () => {
    try { await navigator.share({ title: `${c.name || 'Masjid'} prayer screen`, text: 'Open this link on the masjid TV', url: await getLink() }); flash('shared') } catch { /* closed */ }
  }
  const pairNow = async () => {
    const code = tidyPairCode(pairInput)
    if (!PAIR_CODE_RE.test(code)) { setPairMsg({ ok: false, text: 'The code has 6 letters or numbers. Look at the TV and type it again.' }); return }
    setPairBusy(true); setPairMsg(null)
    const r = await pairClaim(code, encoded)
    setPairBusy(false)
    if (typeof r === 'object') {
      const e = { code, editKey: r.editKey }
      writeJSON(EDITOR_KEY, e); setEditor(e); setPairInput('')
      step('sentToTv')
      setPairMsg({ ok: true, text: 'Done. Your TV is showing your masjid screen now. To change something later, come back here and tap Update my TV.' })
    } else { step('tvCodeFailed'); setPairMsg({ ok: false, text: r === 'offline' ? 'No internet on this phone. Try again.' : r === 'busy' ? 'Too many tries today. Try again tomorrow, or send the link below.' : 'That code did not work. It runs out after 15 minutes, so check the TV for the newest code.' }) }
  }
  const updateNow = async () => {
    if (!editor) return
    setPairBusy(true); setPairMsg(null)
    const r = await pairUpdate(editor.code, editor.editKey, encoded)
    setPairBusy(false)
    if (r === 'ok') setPairMsg({ ok: true, text: 'Updated. The TV changes within about 10 minutes, or at once if you reopen its page.' })
    else if (r === 'forgotten') { writeJSON(EDITOR_KEY, null); setEditor(null); setPairMsg({ ok: false, text: 'This phone can no longer change that TV. Pair again with the code the TV shows.' }) }
    else setPairMsg({ ok: false, text: r === 'busy' ? 'Too many tries today. Try again tomorrow.' : 'No internet on this phone. Try again.' })
  }
  const forgetTv = () => { writeJSON(EDITOR_KEY, null); setEditor(null); setPairMsg(null) }

  // No place chosen: the TV (and this preview) use a place from the device's own time zone, so nothing is blank.
  const guess = useMemo(() => fallbackPlace(), [])
  const effective = c.place ? c : { ...c, place: guess }
  const preview = { ...effective, name: c.name || 'Your masjid', slides: final.slides }
  const portraitLayout = PORTRAIT_LAYOUTS.includes(c.layout)
  const countryName = c.place?.cc ? profileFor(c.place.cc)?.name ?? c.place.cc : null

  return (
    <div class="sp" data-theme={theme}>
      <Sky />
      <header class="sp-top">
        <a class="sp-brand" href={SITE}><img src={`${BASE}icons/icon-192.png`} alt="" width="34" height="34" />Prayer Times Asia</a>
        <ModeButton theme={theme} onClick={flipTheme} />
      </header>

      <main class="sp-main">
        {fromQr && !pairMsg?.ok && (
          <div class="sp-pairbar" role="region" aria-label="Pairing with the TV">
            <div><b>Setting up the TV with code {fromQr}</b><span>Choose what shows below, then tap the button.</span></div>
            <button type="button" class="sp-btn sp-btn-primary" onClick={pairNow} disabled={pairBusy || tooBig}>{pairBusy ? 'Sending' : 'Show on my TV'}</button>
          </div>
        )}
        {fromQr && pairMsg && <p class={`sp-pairbar-msg ${pairMsg.ok ? 'sp-ok' : 'sp-error'}`} role="status">{pairMsg.text}</p>}
        <section class="sp-hero">
          <p class="sp-eyebrow">For Masjids</p>
          <h1>Put prayer times on your Masjid TV</h1>
          <p class="sp-lead">Free, with nothing to install and no sign up. Five easy steps on your phone.</p>
          {live != null && (
            <p class="sp-live" aria-live="polite"><i class="sp-dot" aria-hidden="true" /><b>{live.toLocaleString('en')}</b> masjid {live === 1 ? 'screen is' : 'screens are'} on right now</p>
          )}
          <p class="sp-hint"><a href="#tv" onClick={() => setTimeout(() => location.reload())}>On the TV itself? Show the pairing code</a></p>
          <ol class="sp-map" aria-hidden="true">
            <li><b>1</b>Add your masjid</li>
            <li><b>2</b>Layout</li>
            <li><b>3</b>Look</li>
            <li><b>4</b>What shows</li>
            <li><b>5</b>Open on the TV</li>
          </ol>
        </section>

        {/* Step 1 */}
        <section class="sp-step" aria-labelledby="sp-s1">
          <h2 id="sp-s1"><span class="sp-num">1</span>Add your masjid <span class="sp-opt">Optional</span></h2>
          <p class="sp-hint">You can skip this step. The screen then works out the times from the TV's own time zone.</p>

          <p class="sp-label">Where is it?</p>
          {c.place ? (
            <div class="sp-chosen">
              <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 12.5l4.5 4.5L19 7.5" /></svg>
              <div>
                <b>{c.place.name}{countryName && `, ${countryName}`}</b>
                <span>Times from {official ? sourceLabel(official) : 'the usual calculation for this country'}</span>
              </div>
              <button type="button" class="sp-link-btn" onClick={() => set({ place: null })}>Change</button>
            </div>
          ) : (
            <>
              <button type="button" class="sp-btn sp-btn-big" onClick={locate} disabled={gps === 'busy'}>
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 21s7-6.2 7-11.5A7 7 0 0 0 5 9.5C5 14.8 12 21 12 21z" /><circle cx="12" cy="9.5" r="2.5" /></svg>
                {gps === 'busy' ? 'Finding you' : 'Use my location'}
              </button>
              <p class="sp-hint">Best when you are standing in the masjid.</p>
              {gps === 'failed' && <p class="sp-error">We could not find your location. Type the town below instead.</p>}
              <input id="s-place" class="sp-input" value={query} placeholder="Or type the town name" aria-label="Type the town"
                onInput={(e) => setQuery((e.target as HTMLInputElement).value)} autoComplete="off" />
              {results.length > 0 && (
                <ul class="sp-results">
                  {results.map((p) => (
                    <li key={p.id}><button type="button" onClick={() => choose({
                      name: p.name, lat: p.coordinates.latitude, lng: p.coordinates.longitude, tz: p.timeZoneID, cc: p.countryCode ?? null, district: p.district ?? null,
                    })}><b>{p.name}</b><span>{[p.region, p.countryName].filter((x) => x && x !== p.name).join(', ')}</span></button></li>
                  ))}
                </ul>
              )}
            </>
          )}
          <label class="sp-label" for="s-name">Masjid name (optional)</label>
          <input id="s-name" class="sp-input" value={c.name} maxLength={80} placeholder="Masjid Al Falah" onInput={(e) => set({ name: (e.target as HTMLInputElement).value })} />
        </section>

        {/* Steps 2, 3 and 4: the preview stays beside the choices, so a change shows at once. */}
        <div class="sp-studio2">
          <div class="sp-left">
            <div class="sp-sticky">
              <div class={`sp-tv${portraitLayout ? ' portrait' : ''}`}>
                <Frame class="sp-preview"><Display config={preview} now={now} /></Frame>
              </div>
              {!c.place && <p class="sp-hint center">Times shown are a guide until you add your masjid in step 1.</p>}
            </div>
          </div>
          <div class="sp-right">
            <section class="sp-step" aria-labelledby="sp-s2">
              <h2 id="sp-s2"><span class="sp-num">2</span>Choose your layout</h2>
              <p class="sp-hint">How the screen is shared between the times, your slides and your notices.</p>
              <div class="sp-layouts" role="radiogroup" aria-label="Layout">
                {LAYOUT_CHOICES.map((l) => (
                  <button key={l.id} type="button" role="radio" aria-checked={c.layout === l.id} class={`sp-layout${c.layout === l.id ? ' on' : ''}`} onClick={() => set({ layout: l.id })}>
                    <LayoutThumb layout={l.id} /><b>{l.label}</b>
                  </button>
                ))}
              </div>
              <p class="sp-hint">{LAYOUT_CHOICES.find((l) => l.id === c.layout)?.hint}</p>
            </section>

            <section class="sp-step" aria-labelledby="sp-s3">
              <h2 id="sp-s3"><span class="sp-num">3</span>{LOOK_WORDS[c.lang].heading}</h2>
              <div class="sp-looks" role="radiogroup" aria-label="Look">
                {LOOK_IDS.map((id) => (
                  <button key={id} type="button" role="radio" aria-checked={c.look === id} class={`sp-chip${c.look === id ? ' on' : ''}`} onClick={() => set({ look: id })}>{LOOK_TEXT[c.lang][id].name}</button>
                ))}
              </div>
              <p class="sp-hint">{LOOK_TEXT[c.lang][c.look].hint}. {LOOK_WORDS[c.lang].fitsAll}</p>
              <div class="sp-modes" role="radiogroup" aria-label="Light or dark">
                {(['dark', 'light'] as const).map((m) => (
                  <button key={m} type="button" role="radio" aria-checked={c.mode === m} class={`sp-chip${c.mode === m ? ' on' : ''}`} onClick={() => set({ mode: m })}>{m === 'dark' ? LOOK_WORDS[c.lang].dark : LOOK_WORDS[c.lang].light}</button>
                ))}
              </div>
              <p class="sp-hint">{LOOK_WORDS[c.lang].modeHint}</p>
            </section>

            <section class="sp-step" aria-labelledby="sp-s4">
              <h2 id="sp-s4"><span class="sp-num">4</span>Choose what shows</h2>
              <p class="sp-label">Show on the TV</p>
              <div class="sp-toggles">
                {SHOW_CHOICES.map((s) => (
                  <label key={s.key} class={`sp-toggle${c.hide[s.key] ? '' : ' on'}`}>
                    <input type="checkbox" checked={!c.hide[s.key]} onChange={(e) => setHide(s.key, !(e.target as HTMLInputElement).checked)} />
                    <span class="sp-switch" aria-hidden="true" />
                    <span class="sp-tl"><b>{s.label}</b><small>{s.example}</small></span>
                  </label>
                ))}
                <label class={`sp-toggle${c.showQr ? ' on' : ''}`}>
                  <input type="checkbox" checked={c.showQr} onChange={(e) => set({ showQr: (e.target as HTMLInputElement).checked })} />
                  <span class="sp-switch" aria-hidden="true" />
                  <span class="sp-tl"><b>QR code</b><small>People scan it to see the iqamah times</small></span>
                </label>
                <div class="sp-toggle locked on">
                  <svg class="sp-lock" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><rect x="5" y="11" width="14" height="10" rx="2.5" /><path d="M8 11V8a4 4 0 0 1 8 0v3" /></svg>
                  <span class="sp-tl"><b>prayertimes.asia and Built in Singapore</b><small>Always shown, small, next to where the times come from</small></span>
                </div>
              </div>

              <h3 class="sp-sub">Notices</h3>
              <p class="sp-hint">{c.layout === 'full' ? 'One notice per line, up to 8. They take turns at the bottom of the screen.'
                : c.layout === 'big' ? 'One notice per line, up to 8. They show in big letters, one at a time.'
                : LAYOUTS_WITH_NOTICE_BAR.includes(c.layout) ? 'One notice per line, up to 8. They take turns in the slim bar at the bottom.'
                : 'This layout has no notice bar, so your notices take turns with the slides. One notice per line, up to 8.'}</p>
              <textarea id="s-notices" class="sp-input" rows={4} value={notices} aria-label="Notices, one per line" placeholder={'Kuliah Maghrib every Tuesday with Ustaz Ahmad\nPlease keep the corridors clear'}
                onInput={(e) => setNoticeText((e.target as HTMLTextAreaElement).value)} />
              <div class="sp-ready">
                {READY_NOTICES.map((n) => (
                  <button key={n} type="button" class="sp-chip small" disabled={c.notices.includes(n) || c.notices.length >= MAX_NOTICES}
                    onClick={() => setNoticeText([...c.notices, n].join('\n'))}>+ {n}</button>
                ))}
              </div>

              <h3 class="sp-sub">Slides</h3>
              {!LAYOUTS_WITH_SLIDES.includes(c.layout) ? (
                <p class="sp-hint">This layout has no place for slides. Choose a layout with slides in step 2 to add pictures and cards.</p>
              ) : (
                <>
                  <p class="sp-hint">Up to {MAX_SLIDES} pictures or cards, each shown for 12 seconds. Your QR code takes a turn too.</p>
                  <div class="sp-slides">
                    {c.slides.map((sl, i) => {
                      const badImg = sl.img.trim() !== '' && safeImageUrl(sl.img) === ''
                      return (
                        <fieldset key={i} class="sp-slide">
                          <legend>Slide {i + 1}</legend>
                          <label class="sp-small-label" for={`sl-img-${i}`}>Picture address (optional)</label>
                          <input id={`sl-img-${i}`} class={`sp-input${badImg ? ' invalid' : ''}`} value={sl.img} maxLength={MAX_SLIDE_IMG} inputMode="url" placeholder="https://" aria-invalid={badImg}
                            onInput={(e) => setSlide(i, { img: (e.target as HTMLInputElement).value })} />
                          {badImg && <p class="sp-error">This address will not work. It must start with https and be short enough.</p>}
                          <label class="sp-small-label" for={`sl-title-${i}`}>Title</label>
                          <input id={`sl-title-${i}`} class="sp-input" value={sl.title} maxLength={MAX_SLIDE_TITLE} placeholder="Kuliah Maghrib" onInput={(e) => setSlide(i, { title: (e.target as HTMLInputElement).value })} />
                          <label class="sp-small-label" for={`sl-text-${i}`}>Words</label>
                          <textarea id={`sl-text-${i}`} class="sp-input" rows={2} value={sl.text} maxLength={MAX_SLIDE_TEXT} placeholder="Every Tuesday after Maghrib. Everyone is welcome."
                            onInput={(e) => setSlide(i, { text: (e.target as HTMLTextAreaElement).value })} />
                          {!sl.img.trim() && (
                            <div class="sp-tones" role="radiogroup" aria-label={`Colour of slide ${i + 1}`}>
                              {SLIDE_TONES.map((t) => (
                                <button key={t} type="button" role="radio" aria-checked={sl.tone === t} class={`sp-chip small tone-${t}${sl.tone === t ? ' on' : ''}`} onClick={() => setSlide(i, { tone: t })}>{TONE_LABEL[t]}</button>
                              ))}
                            </div>
                          )}
                          <div class="sp-slide-actions">
                            <button type="button" class="sp-link-btn" onClick={() => moveSlide(i, -1)} disabled={i === 0}>Move up</button>
                            <button type="button" class="sp-link-btn" onClick={() => moveSlide(i, 1)} disabled={i === c.slides.length - 1}>Move down</button>
                            <button type="button" class="sp-link-btn" onClick={() => removeSlide(i)}>Remove</button>
                          </div>
                        </fieldset>
                      )
                    })}
                  </div>
                  <button type="button" class="sp-btn" onClick={addSlide} disabled={c.slides.length >= MAX_SLIDES}>+ Add a slide</button>
                  <p class="sp-hint">For a picture, paste a link to it. Easiest: a picture from your masjid's website or Facebook page (press and hold, then copy the picture address), or share a picture on Google Drive or Dropbox with "anyone with the link" and paste that link. We do not store your pictures.</p>
                </>
              )}
              {tooBig && <p class="sp-error" role="alert">There is too much text to send to the TV. Shorten a slide or remove a notice.</p>}
            </section>
          </div>
        </div>

        <section class="sp-step sp-step-more">
          <details class="sp-more">
            <summary>More settings <span>(you can skip this)</span></summary>
            <div class="sp-more-body">
              <h3>Iqamah</h3>
              <p class="sp-hint">After the azan the screen counts down to the iqamah. Type the minutes after the azan, like 10, or a set time, like 13:15. Leave a box empty for no countdown.</p>
              <div class="sp-grid5">
                {OBLIGATORY_PRAYERS.map((p) => (
                  <div key={p}>
                    <label class="sp-small-label" for={`s-iq-${p}`}>{name(p, c.names, false, false)}</label>
                    <input id={`s-iq-${p}`} class={`sp-input${iqText[p] && !parseIqamah(iqText[p]) ? ' invalid' : ''}`} inputMode="decimal" value={iqText[p]} placeholder="10"
                      onInput={(e) => setIqamah(p, (e.target as HTMLInputElement).value)} />
                  </div>
                ))}
              </div>
              <label class="sp-check"><input type="checkbox" checked={c.showIqamah} onChange={(e) => set({ showIqamah: (e.target as HTMLInputElement).checked })} /> Also show the iqamah times under each prayer</label>
              <div class="sp-grid2">
                <div>
                  <label class="sp-small-label" for="s-jumuah">Friday khutbah starts</label>
                  <TimeField id="s-jumuah" value={c.jumuah} placeholder="13:00" onChange={(v) => set({ jumuah: v })} />
                </div>
                <div>
                  <label class="sp-small-label" for="s-dim">Screen goes dark for the prayer (minutes)</label>
                  <input id="s-dim" class="sp-input" type="number" min={0} max={30} value={c.dimMinutes} onInput={(e) => set({ dimMinutes: Math.max(0, Math.min(30, +(e.target as HTMLInputElement).value || 0)) })} />
                </div>
                <div>
                  <label class="sp-small-label" for="s-dimj">On Friday (minutes)</label>
                  <input id="s-dimj" class="sp-input" type="number" min={0} max={90} value={c.jumuahDimMinutes} onInput={(e) => set({ jumuahDimMinutes: Math.max(0, Math.min(90, +(e.target as HTMLInputElement).value || 0)) })} />
                </div>
              </div>

              <h3>Friday</h3>
              <label class="sp-small-label" for="s-friday">A line for Friday, like who gives the khutbah. Shows from Thursday night to Friday afternoon.</label>
              <input id="s-friday" class="sp-input" value={c.fridayNote} maxLength={MAX_FRIDAY_NOTE} placeholder="Khutbah by Ustaz Ahmad, in Malay"
                onInput={(e) => set({ fridayNote: (e.target as HTMLInputElement).value })} />

              <h3>Ramadan and Eid</h3>
              <p class="sp-hint">In Ramadan the screen adds Imsak and the Ramadan day by itself, on the days your country announces.</p>
              <div class="sp-grid2">
                <div>
                  <label class="sp-small-label" for="s-ishaex">Extra minutes before Isyak iqamah</label>
                  <input id="s-ishaex" class="sp-input" type="number" min={0} max={60} value={c.ramadan.ishaExtra}
                    onInput={(e) => setRamadan({ ishaExtra: Math.max(0, Math.min(60, +(e.target as HTMLInputElement).value || 0)) })} />
                </div>
                <div>
                  <label class="sp-small-label" for="s-tarawih">Tarawih starts (empty means after Isyak)</label>
                  <TimeField id="s-tarawih" value={c.ramadan.tarawihAt} placeholder="21:15" onChange={(v) => setRamadan({ tarawihAt: v })} />
                </div>
                <div>
                  <label class="sp-small-label" for="s-qiyam">Qiyamullail, last ten nights</label>
                  <TimeField id="s-qiyam" value={c.ramadan.qiyamAt} placeholder="03:30" onChange={(v) => setRamadan({ qiyamAt: v })} />
                </div>
                <div>
                  <label class="sp-small-label" for="s-eid">Eid prayer</label>
                  <TimeField id="s-eid" value={c.ramadan.eidAt} placeholder="08:00" onChange={(v) => setRamadan({ eidAt: v })} />
                </div>
              </div>
              <label class="sp-check"><input type="checkbox" checked={c.ramadan.tarawih} onChange={(e) => setRamadan({ tarawih: (e.target as HTMLInputElement).checked })} /> Show Tarawih in Ramadan</label>
              <label class="sp-small-label" for="s-preview">See how it looks in Ramadan</label>
              <select id="s-preview" class="sp-input" value={c.ramadan.preview} onChange={(e) => setRamadan({ preview: (e.target as HTMLSelectElement).value as SeasonPreview })}>
                {SEASON_PREVIEWS.map((v) => <option key={v} value={v}>{SEASON_PREVIEW_LABEL[v]}</option>)}
              </select>
              {c.ramadan.preview !== 'off' && <p class="sp-error">Set this back to Off before you send the link to the TV.</p>}

              <h3>Words and names</h3>
              <div class="sp-grid2">
                <div>
                  <label class="sp-small-label" for="s-lang">Screen language</label>
                  <select id="s-lang" class="sp-input" value={c.lang} onChange={(e) => set({ lang: (e.target as HTMLSelectElement).value as ScreenLanguage })}>
                    <option value="en">English</option>
                    <option value="ms">Bahasa Melayu</option>
                    <option value="id">Bahasa Indonesia</option>
                  </select>
                </div>
                <div>
                  <label class="sp-small-label" for="s-names">Prayer names</label>
                  <select id="s-names" class="sp-input" value={c.names} onChange={(e) => set({ names: (e.target as HTMLSelectElement).value as NamingStyle })}>
                    {NAMING_STYLES.map((n) => <option key={n} value={n}>{NAMING_LABEL[n]}</option>)}
                  </select>
                </div>
                <div>
                  <label class="sp-small-label" for="s-hijri">Islamic date, move by days</label>
                  <select id="s-hijri" class="sp-input" value={String(c.hijriAdj)} onChange={(e) => set({ hijriAdj: +(e.target as HTMLSelectElement).value })}>
                    {[-2, -1, 0, 1, 2].map((n) => <option key={n} value={String(n)}>{n > 0 ? `+${n}` : n}</option>)}
                  </select>
                </div>
              </div>
              <label class="sp-check"><input type="checkbox" checked={c.arabic} onChange={(e) => set({ arabic: (e.target as HTMLInputElement).checked })} /> Switch to Arabic names every 8 seconds</label>
              <label class="sp-check"><input type="checkbox" checked={c.h24} onChange={(e) => set({ h24: (e.target as HTMLInputElement).checked })} /> 24 hour clock</label>
              {official?.kind === 'jakim' && (
                <>
                  <label class="sp-small-label" for="s-zone">JAKIM zone, only if your masjid uses a different one</label>
                  <TextField key={`${c.place?.lat},${c.place?.lng}`} id="s-zone" value={c.zone?.replace(/-2027$/, '') ?? ''} placeholder={official.zone} maxLength={5}
                    parse={(v) => { const z = v.trim().toUpperCase(); return /^[A-Z]{3}\d{2}$/.test(z) ? jakimPin(z) : null }} onChange={(v) => set({ zone: v })} />
                </>
              )}
              <label class="sp-check"><input type="checkbox" checked={c.report} onChange={(e) => set({ report: (e.target as HTMLInputElement).checked })} /> Count this screen as on. Every 15 minutes it sends a random code made on the TV with the country, look and language, and a few times a day the masjid's name, city and look, so we can see how many screens are running and help if something goes wrong</label>
              <p class="sp-hint">Have an idea for a new look? <a href="https://prayertimes.asia/new-look.html" target="_blank" rel="noopener">Send us your design</a>. No coding needed.</p>
            </div>
          </details>
        </section>

        {/* Step 3 */}
        <section class="sp-step" aria-labelledby="sp-s5">
          <h2 id="sp-s5"><span class="sp-num">5</span>Open it on the TV</h2>
          {!c.place && <p class="sp-hint">No masjid added, so the TV uses the times for its own time zone. Add your masjid in step 1 for exact times.</p>}

          <div class="sp-pairbox">
            <h3>Easiest: pair with the code on the TV</h3>
            <ol class="sp-steps">
              <li>On the TV, open the web browser and go to <b>prayertimes.asia/tv</b></li>
              <li>The TV shows a code. Scan its QR code with this phone, or type the code here.</li>
            </ol>
            {editor && (
              <div class="sp-chosen">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 12.5l4.5 4.5L19 7.5" /></svg>
                <div><b>This phone controls your TV ({editor.code})</b><span>Changes you make above go to it.</span></div>
                <button type="button" class="sp-link-btn" onClick={forgetTv}>Forget</button>
              </div>
            )}
            {editor && <button type="button" class="sp-btn sp-btn-primary sp-btn-big" onClick={updateNow} disabled={pairBusy || tooBig}>{pairBusy ? 'Sending' : 'Update my TV'}</button>}
            <div class="sp-pairrow">
              <input id="s-pair" class="sp-input sp-codein" value={pairInput} maxLength={9} placeholder="Code, like K7M3QX" aria-label="The code shown on the TV"
                autoCapitalize="characters" autoComplete="off" onInput={(e) => setPairInput((e.target as HTMLInputElement).value.toUpperCase())} />
              <button type="button" class={`sp-btn${editor ? '' : ' sp-btn-primary'}`} onClick={pairNow} disabled={pairBusy || tooBig || !pairInput.trim()}>{pairBusy ? 'Sending' : editor ? 'Pair a new TV' : 'Show on my TV'}</button>
            </div>
            {pairMsg && <p class={pairMsg.ok ? 'sp-ok' : 'sp-error'} role="status">{pairMsg.text}</p>}
          </div>

          <h3 class="sp-or">Or send the link</h3>
          <p class="sp-hint">For a TV where you would rather type nothing, or to try it on your own computer. Open the link on the TV or computer.</p>
          <div class="sp-actions">
            {canShare && <button type="button" class="sp-btn sp-btn-primary sp-btn-big" onClick={share} disabled={tooBig}>{copied === 'shared' ? 'Sent' : 'Send the link'}</button>}
            <button type="button" class={`sp-btn sp-btn-big${canShare ? '' : ' sp-btn-primary'}`} onClick={copy} disabled={tooBig}>{copied === 'copied' ? 'Copied' : 'Copy the link'}</button>
          </div>
          <ol class="sp-howto">
            <li><span class="sp-ico" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 11.5a8.5 8.5 0 0 1-12.6 7.4L3 20.5l1.6-5.2A8.5 8.5 0 1 1 21 11.5z" /></svg></span>Send the link to yourself, on WhatsApp or email.</li>
            <li><span class="sp-ico" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="2.5" y="4" width="19" height="13" rx="2" /><path d="M8 21h8M12 17v4" /></svg></span>Open the link in the web browser on the masjid TV.</li>
            <li><span class="sp-ico" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 9V4h5M20 9V4h-5M4 15v5h5M20 15v5h-5" /></svg></span>Press OK on the remote for full screen. Done.</li>
          </ol>
          <div class="sp-note">
            <p>The TV keeps your settings. After a power cut, open the browser again and your screen comes back.</p>
            <p>Once it has opened with internet, it keeps showing the times even when the internet drops.</p>
          </div>
          <details class="sp-guide">
            <summary>Want the screen to come back on by itself after a power cut?</summary>
            <p class="sp-hint">A TV browser needs someone to open it again. A small Android TV box can do it for you. It plugs into the TV, and you set it up once.</p>
            <ol>
              <li>Buy an Android TV box, or a Google TV streamer, and plug it into the TV with the HDMI cable. Prices vary by country, often under 100 US dollars. We do not suggest the Amazon Fire TV stick for this, because it is less reliable at starting an app on its own.</li>
              <li>On the box, open the app store and install <b>Fully Kiosk Browser</b>. It is free to try, and a small watermark shows until you pay for it. The full version costs about 11 US dollars once for each TV.</li>
              <li>Open Fully Kiosk Browser and type <b>prayertimes.asia/tv</b> as the Start URL. The first time, tap the small link that says On the TV itself, and the TV shows a code. Pair it with your phone as in step 5. After that, this address opens your masjid screen by itself.</li>
              <li>In its settings, turn on "Autostart on boot". Now after a power cut the screen comes back by itself.</li>
              <li>In the box's own settings, turn on automatic date and time, so the clock stays right.</li>
            </ol>
            <p class="sp-hint">Test it once. Switch the box off and on, and check the screen returns. On some boxes you must also allow the app to start by itself in the box's app settings.</p>
          </details>
          <div class="sp-actions">
            <button type="button" class="sp-btn" onClick={() => onOpen(final)}>Try it full screen here</button>
            <a class="sp-btn" href={`${BASE}print/#c=${encodeConfig(sanitize({ ...effective, showIqamah: true }))}&sheet=month`} target="_blank" rel="noopener">Print a timetable</a>
          </div>
          <details id="screen-link-box" class="sp-showlink" onToggle={(e) => { if ((e.target as HTMLDetailsElement).open) void getLink() }}>
            <summary>Show the link</summary>
            <textarea id="screen-link" class="sp-input" readOnly rows={3} value={link} onFocus={(e) => (e.target as HTMLTextAreaElement).select()} />
          </details>
          <p class="sp-hint">To change something later, come back here, make the change and open the new link on the TV.</p>
        </section>
      </main>

      <footer class="sp-foot">
        <p class="sp-ask">Questions or ideas for your masjid screen? <a href="https://prayertimes.asia/note.html" target="_blank" rel="noopener">Send us a note</a></p>
        <p>Always follow your local religious authority.</p>
        <p><a href={SITE}>prayertimes.asia</a></p>
      </footer>
    </div>
  )
}

/**
 * A text box that keeps what the person is typing, and passes up only a valid value (or null).
 * A controlled input bound to the parsed value would wipe each half-typed "1" or "13:" on the next render.
 */
function TextField({ id, value, placeholder, maxLength, inputMode, parse, onChange }: {
  id: string; value: string; placeholder?: string; maxLength?: number; inputMode?: 'numeric' | 'decimal' | 'text'
  parse: (text: string) => string | null; onChange: (v: string | null) => void
}) {
  const [text, setText] = useState(value)
  const invalid = text.trim() !== '' && parse(text) == null
  return (
    <input id={id} value={text} placeholder={placeholder} maxLength={maxLength} inputMode={inputMode} autoComplete="off"
      class={`sp-input${invalid ? ' invalid' : ''}`} aria-invalid={invalid}
      onInput={(e) => {
        const t = (e.target as HTMLInputElement).value
        setText(t)
        // Half-typed or wrong text keeps the last good value; an empty box clears it.
        const v = parse(t)
        if (v != null || t.trim() === '') onChange(v)
      }} />
  )
}

const parseTime = (text: string): string | null => {
  // iPhone number pads show "." or "," (Indonesian), never ":". "1300" works too.
  let v = text.trim().replace(/[.,]/, ':')
  if (/^\d{3,4}$/.test(v)) v = `${v.slice(0, -2)}:${v.slice(-2)}`
  return isHHMM(v) ? v.padStart(5, '0') : null
}

function TimeField({ id, value, placeholder, onChange }: { id: string; value: string | null; placeholder: string; onChange: (v: string | null) => void }) {
  return <TextField id={id} value={value ?? ''} placeholder={placeholder} maxLength={5} inputMode="decimal" parse={parseTime} onChange={onChange} />
}
