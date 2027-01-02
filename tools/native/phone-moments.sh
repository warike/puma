#!/bin/bash
# The keyboard's moments on an iPhone simulator, unseen: the signposts of docs/bench.md while the walk's
# testTheKeyboardsMoments runs, and the memory of the keyboard's process meanwhile, read from the Mac it runs on.
# Prints one line per moment: the median, the 95th percentile and the most, in ms; and the keyboard's most memory at
# rest and while it listens, in MB. Run a phone walk once first: it makes the simulator.
set -euo pipefail
cd "$(dirname "$0")/../.."
out=build/phone-moments && rm -rf "$out" && mkdir -p "$out"
id="$(xcrun simctl list devices available | grep -F "Puma walk iPhone (" | grep -oE '[0-9A-F-]{36}' | head -1)"
[ -n "$id" ] || { echo "no Puma walk iPhone: run tools/native/phone-walk.sh once"; exit 1; }
xcrun simctl bootstatus "$id" -b >/dev/null
xcrun simctl spawn "$id" log stream --level debug --style ndjson --predicate 'subsystem == "tech.warike.puma"' > "$out/signposts.ndjson" &
stream=$!
# The keyboard's footprint every quarter second, with the time, while it runs.
( while true; do
    for pid in $(pgrep -f 'PumaKeyboard.appex/PumaKeyboard' || true); do
      printf '%s %s\n' "$(python3 -c 'import time; print(time.time())')" "$(footprint "$pid" 2>/dev/null | sed -nE 's/.*Footprint: ([0-9.]+) ([KMG]B).*/\1 \2/p' | head -1)"
    done
    sleep 0.25
  done ) > "$out/memory.txt" &
sampler=$!
trap 'kill "$stream" "$sampler" 2>/dev/null || true' EXIT
CASE=testTheKeyboardsMoments ONLY=iPhone LOOKS=light bash tools/native/phone-walk.sh || failed=1
kill "$stream" "$sampler" 2>/dev/null || true
python3 - "$out" <<'READ'
import json, statistics, sys, datetime
out = sys.argv[1]
begins, spans, opened = {}, {}, []
for line in open(f"{out}/signposts.ndjson"):
    try: event = json.loads(line)
    except ValueError: continue
    kind, name = event.get("signpostType"), event.get("signpostName")
    if not kind or not name: continue
    at = datetime.datetime.fromisoformat(event["timestamp"].replace(" ", "T", 1)[:26]).timestamp()
    key = (name, event.get("signpostID"))
    if kind == "begin": begins[key] = at
    elif kind == "end" and key in begins:
        start = begins.pop(key)
        took = (at - start) * 1000
        if "Puma opened" in (event.get("eventMessage") or ""): opened.append(took)
        else: spans.setdefault(name, []).append((start, took))
def line(name, values):
    values = sorted(values)
    if not values: return print(f"{name}: none")
    p95 = values[min(len(values) - 1, int(round(0.95 * (len(values) - 1))))]
    print(f"{name}: median {statistics.median(values):.1f} ms, p95 {p95:.1f} ms, most {values[-1]:.1f} ms, n={len(values)}")
for name, values in sorted(spans.items()):
    took = [t for _, t in values]
    # The first load after an install reads the keyboard from disk: warm loads are the rest.
    line(name + (" (warm)" if name.startswith("keyboard load") else ""), took[1:] if name.startswith("keyboard load") else took)
line("mic tap to Puma opened", opened)
# Memory: at rest before the first mic tap, and from then on while it listens or waits.
starts = sorted(b for n, v in spans.items() if n.startswith("mic tap") for b, _ in v)
first = starts[0] if starts else float("inf")
rest, busy = [], []
for row in open(f"{out}/memory.txt"):
    parts = row.split()
    if len(parts) < 3: continue
    size = float(parts[1]) / (1024 if parts[2] == "KB" else 1) if parts[2] in ("KB", "MB") else None
    if size is None: continue
    (rest if float(parts[0]) < first else busy).append(size)
print(f"keyboard memory: at rest most {max(rest, default=0):.1f} MB, listening most {max(busy, default=0):.1f} MB, samples {len(rest)}+{len(busy)}")
READ
exit "${failed:-0}"
