import Foundation

/// What was recorded of the last meeting. Kept a while, so that Resume can go on with it and the voices can be told
/// apart over all of it. It holds no sound: the ears keep what the models found in it.
public struct Sitting: Sendable {
    public struct Part: Sendable {
        public var words: [Word]
        /// What heard the voices while each part of it recorded.
        public let voices: [HeardVoices]

        public init(words: [Word] = [], voices: [HeardVoices] = []) {
            self.words = words
            self.voices = voices
        }

        /// Voices without words tell nothing about who spoke.
        public init(_ heard: Heard?, voices: (any VoiceEar)? = nil) {
            words = heard?.words ?? []
            self.voices = words.isEmpty ? [] : voices.map { [HeardVoices(ear: $0, at: 0)] } ?? []
        }

        fileprivate func followed(by next: Part, after seconds: Double) -> Part {
            Part(words: words + next.words.map { $0.later(by: seconds) }, voices: voices + next.voices.map { $0.later(by: seconds) })
        }
    }

    public let id: UUID
    /// Of a note resumed after its sound was gone: stays as it was written.
    public let before: [Turn]
    public private(set) var room: Part
    public private(set) var call: Part
    public private(set) var seconds: Double

    public init(id: UUID, before: [Turn] = [], room: Part, call: Part, seconds: Double) {
        self.id = id
        self.before = before
        self.room = room
        self.call = call
        self.seconds = seconds
    }

    public var isSilent: Bool { room.words.isEmpty && call.words.isEmpty }
    public var turns: [Turn] { Transcript.join(before, Transcript.turns(room: room.words, call: call.words)) }

    public func followed(by next: Sitting) -> Sitting {
        var all = self
        all.room = room.followed(by: next.room, after: seconds)
        all.call = call.followed(by: next.call, after: seconds)
        all.seconds += next.seconds
        return all
    }

    public func labelled(room roomVoices: [VoiceStretch], call callVoices: [VoiceStretch]) -> Sitting {
        let labels = VoiceLabels(room: room.words, call: call.words, roomVoices: roomVoices, callVoices: callVoices,
                                 after: before.compactMap { Voices.number($0.who) }.max() ?? 0)
        var all = self
        all.room.words = labels.room
        all.call.words = labels.call
        return all
    }
}
