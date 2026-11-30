/**
 * Journey Prayer Planner, the page's own script. Runs in the visitor's browser only. Nothing is sent anywhere.
 * Bundled into the page by scripts/build-journey-planner.ts.
 */
import { planJourney, stepsOf, travelPlan, whereAt, type Leg, type PlanItem, type PrayerRun, type Step, type Stop, type TravelOpts, type TravelPlan } from '../src/core/journeyPlan'
import { qiblaBearing } from '../src/core/geo'
import { FALLBACK_PROFILE, profileFor, profileMethod } from '../src/core/regions'
import { CITIES, searchCities } from '../src/services/cities'
import { zoned, zonedTime } from '../src/core/tz'
import type { Place } from '../src/core/place'
import type { JWords } from './words'
import type { MapData, MapPin } from './map'

const W: JWords = JSON.parse(document.getElementById('jw')!.textContent!)
const root = document.getElementById('planner')!
const MAXLEGS = 4

interface LegState { from: Place | null; to: Place | null; depart: string; arrive: string }
let legs: LegState[] = [{ from: null, to: null, depart: '', arrive: '' }]
let opts: TravelOpts = { jamak: true, from: 'leave' }
let leaveText = ''
let lvTimer = 0

const esc = (s: string) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;')
const fill = (s: string, ...v: string[]) => s.replace(/\{([a-d])\}/g, (_, k: string) => v['abcd'.indexOf(k)] ?? '')
const label = (p: Place) => (p.countryName && p.countryName !== p.name ? `${p.name}, ${p.countryName}` : p.name)
const byId = new Map(CITIES.map((c) => [c.id, c]))

function stopOf(p: Place): Stop {
  const prof = profileFor(p.countryCode) ?? FALLBACK_PROFILE
  return { name: p.name, coords: p.coordinates, tz: p.timeZoneID, method: profileMethod(prof), asr: prof.asr }
}

// ---- time text -------------------------------------------------------------------------------------------------------
function clock(ms: number, tz: string): string {
  const z = zoned(ms, tz)
  const mm = String(z.minute).padStart(2, '0')
  if (W.clock24) return `${String(z.hour).padStart(2, '0')}.${mm}`
  return `${z.hour % 12 === 0 ? 12 : z.hour % 12}:${mm} ${z.hour < 12 ? 'AM' : 'PM'}`
}
function dayText(ms: number, tz: string): string {
  return new Intl.DateTimeFormat(W.locale, { timeZone: tz, weekday: 'short', day: 'numeric', month: 'short' }).format(new Date(ms))
}
const stamp = (ms: number, tz: string) => `${dayText(ms, tz)}, ${clock(ms, tz)}`
function dur(ms: number): string {
  const m = Math.round(ms / 60000), h = Math.floor(m / 60), r = m % 60
  return [h ? fill(W.hours, String(h)) : '', r || !h ? fill(W.minutes, String(r)) : ''].filter(Boolean).join(' ')
}
function whereClock(ls: Leg[], ms: number): string {
  const w = whereAt(ls, ms)
  if (w.kind === 'ground') return `${stamp(ms, w.stop.tz)} (${w.stop.name})`
  const l = ls[w.leg]
  return `${stamp(ms, l.from.tz)} (${l.from.name}) · ${clock(ms, l.to.tz)} (${l.to.name})`
}
const compass = (deg: number) => W.compass[Math.round(deg / 45) % 8]

// ---- city picker -------------------------------------------------------------------------------------------------------
let uid = 0
function cityField(id: string, text: string, hint: string): string {
  uid++
  return `<div class="cf" data-field="${id}">
    <label for="c${uid}">${esc(hint)}</label>
    <input id="c${uid}" type="text" role="combobox" aria-autocomplete="list" aria-expanded="false" aria-controls="l${uid}" autocomplete="off" autocapitalize="off" spellcheck="false" placeholder="${esc(W.cityPlaceholder)}" value="${esc(text)}" />
    <ul id="l${uid}" role="listbox" hidden></ul></div>`
}

