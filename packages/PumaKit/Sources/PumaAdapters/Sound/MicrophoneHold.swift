import Foundation
import PumaCore

/// When the phone's microphone goes off (ADR 0005): once the ready time shown on the keyboard has passed and no
/// recording is running. Never later than shown, also after a note that outlasted it.
@MainActor public final class MicrophoneHold {
    private let time: Time
    private let stop: @MainActor () -> Void
    private var until = Date.distantPast
    private var isRecording = false
    /// Waits for the end of the ready time; tests await it.
    public private(set) var waiting: Task<Void, Never>?

    /// `stop`: turns the microphone off.
    public init(time: Time = .system, stop: @escaping @MainActor () -> Void) {
        self.time = time
        self.stop = stop
    }

    /// Keeps the microphone on until `end`, the ready time the keyboard shows; `distantFuture`: until the person ends it,
    /// or iOS does, with no wait that long.
    public func keep(until end: Date) {
        until = end
        waiting?.cancel()
        guard end != .distantFuture else { return }
        waiting = Task { [weak self, time] in
            await time.pause(max(0, end.timeIntervalSince(time.now())))
            guard !Task.isCancelled else { return }
            self?.settle()
        }
    }

    /// A dictation or a note started or ended.
    public func recording(_ isOn: Bool) {
        isRecording = isOn
        if !isOn { settle() }
    }

    private func settle() {
        if !isRecording, time.now() >= until { stop() }
    }
}
