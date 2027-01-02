# Performance results

What the performance work measured, what shipped, what was dropped, and what is still not known. How to measure is in [bench.md](bench.md); the reasons behind the larger changes are in the ADRs, [0002](adr/0002-search-many-meetings-on-the-mac.md) and [0003](adr/0003-read-the-call-while-it-records.md).

Every number is from an Apple M2 Pro with only the Command Line Tools, unless it says otherwise. Times are medians, with the least and the most in brackets. `n` is the number of runs; `n=1` is one run and is not a spread. Load is the one-minute load average at the start and end of the runs. A run that shared the Mac with another measurement is marked, and its time and CPU are not counted. The calls are invented: three dozen paragraphs that macOS voices speak with `say`, of 180, 1800 and 7620 seconds. The dictation clips are the invented clips of `make bench`.

## What shipped, before and after

#35 and #36 are merged; both were reviewed and the review's findings fixed before they merged. How they do together on main is in [#35 and #36 together, on main](#35-and-36-together-on-main).

### Key up to typed

| Build | Key up to typed, all six clips | n | Load | Command |
| --- | --- | --- | --- | --- |
| The first app (before this work) | 0.254 s (0.247–0.263) | 5 runs | 1.7–2.5 | `make bench` |
| main at 077bcc8 | 0.254 s, pooled | 10 alternating pairs, 60 dictations | 1.7–3.0 | `make bench`, two builds in turn |
| #36 (77d068a), a dictation keeps its live words | 0.241 s → **0.155 s**, pooled | 5 alternating pairs, 30 dictations a side | 1.42–2.99 | `IDLE=30 make bench`, two builds in turn |

The changes that shipped kept the time of a dictation the same. #36 makes it shorter: when the key is let go, the words heard live stand and only the open sentence is read again. That holds only for a dictation, and only when both language checks agree with the language the words were read in; otherwise, and for every call, the accurate pass reads it all as before, so a call's note still comes from the accurate pass ([ADR 0003](adr/0003-read-the-call-while-it-records.md)). Per clip, main (077bcc8) → #36 (77d068a), 5 alternating pairs, each run in a fresh process behind the bench lock, load 1.42–2.99. To repeat it, build both and run `IDLE=30 make bench` with each in turn, five times, alternating which goes first:

| Clip | main | #36 | Per-pair difference, 95% interval | Words wrong |
| --- | --- | --- | --- | --- |
| en1 | 0.225 s (0.207–0.261) | 0.147 s (0.124–0.159) | −0.090 s (−0.115, −0.064) | 0% → 0% |
| nl2 | 0.377 s (0.373–0.391) | 0.322 s (0.304–0.339) | −0.058 s (−0.078, −0.038) | 9.7% → 9.7%, the same two words |
| es1 | 0.203 s (0.178–0.269) | 0.177 s (0.151–0.183) | −0.049 s (−0.091, −0.007) | 0% → 0% |
| en2 | 0.215 s (0.199–0.242) | 0.131 s (0.098–0.140) | −0.092 s (−0.114, −0.070) | 0% → 0% |
| es2 | 0.224 s (0.220–0.257) | 0.097 s (0.094–0.104) | −0.132 s (−0.155, −0.109) | 0% → 0% |
| nl1 | 0.265 s (0.240–0.304) | 0.304 s (0.257–0.318) | +0.032 s (−0.010, +0.075), within noise | 0% → 0% |

The bench's call is unchanged: its note has 0% words wrong on both sides, stop to note 0.408 s → 0.399 s, and two speakers are found in every run of both.

### At rest: the call listener (#5)

The call sensor listens for Core Audio's changes instead of asking every two seconds. `PumaCheck idle 30`, the real app unseen, 30 s at rest, n=3:

| | Before | After |
| --- | --- | --- |
| CPU | 0.055 s (0.18% of a core) | 0.025–0.026 s (0.08%) |
| Wakeups | 7.1–7.8 a second | 6.8–7.1 a second |

The unseen app installs no pointer monitor, so the pointer's cost is not in these numbers.

### Pointer moves near the notch (#17)

`PUMA_POINTER_BENCH=5 swift test --filter PointerBench` feeds 1,000 made-up moves, paced like a mouse, to the unseen window. CPU is the process's CPU less the same loop doing nothing, so it can come out below 0. n=5, load 2.1–3.9.

