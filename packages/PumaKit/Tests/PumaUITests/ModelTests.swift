import Foundation
import PumaCore
import PumaMocks
@testable import PumaUI
import Testing

@MainActor @Suite struct AfterCallTests {
    @Test func nobodyWritesASummaryBeforeAChoice() async {
        let bench = await Bench()
        #expect(await bench.meet()?.summary == nil)
        #expect(bench.app.meeting.tab == .summary)
        bench.app.choose(.claude)
        #expect(await bench.settle { bench.store.all().first?.summary == "The page is ready." })
        #expect(bench.store.all().first?.title == "Pricing")
    }

    @Test func aDeletedNoteStaysDeleted() async {
        let bench = await Bench()
        guard let note = await bench.meet() else { return #expect(Bool(false), "no note") }
        bench.app.preferences.choose(.claude)
        bench.app.after.summarize(note.id)
        bench.app.delete(note.id)
        bench.app.meeting.edit(title: "Back again")
        try? await Task.sleep(for: .milliseconds(50))
        #expect(bench.store.notes.isEmpty)
        #expect(bench.app.after.work.isEmpty)
    }

    @Test func aMeetingBeingRecordedIsNotDeleted() async {
        let bench = await Bench()
        bench.app.notetaker.begin()
        bench.app.delete(bench.app.meeting.note.id)
        #expect(bench.app.meeting.phase == .recording)
    }

    @Test func namesGoIntoTheNoteAndAreRemembered() async {
        let bench = await Bench()
        _ = await bench.meet()
        let who = bench.app.meeting.speakers.first ?? ""
        bench.app.meeting.name([who: "Bruno Costa"])
        #expect(bench.app.meeting.transcript.hasPrefix("Bruno Costa: "))
        #expect(bench.app.preferences.people == ["Bruno Costa"])
    }

    @Test func aQuestionWaitsForAWriter() async {
        let bench = await Bench(notes: [NothingToReadTests.note(NothingToReadTests.enough, title: "Studio")])
        bench.app.libraryTalk.ask("What did I promise?")
        #expect(bench.app.libraryTalk.answer.isEmpty)
        bench.app.choose(.claude)
        #expect(await bench.settle { bench.app.libraryTalk.answer.contains("Anna") })
    }

    @Test func aLibraryTooBigToSendIsSearchedWithMeaning() async {
        let notes = (0..<60).map { index in
            var note = NothingToReadTests.note(NothingToReadTests.enough, title: "Meeting \(index)")
            note.date = Date(timeIntervalSinceReferenceDate: 820_000_000 - Double(index) * 86_400)
            note.summary = index == 50 ? "The greenhouse heater broke again." : String(repeating: "Notes on the paint plan. ", count: 120)
            return note
        }
        let bench = await Bench(notes: notes, meaning: ScriptedMeaning([notes[50].id: 0.8]))
        bench.app.choose(.claude)
        bench.app.libraryTalk.ask("¿Qué pasó con la calefacción?")
        #expect(await bench.settle { !bench.app.libraryTalk.answer.isEmpty })
        let sent = bench.writing.tasks.last?.task.material.text ?? ""
        #expect(sent.contains("The greenhouse heater broke again."))
        #expect(sent.contains("- \(Material.line(notes[59]))"))
    }
}

@MainActor @Suite struct SideTests {
    @Test func thePillIsTheUsualPlaceAndTheNotchAChoice() async {
        let bench = await Bench()
        #expect(bench.app.preferences.place == .side)
        #expect(bench.app.side == .left)
        bench.app.preferences.drop(at: .right, height: 3)
        #expect(bench.app.side == .right)
        #expect(bench.app.preferences.height == 1)
    }

    @Test func whatIsBlackTakesAClickAndTheRestDoesNot() {
        let areas = { (wings: IslandModel.Wings, panel: IslandModel.Panel) in SideLayout.areas(wings: wings, panel: panel) }
        let room = CGRect(x: 0, y: -Metrics.Side.window.height / 2, width: Metrics.Side.window.width, height: Metrics.Side.window.height)
        for wings in [IslandModel.Wings.none, .rest, .dictating, .noting, .working] {
            for panel in [IslandModel.Panel.none, .choices, .talk, .card(.stopped), .card(.question(.add(language: "nl"))), .card(Bench.microphoneCard)] {
                #expect(areas(wings, panel).allSatisfy(room.contains))
            }
        }
        #expect(areas(.none, .choices).contains { $0.contains(CGPoint(x: 21, y: -32)) })
        #expect(!areas(.rest, .none).contains { $0.contains(CGPoint(x: 100, y: 0)) })
        #expect(areas(.noting, .talk).count == 2)
    }
}

@MainActor @Suite struct IslandTests {
    @Test func thePointerOpensTheChoicesAndLeavesAMomentToComeBack() async {
        let bench = await Bench()
        #expect(bench.app.island.wings == .rest)
        bench.app.island.point(isInside: true)
        #expect(bench.app.island.panel == .choices)
        bench.app.island.point(isInside: false)
        #expect(bench.app.island.panel == .choices)
        #expect(await bench.settle { bench.app.island.panel == .none })
    }

