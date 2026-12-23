#!/usr/bin/env python3
"""Do JAKIM e-Solat's nine Selangor zones still say what the apps expect?

    python3 tools/check_selangor_2027.py [YEAR]

From 1 January 2027 e-Solat uses SGR01 to SGR09 for Selangor's nine districts.
This asks e-Solat for each code's year and compares 1 January with
the Selangor Mufti Department's own district timetables (muftiselangor.gov.my,
Takwim Solat 2027), so a changed code or a swapped district shows up at once.
See docs/selangor-2027.md.
"""
import json
import sys
import time
import urllib.parse
import urllib.request

URL = "https://www.e-solat.gov.my/index.php?r=esolatApi/takwimsolat&period=duration&zone={zone}"
KEYS = ("fajr", "syuruk", "dhuhr", "asr", "maghrib", "isha")
# 1 January 2027, read from the Mufti Department's PDFs on 22 December 2026.
# None: that district's PDF could not be read then, so only the day count is checked.
MUFTI = {
    "SGR01": ("Hulu Selangor", "06:06 07:18 13:20 16:42 19:16 20:31"),
    "SGR02": ("Gombak", "06:04 07:18 13:19 16:42 19:16 20:31"),
    "SGR03": ("Petaling", "06:04 07:18 13:19 16:42 19:16 20:31"),
    "SGR04": ("Hulu Langat", "06:03 07:17 13:18 16:41 19:16 20:30"),
    "SGR05": ("Sepang", "06:03 07:17 13:19 16:42 19:17 20:31"),
    "SGR06": ("Sabak Bernam", None),
    "SGR07": ("Kuala Selangor", "06:06 07:19 13:20 16:43 19:17 20:32"),
    "SGR08": ("Klang", "06:05 07:18 13:20 16:43 19:18 20:32"),
    "SGR09": ("Kuala Langat", "06:04 07:18 13:20 16:43 19:18 20:32"),
}


def fetch(zone: str, year: int):
    body = urllib.parse.urlencode({"datestart": f"{year}-01-01", "dateend": f"{year}-12-31"}).encode()
    req = urllib.request.Request(URL.format(zone=zone), data=body, headers={"User-Agent": "PrayerTimesAsia-check"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read().decode("utf-8")).get("prayerTime") or []


def main() -> int:
    year = int(sys.argv[1]) if len(sys.argv) > 1 else 2027
    bad = 0
    for zone, (district, expected) in MUFTI.items():
        try:
            rows = fetch(zone, year)
        except Exception as e:  # network or JSON problem: say so, keep going
            print(f"{zone} {district}: could not read ({e})")
            bad += 1
            continue
        first = " ".join(rows[0][k][:5] for k in KEYS) if rows else "no days"
        ok = len(rows) >= 365 and (year != 2027 or expected is None or first == expected)
        bad += not ok
        note = "ok" if ok else f"CHECK, the Mufti Department has {expected}"
        print(f"{zone} {district}: {len(rows)} days, 1 Jan {first}  {note}")
        time.sleep(1)  # be gentle with e-Solat
    print(f"\n{9 - bad} of 9 zones as expected.")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
