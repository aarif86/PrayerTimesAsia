# Still pending

Updated 12 December 2026. The same items are on the GitHub Project board (Issues).
What's already in the app is in [docs/website/changelog.md](docs/website/changelog.md),
and where it's heading is in [docs/website/roadmap.md](docs/website/roadmap.md).

## Waiting on you (the owner)

### Stores

- [ ] **Release the next update** - iPhone and Mac 1.2.3, Android phone and watch, and Windows 1.0.1004 were all in store review on 12 December. Once they pass, the fixes in draft pull requests #487 to #491 (and this list) go into the next update after you OK them.
- [ ] **Google Play location form** - saved 12 December for precise location (Search nearby masjids). Due 28 January 2027, so check Play Console shows it accepted.
- [ ] **Samsung Galaxy Store** - upload Play's signed APK. Steps in the thread "Publish on Samsung Galaxy Store".
- [ ] **Time Sensitive prayer alerts on iPhone** - capability ticked and profile regenerated 28 Nov. Check the GitHub secret APPLE_PROVISIONING_PROFILE_BASE64 holds the new profile.

### Choices only you can make

- [ ] **Colour Bands contrast** - some small text on Colour Bands is hard to read (tester report, 30 Nov). A fix changes the approved look, so it waits for your mockup OK.
- [ ] **Web version label** - the web app still says 1.0.0 (web) in Settings. Pick what it should say.
- [ ] **Falak slider** - which Asr setting it should start on.
- [ ] **"Pending shariah review" chip** on the flight prayer plan - keep it until a scholar has read the flight rules, or take it off.

### Checks by people

- [ ] **Sarawak twelve zones, 1 January 2027** - Jabatan Mufti Sarawak uses twelve zones while e-Solat still lists nine. The apps now read the mufti's times from our own feeds copy (see [docs/sarawak-2027.md](docs/sarawak-2027.md)), copied from Ragib's simplesolat-data with credit. Left: merge so the feeds workflow publishes `my-swm01.json` to `my-swm12.json`, release the phone apps, and compare one phone in Bario, Miri and Kuching with the mufti's timetable in January.
- [ ] **Selangor nine districts, 1 January 2027** - JAKIM published the nine codes in December 2026 and the apps now use them (see [docs/selangor-2027.md](docs/selangor-2027.md)). Left: release the phone apps with it, and compare one phone in Shah Alam, Klang and Sabak Bernam with the masjid's timetable in January.
- [ ] **Hadith grades** - a scholar glances at the grades added in #491 (Tirmidhi 747 hasan, Tirmidhi 807 sahih, Abu Dawud 393 hasan sahih, Abu Dawud 400 sahih).
- [ ] **Falak committee review** - send [docs/falak-review.md](docs/falak-review.md) to the MUIS Falak Committee. Their notes go on the board.
- [ ] **Worldwide sources** - read [docs/worldwide-times.md](docs/worldwide-times.md) (ideally with the falak committee) and tell Claude anything to change.
- [ ] **Native speakers** - Malay and Indonesian for the app, website and store text; Arabic, Urdu, Bangla, Turkish and French for the website pages and prayer names. New app words from #487 to #491 (devices group, About these times, tracker and flight guide cards) also need a native read.
- [ ] **A quick real-device check** - a friend or a TestFlight tester checks that the alarm really rings, the wrist tap on Apple Watch and Wear OS, and the compass. Your own Mac is too old for the Mac app, so someone with a recent Mac tries it too.

### Information Claude needs

- [ ] **Badal Haji order dates** - when orders open and the last day to order for Hajj 1448, so the Badal card can say "orders now open" in season.
- [ ] **A Vietnam masjid timetable** - to check the times in Vietnam against a real masjid.

### Accounts and safety

- [ ] **Backup person on every account** - one trusted person on the domain, Apple Developer, Google Play, GitHub, Firebase and the salam@ mailbox. Tick them off in [docs/stewardship.md](docs/stewardship.md) (who, never passwords).
- [ ] **Second contact on the domain** - auto-renew is on. Add a second contact email in Hostinger.
- [ ] *(Optional)* **Usage counts (TelemetryDeck)** - paste an App ID into `config/analytics.json`. Steps in [docs/analytics.md](docs/analytics.md).
- [ ] *(Optional)* Move the repo into a Nasar Pte Ltd GitHub organisation.
- [ ] *(Later)* **Diyanet timetable account** - a free account at awqatsalah.diyanet.gov.tr gives Diyanet's exact tables for Türkiye.
- [ ] OK to tidy old work branches.

## Waiting on Claude (do when asked)

- [ ] Apple TV app (the empty App Store draft was deleted 12 December).
- [ ] Time Sensitive alerts in the app: the code asks for them, but the app's entitlements don't list the capability yet. Add it with the fresh signing profile.
- [ ] Retake store screenshots in Malay and Indonesian once the whole app is translated.
- [ ] Badal Haji season wording on the Prayer screen (after the dates arrive), and Badal.my for Malaysian users (when that site is ready).
- [ ] Hari Raya Aidilfitri 1448 prayer sessions: when MUIS posts its list (about early March 2027), type it into `data/eid-sg.json`. Include the non-masjid venues MUIS lists (fields, halls, about 48 of 117 in 2026) with their own lat and lng, since the app matches by spot. Also recheck `data/friday-sg.json` against the MUIS Friday prayers page.
- [ ] Masjid screen pilot with two or three masjids in Singapore.

## Done

- [x] Apple developer account moved to Nasar Pte Ltd (Apple's emails now name NASAR PTE. LTD.).
- [x] iPhone app on the App Store (1.0 on 26 November 2026), Mac app on the Mac App Store, Android phone on Google Play (the Wear OS watch app waits for Google's review, sent again 30 December after a black background and scroll bar fix), Windows app on the Microsoft Store (4 December). Windows releases now run from GitHub (Actions, Release to Microsoft Store).
- [x] Old pull requests read and closed: store listings (#118), masjid screen extras (#115), Malay and Indonesian app (#132, #133), one place for alerts and alarms (#136), Mac app (#137). The Android update message (#56) was closed without merging.
- [x] prayertimes.sg and the designer said yes to the design style with credit (21 Nov 2026). Keep "shared with the blessing of its maker" off unless they say it.
- [x] Google Play listing fixed to mention the watch complication, 12 December.
- [x] Web app and website online, on prayertimes.asia with HTTPS (prayertimesasia.com forwards). Search engines let in on 19 November (soft launch).
- [x] salam@prayertimes.asia mailbox, with a thank-you reply and forwarding.
- [x] Google Play account for Nasar Pte Ltd, verified, D-U-N-S 599628730.
- [x] Apple licence agreement accepted, TestFlight working (build 40 on 20 November).
- [x] App Store listing, screenshots and privacy answers filled in (not submitted).
- [x] London Unified Prayer Timetable key added as a secret.
- [x] One shared set of expected prayer times for iPhone, Android and web tests ([`testdata/`](testdata/)).
