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
    /// Whether there is enough for a model to read; see `Note.hasSomethingToRead`.
    private let readable: @MainActor () -> Bool
    /// What a model reads for a question.
    private let material: @MainActor (String) async -> Material.Parts

    init(service: any WritingService, preferences: Preferences, readable: @escaping @MainActor () -> Bool,
         material: @escaping @MainActor (String) async -> Material.Parts) {
        self.service = service
        self.preferences = preferences
        self.readable = readable
        self.material = material
    }

    /// A question can be asked: there is something to read.
    public var hasSomethingToRead: Bool { readable() }

    /// Without a chosen writer the question waits until there is one. With nothing to read, nobody is asked.
    public func ask(_ question: String) {
        close()
        guard readable() else { return }
        asked = question
        guard let writer = preferences.writer else { return }
        isBusy = true
        writing = Task {
            let task = WritingTask.answer(to: question, from: await material(question))
            guard !Task.isCancelled else { return }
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
