# Conventions for Swift

`make lint` and `make lint-swift` check these. The name in the first column is the one a finding shows.

## What a folder may import

`arch-layer` wants a row here for every folder, and `arch-import` holds each file to it. Paths are in `packages/PumaKit/Sources/` unless they start with `apps/`.

| Folder | May import |
| --- | --- |
| `PumaCore/` | Foundation |
| `PumaAdapters/Speech/` | Foundation, PumaCore, CTinyASR, FluidAudio |
| `PumaAdapters/Sound/` | Foundation, PumaCore, AVFoundation, CoreAudio |
| `PumaAdapters/Writing/` | Foundation, PumaCore, FoundationModels |
| `PumaAdapters/Meaning/` | Foundation, PumaCore, NaturalLanguage |
| `PumaAdapters/Phone/` | Foundation, PumaCore, UIKit, AVFoundation |
| `PumaAdapters/Mac/` | Foundation, PumaCore, AppKit, AVFoundation, Carbon.HIToolbox, EventKit |
| `PumaLink/` | Foundation, PumaCore |
| `PumaMocks/` | Foundation, PumaCore |
| `PumaUI/Theme/` | SwiftUI, AppKit, UIKit |
| `PumaUI/Components/` | SwiftUI, Observation, Foundation, PumaCore, AppKit, UIKit |
| `PumaUI/Features/` | SwiftUI, Observation, Foundation, PumaCore |
| `PumaUI/App/Models/` | Observation, Foundation, PumaCore |
| `PumaUI/App/Models/Signposts.swift` | Observation, Foundation, PumaCore, os: the signposts the bench reads (`docs/bench.md`), in one file, so no model reaches for the system log by itself |
| `PumaUI/App/Shell/` | SwiftUI, Observation, Foundation, PumaCore, AppKit |
| `PumaStartup/` | Foundation, PumaCore, PumaUI, PumaAdapters, PumaLink |
| `PumaCheck/` | Foundation, PumaCore, AppKit, PumaUI, PumaAdapters, PumaMocks, PumaStartup |
| `apps/` | AppKit, SwiftUI, PumaUI, PumaStartup |
| `apps/ios/` | UIKit, SwiftUI, PumaUI, PumaStartup |
| `apps/ios/Tests/` | XCTest, Foundation |
| `apps/ios/Keyboard/` | UIKit, SwiftUI, PumaUI, PumaLink |

## Structure

| Rule | What it asks |
| --- | --- |
| `arch-pure-domain` | `PumaCore` starts no task or process and touches no file or queue |
| `arch-file-io` | Files are read and written in `PumaAdapters`, `PumaLink` and `PumaStartup` |
| `arch-adapter-test` | A test names every public adapter |
| `arch-import` | Also: no `@_exported import`, so no module hands its imports on |
| `arch-targets` | Both packages and `Info.plist` name the same macOS; `PumaKit` and `apps/ios/project.yml` the same iOS |
| `mac-only-api` | PumaKit builds for the iPhone too: outside the Mac's own folders (`PumaAdapters/Mac`, `PumaCheck`, `apps/macos`), what only macOS has (AppKit, `NSWindow`, `.onExitCommand` and the like) stands inside `#if os(macOS)`. The iOS build in CI finds the rest |
| `sim-no-mic` | Code built for the iPhone that asks for or opens the microphone (`requestRecordPermission`, `recordPermission`, `.inputNode`, `.playAndRecord`) also says `#if targetEnvironment(simulator)`: the simulator's microphone is the Mac's own, so a simulator build refuses it whatever the launch arguments |
| `debug-only` | A stand-in for tests that the app reaches only in a build for development (`RecordedMicrophone`) is declared and named only inside `#if DEBUG`, so a release build holds none. Tests are built for development |
| `mac-own-fence` | A Swift file in PumaKit's Mac-only folders (`PumaAdapters/Mac`, `PumaCheck`) stands whole inside `#if os(macOS)` … `#endif`, so the iPhone build leaves it out: a new walk file that forgets it breaks the iPhone build. `NoteFolder` is the one file there the iPhone shares |
| `arch-file-length` | A file has at most 300 lines |
| `arch-dead-type` | Every type is used |
| `ui-feature-isolation` | Pages do not name each other |
| `ui-component-isolation` | Components name no page and no model |

## Screens

A screen is a file in `PumaUI/Features`. It puts components together and calls models, and draws nothing. These rules go by names, so an alias, `X.init(...)` or `SwiftUI.X` does not hide anything. None can be waived.

