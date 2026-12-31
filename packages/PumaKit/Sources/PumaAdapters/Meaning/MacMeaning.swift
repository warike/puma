import Foundation
import NaturalLanguage
import PumaCore

/// Apple's contextual embedding on this Mac: one model for the languages of a script, so a question in Spanish lands
/// near a meeting in English about the same thing. A text is the mean of its token vectors. What it learnt of a text is
/// kept in memory until the app quits, and made again when the text changes; nothing is written anywhere.
public actor MacMeaning: MeaningService {
    private struct Known {
        let text: String
        let language: NLLanguage
        /// Vectors of two models cannot be compared.
        let model: String
        let vector: [Double]
    }

    private var known: [UUID: Known] = [:]
    private var models: [String: NLContextualEmbedding] = [:]

    public init() {}

    public func closeness(of question: String, to texts: [UUID: String]) async -> [UUID: Double] {
        let asked = Self.language(of: question)
        guard let asked, let model = model(for: asked) else { return [:] }
        let target = vector(of: question, language: asked, with: model)
        guard !target.isEmpty else { return [:] }
        var out: [UUID: Double] = [:]
        for (id, text) in texts {
            let seen = known[id]?.text == text ? known[id] : remember(id, text)
            guard let seen, seen.language != asked, seen.model == model.modelIdentifier, !seen.vector.isEmpty else { continue }
            out[id] = Self.cosine(target, seen.vector)
        }
        return out
    }

    /// Learns a text once, with the model for its own script.
    private func remember(_ id: UUID, _ text: String) -> Known? {
        let language = Self.language(of: text)
        guard let language, let model = model(for: language) else { return nil }
        let known = Known(text: text, language: language, model: model.modelIdentifier, vector: vector(of: text, language: language, with: model))
        self.known[id] = known
        return known
    }

    /// The model for the script of a language, loaded once; nil while its files are not on this Mac. Asking for them
    /// lets macOS fetch them in the background, for a later question.
    private func model(for language: NLLanguage) -> NLContextualEmbedding? {
        guard let model = NLContextualEmbedding(language: language) else { return nil }
        if let loaded = models[model.modelIdentifier] { return loaded }
        guard model.hasAvailableAssets else {
            model.requestAssets { _, _ in }
            return nil
        }
        guard (try? model.load()) != nil else { return nil }
        models[model.modelIdentifier] = model
        return model
    }

    private func vector(of text: String, language: NLLanguage, with model: NLContextualEmbedding) -> [Double] {
        guard let result = try? model.embeddingResult(for: text, language: language) else { return [] }
        var sum = [Double](repeating: 0, count: model.dimension), count = 0.0
        result.enumerateTokenVectors(in: text.startIndex..<text.endIndex) { vector, _ in
            for index in vector.indices where index < sum.count { sum[index] += vector[index] }
            count += 1
            return true
        }
        return count == 0 ? [] : sum.map { $0 / count }
    }

    private static func language(of text: String) -> NLLanguage? {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(String(text.prefix(1_000)))
        return recognizer.dominantLanguage
    }

    private static func cosine(_ one: [Double], _ other: [Double]) -> Double {
        var dot = 0.0, left = 0.0, right = 0.0
        for index in one.indices where index < other.count {
            dot += one[index] * other[index]
            left += one[index] * one[index]
            right += other[index] * other[index]
        }
        return left == 0 || right == 0 ? 0 : dot / (left.squareRoot() * right.squareRoot())
    }
}
