#!/bin/bash
# The pictures in the README, from the walk through the real app. All that is said in them is invented.
set -euo pipefail
cd "$(dirname "$0")/../.."
from=build/walk to=docs/pictures
mkdir -p "$to"

# A window as it is, or the part of the screen that Puma floats in, from this far left and down.
window() { cp "$from/$1.png" "$to/$2.png"; }
part() { sips --cropToHeightWidth 340 900 --cropOffset "${4:-130}" "$3" "$from/$1.png" --out "$to/$2.png" >/dev/null; }

part 02-choices pill 0
part 03-dictating-pointed dictating 0
part 08-call call 0
part 41-notch-0 notch 230 0
window 26-named transcript
window 24-summary summary
window 30-notetaker notetaker
window 31-home-dark home
