import Foundation

/// The sound of one side of a recording, as it is kept while it records: in blocks of a minute, so that it never
/// moves to grow, and only the last minutes of it, which is as far back as anything reads it again. The sound itself
/// is never saved. Samples are counted from the start of the recording, also once the first of them are let go.
public struct SoundTape: Sendable {
    public static let block = 60 * Sound.rate
    /// How far behind the newest sound it is kept, at least: a change of language heard late, a first language that was
    /// wrong, and a hole are read again from no further back than this.
    public static let kept = 5 * block

    private var blocks: [[Int16]] = []
    /// Blocks let go from the start.
    private var gone = 0
    /// Samples heard, kept or not.
    public private(set) var count = 0

    public init() {}

    public init(_ samples: [Int16]) { append(samples) }

    /// The first sample still kept.
    public var start: Int { gone * Self.block }

    public mutating func append(_ samples: [Int16]) {
        var rest = samples[...]
        while !rest.isEmpty {
            if blocks.last.map({ $0.count == Self.block }) ?? true {
                blocks.append([])
                blocks[blocks.count - 1].reserveCapacity(Self.block)
            }
            let room = Self.block - blocks[blocks.count - 1].count
            blocks[blocks.count - 1] += rest.prefix(room)
            rest = rest.dropFirst(room)
        }
        count += samples.count
        while count - start - Self.block >= Self.kept {
            blocks.removeFirst()
            gone += 1
        }
    }

    /// The part of `range` that is still kept.
    public func kept(_ range: Range<Int>) -> Range<Int> { range.clamped(to: start..<count) }

    /// A copy of the samples in `range`, which must be kept.
    public subscript(range: Range<Int>) -> [Int16] {
        precondition(range.lowerBound >= start && range.upperBound <= count, "\(range) is not kept in \(start)..<\(count)")
        var out: [Int16] = []
        out.reserveCapacity(range.count)
        var at = range.lowerBound
        while at < range.upperBound {
            let block = at / Self.block - gone, from = at % Self.block
            let to = min(Self.block, from + range.upperBound - at)
            out += blocks[block][from..<to]
            at += to - from
        }
        return out
    }
}
