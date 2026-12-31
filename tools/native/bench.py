# Puts the runs of tools/native/bench.sh together: the median and the spread of each measure, and the words that are
# wrong against the text that was said. Writes <out>/bench.json and prints the table.
#   python3 -I tools/native/bench.py build/bench build/bench/clips "Apple M2 Pro" abc1234 26.3
import glob, json, os, statistics, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from words import changes, wer  # noqa: E402

out, clips, machine, commit, system = sys.argv[1:6]
runs = [json.load(open(path)) for path in sorted(glob.glob(f"{out}/run-*.json"))]
if not runs: sys.exit("no runs")


def reference(name): return open(f"{clips}/{name}.txt").read()


for run in runs:
    for dictated in run["dictations"]: dictated["wer"] = wer(reference(dictated["clip"]), dictated["text"])
    run["call"]["wer"] = wer(reference("long-en"), run["call"]["text"])
    for dictated in run["dictations"]: dictated["changes"] = changes(reference(dictated["clip"]), dictated["text"])
    run["call"]["changes"] = changes(reference("long-en"), run["call"]["text"])

# (name, unit, how to read it from one run)
measures = [
    ("launch to ready", "s", lambda r: r["launch"]["toReady"]),
    ("  app made to ready", "s", lambda r: r["launch"]["madeToReady"]),
    ("idle cpu", "% core", lambda r: r["idle"]["cpuPercent"]),
    ("idle wakeups", "/s", lambda r: r["idle"]["wakeupsPerSecond"]),
    ("idle energy", "mW", lambda r: r["idle"]["milliwatts"]),
    ("idle memory", "MB", lambda r: r["idle"]["footprintMB"]),
    ("idle after work cpu", "% core", lambda r: r["idleAfterWork"]["cpuPercent"]),
    ("idle after work wakeups", "/s", lambda r: r["idleAfterWork"]["wakeupsPerSecond"]),
    ("idle after work energy", "mW", lambda r: r["idleAfterWork"]["milliwatts"]),
    ("idle after work memory", "MB", lambda r: r["idleAfterWork"]["footprintMB"]),
]
clip_names = [d["clip"] for d in runs[0]["dictations"]]


def per_clip(name, key):
    return lambda r: next(d[key] for d in r["dictations"] if d["clip"] == name)


def over_clips(key, pick=statistics.mean):
    return lambda r: pick([d[key] for d in r["dictations"] if d[key] is not None])


measures += [
    ("key down to recording", "ms", lambda r: 1000 * max(d["keyToRecording"] for d in r["dictations"])),
    ("first live word after voice", "s", over_clips("firstLiveWord")),
    ("live word lag, mean", "s", over_clips("liveLagMean")),
    ("live word lag, worst", "s", over_clips("liveLagMax", max)),
    ("key up to typed", "s", over_clips("keyUpToTyped")),
    ("final pass real-time factor", "x", over_clips("finalRealTime")),
    ("memory while dictating", "MB", over_clips("footprintPeakMB", max)),
    ("voices told apart, cold", "s", lambda r: r["sorting"]["coldTime"]),
    ("voices told apart, warm", "s", lambda r: r["sorting"]["warmTime"]),
    ("voices real-time factor", "x", lambda r: r["sorting"]["warmRealTime"]),
    ("speakers found (two said)", "", lambda r: r["sorting"]["speakers"]),
    ("call: memory at the end", "MB", lambda r: r["call"]["footprintAtEndMB"]),
    ("call: memory at most", "MB", lambda r: r["call"]["footprintPeakMB"]),
    ("call: stop to read", "s", lambda r: r["call"]["stopToRead"]),
    ("call: read real-time factor", "x", lambda r: r["call"]["readRealTime"]),
    ("call: stop to note", "s", lambda r: r["call"]["stopToNote"]),
    ("call: stop to speakers", "s", lambda r: r["call"]["stopToSpeakers"]),
    ("call: words wrong", "%", lambda r: 100 * r["call"]["wer"]),
    ("memory at most, whole run", "MB", lambda r: r["footprintPeakMB"]),
]
measures += [(f"words wrong, {name}", "%", (lambda n: lambda r: 100 * per_clip(n, "wer")(r))(name)) for name in clip_names]
measures += [(f"key up to typed, {name}", "s", per_clip(name, "keyUpToTyped")) for name in clip_names]

summary = {}
for name, unit, read in measures:
    values = [read(run) for run in runs]
    summary[name.strip()] = {"unit": unit, "median": statistics.median(values), "min": min(values), "max": max(values), "values": values}

loads = [run.get("load") for run in runs]
clip_seconds = {d["clip"]: d["seconds"] for d in runs[0]["dictations"]} | {"long-en": runs[0]["call"]["seconds"], "two": runs[0]["sorting"]["seconds"]}
result = {"machine": machine, "commit": commit, "macos": system, "runs": len(runs), "loads": loads, "idleSeconds": runs[0]["idle"]["seconds"],
          "clipSeconds": clip_seconds, "summary": summary, "raw": runs}
json.dump(result, open(f"{out}/bench.json", "w"), indent=1, ensure_ascii=False)

print(f"{machine}, macOS {system}, commit {commit}, {len(runs)} runs, load {', '.join(f'{l:.2f}' for l in loads if l is not None)}")
print(f"{'measure':34} {'median':>9} {'min':>9} {'max':>9}  unit")
for name, unit, _ in measures:
    row = summary[name.strip()]
    print(f"{name:34} {row['median']:9.3f} {row['min']:9.3f} {row['max']:9.3f}  {unit}")

# A median hides a run that lost a sentence: every word that came out different, in every run.
print("\nwords lost and changed, against what was said")
for name in clip_names + ["call"]:
    for number, run in enumerate(runs, 1):
        found = run["call"]["changes"] if name == "call" else next(d["changes"] for d in run["dictations"] if d["clip"] == name)
        print(f"  {name} run {number}: {'; '.join(found) if found else 'none'}")
