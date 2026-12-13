// Real app screens for the quick guide's little moving phone, with where each
// highlighted button sits. Run after npm run build:
//   node scripts/guide-shots.mjs
// Writes src/assets/guide/steps/*.webp and ../data/guide-shots.json, then run
// python3 tools/build_guide_words.py to copy the boxes into the three apps.
import { createServer } from 'node:http'
import { execFileSync } from 'node:child_process'
import { existsSync, mkdirSync, readFileSync, statSync, writeFileSync } from 'node:fs'
import { extname, join, resolve } from 'node:path'
import { chromium } from 'playwright'

const root = resolve(new URL('..', import.meta.url).pathname)
const dist = join(root, 'dist'), base = '/PrayerTimesAsia/'
const outImg = join(root, 'src/assets/guide/steps'), tmp = join(root, 'node_modules/.guide-shots')
mkdirSync(outImg, { recursive: true }); mkdirSync(tmp, { recursive: true })
const types = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.svg': 'image/svg+xml', '.webp': 'image/webp', '.png': 'image/png', '.json': 'application/json', '.woff2': 'font/woff2' }
const server = createServer((req, res) => {
  let path = decodeURIComponent(new URL(req.url, 'http://x').pathname)
  if (!path.startsWith(base)) { res.writeHead(302, { location: base }); return res.end() }
  path = path.slice(base.length) || 'index.html'
  let file = join(dist, path)
  if (existsSync(file) && statSync(file).isDirectory()) file = join(file, 'index.html')
  if (!existsSync(file)) file = join(dist, 'index.html')
  res.writeHead(200, { 'content-type': types[extname(file)] ?? 'application/octet-stream' }); res.end(readFileSync(file))
}).listen(0)
const origin = `http://127.0.0.1:${server.address().port}${base}`

const DAY = '2026-10-25T13:35:00+08:00'
const NIGHT = '2026-10-25T00:49:00+08:00'
const light = { style: 'centre', appearance: 'system', now: DAY }
const dark = { style: 'centre', appearance: 'dark', now: NIGHT }
const tab = (name) => (p) => p.getByRole('button', { name, exact: true })
const scrollTo = (sel) => (p) => p.evaluate((s) => document.querySelector(s)?.scrollIntoView({ block: 'center' }), sel)
const topBtn = (n) => (p) => p.locator('button.round-btn').nth(n)
const openAlerts = (p) => p.locator('button.round-btn').first().click()
const doorAlerts = (p) => p.locator('.sheet [data-topic="alerts"]').click().then(() => p.waitForTimeout(300))
const alertsThen = (more) => async (p) => { await openAlerts(p); await p.waitForTimeout(500); if (more) await more(p) }

/** name: [query, before (what to do first), target (what the finger points at)] */
const SHOTS = {
  // Times
  home: [light, null, (p) => p.locator('.centre-dial').first()],
  home_next: [light, null, (p) => p.getByRole('button', { name: 'Next day' })],
  tomorrow: [light, (p) => p.getByRole('button', { name: 'Next day' }).click(), (p) => p.locator('.day-nav-main')],
  more: [light, scrollTo('.more-link'), (p) => p.locator('.more-link')],
  more_open: [light, async (p) => { await p.locator('.more-link').click(); await p.waitForTimeout(400); await scrollTo('.more-link')(p) }, (p) => p.locator('.more-link')],
  // The top bar and looks
  btn_alarm: [dark, null, topBtn(0)],
  btn_streak: [{ ...dark, tracker: 'on' }, null, (p) => p.locator('button.streak-btn')],
  settings_looks: [{ ...dark, tab: 'settings' }, null, (p) => p.locator('.look-strip')],
  look_gold: [{ style: 'gold', appearance: 'light', now: DAY, tab: 'settings' }, null, (p) => p.locator('.look-tile[aria-checked=true]')],
  look_dark: [{ style: 'bands', appearance: 'dark', now: NIGHT, tab: 'settings' }, null, (p) => p.locator('.look-tile[aria-checked=true]')],
  // Alerts and alarms
  alarm_all: [dark, alertsThen(doorAlerts), (p) => p.locator('.sheet button.item').filter({ hasText: /Set for all|Tetapkan untuk|Atur untuk/ }).first()],
  alarm_each: [dark, alertsThen(doorAlerts), (p) => p.locator('.sheet .mode-block').first()],
  alarm_test: [dark, alertsThen((p) => p.locator('.sheet .check-card').first().click().then(() => p.waitForTimeout(500))), (p) => p.locator('.test-card-btn').first()],
  alarm_early: [dark, alertsThen((p) => p.locator('.sheet button.item').filter({ hasText: /Reminders|Peringatan|Pengingat/ }).first().scrollIntoViewIfNeeded()), (p) => p.locator('.sheet button.item').filter({ hasText: /Reminders|Peringatan|Pengingat/ }).first()],
  // The prayer tracker
  tracker_month: [{ ...dark, tracker: 'month', open: 'tracker' }, scrollTo('.tracker-grid'), (p) => p.locator('.tracker-grid')],
  tracker_catch: [{ ...dark, tracker: 'month', open: 'tracker' }, (p) => p.locator('.log-open').scrollIntoViewIfNeeded(), (p) => p.locator('.log-open')],
  // Qibla, Masjid
  qibla_tab: [dark, null, tab('Qibla')],
  qibla: [{ ...dark, tab: 'qibla', aligned: '1' }, null, (p) => p.locator('svg.ring, .qibla-dial, .qibla svg').first()],
  masjid_tab: [dark, null, tab('Masjid')],
  masjid: [{ ...dark, tab: 'masjid' }, null, (p) => p.locator('.space-row').first()],
  // Travel
  settings_tab: [light, null, tab('Settings')],
  travel_row: [{ ...light, tab: 'settings' }, null, (p) => p.locator('button.nav-item').filter({ hasText: /Prayer times/ }).first()],
  musafir_switch: [{ ...light, tab: 'settings' }, async (p) => { await p.locator('button.nav-item').first().click(); await p.waitForTimeout(500) }, (p) => p.locator('.item:has(.toggle, [role=switch], input[type=checkbox])').first()],
  musafir_line: [{ ...light, demo: 'travel' }, scrollTo('.musafir-chip-open'), (p) => p.locator('.musafir-chip-open')],
  journey: [{ ...light, demo: 'travel' }, (p) => p.locator('.musafir-chip-open').click(), (p) => p.getByText(/You are a traveller|You are a musafir/).first()],
  journey_flight: [{ ...light, demo: 'travel', open: 'journey' }, (p) => p.getByText('Plan my flight prayers').first().scrollIntoViewIfNeeded(), (p) => p.getByText('Plan my flight prayers').first().locator('xpath=../..')],
  flight_form: [{ ...light, demo: 'travel', open: 'journey' }, async (p) => { await p.getByText('Plan my flight prayers').first().click(); await p.waitForTimeout(700) }, (p) => p.locator('.sheet .glass.card').first()],
  // Falak
  falak_tab: [light, null, tab('Falak')],
  falak: [{ ...light, tab: 'falak' }, null, (p) => p.locator('.falak2 svg').first()],
  falak_now: [{ ...light, tab: 'falak' }, null, (p) => p.locator('.falak2 .segmented button:nth-child(3)')],
  // Print, Yours
  print_row: [{ ...light, tab: 'settings' }, async (p) => { await p.locator('button.nav-item').filter({ hasText: /Prayer times/ }).first().click(); await p.waitForTimeout(500); await p.locator('a.item', { hasText: /Print a prayer calendar|Print/ }).first().scrollIntoViewIfNeeded() }, (p) => p.locator('a.item', { hasText: /Print a prayer calendar|Print/ }).first()],
  print_page: [{ ...light, page: 'print/' }, null, (p) => p.locator('button, .sheet-card, [role=radio]').filter({ hasText: /Monthly timetable|Islamic wall calendar/ }).first().locator('xpath=..')],
  date: [light, null, (p) => p.locator('.day-nav-main')],
  calendar: [light, (p) => p.locator('.day-nav-main').click(), (p) => p.locator('.sheet h2, .sheet h3').first()],
  help: [{ ...light, tab: 'settings' }, async (p) => { await p.locator('button.nav-item').filter({ hasText: /^Help/ }).first().click(); await p.waitForTimeout(500) }, (p) => p.locator('button.item').filter({ hasText: /quick guide/i }).first()],
}

