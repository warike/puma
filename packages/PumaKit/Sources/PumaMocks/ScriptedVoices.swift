import Foundation
import PumaCore

/// Finds the stretches it is given. Its ears tell them after `gate` opens, and keep what they heard. `lock` guards it.
public final class ScriptedVoices: VoiceSorter, @unchecked Sendable {
    private let stretches: [VoiceStretch]
    private let gate: Gate?
    private let lock = NSLock()
    private var ears: [Ear] = []
    private var sorts = 0

    public init(_ stretches: [VoiceStretch] = [], gate: Gate? = nil) { (self.stretches, self.gate) = (stretches, gate) }
    public func stretches(in sound: [Int16]) async throws -> [VoiceStretch] {
        lock.withLock { sorts += 1 }
        return stretches
    }

    /// How many times a whole recording was told apart, rather than joined from what an ear heard.
    public var wholeSorts: Int { lock.withLock { sorts } }

    public func ear() -> any VoiceEar {
        let ear = Ear(stretches: stretches, gate: gate)
        lock.withLock { ears.append(ear) }
        return ear
    }

    /// How many samples each ear was given, in the order they were made.
    public var heard: [Int] { lock.withLock { ears.map(\.count) } }

    /// `lock` guards what it heard.
    private final class Ear: VoiceEar, @unchecked Sendable {
        private let stretches: [VoiceStretch]
        private let gate: Gate?
        private let lock = NSLock()
        private var heard = 0
        init(stretches: [VoiceStretch], gate: Gate?) { (self.stretches, self.gate) = (stretches, gate) }

        var count: Int { lock.withLock { heard } }
        func hear(_ sound: [Int16]) { lock.withLock { heard += sound.count } }
        func stretches(in sound: [Int16]) async throws -> [VoiceStretch] {
            await gate?.passed()
            return stretches
        }
    }
}

/// Holds back whoever waits at it until a test opens it.
public actor Gate {
    private var isOpen = false
    private var waiting: [CheckedContinuation<Void, Never>] = []
    public init() {}

    public func open() {
        isOpen = true
        waiting.forEach { $0.resume() }
        waiting = []
    }

    public func passed() async {
        if isOpen { return }
        await withCheckedContinuation { waiting.append($0) }
    }
}
