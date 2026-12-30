import Foundation
import PumaCore
import Testing

@Suite struct CallDetectorTests {
    private let call = [AppSound(pid: 7, usesMicrophone: true, plays: true)]

    @Test func oneCallIsNoticedOnce() {
        var detector = CallDetector()
        #expect((0..<6).compactMap { _ in detector.look(at: call) } == [.started])
    }

    @Test func aShortSilenceDoesNotEndIt() {
        var detector = CallDetector()
        let news = ([call, call] + Array(repeating: [], count: 4)).compactMap { detector.look(at: $0) }
        #expect(news == [.started])
        #expect(detector.look(at: []) == .ended)
        #expect([call, call].compactMap { detector.look(at: $0) } == [.started], "the next call is noticed again")
    }

    @Test func aMutedMinuteIsStillTheSameCall() {
        var detector = CallDetector()
        let muted = [AppSound(pid: 7, usesMicrophone: false, plays: true)]
        _ = [call, call].map { detector.look(at: $0) }
        #expect((0..<29).compactMap { _ in detector.look(at: muted) }.isEmpty)
        #expect(detector.look(at: call) == nil)
        _ = (0..<30).map { _ in detector.look(at: muted) }
        #expect(detector.look(at: call) == .started)
    }

    @Test func musicIsNoCall() {
        var detector = CallDetector()
        #expect((0..<4).compactMap { _ in detector.look(at: [AppSound(pid: 9, usesMicrophone: false, plays: true)]) }.isEmpty)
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
