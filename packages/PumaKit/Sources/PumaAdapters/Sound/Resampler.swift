import AVFoundation
import PumaCore

/// Turns buffers of any format into the app's own. One source calls it, on that source's audio `queue`, which guards
/// the converter's state.
final class Resampler: @unchecked Sendable {
    private let target: AVAudioFormat
    private let converter: AVAudioConverter

    init?(from format: AVAudioFormat) {
        guard format.sampleRate > 0, format.channelCount > 0,
              let target = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: Double(Sound.rate), channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: format, to: target) else { return nil }
        converter.downmix = format.channelCount == 2
        self.target = target
        self.converter = converter
    }

    /// `isLast`: nothing follows, so give what the converter still holds too.
    func callAsFunction(_ buffer: AVAudioPCMBuffer, isLast: Bool = false) -> [Float] {
        let ratio = target.sampleRate / converter.inputFormat.sampleRate
        let room = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + (isLast ? 1_024 : 32)
        guard let out = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: room) else { return [] }
        nonisolated(unsafe) var next: AVAudioPCMBuffer? = buffer
        converter.convert(to: out, error: nil) { _, status in
            defer { next = nil }
            status.pointee = next != nil ? .haveData : isLast ? .endOfStream : .noDataNow
            return next
        }
        guard let samples = out.floatChannelData?[0] else { return [] }
        return Array(UnsafeBufferPointer(start: samples, count: Int(out.frameLength)))
    }
}

extension Date {
    /// When the first frame of a buffer was heard: its host time on the audio clock, or, without one, its arrival less
    /// its length.
    init(heard hostTime: UInt64?, frames: AVAudioFrameCount, rate: Double) {
        guard let hostTime else {
            self.init(timeIntervalSinceNow: -Double(frames) / rate)
            return
        }
        let now = mach_absolute_time()
        let ago = hostTime <= now ? AVAudioTime.seconds(forHostTime: now - hostTime) : -AVAudioTime.seconds(forHostTime: hostTime - now)
        self.init(timeIntervalSinceNow: -ago)
    }
}

/// A recording on disk, read whole.
public enum SoundFile {
    public static func read(_ url: URL) throws -> [Float] {
        let file = try AVAudioFile(forReading: url)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              let resample = Resampler(from: file.processingFormat) else { return [] }
        try file.read(into: buffer)
        return resample(buffer, isLast: true)
    }
}
