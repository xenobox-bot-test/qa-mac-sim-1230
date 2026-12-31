#!/bin/bash
set -uo pipefail
bash scripts/xcodegen.sh || exit 1
OUT=$PWD/out
cd Shop && /tmp/xcodegen/bin/xcodegen generate || exit 1
S=Shop.xcodeproj/xcshareddata/xcschemes
python3 - "$S" <<'PY'
import re,sys
d=sys.argv[1]; s=open(d+"/Shop.xcscheme").read()
ref=re.search(r"\s*<StoreKitConfigurationFileReference.*?</StoreKitConfigurationFileReference>",s,re.S).group(0)
open(d+"/ShopBoth.xcscheme","w").write(s.replace("   </TestAction>",ref+"\n   </TestAction>",1))
PY
cp $S/*.xcscheme "$OUT/"
grep -n -B1 -A2 StoreKitConfiguration $S/*.xcscheme
RUNTIME=com.apple.CoreSimulator.SimRuntime.iOS-${IOS//./-}
run() {
  local name=$1 scheme=$2 only=$3 udid rc
  udid=$(xcrun simctl create "$name" "iPhone 17" "$RUNTIME") || { echo "RESULT ios=$IOS case=$name rc=no-device" | tee -a "$OUT/results.txt"; return; }
  xcodebuild test -project Shop.xcodeproj -scheme "$scheme" -destination "platform=iOS Simulator,id=$udid" -derivedDataPath build -only-testing:"$only" -resultBundlePath "$OUT/$name.xcresult" > "$OUT/$name.log" 2>&1; rc=$?
  echo "RESULT ios=$IOS case=$name scheme=$scheme rc=$rc session_errors=$(grep -c SKInternalErrorDomain "$OUT/$name.log")" | tee -a "$OUT/results.txt"
  grep -E "error:|SKTestSession|Executed .* test|TEST (SUCCEEDED|FAILED)|\[xenobox\]" "$OUT/$name.log" | sort -u | head -30
  xcrun simctl shutdown "$udid"; xcrun simctl delete "$udid"
}
for round in 1 2; do
  run unit-session-$round Shop ShopTests
  run ui-session-$round Shop ShopUITests/ShopUITests/testSessionBuysOnScreen
  run ui-scheme-$round Shop ShopUITests/ShopUITests/testSchemeConfigurationLoadsTheProduct
done
run ui-scheme-both ShopBoth ShopUITests/ShopUITests/testSchemeConfigurationLoadsTheProduct
cat "$OUT/results.txt"
[ "$(wc -l < "$OUT/results.txt")" -eq 7 ]