| Place, moves | CPU ms before | CPU ms after | Allocations | One move alone |
| --- | --- | --- | --- | --- |
| Notch, all far | 579 (413–748) | 3 (−8–46) | 114,897 → 1,000 | 48.2 µs → 0.28 µs |
| Side pill, all far | 225 (198–256) | 6 (1–20) | 103,892 → 1,007 | 6.0 µs → 0.29 µs |
| Notch, every 10th near | 570 (534–896) | 745 (297–842) | 265,554 → 192,627 | 47.8 µs → 0.37 µs |
| Side pill, every 10th near | 1,457 (480–1,732) | 5,351 (4,794–5,825) | 1.4 M → 8.2 M | 5.1 µs → 0.28 µs |

The last row grew because the pill now shuts once the pointer leaves: it opens and shuts 42 times instead of 8. Each open or shut costs about 127 ms instead of 182 ms, and that is the pill's drawing, not the pointer path.

### Telling voices apart in batches of 4 (#21)

FluidAudio's segmentation model runs 4 windows per Core ML call instead of 32. `make bench`, n=5, load 1.1–2.3:

| | 32 windows | 4 windows |
| --- | --- | --- |
| Call of 146 s, memory at most | 913 MB (905–925) | **430 MB (414–481)** |
| Whole run, memory at most | 930 MB (908–941) | 441 MB (432–483) |
| Stop of the call to the note | 3.37 s (3.35–3.41) | 3.51 s (3.50–3.55) |
| Voices told apart, warm / cold | 0.58 s / 0.72 s | 0.67 s / 0.82 s |
| Speakers found, of two | 2 | 2 |
| Key up to typed | 0.22 s (0.19–0.38) | 0.24 s (0.18–0.41) |

### The lost start of a call (#22)

The 146 s bench call sometimes lost its first sentence, because a chunk of sound that came late was taken for lost sound, and silence went into the middle of a word. Sound is now placed by when it was heard. `PumaCheck call out.json en1.wav - 1 es1.wav`: en1 as the room, silence as the call, after dictating es1, a fresh process each time, n=20 a build:

| Build | First sentence lost | Any words lost |
| --- | --- | --- |
| Before | 3 of 20 | 4 of 20 |
| After | 0 of 20 | 0 of 20 |
| After, with the file player put back on the main actor | 0 of 20 | 0 of 20 |

### Drift over a long call (#25)

Small losses of sound under 0.25 s are now summed and paid back in the next pause. `DriftTests` simulates two hours, one side losing 0.1 s a minute (`make test`). It is a simulation, not a run of the app.

| After 2 h | Before | After |
| --- | --- | --- |
| The side that loses | 12.0 s behind | 0.002 s |
| Between the two sides | 12.0 s | 0.002 s |

### Long calls: reading while it records (#28), and keeping five minutes of sound (#35)

[ADR 0003](adr/0003-read-the-call-while-it-records.md) says how the call is read while it records. Calls run with `make call`, or `PumaCheck call out.json room.wav call.wav 1 x2` for twice as fast as real sound; words are scored with `tools/native/call.py score`. Each run alone behind the bench lock unless marked.

**30 minutes (1800 s) at 1x.**

| Build | n | Load | Stop to note | Stop to speakers | Peak while recording | Words wrong | Right speaker |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Before #28 (cf2e626) | 1 | | 20.19 s | 47.71 s | 533 MB | 1.22% (56 of 4,594) | 100% |
| #28 (9e91427) | 1 | | 0.34 s | 1.20 s | 594 MB | 1.22% (56 of 4,594) | 100% |
| Before #28, repeats (48f62e4) | 2 | 4.7, then 1.9 | 20.86 / 19.85 s | 46.92 / 45.94 s | 510 / 499 MB | 1.37% / 1.37% | 99.8% / 100% |
| #28 at merge (b65d077), repeats | 2 | 4.0, shared; then 3.7 | 0.36 / 0.35 s | 1.16 / 1.16 s | 536 / 623 MB | 1.37% / 1.37% | 99.8% / 99.8% |
| #35 (a0d17d5) | 1 | 2.2–2.8 | 0.34 s | 1.15 s | 506 MB | 1.37% | 100% |
| #35 with size classes (7b1d33c) | 1 | 2.7–1.6 | 0.35 s | 1.14 s | **373 MB** | 1.37% | 100% |
| #35 after review (ca51b13) | 1 | 4.55, not alone: time is a hint | 0.38 s | 1.25 s | 364 MB | 1.37% | 100% |

