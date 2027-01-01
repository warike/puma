import FluidAudio
import Foundation
@testable import PumaAdapters
import Testing

/// The voice windows of a long call are kept until it ends: a frame's weights, ones and zeros for each voice, are
/// kept once for each different one, not once for each frame.
@Suite struct SharedFramesTests {
    /// A window as `VoiceSorting.features(of:)` packs it, with `frames` its weights.
    private func packed(_ frames: [[Float]]) throws -> Data {
        let segmentation: [String: Any] = ["logProbs": [Any](), "speakerWeights": [frames], "numChunks": 1, "numFrames": frames.count,
                                           "numSpeakers": 3, "chunkOffsets": [0.0], "frameDuration": 0.017]
        let window: [String: Any] = ["formatVersion": DiarizationFeatures.currentFormatVersion, "configurationKey": "invented",
                                     "segmentation": segmentation, "timedEmbeddings": [Any]()]
        return try PropertyListSerialization.data(fromPropertyList: window, format: .binary, options: 0)
    }

    private func place(_ frame: [Float]) -> Int { frame.withUnsafeBufferPointer { Int(bitPattern: $0.baseAddress) } }

    @Test func framesWithTheSameWeightsAreOneArray() throws {
        let one = try packed([[1, 0, 0], [0, 0, 0], [1, 0, 0], [0, 1, 1]]), two = try packed([[0, 0, 0], [0, 1, 1]])
        var frames = SharedFrames()
        let first = try frames.unpack(one), second = try frames.unpack(two)
        #expect(try first.segmentation.speakerWeights == PropertyListDecoder().decode(DiarizationFeatures.self, from: one).segmentation.speakerWeights)
        #expect(second.segmentation.speakerWeights == [[[0, 0, 0], [0, 1, 1]]])
        let all = (first.segmentation.speakerWeights + second.segmentation.speakerWeights).flatMap { $0 }
        #expect(Set(all.map(place)).count == 3)
    }
}
