#!/bin/bash
set -uo pipefail
STORE="/private/var/tmp/com.apple.CoreSimulator.SimDevice.$UDID/disabled.plist"
memory() {
  python3 - "$UDID" "$1" <<'PY'
import subprocess, sys
rows = [l.split(None, 3) for l in subprocess.run(["ps", "-axo", "pid=,ppid=,rss=,command="], capture_output=True, text=True).stdout.splitlines()]
roots = {r[0] for r in rows if len(r) == 4 and "launchd_sim" in r[3] and sys.argv[1] in r[3]}
members = set(roots)
while True:
    more = {r[0] for r in rows if r[1] in members} - members
    if not more: break
    members |= more
total = sum(int(r[2]) for r in rows if r[0] in members)
print(f"memory {sys.argv[2]} processes={len(members)} rss_mb={total // 1024}")
PY
}
round_trip() {
  xcrun simctl shutdown "$UDID" 2>/dev/null
  xcrun simctl erase "$UDID"
  if [ "$1" = services-on ]; then rm -f "$STORE"; fi
  echo "== $1"
  if [ -f "$STORE" ]; then plutil -p "$STORE"; else echo "no disabled list"; fi
  xcrun simctl boot "$UDID"
  xcrun simctl bootstatus "$UDID" > /dev/null
  xcrun simctl spawn "$UDID" launchctl print-disabled system | grep -E 'disabled|true' | sort
  sleep 120
  memory "$1"
  for t in testLiveActivity testWidgetRead testWidgetOnHomeScreen testAppIntent testSiriShortcut; do
    rm -f /tmp/probe-results.txt
    bash scripts/run-test.sh "$t" 600 "$1-$t"
    cp /tmp/probe-results.txt "out/$1-$t.txt" 2>/dev/null
    head -3 /tmp/probe-results.txt 2>/dev/null | cut -c1-300
  done
}
HAD=no; [ -f "$STORE" ] && HAD=yes
round_trip as-is
if [ "$HAD" = yes ]; then round_trip services-on; fi
