#!/usr/bin/env python3
"""Build the public Credits page in English, Malay and Indonesian.

    python3 tools/build_credits_page.py site/i18n/credits.json _site

Writes _site/credits.html (English), _site/ms/credits.html and _site/id/credits.html from
the one file site/i18n/credits.json, so the three can never drift apart. Fails if a language
is missing a line the English has. Public copy rule: no colons or dashes in the text.

The design thanks (prayertime.sg by AwsamTech) was added on the owner's say so, 21 Nov 2026.
"""
import html
import json
import os
import re
import sys

import site_shell

src, out = sys.argv[1:3]
T = json.load(open(src, encoding='utf-8'))
EN = T['en']
LANGS = ['en', 'ms', 'id']
LANG_NAMES = {'en': 'English', 'ms': 'Bahasa Melayu', 'id': 'Bahasa Indonesia'}


def e(s):
    return html.escape(s, quote=True)


def md(s, prefix):
    """Text with [label](url) links, escaped."""
    parts, last = [], 0
    for m in re.finditer(r'\[([^\]]+)\]\(([^)]+)\)', s):
        parts.append(e(s[last:m.start()]))
        parts.append(f'<a href="{e(link(m.group(2), prefix))}" target="_blank" rel="noopener">{e(m.group(1))}</a>')
        last = m.end()
    parts.append(e(s[last:]))
    return ''.join(parts)


def link(url, prefix):
    return url if re.match(r'(https?:|mailto:|#)', url) else prefix + url


def cards(items, prefix):
    rows = []
    for title, text, label, url in items:
        attrs = '' if url.startswith('mailto:') else ' target="_blank" rel="noopener"'
        rows.append(f'<div class="card rv"><h3>{e(title)}</h3><p>{e(text)}</p>'
                    f'<a href="{e(link(url, prefix))}"{attrs}>{e(label)}</a></div>')
    return '\n    '.join(rows)


def page(lang):
    L = T[lang]
    for k in EN:
        if k not in L:
            sys.exit(f'build_credits_page.py: {lang} is missing "{k}" in {src}')
    for k in ('times', 'built', 'community'):
        if len(L[k]) != len(EN[k]):
            sys.exit(f'build_credits_page.py: {lang} "{k}" has {len(L[k])} cards, English has {len(EN[k])}')
    prefix = '' if lang == 'en' else '../'
    # The menu and footer in the page's own language, from the home page already built for that language.
    front = os.path.join(out, lang, 'index.html')
    front = open(front, encoding='utf-8').read().replace('href="../credits.html"', 'href="credits.html"') if lang != 'en' and os.path.exists(front) else None
    if lang != 'en' and front is None:
        sys.exit(f'build_credits_page.py: build the {lang} home page first (tools/build_site_lang.py)')
    switch = ' · '.join(
        f'<a href="{"credits.html" if lang == "en" else "../credits.html"}" hreflang="en" lang="en">{LANG_NAMES["en"]}</a>' if t == 'en' and lang != 'en'
        else f'<span aria-current="page">{LANG_NAMES[t]}</span>' if t == lang
        else f'<a href="{("" if lang == "en" else "../")}{t}/credits.html" hreflang="{t}" lang="{t}">{LANG_NAMES[t]}</a>'
        for t in LANGS)
    design = f'\n  <section><div class="wrap narrow">\n  <h2 class="center rv">{e(L["design_h"])}</h2>\n  <div class="grid">\n    {cards([L["design"]], prefix)}\n  </div>\n  </div></section>\n'
    return f'''<!doctype html>
<html lang="{L["html_lang"]}">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover" />
<title>{e(L["title"])}</title>
<meta name="description" content="{e(L["description"])}" />
<meta property="og:type" content="website" />
<meta property="og:site_name" content="Prayer Times Asia" />
<meta property="og:title" content="{e(L["title"])}" />
<meta property="og:description" content="{e(L["description"])}" />
<meta property="og:image" content="https://prayertimes.asia/img/share{"" if lang == "en" else "-" + lang if lang in ("ms", "id") else ""}.png" />
<meta property="og:image:width" content="1200" />
<meta property="og:image:height" content="630" />
<meta name="twitter:card" content="summary_large_image" />
<meta name="theme-color" content="#ffffff" />
<meta name="color-scheme" content="dark light" />
<link rel="icon" type="image/png" sizes="32x32" href="{prefix}img/favicon-32.png" />
<link rel="apple-touch-icon" href="{prefix}img/apple-touch-icon.png" />
<link rel="stylesheet" href="{prefix}pages.css" />
{site_shell.THEME}
</head>
<body>
{site_shell.nav(front)}
<main>
  <section class="hero"><div class="wrap">
  <h1>{e(L["h1"])}</h1>
  <p class="lead">{e(L["lead"])}</p>

  </div></section>
  <section><div class="wrap center rv">
  <h2>{e(L["makers_h"])}</h2>
  <p class="lead">{md(L["makers"], prefix)}</p>
  </div></section>

  <section><div class="wrap">
  <h2 class="center rv">{e(L["times_h"])}</h2>
  <div class="grid">
    {cards(L["times"], prefix)}
  </div>
  </div></section>

  <section><div class="wrap">
  <h2 class="center rv">{e(L["built_h"])}</h2>
  <div class="grid">
    {cards(L["built"], prefix)}
  </div>
  </div></section>

  <section><div class="wrap">
  <h2 class="center rv">{e(L["community_h"])}</h2>
  <div class="grid">
    {cards(L["community"], prefix)}
  </div>
  </div></section>
{design}
  <section><div class="wrap center rv">
    <p class="lead">{e(L["note"])}</p>
    <p class="small">{e(L["contact"])} <a href="mailto:salam@prayertimes.asia">salam@prayertimes.asia</a>.</p>
    <p class="small other">{e(L["other_lang"])} {switch}</p>
  </div></section>
</main>
{site_shell.footer(front)}
<script src="{prefix}pages.js"></script>
</body>
</html>
'''


for lang in LANGS:
    path = os.path.join(out, 'credits.html' if lang == 'en' else f'{lang}/credits.html')
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, 'w', encoding='utf-8').write(page(lang))
    print('Built', path)
