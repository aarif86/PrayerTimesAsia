#!/usr/bin/env python3
"""Build the public "Where our times come from" page from data/countries.json.

    python3 tools/build_sources_page.py data/countries.json _site/sources.html

The same table the apps are generated from, so the page can never say something
different from what the app does. Public copy rule: no colons or dashes in the text.
"""
import html
import json
import os
import sys

import site_shell

src, out = sys.argv[1:3]
data = json.load(open(src, encoding='utf-8'))
countries = sorted(data['countries'], key=lambda c: c['name'])

METHOD_NAMES = {'muis': 'MUIS timetable', 'jakim': 'JAKIM timetable', 'kemenag': 'Kemenag timetable',
                'sea': 'Southeast Asia method (20° and 18°)', 'mwl': 'Muslim World League',
                'karachi': 'University of Islamic Sciences, Karachi', 'ummalqura': 'Umm al‑Qura',
                'dubai': 'UAE General Authority', 'qatar': 'Qatar Ministry of Awqaf', 'kuwait': 'Kuwait Ministry of Awqaf',
                'diyanet': 'Diyanet', 'tehran': 'University of Tehran', 'egyptian': 'Egyptian General Authority of Survey',
                'isna': 'ISNA', 'moonsighting': 'Moonsighting Committee', 'uoif': 'France 12°', 'gmp': 'Grande Mosquée de Paris', 'fianz': 'FIANZ, Federation of Islamic Associations of New Zealand',
                'russia': 'Spiritual Administration of Muslims of Russia', 'algeria': 'Algeria Ministry of Religious Affairs',
                'tunisia': 'Tunisia Ministry of Religious Affairs', 'morocco': 'Morocco Ministry of Habous',
                'jordan': 'Jordan Ministry of Awqaf', 'icbih': 'Islamic Community of Bosnia and Herzegovina',
                'kmsh': 'KMSH Albania', 'qmdb': 'Spiritual Administration of Muslims of Kazakhstan',
                'muftiyatkg': 'Spiritual Administration of Muslims of Kyrgyzstan'}
WHO = {'table': ('Official times', 'The authority publishes the times and the app shows them exactly as they are.'),
       'authority': ('Follows the local authority', 'The app works out the times on your phone, the same way this authority does.'),
       'standard': ("What most masjids use", 'There is no national authority the app can follow, so it uses what most masjids there use.')}


def flag(code):
    return ''.join(chr(0x1F1E6 + ord(ch) - 65) for ch in code.upper()) if len(code) == 2 else ''


def e(s):
    return html.escape(s or '', quote=True)


counts = {k: sum(1 for c in countries if c['source'] == k) for k in WHO}
rows = []
for c in countries:
    who = c.get('authority') or 'No single national authority'
    who = who[0].upper() + who[1:]
    rows.append(
        f'<tr data-s="{e(c["source"])}" data-q="{e((c["name"] + " " + who + " " + METHOD_NAMES.get(c["method"], "")).lower())}">'
        f'<td class="c"><span class="f">{flag(c["code"])}</span>{e(c["name"])}</td>'
        f'<td><span class="tag {e(c["source"])}">{e(WHO[c["source"]][0])}</span><div class="who">{(f'<a href="{e(c["authorityUrl"])}" target="_blank" rel="noopener">{e(who)}</a>') if c.get('authorityUrl') else e(who)}</div></td>'
        f'<td class="m" data-label="Method">{e(METHOD_NAMES.get(c["method"], c["method"]))}</td>'
        f'<td class="a" data-label="Asr">{"Hanafi" if c["asr"] == "hanafi" else "Shafi&#39;i"}</td>'
        f'<td class="n">{e(c.get("note", ""))}</td></tr>')

cards = ''.join(
    f'<div class="card rv"><div class="stat">{counts[k]}</div><h3>{e(WHO[k][0])}</h3><p>{e(WHO[k][1])}</p></div>' for k in ('table', 'authority', 'standard'))

page = f'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1" />
<meta name="theme-color" content="#ffffff" />
<meta name="color-scheme" content="dark light" />
<title>Where our times come from | Prayer Times Asia</title>
<meta name="description" content="Every country in Prayer Times Asia, whose prayer times it follows and the method it uses. Your local religious authority first." />
<meta property="og:type" content="website" />
<meta property="og:site_name" content="Prayer Times Asia" />
<meta property="og:title" content="Where our times come from | Prayer Times Asia" />
<meta property="og:description" content="Every country in Prayer Times Asia, whose prayer times it follows and the method it uses. Your local religious authority first." />
<meta property="og:image" content="https://prayertimes.asia/img/share.png" />
<meta property="og:image:width" content="1200" />
<meta property="og:image:height" content="630" />
<meta name="twitter:card" content="summary_large_image" />
<link rel="icon" href="img/favicon-32.png" sizes="32x32" />
<link rel="apple-touch-icon" href="img/apple-touch-icon.png" />
<link rel="stylesheet" href="pages.css" />
{site_shell.THEME}
</head>
<body>
{site_shell.nav()}
<main>
  <section class="hero"><div class="wrap">
  <h1>Where our times come from</h1>
  <p class="lead">Prayer Times Asia follows your local religious authority first. Here is every country in the app, whose times it follows there, and how it works them out. This list comes straight from the app, so what you read here is exactly what the app does. If your masjid follows something different, please <a href="mailto:salam@prayertimes.asia?subject=Prayer%20time%20source">tell us</a>.</p>
  </div></section>
  <section><div class="wrap">
  <div class="grid" style="margin-top:0">{cards}</div>
  <div class="tools">
    <input id="q" type="search" placeholder="Search a country or authority" aria-label="Search a country or authority" />
    <select id="s" aria-label="Show">
      <option value="">All {len(countries)} countries</option>
      <option value="table">Official times</option>
      <option value="authority">Follows the local authority</option>
      <option value="standard">What most masjids use</option>
    </select>
  </div>
  <div class="tbl src" tabindex="0" role="region" aria-label="Every country and its prayer time source"><table>
    <thead><tr><th>Country</th><th>Whose times</th><th>Method</th><th>Asr</th><th class="n">Note</th></tr></thead>
    <tbody>{''.join(rows)}</tbody>
  </table></div>
  <p class="small">Anywhere not listed uses the Muslim World League method. You can always change this in the app's Settings. <a href="prayer-times/" target="_blank" rel="noopener">Today's times by city</a> · <a href="about.html" target="_blank" rel="noopener">How we work out the times</a></p>
  <div class="cta"><a class="btn s" href="./">Back to Prayer Times Asia</a></div>
  </div></section>
</main>
{site_shell.footer()}
<script src="pages.js"></script>
<script>
  var q = document.getElementById('q'), s = document.getElementById('s'), rows = document.querySelectorAll('tbody tr');
  function f() {{ var t = q.value.trim().toLowerCase(), k = s.value;
    rows.forEach(function (r) {{ r.hidden = (t && r.dataset.q.indexOf(t) < 0) || (k && r.dataset.s !== k); }}); }}
  q.addEventListener('input', f); s.addEventListener('change', f);
</script>
</body>
</html>
'''
os.makedirs(os.path.dirname(out) or '.', exist_ok=True)
open(out, 'w', encoding='utf-8').write(page)
print(f'Built {out} ({len(countries)} countries)')
