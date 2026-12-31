#!/bin/bash
set -uo pipefail
mkdir -p out
P=Library/Preferences/com.apple.migration.plist
D="$HOME/Library/Developer/CoreSimulator/Devices"
AIR=$(xcrun simctl create air "iPhone Air" com.apple.CoreSimulator.SimRuntime.iOS-26-5)
xcrun simctl bootstatus "$AIR" -b | tail -1
xcrun simctl shutdown "$AIR"
echo "PLUTIL before $(plutil -extract DMLastMigrationResults json -o - "$D/$AIR/data/$P") rc=$?"
echo "PLUTIL plugins $(plutil -extract DMMigrationPluginResults json -o - "$D/$AIR/data/$P" | jq length)"
plutil -replace DMLastMigrationResults.success -bool true "$D/$AIR/data/$P"; echo "PLUTIL replace rc=$?"
echo "PLUTIL after $(plutil -extract DMLastMigrationResults json -o - "$D/$AIR/data/$P")"
xcrun simctl bootstatus "$AIR" -b | tail -1
xcrun simctl shutdown "$AIR"; xcrun simctl delete "$AIR"
curl -fsSL -o /tmp/xcodegen.zip https://github.com/yonaskolb/XcodeGen/releases/download/2.49.1/xcodegen.zip
echo "85a9fc411a8d0c1679093b9cd56f6cc4d6b360758eb8a0819cc730e10730f63b  /tmp/xcodegen.zip" | shasum -a 256 -c - || exit 1
unzip -q -o /tmp/xcodegen.zip -d /tmp
(cd clones && /tmp/xcodegen/bin/xcodegen generate) || exit 1
sw_vers; xcodebuild -version; sysctl -n hw.ncpu hw.memsize
U=$(xcrun simctl list -j devices available | jq -r '.devices["com.apple.CoreSimulator.SimRuntime.iOS-26-5"][] | select(.name == "iPhone 17") | .udid')
xcodebuild build-for-testing -project clones/CloneProbe.xcodeproj -scheme CloneProbe -destination "id=$U" -derivedDataPath build > out/build.log 2>&1 || { tail -20 out/build.log; exit 1; }
RUN=$(ls build/Build/Products/*.xctestrun | head -1)
xcrun simctl bootstatus "$U" -b | tail -1
END=$(($(date +%s) + 2700)); busy=0; bad=0; n=0
while [ "$n" -lt 20 ] && [ "$(date +%s)" -lt "$END" ]; do
  n=$((n + 1)); began=$(date +%s)
  xcodebuild test-without-building -xctestrun "$RUN" -destination "id=$U" -parallel-testing-enabled YES -parallel-testing-worker-count 3 > "out/run-$n.log" 2>&1; rc=$?
  clones=$(grep -oE "Clone [0-9]+ of iPhone 17" "out/run-$n.log" | sort -u | wc -l | tr -d ' ')
  hits=$(grep -cE "SBMainWorkspace|reason: Busy" "out/run-$n.log")
  passed=$(grep -cE "Test [Cc]ase .* passed" "out/run-$n.log")
  [ "$hits" = 0 ] || busy=$((busy + 1)); [ "$rc" = 0 ] || bad=$((bad + 1))
  echo "CLONES run=$n rc=$rc clones=$clones passed=$passed busy_lines=$hits secs=$(($(date +%s) - began)) base=$(xcrun simctl list devices | grep "$U" | grep -oE 'Booted|Shutdown')"
  [ "$rc" = 0 ] || grep -E "encountered an error|error:|Busy" "out/run-$n.log" | cut -c1-600 | head -6
done
echo "CLONES total=$n failed=$bad busy=$busy"