| Rule | What it asks |
| --- | --- |
| `screen-view` | A file holds one view, named as the file and not private. It holds no other views: a container is a component. Only it builds a view, in its body, properties and functions. A part that draws goes to `Components`; a part of the page that needs a model is a file of its own |
| `screen-part` | No modifier, shape, style, layout, protocol or `typealias`, an `extension` only of a type in the same file, and no name in backticks. Also in `App/Shell` |
| `raw-shape` | No shape, path, `Canvas`, picture, gradient, material, `Font`, `CGFloat`, `EdgeInsets`, `GeometryReader` or `AttributedString` |
| `raw-motion` | No curve, `.animation`, `withAnimation(curve)` or `.transition`, not even a named one; what comes and goes does it through `arrives(_:)` from `Components` |
| `raw-control` | No `Toggle`, `Picker`, `Slider`, `Menu`, `Label`, `TabView`, `NavigationSplitView` or other system control, no `.help`, and no `.sheet`, `.fullScreenCover` or `.searchable`: those are `PageTabs`, `SplitPages`, `SheetLayer` and `pageSearch`. Menus may hold controls |
| `raw-scroll-view` | No `ScrollView`, `ScrollViewReader`, `List` or `Form`: a page that scrolls is a `PageScroll`, and `PageScroll(scrollsTo:)` brings a part to the middle |
| `raw-section-header` | No text takes a style of a title or a header (`.pageTitle`, `.sheetTitle`, `.noteTitle`, `.heading`, `.readingTitle`, `.brand`, `.caps`): it is a `Title` or a `SectionHeader`. Text with a style of the body stays |
| `raw-row-line` | No `Spacer`: a line with something at its end is a `SpreadRow`, a column with a foot a `SpreadColumn` |
| `screen-token` | From the theme only `Metrics` and `Space`; `Palette`, `Typeface`, `Opacity`, `Shadow` and `Motion` stay in `Components` |
| `screen-size` | A size, room or offset is `Metrics.x`, `Space.x`, a sum of them, or 0. `.padding()` without a size is the system's, so it is found too |

`raw-look` also finds effects, the styles of system controls, an opacity other than 0 or 1, `.environment` of a look and an `.overlay` of anything but a view. `raw-color` also finds the name `Color` and `.red`, `.primary` and the like. `raw-markdown` finds `**` in a string.

## Entry points

