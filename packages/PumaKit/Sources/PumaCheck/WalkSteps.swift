#if os(macOS)
import AppKit
import PumaCore
import PumaUI
extension Walk {
    func notch() async {
        app.preferences.place = .notch
        await pause(0.5)
        check("in the notch the two glyphs stand beside the camera", app.island.wings == .rest)
        picture("40-notch-rest")
        await openAndClose("41-notch-choices")
        await pointAtEach("41-notch")
        app.island.point(isInside: false)
        await pause(0.4)
        check("it is gone at once", app.island.wings == .rest)
        click(.microphone)
        await startAndCancel("42-notch-dictating")
        app.island.show(.call(.init(title: "Weekly design call", when: "Now")))
        await pause(1.2)
        picture("43-notch-call")
        await microphoneCard("44-notch-microphone")
        app.preferences.place = .side
        await pause(0.5)
    }

    func side() async {
        let before = pillFrame
        check("the pill stands at the left, in the middle", app.side == .left && abs(before.midY - (NSScreen.main?.visibleFrame.midY ?? 0)) < 2)
        picture("01-rest")
        app.island.point(isInside: true)
        await pause(0.4)
        await drag(across: 0, up: 120)
        check("it can be dragged along the side", abs(pillFrame.minY - before.minY - 120) < 15 && pillFrame.minX == before.minX)
        check("and a drag is not a click", app.recorder.mode == .idle)
        await drag(across: (NSScreen.main?.frame.width ?? 0) - 60, up: 0)
        check("and to the other side", app.side == .right && pillFrame.maxX == NSScreen.main?.visibleFrame.maxX)
        await pause(0.4)
        picture("12-right")
        app.island.show(.stopped)
        await pause(0.6)
        picture("13-right-card")
        await microphoneCard("14-right-microphone")
        app.preferences.drop(at: .left, height: 0.5)
        app.island.point(isInside: false)
        await pause(1)
    }

    private func microphoneCard(_ name: String) async {
        app.island.show(.microphone(NewMicrophone(MicrophoneChoice(id: "phones", name: "Studio headphones", link: .bluetooth), before: nil)))
        await pause(4)
        picture(name)
        app.island.closeCard()
    }

    private func openAndClose(_ name: String) async {
        app.island.point(isInside: true)
        // Caught on the way: the buttons still growing out of the mark.
        await pause(0.06)
        picture(name + "-opening", caught: .onTheWay)
        await pause(1.14)
        check("the pointer opens the choices", app.island.panel == .choices)
        picture(name)
        app.island.point(isInside: false)
        await pause(1.2)
        check("and they fold away", app.island.wings == .rest)
    }

    private func startAndCancel(_ name: String) async {
        await pause(0.3)
        check("a click on the microphone starts a dictation", app.recorder.mode == .dictating)
        await pause(1.5)
        picture(name)
        app.island.point(isInside: true)
        await pause(1)
        picture(name + "-pointed")
        app.island.point(isInside: false)
        click(.cancel)
        await pause(0.2)
        check("a click on the cross drops it", app.recorder.mode == .idle && app.notes.saved.isEmpty)
        await pause(0.6)
    }

    func dictation() async {
        await openAndClose("02-choices")
        app.island.point(isInside: true)
        await pause(0.5)
        click(.microphone)
        await startAndCancel("03-dictating")
        keys.actions?.dictateDown()
        await pause(8)
        keys.actions?.dictateUp()
        await pause(0.1)
        // A short dictation can be read and saved within that tenth of a second.
        let finished = app.recorder.mode == .idle && app.notes.saved.count == 1
        check("letting go of the key finishes it", app.recorder.mode == .finishing || finished)
        picture("05-working")
        check("the dictation is written", await wait(10) { app.recorder.mode == .idle && app.notes.saved.count == 1 })
        let text = app.notes.saved.first?.text ?? ""
        print("  text: \(text)")
        check("the window of the pill keeps its size", pillFrame.height == 300)
        check("and is on the clipboard", text.count > 40 && board.string(forType: .string) == text)
        await pause(0.8)
        pictureOfToast("06-paste", "where Puma may not paste, a toast turns it on", titled: "Puma can't paste yet")
        await otherLanguage(than: app.notes.saved.first?.lang ?? "en")
    }

