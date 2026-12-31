import Foundation

/// What was recorded of the last meeting. Kept a while, so that Resume can go on with it and the voices can be told
/// apart over all of it.
public struct Sitting: Sendable {
    public struct Part: Sendable {
        public var words: [Word]
        public var sound: [Int16]
        /// What heard the voices while it recorded; nil when there is more sound than it heard.
        public let voices: (any VoiceEar)?

        public init(words: [Word] = [], sound: [Int16] = [], voices: (any VoiceEar)? = nil) {
            self.words = words
            self.sound = sound
            self.voices = voices
        }

        /// Sound without words tells nothing about who spoke.
        public init(_ heard: Heard?, voices: (any VoiceEar)? = nil) {
            words = heard?.words ?? []
            sound = words.isEmpty ? [] : heard?.sound ?? []
            self.voices = voices
        }

        fileprivate func followed(by next: Part, after seconds: Double) -> Part {
            let length = Sound.count(seconds)
            let silence = [Int16](repeating: 0, count: max(0, length - sound.count))
            return Part(words: words + next.words.map { $0.later(by: seconds) },
                        sound: sound.isEmpty && next.sound.isEmpty ? [] : Array(sound.prefix(length)) + silence + next.sound)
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
