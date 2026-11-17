#!/usr/bin/env bash
# Runs the test suite. With only the Command Line Tools installed, incremental
# rebuilds lose track of the Swift Testing macro plugin, so pass its path explicitly.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PLUGINS="$(xcode-select -p)/usr/lib/swift/host/plugins/testing"
args=()
if [[ -d "$PLUGINS" ]]; then
  args=(-Xswiftc -plugin-path -Xswiftc "$PLUGINS")
fi
swift test --package-path "$ROOT" ${args[@]+"${args[@]}"} "$@"
