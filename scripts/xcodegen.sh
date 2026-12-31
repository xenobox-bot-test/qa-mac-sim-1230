#!/bin/bash
set -euo pipefail
curl -fsSL -o /tmp/xcodegen.zip https://github.com/yonaskolb/XcodeGen/releases/download/2.49.1/xcodegen.zip
echo "85a9fc411a8d0c1679093b9cd56f6cc4d6b360758eb8a0819cc730e10730f63b  /tmp/xcodegen.zip" | shasum -a 256 -c -
unzip -q -o /tmp/xcodegen.zip -d /tmp
mkdir -p out
{ xcodebuild -version; sw_vers; sysctl -n hw.model kern.boottime; hostname; xcrun simctl list runtimes; ls -d /Applications/Xcode*; } | tee out/machine.txt
