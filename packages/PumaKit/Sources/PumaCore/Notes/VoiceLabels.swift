import Foundation

/// A stretch of a recording in one voice.
public struct VoiceStretch: Sendable, Equatable {
    public let id: String
    public let start: Double
    public let end: Double

    public init(id: String, start: Double, end: Double) {
        self.id = id
        self.start = start
        self.end = end
    }

    fileprivate func distance(to time: Double) -> Double { Swift.max(start - time, time - end, 0) }
}

/// Gives every word its speaker. In a call: "You" for the one who talks most at this microphone, "Them" for the only
/// voice on the other side, and "Speaker 1", "Speaker 2" in order of appearance for the rest. In a room anyone can be
/// you, so there everyone gets a number, and one voice alone gets no name.
public struct VoiceLabels {
    public private(set) var room: [Word]
    public private(set) var call: [Word]

    /// `after`: how many speakers this note already has.
    public init(room: [Word], call: [Word], roomVoices: [VoiceStretch], callVoices: [VoiceStretch], after: Int = 0) {
        let room = Self.mark(room, roomVoices, "r"), call = Self.mark(call, callVoices, "c")
        let mine = Transcript.ownWords(room: room, call: call)
        let inRoom = Self.count(mine), onCall = Self.count(call)
        // A voice of a few words is a slip of the ear, not a person.
        let people = Set(inRoom.merging(onCall) { mine, _ in mine }.filter { $0.value >= 5 }.keys)
        let you = Self.loudest(inRoom), them = Self.loudest(onCall)

        var names: [String: String] = [:]
        if !call.isEmpty {
            if let you { names[you] = Side.room.rawValue }
            if let them, people.filter({ $0.hasPrefix("c") }).count <= 1 { names[them] = Side.call.rawValue }
        }
        if !call.isEmpty || people.count > 1 {
            let spoken = (mine + call).sorted { $0.start < $1.start }.compactMap(\.speaker).unique()
            let unnamed = spoken.filter { names[$0] == nil && people.contains($0) }
            for (index, voice) in unnamed.enumerated() { names[voice] = Voices.speaker(after + index + 1) }
        }
        self.room = Self.name(room, names, else: you)
        self.call = Self.name(call, names, else: them)
    }

    private static func count(_ words: [Word]) -> [String: Int] {
        words.compactMap(\.speaker).reduce(into: [:]) { $0[$1, default: 0] += 1 }
    }

    private static func loudest(_ counts: [String: Int]) -> String? { counts.max { $0.value < $1.value }?.key }

    private static func name(_ words: [Word], _ names: [String: String], else usual: String?) -> [Word] {
        words.map { word in
            var named = word
            named.speaker = word.speaker.flatMap { names[$0] } ?? usual.flatMap { names[$0] }
            return named
        }
    }

    private static func mark(_ words: [Word], _ voices: [VoiceStretch], _ side: String) -> [Word] {
        guard !voices.isEmpty else { return words }
        return words.map { word in
            let time = (word.start + word.end) / 2
            var marked = word
            marked.speaker = voices.min { $0.distance(to: time) < $1.distance(to: time) }.map { side + $0.id }
            return marked
        }
    }
}
