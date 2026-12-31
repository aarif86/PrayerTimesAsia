#!/usr/bin/env python3
"""The menu, footer and head parts every website page shares, taken from the home page so they never drift.

    python3 tools/site_shell.py          put the home page's menu and footer into every page in site/
    python3 tools/site_shell.py --check  only say which pages are out of step (exit 1 if any)

Run it after changing the menu or footer in site/index.html. The pages built from data
(sources, what's new, credits) call nav() and footer() themselves while the site is built.
"""
import pathlib
import re
import sys

SITE = pathlib.Path(__file__).resolve().parent.parent / 'site'
HOME = SITE / 'index.html'
SKIP = {'index.html', 'classic.html', '404.html'}

THEME = """<script>
  // Pick light or dark before the page paints: the visitor's saved choice first, then the device setting.
  (function () {
    var r = document.documentElement, t = null;
    try { t = localStorage.getItem('pta-theme'); } catch (e) {}
    if (t !== 'light' && t !== 'dark') { t = window.matchMedia && window.matchMedia('(prefers-color-scheme: light)').matches ? 'light' : 'dark'; }
    r.setAttribute('data-theme', t);
    r.classList.add('js');
  })();
</script>"""


def _grab(text, pattern, what):
    m = re.search(pattern, text, re.S)
    if not m:
        sys.exit(f'site_shell.py: the home page has no {what}')
    return m.group(0)


def nav(home=None):
    """The home page's menu. Its section links go back to the home page; the language list stays on the home page only."""
    n = _grab(home or HOME.read_text(encoding='utf-8'), r'<nav aria-label=[^>]*>.*?</nav>', 'menu')
    n = re.sub(r'<details class="lang">.*?</details>', '', n, flags=re.S)
    return n.replace('href="#top"', 'href="./"').replace('href="#', 'href="./#').replace(' id="tg"', '')


def footer(home=None):
    return _grab(home or HOME.read_text(encoding='utf-8'), r'<footer>.*?</footer>', 'footer')


def sync(text, n, f):
    text = re.sub(r'<nav aria-label=[^>]*>.*?</nav>', lambda _: n, text, count=1, flags=re.S)
    return re.sub(r'<footer>.*?</footer>', lambda _: f, text, count=1, flags=re.S)


if __name__ == '__main__':
    n, f, stale = nav(), footer(), []
    for page in sorted(SITE.glob('*.html')):
        old = page.read_text(encoding='utf-8')
        if page.name in SKIP or 'pages.css' not in old:
            continue
        new = sync(old, n, f)
        if new != old:
            stale.append(page.name)
            if '--check' not in sys.argv:
                page.write_text(new, encoding='utf-8')
    print(('Out of step: ' if '--check' in sys.argv else 'Updated: ') + (', '.join(stale) or 'none'))
    sys.exit(1 if stale and '--check' in sys.argv else 0)
