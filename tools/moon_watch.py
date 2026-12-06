#!/usr/bin/env python3
"""Moon sighting watcher: reads the official announcement of the first day of
Ramadan or Syawal and, only when every safety check passes, records it in
data/calendar.json (the apps already read that file) and reports what to send.

    python3 tools/moon_watch.py               # look now (dry run: changes nothing)
    python3 tools/moon_watch.py --apply       # also write data/calendar.json
    python3 tools/moon_watch.py --now 2027-02-06T19:00:00+08:00   # pretend it is then

Safety rules (a wrong card on a lock screen costs trust, so nothing is guessed):
  1. Only runs near an expected sighting evening taken from data/calendar.json.
  2. The text must say "first day of Ramadan/Syawal ... falls on <full date>".
  3. That date must be within one day of the expected date. Other authorities
     are compared with the MUIS expected date (South East Asia stays within a day).
  4. Singapore: the official MUIS release alone is enough (its RSS line and its
     page must agree). Malaysia, Indonesia, Brunei: at least two different
     sources must agree on the same date (see config/moon-watch.json).
  5. Anything unclear, or two sources that disagree, means HOLD: nothing is
     sent and the owner is told (exit code 3, message in the output).
Exit codes: 0 nothing to do or done, 3 hold (needs the owner), 2 error.
"""
import argparse
import datetime as dt
import html
import json
import pathlib
import re
import sys
import urllib.request
from zoneinfo import ZoneInfo

ROOT = pathlib.Path(__file__).resolve().parent.parent
CAL = ROOT / 'data' / 'calendar.json'
CFG = ROOT / 'config' / 'moon-watch.json'
SGT = ZoneInfo('Asia/Singapore')
UA = 'PrayerTimesAsiaMoonWatch/1.0 (+https://prayertimes.asia)'

MONTHS = {m: i + 1 for i, m in enumerate(
    ['january', 'february', 'march', 'april', 'may', 'june', 'july', 'august', 'september', 'october', 'november', 'december'])}
MONTHS.update({  # Malay and Indonesian names
    'januari': 1, 'februari': 2, 'mac': 3, 'mei': 5, 'jun': 6, 'julai': 7, 'ogos': 8, 'oktober': 10, 'disember': 12,
    'maret': 3, 'juni': 6, 'juli': 7, 'agustus': 8, 'desember': 12, 'pebruari': 2, 'nopember': 11})
EVENT_WORDS = {'1_ramadan': r'ramadh?an|ramadan', '1_syawal': r'sy?awal|shawwal'}
DATE_RE = r'(?P<d>\d{1,2})\s+(?P<m>[A-Za-z]+)\s+(?P<y>\d{4})'
ANY_EVENT = r'(?P<event>ramadh?an|sy?awal|shawwal)'
# "... first day of Ramadan 1447H/2026 falls on Thursday, 19 February 2026"
# "... first day of fasting for the month of Ramadan falls on 2 March 2025"
# "... awal Ramadan 1447H/2026 jatuh pada Khamis, 19 Februari 2026"
SENTENCE = re.compile(
    r'(?:first day (?:of fasting for )?(?:of )?(?:the month of )?|awal )' + ANY_EVENT + r'[^.]{0,60}?'
    r'(?:falls on|jatuh pada)\s+(?:[A-Za-z\']+,?\s+)?' + DATE_RE, re.I)


class Hold(Exception):
    """Something is unclear: do not send, ask the owner."""


def now_sgt(arg=None):
    return dt.datetime.fromisoformat(arg).astimezone(SGT) if arg else dt.datetime.now(SGT)


def fetch(url, timeout=25):
    req = urllib.request.Request(url, headers={'User-Agent': UA})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read().decode('utf-8', 'replace')


def to_text(raw):
    raw = re.sub(r'(?is)<script.*?</script>|<style.*?</style>', ' ', raw)
    return re.sub(r'\s+', ' ', html.unescape(re.sub(r'<[^>]+>', ' ', raw))).strip()


