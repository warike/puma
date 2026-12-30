#!/bin/bash
# app.sh build   puts build/native/Puma.app together
# app.sh check   puts the developer's check tool in a bundle like it, in build/check/
# app.sh run     builds the app and opens it
set -euo pipefail
cd "$(dirname "$0")/../.."
action="${1:?build, check or run}"
bash tools/native/vendor.sh

if [ "$action" = check ]; then
  product=PumaCheck package=packages/PumaKit app=build/check/PumaCheck.app
else
  product=Puma package=apps/macos app=build/native/Puma.app
fi
swift build --quiet -c release --package-path "$package" --product "$product"
binary="$(swift build -c release --package-path "$package" --show-bin-path)/$product"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/models/speakers"
cp "$binary" "$app/Contents/MacOS/$product"
cp apps/macos/Info.plist "$app/Contents/"
cp -R apps/macos/Resources/ "$app/Contents/Resources/"
cp NOTICE.md LICENSE "$app/Contents/Resources/"
for model in en-es-it-pt.tzf nl-sv-no-da-is-af.tzf silero_vad.onnx tinylid.bin tinypar.tpar; do
  gunzip -c "vendor/tinyasr/models/$model.gz" > "$app/Contents/Resources/models/$model"
done
licences="$app/Contents/Resources/licences" fluid="$package/.build/checkouts/FluidAudio"
cp vendor/tinyasr/LICENSE "$licences/tinyasr-LICENSE"
cp "$fluid/LICENSE" "$licences/FluidAudio-LICENSE"
cp "$fluid"/ThirdPartyLicenses/{fastcluster,vbx}-LICENSE.md "$licences/"
cp -R vendor/voices-* "$app/Contents/Resources/models/speakers/speaker-diarization"  # the name FluidAudio looks for
if [ "$action" = check ]; then
  plutil -replace CFBundleExecutable -string "$product" "$app/Contents/Info.plist"
  plutil -replace CFBundleIdentifier -string tech.warike.puma.check "$app/Contents/Info.plist"
  plutil -insert LSUIElement -bool true "$app/Contents/Info.plist"  # unseen, so not in the Dock
fi

# Signed with a certificate, macOS remembers the permissions across builds; without one it asks again after each.
identity="$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')"
codesign -f -s "${identity:--}" "$app" 2>/dev/null || codesign -f -s - "$app"
echo "built $app"
if [ "$action" = run ]; then open "$app"; fi
