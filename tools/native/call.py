# Makes a long two-sided call from invented paragraphs, spoken by macOS voices into files (nothing plays), and scores
# what the app wrote down against it. See docs/bench.md.
#   python3 -I tools/native/call.py make build/call 7620 19400      the room, the call and what was said, for 127 min
#   python3 -I tools/native/call.py score build/call/7620 run.json  words wrong and words given to the right speaker
#   python3 -I tools/native/call.py table build/call/7620 build/call/runs-abc-7620-x8 "Apple M2 Pro" abc   all runs in a table
import difflib, glob, json, os, random, statistics, subprocess, sys, wave

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from words import wer, words  # noqa: E402

RATE = 16000
# Who speaks on which side: the microphone hears you, the Mac plays the two others.
VOICES = [("You", "room", "Samantha"), ("Speaker 1", "call", "Daniel"), ("Speaker 2", "call", "Karen")]
SHARES = [0.4, 0.35, 0.25]

PARAGRAPHS = [
    "Let us start with the bridge over the canal. The inspection found rust under the third span, and the paint crew cannot begin until the steel is cleaned. I would like a date for the cleaning before the end of the month, so that we can tell the shops on the quay when the path will close.",
    "The bakery wants the new ovens in by the first week of March. Their old ones use twice the gas, and the landlord has agreed to pay for the wiring. We still need a plan for where the flour store goes while the floor is open.",
    "I spoke to the volunteers about the spring market. Most of them can come on Saturday morning, but only a few on Sunday. If we move the music stage closer to the fountain, we need fewer people to carry the chairs.",
    "The numbers for the second quarter look better than we expected. Visits to the reading room went up by a third, and the evening hours are now the busiest of the week. I think we should keep the late opening through the summer.",
    "On the ferry timetable, the morning boat leaves too early for the school. Parents have asked for a later crossing at a quarter past eight. The captain says it can be done if the return trip is shortened by ten minutes.",
    "The roof of the sports hall leaks again after every storm. We patched it twice last year, and it is time to replace the whole north side. I have three offers from roofers, and the cheapest one can start in April.",
    "For the garden project we need soil, seeds and a fence that keeps the rabbits out. The school has offered its greenhouse for the seedlings until the weather turns. Who can drive the trailer to collect the soil next Thursday?",
    "The website still shows last year's opening hours. Several people came on a holiday and found the doors closed. Can someone update the page tonight, and put a short note on the front door as well?",
    "I would like to talk about the budget for the festival. The tent costs more than last year, and the sound system needs new cables. If we ask the market traders for a small fee, we can keep the entry free for children.",
    "The cycling route through the park is popular, but the lamps are too far apart. After dark the path near the pond is almost black. The council can add six lamps if we share the cost of the cable.",
    "Our printer in the office has been broken for two weeks. We send everything to the copy shop, which takes an extra day. A new printer would pay for itself within a few months, so I suggest we order one this week.",
    "The choir has asked to rehearse in the big hall on Tuesday evenings. That is when the chess club meets there, but the chess club only needs half of the room. A curtain in the middle would let both of them stay.",
    "The museum wants to lend us old maps of the harbour for the exhibition. They need a room that stays cool and dry, with no direct sunlight. The small gallery upstairs could work if we close the blinds.",
    "Let me sum up where the kitchen renovation stands. The cupboards are in, the sink arrives next Monday, and the tiles are still on a ship somewhere. The cook says she can work with a temporary table until then.",
    "The bus company will change two stops on the hill road. People who live near the old mill will have to walk an extra five minutes. We should ask whether the morning bus can still stop there on request.",
    "We had a long talk with the neighbours about the parking. They would like the spaces in front of their houses kept free on weekdays. If we paint lines and put up two signs, that should be enough for now.",
    "The new members asked for a short guide to the workshop. It should explain where the tools are kept, how to book the saw, and who to call when something breaks. I can write a first draft by Friday.",
    "The water in the swimming pool was too cold again this morning. The heater has a fault that the engineer could not find last time. Until it is fixed, we could open an hour later so the water has time to warm.",
    "About the summer camp, we have room for forty children and already sixty names on the list. We could add a second week in August, if enough leaders are free. Otherwise we need a fair way to choose.",
    "The library's old computers are slow and the screens flicker. A local firm offered to give us ten newer ones that they no longer use. They only ask that we wipe the disks and recycle the old machines properly.",
    "The harvest supper is planned for the last Saturday of September. Last year we ran out of bread and had too much soup. This time we will ask people to say what they bring, so that the table is better balanced.",
    "I checked the insurance for the boat club. It covers the boats and the shed, but not the equipment that members leave there. We should tell everyone to take their own paddles and life jackets home.",
    "The town wants to plant trees along the main street. The shop owners like the idea but worry about leaves in the gutters. If the street cleaners come once more a week in autumn, most of them would agree.",
    "The theatre group needs a place to keep its costumes. The cellar under the hall is damp, and the clothes would spoil there. Perhaps the attic of the old school is dry enough, if we can get a key.",
    "On the question of the new logo, we have four drafts from the design students. Most of us liked the one with the blue wave and the small lighthouse. I would ask them to try it in black and white as well.",
    "The cleaning team asked for a better schedule. Right now they come in while the classes are still running, and they cannot reach half of the rooms. If they start at six instead of four, they can do everything in one go.",
    "The farmers' market has grown so much that the square is full by nine. Some stalls now stand in the side street, where nobody walks. We could open the car park behind the church on market days.",
    "The heating bill for the winter was far higher than planned. The windows on the west side let in a lot of cold air. New seals are cheap, and the caretaker says he can fit them himself over two weekends.",
    "The youth football team needs new goals. The old ones are rusty and one of them has a broken net. A sports shop in the next town sells sturdy ones that fold away, which would also make the field easier to mow.",
    "We still have no answer from the printer about the posters. If they are not ready by Wednesday, we will put the dates on the notice boards and in the newsletter instead. The concert is too close to wait any longer.",
    "The walking group wants a map of the paths around the lake. The old signs are faded and some point the wrong way. Two members know every path and offered to walk them all with a camera this spring.",
    "The café on the corner has asked whether it may put tables on the pavement. The pavement is wide enough for two tables, but not for four. We could allow two tables and look at it again after the summer.",
    "The repair shop for bicycles opens every second Saturday. More and more people come, and the waiting line goes out of the door. If two more volunteers joined, we could open every week.",
    "Let us agree on the next steps before we close. The roof offers go to the council, the market volunteers get their times by email, and the printer gets one more call tomorrow. We meet again in two weeks, same time.",
    "The sound in the meeting room echoes so much that people at the far end cannot follow. Curtains and a large rug would help, and they are not expensive. The furniture shop near the station has both in stock.",
    "The village fair needs a first aid tent this year. The nurse from the health centre can be there in the afternoon, and two scouts have done the course. We should also put a map at the entrance that shows where the tent is.",
]


