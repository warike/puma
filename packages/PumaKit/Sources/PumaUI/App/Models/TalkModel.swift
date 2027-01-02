import Foundation
import Observation
import PumaCore

/// A question about a meeting, or about all of them, and its answer.
@MainActor @Observable public final class TalkModel {
    /// Where the question is: none, waiting for a writer to be chosen, being answered, answered, or failed. The words
    /// written so far stay with a question that failed.
    public enum Question: Equatable, Sendable {
        case idle
        case waiting(String)
        case answering(String, answer: String)
        case answered(String, answer: String)
        case failed(String, answer: String, trouble: String)

        enum Move: Equatable, Sendable { case ask(String, hasWriter: Bool), write(String), finish(String), fail(String), close }

        /// Where `move` takes the question; nil: it is refused and nothing changes. Only a question being answered
        /// takes words, an answer or a trouble.
        func after(_ move: Move) -> Self? {
            switch (self, move) {
            case (_, .close): .idle
            case (_, .ask(let question, let hasWriter)): hasWriter ? Self.answering(question, answer: "") : Self.waiting(question)
            case (.answering(let question, _), .write(let text)): .answering(question, answer: text)
            case (.answering(let question, _), .finish(let full)): .answered(question, answer: full)
            case (.answering(let question, let text), .fail(let trouble)): .failed(question, answer: text, trouble: trouble)
            default: nil
            }
        }
    }

    public private(set) var question = Question.idle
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

    public var asked: String? {
        switch question {
        case .idle: nil
        case .waiting(let asked), .answering(let asked, _), .answered(let asked, _), .failed(let asked, _, _): asked
        }
    }
    public var answer: String {
        switch question {
        case .idle, .waiting: ""
        case .answering(_, let answer), .answered(_, let answer), .failed(_, let answer, _): answer
        }
    }
    public var isBusy: Bool { if case .answering = question { true } else { false } }
    public var trouble: String? { if case .failed(_, _, let trouble) = question { trouble } else { nil } }

    /// A question can be asked: there is something to read.
    public var hasSomethingToRead: Bool { readable() }

    /// Without a chosen writer the question waits until there is one. With nothing to read, nobody is asked.
    public func ask(_ question: String) {
        close()
        guard readable() else { return }
        let writer = preferences.writer
        move(.ask(question, hasWriter: writer != nil))
        guard let writer else { return }
        writing = Task {
            let task = WritingTask.answer(to: question, from: await material(question))
            guard !Task.isCancelled else { return }
            do {
                let full = try await service.write(task, with: writer) { text in if !Task.isCancelled { self.move(.write(text)) } }
                if !Task.isCancelled { move(.finish(full)) }
            } catch { if !Task.isCancelled { move(.fail(error.localizedDescription)) } }
        }
    }

    func writerChosen() {
        guard let asked, answer.isEmpty else { return }
        if preferences.writer == nil { close() } else { ask(asked) }
    }

    public func close() {
        writing?.cancel()
        move(.close)
    }

    /// The one place the question moves.
    private func move(_ move: Question.Move) { if let next = question.after(move) { question = next } }
}
