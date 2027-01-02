import Foundation
import PumaCore
import PumaMocks
@testable import PumaUI
import Testing

/// The keyboard's side: one text, once, only for its own ask; a closed app is opened, not waited for.
@MainActor @Suite struct KeyboardModelTests {
    @Test func theTextForItsAskGoesInOnce() {
        let link = HandApp(), keyboard = KeyboardModel(link: link)
        var inserted: [String] = []
        keyboard.onInsert = { inserted.append($0) }
        link.say(.ready(until: .at(Date().addingTimeInterval(200))))
        keyboard.tapMic()
        let id = try! #require(link.asks.last?.id)
        link.say(.text(id: id, "Move the design review."))
        link.say(.text(id: id, "Move the design review."))
        #expect(inserted == ["Move the design review."])
        #expect(link.asks.last?.inserted == id)
    }

    @Test func aTextForAnotherAskIsLeftAlone() {
        let link = HandApp(), keyboard = KeyboardModel(link: link)
        var inserted: [String] = []
        keyboard.onInsert = { inserted.append($0) }
        link.say(.ready(until: .at(Date().addingTimeInterval(200))))
        keyboard.tapMic()
        link.say(.text(id: UUID(), "Someone else's words."))
        #expect(inserted.isEmpty)
    }

    @Test func aClosedAppIsOpened() {
        let link = HandApp(), keyboard = KeyboardModel(link: link)
        link.say(.ready(until: .at(Date().addingTimeInterval(200))), beat: Date().addingTimeInterval(-6))
        #expect(keyboard.state == .closed)
        keyboard.tapMic()
        #expect(link.opened == 1)
        #expect(link.asks.isEmpty)
    }

    @Test func theBeatRepeatsTheLastAct() {
        let link = HandApp(), keyboard = KeyboardModel(link: link)
        link.say(.ready(until: .at(Date().addingTimeInterval(200))))
        keyboard.tapMic()
        keyboard.finish()
        keyboard.beat()
        #expect(link.asks.last?.act == .finish)
    }

    @Test func aSecondTapStartsNothing() {
        let link = HandApp(), keyboard = KeyboardModel(link: link)
        link.say(.ready(until: .at(Date().addingTimeInterval(200))))
        keyboard.tapMic()
        keyboard.tapMic()
        #expect(Set(link.asks.map(\.id)).count == 1)
    }

    @Test func noAnswerOpensTheApp() async {
        let link = HandApp(), time = DrivenTime(), keyboard = KeyboardModel(link: link, time: time.time), now = time.time.now()
        link.say(.ready(until: .at(now.addingTimeInterval(200))), beat: now)
        keyboard.tapMic()
        #expect(link.opened == 0)
        await keyboard.waiting?.value
        #expect(link.opened == 1)
        #expect(time.seconds == Link.askPatience)
    }

    @Test func anAnswerInTimeOpensNothing() async throws {
        let link = HandApp(), time = DrivenTime(), keyboard = KeyboardModel(link: link, time: time.time), now = time.time.now()
        link.say(.ready(until: .at(now.addingTimeInterval(200))), beat: now)
        keyboard.tapMic()
        link.say(.listening(id: try #require(link.asks.last?.id), levels: [], words: ""), beat: now)
        await keyboard.waiting?.value
        #expect(link.opened == 0)
        #expect(time.seconds == Link.askPatience)
    }

    @Test func aClosedAnswerEndsTheAsk() {
        let link = HandApp(), keyboard = KeyboardModel(link: link)
        link.say(.ready(until: .at(Date().addingTimeInterval(200))))
        keyboard.tapMic()
        link.say(.closed(.noMicrophone))
        let asked = link.asks.count
        keyboard.beat()
        #expect(link.asks.count == asked)
    }

    @Test func readyAfterTheTickFreesTheMic() throws {
        let link = HandApp(), keyboard = KeyboardModel(link: link), until = Date().addingTimeInterval(200)
        link.say(.ready(until: .at(until)))
        keyboard.tapMic()
        let first = try #require(link.asks.last?.id)
        link.say(.listening(id: first, levels: [], words: ""))
        keyboard.finish()
        link.say(.ready(until: .at(until)))
        keyboard.tapMic()
        #expect(link.asks.last?.act == .start)
        #expect(link.asks.last?.id != first)
    }

    @Test func anOldReadyDoesNotDropAFreshTap() {
        let link = HandApp(), keyboard = KeyboardModel(link: link), until = Date().addingTimeInterval(200)
        link.say(.ready(until: .at(until)))
        keyboard.tapMic()
        link.say(.ready(until: .at(until)))
        let asked = link.asks.count
        keyboard.beat()
        #expect(link.asks.count == asked + 1)
    }

    @Test func theTextInShowsTheMicAtOnce() throws {
        let link = HandApp(), keyboard = KeyboardModel(link: link), until = Date().addingTimeInterval(200)
        link.say(.ready(until: .at(until)))
        keyboard.tapMic()
        let id = try #require(link.asks.last?.id)
        link.say(.listening(id: id, levels: [0.4], words: "Move the design review."))
        link.say(.text(id: id, "Move the design review."))
        #expect(keyboard.state == .ready(until: .at(until)))
    }

    /// The app's ready time ended while the words were written down: the keyboard makes up none of its own, so a tap
    /// opens Puma instead of promising a dictation the app cannot start.
    @Test func theTextInAfterTheReadyTimeShowsPumaClosed() async throws {
        let link = HandApp(), clock = DrivenTime(), keyboard = KeyboardModel(link: link, time: clock.time)
        let until = clock.time.now().addingTimeInterval(Link.ready)
        link.say(.ready(until: .at(until)), beat: clock.time.now())
        keyboard.tapMic()
        let id = try #require(link.asks.last?.id)
        link.say(.listening(id: id, levels: [0.4], words: "Move the design review."), beat: clock.time.now())
        await clock.time.pause(Link.ready + 1)
        link.say(.text(id: id, "Move the design review."), beat: clock.time.now())
        #expect(keyboard.state == .closed)
    }

    /// The pill's time counts from when the app first said it listens, by the keyboard's own clock, not from each beat.
    @Test func theListeningTimeBeginsOnceByTheKeyboardsClock() async throws {
        let link = HandApp(), clock = DrivenTime(), keyboard = KeyboardModel(link: link, time: clock.time)
        link.say(.ready(until: .at(clock.time.now().addingTimeInterval(Link.ready))), beat: clock.time.now())
        await clock.time.pause(1)
        let began = clock.time.now()
        keyboard.tapMic()
        let id = try #require(link.asks.last?.id)
        // The line was written a second before the keyboard reads it: the time is the keyboard's, not the line's.
        link.say(.listening(id: id, levels: [0.4], words: "Move the"), beat: began.addingTimeInterval(-1))
        #expect(keyboard.state == .listening(levels: [0.4], words: "Move the", since: began))
        await clock.time.pause(Double(Link.beat.components.seconds))
        link.say(.listening(id: id, levels: [0.6], words: "Move the design review."), beat: clock.time.now())
        #expect(keyboard.state == .listening(levels: [0.6], words: "Move the design review.", since: began))
    }

    @Test func readyShowsItsEnd() {
        let link = HandApp(), keyboard = KeyboardModel(link: link), end = Date().addingTimeInterval(200)
        link.say(.ready(until: .at(end)))
        #expect(keyboard.state == .ready(until: .at(end)))
    }
}
