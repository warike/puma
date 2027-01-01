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
