# Plain source line and "Match my masjid"

Owner decisions, 29 and 30 Nov 2026.

**Source line.** Under the prayer list in every look: "Times from JAKIM, 2026 timetable · Grade A".
Worked out on the device: "Worked out with the JAKIM method · Grade D" (authority's method) or the
international method's full name. A masjid's own times: "Times from <masjid> · Grade B". The sheet
behind it repeats "Always follow your local religious authority". Words live in data/app-words
(`source.line.*`, `nudge.*`).

**Match my masjid.** Plus or minus 10 minutes per prayer (Subuh, Zohor, Asar, Maghrib, Isyak), in
Settings, only where the times are worked out on the device (kind formula or calculated, no nearby
masjid timetable). Never for published timetables (MUIS, JAKIM, Kemenag, London, Brunei), never for
Imsak or Syuruk, kept on the phone and carried in "Move my settings". The nudge is applied where the
day is resolved, so the list, countdown, alerts, alarms and widgets all follow it. A moved prayer is
named under the source line ("Maghrib +2 min, set by you").

Code: web `core/nudge.ts`, iPhone `Core/Nudge.swift`, Android `core/Nudge.kt`. Tests: web
`tests/nudge.test.ts`, iPhone `NudgeTests.swift`, Android `NudgeTest.kt`.

Not covered: the mosque screen (/tv) has its own settings and ignores the nudge.