const browser = await chromium.launch({ executablePath: process.env.CHROMIUM_PATH ?? '/opt/pw-browsers/chromium' })
const ctx = await browser.newContext({ viewport: { width: 393, height: 852 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true,
  locale: 'en-US', timezoneId: 'Asia/Singapore', colorScheme: 'light' })
const overpass = readFileSync(join(root, 'scripts/fixtures/overpass-pasir-ris.json'), 'utf8')
await ctx.route(/data\.gov\.sg|e-solat|myquran/, (r) => r.abort())
await ctx.route(/PrayerTimesAsia\/masjids\//, (r) => r.fulfill({ status: 404, body: '' }))
await ctx.route(/overpass/, (r) => r.fulfill({ status: 200, contentType: 'application/json', body: overpass, headers: { 'access-control-allow-origin': '*' } }))

const boxes = {}
const only = process.env.ONLY ? new RegExp(process.env.ONLY) : null
for (const [name, [params, before, target]] of Object.entries(SHOTS)) {
  if (only && !only.test(name)) continue
  const { page: path = '', ...rest } = params
  const q = new URLSearchParams({ demo: '1', alerts: 'on', ...rest })
  const page = await ctx.newPage()
  await page.goto(`${origin}${path}?${path ? '' : q}`, { waitUntil: 'networkidle' })
  await page.addStyleTag({ content: '.hadith-card,.hadith-line,.hadith-undo{display:none!important}' })
  // The phone apps have no web-only cards (browser alerts, add to home screen), so the pictures leave them out.
  if (name !== 'alarm_test') await page.addStyleTag({ content: '.sheet .check-card,.sheet .group-foot{display:none!important}' })
  else await page.addStyleTag({ content: '.sheet .group:has(.check-row){display:none!important}' })
  await page.evaluate(() => document.fonts.ready)
  await page.waitForTimeout(params.tab === 'masjid' ? 2500 : params.tab === 'qibla' ? 1500 : 900)
  if (before) await before(page)
  await page.waitForTimeout(800)
  const el = target(page)
  await page.waitForTimeout(300)
  const b = await el.boundingBox({ timeout: 4000 }).catch(() => null)
  if (!b) { console.log('NO TARGET', name); await page.close(); continue }
  const r = (n) => Math.round(n * 1000) / 1000
  boxes[name] = { x: r(b.x / 393), y: r(b.y / 852), w: r(b.width / 393), h: r(b.height / 852) }
  const png = join(tmp, `${name}.png`)
  await page.screenshot({ path: png })
  execFileSync('convert', [png, '-resize', '330x', '-quality', '70', join(outImg, `${name}.webp`)])
  await page.close()
  console.log(name, boxes[name])
}
await browser.close(); server.close()
const file = resolve(root, '../data/guide-shots.json')
const old = !only || !existsSync(file) ? {} : JSON.parse(readFileSync(file, 'utf8'))
writeFileSync(file, JSON.stringify({ ...old, ...boxes }, null, 1) + '\n')