The first #28 repeat shared the Mac with other runs and builds; its time and CPU are not counted. The single runs score 1.22% and the repeats 1.37%: the builds differ in how sound reaches the reader (#22 and the bench's file player). Within each pair, before and after score the same.

CPU in the 30-minute call, main against #35, 2 runs each, alternating, load 2.3–3.5: 55.3 / 55.0 and 54.9 / 55.1 s on a core for each minute of sound. Within noise.

**2 hours 7 minutes (7620 s) at 2x.**

| Build | n | Load | Stop to note | Stop to speakers | Peak while recording | Words wrong | Right speaker |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Before #28 (48f62e4) | 1 | 2.4, shared | 87.0 s, not counted | 198.1 s, not counted | 813 MB | 1.31% of 19,411 | 100% |
| #28 (b65d077) | 1 | 2.4 at start | 0.46 s | 5.23 s | 1,190 MB | 1.31% | 100% |
| main after #28 (96e0260) | 1 | 2.2–6.0, shared | 0.47 s, not counted | 5.25 s, not counted | 1,140 MB | 1.31% | 100% |
| #35 (a0d17d5) | 1 | 1.5–2.2 | 0.45 s | 5.15 s | 526 MB | 1.31% | 100% |
| #35 with size classes (7b1d33c) | 1 | 3.1–2.7 | 0.47 s | 5.19 s | **407 MB** | 1.31% | 100% |

#28 made the note come within half a second of the stop, at the price of memory that grew with the call: it kept all the sound and every voice window. #35 keeps only the last five minutes of sound, shares the voice windows' frame weights, and gives the speech library an allocator that rounds big blocks up to size classes. A full test run overlapped about 20 minutes of the #28 run, so its CPU is not given. The 2-hour calls at 2x are single runs; no repeat was made.

Size classes, 180 s call at 4x, alternating, load 2.0–5.0, peak while recording: none 502–522 MB (n=7); 1 and 2 classes per power of two: 514–526 MB, no better (n=2 each); 4: 443–459 (n=5); **8, kept: 432–441 (n=4)**; 16: 421–428 (n=2); 32: 469–471 (n=2). 8 is within noise of 16, with at most 12.5% rounding. On dictation the patch costs nothing measurable: the same Swift code with and without it, 5 alternating pairs, key up 0.253 s against 0.247 s.

### #35 and #36 together, on main

The last check before they merged: main at f8d2715 against the same main with #35 (ca51b13) and #36 (77d068a) merged in, 849cc01. These ran on a busier Mac than the tables above: the load was near 3.5 (3.1–3.9) and Low Power Mode was on. Other tables in this file may come from other conditions, so compare within this section, not across it.

Key up to typed, 3 alternating pairs, each run one dictation of each clip in a fresh process:

| Clip | main | main + #35 + #36 | Per-pair difference, 95% interval | Words wrong |
| --- | --- | --- | --- | --- |
| en1 | 0.260 s (0.215–0.268) | **0.102 s** (0.101–0.128) | −0.137 s (−0.246, −0.029) | 0% → 0% |
| en2 | 0.225 s (0.212–0.247) | **0.129 s** (0.102–0.134) | −0.106 s (−0.128, −0.084) | 0% → 0% |
| es2 | 0.294 s (0.270–0.296) | **0.112 s** (0.101–0.159) | −0.162 s (−0.276, −0.049) | 0% → 0% |
| nl2 | 0.386 s (0.378–0.399) | 0.324 s (0.312–0.374) | −0.051 s (−0.145, +0.042), no clear gain | 9.7% → 9.7% |
| es1 | 0.201 s (0.182–0.283) | 0.186 s (0.179–0.188) | −0.037 s (−0.162, +0.087), no clear gain | 0% → 0% |

The bench's call note has 0% words wrong and two speakers in every run of both.

The 180 s call at 1x, 2 alternating pairs, main → main + #35 + #36: peak while recording 482 / 436 → 428 / 397 MB; stop to note 0.377 / 0.370 → 0.379 / 0.356 s; stop to speakers 0.794 / 0.824 → 0.846 / 0.800 s. All four runs have 2.1% words wrong and 100% the right speaker. `make walk` passes on the combined build.

To repeat it, run `make bench` once in a checkout of each build, which builds `PumaCheck.app` and the clips, and `MINUTES=3 make call` once for the 180 s call's files, in `build/call/180`. Then, three times for the bench and twice for the call, alternating which build goes first:

