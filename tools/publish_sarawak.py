"""Sarawak's twelve prayer time zones (Jabatan Mufti Negeri Sarawak) for the apps.

    python3 tools/publish_sarawak.py OUTDIR            publish
    python3 tools/publish_sarawak.py --refresh [YEAR]  read the year again from simplesolat-data

From 1 January 2027 Sarawak has twelve zones. JAKIM's e-Solat still lists the
old nine, so the apps read the mufti's zones from here, as SWM01 to SWM12
(Zon 1 to Zon 12). See docs/sarawak-2027.md.

Reads data/sarawak/<year>.json and writes OUTDIR/my-swm01.json to my-swm12.json,
which the feeds.yml workflow publishes on the `feeds` branch, in the same format
as gb-london.json (local Sarawak time, 24 hour clock):
    {"source": "...", "authority": "...", "zone": "SWM01", "generated": "...",
     "times": {"2027-01-01": {"fajr": "05:10", "sunrise": "06:20", ...}}}

--refresh copies the year from github.com/ragibkl/simplesolat-data (MIT licence,
by Ragib of simplesolat, who told us about the change). Our code SWMnn is his MFSWKnn.
A day whose times are out of order is dropped, so the apps fall back to the calculation for it.
"""
import datetime as dt
import glob
import json
import os
import sys
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PRAYERS = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha']
ZONES = [f'SWM{i:02d}' for i in range(1, 13)]
CDN = 'https://simplesolat-data.netlify.app/prayer-times/MY/MF{code}/{year}-{month:02d}.json'


def minutes(hm):
    h, m = hm.split(':')
    return int(h) * 60 + int(m)


def sane(row):
    if len(row) != 6 or not all(len(t) == 5 and t[2] == ':' for t in row):
        return False
    got = [minutes(t) for t in row]
    return got == sorted(got) and got[0] >= 3 * 60 and got[-1] <= 23 * 60


def refresh(year):
    zones = {}
    for zone in ZONES:
        days = {}
        for month in range(1, 13):
            url = CDN.format(code='SWK' + zone[3:], year=year, month=month)
            req = urllib.request.Request(url, headers={'User-Agent': 'PrayerTimesAsia feeds'})
            with urllib.request.urlopen(req, timeout=60) as r:
                for row in json.load(r):
                    days[row['date']] = [row[p] for p in PRAYERS]
        zones[zone] = days
    path = os.path.join(ROOT, 'data', 'sarawak', f'{year}.json')
    old = json.load(open(path, encoding='utf-8')) if os.path.exists(path) else {}
    doc = {k: old.get(k, '') for k in ('source', 'via', 'note')}
    doc['zones'] = zones
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(doc, f, separators=(',', ':'))
    print(f'{path}: {len(zones)} zones, {len(next(iter(zones.values())))} days each')


def main():
    if len(sys.argv) > 1 and sys.argv[1] == '--refresh':
        refresh(int(sys.argv[2]) if len(sys.argv) > 2 else dt.date.today().year + 1)
        return
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    tables = {}
    for path in sorted(glob.glob(os.path.join(ROOT, 'data', 'sarawak', '*.json'))):
        with open(path, encoding='utf-8') as f:
            doc = json.load(f)
        for zone, days in doc['zones'].items():
            tables.setdefault(zone, {}).update(days)
    cutoff = (dt.date.today() - dt.timedelta(days=40)).isoformat()
    for zone in ZONES:
        times, dropped = {}, 0
        for day, row in sorted(tables.get(zone, {}).items()):
            if day < cutoff:
                continue
            if not sane(row):
                dropped += 1
                continue
            times[day] = dict(zip(PRAYERS, row))
        if not times:
            print(f'my-{zone.lower()}: nothing to publish')
            continue
        doc = dict(source='Jabatan Mufti Negeri Sarawak, Sarawak prayer time zones', authority='Jabatan Mufti Negeri Sarawak',
                   url='https://muftinegeri.sarawak.gov.my/', via='github.com/ragibkl/simplesolat-data (MIT)', zone=zone,
                   generated=dt.datetime.now(dt.timezone.utc).isoformat(timespec='seconds'), times=times)
        with open(os.path.join(out, f'my-{zone.lower()}.json'), 'w', encoding='utf-8') as f:
            json.dump(doc, f, separators=(',', ':'))
        days = sorted(times)
        print(f'my-{zone.lower()}: {len(days)} days {days[0]} to {days[-1]}' + (f', {dropped} dropped' if dropped else ''))


if __name__ == '__main__':
    main()