An entry point, a Swift file in `apps/ios` (the app, its keyboard and the walk's host app) or `apps/macos/Sources`, only hosts the shell. The walk's tests in `apps/ios/Tests` are no entry point.

| Rule | What it asks |
| --- | --- |
| `app-entry` | No view, modifier, shape or style of its own, and no look: no colour, font, frame, padding, offset, glass or material, in SwiftUI or UIKit (`backgroundColor`, `layer.cornerRadius`). No view is made there either: no text, picture, stack, shape or control of SwiftUI or UIKit, but the host app's one field. The look is in `PumaUI`; the keyboard's view is hosted by `KeyboardHost` in `App/Shell`, clear through `ClearHost` in `Components`. It cannot be waived |

## One place for each thing

`npm run copies` fails on 50 equal tokens anywhere in the Swift code. These find what it cannot.

| Rule | What it asks |
| --- | --- |
| `dup-chain` | The same four modifiers at three places in two files become one component |
| `raw-look` | A page gives nothing a font, colour, background or shape |
| `raw-button` | A button on a page takes `.filled`, `.capsule`, `.row` or `.words` |
| `raw-divider` | A line between groups is a `Hairline` |
| `raw-hover` | The pointer goes through `hoverHighlight` and `onPoint` |
| `raw-text-field` | Text is typed into a field from `Components` |
| `raw-more-menu` | What else can be done stands in a `MoreMenu` |
| `raw-copy` | Copying goes through `Clipboard` and `CopyButton` |
| `raw-markdown` | Markdown is read in `MarkdownText` |
| `raw-shimmer` | Endless motion goes through `EndlessView`, which respects Reduce Motion |
| `raw-timer` | Repeated work goes through `every` and `later`, which can be cancelled |
| `glass-place` | Glass is drawn in one place: `Surface.glass`, through `.surface(.glass(tint))` or `.surface(.glass(tint), in: shape)`, which shows a solid ground with Reduce Transparency on. No `glassEffect` elsewhere, and no material that stands in for glass. It cannot be waived |
| `raw-alert` | Puma tells the person something in one way: `toasts.show(Toast(...))`, drawn by `ToastStack`. No `Notices`, `DoneNote`, `.alert`, `.confirmationDialog`, `NSAlert` or notification of the system, in any module |

## Values come from the theme

| Rule | What it asks |
| --- | --- |
| `fixed-size`, `radius-token` | Sizes and corners are in `Metrics` |
| `spacing-token` | Room between things is in `Space` |
| `edge-token` | An icon keeps `Space.edge` from the border of the shape it sits in, so a glyph padded inside the shape it is given gets no less. `make walk` measures every icon against its shape, and names the picture and the gap |
| `edge-icon` | Every glyph is measured: an `Image(systemName:)` carries `.edgeIcon(...)`, and a `systemImage:` sits on a `.filled` button, whose style marks it, so `make walk` measures its room in the shape it sits in. A mark that is no control, as on a face, waives it with the reason |
| `font-token` | Type is in `Typeface` |
| `raw-color` | Colours are in `Palette`, for light and dark |
| `opacity-token`, `effect-token`, `motion-token` | So are opacities, shadows and durations, in `Tokens.swift` |
| `no-italic`, `copy-style` | No italics, and `…` instead of three dots |

## State, lists and tasks

| Rule | What it asks |
| --- | --- |
| `state-init-call` | `@State` does not make a model: its initializer runs at every update of the parent |
| `inline-binding` | `Binding(get:set:)` is in `Components` only |
| `unwrapped-binding` | `Binding($optional)` stops the app when the value goes away while its view still shows: pass the value, and a closure that reports a change. It cannot be waived |
| `global-defaults` | A store is handed in; only `PumaStartup` and `PumaCheck` know `UserDefaults.standard` |
| `foreach-indices`, `foreach-self-id` | Rows have an identity that survives a move |
| `geometry-reader`, `geometry-scroll` | Measure with `onGeometryChange`, and only record in it |
| `no-onappear-task` | Work that belongs to a view starts in `.task` |
| `detached-task` | An adapter keeps the tasks it starts |
| `strong-self-in-long-task` | A loop in a class captures `[weak self]` |
| `observer-without-cancel` | An observer is kept, so it can be removed |
| `stream-buffer` | An `AsyncStream` says how much it buffers |
| `unchecked-sendable-doc` | `@unchecked Sendable` names the queue or lock that guards it |

## No implicit state machines

A flow is one enum, with its data in its cases and one place that moves it. Bools and optionals that can say two things at once are not: `isBusy` with `trouble: String?`, or `hasChosenWriter` with `writer: Writer?`. No state is guessed from a timer or from which view shows.

| Rule | What it asks |
| --- | --- |
| `state-bools` | In each type in `PumaUI/App/Models`, and each `@Observable` class in `PumaUI`: no two stored `var`s of type `Bool`, written or inferred from `true`, `false` or `Bool(…)`; and no stored `Bool` that a function sets together with a stored optional. A computed `Bool`, a `let` and a `static` are let through, as is an optional `Task`, the handle that cancels work. So is a setting of `Preferences`, the one owner of the person's choices, at the top of `App/Models/Preferences.swift`: a stored value whose `didSet` is one call and nothing else, handing the value to `store.set` on its `UserDefaults`, or to a function of `Preferences` whose one statement hands one of its parameters to `store.set`, the value standing in that parameter's place. A setting is the person's own choice, read back at the next start, and describes no step of a flow. A flow kept in the store, in any other model, is still a flow |

A machine is one enum in its model, with a `Move` for what can happen and one `after(_:)` that says where each move takes it, nil when the move is refused; the model moves it in one private `move(_:)`, and views read computed properties. `TalkModel.Question`, `ShortcutsModel.Field`, `NotetakerModel.Ending`, `IslandModel.Pointer` and `MeetingModel.Screen` (the note on screen and its look) are the examples, each with a test for every move it allows and every move it refuses. `Preferences.Summarizer` has one move, a choice, which always lands: the one it refuses, back to not chosen, does not exist, and a test shows no choice leads there.

`DEBT` in `tools/native/lint-state.mjs` named the machines older than the rule; it is empty now and only shrinks: an entry that matches nothing is found too. New code gets no entry, and no waiver in the code covers this rule.

## Tests

A slow Mac must not turn a test red, nor a fast one hide a fault.

| Rule | What it asks |
| --- | --- |
| `test-fixed-wait` | A test drives time: what waits takes a `Time` from `PumaCore` as a parameter, `.system` by default, and the test passes a `DrivenTime` from `PumaMocks`, which moves on by each pause or holds still, then awaits the task that waits. It never waits a fixed time to show that something has not happened. To wait for something that will happen it uses `settle` from `PumaMocks`, whose limit is only to fail by. No `Task.sleep`, `Thread.sleep` or `usleep` in `packages/PumaKit/Tests` |
| `test-no-mic` | A test never opens the real microphone nor asks for it, on the Mac or in a simulator: macOS would ask the person at the Mac, or refuse without a word over ssh. It feeds sound (`PlayedSound`) or a list of inputs (`MicrophoneChoice.pickable`) instead. No `.inputNode`, `requestRecordPermission`, `requestAccess(for: .audio)`, `AVCaptureDevice.requestAccess`, `.playAndRecord`, `setCategory(.record)`, `AVAudioRecorder`, `AVCaptureDeviceInput`, no `Microphone(…)`, no `askForMicrophone()` or `askEarly(…)`, and no source of the room at all (`.source(for: .room`), but for `#expect(… .source(for: .room …) is Kind)`, which builds one and never starts it, and for the room's source of a `PhoneSound` the test handed a desk: the name's nearest declaration (any `let`, `var` or later name of their list, tuple, `case` pattern, parameter or closure name, backticks or not) is a plain `let` still in scope, built as `PhoneSound(…, desk: { … })` (that label, a closure written there) or by a function of the file that builds only such and that nothing else in the file is named after, so its input is the test's own desk; anything else stays found. No `EngineDesk`, the real desk, but for `#expect(await EngineDesk(onChange: {}).isOffTheMainThread())`, which keeps none, in `packages/PumaKit/Tests` or `apps/*/Tests`. No waiver covers it |
| `test-own-window` | A test shows the person at the Mac no window. It makes a plain one only through `Unseen.window` in `PumaUI/Components/Windows.swift`, and the app's own (`AppShell`, `IslandWindow`, `PageWindow`, `FloatingPanel`) only with `isUnseen: true` written out, which hands them to `Unseen.hide`. So no `NSWindow(`, `NSPanel(` or `.init(` of either in `packages/PumaKit/Tests` or `apps/*/Tests`. An unseen window has alpha 0, takes no click, stays out of Mission Control, the window cycle and the Window menu, and a plain one stands off every screen; and a process that makes one is never a regular app (`Unseen.leaveTheDock`, which the walk calls too). `UnseenTests` reads every window the tests show. No waiver covers it |
| `test-shared-board` | A test, and the walk in `PumaCheck`, copy onto a pasteboard of their own: `NSPasteboard.withUniqueName()`, or a name made new for the run. A board of a fixed name is shared by every run on the Mac, so one run's copy changes another's, and the general board is the person's own |
| `walk-launch` | The phone's walk and its bench start Puma in one place, `PhoneWalk.puma(hearing:lostAfter:firstStart:)` in `apps/ios/Tests/PhoneWalk.swift`: no `launchArguments`, no `launchEnvironment` and no `XCUIApplication` of Puma's bundle (`PhoneWalk.app` or its name written out) anywhere else there, so no case starts Puma without the first start finished, under the key `WelcomeModel` reads |

The few waits that stay are named in `WAITS` in `tools/native/lint-tests.mjs`, each with why: a bench, AppKit laying out windows, and the tests older than the rule, to be driven when they are next touched. An entry that matches no wait any more is found too. No waiver in the code covers this rule.

## Waiving a rule

Say why, on the line itself or the one above. It covers the rule it names on those two lines:

```swift
// lint:allow foreach-self-id each speaker is there once
```

The rules of the design cannot be waived: `app-entry`, `raw-look`, `raw-button`, `raw-divider`, `raw-hover`, `raw-color`, `raw-copy`, `raw-text-field`, `raw-more-menu`, `raw-markdown`, `raw-shimmer`, `raw-alert`, `glass-place`, `unwrapped-binding` and the rules of screens. On a screen the values cannot be waived either: `fixed-size`, `font-token`, `spacing-token`, `edge-token`, `radius-token`, `opacity-token`, `effect-token`, `motion-token`, `geometry-reader` and `no-italic`. `unwaivable` reports an attempt. Make a general component instead.

## The compiler

`make lint-swift` turns every warning into an error, and refuses a function or an expression that takes more than 300 ms to type-check.