```sh
lockf <lock> env CHECK=<checkout>/build/check/PumaCheck.app IDLE=30 MAX_LOAD=4 bash tools/native/bench.sh one <pair><build>
lockf <lock> <checkout>/build/check/PumaCheck.app/Contents/MacOS/PumaCheck call out.json <call folder>/room.wav <call folder>/call.wav 1 x1
python3 tools/native/call.py score <call folder> out.json
```

### Searching many meetings (#23)

A question about all meetings searches them on the Mac. The comparison of ways, and why, is in [ADR 0002](adr/0002-search-many-meetings-on-the-mac.md). From invented meetings:

| | Words alone | Words and 5 places by meaning |
| --- | --- | --- |
| Spanish question about English meetings | 10 of 30 found | 25 of 30 |
| Dutch question | 10 of 30 | 25 of 30 |
| English question | 30 of 30 | 30 of 30 |

Search and material for 1,000 meetings, 4.6 million words, ten of them 2 h long: 131–135 ms, the median of 15 runs of 3 questions each (129–149 ms over all), with `PUMA_SEARCH_BENCH` set for `swift test`.

## The speech engines

tinyasr, the engine in the app, against Apple's SpeechTranscriber and DictationTranscriber. main at 077bcc8, n=5 each, one engine on one clip in its own process, the engines taking turns behind the bench lock, load 1.5–3.0. Two system processes kept about two cores busy in every run, the same for every engine. The harness, `PumaCheck engine`, is not in the repository.

Key up to final: the clip fed at the pace of real sound, the key let go, until the final text. File: the whole clip at once, until the final text. Energy and CPU are for one whole dictation, the process and Apple's speech processes together.

| Clip | Engine | Key up to final | File to final | Words wrong | Peak memory | Energy | CPU |
| --- | --- | --- | --- | --- | --- | --- | --- |
| en1, 13.7 s | tinyasr | 195 ms (191–226) | 2.59 s | 0.0% | 294 MB | 11.0 J | 11.6 s |
| | SpeechTranscriber | 147 ms (125–152) | 0.43 s | 2.2% | 27 MB | 0.8 J | 1.3 s |
| | DictationTranscriber | 146 ms (128–148) | 0.77 s | 0.0% | 43 MB | 1.6 J | 3.2 s |
| en2, 13.6 s | tinyasr | 296 ms (293–303) | 2.47 s | 0.0% | 248 MB | 10.2 J | 11.3 s |
| | SpeechTranscriber | 94 ms (85–128) | 0.45 s | 0.0% | 32 MB | 0.8 J | 1.4 s |
| | DictationTranscriber | 257 ms (237–266) | 0.86 s | 11.1% | 43 MB | 2.1 J | 3.4 s |
| nl1, 10.3 s | tinyasr | 231 ms (225–240) | 3.55 s | 0.0% | 189 MB | 16.5 J | 12.4 s |
| | SpeechTranscriber | no Dutch | | | | | |
| | DictationTranscriber | 95 ms (83–120) | 0.59 s | 0.0% | 42 MB | 1.1 J | 2.3 s |
| nl2, 10.9 s | tinyasr | 357 ms (351–435) | 3.88 s | 9.7% | 193 MB | 18.9 J | 13.6 s |
| | SpeechTranscriber | no Dutch | | | | | |
| | DictationTranscriber | 136 ms (113–266) | 0.66 s | 12.9% | 42 MB | 1.1 J | 2.4 s |
| es1, 11.2 s | tinyasr | 236 ms (235–242) | 2.40 s | 0.0% | 244 MB | 10.3 J | 9.6 s |
| | SpeechTranscriber | 76 ms (74–78) | 0.22 s | 2.7% | 33 MB | 0.3 J | 0.9 s |
| | DictationTranscriber | 89 ms (70–103) | 0.60 s | 2.7% | 46 MB | 1.4 J | 2.5 s |
| es2, 14.2 s | tinyasr | 297 ms (289–363) | 2.74 s | 0.0% | 204 MB | 10.9 J | 11.8 s |
| | SpeechTranscriber | 80 ms (78–81) | 0.24 s | 0.0% | 33 MB | 0.4 J | 1.1 s |
| | DictationTranscriber | 95 ms (71–98) | 0.74 s | 0.0% | 45 MB | 1.3 J | 3.0 s |
| two voices, 56.0 s | tinyasr | 850 ms (842–853) | 10.52 s | 0.0% | 273 MB | 46.6 J | 46.9 s |
| | SpeechTranscriber | 148 ms (144–151) | 1.25 s | 0.6% | 39 MB | 3.2 J | 5.1 s |
| | DictationTranscriber | 414 ms (390–421) | 2.96 s | 5.0% | 51 MB | 12.0 J | 14.6 s |
| long, English, 145.3 s | tinyasr | 384 ms (365–387) | 26.94 s | 0.0% | 280 MB | 123.0 J | 119.8 s |
| | SpeechTranscriber | 131 ms (130–132) | 2.83 s | 0.2% | 56 MB | 7.6 J | 13.3 s |
| | DictationTranscriber | 621 ms (615–626) | 7.00 s | 5.1% | 66 MB | 34.1 J | 39.5 s |

