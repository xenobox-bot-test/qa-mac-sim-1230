#!/bin/bash
set -uo pipefail
bash scripts/xcodegen.sh || exit 1
OUT=$PWD/out
echo "SESSION manager=$(launchctl managername) uid=$(id -u) console=$(stat -f %Su /dev/console)" | tee -a "$OUT/machine.txt"
cd Shop && /tmp/xcodegen/bin/xcodegen generate || exit 1
xcodebuild build-for-testing -project Shop.xcodeproj -scheme Shop -destination "generic/platform=iOS Simulator" -derivedDataPath build > "$OUT/build.log" 2>&1 || { tail -30 "$OUT/build.log"; exit 1; }
RUNTIME=com.apple.CoreSimulator.SimRuntime.iOS-${IOS//./-}
run() {
  local name=$1 file=$2 only=$3 udid rc; shift 3
  udid=$(xcrun simctl create "$name" "iPhone 17" "$RUNTIME") || { echo "RESULT ios=$IOS case=$name rc=no-device" | tee -a "$OUT/results.txt"; return; }
  TEST_RUNNER_STOREKIT_FILE=$file "$@" /usr/bin/xcodebuild test-without-building -project Shop.xcodeproj -scheme Shop -destination "platform=iOS Simulator,id=$udid" -derivedDataPath build -only-testing:"$only" > "$OUT/$name.log" 2>&1; rc=$?
  echo "RESULT ios=$IOS case=$name file=$file rc=$rc session_errors=$(grep -c SKInternalErrorDomain "$OUT/$name.log")" | tee -a "$OUT/results.txt"
  grep -E "SHOP|error:|SKTestSession\]" "$OUT/$name.log" | sort -u | head -12
  xcrun simctl spawn "$udid" log show --last 4m --style compact --info --debug --predicate 'process == "storekitd" OR subsystem CONTAINS[c] "storekit"' 2>/dev/null | tail -600 > "$OUT/$name-storekitd.log"
  xcrun simctl spawn "$udid" launchctl print-disabled system > "$OUT/$name-disabled.txt" 2>&1
  xcrun simctl shutdown "$udid"; xcrun simctl delete "$udid"
}
run unit-small Shop ShopTests env
run unit-full ShopFull ShopTests env
run unit-gui ShopFull ShopTests sudo -n launchctl asuser "$(id -u)" sudo -n -u "$(id -un)" --preserve-env=TEST_RUNNER_STOREKIT_FILE,DEVELOPER_DIR,HOME
run ui-gui Shop ShopUITests/ShopUITests/testSessionBuysOnScreen sudo -n launchctl asuser "$(id -u)" sudo -n -u "$(id -un)" --preserve-env=TEST_RUNNER_STOREKIT_FILE,DEVELOPER_DIR,HOME
cat "$OUT/results.txt"