def say(text, voice, path):
    if not os.path.exists(path):
        subprocess.run(["say", "-v", voice, "-r", "160", "-o", path, "--data-format=LEI16@16000", text], check=True)
    with wave.open(path) as clip:
        return clip.readframes(clip.getnframes())


def make(folder, seconds, target):
    pool = os.path.join(os.path.dirname(folder.rstrip("/")), "pool")
    os.makedirs(pool, exist_ok=True)
    os.makedirs(folder, exist_ok=True)
    # Rendered once, by every voice: the same paragraph sounds the same each time it comes back.
    spoken = {(v, p): say(text, voice, f"{pool}/{voice}-{p}.wav") for v, (_, _, voice) in enumerate(VOICES) for p, text in enumerate(PARAGRAPHS)}
    pick = random.Random(7)
    turns, said = [], 0
    while said < target:
        voice, paragraph = pick.choices(range(len(VOICES)), SHARES)[0], pick.randrange(len(PARAGRAPHS))
        if turns and turns[-1][0] == voice: continue
        turns.append((voice, paragraph))
        said += len(words(PARAGRAPHS[paragraph]))
    speech = sum(len(spoken[turn]) // 2 for turn in turns)
    pause = (seconds * RATE - speech) / len(turns)
    if pause < 0.3 * RATE: sys.exit(f"{target} words do not fit in {seconds} s")
    sides = {"room": bytearray(), "call": bytearray()}
    timeline, at = [], 0
    for voice, paragraph in turns:
        who, side, _ = VOICES[voice]
        sound = spoken[(voice, paragraph)]
        start = int(at + pause)
        for name, track in sides.items():
            track += bytes(2 * start - len(track))
            if name == side: track += sound
        at = start + len(sound) // 2
        timeline.append({"who": who, "side": side, "start": start / RATE, "end": at / RATE, "text": PARAGRAPHS[paragraph]})
    for name, track in sides.items():
        track += bytes(2 * seconds * RATE - len(track))
        with wave.open(f"{folder}/{name}.wav", "wb") as clip:
            clip.setnchannels(1); clip.setsampwidth(2); clip.setframerate(RATE); clip.writeframes(bytes(track))
    json.dump(timeline, open(f"{folder}/said.json", "w"), indent=0)
    print(f"{folder}: {len(turns)} turns, {said} words, {seconds} s, {pause / RATE:.2f} s between turns")


def turns_of(text):
    """The note's turns: (who, words)."""
    out = []
    for block in text.split("\n\n"):
        who, _, said = block.partition(": ")
        out.append((who.strip(), words(said)))
    return out


def score(folder, run_path):
    """Words wrong, and of the words heard right, the share given to the right speaker, after matching each speaker
    in the note to the one said most often under that name."""
    said = json.load(open(f"{folder}/said.json"))
    run = run_path if isinstance(run_path, dict) else json.load(open(run_path))[0]
    text = run["text"]
    reference = [(turn["who"], word) for turn in said for word in words(turn["text"])]
    heard = [(who, word) for who, said_words in turns_of(text) for word in said_words]
    matcher = difflib.SequenceMatcher(None, [w for _, w in reference], [w for _, w in heard], autojunk=False)
    pairs = {}
    for block in matcher.get_matching_blocks():
        for i in range(block.size):
            key = (reference[block.a + i][0], heard[block.b + i][0])
            pairs[key] = pairs.get(key, 0) + 1
    names, taken = {}, set()
    for (truth, shown), count in sorted(pairs.items(), key=lambda item: -item[1]):
        if shown not in names and truth not in taken: names[shown], taken = truth, taken | {truth}
    right = sum(count for (truth, shown), count in pairs.items() if names.get(shown) == truth)
    matched = sum(pairs.values())
    return {"wer": wer(" ".join(t["text"] for t in said), text), "speakersShown": sorted({who for who, _ in heard}),
            "rightSpeaker": right / max(1, matched), "wordsSaid": len(reference), "wordsHeard": len(heard)}


def table(folder, out, machine, commit):
    """The median and the spread of each measure over the runs in `out`, into out/call.json, and a table."""
    # Each run is a process of its own, which writes a list of one call.
    runs = [run | {"score": score(folder, run)} for path in sorted(glob.glob(f"{out}/run-*.json")) for run in json.load(open(path))]
    for run in runs:
        run["score"]["werAtNote"] = wer(" ".join(t["text"] for t in json.load(open(f"{folder}/said.json"))), run["textAtNote"])
    late = lambda r: statistics.mean(r["cpuPerMinute"][-5:]) if r["cpuPerMinute"] else 0
    measures = [
        ("stop to note", "s", lambda r: r["stopToNote"]), ("stop to speakers", "s", lambda r: r["stopToSpeakers"]),
        ("stop to read", "s", lambda r: r["stopToRead"]),
        ("memory at most, recording", "MB", lambda r: r["footprintPeakRecordingMB"]), ("memory at the stop", "MB", lambda r: r["footprintAtEndMB"]),
        ("memory at most, after the stop", "MB", lambda r: r["footprintPeakAfterStopMB"]),
        ("cpu per minute of sound, late", "s", late), ("cpu per minute of sound, first 5", "s", lambda r: statistics.mean(r["cpuPerMinute"][:5] or [0])),
        ("share of a core, late", "%", lambda r: r["cpuPercentLate"]),
        ("live word lag, mean", "s", lambda r: r["liveLagMean"] or 0), ("live word lag, late mean", "s", lambda r: r["liveLagLateMean"] or 0),
        ("live word lag, worst", "s", lambda r: r["liveLagMax"] or 0),
        ("words wrong, note at first", "%", lambda r: 100 * r["score"]["werAtNote"]), ("words wrong, with speakers", "%", lambda r: 100 * r["score"]["wer"]),
        ("words to the right speaker", "%", lambda r: 100 * r["score"]["rightSpeaker"]), ("speakers shown", "", lambda r: len(r["score"]["speakersShown"])),
    ]
    summary = {}
    print(f"{machine}, commit {commit}, a call of {runs[0]['seconds'] / 60:.0f} min played {runs[0]['speed']:g}x, {len(runs)} runs")
    print(f"{'measure':34} {'median':>9} {'min':>9} {'max':>9}  unit")
    for name, unit, read in measures:
        values = [read(run) for run in runs]
        summary[name] = {"unit": unit, "median": statistics.median(values), "min": min(values), "max": max(values), "values": values}
        print(f"{name:34} {summary[name]['median']:9.3f} {min(values):9.3f} {max(values):9.3f}  {unit}")
    print("speakers:", ", ".join(runs[-1]["score"]["speakersShown"]))
    json.dump({"machine": machine, "commit": commit, "runs": len(runs), "summary": summary,
               "raw": [{k: v for k, v in run.items() if k not in ("text", "textAtNote")} for run in runs]}, open(f"{out}/call.json", "w"), indent=1)


if __name__ == "__main__":
    if sys.argv[1] == "make": make(f"{sys.argv[2]}/{sys.argv[3]}", int(sys.argv[3]), int(sys.argv[4]))
    elif sys.argv[1] == "score": print(json.dumps(score(sys.argv[2], sys.argv[3])))
    elif sys.argv[1] == "table": table(*sys.argv[2:6])