def parse_date_for(text, event):
    """The one full date the text gives for this event, or None. Two different dates is a Hold."""
    found = set()
    for m in SENTENCE.finditer(text):
        if not re.fullmatch(EVENT_WORDS[event], m.group('event'), re.I):
            continue
        month = MONTHS.get(m.group('m').lower())
        if not month:
            continue
        try:
            found.add(dt.date(int(m.group('y')), month, int(m.group('d'))))
        except ValueError:
            continue
    if len(found) > 1:
        raise Hold(f'the text gives two different dates for {event}: {sorted(map(str, found))}')
    return next(iter(found), None)


def expected_events(cal, now):
    """Events whose sighting evening is near: sighting evening is two days before day one.
    MUIS's entry stays the reference even after MUIS has announced, so the others are still watched."""
    out = []
    for a in cal['announcements']:
        if a['event'] not in ('1_ramadan', '1_syawal') or a['authority'] != 'MUIS':
            continue   # MUIS's date (expected, or announced) is the reference the others are compared with
        day1 = dt.date.fromisoformat(a['date'])
        sighting = day1 - dt.timedelta(days=2)
        start = dt.datetime.combine(sighting - dt.timedelta(days=1), dt.time(12, 0), SGT)
        end = dt.datetime.combine(day1, dt.time(6, 0), SGT)
        if start <= now <= end:
            out.append((a, day1))
    return out


def already_announced(cal, authority, event, year):
    return any(a['authority'] == authority and a['event'] == event and a['hijri_year'] == year and a['status'] == 'announced'
               for a in cal['announcements'])


# ---- sources -------------------------------------------------------------

def read_muis(event, expected, get=fetch):
    """MUIS media releases RSS, then the release page itself. Both must give the same date."""
    cfg = json.loads(CFG.read_text())['sources']['MUIS']
    feed = get(cfg['rss'])
    items = re.findall(r'(?s)<item>(.*?)</item>', feed)
    seen = []
    for it in items:
        title = html.unescape(re.search(r'<title>(.*?)</title>', it, re.S).group(1))
        if not re.search(EVENT_WORDS[event], title, re.I) or not re.search(r'announcement|pengisytiharan', title, re.I):
            continue
        desc = html.unescape(re.search(r'<description>(.*?)</description>', it, re.S).group(1))
        link = re.search(r'<link>(.*?)</link>', it, re.S).group(1).strip()
        d_rss = parse_date_for(desc, event)
        if d_rss and abs((d_rss - expected).days) <= 1:
            seen.append((d_rss, link, title))
    if not seen:
        return None
    dates = {d for d, _, _ in seen}
    if len(dates) > 1:
        raise Hold(f'MUIS releases give different dates {sorted(map(str, dates))}')
    # check the English release page (the Malay one only has to agree in the feed)
    d, link, title = next((x for x in seen if not x[2].lower().startswith('pengisytiharan')), seen[0])
    if not link.startswith('https://www.muis.gov.sg/'):
        raise Hold(f'unexpected MUIS link {link}')
    page = to_text(get(link))
    d_page = parse_date_for(page, event)
    if d_page != d:
        raise Hold(f'MUIS RSS says {d} but the page says {d_page}')
    return {'date': d, 'url': link, 'name': 'MUIS', 'title': title}


def read_text_source(src, event, expected, get=fetch):
    """A generic page or feed: the full sentence must be found. Used for the 2 source rule."""
    text = to_text(get(src['url']))
    # the page must name the country or authority, so another country's announcement can never count
    words = src.get('must_mention') or []
    if not words or not any(re.search(w, text, re.I) for w in words):
        return None
    d = parse_date_for(text, event)
    if d and abs((d - expected).days) <= 1:
        return {'date': d, 'url': src['url'], 'name': src['name']}
    return None