function render() {
  uid = 0
  root.innerHTML = `<form id="f" novalidate>
    ${legs.map((l, i) => `<fieldset class="leg" data-i="${i}"><legend>${esc(fill(W.flight, String(i + 1)))}</legend>
      ${i === 0 ? cityField(`${i}:from`, l.from ? label(l.from) : '', W.from)
        : `<div class="cf fixed"><span class="lbl">${esc(W.from)}</span><b>${esc(l.from ? label(l.from) : '')}</b><small>${esc(fill(W.connecting, l.from?.name ?? ''))}</small></div>`}
      ${cityField(`${i}:to`, l.to ? label(l.to) : '', W.to)}
      <div class="tf"><label for="d${i}">${esc(W.takesOff)}</label><input id="d${i}" type="datetime-local" data-k="depart" value="${esc(l.depart)}" />
        <small>${esc(l.from ? fill(W.localHint, l.from.name) : W.cityHint)}</small></div>
      <div class="tf"><label for="a${i}">${esc(W.lands)}</label><input id="a${i}" type="datetime-local" data-k="arrive" value="${esc(l.arrive)}" />
        <small>${esc(l.to ? fill(W.localHint, l.to.name) : W.cityHint)}</small></div>
      ${i > 0 ? `<button type="button" class="btn o sm rm" data-rm="${i}">${esc(W.removeFlight)}</button>` : ''}
    </fieldset>`).join('')}
    <div class="row">
      ${legs.length < MAXLEGS ? `<button type="button" class="btn o" id="add">${esc(W.addFlight)}</button>` : ''}
      <button type="button" class="btn o" id="ex">${esc(W.example)}</button>
      <button type="button" class="btn o" id="clr">${esc(W.clear)}</button>
    </div>
    <fieldset class="opts"><legend>${esc(W.schoolH)}</legend>
      <label class="rd"><input type="radio" name="sch" value="j"${opts.jamak ? ' checked' : ''}> ${esc(W.schoolJamak)}</label>
      <label class="rd"><input type="radio" name="sch" value="h"${opts.jamak ? '' : ' checked'}> ${esc(W.schoolHanafi)}</label></fieldset>
    <fieldset class="opts"><legend>${esc(W.startH)}</legend>
      <label class="rd"><input type="radio" name="st" value="l"${opts.from === 'leave' ? ' checked' : ''}> ${esc(W.startAirport)}</label>
      <label class="rd"><input type="radio" name="st" value="t"${opts.from === 'takeoff' ? ' checked' : ''}> ${esc(W.startTakeoff)}</label>
      <div class="tf leave"${opts.from === 'leave' ? '' : ' hidden'}><label for="lv">${esc(fill(W.leaveAt, legs[0].from?.name ?? '...'))}</label><input id="lv" type="datetime-local" value="${esc(leaveText)}" /><small>${esc(W.leaveHint)}</small></div></fieldset>
    <div id="pre" class="mapbox" hidden><h2>${esc(W.mapH)}</h2><div class="map"></div></div>
    <p id="err" class="err" role="alert" hidden></p>
    <button type="submit" class="btn go">${esc(W.show)}</button>
  </form><div id="out" aria-live="polite"></div>`
  wire()
  updatePreview()
}

