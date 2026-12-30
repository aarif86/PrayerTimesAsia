#!/usr/bin/env bash
# Runs inside the Wear OS emulator. Puts the debug watch app on it, feeds it a pretend phone copy
# for each of the five looks, flips through every page, takes pictures and fails on any crash
# and on any page that is not on a black background. A picture is taken during each swipe, to
# see the scroll bar by eye.
# Then once more with the watch's text set large, to see nothing is cut off.
set -u
OUT="${1:-wear-shots}"; mkdir -p "$OUT"
APK=$(ls android/wear/build/outputs/apk/debug/*.apk | head -1)
adb install -r "$APK" || exit 1
PKG=com.prayertimesasia.app
fail=0
# The screen size in pixels (454 on the large round watch, 384 on the small one).
SIZE=$(adb shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1 | cut -dx -f1)
SIZE=${SIZE:-454}
MID=$((SIZE / 2)); LOW=$((SIZE * 86 / 100)); HIGH=$((SIZE * 15 / 100))
echo "Watch screen: $SIZE pixels"
up() { adb shell input swipe $MID $LOW $MID $HIGH 400; }
down() { adb shell input swipe $MID $HIGH $MID $LOW 400; }

put_look() {
  adb shell am force-stop $PKG
  json=$(python3 android/wear/ci/emulator_check.py "$1")
  xml="<?xml version='1.0' encoding='utf-8' standalone='yes' ?><map><string name=\"json\">$(python3 - "$json" <<'PY'
import sys, html; print(html.escape(sys.argv[1]))
PY
)</string></map>"
  printf '%s' "$xml" > /tmp/snapshot.xml
  adb push /tmp/snapshot.xml /data/local/tmp/snapshot.xml >/dev/null
  adb shell "run-as $PKG sh -c 'mkdir -p shared_prefs; cp /data/local/tmp/snapshot.xml shared_prefs/snapshot.xml; ls -l shared_prefs'"
}

open_app() {
  # $1 = name for the files. The first page must show real prayer words (a prayer name). The
  # emulator can be slow to start the app, so look again for up to 60 seconds.
  adb logcat -c
  adb shell am start -W -n $PKG/com.prayertimesasia.wear.MainActivity >/dev/null
  for try in $(seq 1 20); do
    sleep 3
    # The very first start on a fresh emulator can fall back to the watch face: start it again.
    if [ $((try % 5)) = 0 ]; then adb shell am start -W -n $PKG/com.prayertimesasia.wear.MainActivity >/dev/null; fi
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml "$OUT/$1-ui.xml" >/dev/null 2>&1
    if grep -qE "Subuh|Syuruk|Zohor|Asar|Maghrib|Isyak" "$OUT/$1-ui.xml" 2>/dev/null; then return 0; fi
  done
  return 1
}

for look in centre sunpath bands simple gold; do
  if ! put_look $look; then echo "Could not put the pretend phone copy on the watch"; fail=1; continue; fi
  if ! open_app $look; then echo "Look $look: the watch did not show prayer times"; fail=1; fi
  # Flip through the pages with long swipes.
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
      for i in 1 2 3; do up; sleep 1; done
    fi
    # Swipe on, and take a picture while the page is still moving: the scroll bar must be in it.
    up &
    sleep 0.25
    adb exec-out screencap -p > "$OUT/$look-swipe$page.png"
    wait
    sleep 2
  done
  # Back up from "Alerts on this watch" to the alerts page, then tap its middle to make sure a tap does not crash it.
  down; sleep 2
  adb shell input tap $MID $MID; sleep 2
  adb exec-out screencap -p > "$OUT/$look-after-tap.png"
  if adb logcat -d | grep -E "FATAL EXCEPTION|ANR in" ; then echo "CRASH in look $look"; fail=1; fi
  # Google Play Wear rule: every page on a black background.
  if ! python3 android/wear/ci/black_check.py "$OUT"/$look-page*.png "$OUT/$look-after-tap.png"; then
    echo "Look $look: a page is not on a black background"; fail=1
  fi
done

# The watch with no phone and no place yet: the "Where are you?" page, also on black.
adb shell pm clear $PKG >/dev/null
adb shell am start -W -n $PKG/com.prayertimesasia.wear.MainActivity >/dev/null; sleep 6
adb exec-out screencap -p > "$OUT/setup-page1.png"
up & sleep 0.25; adb exec-out screencap -p > "$OUT/setup-swipe1.png"; wait; sleep 2
adb exec-out screencap -p > "$OUT/setup-page2.png"
if ! python3 android/wear/ci/black_check.py "$OUT"/setup-page*.png; then echo "The setup page is not on a black background"; fail=1; fi
if adb logcat -d | grep -E "FATAL EXCEPTION|ANR in" ; then echo "CRASH on the setup page"; fail=1; fi

# Once more with the watch's text set large (Settings > Accessibility > Font size), pictures to look at.
adb shell settings put system font_scale 1.3
if put_look centre && open_app bigtext; then
  # With large text some pages scroll before they turn, so just keep swiping and taking pictures.
  for shot in 1 2 3 4 5 6 7 8 9 10; do
    adb exec-out screencap -p > "$OUT/bigtext-shot$shot.png"
    up; sleep 2
  done
  if adb logcat -d | grep -E "FATAL EXCEPTION|ANR in" ; then echo "CRASH with large text"; fail=1; fi
else
  echo "Large text: the watch did not show prayer times"; fail=1
fi
adb shell settings put system font_scale 1.0
exit $fail
