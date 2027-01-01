#!/bin/bash
# Runs PumaKit's tests on an iPhone simulator that nobody sees: it is made and booted with simctl, the Simulator app is
# never opened, and it is shut down after. The tests that are about the Mac alone stand inside #if os(macOS).
set -euo pipefail
cd "$(dirname "$0")/../.."
# The newest iOS runtime from 26 on, the package's lowest.
runtime="$(xcrun simctl list runtimes available | awk '/^iOS / { split($2, v, "."); if (v[1] >= 26) id = $NF } END { print id }')"
[ -n "$runtime" ] || { echo "no iOS 26 or later simulator runtime: xcodebuild -downloadPlatform iOS"; exit 1; }
# The runtime is in the name, so a simulator made on an older runtime is never reused.
NAME="Puma tests ${runtime##*.}"
device="$(xcrun simctl list devices available | grep -F "$NAME (" | grep -oE '[0-9A-F-]{36}' | head -1 || true)"
[ -n "$device" ] || device="$(xcrun simctl create "$NAME" com.apple.CoreSimulator.SimDeviceType.iPhone-16-Pro "$runtime")"
trap 'xcrun simctl shutdown "$device" >/dev/null 2>&1 || true' EXIT
xcrun simctl bootstatus "$device" -b >/dev/null
cd packages/PumaKit
xcodebuild -quiet test -scheme PumaKit-Package -destination "id=$device" -derivedDataPath ../../build/ios ARCHS=arm64
