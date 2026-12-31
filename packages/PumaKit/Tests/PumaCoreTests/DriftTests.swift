import Foundation
import PumaCore
import Testing

/// A source that loses a little now and then: each loss is too short to fill at once, but over a long call they add
/// up, and the side that lost them falls behind the other.
@Suite struct DriftTests {
    private static let tenth = Sound.rate / 10
    private let voice = [Float](repeating: 0.1, count: tenth), pause = [Float](repeating: 0, count: tenth)

    /// Two hours in tenths of a second: three seconds of voice, then half a second of pause. `losing`: a tenth of a
    /// second in the middle of every minute is never handed on. How far the end of the sound is from when it was
    /// heard, in seconds, and whether silence ever went into a voice.
    private func side(losing: Bool) -> (behind: Double, cut: Bool) {
        let began = Date(timeIntervalSinceReferenceDate: 0)
        var clock = Sound.Clock(began: began), placed = 0, cut = false
        for tenth in 0..<72_000 where !(losing && tenth % 600 == 300) {
            let chunk = tenth % 35 < 30 ? voice : pause
            // The audio clock wobbles by a millisecond or two.
            let gap = clock.place(chunk, heardAt: began + Double(tenth) / 10 + Double(tenth % 5 - 2) / 1_000)
            if gap.silence > 0, Sound.loudness(Array(chunk[..<gap.at])) > Sound.voice || Sound.loudness(Array(chunk[gap.at...])) > Sound.voice { cut = true }
            placed += gap.silence + chunk.count
        }
        return (7_200 - Sound.seconds(placed), cut)
    }

    @Test func eachSideKeepsTimeForTwoHours() {
        for losing in [false, true] {
            let side = side(losing: losing)
            #expect(abs(side.behind) < 0.25, "losing: \(losing), behind by \(side.behind) s")
            #expect(!side.cut)
        }
    }

    @Test func theSidesStayTogetherWhenOnlyOneLoses() {
        let room = side(losing: false), call = side(losing: true)
        #expect(abs(call.behind - room.behind) < 0.25, "room \(room.behind) s, call \(call.behind) s")
    }

    @Test func aGapLongerThanAQuarterIsFilledAtOnce() {
        let began = Date()
        var clock = Sound.Clock(began: began)
        #expect(clock.place(voice, heardAt: began + 2) == (2 * Sound.rate, 0))
        #expect(clock.place(voice, heardAt: began + 2.3).silence == 0)
        #expect(clock.place(voice, heardAt: began + 1).silence == 0)
    }
}
