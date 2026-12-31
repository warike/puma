import FluidAudio
import Foundation
import PumaCore

/// Tells voices apart. The models are in the app; nothing is fetched or sent.
public actor VoiceSorting: VoiceSorter {
    private let models: URL
    private var manager: Task<Lent, any Error>?

    /// `models`: the folder that holds `speaker-diarization`.
    public init(models: URL) { self.models = models }

    public func stretches(in sound: [Int16]) async throws -> [VoiceStretch] {
        nonisolated(unsafe) let manager = try await loaded()
        return Self.stretches(try await manager.process(audioSource: Samples(sound: sound), audioLoadingSeconds: 0))
    }

    public nonisolated func ear() -> any VoiceEar { WindowEar(sorting: self) }

    /// What the models find in one window of sound, without what clustering never reads.
    func features(of sound: ArraySlice<Int16>) async throws -> DiarizationFeatures {
        nonisolated(unsafe) let manager = try await loaded()
        let found = try await manager.prepareWindow(audio: Sound.floats(sound))
        // Kept, they leave out the log-probabilities and the weights of each frame: a fifth of the size.
        return try PropertyListDecoder().decode(DiarizationFeatures.self, from: Self.keeping.encode(found))
    }

    /// The windows of one side, joined and clustered as the whole pass clusters them.
    func join(_ windows: Windows, of sound: [Int16]) async throws -> [VoiceStretch] {
        nonisolated(unsafe) let manager = try await loaded()
        let joined = try DiarizationFeatures.concatenating(windows.features, startTimes: windows.starts)
        return Self.stretches(try manager.cluster(PreparedDiarization(features: joined, audioSource: Samples(sound: sound))))
    }

    private static let keeping = {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        return encoder
    }()

    private static func stretches(_ result: DiarizationResult) -> [VoiceStretch] {
        result.segments
            .map { VoiceStretch(id: $0.speakerId, start: Double($0.startTimeSeconds), end: Double($0.endTimeSeconds)) }
            .sorted { $0.start < $1.start }
    }

    /// Windows of sound in one call of the segmentation model. Each one adds about 13 MB of the GPU's buffers to the
    /// peak: the library's 32 made a call's peak about 440 MB higher than 4, for the same stretches.
    static let windowsAtOnce = 4

    static var config: OfflineDiarizerConfig {
        var config = OfflineDiarizerConfig()
        config.segmentation.batchSize = windowsAtOnce
        return config
    }

    /// Loaded once, also when both sides of a call ask at the same moment.
    private func loaded() async throws -> OfflineDiarizerManager {
        if let manager { return try await manager.value.manager }
        let models = models
        let loading = Task {
            ModelHub.offlineMode = true
            let fresh = OfflineDiarizerManager(config: Self.config)
            fresh.initialize(models: try await OfflineDiarizerModels.load(from: models))
            return Lent(manager: fresh)
        }
        manager = loading
        do { return try await loading.value.manager } catch {
            manager = nil
            throw error
        }
    }
}

/// The manager only changes while it is made, so the actor may lend it out.
private struct Lent: Sendable { nonisolated(unsafe) let manager: OfflineDiarizerManager }

/// The sound as the models read it, made from the whole numbers it is kept in a piece at a time, so that it is never
/// all in memory twice. The models ask for whole windows: past the end they are left as they are, which is silence.
struct Samples: AudioSampleSource {
    let sound: [Int16]
    var sampleCount: Int { sound.count }

    func copySamples(into destination: UnsafeMutablePointer<Float>, offset: Int, count: Int) throws {
        for index in 0..<max(0, min(count, sound.count - offset)) { destination[index] = Float(sound[offset + index]) / 32_767 }
    }
}
