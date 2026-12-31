#!/bin/bash
set -uo pipefail
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ANALYTICS=1 HOMEBREW_NO_ENV_HINTS=1
work="${RUNNER_TEMP:?}/taps"

prepare() {
  set -e
  sw_vers
  brew --version
  env | grep -iE '^HOMEBREW_[A-Z_]*(TRUST|TAP)' || echo "no Homebrew trust setting in this job"
  for n in one two; do
    src="$work/homebrew-probe-$n"
    mkdir -p "$src/Formula" "$work/pay-$n"
    echo "echo probe-$n" > "$work/pay-$n/probe-$n"
    tar -C "$work/pay-$n" -czf "$work/probe-$n-1.0.tar.gz" "probe-$n"
    sum=$(shasum -a 256 "$work/probe-$n-1.0.tar.gz" | cut -d' ' -f1)
    class=ProbeOne; [ "$n" = two ] && class=ProbeTwo
    printf 'class %s < Formula\n  desc "Probe"\n  homepage "https://example.com"\n  url "file://%s"\n  sha256 "%s"\n  def install\n    bin.install "probe-%s"\n  end\nend\n' "$class" "$work/probe-$n-1.0.tar.gz" "$sum" "$n" > "$src/Formula/probe-$n.rb"
    git -C "$src" init -q
    git -C "$src" add .
    git -C "$src" -c user.name=probe -c user.email=probe@example.com commit -qm one
    brew tap "acme/probe-$n" "$src"
  done
}

trust() {
  brew trust --formula acme/probe-one/probe-one; trusted=$?
  brew install probe-one; installed=$?
  "$(brew --prefix)/bin/probe-one"; ran=$?
  other=$(brew install probe-two 2>&1); blocked=$?
  echo "$other" | sed 's/^/second tap: /'
  named=no; echo "$other" | grep -q 'from untrusted tap acme/probe-two' && named=yes
  echo "RESULT trust=$trusted install=$installed run=$ran other_exit=$blocked other_named=$named"
  [ "$trusted$installed$ran" = 000 ] && [ "$blocked" -ne 0 ] && [ "$named" = yes ]
}

"$1"
