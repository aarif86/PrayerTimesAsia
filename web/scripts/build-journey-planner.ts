/**
 * Builds the Journey Prayer Planner pages (English, Malay, Indonesian) into the assembled website folder.
 *
 *   cd web && npx vite-node scripts/build-journey-planner.ts -- <siteDir> <base>
 *
 * The page runs entirely in the visitor's browser with the same prayer engine as the apps (journey/planner.ts is
 * bundled into the page). Nothing a visitor types is sent anywhere. Run it BEFORE build-search-pages.ts so the
 * sitemap picks the pages up. Public copy rule: no colons or dashes in the sentences.
 */
import { mkdirSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { build } from 'vite'
import { CSS, THEME, TOGGLE } from './site-theme'
import { JOURNEY_DIR, JOURNEY_WORDS, type JLang } from '../journey/words'

const argv = process.argv.slice(2).filter((a) => a !== '--')
const [siteDir, baseArg = '/'] = argv
if (!siteDir) throw new Error('usage: build-journey-planner.ts <siteDir> <base>')
const BASE = baseArg.endsWith('/') ? baseArg : baseArg + '/'
const ORIGIN = 'https://prayertimes.asia'
const LANGS: JLang[] = ['en', 'ms', 'id']
const HOME: Record<JLang, string> = { en: '', ms: 'ms/', id: 'id/' }
const NATIVE: Record<JLang, string> = { en: 'EN', ms: 'MS', id: 'ID' }
const esc = (s: string) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;')

const here = dirname(fileURLToPath(import.meta.url))
const out = (await build({
  configFile: false, logLevel: 'silent', root: resolve(here, '..'),
  build: { write: false, minify: true, target: 'es2020', lib: { entry: resolve(here, '../journey/planner.ts'), formats: ['iife'], name: 'JourneyPlanner', fileName: 'planner' } },
})) as { output: { type: string; code?: string }[] } | { output: { type: string; code?: string }[] }[]
const first = Array.isArray(out) ? out[0] : out
const code = first.output.find((o) => o.type === 'chunk')!.code!
const bundle = `journey-planner.js`

// The map is its own file (Leaflet and its style), fetched by the page only when a route is shown.
const mapOut = (await build({
  configFile: false, logLevel: 'silent', root: resolve(here, '..'),
  build: { write: false, minify: true, target: 'es2020', assetsInlineLimit: 1_000_000, lib: { entry: resolve(here, '../journey/map.ts'), formats: ['iife'], name: 'JourneyMapBundle', fileName: 'map' } },
})) as { output: { type: string; code?: string; fileName: string; source?: string | Uint8Array }[] } | { output: { type: string; code?: string; fileName: string; source?: string | Uint8Array }[] }[]
const mapFirst = Array.isArray(mapOut) ? mapOut[0] : mapOut
const mapCode = mapFirst.output.find((o) => o.type === 'chunk')!.code!
const mapCss = String(mapFirst.output.find((o) => o.type === 'asset' && o.fileName.endsWith('.css'))!.source)

const EXTRA = `
  .planner{margin:18px 0 8px}
  fieldset.leg{border:1px solid var(--line);border-radius:var(--radius);background:var(--card);padding:14px 18px 18px;margin:14px 0;display:grid;grid-template-columns:1fr 1fr;gap:14px 16px}
  fieldset.leg legend{font-weight:800;padding:0 8px;color:var(--gold)}
  @media(max-width:620px){fieldset.leg{grid-template-columns:1fr}}
  label,.lbl{display:block;font-weight:700;font-size:.9rem;color:var(--muted);margin-bottom:4px}
  input[type=text],input[type=datetime-local]{width:100%;min-height:46px;border-radius:14px;border:1px solid var(--line);background:var(--night);color:var(--text);font:inherit;padding:8px 12px}
  input:focus-visible,button:focus-visible,a:focus-visible,summary:focus-visible{outline:3px solid var(--gold);outline-offset:2px}
  .cf,.tf{position:relative}
  .cf ul{position:absolute;z-index:5;left:0;right:0;top:100%;margin:4px 0 0;padding:4px;list-style:none;background:var(--card);backdrop-filter:blur(14px);border:1px solid var(--line);border-radius:14px;box-shadow:0 10px 30px #0006;background-color:var(--night)}
  .cf li{padding:10px 12px;border-radius:10px;cursor:pointer}
  .cf li[aria-selected=true],.cf li:hover{background:var(--card);outline:1px solid var(--gold)}
  .cf li.none{color:var(--muted);cursor:default}
  .cf.fixed b{display:block;font-size:1.05rem}.cf.fixed small,.tf small{color:var(--muted);font-size:.82rem}
  .row{display:flex;flex-wrap:wrap;gap:8px;margin:14px 0}
  button.btn{border:0;cursor:pointer;font:inherit;font-weight:800;margin:0}
  button.btn.o{border:1px solid var(--line)}
  .rm{grid-column:1/-1;justify-self:start}
  .go{font-size:1.05rem;padding:14px 28px}
  .err{color:#ff9b9b;font-weight:700}:root[data-theme=light] .err{color:#a30d0d}
  .sum{font-size:1.15rem;font-weight:800;color:var(--gold);margin:22px 0 0}
  .pic{background:var(--card);border:1px solid var(--line);border-radius:var(--radius);padding:16px 18px;margin:12px 0 4px}
  .rowl{font-size:.82rem;font-weight:700;color:var(--muted);margin:8px 0 4px}
  .bar{display:flex;height:40px;border-radius:12px;overflow:hidden;border:1px solid var(--line);background:var(--night)}
  .seg{display:flex;align-items:center;justify-content:center;overflow:hidden;min-width:0;white-space:nowrap}
  .seg.air{background:linear-gradient(135deg,#f2c063,#f39a4a);color:#1b1230}
  .seg.lay{background:#6a58b8}.seg.ground{background:var(--night);border:1px solid var(--line)}
  .seg.p b{font-size:.78rem;color:#1b1230;padding:0 4px;overflow:hidden;text-overflow:ellipsis}
  .ends{display:flex;justify-content:space-between;gap:10px;font-size:.85rem;color:var(--muted);margin-top:8px}.ends span:last-child{text-align:right}
  .key{display:flex;flex-wrap:wrap;gap:14px;font-size:.82rem;color:var(--muted);margin-top:10px}.key i{display:inline-block;width:14px;height:14px;border-radius:4px;vertical-align:-2px;margin-right:6px}
  .note{color:var(--muted);font-size:.92rem}
  .pc{border-left:6px solid var(--pc)}.pc h3{margin:2px 0 6px;font-size:1.2rem}
  .pc ul{margin:8px 0 0;padding-left:20px}.pc li{margin:6px 0}.pc li small{display:block;color:var(--muted)}
  .when{margin:4px 0;font-size:.95rem}
  .badge{display:inline-block;font-size:.72rem;font-weight:800;border-radius:999px;padding:3px 10px;margin-left:6px;vertical-align:2px;border:1px solid var(--line)}
  .badge.air{background:linear-gradient(135deg,#f2c063,#f39a4a);color:#1b1230;border:0}.badge.part{border-color:var(--gold);color:var(--gold)}
  .cta .btn{margin-top:6px}
  .hero2{display:grid;grid-template-columns:1.15fr .85fr;gap:26px;align-items:center;margin:6px 0 18px}
  @media(max-width:760px){.hero2{grid-template-columns:1fr}.hero2 .art{order:-1;max-width:420px}}
  .hero2 h1{margin:6px 0 10px}.hero2 .lead{margin:0 0 14px}
  .hero2 .art svg{width:100%;height:auto;display:block;border-radius:var(--radius);border:1px solid var(--line)}
  .how{list-style:none;margin:0 0 6px;padding:0;display:grid;grid-template-columns:repeat(3,1fr);gap:12px}
  @media(max-width:760px){.how{grid-template-columns:1fr}}
  .how li{background:var(--card);border:1px solid var(--line);border-radius:var(--radius);padding:12px 14px 12px 52px;position:relative}
  .how li::before{content:attr(data-n);position:absolute;left:14px;top:12px;width:28px;height:28px;border-radius:50%;background:linear-gradient(135deg,#f2c063,#f39a4a);color:#1b1230;font-weight:900;display:grid;place-items:center}
  .how b{display:block}.how span{color:var(--muted);font-size:.9rem}
  .hero{border:1px solid var(--gold);border-radius:var(--radius);background:var(--card);padding:18px 20px;margin:22px 0 4px;box-shadow:0 10px 30px #0003}
  .herotop{display:flex;justify-content:space-between;align-items:center;gap:10px;flex-wrap:wrap}
  .lblx{font-size:.8rem;font-weight:800;letter-spacing:.06em;text-transform:uppercase;color:var(--muted)}
  .cd{font-weight:900;font-size:1.05rem;color:#1b1230;background:linear-gradient(135deg,#f2c063,#f39a4a);border-radius:999px;padding:5px 14px}
  .act{font-size:1.5rem;line-height:1.25;font-weight:900;margin:10px 0 6px;padding-left:14px;border-left:6px solid var(--pc,var(--gold))}
  .hero .sub{color:var(--muted);font-size:.92rem;margin:0 0 4px}
  fieldset.opts{border:1px solid var(--line);border-radius:var(--radius);padding:8px 16px 10px;margin:12px 0}
  fieldset.opts legend{font-weight:800;padding:0 8px;color:var(--gold)}
  label.rd{display:flex;gap:10px;align-items:flex-start;font-weight:600;color:var(--text);font-size:.95rem;margin:6px 0;cursor:pointer}
  label.rd input{margin-top:4px;accent-color:#f2c063;width:18px;height:18px}
  .opt{display:flex;flex-direction:column;border:1px solid var(--line);border-radius:14px;padding:10px 14px;margin:8px 0;background:var(--night)}
  .opt b{color:var(--gold)}.opt span{font-size:.95rem}
  .rkl{font-size:.9rem;font-weight:700;margin:6px 0}
  .stepsh{font-size:1rem;margin:16px 0 6px}
  .steps{list-style:none;margin:0;padding:0}
  .steps li{display:flex;gap:12px;padding:9px 0;border-top:1px solid var(--line);opacity:.78}.steps li.on{opacity:1;font-weight:700}
  .steps .dot{flex:none;width:14px;height:14px;border-radius:50%;background:var(--pc);margin-top:5px}
  .steps small{display:block;color:var(--muted);font-weight:400}
  .mapbox{margin:14px 0}.mapbox h2{margin:0 0 8px}
  .map{height:360px;border-radius:var(--radius);border:1px solid var(--line);overflow:hidden;background:var(--night);position:relative;z-index:0}
  @media(max-width:620px){.map{height:300px}}
  .mapmsg{padding:14px}
  .jm-night{filter:invert(1) hue-rotate(180deg) brightness(.92) contrast(.92)}
  .jm-pin{overflow:visible}
  .jm-dot{position:absolute;left:0;top:0;width:14px;height:14px;border-radius:50%;background:var(--c,#fff);border:2px solid #1b1230;box-shadow:0 0 0 2px #fffc}
  .jm-city .jm-dot{width:12px;height:12px;left:1px;top:1px;background:#fff;box-shadow:0 0 0 2px #1b1230}
  .jm-airport .jm-dot{border-radius:3px}
  .jm-lbl{position:absolute;left:20px;top:-6px;white-space:nowrap;background:#1b1230ee;color:#fff;border-radius:8px;padding:2px 8px;font-size:12px;line-height:1.25;box-shadow:0 2px 8px #0006}
  .jm-lbl b{display:block;font-size:12.5px}.jm-lbl small{display:block;font-size:11px;color:#f2c063}
  .jm-city .jm-lbl{background:#fffe;color:#1b1230}.jm-city .jm-lbl small{color:#5a4a1a}
  .leaflet-container{font:inherit;background:var(--night)}
  @media print{.planner form,.cta,.row,.mapbox,.hero2 .art,.how{display:none!important}.hero{border:1px solid #000!important;box-shadow:none!important;background:#fff!important}.cd{background:none!important;color:#000!important;border:1px solid #000}.pic{border:1px solid #999!important;background:#fff!important}.seg.p b{color:#000}.pc{border-left-color:#000!important}.badge,.sum{color:#000!important}}
`

/** A picture of what the tool does: a flight path with a dot where each prayer time begins. Decorative only. */
function heroArt(w: (typeof JOURNEY_WORDS)['en']): string {
  const dots: [number, number, string, string][] = [[118, 142, '#e0707a', w.names.maghrib], [200, 98, '#6a58b8', w.names.isha], [286, 62, '#5b7bd5', w.names.fajr]]
  return `<svg viewBox="0 0 360 230" xmlns="http://www.w3.org/2000/svg" focusable="false">
<defs><radialGradient id="hg" cx="30%" cy="20%" r="90%"><stop offset="0" stop-color="#2a2f6b"/><stop offset="1" stop-color="#0b0f2a"/></radialGradient></defs>
<rect width="360" height="230" fill="url(#hg)"/>
<g fill="none" stroke="#ffffff14" stroke-width="1"><path d="M0 60H360M0 115H360M0 170H360M70 0V230M150 0V230M230 0V230M310 0V230"/></g>
<path d="M36 182 Q 170 10 326 48" fill="none" stroke="#f2c063" stroke-width="3" stroke-linecap="round" stroke-dasharray="1 9"/>
<circle cx="36" cy="182" r="7" fill="#fff"/><circle cx="326" cy="48" r="7" fill="#fff"/>
${dots.map(([x, y, c, n]) => `<circle cx="${x}" cy="${y}" r="9" fill="${c}" stroke="#0b0f2a" stroke-width="3"/><text x="${x + 14}" y="${y + 24}" fill="#fff" font-size="13" font-weight="700" font-family="system-ui,sans-serif">${esc(n)}</text>`).join('')}
</svg>`
}

function page(l: JLang): string {
  const w = JOURNEY_WORDS[l]
  const path = `${JOURNEY_DIR[l]}/`
  const up = '../'.repeat(path.split('/').filter(Boolean).length)
  const alts = LANGS.map((x) => `<link rel="alternate" hreflang="${x}" href="${ORIGIN}/${JOURNEY_DIR[x]}/" />`).join('\n') + `\n<link rel="alternate" hreflang="x-default" href="${ORIGIN}/${JOURNEY_DIR.en}/" />`
  const ld = { '@context': 'https://schema.org', '@type': 'WebApplication', name: w.h1, url: `${ORIGIN}/${path}`, applicationCategory: 'LifestyleApplication', operatingSystem: 'Any', offers: { '@type': 'Offer', price: '0', priceCurrency: 'USD' }, inLanguage: l, description: w.desc, publisher: { '@id': `${ORIGIN}/#org` } }
  return `<!doctype html>
<html lang="${l}">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1" />
<meta name="theme-color" content="#0b0f2a" />
<meta name="color-scheme" content="dark light" />
<title>${esc(w.title)}</title>
<meta name="description" content="${esc(w.desc)}" />
<link rel="canonical" href="${ORIGIN}/${path}" />
${alts}
<link rel="icon" type="image/png" sizes="32x32" href="${up}img/favicon-32.png" />
<link rel="apple-touch-icon" href="${up}img/apple-touch-icon.png" />
<meta property="og:type" content="website" />
<meta property="og:site_name" content="Prayer Times Asia" />
<meta property="og:title" content="${esc(w.title)}" />
<meta property="og:description" content="${esc(w.desc)}" />
<meta property="og:url" content="${ORIGIN}/${path}" />
<meta property="og:image" content="${ORIGIN}/img/share.png" />
<meta name="twitter:card" content="summary_large_image" />
<style>${CSS}${EXTRA}</style>
${THEME}
<script type="application/ld+json">${JSON.stringify(ld).replace(/</g, '\\u003c')}</script>
</head>
<body data-app="${BASE}app/" data-map="${up}journey-map">
<header class="top"><div class="wrap"><a class="brand" href="${BASE}${HOME[l]}"><img src="${up}img/icon-96.webp" alt="" width="34" height="34" /><span class="bt">Prayer Times Asia</span></a>
<div class="tr"><nav class="langs" aria-label="Language">${LANGS.map((x) => `<a href="${BASE}${JOURNEY_DIR[x]}/" hreflang="${x}" lang="${x}"${x === l ? ' aria-current="page"' : ''}>${NATIVE[x]}</a>`).join('')}</nav>
<button class="mode" type="button" hidden aria-label="${esc(w.theme)}"></button><a class="btn sm" href="${BASE}app/">${esc(w.open)}</a></div></div></header>
<main class="wrap">
<div class="print-only printbrand"><img src="${up}img/icon-96.webp" alt="" width="28" height="28" /> Prayer Times Asia · prayertimes.asia</div>
<nav aria-label="Breadcrumb" class="date noprint"><a href="${BASE}${HOME[l]}">${esc(w.home)}</a> / ${esc(w.crumb)}</nav>
<section class="hero2">
<div><span class="eyebrow">${esc(w.eyebrow)}</span>
<h1>${esc(w.h1)}</h1>
<p class="lead">${esc(w.lead)}</p>
<div class="row noprint"><button type="button" class="btn go" data-ex>${esc(w.example)}</button><a class="btn o" href="#planner">${esc(w.startMine)}</a></div>
<p class="date">${esc(w.privacyNote)}</p></div>
<div class="art" aria-hidden="true">${heroArt(w)}</div>
</section>
<ol class="how noprint"><li data-n="1"><b>${esc(w.how1H)}</b><span>${esc(w.how1P)}</span></li><li data-n="2"><b>${esc(w.how2H)}</b><span>${esc(w.how2P)}</span></li><li data-n="3"><b>${esc(w.how3H)}</b><span>${esc(w.how3P)}</span></li></ol>
<p class="date">${esc(w.steps)} ${esc(w.footFollow)}</p>
<div class="planner" id="planner"><noscript><p class="card">${esc(w.noscript)}</p></noscript></div>
</main>
<footer><div class="wrap"><div>${esc(w.footFollow)} <a href="${BASE}about.html">${esc(w.about)}</a> · <a href="${BASE}sources.html">${esc(w.sources)}</a> · <a href="${BASE}privacy.html">${esc(w.privacy)}</a></div>
<div>${esc(w.nasar)} <a href="https://nasardigital.com/">Nasar Digital</a></div></div></footer>
${TOGGLE}
<script type="application/json" id="jw">${JSON.stringify(w).replace(/</g, '\\u003c')}</script>
<script src="${up}${bundle}" defer></script>
</body>
</html>
`
}

const put = (p: string, body: string) => { const f = join(siteDir, p); mkdirSync(dirname(f), { recursive: true }); writeFileSync(f, body) }
put(bundle, code)
put('journey-map.js', mapCode)
put('journey-map.css', mapCss)
for (const l of LANGS) put(`${JOURNEY_DIR[l]}/index.html`, page(l))
console.log(`Journey planner built: ${LANGS.length} pages, script ${(code.length / 1024).toFixed(0)} KB, map ${(mapCode.length / 1024).toFixed(0)} KB`)
