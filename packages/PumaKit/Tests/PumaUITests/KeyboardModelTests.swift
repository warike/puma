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
        #expect(keyboard.dictation == .idle(readyUntil: nil))
        keyboard.tapMic()
        #expect(link.opened == 1)
        #expect(link.asks.isEmpty)
    }

    @Test func theBeatRepeatsTheLastAct() throws {
        let link = HandApp(), keyboard = KeyboardModel(link: link)
        link.say(.ready(until: .at(Date().addingTimeInterval(200))))
        keyboard.tapMic()
        link.say(.listening(id: try #require(link.asks.last?.id), levels: [], words: ""))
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
        // The ask is taken back, so Puma, opened, starts no dictation of it.
        #expect(link.asks.last?.act == .cancel)
        #expect(keyboard.dictation == .failed(.noAnswer))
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
        #expect(keyboard.dictation == .inserted(KeyboardDictation.Ask(id: id, readyUntil: .at(until))))
        #expect(!keyboard.dictation.isListening)
        keyboard.tapMic()
        #expect(link.asks.last?.act == .start && link.asks.last?.id != id)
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
        #expect(!keyboard.dictation.isListening)
        keyboard.tapMic()
        #expect(link.opened == 1)
        #expect(link.asks.last?.act == .finish)
    }

    /// ✓ before the app took the start does nothing: the start stays the keyboard's ask, so the dictation still begins.
    @Test func theTickBeforeTheAppListensKeepsTheStart() {
        let link = HandApp(), keyboard = KeyboardModel(link: link)
        link.say(.ready(until: .at(Date().addingTimeInterval(200))))
        keyboard.tapMic()
        keyboard.finish()
        #expect(link.asks.last?.act == .start)
        #expect(keyboard.dictation.isListening && keyboard.dictation.open?.act == .start)
    }

    @Test func readyShowsItsEnd() {
        let link = HandApp(), keyboard = KeyboardModel(link: link), end = Date().addingTimeInterval(200)
        link.say(.ready(until: .at(end)))
        #expect(keyboard.dictation == .idle(readyUntil: .at(end)))
    }

    /// The keyboard went away with an ask open: it takes it back, saying it is gone, and the app ends the dictation.
    @Test func theKeyboardGoingAwayTakesItsAskBack() throws {
        let link = HandApp(), keyboard = KeyboardModel(link: link), until = Date().addingTimeInterval(200)
        link.say(.ready(until: .at(until)))
        keyboard.tapMic()
        let id = try #require(link.asks.last?.id)
        link.say(.listening(id: id, levels: [0.4], words: "Move the"))
        keyboard.show(false)
        #expect(link.asks.last == KeyboardAsk(id: id, act: .cancel, isShowing: false, beat: try #require(link.asks.last?.beat)))
        #expect(keyboard.dictation == .idle(readyUntil: .at(until)))
    }

    /// Puma opens its microphone: the keyboard says it is getting ready, and a tap meanwhile starts and opens nothing.
    @Test func gettingReadyFollowsTheAppsAnswer() {
        let link = HandApp(), keyboard = KeyboardModel(link: link), until = Date().addingTimeInterval(200)
        link.say(.gettingReady)
        #expect(keyboard.dictation == .gettingReady)
        keyboard.tapMic()
        #expect(link.asks.isEmpty && link.opened == 0)
        link.say(.ready(until: .at(until)))
        #expect(keyboard.dictation == .idle(readyUntil: .at(until)))
    }

    @Test func theListeningSurfaceShowsTheWordsAndTheMicrophone() throws {
        let link = HandApp(), keyboard = KeyboardModel(link: link)
        link.say(.ready(until: .at(Date().addingTimeInterval(200))))
        keyboard.tapMic()
        #expect(keyboard.dictation.isListening && keyboard.dictation.heard.words.isEmpty)
        link.say(.listening(id: try #require(link.asks.last?.id), levels: [0.4], words: "Move the", microphone: "ACME Microphone"))
        #expect(keyboard.dictation.heard == KeyboardDictation.Heard(words: "Move the", levels: [0.4], microphone: "ACME Microphone"))
        keyboard.finish()
        #expect(keyboard.dictation.heard.words == "Move the" && keyboard.dictation.open?.act == .finish)
    }

    @Test func theMarkOpensPumaOnItsNotes() {
        let link = HandApp(), keyboard = KeyboardModel(link: link)
        var opened = 0
        keyboard.onOpenPuma = { opened += 1 }
        keyboard.openPuma()
        #expect(opened == 1 && link.opened == 0)
    }
}
