set -uo pipefail
cd "$(dirname "$0")"; mkdir -p ../../watch-shots; OUT=$(cd ../../watch-shots && pwd)
SDK=$(xcrun --sdk iphonesimulator --show-sdk-path)
# Drop the lines this SDK does not know.
for i in $(seq 1 14); do
  xcrun swiftc -typecheck -sdk "$SDK" -target arm64-apple-ios18.0-simulator -swift-version 5 -parse-as-library Ext/W.swift 2> /tmp/tc.txt && break
  L=$(grep -oE 'W.swift:[0-9]+:[0-9]+: error' /tmp/tc.txt | head -1 | cut -d: -f2)
  grep -m2 error /tmp/tc.txt | tee -a "$OUT/dropped.txt"; sed -n "${L}p" Ext/W.swift | tee -a "$OUT/dropped.txt"
  sed -n "${L}p" Ext/W.swift | grep -qE '//[A-Z]$' || break
  sed -i '' "${L}s/.*/\/\/ dropped/" Ext/W.swift
done
xcodegen generate
xcodebuild build -project Probe.xcodeproj -scheme ProbeApp -destination 'generic/platform=iOS Simulator' ARCHS=arm64 ONLY_ACTIVE_ARCH=NO -derivedDataPath build CODE_SIGN_IDENTITY=- > /tmp/b.log 2>&1 || { grep -E 'error:' /tmp/b.log | sort -u | head -30; exit 1; }
UDID=$(xcrun simctl list devices available -j | jq -r '[.devices | to_entries[] | select(.key | test("iOS")) | .value[] | select(.name | test("^iPhone .*Pro$"))] | last | .udid')
xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b > /dev/null
xcrun simctl install "$UDID" "$(find build/Build/Products -maxdepth 2 -name ProbeApp.app | head -1)"
xcodebuild test -project Probe.xcodeproj -scheme Check -destination "id=$UDID" -derivedDataPath build2 CODE_SIGN_IDENTITY=- > /tmp/t.log 2>&1; R=$?
grep -E 'error:|Test Case' /tmp/t.log | tail; cp /tmp/widget-shots/* "$OUT/"; exit $R
