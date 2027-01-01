#!/bin/bash
# ios-app.sh project   makes build/ios/Puma.xcodeproj from apps/ios/project.yml, with the models the app carries
# ios-app.sh build     also builds the app and its keyboard for the iPhone simulator
set -euo pipefail
cd "$(dirname "$0")/../.."
action="${1:-build}"
IOS=1 bash tools/native/vendor.sh
models=build/ios/models
mkdir -p "$models/speakers"
for model in en-es-it-pt.tzf nl-sv-no-da-is-af.tzf silero_vad.onnx tinylid.bin tinypar.tpar; do
  [ -f "$models/$model" ] || gunzip -c "vendor/tinyasr/models/$model.gz" > "$models/$model"
done
[ -d "$models/speakers/speaker-diarization" ] || cp -R vendor/voices-* "$models/speakers/speaker-diarization"  # the name FluidAudio looks for
xcodegen generate --quiet --spec apps/ios/project.yml --project build/ios
# The Mac app's pins, so that both build the same packages.
pins=build/ios/Puma.xcodeproj/project.xcworkspace/xcshareddata/swiftpm
mkdir -p "$pins" && cp apps/macos/Package.resolved "$pins/"
[ "$action" = project ] && exit 0
xcodebuild -quiet -project build/ios/Puma.xcodeproj -scheme Puma -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build/ios/dd ${PACKAGES:+-clonedSourcePackagesDirPath "$PACKAGES" -disableAutomaticPackageResolution} ARCHS=arm64 build
echo "built build/ios/dd/Build/Products/Debug-iphonesimulator/Puma.app"
