# Sarawak 2027: twelve prayer time zones

Updated 30 Dec 2026 (Singapore time). Plain summary first, details after.

## What changes

From 1 January 2027 Jabatan Mufti Negeri Sarawak has twelve prayer time zones instead of eight (nine on e-Solat with Kampung Patarikan). JAKIM's e-Solat still lists the old nine, so an app that follows only e-Solat shows the old times. The biggest change is Bario, where Subuh is 6 to 8 minutes earlier. Belaga, Kapit and Song are up to 5 minutes earlier. Kuching stays the same.

Ragib, who makes simplesolat, told us on 27 Dec 2026 and said we may use his data and his API with no credit needed.

## Our codes

Our own codes are SWM01 to SWM12 (the mufti's Zon 1 to Zon 12). Ragib calls the same zones MFSWK01 to MFSWK12.

| Code | Mufti zone | Main places | Until 31 Dec 2026 |
|------|-----------|-------------|-------------------|
| SWM01 | Zon 1 | Bario, Ba'kelalan | SWK02 |
| SWM02 | Zon 2 | Merapok, Kampung Patarikan | SWK01 |
| SWM03 | Zon 3 | Lawas, Limbang | SWK01 |
| SWM04 | Zon 4 | Belaga, Long Busang | SWK03 |
| SWM05 | Zon 5 | Miri, Marudi, Subis | SWK02 |
| SWM06 | Zon 6 | Bintulu, Sebauh, Tatau | SWK03 |
| SWM07 | Zon 7 | Kapit, Song, Bukit Mabong | SWK04 |
| SWM08 | Zon 8 | Sibu, Mukah, Dalat | SWK04 |
| SWM09 | Zon 9 | Sarikei, Matu, Julau | SWK05 |
| SWM10 | Zon 10 | Sri Aman, Betong, Saratok | SWK06 |
| SWM11 | Zon 11 | Samarahan, Serian, Simunjan | SWK07 |
| SWM12 | Zon 12 | Kuching, Bau, Lundu | SWK08 |

The last column is the e-Solat zone the apps ask for on a day in 2026, so 31 December still uses e-Solat. Zon 1 and Zon 7 each cover parts of two old zones, so for those two the 2026 column is the larger part.

## How the apps get the times

- `data/sarawak/2027.json` holds the twelve tables, copied from simplesolat-data (MIT licence) on 30 Dec 2026.
- `tools/publish_sarawak.py` (run by the feeds workflow) publishes `my-swm01.json` to `my-swm12.json` on the `feeds` branch, the same format as `gb-london.json`. The apps never call Ragib's API, so nothing leaves the phone except a plain file download.
- If the feed cannot be read, the app calculates until it can (it tries again within half an hour). It does not use e-Solat's old zone as a stand in, because that table would be saved for the whole year.
- A zone someone pinned before this change (plain SWK01 to SWK09) keeps its meaning: from 2027 it is the mufti zone of that old zone nearest to them (SWK09, Kampung Patarikan, becomes SWM02). A pick from the new list is saved as SWM01 and so on.
- Calendar feeds for the old SWK codes keep being built from e-Solat. There is no calendar feed for SWM codes.

## What the data shows (compared 30 Dec 2026)

Against e-Solat's 2027 tables for the old zones, eight of the twelve zones have identical times to an old zone for the whole year (Zon 2, 3, 6, 8, 9, 10, 11 and 12). Zon 5 is within 1 minute. Zon 4 and Zon 7 differ by up to 3 to 5 minutes. Zon 1 differs by up to 9 minutes. That matches what Ragib wrote.

## Next year

Run `python3 tools/publish_sarawak.py --refresh 2028` in late 2027 to copy the next year. If JAKIM adopts the twelve zones, e-Solat will carry them and this can go.

## Still to check

- Compare one phone in Bario, Miri and Kuching with the mufti's own timetable in January.
- The zone boundaries use one point per district, so a place near a border can land in the next zone. A district map would be exact.
