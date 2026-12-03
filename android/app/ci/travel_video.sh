#!/usr/bin/env bash
# Records the "Follow me when I travel" flow on a phone emulator for the Google Play background location video.
set -u
OUT="${1:-travel-video}"; mkdir -p "$OUT"
APK=$(ls android/app/build/outputs/apk/debug/*.apk | head -1)
PKG=com.prayertimesasia.app
H="python3 android/app/ci/travel_video.py"
adb install -r "$APK" || exit 1
adb shell settings put secure location_mode 3 2>/dev/null
# first start: skip the guide with a demo-free run, give the app a place by mock GPS
adb emu geo fix 103.9447 1.3731 >/dev/null 2>&1
adb shell am start -W -n $PKG/.MainActivity >/dev/null
sleep 8
adb shell pm grant $PKG android.permission.POST_NOTIFICATIONS 2>/dev/null
# Get through the first-launch screens (place, guide) without recording.
$H "Use my location" 4 noscroll || true
$H "While using the app" 4 noscroll || true
for i in 1 2 3 4 5 6; do
  adb exec-out screencap -p > "$OUT/onboarding-$i.png"
  $H "Continue|Next|Done|Get started|Start|Skip|Got it" 2 noscroll >/dev/null 2>&1 || true
done
adb shell input keyevent KEYCODE_HOME; sleep 1
adb shell am start -n $PKG/.MainActivity >/dev/null; sleep 4
adb exec-out screencap -p > "$OUT/0-home.png"
adb shell screenrecord --time-limit 40 --size 720x1280 /sdcard/travel.mp4 &
REC=$!
sleep 12   # the one-time question appears by itself a few seconds after setup
adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml /tmp/q.xml >/dev/null 2>&1
if ! grep -q "Turn on" /tmp/q.xml; then
  $H "Settings"
  $H "Home and Lock Screen|Home screen"
  sleep 3
  $H "Follow me when I travel"
  sleep 5   # the explanation box stays on screen
fi
adb exec-out screencap -p > "$OUT/1-disclosure.png"
$H "Turn on" || true
sleep 3
adb exec-out screencap -p > "$OUT/2-permission.png"
$H "While using the app" || true
sleep 3
adb exec-out screencap -p > "$OUT/3-after.png"
$H "Allow all the time" || true
sleep 3
adb exec-out screencap -p > "$OUT/4-always.png"
adb shell input keyevent KEYCODE_BACK; sleep 3
adb exec-out screencap -p > "$OUT/5-switch.png"
sleep 3
adb shell pkill -l SIGINT screenrecord; sleep 3
wait $REC 2>/dev/null
adb pull /sdcard/travel.mp4 "$OUT/travel.mp4"
adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml "$OUT/last-ui.xml" >/dev/null 2>&1
exit 0
