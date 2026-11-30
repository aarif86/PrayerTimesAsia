# Windows app, what is done and what needs a real PC

Updated 30 November 2026. Draft, nothing submitted to the Microsoft Store.

## What is built

The web app inside a small Windows program (Tauri), with a tray icon showing the next prayer and
the time left, optional opening at PC start, and alerts and azan that keep coming with the window
closed. The menu bar can sit on the left or the right, same five looks, light and dark, English,
Malay and Indonesian. Settings has an "On this PC" group with the switches and a What's new page.
See `windows/README.md` for how it fits together.

The `Windows app` workflow builds it on a real Windows machine, opens it once and takes a picture
(`first-open.png` on the run). That proves it builds and starts. It cannot prove clicks, the tray,
notifications, sound or opening at start, so those need a person on a Windows PC.

## Real PC checklist (about 15 minutes)

Install `Prayer Times Asia_1.0.0_x64-setup.exe` from the workflow run (Artifacts, `windows-app`).
Windows may show a blue "unknown publisher" box because this test copy is not signed. Choose
More info, then Run anyway. The Store copy is signed by Microsoft.

1. Opens. The app opens in a window and looks like the web app (side bar on the left).
2. Looks. Settings, Look and feel, try each of the five looks, in light and dark.
3. Side bar. The small arrow under the side bar moves it left and right.
4. Tray icon. An icon appears by the clock (it may be under the small up arrow, drag it out to keep it there).
5. Tooltip. Hover over the tray icon: it says the next prayer and the time left, like "Asr in 2h 33m".
6. Tray menu. Right click the icon: the first line is the same text, then Open and Quit.
7. Left click the icon opens the window.
8. Close the window with the X. The app stays in the tray, and one notification says it is still running.
9. Test alert. Settings, Alerts and alarms, Send a test alert. A Windows notification appears in a few seconds. Close the window first and try again: it still appears.
10. Azan. With the azan switched on for a prayer, the test alert plays the sound. Check it with the window open and again with the window closed.
11. Real prayer. Leave it closed and running through one real prayer time, the notification arrives within a few seconds of the time.
12. Open when this PC starts. Settings, On this PC, switch it on, restart the PC, sign in. The app should be in the tray with no window. Switch it off and confirm it no longer starts.
13. Open it a second time from the Start menu: the first window comes forward, no second copy.
14. Quit from the tray menu really stops it (Task Manager shows no Prayer Times Asia).
15. Screen reader and keyboard. With Narrator on, tab through Prayer and Settings.
16. Windows in Malay or Indonesian, if you have one: the tray text follows the app language.

Tell Claude which step failed and what you saw.

## Microsoft Store steps (after the PC checklist passes)

1. Done 30 November 2026: the Partner Center company account for Nasar Pte Ltd is open (signed in with the owner's Microsoft account, business details from the D-U-N-S number, work email hello@nasardigital.com). Still to do: add the director as a second owner.
2. Done 30 November 2026: the name "Prayer Times Asia" is reserved (Store ID 9PJP1C2L5CWB, in draft, it must be submitted within three months or the name is lost). Its identity values are built into the package script.
3. Run the `Windows app` workflow, download `PrayerTimesAsia_1.0.0.0_x64.msix` from the run.
4. Upload it in a new submission, fill the listing from `docs/store-listings/windows-en.md`, add the ten pictures, answer the age rating questions, set the price to Free.
5. Press submit only after the owner says release. First reviews usually take one to three days.

## Known limits

- The tray shows text only as a tooltip and in the menu. Windows cannot show running text in the tray icon.
- Qibla on a PC has no compass, so it shows the bearing and the map only.
- Windows widgets are a later step.
- The Store package (opening at start through the startup task) can only be tested once it is installed from the Store or a signed test package.
