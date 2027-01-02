# Folder structure

Folders at the top say what role a thing has.

| Folder | What is in it |
| --- | --- |
| `apps/macos/` | The app: its entry point, `Info.plist` and fonts. No logic |
| `apps/ios/` | The iPhone and iPad app, its Puma keyboard, and the walk that runs them: `project.yml` for xcodegen. No logic |
| `packages/PumaKit/` | All of the Swift code, in modules |
| `tools/native/` | Building, the walk through the real app, the bench that measures it, and the linters for Swift |
| `tools/privacy-lint/` | The check that nothing private is in this public repository |
| `docs/` | The rules, what the app does in `docs/features/`, and the README's pictures, made by `make pictures` |
| `vendor/`, `packages/PumaKit/Vendor/`, `build/` | Fetched or made by the tools, never committed |

## Modules of PumaKit

Arrows point to what a module knows.

```text
apps/macos ──> PumaStartup ──> PumaAdapters ──> PumaCore
     │              │                              ^
     └──────────────┴────────> PumaUI ─────────────┘
```

| Module | What is in it |
| --- | --- |
| `PumaCore` | The words, notes, calls and languages, their rules, and the ports: what the app needs from outside |
| `PumaAdapters` | The ports made real: sound, speech, voices, writers, meaning, disk, calendars, keys |
| `PumaUI/Theme` | Colours, sizes, type, motion and the tints of glass |
| `PumaUI/Components` | Every control and surface. The only place that gives something a look |
| `PumaUI/App` | The models that hold the state, the signposts the bench reads, and the shell that opens the windows and hosts the phone's keyboard |
| `PumaUI/Features` | One folder for each page: it puts components together and calls the models. One view a file, and it draws nothing |
| `PumaLink` | The two files the iPhone app and its keyboard share, and the folder they are in. The keyboard links only this, `PumaUI` and `PumaCore`, no speech or sound (ADR 0005) |
| `PumaStartup` | Puts adapters into models. The one place that knows both |
| `PumaMocks` | Ports for tests, `DrivenTime`, the time a test drives, and `settle`, the one way a test waits for something to happen |
| `PumaCheck` | A tool for developers that runs the real app unseen. Never in the app |

## Where does it go?

- A rule that needs no Mac to test: `PumaCore`.
- Something that asks macOS, a file or a process: a port in `PumaCore/Ports`, its adapter in `PumaAdapters`, its stand-in in `PumaMocks`.
- State that outlives a view: a model in `PumaUI/App/Models`.
- A look, or anything that two pages show: `PumaUI/Components`.
