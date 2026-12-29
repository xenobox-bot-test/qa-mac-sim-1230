#!/bin/bash
set -uo pipefail
XCTESTRUN=$(ls build/Build/Products/*.xctestrun | head -1)
timeout_cmd=(perl -e 'alarm shift; exec @ARGV' "$2")
"${timeout_cmd[@]}" xcodebuild test-without-building -xctestrun "$XCTESTRUN" -destination "id=$UDID" -only-testing "ProbeUITests/ProbeUITests/$1" > "out/$3.log" 2>&1
CODE=$?
echo "result $3 $1 exit=$CODE"
grep -E "Test Case .*(passed|failed)|error:" "out/$3.log" | cut -c1-400 | head -8
exit 0