    private func otherLanguage(than spoken: String) async {
        let only = spoken == "nl" ? "en" : "nl"
        listen(for: [only])
        app.dictation.begin()
        await pause(6)
        app.dictation.finish()
        check("a language that is not chosen brings up a question", await wait(8) { app.island.card == .question(.add(language: spoken)) })
        check("and is still written down in that language", app.notes.saved.first?.lang == spoken && (app.notes.saved.first?.text.count ?? 0) > 20)
        await pause(3)
        picture("07-language")
        app.answer(.add(language: spoken), isYes: true)
        check("yes adds the language", app.preferences.languages == [only, spoken])
        listen(for: Language.usual)
    }

    /// Adds first: there is always at least one.
    private func listen(for codes: [String]) {
        for code in codes where !app.preferences.languages.contains(code) { app.preferences.toggle(language: code) }
        for code in app.preferences.languages where !codes.contains(code) { app.preferences.toggle(language: code) }
    }

    func meeting() async {
        let offer = IslandModel.CallOffer(title: "Weekly design call", when: "Now")
        app.island.show(.call(offer))
        await pause(1.2)
        picture("08-call")
        sounds.files = [.room: room, .call: call]
        app.accept(offer)
        check("accepting starts the notetaker and opens the note", app.recorder.mode == .noting && app.windows.isShown(.meeting))
        check("it records the room and the call", app.recorder.sides == [.room, .call])
        app.meeting.edit(thoughts: "Ask Anna about the pricing page")
        await pause(3)
        check("words that may change are marked", app.meeting.turns.last?.unsure.last ?? 0 > 0)
        picture("20-note-live", .meeting)
        app.windows.hide(.meeting)
        await pause(15)
        app.island.point(isInside: true)
        await pause(1.5)
        check("pointing at it shows what is said", app.island.panel == .talk)
        check("both sides show up live", Set(app.meeting.turns.map(\.who)) == ["You", "Them"])
        picture("09-talk")
        app.island.point(isInside: false)
        await pause(1)
        picture("10-noting")
        await afterCall()
    }

    private func afterCall() async {
        click(.stop)
        await pause(1)
        check("a click on the red square stops it and offers Resume", app.island.card == .stopped)
        picture("11-stopped")
        picture("21-finishing", .meeting)
        check("the note is finished", await wait(20) { app.meeting.phase == .done })
        check("and the voices are sorted", await wait(60) { app.meeting.step == nil })
        let note = app.meeting.note
        print("  meeting:\n\(note.text)")
        check("both sides are in the note, in the order they spoke", note.text.hasPrefix("You: ") && note.text.contains("\n\nThem: "))
        check("what was typed is kept with it", note.thoughts == "Ask Anna about the pricing page")
        check("nobody writes a summary before a choice is made", note.summary == nil && app.meeting.tab == .summary)
        await pause(0.4)
        picture("22-choose", .meeting)
        await summary()
        await resume(note)
    }

    private func summary() async {
        app.choose(.claude)
        check("choosing Claude, signed in already, connects it and makes it the writer", await wait(3) { app.preferences.writer == .claude })
        app.windows.hide(.library)
        await pause(0.9)
        check("the summary is written while you watch", !app.meeting.summaryDraft.isEmpty)
        picture("23-draft", .meeting)
        check("the summary is done", await wait(6) { app.meeting.note.summary != nil && app.meeting.step == nil })
        app.meetingTalk.ask("What did I promise?")
        check("a question gets an answer", await wait(3) { app.meetingTalk.answer.contains("Anna") })
        await pause(0.3)
        picture("24-summary", .meeting)
        app.meetingTalk.close()
    }

    private func resume(_ note: Note) async {
        sounds.files = [.room: room]
        app.notetaker.resume()
        check("Resume goes on with the same note", app.recorder.mode == .noting && app.meeting.note.id == note.id)
        await pause(7)
        app.notetaker.stop()
        check("and ends in one note", await wait(40) { app.meeting.phase == .done && app.meeting.step == nil })
        check("with both parts", app.meeting.note.text.count > note.text.count + 30 && app.meeting.note.seconds > note.seconds + 5)
        app.windows.hide(.meeting)
    }

