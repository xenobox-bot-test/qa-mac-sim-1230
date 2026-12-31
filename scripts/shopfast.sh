#!/bin/bash
set -uo pipefail
[ -d "$DEVELOPER_DIR" ] || unset DEVELOPER_DIR
bash scripts/xcodegen.sh || exit 1
OUT=$PWD/out
cd Shop && /tmp/xcodegen/bin/xcodegen generate > /dev/null || exit 1
udid=$(xcrun simctl create shop "iPhone 17" "com.apple.CoreSimulator.SimRuntime.iOS-${IOS//./-}") || exit 1
xcrun simctl boot "$udid" &
xcodebuild build-for-testing -project Shop.xcodeproj -scheme Shop -destination "generic/platform=iOS Simulator" -derivedDataPath build > "$OUT/build.log" 2>&1 || { tail -30 "$OUT/build.log"; exit 1; }
wait; xcrun simctl bootstatus "$udid"
for only in ShopTests ShopUITests/ShopUITests/testSchemeConfigurationLoadsTheProduct ShopUITests/ShopUITests/testSessionBuysOnScreen; do
  name=${only##*/}
  xcodebuild test-without-building -project Shop.xcodeproj -scheme Shop -destination "platform=iOS Simulator,id=$udid" -derivedDataPath build -only-testing:"$only" > "$OUT/$name.log" 2>&1; rc=$?
  echo "RESULT ios=$IOS xcode=$(xcodebuild -version | awk 'NR == 1 { print $2 }') case=$name rc=$rc session_errors=$(grep -c SKInternalErrorDomain "$OUT/$name.log")" | tee -a "$OUT/results.txt"
  grep -E "SHOP|error:|SKTestSession\]" "$OUT/$name.log" | sort -u | head -8
done
