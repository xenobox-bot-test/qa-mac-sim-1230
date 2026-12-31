#!/bin/bash
set -uo pipefail
mkdir -p out
T=$SECONDS
xcodebuild -downloadPlatform iOS -buildVersion "$IOS" 2>&1 | tr '\r' '\n' | tail -4 | tee out/download.txt
echo "DOWNLOAD ios=$IOS rc=${PIPESTATUS[0]} seconds=$((SECONDS - T))" | tee -a out/download.txt
bash scripts/shopfast.sh
