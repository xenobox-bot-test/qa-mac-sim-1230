#!/bin/bash
set -uo pipefail
bash scripts/xcodegen.sh || exit 1
OUT=$PWD/out
cd Shop && /tmp/xcodegen/bin/xcodegen generate > /dev/null || exit 1
S=Shop.xcodeproj/xcshareddata/xcschemes
perl -0pe 's{\s*<StoreKitConfigurationFileReference.*?</StoreKitConfigurationFileReference>}{}s' $S/Shop.xcscheme > $S/Plain.xcscheme
printf %s "$PREFLIGHT" | base64 -d | gunzip > "$RUNNER_TEMP/preflight.sh"
echo "PREFLIGHT sha256=$(shasum -a 256 < "$RUNNER_TEMP/preflight.sh" | cut -c1-64)" | tee "$OUT/preflight.txt"
. "$RUNNER_TEMP/preflight.sh"
command -v xcodebuild
case "$IOS" in plain) scheme=Plain dest='platform=iOS Simulator,name=iPhone 17,OS=26.5' ;; latest) scheme=Shop dest='platform=iOS Simulator,name=iPhone 17' ;; *) scheme=Shop dest="platform=iOS Simulator,name=iPhone 17,OS=$IOS" ;; esac
for n in 1 2; do
  xcodebuild test -project Shop.xcodeproj -scheme "$scheme" -destination "$dest" -derivedDataPath build -only-testing:ShopTests > "$OUT/run-$n.log" 2>&1; rc=$?
  echo "RESULT item=$IOS scheme=$scheme run=$n rc=$rc notes=$(grep -c '^\[xenobox\].*StoreKit test' "$OUT/run-$n.log")" | tee -a "$OUT/results.txt"
done
true
