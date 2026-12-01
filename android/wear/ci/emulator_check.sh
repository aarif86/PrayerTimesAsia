#!/usr/bin/env bash
# Runs inside the Wear OS emulator. Puts the debug watch app on it, feeds it a pretend phone copy
# for each of the five looks, flips through every page, takes pictures and fails on any crash.
set -u
OUT="${1:-wear-shots}"; mkdir -p "$OUT"
APK=$(ls android/wear/build/outputs/apk/debug/*.apk | head -1)
adb install -r "$APK" || exit 1
PKG=com.prayertimesasia.app
fail=0
for look in centre sunpath bands simple gold; do
  adb shell am force-stop $PKG
  json=$(python3 android/wear/ci/emulator_check.py $look)
  xml="<?xml version='1.0' encoding='utf-8' standalone='yes' ?><map><string name=\"json\">$(python3 - "$json" <<'PY'
import sys, html; print(html.escape(sys.argv[1]))
PY
)</string></map>"
  printf '%s' "$xml" > /tmp/snapshot.xml
  adb push /tmp/snapshot.xml /data/local/tmp/snapshot.xml >/dev/null
  adb shell run-as $PKG sh -c 'mkdir -p shared_prefs && cp /data/local/tmp/snapshot.xml shared_prefs/snapshot.xml'
  adb logcat -c
  adb shell am start -W -n $PKG/com.prayertimesasia.wear.MainActivity >/dev/null
  sleep 4
  for page in 1 2 3 4; do
    adb exec-out screencap -p > "$OUT/$look-page$page.png"
    adb shell input swipe 180 300 180 80 300   # swipe up to the next page
    sleep 2
  done
  # Tap the middle of the alerts page (the last page) to make sure a tap does not crash it.
  adb shell input tap 180 180; sleep 2
  adb exec-out screencap -p > "$OUT/$look-after-tap.png"
  if adb logcat -d | grep -E "FATAL EXCEPTION|ANR in" ; then echo "CRASH in look $look"; fail=1; fi
done
exit $fail
