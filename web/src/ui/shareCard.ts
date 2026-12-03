import { store } from '../services/store'
import { addDays, type CivilDay } from '../core/season'
import { appLocale, tr, type AppWordKey } from '../core/appWords'
import { wordsFor } from '../core/ramadanWords'

/**
 * Pictures people send to family and group chats: this week's Imsak and iftar
 * times for their city, and an Eid card, in the app's language. Drawn on the phone;
 * nothing is uploaded.
 */

const W = 1080

function base(h: number, top: string, bottom: string): { canvas: HTMLCanvasElement; g: CanvasRenderingContext2D } {
  const canvas = document.createElement('canvas')
  canvas.width = W
  canvas.height = h
  const g = canvas.getContext('2d')!
  const grad = g.createLinearGradient(0, 0, 0, h)
  grad.addColorStop(0, top)
  grad.addColorStop(1, bottom)
  g.fillStyle = grad
  g.fillRect(0, 0, W, h)
  return { canvas, g }
}

function crescent(g: CanvasRenderingContext2D, x: number, y: number, r: number, colour: string, bg: string) {
  g.fillStyle = colour
  g.beginPath(); g.arc(x, y, r, 0, Math.PI * 2); g.fill()
  g.fillStyle = bg
  g.beginPath(); g.arc(x + r * 0.42, y - r * 0.18, r * 0.86, 0, Math.PI * 2); g.fill()
}

function footer(g: CanvasRenderingContext2D, h: number) {
  g.fillStyle = 'rgba(255,255,255,0.7)'
  g.font = '500 30px Inter, system-ui, sans-serif'
  g.textAlign = 'center'
  g.fillText('Prayer Times Asia · prayertimes.asia', W / 2, h - 60)
}

const dayName = (d: CivilDay) => new Intl.DateTimeFormat(appLocale(), { weekday: 'short', day: 'numeric', month: 'short', timeZone: 'UTC' })
  .format(new Date(Date.UTC(d.year, d.month - 1, d.day))).replace(',', '')

/** Seven days of Imsak and Berbuka from today (Ramadan days only). */
export function weekCard(now: number): HTMLCanvasElement | null {
  const today = store.civil(now)
  const rows: { label: string; hijri: number; imsak: string; berbuka: string }[] = []
  for (let i = 0; i < 7; i++) {
    const g = addDays(today, i)
    const h = store.hijriOfCivil(g)
    if (h.month !== 9) continue
    const day = store.dayOfCivil(g)
    if (!day) continue
    rows.push({ label: dayName(g), hijri: h.day, imsak: store.formatted(store.imsak(day)), berbuka: store.formatted(day.times.maghrib) })
  }
  if (!rows.length) return null
  const h = 520 + rows.length * 120
  const t = wordsFor(store.appLang)
  const { canvas, g } = base(h, '#101a4a', '#3a1f5c')
  crescent(g, W - 150, 150, 70, '#f3c969', '#16204f')
  g.textAlign = 'left'
  g.fillStyle = '#f3c969'
  g.font = '700 44px Inter, system-ui, sans-serif'
  g.fillText('Ramadan Kareem', 80, 130)
  g.fillStyle = '#fff'
  g.font = '700 68px Inter, system-ui, sans-serif'
  g.fillText(store.activePlace?.name ?? '', 80, 220)
  g.fillStyle = 'rgba(255,255,255,0.75)'
  g.font = '500 34px Inter, system-ui, sans-serif'
  g.fillText(t('weekCardTitle'), 80, 280)
  g.font = '700 30px Inter, system-ui, sans-serif'
  g.fillStyle = 'rgba(255,255,255,0.6)'
  g.fillText(t('weekCardDay').toLocaleUpperCase(appLocale()), 80, 370)
  g.textAlign = 'right'
  g.fillText(t('imsak').toLocaleUpperCase(appLocale()), 760, 370)
  g.fillText(t('berbuka').toLocaleUpperCase(appLocale()), 1000, 370)
  rows.forEach((r, i) => {
    const y = 460 + i * 120
    g.fillStyle = i % 2 ? 'rgba(255,255,255,0.04)' : 'rgba(255,255,255,0.09)'
    g.fillRect(50, y - 75, W - 100, 108)
    g.textAlign = 'left'
    g.fillStyle = '#fff'
    g.font = '600 40px Inter, system-ui, sans-serif'
    g.fillText(r.label, 80, y)
    g.fillStyle = 'rgba(255,255,255,0.6)'
    g.font = '500 28px Inter, system-ui, sans-serif'
    g.fillText(`${r.hijri} ${t('ramadan')}`, 80, y + 34 - 4)
    g.textAlign = 'right'
    g.fillStyle = '#fff'
    g.font = '600 46px Inter, system-ui, sans-serif'
    g.fillText(r.imsak, 760, y + 10)
    g.fillStyle = '#f3c969'
    g.fillText(r.berbuka, 1000, y + 10)
  })
  g.textAlign = 'center'
  g.fillStyle = 'rgba(255,255,255,0.6)'
  g.font = '500 26px Inter, system-ui, sans-serif'
  g.fillText(t('weekCardFollow'), W / 2, h - 110)
  footer(g, h)
  return canvas
}

