# Microsoft Store listing, English (draft, nothing submitted)

For Prayer Times Asia for Windows under the Nasar Pte Ltd Partner Center account.
Copy each box as it is. `python3 tools/check_store_copy.py` checks the lengths and
the house style (no colons, no dashes). Malay and Indonesian text comes after the
English is agreed, and needs a native read like the other store text.

Other fields to set by hand in Partner Center:

- Price: Free. No in app purchases. Category: Lifestyle.
- Age rating: everyone (the IARC questionnaire has no sensitive content).
- Privacy policy link: https://prayertimes.asia/privacy.html
- Website: https://prayertimes.asia  Support email: salam@prayertimes.asia
- Screenshots: the ten pictures in `docs/store-listings/windows/screens/` (1366 x 768).
  The Store wants at least one and takes up to ten. Suggested order is the file order.
- App icon (1:1, 300 x 300) and the 2:3 poster: made from the app icon when the listing is filled in.
- Minimum Windows: Windows 10 version 1809. It needs the Edge WebView2 runtime, which comes with Windows 11 and current Windows 10.

## Product listing

### Product name (limit 100)

```text
Prayer Times Asia
```

### Short description (limit 1000)

```text
Prayer times, qibla and falak on your PC, free with no ads. A tray icon by the clock shows the next prayer and the time left, and your alerts and azan still arrive on time with the window closed.
```

### Description (limit 10000)

```text
Know when to pray and which way to face, right from your PC. Prayer Times Asia puts the next prayer and the time left on the icon by your clock, and it keeps your alerts and azan coming on time even when the window is closed.

Made in Asia for Muslims everywhere. It works in 143 countries, and it uses the times your local authority publishes first, such as MUIS in Singapore, JAKIM in Malaysia and Kemenag in Indonesia. When there is no official source for a place, it says plainly that the times are calculated.

What you get on Windows

The next prayer and the time left show when you hover over the icon by the clock. Click it to open the app.

Prayer alerts and azan arrive on time with the window closed. Choose a notification, the short call or the full azan for each prayer, or an alarm for Subuh.

Open it when your PC starts, if you like. It opens quietly by the clock so your alerts are ready. This is off until you switch it on in Settings.

The same app as on iPhone, Android and the web, with five looks to choose from, in light and dark. Put the menu bar on the left or the right.

Prayer times for the day and the month, qibla direction with a map, falak pictures that show how the sun sets each prayer time, and the Hijri calendar.

Travel mode helps when you are away from home, with jamak and qasar guidance for the journey.

Works offline once your times are loaded. Free with no ads, and nothing about you is sold or followed.

Available in English, Malay and Indonesian.

For learning and reminders. Always follow your local religious authority.

Built fisabilillah in Singapore by Ustaz Aarif Raziff and Ustazah Nasibah Hamzah, with Nasar Digital (Nasar Pte Ltd).
```

### What's new in this version (limit 1500)

```text
The first Windows version of Prayer Times Asia. See the next prayer and the time left by your clock, and keep your alerts and azan on time even when the window is closed. You can also choose to open it when your PC starts.
```

## Features (each limit 200, up to 20)

### Feature 1 (limit 200)

```text
Next prayer and time left on the icon by the clock
```

### Feature 2 (limit 200)

```text
Alerts and azan on time, even with the window closed
```

### Feature 3 (limit 200)

```text
Official times from your local authority, such as MUIS, JAKIM and Kemenag
```

### Feature 4 (limit 200)

```text
Five looks in light and dark, with the menu bar on the left or right
```

### Feature 5 (limit 200)

```text
Qibla with a map, falak pictures, Hijri calendar and travel mode
```

### Feature 6 (limit 200)

```text
Free with no ads, works offline, in English, Malay and Indonesian
```

## Search terms (up to 7, each limit 30)

```text
prayer times
azan
adhan
qibla
salah
muis
jakim
```

## Notes for certification (not shown to the public)

```text
Prayer Times Asia for Windows is our web app inside a small desktop shell (Tauri, using the Microsoft Edge WebView2 runtime). It is packaged with the runFullTrust capability because the shell needs a tray icon and a background timer so prayer alerts arrive on time when the window is closed. It declares one startup task, PrayerTimesAsiaStartup, which is off by default and only starts if the person switches on "Open when this PC starts" in Settings. The app needs no sign in. To test the alerts, open Settings, then Alerts and alarms, then Send a test alert.
```
