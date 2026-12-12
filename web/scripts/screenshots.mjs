// Screenshots of every screen at iPhone size, with a fixed place (Pasir Ris,
// Singapore) and a fixed clock, like the iOS app's CI screenshots.
//
//   npm run build && node scripts/screenshots.mjs [outDir]
//
// Serves dist/ itself. Official MUIS times come from the app's calendar feed;
// set FEED_FILE to a local copy of sg-muis.ics to work offline. Masjid search
// is answered from scripts/fixtures/overpass-pasir-ris.json so it is repeatable.
import { createServer } from 'node:http'
import { existsSync, mkdirSync, readFileSync, statSync } from 'node:fs'
import { extname, join, resolve } from 'node:path'
import { chromium } from 'playwright'

const root = resolve(new URL('..', import.meta.url).pathname)
const dist = join(root, 'dist')
const out = resolve(process.argv[2] ?? join(root, 'docs/screenshots'))
const base = '/PrayerTimesAsia/'
mkdirSync(out, { recursive: true })

const types = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.png': 'image/png', '.svg': 'image/svg+xml',
  '.webmanifest': 'application/manifest+json', '.woff2': 'font/woff2', '.woff': 'font/woff', '.json': 'application/json' }
const server = createServer((req, res) => {
  let path = decodeURIComponent(new URL(req.url, 'http://x').pathname)
  if (!path.startsWith(base)) { res.writeHead(302, { location: base }); return res.end() }
  path = path.slice(base.length) || 'index.html'
  let file = join(dist, path)
  if (!existsSync(file) || statSync(file).isDirectory()) file = join(dist, 'index.html')
  res.writeHead(200, { 'content-type': types[extname(file)] ?? 'application/octet-stream' })
  res.end(readFileSync(file))
}).listen(0)
const port = server.address().port
const origin = `http://127.0.0.1:${port}${base}`

const NIGHT = '2026-10-25T00:49:00+08:00'
const DAY = '2026-10-25T13:35:00+08:00'