    @Test func aCallIsOfferedOnlyWhenNothingIsRecorded() async {
        let bench = await Bench()
        bench.app.callStarted()
        #expect(bench.app.island.card == .call(.init(title: "Meeting detected", when: "Now")))
        bench.app.accept(.init(title: "Meeting detected", when: "Now"))
        #expect(bench.app.recorder.mode == .noting)
        bench.app.callStarted()
        #expect(bench.app.island.card == nil)
    }

    @Test func anAppInACallForTwoSecondsIsOffered() async {
        let bench = await Bench(calls: [AppSound(pid: 7, usesMicrophone: true, plays: true)])
        #expect(bench.app.island.card == nil)
        #expect(await bench.settle { bench.app.island.card == .call(.init(title: "Meeting detected", when: "Now")) })
    }

    @Test func aMeetingThatIsAboutToStartIsAnnouncedOnce() async {
        let bench = await Bench()
        let start = Date().addingTimeInterval(90), link = URL(string: "https://meet.google.com/abc")
        bench.calendar.show([MeetingEvent(id: "b", title: "Planning", start: start, end: start.addingTimeInterval(900), link: link)])
        bench.app.agenda.check(at: Date())
        #expect(bench.app.island.card == .call(.init(title: "Planning", when: "In 2 min", link: link)) || bench.app.island.card == .call(.init(title: "Planning", when: "In 1 min", link: link)))
        bench.app.island.closeCard()
        bench.app.agenda.check(at: Date())
        #expect(bench.app.island.card == nil)
    }

    @Test func dictatingShowsTheWordsOnlyWhenAsked() async {
        let bench = await Bench()
        bench.app.dictation.begin()
        #expect(bench.app.island.panel == .none)
        bench.app.preferences.liveText = true
        #expect(bench.app.island.panel == .none, "the moving bars say it listens; words come only once there are words")
        bench.sounds.sources[.room]?.play()
        #expect(await bench.settle { bench.app.island.panel == .words(Bench.said) })
        #expect(bench.app.recorder.levels.last ?? 0 > 0.5)
    }

    @Test func theNotetakerShowsWhatIsSaidOnlyOnceSomethingIs() async {
        let bench = await Bench()
        bench.app.notetaker.begin()
        bench.app.windows.hide(.meeting)
        bench.app.island.point(isInside: true)
        #expect(bench.app.island.panel == .none)
        bench.app.meeting.edit(thoughts: NothingToReadTests.enough[0].sentences[0])
        #expect(bench.app.island.panel == .none, "what is typed is not shown beside the pill")
        bench.sounds.sources[.room]?.play()
        #expect(await bench.settle { bench.app.island.panel == .talk })
    }

    @Test func aResumedNoteShowsWhatWasSaidBeforeAtOnce() async {
        let bench = await Bench()
        _ = await bench.meet()
        bench.app.notetaker.resume()
        bench.app.windows.hide(.meeting)
        bench.app.island.point(isInside: true)
        #expect(bench.app.island.panel == .talk)
    }

    @Test func everyFormHasRoomForTheCamera() {
        let panels: [IslandModel.Panel] = [.none, .choices, .talk, .hint(key: "fn"), .words("a"), .toast(Toast(.plain, "a")), .toast(Toast(.warning, "a", line: "b")), .card(.stopped), .card(.question(.add(language: "it"))), .card(Bench.microphoneCard)]
        for notch in [160.0, 185, 210] {
            for panel in panels { #expect(IslandLayout.outline(wings: .noting, panel: panel, pointed: 0, notch: notch).content >= notch + 80) }
        }
    }

    @Test func aLongLineMakesItTaller() {
        let height = { (text: String) in IslandLayout.outline(wings: .none, panel: .words(text), pointed: 0, notch: 185).depth }
        #expect(height(String(repeating: "a", count: 120)) > height("Copied"))
    }
}

@Suite struct LiquidTests {
    private let rest = LiquidOutline(width: 258, depth: 35, softness: 6, content: 265)
    private func open(at icon: Int) -> LiquidOutline {
        LiquidOutline(width: 236, depth: 66, softness: 12, content: 300, bump: 30, bumpAt: LiquidRow.place(of: icon, in: 4))
    }