function wire() {
  root.querySelectorAll<HTMLElement>('.cf[data-field]').forEach((cf) => {
    const [iStr, which] = cf.dataset.field!.split(':')
    const i = Number(iStr)
    const input = cf.querySelector('input')!, list = cf.querySelector('ul')!
    let hits: Place[] = [], cur = -1
    const close = () => { list.hidden = true; input.setAttribute('aria-expanded', 'false'); cur = -1; input.removeAttribute('aria-activedescendant') }
    const pick = (p: Place) => {
      if (which === 'from') legs[i].from = p
      else { legs[i].to = p; if (legs[i + 1]) legs[i + 1].from = p }
      input.value = label(p); close(); keepTimes(); render2(i); updatePreview()
    }
    const paint = () => {
      list.innerHTML = hits.length ? hits.map((p, n) => `<li role="option" id="${list.id}-${n}" data-n="${n}" aria-selected="${n === cur}">${esc(label(p))}</li>`).join('')
        : `<li class="none" role="presentation">${esc(W.noCity)}</li>`
      list.hidden = false; input.setAttribute('aria-expanded', 'true')
      if (cur >= 0) input.setAttribute('aria-activedescendant', `${list.id}-${cur}`)
    }
    input.addEventListener('input', () => {
      if (which === 'from') legs[i].from = null; else { legs[i].to = null; if (legs[i + 1]) legs[i + 1].from = null }
      hits = searchCities(input.value, 8); cur = -1
      if (which === 'to') render2(i)
      if (input.value.trim()) paint(); else close()
    })
    input.addEventListener('keydown', (e) => {
      if (list.hidden) return
      if (e.key === 'ArrowDown') { cur = Math.min(hits.length - 1, cur + 1); paint(); e.preventDefault() }
      else if (e.key === 'ArrowUp') { cur = Math.max(0, cur - 1); paint(); e.preventDefault() }
      else if (e.key === 'Enter' && hits.length) { pick(hits[cur >= 0 ? cur : 0]); e.preventDefault() }
      else if (e.key === 'Escape') close()
    })
    input.addEventListener('blur', () => setTimeout(close, 150))
    list.addEventListener('mousedown', (e) => {
      const li = (e.target as HTMLElement).closest('li[data-n]') as HTMLElement | null
      if (li) { e.preventDefault(); pick(hits[Number(li.dataset.n)]) }
    })
  })
  root.querySelectorAll<HTMLInputElement>('input[type=datetime-local]').forEach((inp) => {
    inp.addEventListener('input', () => {
      const i = Number(inp.closest<HTMLElement>('.leg')!.dataset.i)
      legs[i][inp.dataset.k as 'depart' | 'arrive'] = inp.value
    })
  })
  root.querySelector('#add')?.addEventListener('click', () => {
    const last = legs[legs.length - 1]
    legs.push({ from: last.to, to: null, depart: '', arrive: '' }); render()
    root.querySelectorAll<HTMLInputElement>('.leg:last-of-type .cf:not(.fixed) input')[0]?.focus()
  })
  root.querySelectorAll<HTMLElement>('[data-rm]').forEach((b) => b.addEventListener('click', () => { legs.splice(Number(b.dataset.rm), 1); chain(); render() }))
  root.querySelector('#clr')!.addEventListener('click', () => { legs = [{ from: null, to: null, depart: '', arrive: '' }]; leaveText = ''; history.replaceState(null, '', location.pathname); render() })
  root.querySelector('#ex')!.addEventListener('click', example)
  root.querySelectorAll<HTMLInputElement>('input[name=sch],input[name=st]').forEach((r) => r.addEventListener('change', () => {
    if (r.name === 'sch') opts = { ...opts, jamak: r.value === 'j' }; else opts = { ...opts, from: r.value === 'l' ? 'leave' : 'takeoff' }
    root.querySelector<HTMLElement>('.leave')!.hidden = opts.from !== 'leave'
    if (root.querySelector('#out .res')) show(false)
  }))
  root.querySelector<HTMLInputElement>('#lv')?.addEventListener('input', (e) => { leaveText = (e.target as HTMLInputElement).value; clearTimeout(lvTimer); lvTimer = window.setTimeout(() => { if (root.querySelector('#out .res')) show(false) }, 400) })
  root.querySelector('#f')!.addEventListener('submit', (e) => { e.preventDefault(); show(true) })
}

/** After a city is picked only the small hints under the time boxes change, so refresh them without losing focus. */
function render2(i: number) {
  const fs = root.querySelectorAll<HTMLElement>('.leg')[i]
  const smalls = fs.querySelectorAll<HTMLElement>('.tf small')
  const l = legs[i]
  smalls[0].textContent = l.from ? fill(W.localHint, l.from.name) : W.cityHint
  smalls[1].textContent = l.to ? fill(W.localHint, l.to.name) : W.cityHint
  const next = root.querySelectorAll<HTMLElement>('.leg')[i + 1]
  if (next) { next.querySelector('.cf.fixed b')!.textContent = l.to ? label(l.to) : ''; next.querySelector('.cf.fixed small')!.textContent = fill(W.connecting, l.to?.name ?? '') ; const s = next.querySelectorAll<HTMLElement>('.tf small')[0]; s.textContent = l.to ? fill(W.localHint, l.to.name) : W.cityHint }
}
/** Every flight after the first starts where the one before landed. */
function chain() { for (let k = 1; k < legs.length; k++) legs[k].from = legs[k - 1].to }
function keepTimes() { /* times stay as typed, they are read when the plan is made */ }