const shots = [
  ['04-centre-night', { style: 'centre', appearance: 'dark', now: NIGHT }],
  ['05-centre-day', { style: 'centre', appearance: 'system', now: DAY }],
  ['08-sunpath-night', { style: 'sunPath', appearance: 'dark', now: NIGHT }],
  ['09-sunpath-day', { style: 'sunPath', appearance: 'system', now: DAY }],
  ['09b-gold-night', { style: 'gold', appearance: 'dark', now: NIGHT }],
  ['09c-gold-day', { style: 'gold', appearance: 'light', now: DAY }],
  ['10-bands-night', { style: 'bands', appearance: 'dark', now: NIGHT }],
  ['11-bands-day-more', { style: 'bands', appearance: 'system', now: DAY, more: '1' }],
  ['12-auto-soft-night', { style: 'centre', appearance: 'system', now: NIGHT }],
  ['13-light-night', { style: 'centre', appearance: 'light', now: NIGHT }],
  ['14-qibla-aligned', { tab: 'qibla', appearance: 'dark', now: NIGHT, aligned: '1' }],
  ['15-qibla-day', { tab: 'qibla', appearance: 'system', now: DAY }],
  ['16-falak-night', { tab: 'falak', appearance: 'dark', now: NIGHT }],
  ['17-falak-day', { tab: 'falak', appearance: 'system', now: DAY }],
  // Falak for everyone: the sky slider and its Then, Now and Why parts, and shadow steps.
  ['17b-falak-asr', { tab: 'falak', appearance: 'dark', now: '2026-10-25T16:30:00+08:00' }],
  ['17c-falak-then', { tab: 'falak', appearance: 'dark', now: DAY }, (p) => p.click('.falak2 .segmented button:nth-child(2)')],
  ['17d-falak-now', { tab: 'falak', appearance: 'dark', now: DAY }, (p) => p.click('.falak2 .segmented button:nth-child(3)')],
  ['17e-falak-why', { tab: 'falak', appearance: 'system', now: DAY }, (p) => p.click('.falak2 .segmented button:nth-child(4)')],
  ['17f-shadow-steps', { tab: 'falak', appearance: 'dark', now: DAY }, (p) => p.click('.falak-tools .item:first-child')],
  ['18-masjid', { tab: 'masjid', appearance: 'dark', now: NIGHT }],
  ['19-settings', { tab: 'settings', appearance: 'dark', now: NIGHT }],
  ['20-settings-makers', { tab: 'settings', appearance: 'dark', now: NIGHT, settings: 'makers' }],
  ['21-visitor-kl', { demo: 'visitor', style: 'centre', appearance: 'dark', now: NIGHT }],
  ['22-travel-hanoi', { demo: 'travel', style: 'centre', appearance: 'dark', now: NIGHT }],
  ['23-masjid-about', { tab: 'masjid', appearance: 'dark', now: NIGHT }, (p) => p.click('button[aria-label="Our story and Barakah Picks"]')],
  ['24-source-sheet', { style: 'centre', appearance: 'dark', now: NIGHT }, (p) => p.click('.source-line')],
  ['25-calendar-sheet', { style: 'centre', appearance: 'dark', now: NIGHT }, (p) => p.click('.day-nav-main')],
  ['26-places-sheet', { style: 'centre', appearance: 'dark', now: NIGHT }, async (p) => { await p.click('.place-chip'); await p.fill('input[type=search]', 'ku') }],
  ['27-settings-looks', { style: 'centre', appearance: 'dark', now: NIGHT, tab: 'settings' }],
  ['27b-tracker', { style: 'centre', appearance: 'dark', now: NIGHT }, (p) => p.click('.streak-btn')],
  ['29-your-masjid-link', { style: 'centre', appearance: 'dark', now: NIGHT, masjid: 'link' }],
  ['30-jamaah-countdown', { style: 'centre', appearance: 'system', now: '2026-10-25T12:57:00+08:00', masjid: 'on' }],
  ['31-masjid-yours', { tab: 'masjid', appearance: 'dark', now: NIGHT, masjid: 'on' }],
  ['32-wake-up', { style: 'centre', appearance: 'dark', now: NIGHT }, async (p) => {
    await p.click('button[aria-label^="Alerts and alarms"]'); await p.waitForTimeout(400)
      await p.click('.sheet [data-topic="alerts"]'); await p.waitForTimeout(300)
    await p.click('.sheet .mode-switch[aria-label="Subuh"] .mode-alarm'); await p.waitForTimeout(200)
    await p.click('.sheet .mode-switch[aria-label="Maghrib"] .mode-notify'); await p.waitForTimeout(200)
  }],
  ['33-wake-chip', { style: 'centre', appearance: 'dark', now: NIGHT }, async (p) => {
    await p.click('button[aria-label^="Alerts and alarms"]'); await p.waitForTimeout(400)
      await p.click('.sheet [data-topic="alerts"]'); await p.waitForTimeout(300)
    await p.click('.sheet .mode-switch[aria-label="Subuh"] .mode-alarm'); await p.click('.sheet .done')
  }],
  ['38-prayer-alarms', { style: 'centre', appearance: 'dark', now: NIGHT }, async (p) => {
    await p.click('button[aria-label^="Alerts and alarms"]'); await p.waitForTimeout(400)
      await p.click('.sheet [data-topic="alerts"]'); await p.waitForTimeout(300)
    await p.click('.sheet .mode-switch[aria-label="Asar"] .mode-alarm'); await p.waitForTimeout(200)
    await p.click('.sheet .mode-chip[aria-label^="Asar"]'); await p.waitForTimeout(300)
    await p.click('text=10 min after'); await p.waitForTimeout(300)
  }],
  ['34-time-left-subuh', { style: 'sunpath', appearance: 'system', now: '2026-10-25T06:45:00+08:00', tracker: 'on' }],
  ['35-simple-day', { style: 'simple', appearance: 'system', now: DAY, tracker: 'on' }],
  ['35b-simple-more', { style: 'simple', appearance: 'dark', now: DAY }, async (p) => { await p.click('.simple-page .more-link'); await p.waitForTimeout(300); await p.evaluate(() => document.querySelector('.simple-page .more-link')?.scrollIntoView()) }],
  ['36-simple-night-large', { style: 'simple', appearance: 'dark', now: '2026-10-25T22:10:00+08:00', large: '1' }],
  ['37-settings-quiet', { tab: 'settings', appearance: 'dark', now: NIGHT }, (p) => p.evaluate(() => document.querySelector('h2.group-title:nth-of-type(n)') && [...document.querySelectorAll('h2.group-title')].find((h) => h.textContent === 'Alerts and alarms')?.scrollIntoView())],
  // Ramadan 1448 on its real dates (1 Ramadan 9 Feb 2027 in Singapore), for the website's Ramadan page.
  ['39-ramadan-berbuka', { style: 'centre', appearance: 'dark', now: '2027-02-20T17:40:00+08:00', season: 'ramadan', preview: 'off', alerts: 'on' }],
  ['40-ramadan-sheet', { style: 'centre', appearance: 'dark', now: '2027-02-20T17:40:00+08:00', season: 'ramadan', preview: 'off', alerts: 'on' }, (p) => p.click('.season-main, button.season-card')],
  ['41-ramadan-sahur', { style: 'centre', appearance: 'dark', now: '2027-02-20T04:50:00+08:00', season: 'ramadan', preview: 'off', alerts: 'on' }],
  ['42-syawal-sheet', { style: 'centre', appearance: 'system', now: '2027-03-17T10:00:00+08:00', season: 'syawal', preview: 'off', alerts: 'on' }, (p) => p.click('.season-main, button.season-card')],
  ['43-ramadan-fasts', { style: 'centre', appearance: 'dark', now: '2027-02-20T17:40:00+08:00', season: 'ramadan', preview: 'off', alerts: 'on' }, async (p) => {
    await p.click('.season-main'); await p.waitForTimeout(500)
    await p.evaluate(() => [...document.querySelectorAll('.sheet h2, .sheet h3')].find((h) => /Your fasts/.test(h.textContent ?? ''))?.scrollIntoView({ block: 'center' }))
  }],
  ['44-sahur-alarm', { style: 'centre', appearance: 'dark', now: '2027-02-20T21:30:00+08:00', season: 'ramadan', preview: 'off', alerts: 'on' }, async (p) => {
    await p.click('button[aria-label^="Alerts and alarms"]'); await p.waitForTimeout(400)
      await p.click('.sheet [data-topic="alerts"]'); await p.waitForTimeout(300)
    await p.click('.sheet [aria-label="Sahur alarm"]'); await p.waitForTimeout(300)
    await p.evaluate(() => [...document.querySelectorAll('.sheet *')].find((h) => h.textContent === 'Sahur alarm')?.scrollIntoView({ block: 'center' }))
  }],
  // Alerts and alarms: the time and Change under a prayer, its page, and the Ramadan switches in plain words.
  ['49-alert-change', { style: 'centre', appearance: 'dark', now: NIGHT }, async (p) => {
    await p.click('button[aria-label^="Alerts and alarms"]'); await p.waitForTimeout(400)
    await p.click('.sheet [data-topic="alerts"]'); await p.waitForTimeout(300)
    await p.click('.sheet .mode-switch[aria-label="Fajr"] .mode-alarm'); await p.waitForTimeout(200)
    await p.click('.sheet .mode-chip[aria-label^="Fajr"]'); await p.waitForTimeout(400)
  }],
  ['49b-alert-list', { style: 'centre', appearance: 'dark', now: NIGHT }, async (p) => {
    await p.click('button[aria-label^="Alerts and alarms"]'); await p.waitForTimeout(400)
    await p.click('.sheet [data-topic="alerts"]'); await p.waitForTimeout(300)
    await p.click('.sheet .mode-switch[aria-label="Fajr"] .mode-alarm'); await p.waitForTimeout(200)
    await p.click('.sheet .mode-switch[aria-label="Dhuhr"] .mode-notify'); await p.waitForTimeout(200)
  }],
  ['50-alert-extras', { style: 'centre', appearance: 'dark', now: NIGHT }, async (p) => {
    await p.click('button[aria-label^="Alerts and alarms"]'); await p.waitForTimeout(400)
    await p.click('.sheet [data-topic="ramadan"]'); await p.waitForTimeout(300)
    await p.evaluate(() => document.getElementById('demo-extras')?.scrollIntoView({ block: 'start' }))
  }],
  // Hijri calendar: tap the date on the Prayer screen.
  ['45-hijri-calendar', { style: 'centre', appearance: 'dark', now: '2026-11-19T21:00:00+08:00' }, (p) => p.click('.day-nav-main')],
  ['46-hijri-calendar-day', { style: 'centre', appearance: 'system', now: '2026-11-19T13:00:00+08:00' }, async (p) => {
    await p.click('.day-nav-main'); await p.waitForTimeout(400); await p.click('.hcal-next'); await p.waitForTimeout(200); await p.click('.hcal-next'); await p.waitForTimeout(300)
    await p.click('.hcal-row')
  }],
  ['47-hijri-calendar-malay', { style: 'centre', appearance: 'dark', now: '2026-11-19T21:00:00+08:00', naming: 'malay' }, async (p) => {
    await p.click('.day-nav-main'); await p.waitForTimeout(400); for (let i = 0; i < 5; i++) { await p.click('.hcal-prev'); await p.waitForTimeout(150) }
  }],
  ['48-hijri-calendar-zulhijjah', { style: 'centre', appearance: 'dark', now: '2026-11-19T21:00:00+08:00' }, async (p) => {
    await p.click('.day-nav-main'); await p.waitForTimeout(400); for (let i = 0; i < 6; i++) { await p.click('.hcal-next'); await p.waitForTimeout(150) }
  }],
  ['28-journey', { demo: 'travel', style: 'centre', appearance: 'dark', now: NIGHT }, (p) => p.click('button[aria-label^="Musafir"]')],
]

