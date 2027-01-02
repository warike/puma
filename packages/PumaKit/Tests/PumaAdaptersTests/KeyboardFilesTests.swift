import Foundation
@testable import PumaAdapters
import PumaLink
import PumaCore
import Testing

/// ADR 0005 §3: two files, one writer each; each side reads what the other wrote.
@MainActor @Suite struct KeyboardFilesTests {
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "puma-files-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func eachSideReadsWhatTheOtherWrote() throws {
        let place = try folder(), id = UUID()
        var opened = 0
        let keyboard = FileAppLink(folder: place) { opened += 1 }, app = FileKeyboardLine(folder: place)
        #expect(app.lastAsk == nil)
        #expect(keyboard.line == nil)
        keyboard.ask(KeyboardAsk(id: id, act: .start, isShowing: true, beat: Date()))
        #expect(app.lastAsk?.id == id)
        #expect(app.lastAsk?.act == .start)
        app.answer(.listening(id: id, levels: [0.5], words: "Move the"))
        #expect(keyboard.line?.answer == .listening(id: id, levels: [0.5], words: "Move the"))
        keyboard.open()
        #expect(opened == 1)
    }

    /// The answers the keyboard's dictation follows go across whole: getting ready, and the microphone heard with.
    @Test func gettingReadyAndTheMicrophoneGoAcross() throws {
        let place = try folder(), id = UUID()
        let keyboard = FileAppLink(folder: place) {}, app = FileKeyboardLine(folder: place)
        app.answer(.gettingReady)
        #expect(keyboard.line?.answer == .gettingReady)
        app.answer(.listening(id: id, levels: [0.5], words: "Move the", microphone: "ACME Microphone"))
        #expect(keyboard.line?.answer == .listening(id: id, levels: [0.5], words: "Move the", microphone: "ACME Microphone"))
    }

    @Test func eachFileHasOneWriter() throws {
        let place = try folder()
        let keyboard = FileAppLink(folder: place) {}, app = FileKeyboardLine(folder: place)
        keyboard.ask(KeyboardAsk(id: UUID(), act: .start, isShowing: true, beat: Date()))
        app.answer(.ready(until: .at(Date().addingTimeInterval(60))))
        let files = try FileManager.default.contentsOfDirectory(atPath: place.path).sorted()
        #expect(files == ["app.json", "keyboard.json"])
    }
}
