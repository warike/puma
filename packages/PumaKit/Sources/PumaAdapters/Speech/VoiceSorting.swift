import FluidAudio
import Foundation
import PumaCore

/// Tells voices apart. The models are in the app; nothing is fetched or sent.
public actor VoiceSorting: VoiceSorter {
    private let models: URL
    private var manager: OfflineDiarizerManager?

    /// `models`: the folder that holds `speaker-diarization`.
    public init(models: URL) { self.models = models }

    public func stretches(in sound: [Int16]) async throws -> [VoiceStretch] {
        // It only changes while it is made, so the actor may lend it out.
        nonisolated(unsafe) let manager = try await loaded()
        let result = try await manager.process(audio: Sound.floats(sound))
        return result.segments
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

    private func loaded() async throws -> OfflineDiarizerManager {
        if let manager { return manager }
        ModelHub.offlineMode = true
        let fresh = OfflineDiarizerManager(config: Self.config)
        fresh.initialize(models: try await OfflineDiarizerModels.load(from: models))
        manager = fresh
        return fresh
    }
}