/** A simple Eid card with the sender's own words. English says Eid Mubarak, Malay and Indonesian keep their own greeting. */
export function rayaCard(fromName: string): HTMLCanvasElement {
  const h = 1350
  const t = wordsFor(store.appLang)
  const { canvas, g } = base(h, '#0f3d2e', '#1f6b4f')
  // Ketupat lattice in the corners.
  g.strokeStyle = 'rgba(243,201,105,0.35)'
  g.lineWidth = 6
  for (const [cx, cy] of [[140, 160], [W - 140, 160], [140, h - 260], [W - 140, h - 260]]) {
    g.save(); g.translate(cx, cy); g.rotate(Math.PI / 4)
    for (let i = -2; i <= 2; i++) { g.beginPath(); g.moveTo(i * 18, -45); g.lineTo(i * 18, 45); g.stroke(); g.beginPath(); g.moveTo(-45, i * 18); g.lineTo(45, i * 18); g.stroke() }
    g.restore()
  }
  crescent(g, W / 2, 330, 110, '#f3c969', '#145a42')
  g.textAlign = 'center'
  g.fillStyle = '#f3c969'
  g.font = '700 84px Inter, system-ui, sans-serif'
  // Two lines when the greeting is too wide for one ("Selamat Hari Raya / Aidilfitri").
  const title = t('rayaCardTitle')
  const words = title.split(' ')
  let lines = [title]
  if (g.measureText(title).width > W - 160 && words.length > 1) {
    let best = 1
    for (let i = 1; i < words.length; i++) if (g.measureText(words.slice(0, i).join(' ')).width <= W - 160) best = i
    lines = [words.slice(0, best).join(' '), words.slice(best).join(' ')]
  }
  lines.forEach((l, i) => g.fillText(l, W / 2, (lines.length > 1 ? 620 : 670) + i * 100))
  g.fillStyle = '#fff'
  g.font = '500 44px Inter, system-ui, sans-serif'
  g.fillText(t('maafZahirBatin').replace(/\.$/, ''), W / 2, 820)
  g.font = '500 34px Inter, system-ui, sans-serif'
  g.fillStyle = 'rgba(255,255,255,0.8)'
  g.fillText('Taqabbalallahu minna wa minkum', W / 2, 890)
  if (fromName.trim()) {
    g.fillStyle = '#fff'
    g.font = '600 44px Inter, system-ui, sans-serif'
    g.fillText(t('rayaCardFrom', { name: fromName.trim().slice(0, 40) }), W / 2, 1040)
  }
  footer(g, h)
  return canvas
}

