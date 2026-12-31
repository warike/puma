import Foundation
import Observation
import PumaCore

/// A question about a meeting, or about all of them, and its answer.
@MainActor @Observable public final class TalkModel {
    public private(set) var asked: String?
    public private(set) var answer = ""
    public private(set) var isBusy = false
    public private(set) var trouble: String?
    @ObservationIgnored private var writing: Task<Void, Never>?

    private let service: any WritingService
    private let preferences: Preferences
    private let material: () -> Material.Parts

    init(service: any WritingService, preferences: Preferences, material: @escaping () -> Material.Parts) {
        self.service = service
        self.preferences = preferences
        self.material = material
    }

    /// Without a chosen writer the question waits until there is one.
    public func ask(_ question: String) {
        close()
        asked = question
        guard let writer = preferences.writer else { return }
        isBusy = true
        let task = WritingTask.answer(to: question, from: material())
        writing = Task {
            do {
                let full = try await service.write(task, with: writer) { text in if !Task.isCancelled { self.answer = text } }
                if !Task.isCancelled { answer = full }
            } catch { if !Task.isCancelled { trouble = error.localizedDescription } }
            if !Task.isCancelled { isBusy = false }
        }
    }

    func writerChosen() {
        guard let asked, answer.isEmpty else { return }
        if preferences.writer == nil { close() } else { ask(asked) }
    }

    public func close() {
        writing?.cancel()
        asked = nil
        answer = ""
        trouble = nil
        isBusy = false
    }
}