// Alerts redesign (slice 3): Azan, Notification, Alarm per prayer in the five looks, light and dark.
for (const style of ['centre', 'sunPath', 'bands', 'simple', 'gold']) {
  for (const appearance of ['light', 'dark']) {
    shots.push([`50-alerts-${style}-${appearance}`, { style, appearance, now: NIGHT }, async (p) => {
      await p.click('button[aria-label^="Alerts and alarms"]'); await p.waitForTimeout(400)
      await p.click('.sheet [data-topic="alerts"]'); await p.waitForTimeout(300)
      await p.click('.sheet .mode-pick[aria-label^="Fajr"]'); await p.waitForTimeout(200)
      await p.click('.choice-sheet [role=radio]:nth-child(2)'); await p.click('.choice-done'); await p.waitForTimeout(200)
      await p.click('.sheet .mode-pick[aria-label^="Asr"]'); await p.waitForTimeout(200)
      await p.click('.choice-sheet [role=radio]:nth-child(3)'); await p.click('.choice-done'); await p.waitForTimeout(200)
      await p.evaluate(() => [...document.querySelectorAll('.sheet h2.group-title')].find((h) => /each prayer|Every prayer|Setiap/i.test(h.textContent ?? ''))?.scrollIntoView())
    }])
    shots.push([`52-alerts-sheet-${style}-${appearance}`, { style, appearance, now: NIGHT }, async (p) => {
      await p.click('button[aria-label^="Alerts and alarms"]'); await p.waitForTimeout(400)
      await p.click('.sheet [data-topic="alerts"]'); await p.waitForTimeout(300)
      await p.click('.sheet .mode-pick[aria-label^="Asr"]'); await p.waitForTimeout(500)
    }])
    shots.push([`51-alerts-prayer-${style}-${appearance}`, { style, appearance, now: NIGHT }, async (p) => {
      await p.click('button[aria-label^="Alerts and alarms"]'); await p.waitForTimeout(400)
      await p.click('.sheet [data-topic="alerts"]'); await p.waitForTimeout(300)
      await p.click('.sheet .mode-chip, .sheet .mode-row-name'); await p.waitForTimeout(400)
    }])
  }
}

