# ADR 0005: The keyboard asks, the app listens

Status: Accepted. Scenarios in `docs/features/phone-keyboard.feature` and `docs/features/phone-notetaker.feature`.

> The **Puma keyboard** only asks and inserts; the **app** records and reads, in the background for a **ready** time it shows; they talk through **two files in the App Group, one writer each**, and a Darwin notification.

## Context

On the phone Puma does two things: dictate into the field of any app, and take notes from one button. iOS lets no app draw over another, and only a keyboard extension can put text into another app's field (`textDocumentProxy.insertText`). A keyboard has no microphone ("Custom keyboards … have no access to the device microphone", Apple's App Extension Programming Guide) and little memory; the speech models are about 80 MB. An app may not start recording while it is in the background (Apple, developer forums thread 120038); a recording started in front goes on. The spike (row R1, iOS 26.2 simulator) showed: the keyboard inserts text; keyboard and app reach each other through an App Group folder and a Darwin notification in under 30 ms, with the app in front or behind; SwiftUI's `openURL` inside the keyboard opens the app, and iOS then shows "◀ back" to the app the person came from; `extensionContext.open` returns false; stale keyboard instances kept listening and inserted one reply two or three times.

## Decision

1. **The app records and reads; the keyboard never does.** The keyboard links no speech, sound or model code: PumaCore, PumaUI and PumaLink only (see Revisions).
2. **The phone runs the Mac's `AppModel` whole** (`PumaUI/App/Models/AppModel.swift:39`), with iOS adapters in `Services`: `PhoneSound` (in `PumaAdapters/Sound/`, next to `MacSound`), `PhoneAccess`, `KeyboardTyper`, `PhoneWriting` (Apple's model only), and quiet adapters for what the phone has not (`NoCalendar`, `NoCalls`, `NoShortcuts`, `NoSignIn`) in `PumaAdapters/Phone/`. No copy of a model. Rejects: phone models of their own, which repeated `DictationModel` and `NotetakerModel`.
3. **Two files, one writer each** (p21), in the App Group folder: the keyboard writes `keyboard.json` (`KeyboardAsk`: an id, a `DictationKey.Act`, and whether it is showing); the app writes `app.json` (`AppAnswer`: ready until a time, listening with levels and words, text for an id, or closed with a reason), and stamps it with a beat every `Answer.beat` while it is ready or listening. The keyboard also writes `inserted(id)` after it put a text in, and beats every `Answer.beat` while its dictation is open. Each side rereads the other's file on its own beat, so a missed notification costs at most one beat. A beat more than `Answer.stale` in the future counts as stale (clock changes). After a write, the writer posts a Darwin notification; the reader reads the whole file. Newest wins; nothing queues. Rejects: one shared file (two writers), a socket or XPC (not open to keyboards).
4. **Text is inserted once, and only where it was asked.** `KeyboardTyper.type(_:)` keeps the `TextTyper` contract (`PumaCore/Ports/MacPorts.swift:42`): it returns true only when `keyboard.json` says the asking keyboard is showing, and then writes `text(id:)`; otherwise it puts the text on the clipboard and returns false, and the notice says `copiedWords` of the adapter ("Copied. Paste to add it"). The keyboard inserts a text only for its own current ask id, remembers the last id it inserted, and removes its listener when it disappears. The app waits `Insert.patience` for the keyboard's `inserted(id)`; without it, and after reading `keyboard.json` once more, the adapter puts the text on the clipboard as well (the adapter copies, as `CursorTyper` does). The note is saved either way, so a text is never lost.
5. **Opening the app.** When `app.json` is missing, says closed, or its beat is older than `Answer.stale` (the app was killed or suspended), or a tap gets no answer within `Ask.patience`, the mic button opens `puma://dictate` with SwiftUI `openURL`. The app starts the microphone in front, answers ready, and the person goes back with iOS's "◀" link. Rejects: `extensionContext.open` (false on the simulator; Apple: only Today and iMessage extensions), the responder-chain trick (private behaviour).
6. **A dictation ends with its keyboard.** When the keyboard that asked stops showing, or its beat is older than `Answer.stale`, the app cancels that dictation: nothing is saved, copied or inserted, as with ✕. So the room is never written down without a Puma control on screen.
7. **Ready is the microphone kept on, and shown.** Since recording may not start in the background, the app keeps its input running (`UIBackgroundModes: audio`), drops what it hears between dictations (never kept, never saved), and stops after `Ready.time` since the last dictation or at once from the app's stop button. The keyboard shows the ready mark with its end; iOS shows its orange dot the whole time. Input lost (a call, Siri) → the dictation finishes with what was said, the answer says closed, and the next tap opens the app again.
8. **Full Access** is asked for the App Group only. The keyboard sends nothing over the network, stores nothing typed, and reads only the text it inserted. The app says this in one line.
9. **The notetaker** is `notetaker.toggle()` from one button; it hears the room through the microphone, not the other side of a phone call, and the app says so in one line by the button.

