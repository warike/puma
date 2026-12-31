import FluidAudio
import Foundation

/// The weights of each frame of the voice windows, kept once for each different one. The models give each voice in a
/// frame a one or a zero, so all the frames of a call share a few arrays: 8 bytes a frame in place of 48, kept until
/// the call ends. Unpacked as the call goes, nothing is left to unpack at the end.
struct SharedFrames: Sendable {
    /// More different ones than this, and the weights are not ones and zeros: they are kept as they come.
    private static let most = 64
    private var known: [[Float]: [Float]] = [:]

    /// `packed`, unpacked as the binary plist `VoiceSorting.features(of:)` made it.
    mutating func unpack(_ packed: Data) throws -> DiarizationFeatures {
        let decoder = PropertyListDecoder(), table = Table(known)
        decoder.userInfo[Table.key] = table
        defer { known = table.taken() }
        return try decoder.decode(Unpacked.self, from: packed).features
    }

    /// The decoder hands it on as one of its `userInfo`, which must be Sendable; its `lock` guards what it knows.
    private final class Table: @unchecked Sendable {
        static let key = CodingUserInfoKey(rawValue: "frames")!
        private let lock = NSLock()
        private var known: [[Float]: [Float]]

        init(_ known: [[Float]: [Float]]) { self.known = known }

        func taken() -> [[Float]: [Float]] { lock.withLock { known } }

        func shared(_ chunks: [[[Float]]]) -> [[[Float]]] {
            lock.withLock { chunks.map { $0.map(shared) } }
        }

        private func shared(_ frame: [Float]) -> [Float] {
            if let kept = known[frame] { return kept }
            if known.count < SharedFrames.most { known[frame] = frame }
            return frame
        }
    }

    private struct Unpacked: Decodable {
        let features: DiarizationFeatures

        init(from decoder: any Decoder) throws {
            guard let table = decoder.userInfo[Table.key] as? Table else { throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "no table")) }
            features = try DiarizationFeatures(from: Sharing(base: decoder, table: table))
        }
    }

    /// Decodes as `base` does, with the weights of each frame shared.
    private struct Sharing: Decoder {
        let base: any Decoder
        let table: Table
        var codingPath: [any CodingKey] { base.codingPath }
        var userInfo: [CodingUserInfoKey: Any] { base.userInfo }

        func container<Key: CodingKey>(keyedBy type: Key.Type) throws -> KeyedDecodingContainer<Key> {
            KeyedDecodingContainer(Keyed(base: try base.container(keyedBy: type), table: table))
        }
        func unkeyedContainer() throws -> any UnkeyedDecodingContainer { try base.unkeyedContainer() }
        func singleValueContainer() throws -> any SingleValueDecodingContainer { try base.singleValueContainer() }
    }

    private struct Keyed<Key: CodingKey>: KeyedDecodingContainerProtocol {
        let base: KeyedDecodingContainer<Key>
        let table: Table
        var codingPath: [any CodingKey] { base.codingPath }
        var allKeys: [Key] { base.allKeys }

        func decode<T: Decodable>(_ type: T.Type, forKey key: Key) throws -> T {
            if type == [[[Float]]].self, let shared = table.shared(try base.decode([[[Float]]].self, forKey: key)) as? T { return shared }
            return try T(from: Sharing(base: try base.superDecoder(forKey: key), table: table))
        }

        func contains(_ key: Key) -> Bool { base.contains(key) }
        func decodeNil(forKey key: Key) throws -> Bool { try base.decodeNil(forKey: key) }
        func decode(_ type: Bool.Type, forKey key: Key) throws -> Bool { try base.decode(type, forKey: key) }
        func decode(_ type: String.Type, forKey key: Key) throws -> String { try base.decode(type, forKey: key) }
        func decode(_ type: Double.Type, forKey key: Key) throws -> Double { try base.decode(type, forKey: key) }
        func decode(_ type: Float.Type, forKey key: Key) throws -> Float { try base.decode(type, forKey: key) }
        func decode(_ type: Int.Type, forKey key: Key) throws -> Int { try base.decode(type, forKey: key) }
        func decode(_ type: Int8.Type, forKey key: Key) throws -> Int8 { try base.decode(type, forKey: key) }
        func decode(_ type: Int16.Type, forKey key: Key) throws -> Int16 { try base.decode(type, forKey: key) }
        func decode(_ type: Int32.Type, forKey key: Key) throws -> Int32 { try base.decode(type, forKey: key) }
        func decode(_ type: Int64.Type, forKey key: Key) throws -> Int64 { try base.decode(type, forKey: key) }
        func decode(_ type: UInt.Type, forKey key: Key) throws -> UInt { try base.decode(type, forKey: key) }
        func decode(_ type: UInt8.Type, forKey key: Key) throws -> UInt8 { try base.decode(type, forKey: key) }
        func decode(_ type: UInt16.Type, forKey key: Key) throws -> UInt16 { try base.decode(type, forKey: key) }
        func decode(_ type: UInt32.Type, forKey key: Key) throws -> UInt32 { try base.decode(type, forKey: key) }
        func decode(_ type: UInt64.Type, forKey key: Key) throws -> UInt64 { try base.decode(type, forKey: key) }
        func nestedContainer<Nested: CodingKey>(keyedBy type: Nested.Type, forKey key: Key) throws -> KeyedDecodingContainer<Nested> {
            try base.nestedContainer(keyedBy: type, forKey: key)
        }
        func nestedUnkeyedContainer(forKey key: Key) throws -> any UnkeyedDecodingContainer { try base.nestedUnkeyedContainer(forKey: key) }
        func superDecoder() throws -> any Decoder { try base.superDecoder() }
        func superDecoder(forKey key: Key) throws -> any Decoder { try base.superDecoder(forKey: key) }
    }
}
