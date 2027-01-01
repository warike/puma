import AVFoundation
import Foundation
@testable import PumaAdapters
import PumaCore
import Testing

/// Sound keeps its place by when it was heard, not by when it arrived: a busy Mac holds sound back, and a reader
/// that took that for a gap put silence into the first word of a call.
@Suite struct SoundClockTests {
    /// Without models it keeps the sound and reads no words, which is all these need.
    private let engine = SpeechEngine(models: URL(fileURLWithPath: "/nowhere"))
    private let tenth = Sound.rate / 10

    /// Ten tenths of a second, each a little louder than the one before, so that a tenth out of place shows.
    private func tenths(_ range: Range<Int>) -> [[Float]] { range.map { [Float](repeating: Float($0 + 1) / 100, count: tenth) } }

    /// The sound as the reader placed it, which its ear hears the same as the accurate pass reads it.
    private func heard(_ pushes: [(sound: [Float], at: Double)], began: Date) async -> [Int16] {
        let ear = KeptEar(), reader = engine.reader(for: Listening(languages: ["en"], last: "en", began: began, purpose: .call), ear: ear) { _ in }
        for push in pushes { reader.push(push.sound, heardAt: began + push.at) }
        let seconds = await reader.finish().seconds
        #expect(seconds == Sound.seconds(ear.sound.count))
        return ear.sound
    }

    @Test func soundThatArrivesLateButWholeGetsNoSilence() async {
        // All of it arrives two seconds after it was heard, as when the Mac was busy.
        let began = Date(timeIntervalSinceNow: -2), sound = tenths(0..<10)
        let heard = await heard(sound.enumerated().map { ($1, Double($0) / 10) }, began: began)
        #expect(heard == Sound.samples(sound.flatMap(\.self)))
    }

    @Test func soundThatWasDroppedLeavesSilenceAsLongAsIt() async {
        // Half a second was never heard, as when a headset is put on.
        let began = Date(timeIntervalSinceNow: -2), first = tenths(0..<5), then = tenths(5..<10)
        let pushes = first.enumerated().map { ($1, Double($0) / 10) } + then.enumerated().map { ($1, 1 + Double($0) / 10) }
        let heard = await heard(pushes, began: began)
        #expect(heard == Sound.samples(first.flatMap(\.self) + [Float](repeating: 0, count: Sound.rate / 2) + then.flatMap(\.self)))
    }

    @Test func theVoicesAndTheAccuratePassHearTheSoundWhereItWasHeard() async {
        // What the reader keeps is what the accurate pass reads while it records; the ear hears the same, gaps included.
        let began = Date(timeIntervalSinceNow: -2), first = tenths(0..<3), then = tenths(3..<6)
        let pushes = first.enumerated().map { ($1, Double($0) / 10) } + then.enumerated().map { ($1, 0.8 + Double($0) / 10) }
        let heard = await heard(pushes, began: began)
        #expect(heard == Sound.samples(first.flatMap(\.self) + [Float](repeating: 0, count: Sound.rate / 2) + then.flatMap(\.self)))
    }

    @Test func aMicrophoneThatStartsLateStartsWithSilence() async {
        let began = Date(timeIntervalSinceNow: -2), sound = tenths(0..<3)
        let heard = await heard(sound.enumerated().map { ($1, 0.4 + Double($0) / 10) }, began: began)
        #expect(heard == Sound.samples([Float](repeating: 0, count: Sound.rate * 4 / 10) + sound.flatMap(\.self)))
    }

    @Test func aBufferIsHeardWhenTheAudioClockSaysSo() {
        // Between the clock read before and the one after, however long the Mac took in between.
        let second = AVAudioTime.hostTime(forSeconds: 1), margin = 0.001
        var before = Date()
        let hosted = Date(heard: mach_absolute_time() - second, frames: 4_800, rate: 48_000)
        var after = Date()
        #expect(hosted >= before - 1 - margin && hosted <= after - 1 + margin)
        before = Date()
        let arrived = Date(heard: nil, frames: 4_800, rate: 48_000)
        after = Date()
        #expect(arrived >= before - 0.1 - margin && arrived <= after - 0.1 + margin)
    }
}

/// Keeps what it hears. `lock` guards it.
private final class KeptEar: VoiceEar, @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [Int16] = []
    var sound: [Int16] { lock.withLock { kept } }
    func hear(_ sound: [Int16]) { lock.withLock { kept += sound } }
}