## Constants

| name | value | purpose |
|---|---|---|
| `Ready.time` | 300 s | how long the mic stays on after the last dictation |
| App Group | `group.<bundle prefix>.puma` | the shared folder; prefix from the build settings, not in code |
| `keyboard.json`, `app.json` | file names | one writer each |
| notifications | `<group>.keyboard`, `<group>.app` | Darwin names, posted after a write |
| URL | `puma://dictate` | opens the app to start listening |
| `Answer.beat` | 2 s | the app's heartbeat in `app.json` while ready or listening |
| `Answer.stale` | 5 s since the last beat, or past `ready(until:)` | the keyboard drops the ready mark and treats the app as closed |
| `Ask.patience` | 1 s | a tap with no answer opens the app |
| `Insert.patience` | 1 s | no `inserted(id)` → the text goes to the clipboard too |

## Invariants

| invariant | meaning | how |
|---|---|---|
| one writer per file | no lost write between processes | `KeyboardLink` writes only its own file; test `KeyboardLinkTests` |
| text once, in the asking field | never a double insert, never another app | `KeyboardModel` keeps the last inserted id; test replays an answer twice |
| a dead app is seen in 5 s | no ready mark without a live app | beat + `Answer.stale`; test writes a ready answer with an old beat and no app |
| no dictation without its keyboard | the room is never written down unseen | keyboard beat + cancel on showing=false or stale; test starts a dictation, drops the keyboard, checks the recorder is idle within 5 s and nothing saved |
| a text is never lost | field, clipboard, or at least the note | `Insert.patience` fallback; test drops `showing` between the check and the write |
| mic off after the ready time | never longer than shown | `PhoneSound` stops on `later(Ready.time)`; test with a clock |
| sound never saved | privacy as on the Mac | no file write in `PhoneSound`; `arch-file-io` lint |
| the Mac unchanged | same behaviour and text | `make check`, `make walk` pictures equal on main and the branch |

## Assumptions

| assumption | what breaks if false |
|---|---|
| iOS keeps an app with a running audio input alive in the background | ready is shorter than shown; checked on the iPhone (R9) |
| `openURL` from a keyboard keeps working on devices | the first dictation needs the person to open Puma by hand |
| Darwin notifications reach a backgrounded app with audio running | the keyboard reads `app.json` `every` 0.5 s while it waits, for at most `Ask.patience`, then opens the app |
| both model files fit in the app's memory beside the host app | the app is killed; measured in R8 |

## Gates

| path | reversible? | blast radius | gate |
|---|---|---|---|
| keyboard ↔ app files | yes | small | tests in PumaCoreTests and PumaAdaptersTests, run on the iOS simulator in CI |
| microphone kept on while ready | yes | large (privacy) | test that it stops at `Ready.time`; the mark shows the end; phone walk picture |
| Full Access wording | yes | large (trust) | the one line is in a feature scenario and a picture |
| fences in shared Mac code | yes | large (the Mac app) | `mac-only-api` lint, iOS build in CI, `make walk` on the Mac |

## Rejected alternatives

