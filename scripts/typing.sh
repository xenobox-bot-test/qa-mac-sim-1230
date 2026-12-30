#!/bin/bash
set -uo pipefail
: > out/typing.csv
for i in $(seq 1 "$1"); do
  xcrun simctl shutdown "$UDID" 2>/dev/null
  xcrun simctl erase "$UDID"
  rm -f /tmp/probe-results.txt
  B=$(python3 -c 'import time; print(time.time())')
  xcrun simctl boot "$UDID"
  xcrun simctl bootstatus "$UDID" > /dev/null
  R=$(python3 -c 'import time; print(time.time())')
  bash scripts/run-test.sh testTyping 900 "typing-$i"
  LINE=$(head -1 /tmp/probe-results.txt 2>/dev/null || echo "typed missing")
  echo "typing $i boot=$(python3 -c "print(round($R-$B,2))") $LINE" | tee -a out/typing.csv
done
