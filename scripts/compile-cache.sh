#!/bin/bash
set -uo pipefail
DD="$HOME/Library/Developer/Xcode/DerivedData"
NEW=b2db3033fbf67a97b54d25d6dac2df8a029b26b1
mkdir -p "$DD" out
DD=$(cd -P "$DD" && pwd)
echo "derived data folder $DD"
df -g "$DD" | tail -1
cd "$RUNNER_TEMP"
rm -rf app packages
git clone -q https://github.com/Dimillian/IceCubesApp app
cd app
git checkout -q "$NEW"
OLD=$(git rev-parse "$NEW~10")
echo "commits new=$NEW old=$OLD files=$(git diff --name-only "$OLD" "$NEW" | wc -l | tr -d ' ')"
printf 'DEVELOPMENT_TEAM =\nBUNDLE_ID_PREFIX = dev.xenobox.benchmark\n' > IceCubesApp.xcconfig
OPTIONS=(-project IceCubesApp.xcodeproj -scheme IceCubesApp -destination 'generic/platform=iOS Simulator' -clonedSourcePackagesDirPath ../packages -scmProvider system -skipMacroValidation -skipPackagePluginValidation CODE_SIGNING_ALLOWED=NO COMPILER_INDEX_STORE_ENABLE=NO)
xcodebuild -resolvePackageDependencies "${OPTIONS[@]:0:4}" -clonedSourcePackagesDirPath ../packages -scmProvider system > /dev/null 2>&1
CSV="$GITHUB_WORKSPACE/out/compile-cache.csv"
echo "round,cache,case,seconds,exit,derived_data_kb,cache_kb" > "$CSV"
build() {
  local s e code
  s=$(python3 -c 'import time; print(time.time())')
  xcodebuild build "${OPTIONS[@]}" COMPILATION_CACHE_ENABLE_CACHING="$1" > "$GITHUB_WORKSPACE/out/$1-$2.log" 2>&1
  code=$?
  e=$(python3 -c 'import time; print(time.time())')
  echo "$ROUND,$1,$2,$(python3 -c "print(round($e-$s,1))"),$code,$(du -sk "$DD" | cut -f1),$(du -sk "$DD/CompilationCache.noindex" 2>/dev/null | cut -f1)" | tee -a "$CSV"
  if [ $code != 0 ]; then grep -E 'error:' "$GITHUB_WORKSPACE/out/$1-$2.log" | head -5; fi
}
if [ $((ROUND % 2)) = 1 ]; then ORDER="NO YES"; else ORDER="YES NO"; fi
FILE=$(git ls-files '*.swift' | grep -E 'Packages/DesignSystem/.*Theme\.swift$' | head -1)
echo "changed file $FILE"
for mode in $ORDER; do
  find "$DD" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
  build "$mode" clean
  echo "private let probe$ROUND = $ROUND" >> "$FILE"
  build "$mode" one-line
  git checkout -q -- "$FILE"
  git checkout -q "$OLD"
  build "$mode" branch-away
  git checkout -q "$NEW"
  build "$mode" branch-back
  find "$DD" -mindepth 1 -maxdepth 1 ! -name CompilationCache.noindex -exec rm -rf {} +
  if ls -d "$DD"/IceCubesApp-* 2>/dev/null; then echo "the folder is still there"; exit 1; fi
  build "$mode" folder-deleted
done
find "$DD" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
