#!/usr/bin/env bash
# Runs on a Mac. Puts the widgets on an iPhone simulator's Home Screen the way a person does, takes pictures while
# they load, and records the widgets' memory (iPhone closes a widget at about 30 MB) and iPhone's own widget log.
# Usage, from ios/: ci/widget_check.sh <folder for the pictures> <PrayerTimesAsia.app built for the simulator>
set -uo pipefail
mkdir -p "$1"; OUT=$(cd "$1" && pwd); APP=$2
UDID=$(xcrun simctl list devices available -j | jq -r '[.devices | to_entries[] | select(.key | test("iOS")) | .value[] | select(.name | test("^iPhone .*Pro$"))] | last | .udid')
xcrun simctl boot "$UDID" 2>/dev/null; xcrun simctl bootstatus "$UDID" -b > /dev/null
xcrun simctl install "$UDID" "$APP"
xcodegen generate --spec widget-check.yml > /dev/null
rm -rf /tmp/widget-shots
START=$(date "+%Y-%m-%d %H:%M:%S")
( while true; do
    for p in $(pgrep -x PrayerTimesAsiaWidgets); do echo "$(date +%T) pid $p $(footprint -p "$p" 2>/dev/null | grep -m1 -i 'footprint:') cpu $(ps -o time= -p "$p")"; done
    sleep 1
  done > "$OUT/memory.txt" ) &
WATCHER=$!
xcodebuild test -project WidgetCheck.xcodeproj -scheme WidgetCheck -destination "id=$UDID" -derivedDataPath build/check CODE_SIGN_IDENTITY=- > /tmp/test.log 2>&1
RESULT=$?
kill $WATCHER
grep -E "error:|Test Case|TEST" /tmp/test.log | tail -30 > "$OUT/test.txt"; cat "$OUT/test.txt"
cp /tmp/widget-shots/* "$OUT/" 2>/dev/null
xcrun simctl spawn "$UDID" log show --start "$START" --info --debug --style compact \
  --predicate 'process == "chronod" OR process == "PrayerTimesAsiaWidgets"' 2>/dev/null \
  | grep -E "prayertimes|PrayerTimesAsiaWidgets" | grep -iE "chrono|widget" | grep -viE "xpc:connection|runningboard|launchservices" | cut -c1-500 | tail -n 6000 > "$OUT/log.txt"
exit $RESULT