How fair it is:

- Apple's engines were told each clip's language. tinyasr works it out among English, Spanish and Dutch, and that check is part of its time.
- SpeechTranscriber has no Dutch. DictationTranscriber has it.
- tinyasr goes through the app's own reader, the only path the app has, so its live pass runs the whole time the key is held, at about 0.85 of a core. That is where its energy goes.
- An earlier table timed tinyasr's final pass alone (a real-time factor of 0.008–0.027) and found Apple at about half the energy. That table left out the live pass and is replaced by this one.
- The energy counters of the GPU and the Neural Engine read about 0 in every run: all three engines run on the CPU.

What it says: tinyasr makes the fewest word errors. Where it has the language, SpeechTranscriber is 1.3 to 5.7 times quicker at key up, reads a whole file 6 to 11 times sooner, and uses 12 to 32 times less energy and about 170 to 270 MB less memory. Moving English and Spanish dictation to SpeechTranscriber, with DictationTranscriber or tinyasr for Dutch, is a proposal for the owner. It is not built, and it would cost a few words on some clips and need the language before the key goes up.

## Tried and dropped

| What | Result | Why dropped |
| --- | --- | --- |
| `MallocLargeCache=0`, the first round's second memory fix (0dde0ea): macOS gives freed large blocks back | `make bench`, n=5: call peak 430 → 245 MB; stop to note 3.51 → 3.63 s; launch 0.28 → 0.37 s. After 5 minutes at rest the note took 1.1 s longer (n=2) | The memory came back as time on the steps people wait for |
| The same setting delivered by starting the app again (856a96d, reverted) | The peak of the 1800 s call fell to 200 MB. Three-way alternating bench, 4 rounds, 24 dictations each, load 2.4–3.2: key up 0.268 s with it, 0.254 s without, 0.253 s on main; the first dictation slower in all 4 rounds. From a terminal, the restart added about 0.77 s to launch | A slower finish for every dictation |
| Turning the allocator's cache off only while a call records | `malloc_zone_pressure_relief`, on each zone, and the memory-event handler give back 0 of the cached blocks. `MallocLargeExpandedCacheThreshold`, `MallocDeferredReclaim` and `MallocAggressiveMadvise` kept all 320 MB in a test of 40 blocks of 8 MB, and are read only when the process starts | Nothing works at runtime. `madvise` by hand would bypass libmalloc's accounting and fake the footprint |
| tinyasr's own pool kept between pushes | No change: most buffers are dropped, not handed back | No gain |
| A keeper of freed big blocks inside tinyasr while a session is open | 180 s call at 4x peaked at 841 MB against 514 MB: kept blocks stay dirty, fresh ones are zero until touched | Worse |
| Voice windows packed, unpacked at the stop | Speakers 28.7 s after the stop of a 7620 s call, n=1 | Replaced by shared frame weights |
| Drawing the island: the path once a frame, or 83 points | CPU while moving 300 ms a second against 327 and 290 ms, n=5 and n=4 | Inside the spread: no cheap variant won |
| Letting go without the language check | No saved run | Rejected because it skipped the language check |
| #36's first version: the live words stood for calls too, and the language checks were skipped when the last 3 s looked sure | Key up on en1 0.028 s | Review rejected it: the note of a call must come from the accurate pass (ADR 0003) |
| Rust build flags for tinyasr: `target-cpu` apple-m1, apple-m2 or native, fat LTO, `opt-level` s | Speed and CPU of the file pass within about 2% of the current build, words wrong the same, n=4–5 | No gain |
| Speech thread count and priority | The current setting, the performance cores up to 4 on a user-interactive queue, was best, n=5 | No change |

