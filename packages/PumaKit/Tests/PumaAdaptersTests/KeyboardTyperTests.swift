import Foundation
@testable import PumaAdapters
import PumaLink
import PumaCore
import PumaMocks
import Testing

/// ADR 0005 §4: true only when the asking keyboard shows; otherwise, or without its acknowledgement, the text is on the clipboard.
@MainActor @Suite struct KeyboardTyperTests {
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "puma-keyboard-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func aShowingKeyboardGetsTheText() throws {
        let place = try folder(), link = FileKeyboardLine(folder: place), id = UUID()
        var copied: [String] = []
        link.finishing = id
        try link.write(KeyboardAsk(id: id, act: .finish, isShowing: true, beat: Date()))
        let typer = KeyboardTyper(line: link) { copied.append($0) }
        #expect(typer.type("Move the design review."))
        #expect(link.readAnswer()?.answer == .text(id: id, "Move the design review."))
        #expect(copied.isEmpty)
    }

    @Test func anotherKeyboardsAskGetsNothing() throws {
        let place = try folder(), link = FileKeyboardLine(folder: place)
        var copied: [String] = []
        link.finishing = UUID()
        try link.write(KeyboardAsk(id: UUID(), act: .start, isShowing: true, beat: Date()))
        let typer = KeyboardTyper(line: link) { copied.append($0) }
        #expect(!typer.type("Move the design review."))
        #expect(copied == ["Move the design review."])
        #expect(link.readAnswer() == nil)
    }

    @Test func noKeyboardMeansTheClipboard() throws {
        let place = try folder(), link = FileKeyboardLine(folder: place)
        var copied: [String] = []
        try link.write(KeyboardAsk(id: UUID(), act: .finish, isShowing: false, beat: Date()))
        let typer = KeyboardTyper(line: link) { copied.append($0) }
        #expect(!typer.type("Move the design review."))
        #expect(copied == ["Move the design review."])
        #expect(typer.copiedWords == "Copied. Paste to add it")
    }

    @Test func noAcknowledgementMeansTheClipboardToo() async throws {
        let place = try folder(), link = FileKeyboardLine(folder: place), id = UUID(), time = DrivenTime()
        var copied: [String] = []
        link.finishing = id
        try link.write(KeyboardAsk(id: id, act: .finish, isShowing: true, beat: Date()))
        let typer = KeyboardTyper(line: link, time: time.time) { copied.append($0) }
        #expect(typer.type("Move the design review."))
        #expect(copied.isEmpty)
        await typer.waiting?.value
        #expect(copied == ["Move the design review."])
        #expect(time.seconds == Link.insertPatience)
    }

    @Test func anAcknowledgedTextIsNotCopied() async throws {
        let place = try folder(), link = FileKeyboardLine(folder: place), id = UUID(), time = DrivenTime()
        var copied: [String] = []
        link.finishing = id
        try link.write(KeyboardAsk(id: id, act: .finish, isShowing: true, beat: Date()))
        let typer = KeyboardTyper(line: link, time: time.time) { copied.append($0) }
        #expect(typer.type("Move the design review."))
        try link.write(KeyboardAsk(id: id, act: .finish, isShowing: true, beat: Date(), inserted: id))
        await typer.waiting?.value
        #expect(copied.isEmpty)
        #expect(time.seconds == Link.insertPatience)
    }
}
