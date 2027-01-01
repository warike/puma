#!/bin/bash
# Checks the speech library vendor.sh made: the Mac's slice always, and the iPhone's and its simulator's when its mark
# says it was made with them (IOS=1). Each slice must be listed for its own platform, and hold the library.
set -euo pipefail
cd "$(dirname "$0")/../.."
FRAMEWORK=packages/PumaKit/Vendor/CTinyASR.xcframework
want=("macos-arm64 macos -")
if compgen -G "$FRAMEWORK/*-ios" >/dev/null; then want+=("ios-arm64 ios -" "ios-arm64-simulator ios simulator"); fi
listed="$(plutil -convert json -o - "$FRAMEWORK/Info.plist" | python3 -c '
import json, sys
for library in json.load(sys.stdin)["AvailableLibraries"]:
    print(library["LibraryIdentifier"], library["SupportedPlatform"], library.get("SupportedPlatformVariant", "-"))')"
missing=0
for slice in "${want[@]}"; do
  id="${slice%% *}"
  if grep -qx "$slice" <<<"$listed" && [ -f "$FRAMEWORK/$id/libtinyasr.a" ]; then echo "ok: $slice"; else echo "missing: $slice"; missing=1; fi
done
exit "$missing"
