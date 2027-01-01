import AppKit
import AVFoundation
import Foundation
@testable import PumaAdapters
import PumaCore
import Testing

@MainActor @Suite struct NoteFolderTests {
    private let folder = FileManager.default.temporaryDirectory.appendingPathComponent("puma-\(UUID().uuidString)")

    @Test func aNoteComesBackAsItWasSaved() throws {
        let store = NoteFolder(folder)
        defer { try? FileManager.default.removeItem(at: folder) }
        var note = Note(kind: .notetaker, date: Date(timeIntervalSinceReferenceDate: 1_000))
        note.write([Turn(who: "You", sentences: ["Hi."])])
        store.save(note)
        store.save(Note(kind: .dictation, date: Date(timeIntervalSinceReferenceDate: 2_000)))
        #expect(store.all().map(\.kind) == [.dictation, .notetaker])
        #expect(store.all().last == note)
        store.delete(note.id, toTrash: false)
        store.delete(note.id, toTrash: false)
        #expect(store.all().count == 1)
    }

    @Test func onlyTheOwnerCanOpenTheFolder() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o755])
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(NoteFolder(folder).all().isEmpty)
        #expect(try FileManager.default.attributesOfItem(atPath: folder.path)[.posixPermissions] as? Int == 0o700)
    }

    @Test func aFileThatIsNoNoteIsLeftAlone() throws {
        let store = NoteFolder(folder), other = folder.appendingPathComponent("other.json")
        defer { try? FileManager.default.removeItem(at: folder) }
        try Data("{}".utf8).write(to: other)
        #expect(store.all().isEmpty)
        #expect(FileManager.default.fileExists(atPath: other.path))
    }
}

@MainActor @Suite struct CursorTyperTests {
    @Test func withoutPermissionTheTextStaysOnTheClipboard() {
        let board = NSPasteboard(name: .init("puma-test-\(UUID().uuidString)"))
        defer { board.releaseGlobally() }
        #expect(CursorTyper(board: board, canType: { false }).type("Hello there") == false)
        #expect(board.string(forType: .string) == "Hello there")
    }
}

@Suite struct ClaudeTests {
    @Test func theAnswerGrowsAndEnds() throws {
        var answer = ClaudeAnswer()
        #expect(try answer.read(#"{"type":"stream_event","event":{"delta":{"text":"Hel"}}}"#) == nil)
        #expect(try answer.read("not json") == nil)
        #expect(answer.text == "Hel")
        #expect(try answer.read(#"{"type":"result","result":"Hello"}"#) == "Hello")
    }

    @Test func aClaudeThatIsSignedOutSaysSo() {
        var answer = ClaudeAnswer()
        #expect(throws: WritingError.self) { try answer.read(#"{"type":"result","is_error":true,"result":"Please run /login"}"#) }
    }
}

/// What needs the Mac's hardware or a permission is made and asked, not played.
@MainActor @Suite struct MacTests {
    private let store = UserDefaults(suiteName: "tech.warike.puma.tests") ?? .standard

    @Test func eachSideHasItsSource() {
        let sound = MacSound()
        #expect(sound.source(for: .room, microphone: nil) is Microphone)
        #expect(sound.source(for: .call, microphone: nil) is SystemSound)
    }

    @Test func theAppItselfIsNoOtherApp() { #expect(!AppSounds().apps().contains { $0.pid == getpid() }) }

    @Test func changesBeginWithTheAppsOfNow() async {
        var changes = AppSounds().changes().makeAsyncIterator()
        let first = await changes.next()
        #expect(first?.contains { $0.pid == getpid() } == false)
    }

    @Test func theMicrophonesAreToldAtOnce() async {
        let sound = MacSound()
        var changes = sound.changes().makeAsyncIterator()
        #expect(await changes.next()?.all == sound.microphones)
    }

    /// Opening the microphone, not started, is enough for macOS to make its aggregate; it shows among the devices a moment
    /// later. On a build machine (CI set) that made none in time it is skipped with that reason; on a person's Mac with a
    /// microphone a missing aggregate fails, so a renamed one is noticed. The rule itself is checked without any device in
    /// `PickableMicrophoneTests`.
    @Test(.enabled(if: OwnAggregate.hasMicrophone && (OwnAggregate.id != nil || !OwnAggregate.isBuildMachine),
                   "macOS made no aggregate of its own for this test"))
    func theDeviceMacOSMakesForThisAppIsNoMicrophone() throws {
        _ = try #require(OwnAggregate.id, "macOS listed no aggregate of its own for this test")
        #expect(!MacSound().microphones.contains { $0.id.hasPrefix(OwnAggregate.prefix) })
    }

    @Test func aCalendarNobodyAllowedGivesNoMeetings() {
        let calendars = MacCalendars(access: SystemAccess(store: store))
        var readings = 0
        calendars.refresh()
        calendars.start { _ in readings += 1 }
        #expect(readings <= 1)
    }

    @Test func withoutFnTheKeyIsOptD() { #expect(MacShortcuts().names.dictate == "Opt+D") }

    @Test func aFolderWithoutModelsIsAnError() async {
        let nowhere = URL(fileURLWithPath: "/nowhere")
        await #expect(throws: (any Error).self) { try await SpeechEngine(models: nowhere).load(last: "en") }
        await #expect(throws: (any Error).self) { try await VoiceSorting(models: nowhere).stretches(in: [0]) }
    }

    /// The library's 32 windows at once put about 440 MB more on the peak of a call, for the same stretches.
    @Test func voicesAreToldApartAFewWindowsAtATime() { #expect(VoiceSorting.config.segmentation.batchSize == 4) }

    @Test func soundOfAnyRateComesOutAtTheAppsOwn() throws {
        let tone = (0..<44_100).map { Float(sin(Double($0) * 0.06)) * 0.4 }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("puma-\(UUID().uuidString).wav")
        defer { try? FileManager.default.removeItem(at: file) }
        try Self.write(tone, to: file)
        let sound = try SoundFile.read(file)
        #expect(abs(sound.count - Sound.rate) < 40)
        #expect(Sound.loudness(sound) > 0.2)
    }

    private static func write(_ tone: [Float], to file: URL) throws {
        var data = Data()
        func add(_ value: some FixedWidthInteger) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        let bytes = UInt32(tone.count * 2)
        data += Data("RIFF".utf8); add(36 + bytes); data += Data("WAVEfmt ".utf8)
        add(UInt32(16)); add(UInt16(1)); add(UInt16(1)); add(UInt32(44_100)); add(UInt32(88_200)); add(UInt16(2)); add(UInt16(16))
        data += Data("data".utf8); add(bytes)
        Sound.samples(tone).forEach { add($0) }
        try data.write(to: file)
    }
}

/// The aggregate macOS makes for this test process once its microphone is opened, not started; nil when none showed in 5 s.
private enum OwnAggregate {
    nonisolated(unsafe) static let engine = AVAudioEngine()
    static let prefix = "CADefaultDeviceAggregate-\(getpid())-"
    static let hasMicrophone = AudioObjectID.usedMicrophone != nil
    static let isBuildMachine = ProcessInfo.processInfo.environment["CI"] != nil

    static let id: String? = {
        guard hasMicrophone else { return nil }
        _ = engine.inputNode.outputFormat(forBus: 0)
        for _ in 0..<50 {
            let found = AVCaptureDevice.DiscoverySession(deviceTypes: [.microphone, .external], mediaType: .audio, position: .unspecified)
                .devices.first { $0.uniqueID.hasPrefix(prefix) }
            if let found { return found.uniqueID }
            Thread.sleep(forTimeInterval: 0.1)
        }
        return nil
    }()
}
