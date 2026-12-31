#!/bin/bash
set -uo pipefail
bash scripts/xcodegen.sh || exit 1
OUT=$PWD/out
export LAN_HOST LAN_PORT=3128
LAN_HOST=$(route -n get default | awk '/gateway/ { print $2 }')
echo "LAN_TARGET $LAN_HOST:$LAN_PORT"; ifconfig | grep 'inet '
nc -z -G 5 "$LAN_HOST" "$LAN_PORT"; echo "LAN_SHELL rc=$?"
cd Lan && /tmp/xcodegen/bin/xcodegen generate || exit 1
xcodebuild build-for-testing -project Lan.xcodeproj -scheme Lan -destination platform=macOS -derivedDataPath build > "$OUT/build.log" 2>&1 || { tail -30 "$OUT/build.log"; exit 1; }
codesign -dv --entitlements - build/Build/Products/Debug/LanUITests-Runner.app > "$OUT/runner-signature.txt" 2>&1
RC=0
for test in testRunnerReachesTheLocalNetwork testAppReachesTheLocalNetwork; do
  TEST_RUNNER_LAN_HOST=$LAN_HOST TEST_RUNNER_LAN_PORT=$LAN_PORT xcodebuild test-without-building -project Lan.xcodeproj -scheme Lan -destination platform=macOS -derivedDataPath build -only-testing:LanUITests/LanUITests/$test -resultBundlePath "$OUT/$test.xcresult" > "$OUT/$test.log" 2>&1; rc=$?
  [ $rc = 0 ] || RC=1
  echo "RESULT case=$test rc=$rc"
  grep -E "LAN_|error:|Executed|TEST (EXECUTE )?(SUCCEEDED|FAILED)|\[xenobox\]" "$OUT/$test.log" | sort -u | head -30
  screencapture -x "$OUT/$test-after.png"
done
sudo -n plutil -p /Library/Preferences/com.apple.networkextension.plist > "$OUT/networkextension.txt" 2>&1
log show --last 10m --style compact --predicate 'process == "nehelper" OR eventMessage CONTAINS[c] "local network"' 2>&1 | tail -400 > "$OUT/local-network.log"
exit $RC
