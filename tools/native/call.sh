#!/bin/bash
# A long call through the real app, unseen, RUNS times (1), each in a fresh process: the room and the call are invented
# paragraphs that macOS voices speak into files; nothing plays, shows or takes the keyboard. See docs/bench.md.
#   MINUTES=30 bash tools/native/call.sh                 half an hour, played as fast as real sound
#   MINUTES=127 WORDS=19400 SPEED=4 RUNS=3 BENCH_LOCK=/path/to/lock bash tools/native/call.sh
#   CHECK=build/other/PumaCheck.app ...                 with another build of the check tool
set -euo pipefail
cd "$(dirname "$0")/../.."
minutes="${MINUTES:-30}" speed="${SPEED:-1}" runs="${RUNS:-1}" lock="${BENCH_LOCK:-${TMPDIR:-/tmp}/puma-bench.lock}"
seconds=$((minutes * 60)) words="${WORDS:-$((minutes * 19400 / 127))}"
clips=build/call folder="build/call/$seconds" check="${CHECK:-build/check/PumaCheck.app}/Contents/MacOS/PumaCheck"
[ -f "$folder/said.json" ] || python3 -I tools/native/call.py make "$clips" "$seconds" "$words"

commit="$(git rev-parse --short HEAD)$(git diff --quiet HEAD -- packages apps tools || echo -dirty)"
out="build/call/runs-$commit-$seconds-x$speed"
mkdir -p "$out"
for run in $(seq 1 "$runs"); do
  lockf "$lock" "$check" call "$out/run-$run.json" "$folder/room.wav" "$folder/call.wav" 1 "x$speed"
done
python3 -I tools/native/call.py table "$folder" "$out" "$(sysctl -n machdep.cpu.brand_string)" "$commit"
