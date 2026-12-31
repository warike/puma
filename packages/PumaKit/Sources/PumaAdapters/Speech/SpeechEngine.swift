import CTinyASR
import Foundation
import PumaCore

struct ModelError: LocalizedError { let errorDescription: String? }

/// Speech to text on this Mac. Every call into the library runs on `queue`, which guards all of its state.
public final class SpeechEngine: SpeechService, @unchecked Sendable {
    let queue = DispatchQueue(label: "speech", qos: .userInteractive)
    private let models: URL
    /// Read and written on `queue` only; nil until the models are loaded.
    private(set) var library: SpeechLibrary?

    /// `models`: the folder with the model files.
    public init(models: URL) { self.models = models }

    public func load(last: String) async throws {
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, any Error>) in
            queue.async { done.resume(with: Result { self.library = try SpeechLibrary(models: self.models, last: last) }) }
        }
    }

    public func reader(for listening: Listening, ear: (any VoiceEar)?, onWords: @escaping @MainActor ([Word]) -> Void) -> any SpeechReader {
        LiveReader(engine: self, listening: listening, ear: ear, onWords: onWords)
    }
}

/// The loaded models. Belongs to the engine's queue.
final class SpeechLibrary {
    typealias Model = OpaquePointer

    private let folder: URL
    private let threads: UInt32
    private let detector: OpaquePointer
    private var loaded: [String: Model] = [:]

    /// Loads the language detector and the model of the language spoken last; the other model loads when it is needed.
    init(models: URL, last: String) throws {
        folder = models
        let bytes = { (name: String) in [UInt8](try Data(contentsOf: models.appendingPathComponent(name))) }
        let weights = try bytes("tinylid.bin"), silence = try bytes("silero_vad.onnx")
        guard let detector = tinylid_load(weights, weights.count), tinylid_set_vad(detector, silence, silence.count) == 0 else {
            throw ModelError(errorDescription: "language detector: not a valid model file")
        }
        self.detector = detector
        threads = Self.fastCores()
        tinylid_set_threads(detector, threads)
        _ = try model(for: last)
    }

    private static func fastCores() -> UInt32 {
        var cores: Int32 = 1
        var size = MemoryLayout<Int32>.size
        sysctlbyname("hw.perflevel0.physicalcpu", &cores, &size, nil, 0)
        return UInt32(min(max(cores, 1), 4))
    }

    func model(for code: String) throws -> Model {
        guard let name = Language.named(code)?.model else { throw ModelError(errorDescription: "no model for \(code)") }
        if let model = loaded[name] { return model }
        var problem = [CChar](repeating: 0, count: 512)
        let path = { (file: String) in self.folder.appendingPathComponent(file).path }
        guard let model = tinyasr_load_file(path(name + ".tzf"), path("silero_vad.onnx"), &problem, problem.count),
              tinyasr_set_para_file(model, path("tinypar.tpar"), &problem, problem.count) == 1 else {
            throw ModelError(errorDescription: problem.withUnsafeBufferPointer { $0.baseAddress.map { String(cString: $0) } })
        }
        tinyasr_set_threads(model, threads)
        loaded[name] = model
        return model
    }

    func session(_ code: String) -> SpeechSession? {
        (try? model(for: code)).flatMap { tinyasr_session_new($0, code, nil, 0, 0, nil, 0) }.map(SpeechSession.init)
    }

    // MARK: Which language

    /// The likeliest of `candidates`, with how sure it is; nil when there is no speech.
    func detect(_ sound: [Float], among candidates: [String]) -> (code: String, sure: Float)? {
        var code = [CChar](repeating: 0, count: 32)
        var sure: Float = 0
        let found = tinylid_detect(detector, sound, sound.count, candidates.joined(separator: ","), &code, code.count, &sure)
        return found == 1 ? (code.withUnsafeBufferPointer { $0.baseAddress.map { String(cString: $0) } ?? "" }, sure) : nil
    }

    /// Which of the chosen languages this is (nil: not sure), and a language outside them when it clearly is that one.
    func listen(_ sound: [Float], chosen: [String]) -> (code: String?, other: String?) {
        guard let any = detect(sound, among: Language.all.map(\.code)) else { return (nil, nil) }
        if chosen.contains(any.code), any.sure > 0.6 { return (any.code, nil) }
        let best = detect(sound, among: chosen).flatMap { $0.sure > 0.6 ? $0.code : nil }
        return (best, !chosen.contains(any.code) && any.sure > 0.8 ? any.code : nil)
    }
}

// MARK: The accurate pass

extension SpeechLibrary: AccurateReading {
    func stretch(in code: String) -> (any StretchReader)? {
        (try? model(for: code)).flatMap { tinyasr_file_new($0, code, 0, nil, 0) }.map(FileReading.init)
    }

    func hole(_ sound: ArraySlice<Int16>, not code: String, among chosen: [String]) -> [Word] {
        guard let heard = detect(Sound.floats(sound), among: chosen), heard.code != code, let reader = stretch(in: heard.code) else { return [] }
        let offset = Sound.seconds(sound.startIndex)
        var words: [Word] = []
        for start in stride(from: sound.startIndex, to: sound.endIndex, by: AccuratePass.piece) {
            words += reader.push(sound[start..<min(start + AccuratePass.piece, sound.endIndex)])
        }
        return (words + reader.finish()).map { $0.later(by: offset) }
    }
}

/// The library's reading of a stretch of a recording in one language, with a bounded window. Belongs to the engine's
/// queue.
final class FileReading: StretchReader {
    private let pointer: OpaquePointer
    init(_ pointer: OpaquePointer) { self.pointer = pointer }
    deinit { tinyasr_file_free(pointer) }

    func push(_ sound: ArraySlice<Int16>) -> [Word] {
        let part = Sound.floats(sound)
        tinyasr_file_push(pointer, part, part.count)
        return drained()
    }

    func finish() -> [Word] {
        tinyasr_file_finish(pointer)
        return drained()
    }

    private func drained() -> [Word] {
        var words: [Word] = []
        while let json = tinyasr_file_next(pointer) { words += WireWord.list(json) }
        return words
    }
}

/// The library's live reading of one language. Belongs to the engine's queue.
final class SpeechSession {
    private let pointer: OpaquePointer
    init(_ pointer: OpaquePointer) { self.pointer = pointer }
    deinit { tinyasr_session_free(pointer) }

    func push(_ sound: [Float]) -> [WireEvent] { events(tinyasr_session_push(pointer, sound, sound.count)) }

    /// The end of the sound: the sentence still open is read with all of its context, and every word is final.
    func finish() -> [WireEvent] { events(tinyasr_session_finish(pointer)) }

    private func events(_ json: UnsafePointer<CChar>?) -> [WireEvent] {
        guard let json else { return [] }
        return (try? JSONDecoder().decode([WireEvent].self, from: Data(String(cString: json).utf8))) ?? []
    }
}

// MARK: What the library writes

struct WireWord: Decodable {
    let text: String
    let start: Double
    let end: Double
    let join: Bool?

    var word: Word { Word(text, start: start, end: end, joinsPrevious: join == true) }

    static func list(_ json: UnsafePointer<CChar>) -> [Word] {
        let words = try? JSONDecoder().decode([WireWord].self, from: Data(String(cString: json).utf8))
        return (words ?? []).map(\.word)
    }
}

struct WireEvent: Decodable {
    let type: String
    let words: [WireWord]?
    let open: [WireWord]?
    let tail: [WireWord]?
}
