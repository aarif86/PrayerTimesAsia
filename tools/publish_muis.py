"""MUIS timetables that aren't on data.gov.sg yet, for the apps.

    python3 tools/publish_muis.py OUTDIR

MUIS publishes each year's Prayer Timetable as a PDF on muis.gov.sg before the
dataset reaches data.gov.sg (2027 was out in December 2026, with no dataset).
Those years are copied by hand into data/muis/<year>.json and published here as
OUTDIR/sg-muis.json, in the same format as gb-london.json (Singapore time,
24 hour clock):
    {"source": "...", "authority": "...", "generated": "...",
     "times": {"2027-01-01": {"fajr": "05:44", "sunrise": "07:08", ...}}}

The apps read it only for a year with no data.gov.sg dataset in
config/official-sources.json, so the authority's own dataset always wins once
it exists.

Each day is checked against the MUIS method for central Singapore. A day more
than 5 minutes off, or out of order, is left out and named in the log, so a
copying mistake never reaches anyone's phone; the apps use the calculation for
that day.
"""
import datetime as dt
import glob
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from reference_engine import final_minutes  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PRAYERS = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha']
CENTRE = (1.3521, 103.8198)
MAX_OFF = 5


def minutes(hm):
    h, m = hm.split(':')
    return int(h) * 60 + int(m)


def check(day, row):
    got = [minutes(t) for t in row]
    if len(row) != 6 or got != sorted(got):
        return 'out of order'
    calc = final_minutes(dt.date.fromisoformat(day), *CENTRE, 8, 'muis')
    off = [p for p, m in zip(PRAYERS, got) if abs(calc[p] - m) > MAX_OFF]
    return f'{", ".join(off)} more than {MAX_OFF} minutes from the MUIS method' if off else None


def load():
    days = {}
    for path in sorted(glob.glob(os.path.join(ROOT, 'data', 'muis', '*.json'))):
        with open(path, encoding='utf-8') as f:
            days.update(json.load(f)['days'])
    return days


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    days = load()
    times = {}
    for d, row in sorted(days.items()):
        why = check(d, row)
        if why:
            print(f'sg-muis.json: left out {d}, {why}')
        else:
            times[d] = dict(zip(PRAYERS, row))
    if not times:
        print('sg-muis.json: nothing to publish')
        return
    doc = dict(source='MUIS Prayer Timetable', authority='Majlis Ugama Islam Singapura (MUIS)',
               url='https://www.muis.gov.sg/Media/Islamic-Calendar',
               generated=dt.datetime.now(dt.timezone.utc).isoformat(timespec='seconds'), times=times)
    with open(os.path.join(out, 'sg-muis.json'), 'w', encoding='utf-8') as f:
        json.dump(doc, f, separators=(',', ':'))
    first, last = min(times), max(times)
    print(f'sg-muis.json: {len(times)} days {first} to {last}')


if __name__ == '__main__':
    main()
