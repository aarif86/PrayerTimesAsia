#!/usr/bin/env bash
# Runs on an Android emulator. Puts every Home Screen widget on a pretend Home Screen (debug build only) in the
# five looks, waits for each to show real content, takes pictures, and fails if one stays empty or crashes.
set -u
OUT="${1:-widget-shots}"; mkdir -p "$OUT"
PKG=com.prayertimesasia.app
adb install -r -g "$(ls android/app/build/outputs/apk/debug/*.apk | head -1)" || exit 1
adb shell appwidget grantbind --package $PKG --user 0
adb shell svc power stayon true
fail=0
want=(5 2 2)
for look in CENTRE SUN_PATH BANDS SIMPLE GOLD; do
  for page in 0 1 2; do
    dark=false; if [ $page = 1 ] || { [ $look = GOLD ] && [ $page = 0 ]; }; then dark=true; fi
    # Closed first, so every page is also a cold start, as after a restart of the phone.
    adb shell am force-stop $PKG; sleep 1; adb logcat -c
    adb shell am start -W -n $PKG/.widget.WidgetHostActivity --es look $look --ei page $page --ez dark $dark > /dev/null
    n=0
    for t in $(seq 1 30); do
      sleep 1
      n=$(adb logcat -d -s WIDGETCHECK | grep -c READY)
      [ "$n" -ge "${want[$page]}" ] && break
    done
    sleep 2
    adb exec-out screencap -p > "$OUT/$look-$page.png"
    adb logcat -d -s WIDGETCHECK | grep -E "READY|FAIL" | sed "s/^/$look $page  /" | tee -a "$OUT/result.txt"
    # "No app widget info" is only the page before, whose widgets are gone.
    adb logcat -d -s GlanceAppWidget:E AndroidRuntime:E RemoteViews:E AppWidgetServiceImpl:E | grep -E " E " | grep -vE "No app widget info|Error in Glance App Widget|:\s+at " | sed "s/^/ERROR $look $page  /" | tee -a "$OUT/result.txt"
    if [ "$n" -lt "${want[$page]}" ]; then echo "FAIL $look page $page: only $n of ${want[$page]} widgets loaded" | tee -a "$OUT/result.txt"; adb logcat -d > "$OUT/$look-$page.log"; fail=1; fi
  done
done
if grep -qE "^ERROR|FAIL" "$OUT/result.txt"; then fail=1; fi
exit $fail
