# ADR 0003: Read the call while it records

Status: Proposed. Scenarios in `docs/features/notetaker.feature` and `docs/features/after-the-call.feature`.

## Context

A call is read twice: live, for the words that show while it records, and once more with the whole context, for the note. Until now the second pass, and telling the voices apart, began at the stop. Each takes time in proportion to the length of the call, one side after the other, so the note of a long call came minutes after its end, and the voices took a copy of the whole sound in floats, twice the size of the sound itself.

The speech library already reads a recording in pieces (`tinyasr_file_push`, `tinyasr_file_next`) with a bounded window, and the voice models already work on windows of ten seconds and can join windows read apart (`prepareWindow`, `DiarizationFeatures.concatenating`). The work was done at the wrong moment, not by the wrong code.

## Decision

1. **The accurate pass keeps up while it records.** `AccuratePass` in PumaCore reads each stretch of one language from where it began, five seconds at a time, fifteen seconds behind the newest sound, on the speech queue, at most one piece for each tenth of a second of sound that comes in. At the stop only the last twenty seconds or less are left. It pushes the same pieces as a pass over all of it would, so the words are the same. It reads the sound the reader keeps, each piece placed by when it was heard, by the clock of its source (`Sound.Clock`), so a pause is silence in it and sound that only arrived late is not, and short losses are paid back in a pause, never inside a word: its words land where the live words do.
2. **Nothing is read in the first minute.** A recording heard in one language is read in the language of its first minute, as before; once that minute is there it is listened to once, and the pass begins. A short call is read at the end, as before. A dictation ends with its live words when both checks of the language agree with the one they were read in (`Purpose.dictation`); otherwise it is read at the end, as a call is.
3. **A plan that changes reads again from where it changed.** The plan is where each language began, and the languages chosen. When a change of language is heard after the pass read past where it began, the stretch keeps its words from before that place, and the new language is read from there. A first stretch whose language turns out to be wrong is read again from the start. It reads again no further back than the sound that is kept, the last five minutes (`SoundTape`); what it read before that stays as it was read. The holes where another chosen language may be (`fill`) are looked at as the words come in, and each is asked about once.
4. **The voices are told apart in windows while it records.** Each side of a meeting has a `VoiceEar` that the reader gives the same sound it keeps, gaps included. Each window of ten seconds goes through the voice models as soon as it is whole, at the steps of the whole pass (two seconds); the ear keeps one window of sound and what the models found, without the log-probabilities and the weights of each frame of each embedding, unpacked as each window comes; the weights of the frames, ones and zeros for each voice, are kept once for each different one (`SharedFrames`). At the end the windows are joined and clustered, which is all that is left; clustering reads no sound. A resumed meeting joins what the ears of its parts heard, one after another, so no sound is kept after the call.
5. **The note never waits for the voices.** The note shows You and Them as soon as everything is read; the speakers come in when they are told apart.

## Where each piece runs, and when

| Piece | Where | When |
| --- | --- | --- |
| Live words | speech queue, user-interactive | every tenth of a second of sound |
| Accurate pass | speech queue, after the live words of the same sound | one piece of 5 s, 15 s behind, from the end of the first minute |
| Its last 20 s, and the holes after the last word | speech queue | at the stop |
| Voice windows | the ear's task at utility priority, the models through `VoiceSorting` | every 2 s of sound, 10 s behind |
| Joining and clustering the windows | `VoiceSorting` | after the note shows |
| Summary | the writer | after the speakers |

## Consequences

- The cost of the accurate pass and of the voice windows moves from after the call into it; the total does not grow. Both share the cores with the live words, so the live word lag is measured with them (`make call`).
- A change of language heard late reads its stretch again, and a wrong first language reads all of it again: rare, and the words come out right.
- The voices of a call are joined over all of it, as before, so a speaker keeps one name for the whole call.
- Memory while it records holds the last five minutes of the sound in blocks of a minute, the words, and what the models found in each window of each side, its frames sharing their weights. The allocator keeps freed large blocks dirty for later, 40 to 300 MB more in a long call, sampled each second; turning that off (`MallocLargeCache` 0) made each dictation finish later, so it stays on. The speech library asks for its blocks of 128 KiB or more in size classes, an eighth of the power of two at or above each, so a block grows by less than a quarter (`tools/native/tinyasr.patch`, tested each time `vendor.sh` builds it): its live re-decode grows a little with each push, and in classes the next ask fits a block the last one freed, where exact sizes filled the cache with blocks no one asked for again. A change of language or a first language found wrong after more than five minutes leaves what was read before as it was read, also when the change began before the sound still kept.

## Gates

| Gate | Checked by |
|---|---|
| What is read while it records is what the end would read; a short one is read at the end | `AccuratePassTests` in PumaCoreTests |
| The sound it reads is placed by when it was heard, losses paid back in a pause | `SoundClockTests` in PumaAdaptersTests, `DriftTests` in PumaCoreTests |
| A change of language heard late, a wrong first language, holes asked once | `AccuratePassTests` |
| The note shows before its speakers; ears hear each side; nothing is sorted again at the end | `NotetakerTests.theNoteShowsBeforeItsSpeakers` |
| A resumed meeting joins what the ears of its parts heard | `RecordingTests.aResumedMeetingJoinsWhatItsEarsHeard`, `JoinedEarsTests` (two real ears, where the voice models are) |
| The weights of the frames of the voice windows are kept once for each different one | `SharedFramesTests` in PumaAdaptersTests |
| Only the last five minutes of sound are kept, and read again; a change that began before them keeps what was read | `SoundTapeTests`, `AccuratePassTests.aFirstLanguageFoundWrongLateIsReadAgainAsFarBackAsTheSoundIsKept`, `AccuratePassTests.twoChangesThatBeganBeforeTheKeptSoundKeepWhatWasRead` |
| Stop to note, stop to speakers, memory, cpu, live lag on 30 and 127 minutes | `make call`, numbers in the pull request |
| Words and speakers on the bench clips | `make bench` |
| A call's note always comes from the accurate pass; a dictation keeps its live words only when both language checks agree | `PurposeTests` in PumaCoreTests |

## Revisions

- 2026-12-31, Proposed.
- 2027-01-01, a dictation in one language ends with its live words and the open sentence read to its end, and its accurate pass does not keep up; a call is unchanged.
