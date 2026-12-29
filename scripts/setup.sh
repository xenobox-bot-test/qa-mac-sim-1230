#!/bin/bash
set -euo pipefail
curl -fsSL -o /tmp/xcodegen.zip https://github.com/yonaskolb/XcodeGen/releases/download/2.49.1/xcodegen.zip
echo "85a9fc411a8d0c1679093b9cd56f6cc4d6b360758eb8a0819cc730e10730f63b  /tmp/xcodegen.zip" | shasum -a 256 -c -
unzip -q -o /tmp/xcodegen.zip -d /tmp
/tmp/xcodegen/bin/xcodegen generate
xcodebuild -version
sw_vers
sysctl -n machdep.cpu.brand_string hw.ncpu hw.memsize
UDID=$(xcrun simctl list -j devices available | python3 -c 'import json,sys
d=json.load(sys.stdin)["devices"]
print(next(x["udid"] for k,v in d.items() if k.endswith("iOS-27-2") for x in v if x["name"]=="iPhone 17"))')
echo "UDID=$UDID" >> "$GITHUB_ENV"
echo "device $UDID"
xcodebuild build-for-testing -project Probe.xcodeproj -scheme Probe -destination "id=$UDID" -derivedDataPath build | tail -5
mkdir -p out
