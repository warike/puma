import Foundation
import FoundationModels
import PumaCore

/// Apple's model, on this Mac or this phone. It reads only a few pages at a time: the instructions, what it reads and
/// what it writes share one window of tokens. This SDK cannot count them, so the pieces start at a size in characters
/// that fits, every answer is bounded in tokens, and a call the model finds too big is made again with less in it.
enum AppleWriter {
    /// The model: instructions, what it reads, the most tokens it may write, and what it has written so far.
    typealias Model = (_ instructions: String, _ prompt: String, _ answer: Int, _ onText: @escaping @MainActor (String) -> Void)
        async throws -> String

    static let limit = 7_000
    private static let piece = 6_000
    /// Below this a piece is not cut again: a model that cannot read that much cannot read the meeting.
    static let smallest = 500
    static let noteTokens = 400
    static let summaryTokens = 1_200
    private static let boilDown = """
        Note the important points, decisions, names, numbers and promises in this part of a meeting. \
        Short bullets, at most 120 words, in the language spoken. Invent nothing.
        """

    static var isReady: Bool { SystemLanguageModel.default.isAvailable }

    static func write(_ task: WritingTask, onText: @escaping @MainActor (String) -> Void) async throws -> String {
        guard isReady else { throw AppleTrouble.off }
        return try await write(task, model: apple, onText: onText)
    }

    /// Boils the meeting down until it fits, then writes; when the last call is still too big, boils it down once more.
    static func write(_ task: WritingTask, model: Model, onText: @escaping @MainActor (String) -> Void) async throws -> String {
        do {
            let noteTokens = Int.max, summaryTokens = Int.max  // red copy: the answers are not bounded
            func boil(_ piece: String) async throws -> String { try await model(boilDown, piece, noteTokens) { _ in } }
            let fit = limit, material = try await shorter(task.material, within: fit, boil: boil)
            _ = fit  // red copy: the last call is made once
            return try await model(task.instructions, material.text, summaryTokens, onText)
        } catch { throw AppleTrouble.sentence(for: error) }
    }

    /// A long meeting is first boiled down, every piece of what was said in turn, until it fits. What is known of it (the
    /// meeting, its guests, the person's own notes and who is who) is kept as it is.
    static func shortened(_ material: Material.Parts, boil: (String) async throws -> String) async throws -> String {
        try await shorter(material, within: limit, boil: boil).text
    }

    static func shorter(_ material: Material.Parts, within fit: Int, boil: (String) async throws -> String) async throws -> Material.Parts {
        guard material.known.count < fit else { throw AppleTrouble.tooLong }
        var said = material.said
        while Material.Parts(known: material.known, said: said).text.count > fit {
            let shorter = try await boiled(pieces(of: said, size: min(piece, fit)), boil: boil).joined(separator: "\n")
            guard shorter.count < said.count else { throw AppleTrouble.unreadable }
            said = shorter
        }
        return Material.Parts(known: material.known, said: said)
    }

    /// Each piece in turn, in order. A piece the model finds too big is cut in two and both halves are read; none is left out.
    static func boiled(_ pieces: [String], boil: (String) async throws -> String) async throws -> [String] {
        var left = Array(pieces.reversed()), notes: [String] = []
        while let next = left.popLast() {
            try Task.checkCancellation()
            notes.append(try await boil(next))  // red copy: a piece too big is not cut
        }
        return notes
    }

    /// Two halves that together are the piece: cut after the line, or else the space, nearest the middle, when one is in
    /// the middle half; else in the middle.
    static func halves(of text: String) -> (String, String) { (text, "") }  // red copy

    /// Cuts between lines, and inside a line only when it is longer than a piece.
    static func pieces(of text: String, size: Int) -> [String] {
        var out = [""]
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            for part in stride(from: 0, to: line.count, by: size).map({ line.dropFirst($0).prefix(size) }) {
                if out[out.count - 1].count + part.count > size { out.append("") }
                out[out.count - 1] += part + "\n"
            }
        }
        return out.filter { !$0.isEmpty }
    }

    private static func apple(_ instructions: String, _ prompt: String, _ answer: Int, _ onText: @escaping @MainActor (String) -> Void)
        async throws -> String {
        let options = GenerationOptions(maximumResponseTokens: answer)
        var written = ""
        for try await part in LanguageModelSession(instructions: instructions).streamResponse(to: prompt, options: options) {
            written = part.content
            await onText(written)
        }
        return written
    }
}