## Not measured, or not proven

- **The rest of the 30-minute repeats.** Three repeats of each build were planned; two ran, and one of those shared the Mac.
- **A CPU profile of a call.** CPU per minute of sound is measured, not where it goes. The rise seen once on #35 (54.1 against 46.9 s a minute) did not come back in the alternating pair above.
- **Icon redraws on a pill change.** An open or shut of the pill costs about 127 ms of drawing, and the notch row with every 10th move near still makes 192,627 allocations in the pointer bench (#17). Neither is split by cause.
- **Drawing the island with plain icons instead of Buttons.** Not tried.
- **Energy on the GPU and the Neural Engine.** Their counters read about 0 in every run, so the energy figures above are the CPU's alone. Whether 0 is true or a counter that does not see the work is not proven.
- **The first search question in another language.** It reads every meeting's gist once, about 13 ms a meeting, about 13 s for 1,000. A follow-up answers from words alone until the vectors exist, or makes them ahead of time.
- **The 500 MB goal for a 2-hour call** is met in one run (n=1), with the size classes of #35.

## The phone and its keyboard, on the simulator (R15)

Simulator numbers, as the ground a phone's numbers will be compared with: one Mac with Xcode 26, iOS 26.2 simulator runtime, `n=1`, so no spread. Before is the app of `ios/app` at 4d1ba7f; after is the same app with the microphone opened off the main thread (R15, 5df3e4f). Both are built into a fresh derived-data folder by `tools/native/ios-app.sh build` (Debug, arm64 simulator), with the compiler's cache warm, so the build time is the app's own, not the packages'.

| | Before | After |
| --- | --- | --- |
| Build, Debug, fresh derived data, warm cache | 20 s | 18 s |
| Keyboard binary (`PumaKeyboard`, its stub) | 55,776 bytes | 55,776 bytes |
| Keyboard code (`PumaKeyboard.debug.dylib`) | 9,127,824 bytes | 9,196,576 bytes (+0.8%) |
| Keyboard extension, whole | 9,992 KB | 10,060 KB |
| App, whole, with its models | 142,964 KB | 143,172 KB |
| Symbols of tinyasr, FluidAudio, SpeechEngine or AVAudioEngine in the keyboard (`nm`) | 0 | 0 |
| Libraries of them the keyboard links (`otool -L`) | 0 | 0 |

A Release build of the after tree for the simulator: the keyboard is 4,875,280 bytes and has none of those symbols either, and the app holds no `RecordedMicrophone` symbol (`nm -a`; `PhoneSound` has 252, so the check reads the binary).

At launch the app asked the sound system for its input on the main thread; in two crash reports of a simulator build it gave no answer for about 9 s and iOS ended the app. After, the main thread only starts the open: the engine answers on a queue of its own, and no answer within 3 s counts as a failure (`PhoneSoundTests.theMainActorIsFreeWhileTheSoundSystemHangs`). How long each step takes on a phone is measured with the signposts in [bench.md](bench.md#the-phone-and-its-keyboard-signposts).

## The Puma keyboard on the simulator (R17)

Before is the keyboard of `ios/app` at fac8cf5: the mic and four keys of the host's own (space, delete, return, the globe). After is this row at 622d00c: the letter keys of the glass design, typing without Puma, and the listening pane. Fixed is this row with the two fixes below.

**How it was read.** The keyboard is a Release build for an iOS 26.2 iPhone simulator, put into the Debug app (only a Debug app hears a recording; a Release one would ask for the simulator's microphone, which is the Mac's own). A UI test holds the keyboard in each state while the Mac reads the keyboard's process with `footprint` (three reads a second apart), and `vmmap --summary` and `heap` in runs of their own, since they stop the process: at rest with the letters shown, while it listens with the words heard, after ✓, and after the keyboard went away and came back four more times, with a dictation each time. Three runs each, one Mac with Xcode 26; the three agreed within 1 MB. Simulator numbers are for comparing two trees, not for the budgets: about 23 MB of the simulator's footprint is dyld's own memory and the system libraries' `__DATA`, which a phone shares through its shared cache.

| Keyboard memory (`footprint`, MB) | Budget | Before | After | Fixed |
| --- | --- | --- | --- | --- |
| At rest, the letters shown | 30 | 42 | 48-49 | 47 |
| Listening, the words heard | 35 | 44 | 50 | 48-49 |
| After ✓ | | 44 | 52 | 49-50 |
| Shown again four more times | | 46 | 73-74 | 54-56 |
| Most over the run (`phys_footprint_peak`) | | 49 | 74-75 | 57-59 |
| Keyboard code (Release binary) | | 5,175,040 bytes | 6,052,416 bytes | 6,052,416 bytes |

**Where it went.** Each part was turned off in a copy of after, one at a time, and the heap read with it:

- **Every showing kept the keyboard before it: +21 MB after four.** iOS makes a new controller each time the keyboard shows again, in the same process, and keeps the input view of the one that went. The SwiftUI view stood in it, so each went on living with its models and about 5 MB of SwiftUI's graph for the keys: after five showings the heap held five `_UIHostingView<KeyboardShell>`, five `KeyboardModel`s and 155 keys. Before leaked the same way, but its view was four keys. Fixed: the host takes its view out when it goes (`KeyboardHost`'s `deinit`, `KeyboardHostTests.aKeyboardThatWentLeavesNothingInTheViewIOSKeeps`), and one hosting view is left: 74 to 55 MB.
- **The letter keys: +8 MB at rest.** Without them the keyboard is 40 MB. The heap has 4.9 MB more, in 47,000 more blocks: the values SwiftUI tracks for each key, its accessibility, its button style, and the graph's own pages. A button each, with its style and gestures, was 2 MB of it: a key is now a view that VoiceOver presses, as it was (the surface over the keys takes the fingers): 49 to 47 MB.
- **Not where it went:** the keys' hard edge (a shadow each: no change), the glass under the keys (one `glassEffect` for the whole keyboard, not one a key: 1 MB, within a run's spread), the touch surface (none), the input view that clicks (none), the fonts (1 MB of files, mapped and clean), and the letters while Puma listens (they are not built). The listening pane adds 1-2 MB, the words and the bars.
- **Left, a follow-up:** each showing still adds about 1.5 MB (iOS keeps the old input views, five after five showings, each now empty), against about 0.5 MB before. Whether a phone does the same, and whether the keyboard's own input view (`KeyboardHost.ground()`, for the clicks) or the system's is the one kept, is to be read on a phone.

