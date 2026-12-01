// Pictures of the app at laptop size (1366 x 768, the size the Microsoft Store likes),
// with a fixed place (Pasir Ris) and a fixed clock, for the Windows app's Store page.
//
//   BASE_PATH=./ npm run build && node scripts/windows-screenshots.mjs [outDir]
//
// These are the web app itself, the same screens the Windows app shows.
import { createServer } from 'node:http'
import { existsSync, mkdirSync, readFileSync, statSync } from 'node:fs'
import { extname, join, resolve } from 'node:path'
import { chromium } from 'playwright'

const root = resolve(new URL('..', import.meta.url).pathname)
const dist = join(root, 'dist')
const out = resolve(process.argv[2] ?? join(root, '../docs/store-listings/windows/screens'))
mkdirSync(out, { recursive: true })

const types = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.png': 'image/png', '.svg': 'image/svg+xml',
  '.webmanifest': 'application/manifest+json', '.woff2': 'font/woff2', '.woff': 'font/woff', '.json': 'application/json', '.mp3': 'audio/mpeg' }
const server = createServer((req, res) => {
  const path = decodeURIComponent(new URL(req.url, 'http://x').pathname).replace(/^\//, '') || 'index.html'
  let file = join(dist, path)
  if (!existsSync(file) || statSync(file).isDirectory()) file = join(dist, 'index.html')
  res.writeHead(200, { 'content-type': types[extname(file)] ?? 'application/octet-stream' })
  res.end(readFileSync(file))
}).listen(0)
const origin = `http://127.0.0.1:${server.address().port}/`

const NIGHT = '2026-10-25T00:49:00+08:00'
const DAY = '2026-10-25T13:35:00+08:00'
const shots = [
  ['1-prayer-centre-dark', { style: 'centre', appearance: 'dark', now: DAY }],
  ['2-prayer-centre-light', { style: 'centre', appearance: 'light', now: DAY }],
  ['3-prayer-bands-dark-bar-right', { style: 'bands', appearance: 'dark', now: DAY }, async (p) => { await p.click('.tabbar-move') }],
  ['4-prayer-sunpath-light', { style: 'sunPath', appearance: 'light', now: DAY }],
  ['5-prayer-big-simple-dark', { style: 'simple', appearance: 'dark', now: NIGHT }],
  ['6-prayer-calm-gold-light', { style: 'gold', appearance: 'light', now: DAY }],
  ['7-qibla-dark', { tab: 'qibla', appearance: 'dark', now: DAY }],
  ['8-falak-dark', { tab: 'falak', appearance: 'dark', now: DAY }],
  ['9-alerts-dark', { style: 'centre', appearance: 'dark', now: DAY }, async (p) => { await p.click('button[aria-label^="Alerts and alarms"]'); await p.waitForTimeout(500) }],
  ['10-settings-dark', { tab: 'settings', appearance: 'dark', now: DAY }],
]
const only = process.env.ONLY ? new RegExp(process.env.ONLY) : null
const browser = await chromium.launch(process.env.CHROMIUM_PATH ? { executablePath: process.env.CHROMIUM_PATH } : {})
const context = await browser.newContext({
  viewport: { width: 1366, height: 768 }, deviceScaleFactor: 1, locale: 'en-US', timezoneId: 'Asia/Singapore', colorScheme: 'dark',
})
await context.route(/data\.gov\.sg|e-solat|myquran/, (r) => r.abort())
await context.route(/overpass|masjids\//, (r) => r.fulfill({ status: 404, body: '' }))
for (const [name, params, action] of shots) {
  if (only && !only.test(name)) continue
  const q = new URLSearchParams({ ...params, demo: '1' })
  const page = await context.newPage()
  await page.goto(`${origin}?${q}`, { waitUntil: 'networkidle' })
  await page.evaluate(() => document.fonts.ready)
  await page.evaluate(() => { document.documentElement.dataset.desktop = '1' })
  await page.waitForTimeout(1500)
  if (action) { await action(page); await page.waitForTimeout(700) }
  await page.screenshot({ path: join(out, `${name}.png`) })
  await page.close()
  console.log('saved', name)
}
await browser.close()
server.close()
