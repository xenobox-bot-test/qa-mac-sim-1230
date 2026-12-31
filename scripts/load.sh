#!/bin/bash
set -uo pipefail
STORE="/private/var/tmp/com.apple.CoreSimulator.SimDevice.$UDID/disabled.plist"
CORES=$(sysctl -n hw.ncpu)
now() { sysctl -n vm.loadavg | awk '{print $2}'; }
under() { awk -v l="$1" -v c="$2" 'BEGIN { exit !(l + 0 < c + 0) }'; }
[ "$MODE" != services-on ] || rm -f "$STORE"
echo "mode $MODE cores $CORES"
if [ -f "$STORE" ]; then plutil -p "$STORE" | tee out/disabled.txt | wc -l; else echo "no disabled list"; fi
for n in $(seq 1 "$BOOTS"); do
  xcrun simctl shutdown "$UDID" 2>/dev/null
  for i in $(seq 1 60); do under "$(now)" "$(awk -v c="$CORES" 'BEGIN { print c / 2 }')" && break; sleep 10; done
  before=$(now); began=$SECONDS
  xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" > /dev/null
  booted=$((SECONDS - began)); start=$SECONDS; trace=; peak=0; last=0; shown=0; at180=
  while :; do
    t=$((SECONDS - start)); l=$(now)
    under "$l" "$CORES" || last=$t
    peak=$(awk -v a="$peak" -v b="$l" 'BEGIN { print (b > a) ? b : a }')
    trace="$trace $t=$l"
    if [ "$t" -ge "$shown" ]; then { echo "== $MODE boot $n at $t load $l"; ps -Aro pcpu,time,pid,state,comm | head -25; } >> out/ps.txt; shown=$((shown + 60)); fi
    if [ "$t" -ge 180 ]; then [ -n "$at180" ] || at180=$l; under "$l" "$CORES" && break; fi
    [ "$t" -lt 900 ] || break
    sleep 5
  done
  echo "boot $n mode $MODE before $before boot_s $booted peak $peak last_at_or_above_cores_s $last load_at_180 $at180" | tee -a out/load.txt
  echo "trace $n$trace" >> out/trace.txt
done
xcrun simctl spawn "$UDID" launchctl print system > out/launchctl.txt 2>&1
xcrun simctl spawn "$UDID" launchctl print-disabled system > out/print-disabled.txt 2>&1
xcrun simctl location "$UDID" set 37.3349,-122.0090
bash scripts/run-test.sh testWebView 600 "$MODE-testWebView"
xcrun simctl install "$UDID" "$(ls -d build/Build/Products/*/Probe.app | head -1)"
xcrun simctl privacy "$UDID" grant location dev.xenobox.probe; echo "grant exit=$?"
bash scripts/run-test.sh testLocation 600 "$MODE-testLocation"
rm -f /tmp/probe-results.txt
echo '{"aps":{"alert":{"title":"Probe","body":"arrived"}}}' > /tmp/push.json
( for i in $(seq 1 300); do if grep -q push-ready /tmp/probe-results.txt 2>/dev/null; then xcrun simctl push "$UDID" dev.xenobox.probe /tmp/push.json; exit; fi; sleep 1; done ) &
bash scripts/run-test.sh testPush 600 "$MODE-testPush"
