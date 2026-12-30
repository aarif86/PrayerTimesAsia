# Licence notice

Prayer Times Asia: iPhone, Android and web apps, masjid screen and website.
Copyright (C) 2026 Aarif Raziff.

## The code

From 29 October 2026, the code in this repository is licensed under the
**GNU Affero General Public License, version 3 only** ([LICENSE](LICENSE), SPDX: `AGPL-3.0-only`).

In plain words: anyone may use, copy, change and share the apps, including for a
masjid network or another country. If they give a changed version to other people,
or run a changed version as a website or masjid screen, they must share their
changed code under the same licence. Nobody can take this app, close the code and
publish it as their own.

Versions published before 29 October 2026 were under the MIT licence. Copies made
from those versions may stay under MIT. Everything from this change onward is AGPL.

### App store permission

As an additional permission under section 7 of the GNU AGPL, you may distribute
this program, or a version you changed, through app stores (such as Apple's App
Store and Google Play) whose terms add restrictions of their own, as long as you
also offer the complete corresponding source code under the GNU AGPL, free of
charge, for example in a public repository.

## The data

Shared data in [`data/`](data/) (masjid profiles, calendar announcements) is
licensed under **CC-BY 4.0** (see [data/README.md](data/README.md)). Official
timetables belong to their authorities and are credited in each app's Credits screen.

Brunei's timetable (Ministry of Religious Affairs, Brunei) is read by the weekly feeds
workflow from [ruqqq/prayertimes-database](https://github.com/ruqqq/prayertimes-database),
which is under the GNU GPL 3.0, and published on the `feeds` branch with that source named.
A year it doesn't have yet is read from [ragibkl/simplesolat-data](https://github.com/ragibkl/simplesolat-data) (MIT).

Sarawak's twelve prayer time zones (Jabatan Mufti Negeri Sarawak, from 1 January 2027) are copied into
[`data/sarawak/`](data/sarawak/) from [ragibkl/simplesolat-data](https://github.com/ragibkl/simplesolat-data) (MIT licence,
by Ragib of simplesolat, who told us about the change and said anyone may use his data and his API at api.simplesolat.com
with no credit needed). The weekly feeds workflow publishes them on the `feeds` branch with the mufti named as the authority.
The apps read our own copy and never call his API. Thank you, Ragib.

JAKIM's zones by town were checked against [ragibkl/simplesolat-data](https://github.com/ragibkl/simplesolat-data)
(MIT licence, district map from OpenStreetMap contributors under the ODbL), by the maker of simplesolat, who also
told us about JAKIM's Selangor zones for 2027.

## The name and logo

The licence covers the code only. It gives no right to use the name
"Prayer Times Asia", the app icon or the prayertimes.asia address.
See [TRADEMARKS.md](TRADEMARKS.md).

## Contributions

By sending code, designs or translations to this project (a pull request, an
issue form or email), you agree that they are shared under the GNU AGPL 3.0 with
the app store permission above, so the project can publish them in the App Store
and Google Play. See [CONTRIBUTING.md](CONTRIBUTING.md).

## Our promises

Prayer Times Asia is built fisabilillah. It stays free, without ads, without
selling or sharing anyone's data, and open source. See [docs/stewardship.md](docs/stewardship.md).