    /// Frames until it is still, and the most that any measure went past where it was going.
    private func run(_ spring: inout LiquidSpring, _ look: (LiquidSpring) -> Void = { _ in }) -> Int {
        var frames = 0
        while !spring.isSettled, frames < 600 {
            spring.advance(by: 1.0 / 60)
            look(spring)
            frames += 1
        }
        return frames
    }

    @Test func itSwingsOpenAndComesToRest() {
        var spring = LiquidSpring(rest), deepest = 0.0
        spring.aim(at: open(at: 0))
        let frames = run(&spring) { deepest = max(deepest, $0.now[1]) }
        #expect(deepest > 67, "it hangs through before it is still")
        #expect(spring.now == spring.target && frames < 120, "still within two seconds")
    }

    @Test func itShutsAtOnce() {
        var spring = LiquidSpring(open(at: 3))
        spring.aim(at: rest)
        #expect(run(&spring) <= 24, "gone within four tenths of a second")
    }

    @Test func theBumpSlidesToTheNextIcon() {
        var spring = LiquidSpring(open(at: 0)), places: [Double] = []
        #expect(spring.depth(at: -75) > spring.depth(at: 75) + 20)
        spring.aim(at: open(at: 3))
        _ = run(&spring) { places.append($0.now[4]) }
        #expect(places.contains { abs($0) < 20 }, "it passes the middle")
        #expect(spring.depth(at: 75) > spring.depth(at: -75) + 20)
        #expect(spring.focus(at: 75) > 0.99 && spring.focus(at: -75) < 0.01)
    }

    @Test func itRunsOutAlongTheEdge() {
        let outline = open(at: 1), bounds = LiquidShape(spring: LiquidSpring(outline)).path(in: CGRect(x: 0, y: 0, width: 680, height: 320)).boundingRect
        #expect(bounds.minY == 0 && bounds.width == 680 && bounds.height > 90 && bounds.height < 100)
        #expect(outline.depth(at: 0) > 60 && outline.depth(at: 250) < 1)
    }

    @Test func thePointerFindsTheNearestIcon() {
        #expect([-300.0, -75, -30, 20, 75, 300].map { LiquidRow.icon(at: $0, in: 4) } == [0, 0, 1, 2, 3, 3])
    }
}

@MainActor @Suite struct PreferencesTests {
    @Test func choicesComeBackAfterARestart() {
        let suite = "tech.warike.puma.tests.\(UUID().uuidString)", store = UserDefaults(suiteName: suite) ?? .standard
        defer { store.removePersistentDomain(forName: suite) }
        let first = Preferences(store: store, name: "Sam")
        #expect(first.writer == nil && !first.hasChosenWriter)
        first.choose(nil)
        first.toggle(language: "it")
        first.theme = .dark
        first.me = "Kim"
        let second = Preferences(store: store, name: "Sam")
        #expect(second.writer == nil && second.hasChosenWriter)
        #expect(second.languages == ["en", "es", "nl", "it"] && second.theme == .dark && second.me == "Kim")
    }

    @Test func thereIsAlwaysALanguage() {
        let suite = "tech.warike.puma.tests.\(UUID().uuidString)", store = UserDefaults(suiteName: suite) ?? .standard
        defer { store.removePersistentDomain(forName: suite) }
        let preferences = Preferences(store: store, name: "Sam")
        Language.usual.forEach { preferences.toggle(language: $0) }
        #expect(preferences.languages.count == 1)
    }
}

@MainActor @Suite struct ComponentTests {
    @Test func aSummaryIsHeadingsBulletsAndText() {
        #expect(MarkdownText.lines(of: "## Design\n- One\n  - Two\nText") == [.heading("Design"), .bullet("One", depth: 0), .bullet("Two", depth: 2), .text("Text")])
    }

    @Test func aClockShowsHoursWhenThereAreAny() {
        #expect(65.0.clock == "1:05")
        #expect(3_725.0.clock == "1:02:05")
    }
}
