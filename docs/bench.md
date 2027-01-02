# Measuring the app

`make bench` builds the check tool and runs `PumaCheck bench` five times, each in a fresh process. It measures the real app, unseen, the way `make walk` walks through it: real models, real windows that nobody sees, the real call sensor. Voices that macOS speaks into files are the microphone; a stopwatch stands in for the cursor, and `HandKeys` for the key. Nothing plays, shows, or takes the keyboard. A run takes about six minutes. What it has measured so far is in [performance.md](performance.md).

```sh
make bench                    # five runs
RUNS=3 IDLE=60 make bench     # three runs, a minute at rest
BENCH_LOCK=/path/lock make bench   # wait for other benches that use the same lock
```

It writes `build/bench/<machine>-<commit>.json`, with every run and the median, the least and the most of each measure, and prints a table. The commit ends in `-dirty` when the code differs from it. Before each run it waits while the load of the last minute is above 3 (`MAX_LOAD`), and keeps the load in the file. Compare two files of the same Mac only. `PumaCheck call out.json room.wav call.wav 3 a.wav` runs only a call, three times, after dictating `a.wav`: the room from one file and the Mac's sound from the other, or silence for `-`. `x4` after the times plays both four times as fast as real sound. It prints each note and what it cost, and writes what each call measured to `out.json`: the measures of the call below, and those of a long call.

