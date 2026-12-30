import Foundation

/// The one format sound has inside the app: 16 kHz, one channel.
public enum Sound {
    public static let rate = 16_000

    public static func seconds(_ count: Int) -> Double { Double(count) / Double(rate) }
    public static func count(_ seconds: Double) -> Int { Int(seconds * Double(rate)) }

    /// Whole numbers take half the memory: 115 MB for an hour.
    public static func samples(_ floats: [Float]) -> [Int16] { floats.map { Int16(max(-1, min(1, $0)) * 32_767) } }
    public static func floats(_ samples: some Sequence<Int16>) -> [Float] { samples.map { Float($0) / 32_767 } }

    /// How loud a bit of sound is, 0 to 1.
    public static func loudness(_ chunk: [Float]) -> Float {
        guard !chunk.isEmpty else { return 0 }
        return (chunk.reduce(0) { $0 + $1 * $1 } / Float(chunk.count)).squareRoot()
    }

    /// The silence to put before `chunk` so that sound stays on the clock. A source can pause: nothing plays, or a
    /// microphone is swapped.
    public static func gap(before chunk: Int, after heard: Int, elapsed: Double) -> Int {
        let missing = count(elapsed) - heard - chunk
        return missing > rate / 4 ? missing : 0
    }
}