- A floating button over other apps: iOS allows none.
- Recording in the keyboard: no microphone, little memory.
- Starting the recording per dictation from the background: iOS refuses it.
- `AudioRecordingIntent` with a Live Activity: a widget extension and a Live Activity for the same result; not fewer steps. Later, maybe.
- A new port for text into the field: `TextTyper` already says it.
- Phone copies of the models: repeated code and rules.

## Consequences

- Positive: one engine, one set of models and rules on both; the keyboard stays small.
- Negative: the first dictation after a while leaves the app you type in once; iOS's orange dot stays on while ready.
- Neutral: shared Mac files carry `#if os(macOS)` fences; new Mac-only calls there need one too (lint).

## Open questions

- Background survival on a real iPhone: measured in R9 (owner: this chat).

## Revisions

- 2027-01-01, Accepted. Captains: the brief for the split (decided); the spike R1 for openURL and the ready design; precedents for AppModel reuse (`AppModel.swift:39`), `TextTyper` (`MacPorts.swift:42`), `DictationKey.Act` (`DictationKey.swift:5`), `PhoneSound` in Sound/ (`Microphone.swift:8`); defaults of this chat for `Ready.time` 300 s and xcodegen. Lost in the map's challenge: phone models of their own (three rounds), a `Handoff` enum of new acts, a `HandoffLine` port.
- 2027-01-01, Revised after the ADR's challenge round 1 (failure and privacy lens, judge of another vendor: FAIL): a heartbeat and `Answer.stale` 5 s so a killed app is seen at once instead of after up to 5 minutes; `Ask.patience` 1 s; the keyboard acknowledges with `inserted(id)` and the adapter copies to the clipboard when no acknowledgement comes. Captain: this chat, on the refuter's cases.
- 2027-01-01, Revised after the ADR's challenge round 2 (failure and privacy lens, judge of another vendor: FAIL): a dictation ends with its keyboard (cancel on showing=false or a stale keyboard beat, nothing saved); both sides reread the other's file on each beat; a beat in the future counts as stale; the clipboard fallback rereads `keyboard.json` first. Rounds used: 2 of 2; nothing left open. Captain: this chat, on the refuter's cases. Locked.
- 2027-01-01, Revised after the app's review (judge of another vendor: FAIL, the keyboard linked PumaStartup and with it the speech and sound adapters): the two shared files, `SharedFolder` and the group's name move from `PumaAdapters/Phone/` to a module of their own, `PumaLink`, which imports PumaCore only. The keyboard links PumaCore, PumaUI and PumaLink, and the `arch-import` row for `apps/ios/Keyboard/` keeps `PumaStartup` and `PumaAdapters` out. Rejects: the keyboard through PumaStartup, which carried the speech library into a process iOS keeps small. Captain: this chat, on the reviewer's finding.
- 2027-01-01, Revised after two crash reports of a simulator build (row R15): `PhoneSound` asked the engine for its input on the main thread at launch, the sound system gave no answer for about 9 s, and iOS ended the app. The engine now lives in a desk of its own (`EngineDesk`, an actor on its own serial queue), and `PhoneInput` (off, opening, on, failed: not allowed, no answer within 3 s, refused) says where the input stands; only `PhoneSound` moves it, and Puma says ready only while it is on. The keyboard's "getting ready" will follow from `opening`. `RecordedMicrophone`, the simulator's stand-in, is in a build for development only (`debug-only` lint). Captain: this chat, on the crash reports.
- 2027-01-01, Revised with the keyboard of the approved glass design (row R17): the keyboard's dictation is one `KeyboardDictation` (idle, getting ready, listening, writing, inserted, failed), which absorbs the ask, the heard ask, the last act, the inserted id, the start time and the ready end that stood beside it; the app's side is one `LinkState` (closed, ready, asking, done). "Getting ready" comes from a new answer, `AppAnswer.gettingReady`, which the app says while its input is `opening`; the listening answer carries the microphone's name. A tap that gets no answer takes its ask back (`cancel`) before Puma opens, so the opened app starts no dictation of it. The keyboard no longer shows the ready mark: the approved design shows the mark and the mic only, and iOS's orange dot and Puma's own page say the microphone is on. Captain: the owner's and the lead's rule on implicit state machines, and the approved mocks.