const feed = process.env.FEED_FILE && existsSync(process.env.FEED_FILE) ? readFileSync(process.env.FEED_FILE, 'utf8') : null
const overpass = readFileSync(join(root, 'scripts/fixtures/overpass-pasir-ris.json'), 'utf8')

const browser = await chromium.launch(process.env.CHROMIUM_PATH ? { executablePath: process.env.CHROMIUM_PATH } : {})
// ANDROID=1: Android phone size (the website's Android frames are a little taller).
const android = process.env.ANDROID === '1'
const context = await browser.newContext({
  viewport: android ? { width: 412, height: 920 } : { width: 393, height: 852 }, deviceScaleFactor: 3, isMobile: true, hasTouch: true,
  locale: 'en-US', timezoneId: 'Asia/Singapore', colorScheme: 'dark',
  userAgent: android
    ? 'Mozilla/5.0 (Linux; Android 15; Pixel 9) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Mobile Safari/537.36'
    : 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1',
})
await context.route(/data\.gov\.sg|e-solat|myquran/, (r) => r.abort())
await context.route(/raw\.githubusercontent\.com\/aarif86\/PrayerTimesAsia\/feeds\/sg-muis\.ics/, (r) =>
  feed ? r.fulfill({ status: 200, contentType: 'text/plain', body: feed, headers: { 'access-control-allow-origin': '*' } }) : r.continue())
await context.route(/PrayerTimesAsia\/masjids\//, (r) => r.fulfill({ status: 404, body: '' }))
await context.route(/overpass/, (r) => r.fulfill({ status: 200, contentType: 'application/json', body: overpass, headers: { 'access-control-allow-origin': '*' } }))
if (process.env.OFFLINE_TILES) await context.route(/tile\.openstreetmap\.org/, (r) => r.abort())

const only = process.env.ONLY ? new RegExp(process.env.ONLY) : null
for (const [name, params, action] of shots) {
  if (only && !only.test(name)) continue
  const q = new URLSearchParams({ demo: params.demo ?? '1', ...params })
  q.delete('demo'); q.set('demo', params.demo ?? '1')
  const page = await context.newPage()
  await page.goto(`${origin}?${q}`, { waitUntil: 'networkidle' })
  await page.evaluate(() => document.fonts.ready)
  await page.waitForTimeout(name.includes('masjid') ? 2500 : name.includes('qibla-day') ? 3200 : 900)
  if (action) { await action(page); await page.waitForTimeout(700) }
  await page.screenshot({ path: join(out, `${name}.png`) })
  await page.close()
  console.log('saved', name)
}
await browser.close()
server.close()
