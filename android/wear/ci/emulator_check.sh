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
  if ! adb shell "run-as $PKG sh -c 'mkdir -p shared_prefs; cp /data/local/tmp/snapshot.xml shared_prefs/snapshot.xml; ls -l shared_prefs'"; then
    echo "Could not put the pretend phone copy on the watch"; fail=1; continue
  fi
  adb logcat -c
  adb shell am start -W -n $PKG/com.prayertimesasia.wear.MainActivity >/dev/null
  # The first page must show real prayer words (a prayer name). The emulator can be slow to
  # start the app, so look again for up to 60 seconds before calling it a failure.
  shown=0
  for try in $(seq 1 20); do
    sleep 3
    # The very first start on a fresh emulator can fall back to the watch face: start it again.
    if [ $((try % 5)) = 0 ]; then adb shell am start -W -n $PKG/com.prayertimesasia.wear.MainActivity >/dev/null; fi
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml "$OUT/$look-ui.xml" >/dev/null 2>&1
    if grep -qE "Subuh|Syuruk|Zohor|Asar|Maghrib|Isyak" "$OUT/$look-ui.xml" 2>/dev/null; then shown=1; break; fi
  done
  if [ $shown = 0 ]; then echo "Look $look: the watch did not show prayer times"; fail=1; fi
  # Flip through the pages. The watch screen is 454 pixels wide and tall, so swipe a long way.
  for page in 1 2 3 4 5; do
    adb exec-out screencap -p > "$OUT/$look-page$page.png"
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml "$OUT/$look-page$page.xml" >/dev/null 2>&1
    case $page in
      2) want="Maghrib" ;;
      3) want="Qibla" ;;
      4) want="Alerts" ;;
      5) want="Alerts on this watch" ;;
      *) want="" ;;
    esac
    if [ -n "$want" ] && ! grep -q "$want" "$OUT/$look-page$page.xml" 2>/dev/null; then
      echo "Look $look page $page: did not find the word $want"; fail=1
    fi
    # The alerts page (4) scrolls its own list first, so swipe it to the end before moving on.
    if [ $page = 4 ]; then
      for i in 1 2 3; do adb shell input swipe 227 390 227 70 400; sleep 1; done
    fi
    adb shell input swipe 227 390 227 70 400
    sleep 2
  done
  # Back up from "Alerts on this watch" to the alerts page, then tap its middle to make sure a tap does not crash it.
  adb shell input swipe 227 70 227 390 400; sleep 2
  adb shell input tap 227 227; sleep 2
  adb exec-out screencap -p > "$OUT/$look-after-tap.png"
  if adb logcat -d | grep -E "FATAL EXCEPTION|ANR in" ; then echo "CRASH in look $look"; fail=1; fi
done
exit $fail
