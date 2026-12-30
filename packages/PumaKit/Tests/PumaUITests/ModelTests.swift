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
        let bench = await Bench()
        bench.app.libraryTalk.ask("What did I promise?")
        #expect(bench.app.libraryTalk.answer.isEmpty)
        bench.app.choose(.claude)
        #expect(await bench.settle { bench.app.libraryTalk.answer.contains("Anna") })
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
        #expect(bench.app.island.panel == .words("Listening…"))
        bench.sounds.sources[.room]?.play()
        #expect(await bench.settle { bench.app.island.panel == .words("Move the design review to Thursday at three and tell Anna.") })
        #expect(bench.app.recorder.levels.last ?? 0 > 0.5)
    }

    @Test func everyFormHasRoomForTheCamera() {
        let panels: [IslandModel.Panel] = [.none, .choices, .talk, .hint(key: "fn"), .words("a"), .notice("a"), .card(.stopped), .card(.question(.add(language: "it")))]
        for notch in [160.0, 185, 210] {
            for panel in panels { #expect(IslandLayout.outline(wings: .noting, panel: panel, notch: notch).width >= notch + 120) }
        }
    }

    @Test func aLongLineMakesItTaller() {
        let height = { (text: String) in IslandLayout.outline(wings: .none, panel: .notice(text), notch: 185).height }
        #expect(height(String(repeating: "a", count: 120)) > height("Copied"))
    }
}

@Suite struct LiquidTests {
    @Test func theShapeSwingsPastAndComesToRest() {
        var spring = LiquidSpring(LiquidOutline(width: 281, height: 40, radius: 14, flare: 14))
        spring.target = LiquidOutline(width: 348, height: 132, radius: 32, flare: 20).vector
        var tallest = 0.0, steps = 0
        while !spring.isSettled, steps < 600 {
            spring.advance(by: 1.0 / 60)
            tallest = max(tallest, spring.now[1])
            steps += 1
        }
        #expect(tallest > 134, "it hangs through before it is still")
        #expect(spring.now == spring.target)
        #expect(steps < 120, "still within two seconds")
    }

    @Test func itIsOneShapeFromTheTopEdge() {
        let spring = LiquidSpring(LiquidOutline(width: 300, height: 100, radius: 30, flare: 20))
        let bounds = LiquidShape(spring: spring).path(in: CGRect(x: 0, y: 0, width: 500, height: 300)).boundingRect
        #expect(abs(bounds.width - 340) < 1 && abs(bounds.height - 100) < 1 && bounds.minY == 0 && abs(bounds.midX - 250) < 0.01)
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