def decide(authority, event, expected, get=fetch):
    cfg = json.loads(CFG.read_text())
    if authority == 'MUIS':
        r = read_muis(event, expected, get)
        return [r] if r else []
    hits, dates = [], set()
    for src in cfg['sources'].get(authority, {}).get('sources', []):
        if not src.get('enabled', True):
            continue
        try:
            r = read_text_source(src, event, expected, get)
        except Hold:
            raise
        except Exception as e:  # a source being down is normal; it just does not count
            print(f'  {src["name"]}: could not read ({e})')
            continue
        if r:
            hits.append(r)
            dates.add(r['date'])
    if len(dates) > 1:
        raise Hold(f'{authority}: sources disagree {sorted(map(str, dates))}: ' + ', '.join(h['name'] for h in hits))
    names = {h['name'] for h in hits}
    need = cfg['sources'].get(authority, {}).get('need', 2)
    if hits and len(names) < need:
        raise Hold(f'{authority}: only {sorted(names)} agree so far (need {need} different sources)')
    return hits


def record(cal, authority, country, event, year, hits, now):
    d = hits[0]['date']
    cal['announcements'].append({
        'event': event, 'hijri_year': year, 'authority': authority, 'country': country,
        'date': d.isoformat(), 'status': 'announced', 'basis': 'rukyah' if authority != 'MUIS' else 'hisab',
        'source_url': hits[0]['url'], 'announced_at': now.isoformat(timespec='minutes')})
    # an announced date for MUIS replaces its own expectation, others keep MUIS's expected one
    if authority == 'MUIS':
        cal['announcements'] = [a for a in cal['announcements'] if not (
            a['authority'] == 'MUIS' and a['event'] == event and a['hijri_year'] == year and a['status'] == 'expected')]
    return d, year


def main(argv=None, get_override=None):
    ap = argparse.ArgumentParser()
    ap.add_argument('--apply', action='store_true')
    ap.add_argument('--now')
    ap.add_argument('--json-out', help='write what happened here (for the workflow)')
    args = ap.parse_args(argv)
    now = now_sgt(args.now)
    cal = json.loads(CAL.read_text())
    cfg = json.loads(CFG.read_text())
    result = {'now': now.isoformat(timespec='minutes'), 'sent': [], 'hold': [], 'waiting': [], 'key': ''}
    near = expected_events(cal, now)
    if not near:
        print('No sighting evening near. Nothing to do.')
    for exp, day1 in near:
        result['key'] = f"{exp['event']} {exp['hijri_year']}"
        for authority, info in cfg['authorities'].items():
            if already_announced(cal, authority, exp['event'], exp['hijri_year']):
                continue
            print(f'{authority} {exp["event"]}: looking (expected {day1})')
            try:
                hits = decide(authority, exp['event'], day1, get_override or fetch)
            except Hold as h:
                print(f'  HOLD: {h}')
                result['hold'].append({'authority': authority, 'event': exp['event'], 'why': str(h)})
                continue
            except (OSError, ValueError) as e:  # the site is down or changed: same as "not yet", the late check still alerts
                print(f'  could not read the source ({e})')
                hits = []
            if not hits:
                late = dt.datetime.combine(day1 - dt.timedelta(days=2), dt.time(23, 30), SGT)
                if now > late:
                    why = f'nothing found by 11:30 pm on the sighting night ({authority})'
                    print(f'  HOLD: {why}')
                    result['hold'].append({'authority': authority, 'event': exp['event'], 'why': why})
                    continue
                print('  not announced yet')
                result['waiting'].append({'authority': authority, 'event': exp['event']})
                continue
            d, year = record(cal, authority, info['country'], exp['event'], exp['hijri_year'], hits, now)
            print(f'  CONFIRMED {d} by {authority} from {", ".join(h["name"] for h in hits)}')
            result['sent'].append({'authority': authority, 'country': info['country'], 'event': exp['event'],
                                   'date': d.isoformat(), 'sources': [h['url'] for h in hits]})
    if args.apply and result['sent']:
        CAL.write_text(json.dumps(cal, indent=2, ensure_ascii=False) + '\n')
    if args.json_out:
        pathlib.Path(args.json_out).write_text(json.dumps(result, indent=2))
    return 3 if result['hold'] else 0


if __name__ == '__main__':
    sys.exit(main())
