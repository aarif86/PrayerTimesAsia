# Selangor 2027: nine district timetables

Updated 22 Dec 2026 (Singapore time). Plain summary first, details after.

## What changes

From 1 January 2027, Selangor has nine district timetables instead of three zones. JAKIM e-Solat now has them as SGR01 to SGR09. **Three codes are reused:** SGR01, SGR02 and SGR03 are single districts from 1 January, and were larger zones until 31 December 2026.

| Code | From 1 January 2027 | Until 31 December 2026 the district used |
|------|---------------------|------------------------------------------|
| SGR01 | Hulu Selangor | SGR01 |
| SGR02 | Gombak | SGR01 |
| SGR03 | Petaling | SGR01 |
| SGR04 | Hulu Langat | SGR01 |
| SGR05 | Sepang | SGR01 |
| SGR06 | Sabak Bernam | SGR02 |
| SGR07 | Kuala Selangor | SGR02 |
| SGR08 | Klang | SGR03 |
| SGR09 | Kuala Langat | SGR03 |

## An app without this change

It keeps asking for the old code and gets another district's times from 1 January, with no error. Compared over all of 2027:

- Sabak Bernam: 1 to 4 minutes too early, every prayer, every day.
- Kuala Selangor: 1 to 2 minutes too early.
- Klang and Kuala Langat: up to 2 minutes too early.
- Gombak and Petaling: up to 1 minute early or 2 minutes late.
- Hulu Langat and Sepang: up to 1 minute early or 3 minutes late.
- Hulu Selangor: right.

Released apps also show a card from 1 January telling people in Selangor to follow their masjid.

## How the apps handle it

- `tools/jakim_reference_points.json` holds the nine new codes. `jakimZoneInYear` (web), `jakimZone(_:in:)` (iPhone) and `Official.jakimZoneInYear` (Android) turn a code into the one e-Solat uses for a day's year. So 31 December uses the old zone and 1 January the district, and saved tables stay under e-Solat's own code and year.
- A zone someone pinned before this change (plain SGR01 to SGR03) keeps its meaning: from 2027 it is the district of that old zone nearest to them. A pick from the new list is saved as `SGR02-2027`.
- The feeds workflow builds one calendar per code. A calendar someone already subscribed to by code (my-sgr01 to my-sgr03) becomes that code's new district on 1 January, because the code itself did.
- Run `python3 tools/check_selangor_2027.py` to ask e-Solat again.

## How it was checked (22 Dec 2026)

- e-Solat's 2027 tables for SGR01, SGR02 and SGR03, as read by our own feeds workflow on 21 December, equal the Selangor Mufti Department's PDFs for Hulu Selangor, Gombak and Petaling on the days compared (1 to 10 January and 8 to 14 February).
- SGR04 to SGR09 were read from [simplesolat-data](https://github.com/ragibkl/simplesolat-data), which reads e-Solat. All of them except SGR06 equal the Mufti Department's PDFs on the days compared in January and February. Sabak Bernam's PDF would not open, so SGR06 was not compared.
- e-Solat's own zone list on its website still showed only SGR01 to SGR03.

Sources: muftiselangor.gov.my (Takwim Solat 2027), e-solat.gov.my, Media Selangor (10 Nov 2026).

## Other zones corrected at the same time

e-Solat's list puts Ipoh and Batu Gajah in PRK02, Teluk Intan in PRK05, Bagan Serai and Parit Buntar in PRK06, Rompin in PHG07, and Genting Highlands and Bukit Fraser in PHG06. The apps had them in other zones, up to 3 minutes early in Ipoh. `tools/jakim_town_points.json` adds town points so places near a zone's edge find the right one. The nearest point is still a guess close to a border; a district map would be exact.
