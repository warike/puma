#!/bin/bash
# Measures the real app, unseen, RUNS times (5), each in a fresh process, and writes
# build/bench/<machine>-<commit>.json and a table beside it. Voices that macOS speaks into files are the microphone;
# nothing plays, shows or takes the keyboard. About six minutes a run. See docs/bench.md.
#   RUNS=3 IDLE=30 MAX_LOAD=3 BENCH_LOCK=/path/to/lock CHECK=build/other/PumaCheck.app bash tools/native/bench.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
runs="${RUNS:-5}" idle="${IDLE:-30}" max_load="${MAX_LOAD:-3}" lock="${BENCH_LOCK:-${TMPDIR:-/tmp}/puma-bench.lock}"
out=build/bench clips=build/bench/clips check="${CHECK:-build/check/PumaCheck.app}/Contents/MacOS/PumaCheck"
mkdir -p "$clips"

if [ "${1:-}" = one ]; then
  # Under the lock: wait for a quiet Mac, then one run.
  while load="$(sysctl -n vm.loadavg | awk '{print $2}')"; awk -v l="$load" -v m="$max_load" 'BEGIN { exit !(l > m) }'; do
    echo "load $load is above $max_load, waiting"
    sleep 15
  done
  echo "run $2 of $runs, load $load"
  "$check" bench "$out/run-$2.json" "$idle" "$clips/long-en.wav" "$clips/two.wav" "$clips"/{en1,en2,nl1,nl2,es1,es2}.wav
  python3 -I -c 'import json, sys; p = sys.argv[1]; r = json.load(open(p)); r["load"] = float(sys.argv[2]); json.dump(r, open(p, "w"))' "$out/run-$2.json" "$load"
  exit 0
fi

# Invented texts, each in a voice that comes with macOS.
while IFS='|' read -r name voice text; do
  printf '%s\n' "$text" > "$clips/$name.txt"
  [ -f "$clips/$name.wav" ] || say -v "$voice" -o "$clips/$name.wav" --data-format=LEI16@16000 "$text"
done <<'TEXTS'
en1|Samantha|The garden behind the library needs new benches before the spring market opens. We counted fourteen broken planks last week, and the paint on the gate is peeling again. Can we order the wood on Friday and ask the volunteers to help on Saturday morning?
en2|Daniel|Our train leaves at half past seven, so we should pack the bags tonight. Remember to bring the blue umbrella, the charger for the camera, and enough sandwiches for the long ride through the mountains. I will book a table for dinner when we arrive.
nl1|Xander|De bakker op de hoek verkoopt vanaf morgen ook soep. Ik heb gisteren de tomatensoep geproefd en die was erg lekker. Zullen we volgende week samen gaan lunchen en daarna een wandeling maken langs het kanaal?
nl2|Ellen|Het weer wordt dit weekend wisselvallig, met regen op zaterdag en zon op zondag. Daarom verplaatsen we de fietstocht naar zondagmiddag. Neem een warme jas mee en vergeet je fietslamp niet.
es1|Mónica|La biblioteca del barrio abre una sala nueva para los niños el próximo lunes. Habrá cuentos por la tarde, talleres de dibujo y una pequeña exposición de fotos antiguas del mercado. Podemos ir juntos después del trabajo.
es2|Paulina|El viernes vamos a preparar una cena para los vecinos en el patio. Necesitamos sillas, mantas y tres ollas grandes para la sopa. Si llueve, la haremos en el salón de la escuela, que tiene espacio para cuarenta personas.
TEXTS

# A call: the two English texts five times, a second apart. Two voices: the two English voices, twice each.
python3 -I - "$clips" <<'PY'
import sys, wave
folder = sys.argv[1]
def read(name):
    with wave.open(f"{folder}/{name}.wav") as clip: return clip.readframes(clip.getnframes())
def write(name, sound, text):
    with wave.open(f"{folder}/{name}.wav", "wb") as clip:
        clip.setnchannels(1); clip.setsampwidth(2); clip.setframerate(16000); clip.writeframes(sound)
    open(f"{folder}/{name}.txt", "w").write(text)
def silence(seconds): return bytes(2 * int(16000 * seconds))
def text(name): return open(f"{folder}/{name}.txt").read().strip()
pair = [read("en1"), read("en2")]
write("long-en", silence(1).join(pair * 5), " ".join([text("en1"), text("en2")] * 5))
write("two", silence(0.5).join(pair * 2), " ".join([text("en1"), text("en2")] * 2))
PY

rm -f "$out"/run-*.json
for run in $(seq 1 "$runs"); do lockf "$lock" bash "$0" one "$run"; done

machine="$(sysctl -n machdep.cpu.brand_string)"
commit="$(git rev-parse --short HEAD)$(git diff --quiet HEAD -- packages apps tools || echo -dirty)"
name="$(printf '%s' "$machine" | tr '[:upper:] ' '[:lower:]-' | tr -cd 'a-z0-9-')-$commit"
python3 -I tools/native/bench.py "$out" "$clips" "$machine" "$commit" "$(sw_vers -productVersion)" > "$out/$name.txt"
mv "$out/bench.json" "$out/$name.json"
cat "$out/$name.txt"
echo "wrote $out/$name.json"
