import Foundation
import PumaCore
import PumaMocks
@testable import PumaUI
import Testing

/// ADR 0005 from end to end: the keyboard's own model asks, and the app's `PhoneApp` answers through its bridge, on one
/// line that hands each side's words to the other at once, as the shared folder and its bell do.
@MainActor @Suite struct KeyboardToAppTests {
    /// A tap on the keyboard's mic, while Puma is made ready, starts one dictation, which one speech reader hears: however
    /// often each side beats, and when Puma is brought to the front by the keyboard's link meanwhile.
    @Test func aStartFromTheKeyboardStartsOneDictationAndOneReader() async throws {
        let speech = CountedSpeech()
        let bench = await Bench(speech: speech)
        let wire = Wire(), phone = PhoneApp(app: bench.app, line: wire), keyboard = KeyboardModel(link: wire)
        phone.makeReady()
        guard case .idle(readyUntil: .some) = keyboard.dictation else { Issue.record("not ready: \(keyboard.dictation)"); return }
        keyboard.tapMic()
        #expect(keyboard.dictation.isListening)
        for _ in 0..<3 {
            keyboard.beat()
            phone.wake()
        }
        await phone.opened(try #require(URL(string: PhoneApp.keyboardsLink)))
        #expect(bench.app.recorder.mode == .dictating)
        #expect(speech.readers == 1)
        #expect(wire.starts == 1)
        bench.sounds.sources[.room]?.play()
        keyboard.finish()
        #expect(await bench.settle { bench.typer.typed.count == 1 })
        keyboard.beat()
        phone.wake()
        #expect(speech.readers == 1)
        #expect(bench.typer.typed.count == 1)
        #expect(bench.app.recorder.mode == .idle)
    }
}

/// The keyboard's file and the app's, joined: what one side writes reaches the other at once, as the bell rings.
@MainActor private final class Wire: AppLink, KeyboardLine {
    private(set) var line: AppLine?
    private(set) var lastAsk: KeyboardAsk?
    private(set) var lastAnswer: AppAnswer?
    var finishing: UUID?
    /// Dictations the app said it listens to, each once, whichever ask it was.
    var starts: Int { Set(heard).count }
    private var heard: [UUID] = []
    private var onLine: (@MainActor (AppLine) -> Void)?
    private var onAsk: (@MainActor (KeyboardAsk) -> Void)?

    func listen(_ onLine: @escaping @MainActor (AppLine) -> Void) { self.onLine = onLine }
    func listen(_ onAsk: @escaping @MainActor (KeyboardAsk) -> Void) { self.onAsk = onAsk }
    func open() {}
    func stopListening() { onLine = nil }

    func ask(_ ask: KeyboardAsk) {
        lastAsk = ask
        onAsk?(ask)
    }

    func answer(_ answer: AppAnswer) {
        lastAnswer = answer
        if case .listening(let id, _, _, _) = answer { heard.append(id) }
        let line = AppLine(answer: answer, beat: Date())
        self.line = line
        onLine?(line)
    }
}

/// The scripted speech, counting the readers it hands out. `lock` guards the count.
private final class CountedSpeech: SpeechService, @unchecked Sendable {
    private let said = ScriptedSpeech("Move the design review to Thursday at three.")
    private let lock = NSLock()
    private var count = 0

    var readers: Int { lock.withLock { count } }

    func load(last: String) async throws { try await said.load(last: last) }

    func reader(for listening: Listening, ear: (any VoiceEar)?, onWords: @escaping @MainActor ([Word]) -> Void) -> any SpeechReader {
        lock.withLock { count += 1 }
        return said.reader(for: listening, ear: ear, onWords: onWords)
    }
}
