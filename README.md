# Puma

A Mac app that writes down what you say and what is said in your calls. It is a small pill at the side of your screen, on top of every app. Drag it where you want it, or choose the notch in Settings.

- **Dictate.** Hold `fn`, speak, let go. The text is pasted where your cursor is.
- **Take notes in calls.** Puma notices a call, offers to write it down, and shows You and Them live.
- **Know who spoke.** Voices are told apart after the call. You give them names, with the guests in your calendar as suggestions.
- **Get a summary.** Written by Claude, by ChatGPT through Codex on this Mac, or by the Mac itself, once you choose one. Nobody reads your notes before that.

| | |
| --- | --- |
| ![Three buttons at the side of the screen: Dictate, Start Notetaker, Notes](docs/pictures/pill.png) | ![A pill with sound bars, and the words: press fn to finish and paste](docs/pictures/dictating.png) |
| ![A card that offers to write down the call that began](docs/pictures/call.png) | ![The same buttons in a black shape that hangs from the notch](docs/pictures/notch.png) |
| ![A transcript with the name of each speaker](docs/pictures/transcript.png) | ![A summary with next steps, and an answer to a question](docs/pictures/summary.png) |
| ![The list of notes, with the next meeting above it](docs/pictures/notetaker.png) | ![The home page in the dark theme](docs/pictures/home.png) |

Speech becomes text with [TinyASR](https://huggingface.co/TelegramMessenger/TinyASR), by Telegram. It reads English, Spanish, Italian, Portuguese, Dutch, Swedish, Norwegian, Danish, Icelandic and Afrikaans.

## What leaves your Mac

Sound becomes text on the Mac itself. The sound is never saved and never sent. Notes are files in `~/Library/Application Support/Puma/notes`.

One thing can send your words out: connecting Claude or ChatGPT for summaries and answers. From then on every meeting goes to Anthropic through the Claude Code on this Mac, or to OpenAI through Codex, when it ends: its words, title, guests and what you typed. A question about all your meetings sends their summaries. Puma signs in only through those command lines and keeps no key. Choose This Mac or Off, or disconnect, and Puma sends nothing.

Names you give to speakers are remembered in Puma's preferences, to suggest them next time. A deleted note goes to the Trash.

## Build it

You need macOS 26 on Apple silicon, Xcode 26, and [Rust](https://rustup.rs). The first build fetches and compiles the speech library, and fetches its models.

```sh
make run
```

macOS asks for the microphone, for the sound of other apps, and for Accessibility. That last one lets Puma paste for you and see the keyboard: it looks only for `fn`, alone or with another key, and keeps nothing ([FnKey.swift](packages/PumaKit/Sources/PumaAdapters/Mac/FnKey.swift)).

## Work on it

`make help` lists the commands and `make check` runs what CI runs. The linters also need Node 24. Start with [the folders](docs/folder-structure.md) and [the rules for Swift](docs/native-conventions.md). `make bench` measures the app: [how](docs/bench.md).

## Licence

[WTFPL](LICENSE): do what the fuck you want to. The work of others that Puma is built on keeps its own licences, in [NOTICE.md](NOTICE.md).
