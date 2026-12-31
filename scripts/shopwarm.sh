#!/bin/bash
set -uo pipefail
bash scripts/xcodegen.sh || exit 1
OUT=$PWD/out
cd Shop && /tmp/xcodegen/bin/xcodegen generate > /dev/null || exit 1
xcodebuild build-for-testing -project Shop.xcodeproj -scheme Shop -destination "generic/platform=iOS Simulator" -derivedDataPath build > "$OUT/build.log" 2>&1 || { tail -30 "$OUT/build.log"; exit 1; }
UI=ShopUITests/ShopUITests
series() {
  local device=$1 udid n=0 only rc; shift
  udid=$(xcrun simctl create "$device" "iPhone 17" "com.apple.CoreSimulator.SimRuntime.iOS-${IOS//./-}") || exit 1
  for only in "$@"; do
    n=$((n + 1)); local log="$OUT/$device-$n-${only##*/}.log"
    xcodebuild test-without-building -project Shop.xcodeproj -scheme Shop -destination "platform=iOS Simulator,id=$udid" -derivedDataPath build -only-testing:"$only" > "$log" 2>&1; rc=$?
    echo "RESULT ios=$IOS device=$device run=$n case=${only##*/} rc=$rc session_errors=$(grep -c SKInternalErrorDomain "$log")" | tee -a "$OUT/results.txt"
  done
  xcrun simctl shutdown "$udid"
}
series unit-first ShopTests ShopTests $UI/testSchemeConfigurationLoadsTheProduct $UI/testSessionBuysOnScreen ShopTests
series ui-first $UI/testSessionBuysOnScreen $UI/testSessionBuysOnScreen ShopTests ShopTests