const find = (name: string, cc: string) => CITIES.find((c) => c.name === name && c.countryCode === cc) ?? null

function example() {
  const sin = find('Singapore City', 'SG'), lon = find('London', 'GB')
  if (!sin || !lon) return
  const d = new Date(Date.now() + 86_400_000)
  const z = zoned(d.getTime(), sin.timeZoneID)
  const p = (n: number) => String(n).padStart(2, '0')
  const day = (y: number, m: number, dd: number) => `${y}-${p(m)}-${p(dd)}`
  const next = zoned(d.getTime() + 86_400_000, sin.timeZoneID)
  leaveText = ''
  legs = [{ from: sin, to: lon, depart: `${day(z.year, z.month, z.day)}T19:30`, arrive: `${day(next.year, next.month, next.day)}T01:25` }]
  render(); show(true)
}

// ---- reading the form --------------------------------------------------------------------------------------------------
function readLegs(): { legs: Leg[] } | { error: string } {
  chain()
  const out: Leg[] = []
  for (const l of legs) {
    if (!l.from || !l.to) return { error: W.errCity }
    if (!l.depart || !l.arrive) return { error: W.errTimes }
    const m = (v: string, tz: string) => {
      const x = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})/.exec(v)
      return x ? zonedTime(+x[1], +x[2], +x[3], +x[4], +x[5], 0, tz) : NaN
    }
    const from = stopOf(l.from), to = stopOf(l.to)
    const departMs = m(l.depart, from.tz), arriveMs = m(l.arrive, to.tz)
    if (!isFinite(departMs) || !isFinite(arriveMs)) return { error: W.errTimes }
    if (arriveMs <= departMs) return { error: W.errWhen }
    if (arriveMs - departMs > 30 * 3_600_000) return { error: W.errTooLong }
    if (out.length && departMs < out[out.length - 1].arriveMs) return { error: W.errLayover }
    if (out.length && departMs - out[out.length - 1].arriveMs > 72 * 3_600_000) return { error: W.errStop }
    out.push({ from, to, departMs, arriveMs })
  }
  if (out[out.length - 1].arriveMs - out[0].departMs > 10 * 86_400_000) return { error: W.errStop }
  return { legs: out }
}