    func twoVoices() async {
        let now = Date()
        calendar.show([MeetingEvent(id: "a", title: "Weekly design call", start: now.addingTimeInterval(-60), end: now.addingTimeInterval(990),
                                    guests: ["Bruno Costa", "Clara Weber"])])
        sounds.files = [.room: room, .call: two]
        app.notetaker.begin()
        check("the note is named after the meeting in the calendar", app.meeting.note.title == "Weekly design call")
        await pause(42)
        app.notetaker.stop()
        check("the voices are told apart", await wait(120) { app.meeting.phase == .done && app.meeting.step == nil })
        print("  voices:\n\(app.meeting.note.text)")
        check("two people on the call are two speakers", app.meeting.speakers == ["You", "Speaker 1", "Speaker 2"])
        app.meeting.tab = .transcript
        app.meeting.isAssigning = true
        await pause(0.5)
        picture("25-assign", .meeting)
        app.meeting.name(["You": "Sam Rivera", "Speaker 1": "Bruno Costa", "Speaker 2": "Clara Weber"])
        let note = app.meeting.note
        check("the names go into the transcript", note.text.contains("Bruno Costa: ") && !note.text.contains("Speaker"))
        check("and into the summary", note.summary?.contains("Bruno Costa thinks") == true)
        app.meeting.search = "pricing"
        await pause(0.8)
        picture("26-named", .meeting)
        app.windows.hide(.meeting)
    }

    func library() async {
        let now = Date()
        calendar.show([MeetingEvent(id: "b", title: "Planning with Clara", start: now.addingTimeInterval(90), end: now.addingTimeInterval(1_890),
                                    guests: ["Clara Weber"], link: URL(string: "https://meet.google.com/abc"))])
        app.openLibrary()
        await pause(0.6)
        picture("30-notetaker", .library)
        await insights("35-insights", alsoCounting: true)
        app.preferences.theme = .dark
        await insights("35-insights-dark")
        app.library.page = .home
        await pause(0.6)
        picture("31-home-dark", .library)
        linesUpWithTheWindowButtons(.library)
        app.library.settings = .general
        // Caught on the way: the page still dimming and Settings still rising.
        await pause(0.08)
        picture("32-settings-rising", .library, caught: .onTheWay)
        for page in LibraryModel.Settings.allCases {
            app.library.settings = page
            await pause(0.4)
            check("Settings \(page.rawValue) shows whole, with nothing to scroll", showsWhole(.library))
            picture("32-settings-\(page.rawValue)", .library)
        }
        await dropdowns()
        app.library.settings = .summaries
        app.connections.connect(.chatgpt)
        check("Codex shows its code and waits", await wait(3) { app.connections.step(.chatgpt).isWaiting })
        await pause(0.6)
        picture("33-connect-chatgpt", .library)
        app.connections.cancel(.chatgpt)
        check("Cancel stops it, and Claude stays the writer", app.connections.step(.chatgpt) == .cancelled && app.preferences.writer == .claude)
        signIn.logins[.claude] = .signedOut
        app.connections.refresh()
        check("A Claude signed out on this Mac says so", await wait(3) { app.connections.step(.claude) == .failed(.signedOut) })
        await pause(0.6)
        picture("34-claude-signed-out", .library)
        signIn.logins[.claude] = .signedIn(Account(plan: "Claude Pro", isOwnLogin: true))
        app.connections.refresh()
        check("and signed in again, it is connected again", await wait(3) { app.connections.isConnected(.claude) })
        app.library.settings = nil
        resize(.library, to: Metrics.libraryMinimum)
        app.library.settings = .general
        await pause(0.4)
        check("Settings makes a small window taller until General shows whole", showsWhole(.library))
        check("and the window still fits the screen", fitsScreen(.library))
        app.library.settings = nil
        if let note = app.notes.saved.first(where: { $0.kind == .notetaker }) { app.open(note) }
        await pause(0.5)
        picture("27-note-dark", .meeting)
    }

    /// The walk's own notes counted: on the way up, and after the count up has come to rest.
    private func insights(_ name: String, alsoCounting: Bool = false) async {
        app.library.page = .insights
        if alsoCounting {
            await pause(0.3)
            picture("\(name)-counting", .library, caught: .onTheWay)
        }
        await pause(1.2)
        picture(name, .library)
    }

    func loudspeaker() async {
        sounds.files = [.room: call, .call: call]
        app.notetaker.begin()
        await pause(22)
        // As the menu does it: quitting writes down what was said.
        await app.finishRecording()
        let echo = app.notes.saved.first?.text ?? ""
        print("  loudspeaker: \(echo)")
        check("a call on loudspeaker is written down once", echo.hasPrefix("Them: ") && !echo.contains("You:"))
    }
}
#endif