/** Shares the picture where the browser can, otherwise saves it. */
export async function sharePicture(canvas: HTMLCanvasElement, name: string, text: string): Promise<'shared' | 'saved' | 'cancelled'> {
  const blob = await new Promise<Blob | null>((r) => canvas.toBlob(r, 'image/png'))
  if (!blob) return 'cancelled'
  const file = new File([blob], `${name}.png`, { type: 'image/png' })
  const nav = navigator as Navigator & { canShare?: (d: ShareData) => boolean }
  try {
    if (nav.share && nav.canShare?.({ files: [file] })) { await nav.share({ files: [file], text }); return 'shared' }
  } catch { /* cancelled, or not allowed: save instead */ return 'cancelled' }
  const a = document.createElement('a')
  a.href = URL.createObjectURL(blob)
  a.download = file.name
  document.body.appendChild(a)
  a.click()
  a.remove()
  setTimeout(() => URL.revokeObjectURL(a.href), 5000)
  return 'saved'
}

// MARK: Share your rug
//
// The card for a happy moment: a finished rug, an earned Ramadan rug, or 30 or 100 days. Navy and
// gold, the rug large, no name, no city, no dates, no points. Drawn on the phone from the rug picture
// and a few fixed lines, and it only leaves when the person taps Share.

const NAVY = '#151a45'
const GOLD = '#e2b65a'

export interface RugCardInput {
  kind: 'rug' | 'ramadan' | 'days'
  /** Address of the rug picture. */
  rugUrl: string
  rugName: string
  /** 30 or 100 for the days card. */
  days?: number
  /** Hijri year for the Ramadan card. */
  year?: string
  /** Threads in one rug, for the finished card. */
  threads?: number
}

function loadImage(url: string): Promise<HTMLImageElement> {
  return new Promise((resolve, reject) => {
    const img = new Image()
    img.onload = () => resolve(img)
    img.onerror = () => reject(new Error('rug picture'))
    img.src = url
  })
}

/** Centred text that wraps to the width; returns the next y. */
function wrapped(g: CanvasRenderingContext2D, text: string, y: number, lineHeight: number, maxWidth: number): number {
  const words = text.split(' ')
  let line = ''
  const lines: string[] = []
  for (const w of words) {
    const test = line ? `${line} ${w}` : w
    if (line && g.measureText(test).width > maxWidth) { lines.push(line); line = w } else line = test
  }
  if (line) lines.push(line)
  lines.forEach((l, i) => g.fillText(l, W / 2, y + i * lineHeight))
  return y + lines.length * lineHeight
}

function kicker(g: CanvasRenderingContext2D, text: string, y: number) {
  g.fillStyle = GOLD
  g.font = '700 26px Inter, system-ui, sans-serif'
  ;(g as CanvasRenderingContext2D & { letterSpacing?: string }).letterSpacing = '5px'
  g.fillText(text.toUpperCase(), W / 2, y)
  ;(g as CanvasRenderingContext2D & { letterSpacing?: string }).letterSpacing = '0px'
}

function rugPicture(g: CanvasRenderingContext2D, img: HTMLImageElement, cx: number, top: number, height: number) {
  const w = Math.round(height * (img.naturalWidth / img.naturalHeight))
  const x = Math.round(cx - w / 2)
  g.save()
  g.shadowColor = 'rgba(0,0,0,0.55)'
  g.shadowBlur = 60
  g.shadowOffsetY = 26
  g.fillStyle = NAVY
  g.fillRect(x, top, w, height)
  g.restore()
  g.strokeStyle = 'rgba(226,182,90,0.35)'
  g.lineWidth = 3
  g.strokeRect(x - 6, top - 6, w + 12, height + 12)
  g.drawImage(img, x, top, w, height)
}