// ---- the map (a separate file, fetched only when a route is shown) ----------------------------------------------------
type MapApi = { draw: (el: HTMLElement, d: MapData) => void }
let mapLoad: Promise<MapApi> | null = null
function loadMap(): Promise<MapApi> {
  const have = (window as unknown as { JourneyMap?: MapApi }).JourneyMap
  if (have) return Promise.resolve(have)
  if (mapLoad) return mapLoad
  const base = document.body.dataset.map ?? 'journey-map'
  mapLoad = new Promise<MapApi>((ok, no) => {
    const css = document.createElement('link'); css.rel = 'stylesheet'; css.href = `${base}.css`; document.head.appendChild(css)
    const js = document.createElement('script'); js.src = `${base}.js`
    js.onload = () => { const m = (window as unknown as { JourneyMap?: MapApi }).JourneyMap; m ? ok(m) : no(new Error('map')) }
    js.onerror = () => no(new Error('map'))
    document.head.appendChild(js)
  })
  mapLoad.catch(() => { mapLoad = null })
  return mapLoad
}
const isDark = () => {
  const m = /rgba?\((\d+)[ ,]+(\d+)[ ,]+(\d+)/.exec(getComputedStyle(document.body).backgroundColor)
  return m ? (0.299 * +m[1] + 0.587 * +m[2] + 0.114 * +m[3]) < 128 : true
}
const latlon = (s: Stop): [number, number] => [s.coords.latitude, s.coords.longitude]

function mapData(ls: Leg[], steps: Step[]): MapData {
  const pins: MapPin[] = []
  const seen = new Set<string>()
  const city = (s: Stop, sub?: string) => {
    if (seen.has(s.name)) return
    seen.add(s.name)
    pins.push({ lat: s.coords.latitude, lon: s.coords.longitude, title: s.name, sub, kind: 'city' })
  }
  const air = steps.filter((x) => x.kind === 'airport')
  if (air.length) {
    seen.add(ls[0].from.name)
    pins.push({ lat: ls[0].from.coords.latitude, lon: ls[0].from.coords.longitude, title: ls[0].from.name, sub: `${air.map((x) => W.names[x.prayer]).join(', ')} · ${W.pinAirport}`, color: COLORS[air[0].prayer], kind: 'airport' })
  } else city(ls[0].from)
  ls.forEach((l, i) => city(l.to, i < ls.length - 1 ? W.pinStop : undefined))
  for (const s of steps) {
    if (s.kind === 'airport') continue
    const sub = s.kind === 'layover' ? W.pinStop
      : s.relMs < 60000 ? '' : fill(s.rel === 'afterTakeoff' ? W.afterTakeoff : W.beforeLanding, dur(s.relMs))
    pins.push({ lat: s.pos.latitude, lon: s.pos.longitude, title: W.names[s.prayer], sub, color: COLORS[s.prayer], kind: 'prayer' })
  }
  return { legs: ls.map((l) => ({ from: latlon(l.from), to: latlon(l.to) })), pins, dark: isDark(), aria: W.mapAria }
}

async function drawMapInto(el: HTMLElement, ls: Leg[], steps: Step[]) {
  el.innerHTML = `<p class="note mapmsg">${esc(W.mapLoading)}</p>`
  try {
    const api = await loadMap()
    el.innerHTML = ''
    api.draw(el, mapData(ls, steps))
  } catch { el.innerHTML = `<p class="note mapmsg">${esc(W.mapFail)}</p>` }
}

/** Shows the route as soon as every flight has both cities, before any times are typed. */
let previewTimer = 0
function updatePreview() {
  const box = root.querySelector<HTMLElement>('#pre')
  if (!box) return
  const ok = legs.every((l) => l.from && l.to)
  if (!ok || root.querySelector('#out .res')) { box.hidden = true; return }
  box.hidden = false
  clearTimeout(previewTimer)
  previewTimer = window.setTimeout(() => {
    const ls: Leg[] = legs.map((l) => ({ from: stopOf(l.from!), to: stopOf(l.to!), departMs: 0, arriveMs: 1 }))
    drawMapInto(box.querySelector<HTMLElement>('.map')!, ls, [])
  }, 150)
}

// ---- action line and countdown ----------------------------------------------------------------------------------------
function cdText(ms: number, begins: boolean): string {
  const d = ms >= 48 * 3_600_000 ? fill(W.days, String(Math.floor(ms / 86_400_000))) : dur(Math.max(ms, 60000))
  return fill(begins ? W.cdBegins : W.cdEnds, d)
}
let tick = 0

const names = (it: PlanItem) => it.prayers.map((p) => W.names[p])
const itemTitle = (it: PlanItem) => it.prayers.length === 2 ? fill(W.pairT, ...names(it)) : fill(W.prayT, names(it)[0])
const rakaatText = (it: PlanItem) => it.prayers.map((p, i) => fill(W.rk, W.names[p], String(it.rakaat[i]))).join(' · ')
const winText = (ls: Leg[], w: { fromMs: number; toMs: number }, started: boolean) =>
  started ? fill(W.untilLine, whereClock(ls, w.toMs)) : fill(W.winLine, whereClock(ls, w.fromMs), whereClock(ls, w.toMs))
/** The moment the countdown points at: the next window to begin, or the one in force that ends first. */
function target(it: PlanItem, now: number): { at: number; begins: boolean } | null {
  for (const w of [it.early, it.late]) {
    if (!w) continue
    if (w.fromMs > now) return { at: w.fromMs, begins: true }
    if (w.toMs > now) return { at: w.toMs, begins: false }
  }
  return null
}
const nextIndex = (items: PlanItem[], now: number) => items.findIndex((it) => target(it, now))

function optionLines(ls: Leg[], it: PlanItem): string {
  if (it.prayers.length === 1) return `<p class="sub">${esc(winText(ls, it.early, it.startedBefore))}</p>`
  return `<div class="opt"><b>${esc(fill(W.pairIn, W.names[it.prayers[0]]))}</b><span>${esc(winText(ls, it.early, it.startedBefore))}</span></div>
    ${it.late ? `<div class="opt"><b>${esc(fill(W.pairIn, W.names[it.prayers[1]]))}</b><span>${esc(winText(ls, it.late, false))}</span></div>` : ''}`
}

function heroHtml(ls: Leg[], tp: TravelPlan, now: number): string {
  const items = tp.items
  const far = tp.far ? '' : `<p class="note">${esc(fill(W.notFar, String(tp.farKm)))}</p>`
  if (!items.length) return `<p class="act">${esc(W.noStep)}</p>${far}`
  const ni = nextIndex(items, now)
  const cur = items[ni >= 0 ? ni : 0]
  const tg = ni >= 0 ? target(cur, now) : null
  const cd = tg ? `<span class="cd" id="cd" data-at="${tg.at}" data-b="${tg.begins ? 1 : 0}">${esc(cdText(tg.at - now, tg.begins))}</span>` : `<span class="cd">${esc(W.cdStarted)}</span>`
  const rest = items.map((it, i) => ({ it, i }))
  return `<div class="herotop"><span class="lblx">${esc(W.nextH)}</span>${cd}</div>
    <p class="act" style="--pc:${COLORS[cur.prayers[cur.prayers.length - 1]]}">${esc(itemTitle(cur))}</p>
    ${optionLines(ls, cur)}
    ${items[0].startedBefore ? `<p class="note">${esc(W.earlierNote)}</p>` : ''}${tp.far ? `<p class="rkl">${esc(rakaatText(cur))}</p>` : ''}${far}
    ${items.length > 1 ? `<h3 class="stepsh">${esc(W.stepsH)}</h3><ol class="steps">${rest.map(({ it, i }) => `<li class="${i === (ni >= 0 ? ni : 0) ? 'on' : ''}" style="--pc:${COLORS[it.prayers[it.prayers.length - 1]]}"><span class="dot" aria-hidden="true"></span><span>${esc(itemTitle(it))}${tp.far ? `<small>${esc(rakaatText(it))}</small>` : ''}<small>${esc(it.prayers.length === 2 ? `${fill(W.pairIn, W.names[it.prayers[0]])} · ${winText(ls, it.early, it.startedBefore)}` : winText(ls, it.early, it.startedBefore))}</small>${it.late ? `<small>${esc(`${fill(W.pairIn, W.names[it.prayers[1]])} · ${winText(ls, it.late, false)}`)}</small>` : ''}</span></li>`).join('')}</ol>` : ''}`
}

// ---- the results -------------------------------------------------------------------------------------------------------
const COLORS: Record<string, string> = { fajr: '#5b7bd5', sunrise: '#f39a4a', dhuhr: '#f2c063', asr: '#d9a441', maghrib: '#e0707a', isha: '#6a58b8' }

function picture(ls: Leg[], runs: PrayerRun[], dep: number, arr: number): string {
  const total = arr - dep
  const pct = (a: number, b: number) => `${(((Math.min(b, arr) - Math.max(a, dep)) / total) * 100).toFixed(3)}%`
  const where: string[] = []
  ls.forEach((l, i) => {
    where.push(`<span class="seg air" style="width:${pct(l.departMs, l.arriveMs)}" title="${esc(`${W.air} ${l.from.name} → ${l.to.name}`)}"><i aria-hidden="true">✈</i></span>`)
    const n = ls[i + 1]
    if (n) where.push(`<span class="seg lay" style="width:${pct(l.arriveMs, n.departMs)}" title="${esc(`${W.layover} ${l.to.name}`)}"></span>`)
  })
  const pr = runs.map((r) => `<span class="seg p" style="width:${pct(r.startMs, r.endMs)};background:${COLORS[r.prayer]}" title="${esc(`${W.names[r.prayer]}`)}"><b>${esc(W.names[r.prayer])}</b></span>`)
  const first = ls[0], last = ls[ls.length - 1]
  return `<div class="pic" role="img" aria-label="${esc(W.picH)}">
    <div class="rowl">${esc(W.rowWhere)}</div><div class="bar">${where.join('')}</div>
    <div class="rowl">${esc(W.rowPrayer)}</div><div class="bar">${pr.join('')}</div>
    <div class="ends"><span>${esc(first.from.name)}<br>${esc(stamp(dep, first.from.tz))}</span><span>${esc(last.to.name)}<br>${esc(stamp(arr, last.to.tz))}</span></div>
    <div class="key"><span><i class="seg air"></i>${esc(W.air)}</span><span><i class="seg ground"></i>${esc(W.ground)}</span><span><i class="seg lay"></i>${esc(W.layover)}</span></div>
  </div><p class="note">${esc(W.picNote)}</p>`
}

function partLine(ls: Leg[], p: PrayerRun['parts'][number]): string {
  if (p.kind === 'before') return fill(W.pBefore, p.stop!.name, clock(p.fromMs, p.stop!.tz), clock(p.toMs, p.stop!.tz))
  if (p.kind === 'after') return fill(W.pAfter, p.stop!.name, clock(p.fromMs, p.stop!.tz), clock(p.toMs, p.stop!.tz))
  if (p.kind === 'layover') return fill(W.pLayover, p.stop!.name, clock(p.fromMs, p.stop!.tz), clock(p.toMs, p.stop!.tz))
  const l = ls[p.leg]
  const at = (ms: number) => `${clock(ms, l.from.tz)} ${l.from.name} · ${clock(ms, l.to.tz)} ${l.to.name}`
  const rel = [p.fromMs - l.departMs >= 60000 ? fill(W.afterTakeoff, dur(p.fromMs - l.departMs)) : '', l.arriveMs - p.toMs >= 60000 ? fill(W.beforeLanding, dur(l.arriveMs - p.toMs)) : ''].filter(Boolean)
  return `${fill(W.pAir, at(p.fromMs), at(p.toMs))}.${rel.length ? ' ' + rel.join(', ') + '.' : ''}`
}

function card(ls: Leg[], r: PrayerRun): string {
  const air = r.airMs > 0
  const badge = r.onlyInAir ? ['air', W.badgeAir] : air ? ['part', W.badgePart] : ['ground', W.badgeGround]
  const fard = r.prayer !== 'sunrise'
  const lines = r.parts.map((p) => {
    let extra = ''
    if (p.kind === 'air') {
      const q = Math.round(qiblaBearing(p.pos))
      extra = `<small>${esc(fill(W.qibla, String(q), compass(q)))}</small>`
    }
    return `<li class="${p.kind}">${esc(partLine(ls, p))}${extra}</li>`
  }).join('')
  const notes = [r.startedBeforeTakeoff ? W.startedEarlier : '', r.endsAfterLanding ? W.continues : ''].filter(Boolean)
  return `<article class="card pc ${badge[0]}" style="--pc:${COLORS[r.prayer]}">
    <h3>${esc(W.names[r.prayer])} <span class="badge ${badge[0]}">${esc(badge[1])}</span></h3>
    <p class="when"><b>${esc(W.begins)}</b> ${esc(whereClock(ls, r.startMs))}<br><b>${esc(W.ends)}</b> ${esc(whereClock(ls, r.endMs))}</p>
    ${fard ? '' : `<p class="note">${esc(W.noFard)}</p>`}
    <ul>${lines}</ul>${notes.length ? `<p class="note">${esc(notes.join(' · '))}</p>` : ''}
  </article>`
}

function show(scroll: boolean) {
  const err = root.querySelector<HTMLElement>('#err')!
  const out = root.querySelector<HTMLElement>('#out')!
  const read = readLegs()
  if ('error' in read) { err.textContent = read.error; err.hidden = false; out.innerHTML = ''; return }
  err.hidden = true
  const ls = read.legs
  const plan = planJourney(ls)
  const total = plan.arriveMs - plan.departMs
  const steps = stepsOf(ls, plan)
  const lm = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})/.exec(leaveText)
  const leaveMs = lm ? zonedTime(+lm[1], +lm[2], +lm[3], +lm[4], +lm[5], 0, ls[0].from.tz) : undefined
  const tp = travelPlan(ls, { ...opts, leaveMs })
  out.innerHTML = `<section class="res">
    <div class="hero" id="hero" aria-live="off">${heroHtml(ls, tp, Date.now())}</div>
    <p class="sum">${esc(fill(W.summary, dur(plan.airMs), dur(total)))}</p>
    <div class="mapbox"><h2>${esc(W.mapH)}</h2><div class="map" id="rmap"></div><p class="note">${esc(W.mapNote)}</p></div>
    <h2>${esc(W.picH)}</h2>${picture(ls, plan.runs, plan.departMs, plan.arriveMs)}
    <h2>${esc(W.prayersH)}</h2>${plan.runs.map((r) => card(ls, r)).join('')}
    <div class="row noprint"><button type="button" class="btn o" id="pr">${esc(W.print)}</button><button type="button" class="btn o" id="cp">${esc(W.copy)}</button></div>
    <div class="card"><h2>${esc(W.travelH)}</h2><p>${esc(W.planNote)}</p><p>${esc(W.travelP)}</p>${opts.jamak ? '' : `<p>${esc(W.noJoinHanafi)}</p>`}<p>${esc(fill(W.settleNote, opts.jamak ? '3' : '15'))}</p></div>
    <div class="card"><h2>${esc(W.estimateH)}</h2><p>${esc(W.estimateP)}</p></div>
    <div class="card cta"><h2>${esc(W.appH)}</h2><p>${esc(W.appP)}</p><a class="btn" href="${esc(document.body.dataset.app ?? '/app/')}">${esc(W.appBtn)}</a></div>
  </section>`
  root.querySelector<HTMLElement>('#pre')!.hidden = true
  drawMapInto(out.querySelector<HTMLElement>('#rmap')!, ls, steps)
  clearInterval(tick)
  let shownNext = nextIndex(tp.items, Date.now())
  tick = window.setInterval(() => {
    const hero = document.getElementById('hero')
    if (!hero) { clearInterval(tick); return }
    const now = Date.now()
    const n = nextIndex(tp.items, now)
    const c = hero.querySelector<HTMLElement>('#cd')
    if (n !== shownNext || (c && Number(c.dataset.at) <= now)) { shownNext = n; hero.innerHTML = heroHtml(ls, tp, now) }
    else if (c) c.textContent = cdText(Number(c.dataset.at) - now, c.dataset.b === '1')
  }, 30000)
  out.querySelector('#pr')!.addEventListener('click', () => window.print())
  out.querySelector('#cp')!.addEventListener('click', async (e) => {
    const b = e.currentTarget as HTMLButtonElement
    try { await navigator.clipboard.writeText(location.href); b.textContent = W.copied } catch { b.textContent = location.href }
  })
  try { history.replaceState(null, '', '#p=' + encodeURIComponent(JSON.stringify(legs.map((l) => [l.from!.id, l.to!.id, l.depart, l.arrive]))) + `&o=${opts.jamak ? 'j' : 'h'}${opts.from === 'leave' ? 'l' : 't'}${opts.from === 'leave' && leaveText ? '&l=' + encodeURIComponent(leaveText) : ''}`) } catch { /* ignore */ }
  if (scroll) out.scrollIntoView({ behavior: 'smooth', block: 'start' })
}

// ---- start -------------------------------------------------------------------------------------------------------------
function restore() {
  const m = /^#p=([^&]+)(?:&o=([jh])([lt]))?(?:&l=(.+))?$/.exec(location.hash)
  if (m?.[2]) opts = { jamak: m[2] === 'j', from: m[3] === 'l' ? 'leave' : 'takeoff' }
  if (m?.[4]) { try { leaveText = decodeURIComponent(m[4]) } catch { /* ignore */ } }
  if (!m) return false
  try {
    const rows = JSON.parse(decodeURIComponent(m[1])) as [string, string, string, string][]
    if (!Array.isArray(rows) || !rows.length || rows.length > MAXLEGS) return false
    const next: LegState[] = rows.map(([a, b, d, e]) => ({ from: byId.get(String(a)) ?? null, to: byId.get(String(b)) ?? null, depart: String(d), arrive: String(e) }))
    if (next.some((l) => !l.from || !l.to)) return false
    legs = next
    chain()
    return true
  } catch { return false }
}
document.querySelectorAll<HTMLElement>('[data-ex]').forEach((b) => b.addEventListener('click', example))
const restored = restore()
render()
if (restored) show(false)
