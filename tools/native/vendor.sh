#!/bin/bash
# Fetches and compiles what the app is built on, at fixed versions, into vendor/ and packages/PumaKit/Vendor/:
#   tinyasr   the speech library, compiled from source, and its models
#   voices    the models that tell speakers apart
# Runs again only for what is missing. `vendor.sh library` leaves out the voice models.
set -euo pipefail
cd "$(dirname "$0")/../.."
what="${1:-all}"

TINYASR=vendor/tinyasr
TINYASR_COMMIT=c2e03f26442ab2e4b9e14c3919a85eede2f86d84  # in full: a short one could be taken over by a tag
# Big blocks asked for in size classes (src/classes.rs): a long call's peak is lower by the system's cache of freed blocks.
TINYASR_PATCH=tools/native/tinyasr.patch
TINYASR_BUILT="$TINYASR_COMMIT-$(shasum -a 256 "$TINYASR_PATCH" | cut -c1-16)"
FRAMEWORK=packages/PumaKit/Vendor/CTinyASR.xcframework
if [ ! -d "$TINYASR/.git" ]; then
  git clone -q --filter=blob:none --no-checkout https://github.com/dkaraush/tinyasr "$TINYASR"
fi
if [ ! -f "$FRAMEWORK/$TINYASR_BUILT" ]; then
  git -C "$TINYASR" sparse-checkout set --no-cone /src/ /include/ /Cargo.toml /LICENSE \
    /models/en-es-it-pt.tzf.gz /models/nl-sv-no-da-is-af.tzf.gz \
    /models/silero_vad.onnx.gz /models/tinylid.bin.gz /models/tinypar.tpar.gz
  git -C "$TINYASR" checkout -q -f "$TINYASR_COMMIT"
  git -C "$TINYASR" clean -q -f -- src
  git -C "$TINYASR" apply "$PWD/$TINYASR_PATCH"
  # The patch's own tests, each time it is built again: half a minute.
  MACOSX_DEPLOYMENT_TARGET=26.0 cargo test -q --release --features c-api --lib --manifest-path "$TINYASR/Cargo.toml" classes::
  MACOSX_DEPLOYMENT_TARGET=26.0 cargo build -q --release --features c-api --manifest-path "$TINYASR/Cargo.toml"
  headers="$TINYASR/target/headers"
  mkdir -p "$headers" "$(dirname "$FRAMEWORK")"
  cp "$TINYASR/include/tinyasr.h" "$TINYASR/include/tinylid.h" "$headers/"
  printf 'module CTinyASR {\n  header "tinyasr.h"\n  header "tinylid.h"\n  export *\n}\n' > "$headers/module.modulemap"
  rm -rf "$FRAMEWORK"
  if xcodebuild -version >/dev/null 2>&1; then
    xcodebuild -create-xcframework -library "$TINYASR/target/release/libtinyasr.a" -headers "$headers" -output "$FRAMEWORK" >/dev/null
  else
    # Only the Command Line Tools: the same layout xcodebuild writes, for the one slice there is.
    slice="$FRAMEWORK/macos-arm64"
    mkdir -p "$slice" && cp "$TINYASR/target/release/libtinyasr.a" "$slice/" && cp -R "$headers" "$slice/Headers"
    sed 's/^    //' > "$FRAMEWORK/Info.plist" <<'PLIST'
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0"><dict>
      <key>AvailableLibraries</key><array><dict>
        <key>BinaryPath</key><string>libtinyasr.a</string>
        <key>HeadersPath</key><string>Headers</string>
        <key>LibraryIdentifier</key><string>macos-arm64</string>
        <key>LibraryPath</key><string>libtinyasr.a</string>
        <key>SupportedArchitectures</key><array><string>arm64</string></array>
        <key>SupportedPlatform</key><string>macos</string>
      </dict></array>
      <key>CFBundlePackageType</key><string>XFWK</string>
      <key>XCFrameworkFormatVersion</key><string>1.0</string>
    </dict></plist>
PLIST
  fi
  touch "$FRAMEWORK/$TINYASR_BUILT"  # written last: the framework is complete
fi
[ "$what" = library ] && exit 0

VOICES_COMMIT=df2625ac79a7ac6b65ad868fee6d80f320da4232  # the one the FluidAudio in Package.swift asks for
VOICES=vendor/voices-$VOICES_COMMIT
VOICES_AT=https://huggingface.co/FluidInference/speaker-diarization-coreml/resolve/$VOICES_COMMIT
if [ ! -f "$VOICES/.fluidaudio-revision" ]; then
  sums="$PWD/tools/native/voices.sha256"
  while read -r _ file; do curl -sfL --proto '=https' --create-dirs -o "$VOICES/$file" "$VOICES_AT/$file"; done < "$sums"
  (cd "$VOICES" && shasum -a 256 --quiet -c "$sums")
  echo "$VOICES_COMMIT" > "$VOICES/.fluidaudio-revision"  # written last: the folder is complete
fi
