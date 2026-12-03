"""New Zealand's FIANZ prayer timetables for the apps.

    python3 tools/publish_fianz.py OUTDIR

Reads data/fianz/<year>.json (the timetables FIANZ publishes for 20 cities at
https://fianz.com/prayer-times/, read by hand because the site needs a browser)
and writes OUTDIR/nz-<city>.json, which the feeds.yml workflow publishes on
the `feeds` branch, in the same format as gb-london.json (local New Zealand
times, 24 hour clock):
    {"source": "...", "authority": "...", "city": "Auckland", "generated": "...",
     "times": {"2026-12-01": {"fajr": "04:12", "sunrise": "05:59", ...}}}

Each day is checked against the FIANZ method with that city's own angles. A
day more than 20 minutes off, or out of order, is dropped (Whangarei's
December 2026 table on the site is about 2 hours 40 minutes off), so the apps
fall back to the calculation for it. Days without a table, such as January,
also use the calculation.
"""
import datetime as dt
import glob
import json
import math
import os
import sys
from zoneinfo import ZoneInfo

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from reference_engine import compute  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PRAYERS = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha']
NZ = ZoneInfo('Pacific/Auckland')
MAX_OFF = 20

# name, latitude, longitude, Fajr angle, Isha angle (the same list as the fianz method's nearestAngles)
CITIES = [
    ('Whangarei', -35.7251, 174.3237, 18, 18), ('Auckland', -36.8485, 174.7633, 18, 18),
    ('Tauranga', -37.6878, 176.1651, 17, 16.5), ('Hamilton', -37.787, 175.279, 18, 18),
    ('Rotorua', -38.1368, 176.2497, 17, 17), ('Taupo', -38.6857, 176.0702, 17, 17),
    ('New Plymouth', -39.0556, 174.0752, 17, 17), ('Napier', -39.4928, 176.912, 16, 15),
    ('Hawera', -39.5917, 174.2833, 17, 17), ('Taihape', -39.6764, 175.7975, 17, 17),
    ('Palmerston North', -40.3523, 175.6082, 17, 17), ('Masterton', -40.9597, 175.6575, 17, 17),
    ('Nelson', -41.2706, 173.284, 16, 15), ('Wellington', -41.2865, 174.7762, 16, 15),
    ('Blenheim', -41.5134, 173.9612, 15.5, 15), ('Christchurch', -43.5321, 172.6362, 16, 15),
    ('Queenstown', -45.0312, 168.6626, 16, 15), ('Dunedin', -45.8788, 170.5028, 16, 15),
    ('Gore', -46.0988, 168.9456, 16, 15), ('Invercargill', -46.4132, 168.3538, 16, 15),
]


def slug(name):
    return name.lower().replace(' ', '-')


def minutes(hm):
    h, m = hm.split(':')
    return int(h) * 60 + int(m)


def good(date, row, lat, lng, fajr, isha):
    got = [minutes(t) for t in row]
    if got != sorted(got):
        return False
    noon = dt.datetime(date.year, date.month, date.day, 12, tzinfo=NZ)
    tz = noon.utcoffset().total_seconds() / 3600
    calc = compute(date, lat, lng, tz, fajr, isha)
    return all(abs(m - calc[p] * 60) <= MAX_OFF for p, m in zip(PRAYERS, got))


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    tables = {}
    for path in sorted(glob.glob(os.path.join(ROOT, 'data', 'fianz', '*.json'))):
        with open(path, encoding='utf-8') as f:
            doc = json.load(f)
        for name, days in doc['cities'].items():
            tables.setdefault(name, {}).update(days)
    cutoff = (dt.date.today() - dt.timedelta(days=40)).isoformat()
    for name, lat, lng, fajr, isha in CITIES:
        times, dropped = {}, 0
        for day, row in sorted(tables.get(name, {}).items()):
            if day < cutoff:
                continue
            if len(row) != 6 or not good(dt.date.fromisoformat(day), row, lat, lng, fajr, isha):
                dropped += 1
                continue
            times[day] = dict(zip(PRAYERS, row))
        if not times:
            print(f'nz-{slug(name)}: nothing to publish')
            continue
        doc = dict(source='FIANZ prayer timetable', authority='Federation of Islamic Associations of New Zealand',
                   url='https://fianz.com/prayer-times/', city=name,
                   generated=dt.datetime.now(dt.timezone.utc).isoformat(timespec='seconds'), times=times)
        with open(os.path.join(out, f'nz-{slug(name)}.json'), 'w', encoding='utf-8') as f:
            json.dump(doc, f, separators=(',', ':'))
        days = sorted(times)
        print(f'nz-{slug(name)}: {len(days)} days {days[0]} to {days[-1]}' + (f', {dropped} dropped' if dropped else ''))


if __name__ == '__main__':
    main()
