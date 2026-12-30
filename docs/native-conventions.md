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
| `PumaAdapters/Mac/` | Foundation, PumaCore, AppKit, AVFoundation, Carbon.HIToolbox, EventKit |
| `PumaMocks/` | Foundation, PumaCore |
| `PumaUI/Theme/` | SwiftUI, AppKit |
| `PumaUI/Components/` | SwiftUI, Observation, Foundation, PumaCore, AppKit |
| `PumaUI/Features/` | SwiftUI, Observation, Foundation, PumaCore |
| `PumaUI/App/Models/` | Observation, Foundation, PumaCore |
| `PumaUI/App/Shell/` | SwiftUI, Observation, Foundation, PumaCore, AppKit |
| `PumaStartup/` | Foundation, PumaCore, PumaUI, PumaAdapters |
| `PumaCheck/` | Foundation, PumaCore, AppKit, PumaUI, PumaAdapters, PumaMocks, PumaStartup |
| `apps/` | AppKit, SwiftUI, PumaUI, PumaStartup |

## Structure

| Rule | What it asks |
| --- | --- |
| `arch-pure-domain` | `PumaCore` starts no task or process and touches no file or queue |
| `arch-file-io` | Files are read and written in `PumaAdapters` and `PumaStartup` |
| `arch-adapter-test` | A test names every public adapter |
| `arch-targets` | Both packages and `Info.plist` name the same macOS |
| `arch-file-length` | A file has at most 300 lines |
| `arch-dead-type` | Every type is used |
| `ui-feature-isolation` | Pages do not name each other |
| `ui-component-isolation` | Components name no page and no model |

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
| `raw-more-menu` | What else can be done stands in a `MoreMenu`, or in `IslandChoice.more` |
| `raw-copy` | Copying goes through `Clipboard` and `CopyButton` |
| `raw-markdown` | Markdown is read in `MarkdownText` |
| `raw-shimmer` | Endless motion goes through `EndlessView`, which respects Reduce Motion |
| `raw-timer` | Repeated work goes through `every` and `later`, which can be cancelled |

## Values come from the theme

| Rule | What it asks |
| --- | --- |
| `fixed-size`, `radius-token` | Sizes and corners are in `Metrics` |
| `spacing-token` | Room between things is in `Space` |
| `font-token` | Type is in `Typeface` |
| `raw-color` | Colours are in `Palette`, for light and dark |
| `opacity-token`, `effect-token`, `motion-token` | So are opacities, shadows and durations, in `Tokens.swift` |
| `no-italic`, `copy-style` | No italics, and `…` instead of three dots |

## State, lists and tasks

| Rule | What it asks |
| --- | --- |
| `state-init-call` | `@State` does not make a model: its initializer runs at every update of the parent |
| `inline-binding` | `Binding(get:set:)` is in `Components` only |
| `global-defaults` | A store is handed in; only `PumaStartup` and `PumaCheck` know `UserDefaults.standard` |
| `foreach-indices`, `foreach-self-id` | Rows have an identity that survives a move |
| `geometry-reader`, `geometry-scroll` | Measure with `onGeometryChange`, and only record in it |
| `no-onappear-task` | Work that belongs to a view starts in `.task` |
| `detached-task` | An adapter keeps the tasks it starts |
| `strong-self-in-long-task` | A loop in a class captures `[weak self]` |
| `observer-without-cancel` | An observer is kept, so it can be removed |
| `stream-buffer` | An `AsyncStream` says how much it buffers |
| `unchecked-sendable-doc` | `@unchecked Sendable` names the queue or lock that guards it |

## Waiving a rule

Say why, on the line itself or the one above. It covers the rule it names on those two lines:

```swift
// lint:allow foreach-self-id each speaker is there once
```

The rules of the design cannot be waived: `raw-look`, `raw-button`, `raw-divider`, `raw-hover`, `raw-color` and `raw-copy`. `unwaivable` reports an attempt. Make a general component instead.

## The compiler

`make lint-swift` turns every warning into an error, and refuses a function or an expression that takes more than 150 ms to type-check.
