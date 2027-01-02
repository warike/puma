import Foundation
import FoundationModels
import PumaCore

/// Apple's model, on this Mac or this phone. It reads only a few pages at a time: the instructions, what it reads and
/// what it writes share one window of tokens. This SDK cannot count them, so the pieces start at a size in characters
/// that fits, every answer is bounded in tokens, and a call the model finds too big is made again with less in it.
enum AppleWriter {
    /// The model: instructions, what it reads, the most tokens it may write, and where what it has written so far goes;
    /// nil when nobody sees it.
    typealias Model = (_ instructions: String, _ prompt: String, _ answer: Int, _ onText: (@MainActor (String) -> Void)?) async throws -> String

    static let limit = 7_000
    private static let piece = 6_000
    /// Below this a piece is not cut again: a model that cannot read that much cannot read the meeting.
    static let smallest = 500
    /// A note of a piece asks for 120 words; the summary's shape needs a few hundred. With the 7,000 characters it reads
    /// (about 1,800 tokens) and its instructions (about 300), the summary's bound leaves room in the 4,096 of the window.
    static let noteTokens = 400
    static let summaryTokens = 1_200
    private static let boilDown = """
        Note the important points, decisions, names, numbers and promises in this part of a meeting. \
        Short bullets, at most 120 words, in the language spoken. Invent nothing.
        """

    static var isReady: Bool { SystemLanguageModel.default.isAvailable }

    static func write(_ task: WritingTask, onText: @escaping @MainActor (String) -> Void) async throws -> String {
        if let trouble = AppleTrouble.unavailable(SystemLanguageModel.default.availability) { throw trouble }
        return try await write(task, model: apple, onText: onText)
    }

    /// Boils the meeting down until it fits, then writes; when the last call is still too big, boils what was said down to
    /// half once more. What is known of the meeting is never cut: when it alone fills half the room, it is said to be too long.
    static func write(_ task: WritingTask, model: Model, onText: @escaping @MainActor (String) -> Void) async throws -> String {
        do {
            func boil(_ piece: String) async throws -> String { try await model(boilDown, piece, noteTokens, nil) }
            var fit = limit, material = try await shorter(task.material, within: fit, boil: boil)
            while true {
                do {
                    return whole(try await model(task.instructions, material.text, summaryTokens, onText))
                } catch let error as LanguageModelSession.GenerationError {
                    guard case .exceededContextWindowSize = error else { throw error }
                    let half = material.said.count / 2
                    guard half >= smallest else { throw material.known.count >= limit / 2 ? AppleTrouble.tooLong : error }
                    fit = material.text.count - half
                    material = try await shorter(material, within: fit, boil: boil)
                }
            }
        } catch { throw AppleTrouble.sentence(for: error) }
    }

    /// An answer long enough to have reached its bound may stop inside a line. Its last, unfinished line is then left
    /// out, and a heading that would stand last with nothing under it; an answer of one line ends at its last whole
    /// sentence. This SDK does not say when the bound stopped it, and even at two characters a token a shorter answer
    /// cannot reach it.
    static func whole(_ answer: String) -> String {
        let text = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count >= summaryTokens * 2, let last = text.last, !".!?".contains(last) else { return answer }
        var lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        guard lines.count > 1 else { return text.lastIndex { ".!?".contains($0) }.map { String(text[...$0]) } ?? answer }
        lines.removeLast()
        while let end = lines.last, end.allSatisfy(\.isWhitespace) || end.hasPrefix("#") { lines.removeLast() }
        return lines.joined(separator: "\n")
    }

    /// A long meeting is first boiled down, every piece of what was said in turn, until it fits. What is known of it (the
    /// meeting, its guests, the person's own notes and who is who) is kept as it is.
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

    /// Each piece in turn, in order. A piece the model finds too big is cut in two, as pieces are cut, and both are read:
    /// none is left out.
    static func boiled(_ pieces: [String], boil: (String) async throws -> String) async throws -> [String] {
        var left = Array(pieces.reversed()), notes: [String] = []
        while let next = left.popLast() {
            try Task.checkCancellation()
            do {
                notes.append(try await boil(next))
            } catch let error as LanguageModelSession.GenerationError {
                guard case .exceededContextWindowSize = error, next.count / 2 >= smallest else { throw error }
                left.append(contentsOf: Self.pieces(of: next, size: next.count / 2 + 1).reversed())
            }
        }
        return notes
    }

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

    static func apple(_ instructions: String, _ prompt: String, _ answer: Int, _ onText: (@MainActor (String) -> Void)?) async throws -> String {
        let session = LanguageModelSession(instructions: instructions), options = GenerationOptions(maximumResponseTokens: answer)
        guard let onText else { return try await session.respond(to: prompt, options: options).content }
        var written = ""
        for try await part in session.streamResponse(to: prompt, options: options) {
            written = part.content
            await onText(written)
        }
        return written
    }
}
