"""Builds a believable phone snapshot for the watch emulator check and prints it as JSON.
Usage: emulator_check.py <look>. Times are placed around the emulator's clock (UTC)."""
import json, sys, time, datetime as dt

look = sys.argv[1]
now = int(time.time())
day0 = now - now % 86400
names = [("fajr", "Subuh", 5 * 3600 + 41 * 60), ("sunrise", "Syuruk", 7 * 3600 + 5 * 60),
         ("dhuhr", "Zohor", 13 * 3600 + 10 * 60), ("asr", "Asar", 16 * 3600 + 20 * 60),
         ("maghrib", "Maghrib", 19 * 3600 + 10 * 60), ("isha", "Isyak", 20 * 3600 + 20 * 60)]
entries = []
for d in range(-1, 7):
    for p, n, s in names:
        t = day0 + d * 86400 + s
        entries.append({"p": p, "name": n, "t": t,
                        "time": dt.datetime.utcfromtimestamp(t).strftime("%-I:%M %p")})
alerts = {"fajr": "Alarm", "dhuhr": "Azan", "asr": "Notification", "maghrib": "Notification", "isha": "Off", "sunrise": "Off"}
keys = {"Alarm": "alarm", "Azan": "azan", "Notification": "notify", "Off": "off"}
print(json.dumps({"v": 1, "place": "Singapore", "style": look, "lat": 1.35, "lon": 103.82,
                  "qibla": 293.4, "qiblaPoint": "WNW", "qiblaKm": "7,282 km", "entries": entries,
                  "alerts": alerts, "alertKeys": {p: keys[a] for p, a in alerts.items()}}))
