# Alerts: real-phone test script

Why: "alerts stopped" and "azan cut off" is the number one complaint about every prayer app. The code is checked on paper and in tests, but only a real phone can prove it. Plain steps, about 20 minutes per phone. Tick each line.

Do this on: one current iPhone, one old iPhone (iPhone X or similar), one Android phone, one low-end Android phone.

## Before you start
1. Install the TestFlight or internal-testing build. Open it, choose a city, turn alerts on, allow notifications.
2. Alerts and alarms, "Send a test alert". Lock the phone. It must ring within a few seconds.

## The tests
| # | Do this | Pass looks like |
|---|---|---|
| 1 | Silent switch on (iPhone) / phone on vibrate (Android) | Test alert still comes. Azan sound follows what the app says on its Alerts screen. |
| 2 | Do Not Disturb or a Focus on | Time Sensitive alert (iPhone) or alarm (Android) still comes when "Ring through Focus" is on. Off means quiet, as promised. |
| 3 | Battery saver / Low Power Mode on | Next real prayer alert arrives on time. |
| 4 | Restart the phone, do NOT open the app | Next real prayer alert arrives on time. |
| 5 | Change the phone's time zone (or fly) | Open the app: times and alerts follow the new place. |
| 6 | Do not open the app for 3 days | iPhone: alerts keep coming (background top-up, no promise from Apple). Android: alerts keep coming. After 10 days, iPhone shows the quiet "Keep your prayer alerts going" reminder. |
| 7 | Watch one full day | Exactly one alert per prayer. No repeats, no alert at a strange hour. |
| 8 | Full azan (not short) | Android plays it all. iPhone notifications stop at 30 seconds (Apple's limit), the alarm route plays all. |
| 9 | Swipe the app away from the app switcher | Alerts still come (iPhone: yes. Android: some brands stop apps, see "Check my phone"). |
| 10 | Turn early reminders and nudges on | Five prayers still last about a week. |

## Write down
Phone model, system version, which test, pass or fail, a screenshot of the Alerts screen "Alerts not firing?" line.
Send failures to salam@prayertimes.asia or tell the owner.
