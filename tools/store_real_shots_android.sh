#!/usr/bin/env bash
# Real Android screens for the store pictures, taken on an emulator in demo mode. See store-real-shots-android.yml.
set -uo pipefail
OUT=${1:-shots}; mkdir -p "$OUT"
APK=$(find android/app/build/outputs/apk/debug -name '*.apk' | head -n1)
adb install -r -g "$APK"
adb shell settings put global sysui_demo_allowed 1
adb shell settings put system time_12_24 24
adb shell settings put global hide_error_dialogs 1   # no "isn't responding" box over a picture
bar() { adb shell am broadcast -a com.android.systemui.demo -e command "$@" >/dev/null; }
bar enter
shot() { # name, time as hhmm, moment with zone, extras
  local name=$1 hhmm=$2 now=$3; shift 3
  bar clock -e hhmm "$hhmm"; bar battery -e level 100 -e plugged false
  bar network -e wifi show -e level 4 -e fully true; bar network -e mobile show -e level 4 -e datatype none; bar notifications -e visible false
  adb shell am force-stop com.prayertimesasia.app
  adb shell am start -W -n com.prayertimesasia.app/.MainActivity --ez demo true --es now "$now" "$@"
  sleep 20
  adb exec-out screencap -p > "$OUT/$name.png"
}
D=2026-12-30T
shot warm    1230 ${D}12:30:00+08:00 --es place singapore --es appearance light --es style simple --es tab masjid
shot masjid  1230 ${D}12:30:00+08:00 --es place singapore --es appearance light --es style simple --es tab masjid
shot goldl   1510 ${D}15:10:00+08:00 --es place kl --es appearance light --es style gold
shot goldd   1510 ${D}15:10:00+08:00 --es place kl --es appearance dark --es style gold
shot kl      1917 ${D}19:17:00+08:00 --es place kl --es appearance light --es style centre
shot bands   1900 ${D}19:00:00+07:00 --es place jakarta --es appearance dark --es style bands
shot qibla   2010 ${D}20:10:00+08:00 --es place singapore --es appearance dark --es style gold --es tab qibla --ez aligned true
shot rug     2040 ${D}20:40:00+08:00 --es place singapore --es appearance light --es style gold --ez weave true
shot london  1520 ${D}15:20:00+00:00 --es place london --es appearance light --es style sunpath
shot makkah  1820 ${D}18:20:00+03:00 --es place makkah --es appearance dark --es style centre
shot jakarta 2220 ${D}22:20:00+07:00 --es place jakarta --es appearance dark --es style gold
shot trip    1830 ${D}18:30:00+03:00 --es place istanbul --es appearance dark --es style centre --ez traveller true
ls -l "$OUT"
