import Foundation
import PumaCore

/// Finds the stretches it is given; what its ears heard is joined after `gate` opens. `lock` guards it.
public final class ScriptedVoices: VoiceSorter, @unchecked Sendable {
    private let stretches: [VoiceStretch]
    private let gate: Gate?
    private let lock = NSLock()
    private var ears: [Ear] = []
    private var sorts = 0
    private var joined: [[Double]] = []

    public init(_ stretches: [VoiceStretch] = [], gate: Gate? = nil) { (self.stretches, self.gate) = (stretches, gate) }
    public func stretches(in sound: [Int16]) async throws -> [VoiceStretch] {
        lock.withLock { sorts += 1 }
        return stretches
    }

    /// How many times a whole recording was told apart, rather than joined from what an ear heard.
    public var wholeSorts: Int { lock.withLock { sorts } }

    /// Where each ear began, of each time what ears heard was joined.
    public var joins: [[Double]] { lock.withLock { joined } }

    public func stretches(heard: [HeardVoices]) async throws -> [VoiceStretch] {
        lock.withLock { joined.append(heard.map(\.at)) }
        await gate?.passed()
        return stretches
    }

    public func ear() -> any VoiceEar {
        let ear = Ear()
        lock.withLock { ears.append(ear) }
        return ear
    }

    /// How many samples each ear was given, in the order they were made.
    public var heard: [Int] { lock.withLock { ears.map(\.count) } }

    /// `lock` guards what it heard.
    private final class Ear: VoiceEar, @unchecked Sendable {
        private let lock = NSLock()
        private var heard = 0

        var count: Int { lock.withLock { heard } }
        func hear(_ sound: [Int16]) { lock.withLock { heard += sound.count } }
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
