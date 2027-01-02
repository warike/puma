#!/bin/bash
# The phone walk: the iPhone app and the Puma keyboard on an iPhone and an iPad simulator, light and dark, unseen.
# The simulators are made and booted with simctl; the Simulator app never opens. Their microphone is the Mac's own, so
# nothing records with it: the app hears a recording made with `say -o`. Pictures go to build/phone-walk/.
# ONLY=iPhone or ONLY=iPad walks one of them; LOOKS="dark" only the dark one; CASE=testName only that case.
set -euo pipefail
cd "$(dirname "$0")/../.."
out=build/phone-walk products=build/ios/dd/Build/Products
bash tools/native/ios-app.sh project
xcodebuild -quiet -project build/ios/Puma.xcodeproj -scheme Puma -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build/ios/dd ${PACKAGES:+-clonedSourcePackagesDirPath "$PACKAGES" -disableAutomaticPackageResolution} ARCHS=arm64 build-for-testing
mkdir -p "$out"
words="Move the design review to Thursday at three and send the new pricing page before lunch."
say -o "$out/clip.aiff" "$words"
afconvert -f WAVE -d LEI16@16000 -c 1 "$out/clip.aiff" "$out/clip.wav"
say -o "$out/short.aiff" "Good morning."
afconvert -f WAVE -d LEI16@16000 -c 1 "$out/short.aiff" "$out/short.wav"
say -o "$out/silence.aiff" "[[slnc 4000]]"
afconvert -f WAVE -d LEI16@16000 -c 1 "$out/silence.aiff" "$out/silence.wav"
runtime="$(xcrun simctl list runtimes available | awk '/^iOS / { split($2, v, "."); if (v[1] >= 26) id = $NF } END { print id }')"
# The Mac is someone's own: no walk on a nearly full disk.
free="$(df -g / | awk 'NR == 2 { print $4 }')"
[ "$free" -ge 10 ] || { echo "only $free GB free on this Mac: no walk under 10 GB"; exit 1; }

# A simulator with the Puma keyboard on, and its Full Access: a row in its permissions and a line in its preferences.
device() {
  local name="$1" type="$2" id
  id="$(xcrun simctl list devices available | grep -F "$name (" | grep -oE '[0-9A-F-]{36}' | head -1 || true)"
  if [ -z "$id" ]; then
    id="$(xcrun simctl create "$name" "$type" "$runtime")"
    xcrun simctl bootstatus "$id" -b >/dev/null && xcrun simctl shutdown "$id"
    local tcc="$HOME/Library/Developer/CoreSimulator/Devices/$id/data/Library/TCC/TCC.db"
    for client in tech.warike.puma.keyboard tech.warike.puma; do
      sqlite3 "$tcc" "insert or replace into access (service,client,client_type,auth_value,auth_reason,auth_version,flags) values ('kTCCServiceKeyboardNetwork','$client',0,2,4,1,0)"
    done
  fi
  echo "$id"
}

# The Puma keyboard first in the list, and the one used last. iOS drops a keyboard it does not have, so this comes after
# the install, and the lists are read when the simulator starts. English only, whatever languages the Mac has.
keyboardOn() {
  xcrun simctl spawn "$1" defaults write -g AppleKeyboards -array tech.warike.puma.keyboard "en_US@sw=QWERTY;hw=Automatic" "emoji@sw=Emoji"
  xcrun simctl spawn "$1" defaults write -g AppleKeyboardsExpanded -bool true
  xcrun simctl spawn "$1" defaults write -g AppleLanguages -array en-US
  xcrun simctl spawn "$1" defaults delete com.apple.keyboard.preferences >/dev/null 2>&1 || true
  xcrun simctl spawn "$1" defaults write com.apple.keyboard.preferences DidShowContinuousPathIntroduction -bool true
  xcrun simctl spawn "$1" defaults write com.apple.keyboard.preferences KeyboardsCurrentAndNext -array tech.warike.puma.keyboard tech.warike.puma.keyboard
  xcrun simctl shutdown "$1" && xcrun simctl bootstatus "$1" -b >/dev/null
}

# The case that reads the notes before the keyboard has ever talked to Puma.
fresh="PumaWalkTests/PhoneWalkTests/testAFreshInstallExplainsFullAccess"
for pair in "Puma walk iPhone:com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro" "Puma walk iPad:com.apple.CoreSimulator.SimDeviceType.iPad-Pro-13-inch-M4-8GB"; do
  name="${pair%%:*}"
  [ -z "${ONLY:-}" ] || [ "${name##* }" = "$ONLY" ] || continue
  id="$(device "$name" "${pair#*:}")"
  trap 'xcrun simctl shutdown "$id" >/dev/null 2>&1 || true' EXIT
  xcrun simctl bootstatus "$id" -b >/dev/null
  for look in ${LOOKS:-light dark}; do
    # A fresh install each look: no notes from the last one, and a keyboard that has not talked to Puma yet.
    xcrun simctl uninstall "$id" tech.warike.puma >/dev/null 2>&1 || true
    xcrun simctl install "$id" "$products/Debug-iphonesimulator/Puma.app"
    xcrun simctl install "$id" "$products/Debug-iphonesimulator/PumaHost.app"
    keyboardOn "$id"
    # The recording stands in Puma's own settings too: when the keyboard's mic starts Puma by its link, iOS hands it no
    # launch argument, and without this it would take the simulator's microphone, which is the Mac's own.
    xcrun simctl spawn "$id" defaults write tech.warike.puma PumaSoundFile "$PWD/$out/clip.wav"
    xcrun simctl ui "$id" appearance "$look"
    pictures="$out/${name##* }-$look" && rm -rf "$pictures" && mkdir -p "$pictures"
    # First the one case that needs the fresh install, alone; then every other case.
    parts="fresh rest" && [ -z "${CASE:-}" ] || parts="case"
    for part in $parts; do
      result="$out/${name##* }-$look-$part.xcresult"
      rm -rf "$result" "$result.pictures"
      case "$part" in
        fresh) pick="-only-testing:$fresh" ;;
        case) pick="-only-testing:PumaWalkTests/PhoneWalkTests/$CASE" ;;
        *) pick="-skip-testing:$fresh" ;;
      esac
      TEST_RUNNER_PUMA_CLIP="$PWD/$out/clip.wav" TEST_RUNNER_PUMA_SILENCE="$PWD/$out/silence.wav" TEST_RUNNER_PUMA_SHORT="$PWD/$out/short.wav" TEST_RUNNER_PUMA_WORDS="lunch" \
        xcodebuild -quiet test-without-building -xctestrun "$(ls "$products"/*.xctestrun | head -1)" -destination "id=$id" \
        -resultBundlePath "$result" "$pick" || failed=1
      xcrun xcresulttool export attachments --path "$result" --output-path "$result.pictures" >/dev/null
      # Each picture by the name the walk gave it.
      python3 - "$result.pictures" "$pictures" <<'NAMES'
import json, shutil, sys
found, to = sys.argv[1:]
for test in json.load(open(f"{found}/manifest.json")):
    for shot in test["attachments"]:
        if shot["exportedFileName"].endswith(".png"):
            shutil.copy(f"{found}/{shot['exportedFileName']}", f"{to}/{shot['suggestedHumanReadableName'].split('_0_')[0]}.png")
NAMES
    done
  done
  xcrun simctl shutdown "$id"
done
echo "pictures in $out"
exit "${failed:-0}"