| Measure | What it is |
| --- | --- |
| launch to ready | From the moment macOS started the process to the models being loaded |
| idle | A window of `IDLE` seconds (30) after 5 to settle, nothing shown and nothing recording: share of a core, wakeups a second, the energy macOS estimates, and memory (`phys_footprint`, Activity Monitor's Memory) |
| idle after work | The same at the end, after the dictations and the call |
| key down to recording | `keyDown` until the recorder records |
| first live word | From the first voice in the clip to the first live word |
| live word lag | How long after its sound each live word showed up |
| key up to typed | `keyUp` until the text reaches the typer; real-time factor: that for each second of sound |
| voices told apart | `VoiceSorting.stretches` on two voices, the first time with loading its models, then warm |
| call | A call of 146 seconds as the room: memory at its end and at most, stop until the accurate pass is read, stop until the note shows its words, and until its speakers are in |
| words wrong | Word error rate of the final text against the text that was said, per clip and for the call. Below the table, each run's lost, added and changed words, since a median of 0 hides a run that lost a sentence |

The clips are made by `say` from invented texts in `tools/native/bench.sh`, at 16 kHz, so another Mac makes the same ones. The models write numbers as digits, so a number word up to fifty counts as its digits; other forms, such as a time, still count as wrong. The rate is for comparing, not for its own sake.

## A long call

`make call` plays a call of `MINUTES` (30) through the real app, unseen, with `PumaCheck call`, the room and the call each from its own file, and prints the median, the least and the most over `RUNS` (1) fresh processes. `tools/native/call.py` makes the call from three dozen invented paragraphs that three macOS voices speak into files: you in the room, two others on the call, one turn after another, about 153 words a minute. Nothing plays.

```sh
make call                                        # half an hour, as fast as real sound: half an hour
MINUTES=127 WORDS=19400 SPEED=4 RUNS=3 make call # 127 minutes, played four times as fast
```

| Measure | What it is |
| --- | --- |
| stop to note | The red square until the note shows its words |
| stop to speakers | Until the speakers are in the note |
| memory | At most while it records, at the stop, and at most after it |
| cpu per minute of sound | Seconds on a core for each minute of the call, late in it and at its start; and the share of a core in the last five minutes |
| live word lag | How long after its sound was played each live word showed up |
| words wrong, words to the right speaker | Against what was said, in the note as it first shows and with its speakers; of the words heard right, the share under the name of the one who said them |

Played faster than real sound, the live pass falls behind when the Mac cannot keep up, and the sound waits in its queue: the live lag, the memory and the stop to note then include that backlog. At four times as fast, a lag that stays flat from the start to the end of the call says it kept up. Compare runs of the same speed only.

What it cannot see: unseen, the island does not watch the pointer, so the cost of the global mouse monitor is not in the idle numbers. The call side hears silence from a file instead of the Mac's sound.

## The phone and its keyboard: signposts

The iPhone and iPad app and the Puma keyboard mark five intervals with `OSSignposter`, all in one file, `PumaUI/App/Models/Signposts.swift`: subsystem `tech.warike.puma`, category `Bench`. They are in every build, so a number before a change and one after it come from the same code. A signpost costs next to nothing while nobody records.

| Interval | From | To | Where |
| --- | --- | --- | --- |
| keyboard load to first appear | the keyboard's model is made | its view first appears | `KeyboardModel.init`, `KeyboardShell` |
| key press to insertText | UIKit hands the keys a touch that types: a key let go, a delete touched or repeating, an accent chosen | what it does is done to the field | `TypingModel.send` |
| mic tap to listening | the round mic is tapped while Puma is ready, and the keyboard asks | the app says it listens to that ask. A tap that opens Puma at once starts no interval; a tap that gets no answer within `Link.askPatience` ends it with the message "Puma opened", counted apart as "mic tap to Puma opened" | `KeyboardModel.perform` |
| finish to text inserted | ✓ is tapped | the text is in the field | `KeyboardModel.finish`, `KeyboardModel.perform` |
| app launch to first page | the app's model is made at launch | the notes first appear | `PhoneApp.init`, `PhoneShell` |

The keyboard runs in a process of its own, `PumaKeyboard`; the last interval is in `Puma`. The export of a trace counts the taps that opened Puma as "mic tap to listening" too: read them apart by their end message, "Puma opened", as `phone-moments.sh` does.

```sh
# A simulator: the intervals as they happen
xcrun simctl spawn booted log stream --signpost --predicate 'subsystem == "tech.warike.puma" AND category == "Bench"'
# A phone or a simulator, recorded: open the trace in Instruments, os_signpost track, or export the intervals
xcrun xctrace record --template 'Logging' --device <the device id> --all-processes --time-limit 60s --output puma.trace
xcrun xctrace export --input puma.trace --xpath '/trace-toc/run/data/table[@schema="os-signpost-interval"]'
```

`tools/native/phone-moments.sh` does it unseen on an iPhone simulator: it runs the walk's `testTheKeyboardsMoments`, reads the signposts with `log stream`, and the keyboard process's footprint from the Mac it runs on, and prints each moment's median, 95th percentile and most, and the keyboard's most memory at rest and while it listens.

Compare runs of the same device only, the first interval after a fresh install apart from the rest: iOS loads the keyboard from disk the first time.

## The phone's Notetaker: a long note and a long list

`PhoneBenchTests` in `apps/ios/Tests` holds two budgets of the Notetaker. The walk skips them; they run by hand on a simulator, with `TEST_RUNNER_PUMA_BENCH=1` set for `xcodebuild test-without-building -only-testing:PumaWalkTests/PhoneBenchTests/<test>`. On a simulator they are only for comparing two builds of the same Mac.

| Test | What it does | What to read, and the budget |
| --- | --- | --- |
| `testALongNote` | Starts a note that hears `PUMA_LONG`, a recording made with `say -o` from invented sentences (30 minutes), keeps the sheet up until `PUMA_LONG_END`, the recording's last word, shows, then stops and waits for the note | The app's footprint, read from outside it every 10 seconds (`footprint <pid>` on the Mac that runs the simulator): no more than 5 MB of growth after the first minute |
| `testScrollingTheNotes` | With notes put in the app's folder before it starts (300 for the budget), swipes up and down fast, five times | The hitch time of `XCTOSSignpostMetric.scrollingAndDecelerationMetric`, in the result bundle: no more than 5 ms of hitches a second |

### A long transcript

`LongTranscriptBench` in `PumaUITests` opens the Transcript's `Conversation` of an invented two-hour note, 18,000 words put into turns the way a recording is, in three shapes: with speakers (300 turns), with none (one turn), and said without a stop (one sentence). It lays the page out at an iPhone's size in a window nothing shows, and prints a `BENCH transcript` line a shape. Off unless `PUMA_TRANSCRIPT_BENCH` is set to the number of opens: `PUMA_TRANSCRIPT_BENCH=5 swift test --filter LongTranscriptBench` on the Mac, or `TEST_RUNNER_PUMA_TRANSCRIPT_BENCH=5` for `xcodebuild test -only-testing:PumaUITests/LongTranscriptBench` on an iPhone simulator.

| Measure | How | Budget |
| --- | --- | --- |
| Open | From making the view to its first layout done, the median of the opens | 250 ms |
| Lines laid out | The bubbles whose body ran, and their characters, counted in `Conversation` in a build for development | A few screens: 60 lines, 24,000 characters (`LongTranscriptTests`) |
| Memory | The process's footprint after the first open, less before it | |
| Hitches | Two seconds of scrolling up, 40 points a frame, each frame laid out at once: the time past each frame's 16.7 ms, a second | 5 ms a second |

The hitches are the main thread's own, measured in the process; they are for comparing two builds of the same Mac, as `testScrollingTheNotes` is for the real scroll.
