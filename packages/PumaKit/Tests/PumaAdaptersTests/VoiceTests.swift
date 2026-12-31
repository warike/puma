@testable import PumaAdapters
import Testing

/// The models read windows of a fixed length, so the last ones ask for sound past the end.
@Suite struct SamplesTests {
    @Test func pastTheEndIsSilence() throws {
        let samples = Samples(sound: [32_767, -32_767, 32_767])
        let read = { (offset: Int) in
            var window = [Float](repeating: 0, count: 4)
            try window.withUnsafeMutableBufferPointer { if let first = $0.baseAddress { try samples.copySamples(into: first, offset: offset, count: 4) } }
            return window
        }
        #expect(try read(0) == [1, -1, 1, 0])
        #expect(try read(2) == [1, 0, 0, 0])
        #expect(try read(3) == [0, 0, 0, 0])
        #expect(try read(9) == [0, 0, 0, 0])
    }
}
