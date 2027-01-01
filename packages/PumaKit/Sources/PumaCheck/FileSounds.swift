#if os(macOS)
import Foundation
import PumaAdapters
import PumaCore
import PumaMocks

/// Plays files as the microphone and as the Mac's sound, at the speed of real sound or `speed` times as fast.
@MainActor final class FileSounds: SoundSources {
    /// None, unless a step makes some up for Settings to list.
    var microphones: [MicrophoneChoice] = []
    /// What each side hears next; a side without a file hears silence.
    var files: [Side: URL]
    let speed: Double

    init(room: URL, speed: Double = 1) { (files, self.speed) = ([.room: room], speed) }

    func changes() -> AsyncStream<Microphones> { AsyncStream(bufferingPolicy: .bufferingNewest(1)) { $0.finish() } }

    func source(for side: Side, microphone: String?) throws -> any SoundSource {
        let sound = try files[side].map(FileSound.init) ?? FileSound()
        return PlayedSound(count: sound.count, speed: speed, piece: sound.piece)
    }
}

/// The sound of a file. One already in the app's own format is read where it lies, a piece at a time, so that a long
/// call adds nothing to the memory that the check tool measures.
struct FileSound: Sendable {
    /// 16-bit samples at 16 kHz, one channel, mapped from the file.
    private let mapped: Data
    private let floats: [Float]
    let count: Int

    init() { (mapped, floats, count) = (Data(), [], 0) }

    init(_ url: URL) throws {
        let data = try Data(contentsOf: url, options: .alwaysMapped)
        if let samples = Self.samples(in: data) {
            (mapped, floats, count) = (samples, [], samples.count / 2)
        } else {
            let sound = try SoundFile.read(url)
            (mapped, floats, count) = (Data(), sound, sound.count)
        }
    }

    func piece(_ range: Range<Int>) -> [Float] {
        guard mapped.isEmpty else {
            return mapped.withUnsafeBytes { bytes in range.map { Float(Int16(littleEndian: bytes.loadUnaligned(fromByteOffset: 2 * $0, as: Int16.self))) / 32_767 } }
        }
        return Array(floats[range])
    }

    /// The samples of a WAV file of plain 16-bit sound at 16 kHz, one channel; nil for any other.
    private static func samples(in data: Data) -> Data? {
        func number(_ at: Int, _ size: Int) -> Int { (0..<size).reduce(0) { $0 | Int(data[data.startIndex + at + $1]) << (8 * $1) } }
        guard data.count > 12, data.prefix(4) == Data("RIFF".utf8), data[8..<12] == Data("WAVE".utf8) else { return nil }
        var at = 12, isPlain = false
        while at + 8 <= data.count {
            let name = String(decoding: data[at..<at + 4], as: UTF8.self), size = number(at + 4, 4)
            if name == "fmt " { isPlain = number(at + 8, 2) == 1 && number(at + 10, 2) == 1 && number(at + 12, 4) == Sound.rate && number(at + 22, 2) == 16 }
            if name == "data" { return isPlain ? data[at + 8..<min(data.count, at + 8 + size)] : nil }
            at += 8 + size + size % 2
        }
        return nil
    }
}
#endif
