// Makes the small look pictures shown at the top of Settings (src/assets/looks/<look>-<light|dark>.webp).
// Run with the dev server up:  npx vite --port 5199  and then  node scripts/look-thumbs.mjs
// Writes PNGs; then turn them into 264x379 webp (for example with Pillow, quality 80) and delete the PNGs.
// In the cloud: CHROMIUM_PATH=/opt/pw-browsers/chromium
import { chromium } from 'playwright'
import { mkdirSync } from 'node:fs'

const BASE = process.env.BASE ?? 'http://127.0.0.1:5199/PrayerTimesAsia/'
const LOOKS = ['centre', 'sunPath', 'bands', 'simple', 'gold']
mkdirSync(new URL('../src/assets/looks/', import.meta.url), { recursive: true })
const browser = await chromium.launch({ executablePath: process.env.CHROMIUM_PATH || undefined })
for (const look of LOOKS) for (const mode of ['dark', 'light']) {
  const page = await browser.newPage({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 1 })
  await page.goto(`${BASE}?demo&style=${look}&appearance=${mode}&tab=today&now=2026-11-30T22:15:00%2B08:00`)
  await page.waitForTimeout(1500)
  await page.evaluate(() => {
    document.querySelectorAll('div').forEach((e) => { if (/^BEFORE FAJR/i.test(e.innerText || '') && e.innerText.length < 400) e.remove() })
  })
  await page.waitForTimeout(200)
  // two thirds of the screen, top first
  await page.screenshot({ path: new URL(`../src/assets/looks/${look}-${mode}.png`, import.meta.url).pathname, clip: { x: 0, y: 0, width: 390, height: 560 } })
  await page.close()
}
await browser.close()