**What it would take to meet 30 and 35 MB.** The simulator cannot say whether a phone meets them; a phone in Release, with Instruments' allocations, can. If it does not, the keys are the part that is left: drawing the keyboard as one view (one `Canvas` for the keys, and one accessibility element a key made by hand for VoiceOver) in place of a SwiftUI view a key would take back up to the 7 MB the keys cost here, without changing the look. That changes how the keys are built, and is its own row.

**On a real iPhone.** A Release build at 5833c1f on iOS 27.0.1, six recordings of the keyboard's process:

| Keyboard on a real iPhone | Budget | Memory | CPU at most | Result |
| --- | --- | --- | --- | --- |
| Open on the screen | 30 MB | 14 MB | 0.7% | passed |
| Asleep | 30 MB | 13 MB | 0.7% | passed |
| While dictating | 35 MB | not read yet | | open |

The simulator's 47 MB says nothing about a phone. The number while dictating is still to be read on the phone.

- **The three times are not measured.** `phone-moments.sh` streams the simulator's log for the signposts of [bench.md](bench.md#the-phone-and-its-keyboard-signposts), and it read none: `log stream` does not show signposts, and `log show --signpost` read after the walk found none either. Reading them needs a trace (`xctrace record`, as bench.md says) or `XCTOSSignpostMetric` in the walk; until then no time is given, and none is estimated.
- **Speech stays out of the keyboard.** Its binary has no speech or engine symbols (`nm`: tinyasr, FluidAudio, SpeechEngine, AVAudioEngine, SFSpeech: 0 before and after) and links none of their libraries (`otool -L`: 0).
- **What the code does for the times.** A key press redraws only the keys' own view, and only where the plane, the field or the finger changed; the keys' places are worked out once per width and rows; the keys themselves are one view that is skipped when nothing they draw changed; a long dictation's live words are cut to their newest 400 characters; and the letters are not built while Puma listens. Tests hold each of these (`TypingModelTests.aPressThatChangesNoKeyRedrawsNone`, `KeyboardPartsTests.onlyTheSideThatShowsIsBuilt`, `KeyboardPartsTests.liveWordsTakeOnlyTheirEnd`).
