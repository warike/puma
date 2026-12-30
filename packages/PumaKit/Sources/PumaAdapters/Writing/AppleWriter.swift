import Foundation
import FoundationModels
import PumaCore

/// Apple's model, on this Mac.
enum AppleWriter {
    /// It reads only a few pages at a time.
    private static let limit = 7_000
    private static let piece = 6_000
    private static let boilDown = """
        Note the important points, decisions, names, numbers and promises in this part of a meeting. \
        Short bullets, at most 120 words, in the language spoken. Invent nothing.
        """

    static var isReady: Bool { SystemLanguageModel.default.isAvailable }

    static func write(_ task: WritingTask, onText: @escaping @MainActor (String) -> Void) async throws -> String {
        guard isReady else {
            throw WritingError(errorDescription: "Apple Intelligence is off on this Mac. Turn it on in System Settings, or choose another writer in Settings, Summaries and answers.")
        }
        let material = try await shortened(task.material) { try await LanguageModelSession(instructions: boilDown).respond(to: $0).content }
        var written = ""
        for try await part in LanguageModelSession(instructions: task.instructions).streamResponse(to: material) {
            written = part.content
            await onText(written)
        }
        return written
    }

    /// A long meeting is first boiled down, every piece of it in turn, until it fits. What stands before the transcript (the
    /// meeting, its guests, the person's own notes and who is who) is kept as it is.
    static func shortened(_ material: String, boil: (String) async throws -> String) async throws -> String {
        let mark = material.range(of: Material.transcriptMark), split = mark.flatMap { material[$0.upperBound...].firstIndex(of: "\n") }
        let head = split.map { String(material[...$0]) } ?? ""
        var text = split.map { String(material[material.index(after: $0)...]) } ?? material
        while head.count + text.count > limit {
            var notes: [String] = []
            for piece in pieces(of: text, size: piece) { notes.append(try await boil(piece)) }
            let shorter = notes.joined(separator: "\n")
            guard shorter.count < text.count else {
                throw WritingError(errorDescription: "This meeting is too long for Apple's model. Choose Claude or ChatGPT in Settings, Summaries and answers.")
            }
            text = shorter
        }
        return head + text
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
}