/** The picture to share. Wording comes from the app's language. */
export async function rugShareCard(i: RugCardInput): Promise<HTMLCanvasElement> {
  const t = (key: string, args?: Record<string, string | number>) => tr(key as AppWordKey, args)
  const img = await loadImage(i.rugUrl)
  const h = 1350
  const { canvas, g } = base(h, '#262b5e', '#0d1030')
  const grad = g.createRadialGradient(W / 2, 420, 60, W / 2, 420, 900)
  grad.addColorStop(0, '#262b5e'); grad.addColorStop(0.6, NAVY); grad.addColorStop(1, '#0d1030')
  g.fillStyle = grad; g.fillRect(0, 0, W, h)
  g.textAlign = 'center'
  const kick = i.kind === 'rug' ? t('share.cardKickerRug') : i.kind === 'ramadan' ? t('share.cardKickerRamadan', { year: i.year ?? '' }) : t('share.cardKickerDays')
  const head = i.kind === 'rug' ? t('share.cardHeadRug') : i.kind === 'ramadan' ? t('share.cardHeadRamadan') : t('share.cardHeadDays', { n: i.days ?? 30 })
  const sub = i.kind === 'rug' ? i.rugName : i.kind === 'ramadan' ? t('share.cardSubRamadan') : t('share.cardSubDays', { name: i.rugName })
  kicker(g, kick, 116)
  g.fillStyle = '#fff'
  g.font = `800 ${head.length > 26 ? 58 : 66}px Inter, system-ui, sans-serif`
  let y = wrapped(g, head, 196, 74, W - 140)
  g.fillStyle = '#cfd2ee'
  g.font = '400 34px Inter, system-ui, sans-serif'
  y = wrapped(g, sub, y + 6, 44, W - 160)
  const rugTop = Math.max(y + 36, 390)
  const rugH = 640
  if (i.kind === 'days') {
    rugPicture(g, img, W / 2 + 170, rugTop, rugH - 70)
    const cx = 250, cy = rugTop + (rugH - 70) / 2
    g.lineWidth = 16; g.lineCap = 'round'
    g.strokeStyle = '#2d3266'; g.beginPath(); g.arc(cx, cy, 98, 0, Math.PI * 2); g.stroke()
    g.strokeStyle = GOLD; g.beginPath(); g.arc(cx, cy, 98, -Math.PI / 2, Math.PI * 0.7); g.stroke()
    g.fillStyle = '#fff'; g.font = '800 88px Inter, system-ui, sans-serif'; g.fillText(String(i.days ?? 30), cx, cy + 30)
    g.fillStyle = '#cfd2ee'
    g.font = '400 28px Inter, system-ui, sans-serif'
    g.fillText(t('share.cardRest'), W / 2, rugTop + rugH - 70 + 64)
  } else {
    rugPicture(g, img, W / 2, rugTop, rugH)
    if (i.kind === 'rug') {
      const bw = 560, bx = (W - bw) / 2, by = rugTop + rugH + 38
      g.fillStyle = '#2d3266'; g.beginPath(); g.roundRect(bx, by, bw, 16, 8); g.fill()
      g.fillStyle = GOLD; g.beginPath(); g.roundRect(bx, by, bw, 16, 8); g.fill()
      g.fillStyle = '#cfd2ee'; g.font = '400 28px Inter, system-ui, sans-serif'
      g.fillText(t('share.cardThreads', { n: i.threads ?? 150, t: i.threads ?? 150 }), W / 2, by + 62)
    } else {
      g.fillStyle = GOLD; g.font = '500 30px Inter, system-ui, sans-serif'
      g.fillText(t('share.cardMubarak'), W / 2, rugTop + rugH + 60)
    }
  }
  g.fillStyle = GOLD
  g.font = '700 36px Inter, system-ui, sans-serif'
  g.fillText('#prayertimesasia', W / 2, h - 112)
  g.fillStyle = '#aab0dc'
  g.font = '400 26px Inter, system-ui, sans-serif'
  g.fillText(t('share.cardFoot'), W / 2, h - 66)
  return canvas
}
