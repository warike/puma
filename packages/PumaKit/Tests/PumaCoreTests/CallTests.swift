import Foundation
import PumaCore
import Testing

@Suite struct CallDetectorTests {
    private let call = [AppSound(pid: 7, usesMicrophone: true, plays: true)]
    private let muted = [AppSound(pid: 7, usesMicrophone: false, plays: true)]
    private let start = ContinuousClock.now

    /// Looks at `apps` at each of `seconds`, and gives what it said.
    private func look(_ detector: inout CallDetector, at apps: [AppSound], _ seconds: [Double]) -> [CallDetector.News] {
        seconds.compactMap { detector.look(at: apps, at: start + .seconds($0)) }
    }

    @Test func oneCallIsNoticedOnceAfterTwoSeconds() {
        var detector = CallDetector()
        #expect(look(&detector, at: call, [0, 1.9]).isEmpty)
        #expect(detector.wake == start + .seconds(2), "it looks again when the two seconds are up")
        #expect(look(&detector, at: call, [2, 3, 60]) == [.started])
        #expect(detector.wake == nil, "a call that goes on needs no looking")
    }

    @Test func aShortSilenceDoesNotEndIt() {
        var detector = CallDetector()
        _ = look(&detector, at: call, [0, 2])
        #expect(look(&detector, at: [], [3, 12.9]).isEmpty)
        #expect(detector.wake == start + .seconds(13))
        #expect(look(&detector, at: [], [13]) == [.ended])
        #expect(detector.wake == nil, "with no app using sound nothing wakes")
        #expect(look(&detector, at: call, [20, 22]) == [.started], "the next call is noticed again")
    }

    @Test func soundAgainKeepsTheCall() {
        var detector = CallDetector()
        _ = look(&detector, at: call, [0, 2])
        _ = look(&detector, at: [], [3])
        #expect(look(&detector, at: call, [9]).isEmpty)
        #expect(detector.wake == nil)
        #expect(look(&detector, at: [], [14, 23.9]).isEmpty, "the silence counts from when it began again")
    }

    @Test func aMutedMinuteIsStillTheSameCall() {
        var detector = CallDetector()
        _ = look(&detector, at: call, [0, 2])
        #expect(look(&detector, at: muted, [3]).isEmpty)
        #expect(detector.wake == nil, "muted, nothing needs to look until it changes")
        #expect(look(&detector, at: call, [62.9]).isEmpty)
        _ = look(&detector, at: muted, [70])
        #expect(look(&detector, at: call, [130]) == [.started])
    }

    @Test func musicIsNoCall() {
        var detector = CallDetector()
        #expect(look(&detector, at: [AppSound(pid: 9, usesMicrophone: false, plays: true)], [0, 2, 4, 60]).isEmpty)
        #expect(detector.wake == nil)
    }

    @Test func anotherAppStartsItsOwnTwoSeconds() {
        var detector = CallDetector()
        _ = look(&detector, at: call, [0])
        #expect(look(&detector, at: [AppSound(pid: 8, usesMicrophone: true, plays: true)], [1, 2.5]).isEmpty)
        #expect(look(&detector, at: [AppSound(pid: 8, usesMicrophone: true, plays: true)], [3]) == [.started])
    }
}

@Suite struct MeetingEventTests {
    private let now = Date()

    private func event(_ id: String, starts: Double, lasts: Double = 1_800, guests: [String] = [], link: String? = nil) -> MeetingEvent {
        let start = now.addingTimeInterval(starts)
        return MeetingEvent(id: id, title: id, start: start, end: start.addingTimeInterval(lasts), guests: guests, link: link.flatMap(URL.init(string:)))
    }

    @Test func aMeetingWithOthersGoesBeforeYourOwnTime() {
        let events = [event("focus", starts: -60), event("team", starts: -300, guests: ["Anna Smit"])]
        #expect(MeetingEvent.current(in: events, at: now)?.id == "team")
        #expect(MeetingEvent.current(in: [event("later", starts: 3_600)], at: now) == nil)
    }

    @Test func onlyACallIsAnnounced() {
        #expect(event("call", starts: 90, link: "https://meet.google.com/abc").isSoon(at: now))
        #expect(!event("lunch", starts: 90).isSoon(at: now))
        #expect(!event("later", starts: 600, link: "https://meet.google.com/abc").isSoon(at: now))
    }

    @Test(arguments: [
        ("Room 4\nhttps://us02web.zoom.us/j/123?pwd=x, bring ideas", "us02web.zoom.us"),
        ("<https://teams.microsoft.com/l/meetup-join/1>", "teams.microsoft.com"),
        ("see https://example.com", nil),
        ("a site that only looks like it: https://notzoom.us/j/123", nil),
    ]) func linksToCallsAreFound(text: String, host: String?) {
        #expect(MeetingEvent.link(in: text)?.host() == host)
    }

    @Test func anAddressBecomesAName() {
        #expect(MeetingEvent.readable("anna.smit@example.com") == "Anna Smit")
        #expect(MeetingEvent.readable("Anna Smit") == "Anna Smit")
        #expect(MeetingEvent.readable("") == nil)
    }
}

@Suite struct DictationKeyTests {
    private let start = Date()
    private func later(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }

    @Test func holdingTheKeyFinishesOnRelease() {
        var key = DictationKey()
        #expect(key.down(isDictating: false, at: start) == .start)
        #expect(key.up(isDictating: true, at: later(2)) == .finish)
    }

    @Test func aTapKeepsDictatingAndASecondTapFinishes() {
        var key = DictationKey()
        #expect(key.down(isDictating: false, at: start) == .start)
        #expect(key.up(isDictating: true, at: later(0.1)) == nil)
        #expect(key.down(isDictating: true, at: later(3)) == nil)
        #expect(key.up(isDictating: true, at: later(3.1)) == .finish)
    }

    @Test func fnWithAnArrowUndoesOnlyWhatItDid() {
        var key = DictationKey()
        _ = key.down(isDictating: false, at: start)
        #expect(key.chord(at: later(0.2)) == .cancel)
        #expect(key.up(isDictating: false, at: later(0.3)) == nil)
        _ = key.down(isDictating: true, at: later(5))
        #expect(key.chord(at: later(5.1)) == nil)
        #expect(key.up(isDictating: true, at: later(5.2)) == nil)
    }
}
