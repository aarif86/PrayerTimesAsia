# Moon sighting card

On the evening the moon is looked for, the Prayer screen offers "Tell me when it is announced".
iPhone gets a Lock Screen card that turns into "Ramadan is confirmed! Ramadan Kareem" (or Hari Raya)
on every following phone at once. Android gets one branded notification. We keep nothing about the person.

## How it works

1. `.github/workflows/moon-watch.yml` runs every 10 minutes and does nothing unless a sighting evening is near
   (taken from the MUIS expected dates in `data/calendar.json`).
2. `tools/moon_watch.py` reads the official announcement. It sends only if the wording matches, the date is within
   one day of expected, and (Malaysia, Indonesia, Brunei) two different sources agree. Anything unclear is a HOLD:
   nothing is sent and a GitHub issue asks the owner. Singapore is verified against the real 2025 and 2026 MUIS
   releases (`testdata/moonwatch/`). The other three sources in `config/moon-watch.json` are switched off until
   someone checks each page on a dry run.
3. When confirmed it writes the announced date into `data/calendar.json` (the apps already read that file, so
   Ramadan and Raya days also follow the announcement) and rebuilds the bundled copies.
4. `tools/moon_send.py` sends one Apple broadcast per authority (iOS 18). iOS 17 and Android turn the card
   into the greeting when the phone next looks (the phone checks every 10 minutes on the sighting evening).

## Owner steps (nothing here is done for you)

1. Dry run first. In GitHub, Actions, Moon sighting watch, Run workflow, with `now` set to
   `2026-02-17T20:00:00+08:00`. It should say nothing is sent for 2027 dates (no sighting evening near) and show
   how each source reads. Before Ramadan, try `2027-02-06T20:00:00+08:00` the same way.
2. Apple: Certificates, Identifiers, the app, Push Notifications, enable Broadcast. Create an APNs key
   (Keys, Apple Push Notifications service). Keep the .p8.
3. Add secrets `APNS_KEY_ID`, `APNS_TEAM_ID`, `APNS_KEY_P8`. Run `tools/moon_channels.py` once to create one
   channel per authority and paste the ids into `config/moon-watch.json` (`channels`).
4. The iPhone app needs the Push Notifications entitlement (`aps-environment`) added to `ios/project.yml` once the
   App ID has it. Until then the card still works without the broadcast (it updates when the app opens).
5. Turn it live: repository variable `MOON_WATCH_LIVE` = `true`. Until then it is a dry run.
6. Privacy forms: the broadcast keeps no list of phones on our side. Apple counts subscribers only.
