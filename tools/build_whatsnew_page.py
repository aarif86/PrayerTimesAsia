#!/usr/bin/env python3
"""Build the public "What's new" page from docs/website/changelog.json.

    python3 tools/build_whatsnew_page.py docs/website/changelog.json _site/whatsnew.html

The same file the GitHub changelog.md is made from (tools/website_docs.py), so the page
can never say something different. English only for now. Public copy rule: no colons or
dashes in the text the page adds itself.
"""
import datetime
import html
import json
import os
import re
import sys

import site_shell

src, out = sys.argv[1:3]
data = json.load(open(src, encoding='utf-8'))
releases = data['releases']
LABEL = {'new': 'New', 'improved': 'Improved', 'fixed': 'Fixed'}
GITHUB = 'https://github.com/aarif86/PrayerTimesAsia/blob/main/docs/website/changelog.md'
SHOWN = 6  # newest releases open on the page, the rest sit under "Earlier releases"


def plain(s):
    """Public copy rule, no colons or dashes. Older lines written as "Name: what it does" become two sentences."""
    s = (s or '').replace('\u2014', ',').replace('\u2013', ',')
    return re.sub(r':\s+(\w)', lambda m: '. ' + m.group(1).upper(), s)


def e(s):
    return html.escape(plain(s), quote=True)


def pretty(d):
    t = datetime.date.fromisoformat(d)
    return f'{t.day} {t.strftime("%B %Y")}'


PLAT = {'iphone': 'iPhone', 'android': 'Android', 'web': 'Web'}


def ver(r):
    return f'Version {r["version"]}' + (f' build {r["build"]}' if r.get('build') else '')


def plats(r):
    p = r.get('platforms') or []
    return f'<span class="build">{html.escape(" and ".join(PLAT[x] for x in p))}</span>' if p else ''


def card(r, latest=False):
    groups = ''
    for kind in ('new', 'improved', 'fixed'):
        items = [c['text'] for c in r['changes'] if c['type'] == kind]
        if items:
            lis = ''.join(f'<li>{e(t)}</li>' for t in items)
            groups += f'<div class="grp {kind}"><span class="tag {kind}">{LABEL[kind]}</span><ul>{lis}</ul></div>'
    kinds = ' '.join(sorted({c['type'] for c in r['changes']}))
    badge = '<span class="latest">Latest</span>' if latest else ''
    return (f'<article class="rel{" top" if latest else ""}" data-kinds="{kinds}" data-plats="{" ".join(r.get("platforms") or list(PLAT))}">'
            f'<div class="meta"><time datetime="{e(r["date"])}">{pretty(r["date"])}</time>'
            f'<span class="build">{ver(r)}</span>{plats(r)}{badge}</div>'
            f'<h3>{e(r["title"])}</h3><p class="sum">{e(r["summary"])}</p>{groups}</article>')


newest = ''.join(card(r, i == 0) for i, r in enumerate(releases[:SHOWN]))
earlier = ''.join(card(r) for r in releases[SHOWN:])
earlier_block = (f'<details class="earlier"><summary>Earlier releases ({len(releases) - SHOWN})</summary>{earlier}</details>'
                 if earlier else '')
days = max(1, (datetime.date.fromisoformat(releases[0]['date']) - datetime.date.fromisoformat(releases[-1]['date'])).days + 1)
total_new = sum(1 for r in releases for c in r['changes'] if c['type'] == 'new')

page = f'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover" />
<title>What's new | Prayer Times Asia</title>
<meta name="description" content="Every update to Prayer Times Asia, newest first, in plain words." />
<meta property="og:type" content="website" />
<meta property="og:site_name" content="Prayer Times Asia" />
<meta property="og:title" content="What's new | Prayer Times Asia" />
<meta property="og:description" content="Every update to Prayer Times Asia, newest first, in plain words." />
<meta property="og:image" content="https://prayertimes.asia/img/share.png" />
<meta property="og:image:width" content="1200" />
<meta property="og:image:height" content="630" />
<meta name="twitter:card" content="summary_large_image" />
<meta name="theme-color" content="#ffffff" />
<meta name="color-scheme" content="dark light" />
<link rel="icon" type="image/png" sizes="32x32" href="img/favicon-32.png" />
<link rel="apple-touch-icon" href="img/apple-touch-icon.png" />
<link rel="stylesheet" href="pages.css" />
{site_shell.THEME}
</head>
<body>
{site_shell.nav()}
<main>
  <section class="hero"><div class="wrap">
  <h1>What's new</h1>
  <p class="lead">Every update to Prayer Times Asia, newest first, in plain words. {len(releases)} releases in {days} days, with {total_new} new things so far. We keep adding more.</p>
  </div></section>
  <section><div class="wrap narrow">
  <div class="filters" role="group" aria-label="Show kind">
    <button type="button" data-f="all" aria-pressed="true">Everything</button>
    <button type="button" data-f="new" aria-pressed="false">New</button>
    <button type="button" data-f="improved" aria-pressed="false">Improved</button>
    <button type="button" data-f="fixed" aria-pressed="false">Fixed</button>
  </div>
  <div class="filters" role="group" aria-label="Show for">
    <button type="button" data-p="all" aria-pressed="true">All phones</button>
    <button type="button" data-p="iphone" aria-pressed="false">iPhone</button>
    <button type="button" data-p="android" aria-pressed="false">Android</button>
    <button type="button" data-p="web" aria-pressed="false">Web</button>
  </div>
  <div class="timeline" id="log">
    {newest}
    {earlier_block}
  </div>
  <p class="small center" id="none" hidden>Nothing here yet.</p>
  <div class="center" style="margin-top:56px">
    <p>Prayer Times Asia helps you pray on time. Please always follow your local religious authority.</p>
    <p>Want the plain list as it is kept for the project? <a href="{GITHUB}" target="_blank" rel="noopener">See the full change log on GitHub</a>.</p>
  </div>
  </div></section>
</main>
{site_shell.footer()}
<script src="pages.js"></script>
<script>
  // Filter by kind (New, Improved, Fixed) and by phone. Releases and lines that do not match are hidden.
  (function () {{
    var kindBtns = document.querySelectorAll('.filters button[data-f]'), platBtns = document.querySelectorAll('.filters button[data-p]'),
      rels = document.querySelectorAll('.rel'), none = document.getElementById('none'), earlier = document.querySelector('details.earlier'), f = 'all', p = 'all';
    function apply() {{
      var shown = 0;
      rels.forEach(function (r) {{
        var ok = (f === 'all' || r.dataset.kinds.split(' ').indexOf(f) >= 0) && (p === 'all' || r.dataset.plats.split(' ').indexOf(p) >= 0);
        r.hidden = !ok; if (ok) shown++;
        r.querySelectorAll('.grp').forEach(function (g) {{ g.hidden = !(f === 'all' || g.classList.contains(f)); }});
      }});
      if (earlier) earlier.open = f !== 'all' || p !== 'all';
      none.hidden = shown > 0;
    }}
    function wire(btns, key) {{
      btns.forEach(function (b) {{
        b.addEventListener('click', function () {{
          btns.forEach(function (x) {{ x.setAttribute('aria-pressed', x === b ? 'true' : 'false'); }});
          if (key === 'f') f = b.dataset.f; else p = b.dataset.p;
          apply();
        }});
      }});
    }}
    wire(kindBtns, 'f'); wire(platBtns, 'p');
  }})();
</script>
</body>
</html>
'''
os.makedirs(os.path.dirname(out) or '.', exist_ok=True)
open(out, 'w', encoding='utf-8').write(page)
print(f'Built {out} ({len(releases)} releases)')
