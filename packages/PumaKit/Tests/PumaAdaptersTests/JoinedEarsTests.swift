#if os(macOS)
import Foundation
import PumaAdapters
import PumaCore
import Testing

/// The voice models as `tools/native/vendor.sh` fetches them. Where they are not, as in CI, the test is left out.
private let voices: URL? = {
    let vendor = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "../../../../vendor").standardized
    let all = (try? FileManager.default.contentsOfDirectory(at: vendor, includingPropertiesForKeys: nil)) ?? []
    return all.first { $0.lastPathComponent.hasPrefix("voices-") }
}()

/// Two parts of one meeting, each heard by a real ear, joined as after Resume.
@Suite struct JoinedEarsTests {
    @Test(.enabled(if: voices != nil)) func twoRealEarsAreJoinedWhereEachPartBegan() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "puma-ears-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: folder.appending(path: "speaker-diarization"), withDestinationURL: try #require(voices))
        let first = try spoken("Samantha", "The new shelves arrive on Tuesday, so we can move the printer to the corner room.", folder)
        let second = try spoken("Daniel", "That works for me. I will clear the desk by the window before the shelves arrive.", folder)

        let sorting = VoiceSorting(models: folder), one = sorting.ear(), two = sorting.ear()
        let partOne = first + [Int16](repeating: 0, count: Sound.rate / 2) + second, later = 100.0
        // A piece at a time, as while it records.
        for piece in stride(from: 0, to: partOne.count, by: Sound.rate / 10) { one.hear(Array(partOne[piece..<min(piece + Sound.rate / 10, partOne.count)])) }
        two.hear(first)
        let stretches = try await sorting.stretches(heard: [HeardVoices(ear: one, at: 0), HeardVoices(ear: two, at: later)])

        let inOne = stretches.filter { $0.start < later }, inTwo = stretches.filter { $0.start >= later }
        #expect(inOne.allSatisfy { $0.end <= Sound.seconds(partOne.count) + 1 })
        #expect(!inTwo.isEmpty && inTwo.allSatisfy { $0.end <= later + Sound.seconds(first.count) + 1 })
        #expect(Set(inOne.map(\.id)).count == 2, "two voices in the first part")
        // The voice that spoke first in the first part is the same speaker in the second.
        let firstVoice = inOne.first { $0.start < Sound.seconds(first.count) }?.id
        #expect(Set(inTwo.map(\.id)) == Set([firstVoice].compactMap { $0 }))
    }

    /// What a voice of macOS says, written to a file and not played.
    private func spoken(_ voice: String, _ text: String, _ folder: URL) throws -> [Int16] {
        let file = folder.appending(path: "\(voice).wav")
        let say = Process()
        say.executableURL = URL(fileURLWithPath: "/usr/bin/say")
        say.arguments = ["-v", voice, "-o", file.path, "--data-format=LEI16@16000", text]
        try say.run()
        say.waitUntilExit()
        return Sound.samples(try SoundFile.read(file))
    }
}
#endif
