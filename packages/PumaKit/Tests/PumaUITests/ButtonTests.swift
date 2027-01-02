#if os(macOS)
import AppKit
import PumaCore
import PumaMocks
@testable import PumaUI
import SwiftUI
import Testing

/// Presses every button of the real windows, unseen, and then every button that comes up after it. One that stops the app
/// stops the tests; the last line that was printed names it.
@MainActor @Suite(.serialized) struct ButtonTests {
    enum Place: String, CaseIterable, Sendable {
        case home, notetaker, insights, emptyInsights, pointedNote, emptyNotetaker, noAccount, writtenNote, noteWithoutSummary, chosenWriter, recording, finishing
        case shortNote, chosenBareNote
        case sideChoices, notchChoices, sideDictating, notchDictating, sideNoting, notchNoting, call, meetingSoon, stopped, keep, language, paste, microphone
        case settings, longMicrophone
        case noPaste, summaries, claudeWaiting, wrongCode, chatgptWaiting, toolMissing, noNetwork, connected
        case opening, tookTooLong, codeExpired, refused, signedOut, notChosen, macOff, macOffNote
        case shortcuts, shortcutListening, shortcutConflict, shortcutSaved
        case phoneNotes, phoneFreshNotes, phoneRecording, phoneDictation, phoneDictationReady, phoneSettings
        case keyboardReady, keyboardGettingReady, keyboardListening, keyboardWriting, keyboardEmail, keyboardDigits, keyboardBusy
        case phoneWelcomeMicrophone, phoneWelcomeKeyboard, phoneWelcomeFullAccess, phoneWelcomeTry
        case phoneNoteThoughts, phoneNoteTranscript, phoneNoteSummary, phoneSearchEmpty, phoneSearchResults, phoneSearchList
        case phoneBar, phoneMistake, phoneFolded, phoneAllSet, phoneMeetings, phoneToast
        case toastWindow, toastStack, notchToast, assigning, answer, homeSettings
    }

    /// Found, never pressed, and why.
    private static let unpressed = ["Share": "opens a panel of macOS over whatever is on the screen",
                                    "Copied": "a copy button for a moment after it copied, pressed under its own name"]
    /// Every button pressed so far, in any place, by what it was expected to do and whether it was turned on.
    private static var pressed: Set<Pressed> = []
    private struct Pressed: Hashable {
        let key: String, number: Int, isOn: Bool
    }

    /// Its line in the table: the one for the place, where the place makes it do something else, or the one for its name.
    /// A place's line is for what the place shows; what comes up later, like a window it opens, is what it is everywhere.
    private static func key(_ button: Button, shownBy place: Place?) -> String {
        guard let place, expected["\(place.rawValue): \(button.name)"] != nil else { return button.name }
        return "\(place.rawValue): \(button.name)"
    }

    @Test(arguments: Place.allCases) func everyButtonDoesWhatItsNameSays(in place: Place) async {
        // A board of this test's own: another run on the same Mac copying to a board of a fixed name would change it under a press.
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        Clipboard.board = board
        // How to get to each button: the ones to press before it. A button is pressed once in every place where it can do
        // something else: the first time it is found, again where the table has a line for that place, or where it is turned
        // off. Pressed again for every way to reach it, each place would walk through the whole app. So a state that shows
        // only behind a button pressed already, like the picker of writers while This Mac cannot write, is a place of its own.
        var ways: [[Button]] = [[]], here: Set<Button> = []
        while !ways.isEmpty {
            let way = ways.removeFirst(), stage = await Stage(place)
            for button in way.dropLast() { await stage.press(button) }
            if let last = way.last { await stage.check(last, Self.expected[Self.key(last, shownBy: way.count == 1 ? place : nil)]) }
            let off = stage.turnedOff()
            for button in stage.buttons() where Self.unpressed[button.name] == nil && here.insert(button).inserted {
                let pressed = Pressed(key: Self.key(button, shownBy: way.isEmpty ? place : nil), number: button.number, isOn: !off.contains(button))
                if Self.pressed.insert(pressed).inserted { ways.append(way + [button]) }
            }
            stage.leave()
        }
        #expect(!here.isEmpty)
        if place == .macOffNote { #expect(here.contains { $0.name.hasPrefix("This Mac, Private. Needs Apple Intelligence") }) }
        if place == .pointedNote { #expect(here.isSuperset(of: ["Open", "Copy transcript", "Move to Trash", "Write the summary"].map { Button(name: $0, number: 0) })) }
    }

    /// A toast never covers a button: in every place with a window, one with a button stands in the corner of the window
    /// in front, above the bar to ask anything where the page has one. The window is as large as it opens on a large
    /// screen, and as small as Puma lets it be; not as the screen of the Mac that runs the tests makes it.
    @Test(arguments: Place.allCases) func aToastCoversNoButton(in place: Place) async {
        let stage = await Stage(place)
        defer { stage.leave() }
        guard let window = stage.frontWindow else { return }
        stage.app.windows.didBecomeKey(window)
        // Two behind it, which peek out above it.
        for toast in [Toast.copied, .noSpeech, .deafToCall {}] { stage.app.toasts.show(toast) }
        let sizes = window == .library ? [Metrics.library, Metrics.libraryMinimum] : [Metrics.meeting, Metrics.meetingMinimum]
        for size in sizes {
            await stage.resize(window, to: size)
            let (toast, covered, buttons) = await stage.underToast(in: window)
            #expect(toast != nil, "\(place.rawValue): no toast in the \(window) window of \(size); its buttons: \(buttons)")
            for name in covered { Issue.record("\(place.rawValue), \(size): the toast covers \(name)") }
        }
    }

    /// Write it again is there only while someone may write.
    @Test func writeItAgainOnlyWhileSomeoneMayWrite() async {
        let again = Button(name: "Write it again", number: 0), nobody = await Stage(.writtenNote), mac = await Stage(.chosenWriter)
        await nobody.press(Button(name: "Summary", number: 0))
        #expect(!nobody.buttons().contains(again))
        #expect(mac.buttons().contains(again))
    }

    /// Share is not pressed: it would open a panel of macOS. What it hands over is the meeting, with its summary and its words.
    @Test func shareHandsOverTheMeeting() async {
        let stage = await Stage(.writtenNote), shared = stage.shared
        #expect(stage.isOn(Button(name: "Share", number: 0)))
        #expect(["Weekly design call", "Sam: send it", "Send the pricing page to Anna."].allSatisfy(shared.contains))
    }

    /// The windows are set in the app's own typefaces, as in the app; without them each text logs that its weight is missing.
    @Test func theTypefacesAreThere() async {
        _ = await Bench()
        #expect(["Figtree", "EB Garamond"].allSatisfy { NSFont(name: $0, size: 12) != nil })
    }

    /// Quit, Hide and the like belong to macOS. The rest is Puma's.
    @Test func everyItemOfTheMenusCanBeChosen() async {
        let bench = await Bench(), shell = AppShell(app: bench.app, isUnseen: true)
        let items = (MainMenu.make(app: bench.app).items.compactMap(\.submenu) + [shell.islandMenu]).flatMap(\.items).filter { $0 is ActItem }
        #expect(items.count > Language.all.count)
        for item in items {
            print("menu: \(item.title)")
            #expect(item.action.map { NSApplication.shared.sendAction($0, to: item.target, from: item) } == true)
        }
        // Dictate and Start Notetaker started something: it ends here, so nothing of it runs on into the next test.
        bench.app.dictation.cancel()
        bench.app.notetaker.stop()
        _ = await bench.settle { bench.app.recorder.mode == .idle }
    }

    /// What would send a few words to a writer stands there grey, and a press changes nothing: Ask until a question is typed,
    /// Write the summary until enough was said.
    @Test func whatHasNothingToReadIsTurnedOff() async {
        let ask = Button(name: "Ask", number: 0), write = Button(name: "Write the summary", number: 0)
        let empty = await Stage(.emptyNotetaker), short = await Stage(.shortNote), bare = await Stage(.chosenBareNote)
        defer { [empty, short, bare].forEach { $0.leave() } }
        #expect(empty.buttons().contains(ask) && !empty.isOn(ask))
        #expect(short.buttons().contains(write) && !short.isOn(write))
        #expect(bare.isOn(write))
    }

    /// A choice in Settings is Puma's own dropdown: a button that says the choice, and a list that comes up when it is
    /// pressed and goes when a line is picked. No control of macOS is behind it.
    @Test func aDropdownSaysItsChoiceAndPicksFromItsList() async {
        // Not Theme: the title bar has a button named Light or Dark too.
        let stage = await Stage(.settings), controls = Button(name: "Controls", number: 0), notch = Button(name: "Notch", number: 0)
        defer { stage.leave() }
        #expect(!stage.hasSystemChoices, "a pop-up or a radio button of macOS is behind a choice in Settings")
        #expect(stage.value(of: controls) == "Side of the screen")
        #expect(!stage.buttons().contains(notch), "the list lies open before its dropdown is pressed")
        await stage.press(controls)
        #expect(stage.buttons().contains(notch), "pressing the dropdown opens no list")
        await stage.press(notch)
        #expect(stage.app.preferences.place == .notch)
        #expect(!stage.buttons().contains(notch), "the list stays open after a pick")
        #expect(stage.value(of: controls) == "Notch")
    }

    /// Escape closes an open list, and nothing is chosen.
    @Test func escapeClosesADropdownWithoutAChange() async {
        let stage = await Stage(.settings), controls = Button(name: "Controls", number: 0), notch = Button(name: "Notch", number: 0)
        defer { stage.leave() }
        let before = stage.app.preferences.place
        await stage.press(controls)
        #expect(stage.buttons().contains(notch), "pressing the dropdown opens no list")
        await stage.escape()
        #expect(!stage.buttons().contains(notch), "Escape leaves the list open")
        #expect(stage.app.preferences.place == before)
    }

    /// A list comes up under its dropdown where there is room, and a click beside it closes it.
    @Test func aListOpensBelowAndClosesOnAClickBeside() async throws {
        let stage = await Stage(.settings), microphone = Button(name: "Microphone", number: 0), same = Button(name: "Same as macOS", number: 0)
        defer { stage.leave() }
        let button = try #require(stage.frame(of: microphone))
        await stage.press(microphone)
        let line = try #require(stage.frame(of: same), "pressing the dropdown opens no list")
        #expect(line.maxY <= button.minY, "the list is above its dropdown: \(line) over \(button)")
        await stage.press(Button(name: "Close the list", number: 0))
        #expect(!stage.buttons().contains(same), "a click beside the list leaves it open")
    }

    /// A list whose page goes stays closed when the page comes back.
    @Test func aListClosesWithItsPage() async {
        let stage = await Stage(.settings), list = Button(name: "Close the list", number: 0)
        defer { stage.leave() }
        await stage.press(Button(name: "Theme", number: 0))
        #expect(stage.buttons().contains(list), "pressing the dropdown opens no list")
        await stage.show(.summaries)
        await stage.show(.general)
        #expect(!stage.buttons().contains(list), "the list of Theme opened again by itself")
    }

    /// A long name is cut: its dropdown stays as wide as the others, and says the whole name to VoiceOver.
    @Test func aLongChoiceKeepsTheDropdownsWidth() async throws {
        let stage = await Stage(.longMicrophone), microphone = Button(name: "Microphone", number: 0), long = Bench.longMicrophone.name
        defer { stage.leave() }
        let theme = try #require(stage.width(of: Button(name: "Theme", number: 0))), before = try #require(stage.width(of: microphone))
        await stage.press(microphone)
        await stage.press(Button(name: long, number: 0))
        #expect(stage.value(of: microphone) == long)
        #expect(stage.width(of: microphone) == before)
        #expect(before == theme, "Microphone is \(before) pt wide, Theme \(theme) pt")
    }

    /// The languages are said once, in their dropdown, and not again under the title of their row.
    @Test func theLanguagesAreSaidOnlyInTheirDropdown() async {
        let stage = await Stage(.settings)
        defer { stage.leave() }
        let names = stage.app.preferences.languages.map(Language.name(of:)), texts = stage.texts()
        #expect(texts.contains("My languages"), "no words of the page are read: \(texts)")
        #expect(names.allSatisfy { stage.value(of: Button(name: "Languages", number: 0))?.contains($0) == true }, "the dropdown does not say \(names)")
        #expect(texts.filter { text in names.contains { text.contains($0) } }.isEmpty, "the languages are said beside their dropdown too")
    }

    /// At the narrowest window, a button of a page's header keeps its words and stays in its column: the title gives way,
    /// an open search gets narrower and stays clear of Start Notetaker, and Search shows its words or only its icon.
    @Test(arguments: [(ButtonTests.Place.notetaker, false), (.notetaker, true), (.home, false)])
    func theHeaderKeepsItsButtonsWordsInTheNarrowestWindow(in place: Place, searching: Bool) async throws {
        let stage = await Stage(place), start = Button(name: "Start Notetaker", number: 0)
        defer { stage.leave() }
        if searching { stage.app.library.search = "" }
        // Their widths in a window of the size it opens at, where there is room for all of it.
        _ = await stage.resize(to: Metrics.library)
        let whole = try #require(stage.width(of: start), "\(place.rawValue): no Start Notetaker"), words = stage.width(of: Button(name: "Search", number: 0))
        let page = try #require(await stage.resize(to: Metrics.libraryMinimum))
        let frame = try #require(stage.frame(of: start), "\(place.rawValue): no Start Notetaker")
        // The right edge of the column the header stands in: before the notes' preview, or Home's numbers.
        let column = page.maxX - Space.page - (place == .notetaker ? Metrics.previewColumn : Metrics.numbersColumn + Space.l)
        #expect(frame.width >= whole - 0.5, "\(place.rawValue): Start Notetaker is \(frame.width) pt wide, with room \(whole) pt")
        #expect(frame.maxX <= column + 0.5, "\(place.rawValue): Start Notetaker ends at \(frame.maxX), its column at \(column)")
        guard place == .notetaker else { return }
        if searching {
            let close = try #require(stage.frame(of: Button(name: "Close search", number: 0)))
            #expect(close.maxX <= frame.minX, "the open search runs under Start Notetaker")
            return
        }
        let search = try #require(stage.width(of: Button(name: "Search", number: 0))), wide = try #require(words)
        #expect(search >= wide - 0.5 || abs(search - Metrics.control) < 0.5, "Search is \(search) pt wide: cut, neither its words (\(wide) pt) nor its icon")
    }

    /// Short of room, a folding button shows only its icon, still says its name, and a press still does what it says.
    @Test func aFoldingButtonFoldsToItsIconAndStillWorks() async throws {
        var presses = 0
        let view = NSHostingView(rootView: FoldingButton("Search", symbol: "magnifyingglass") { presses += 1 }.frame(width: Metrics.control * 1.5))
        view.frame = CGRect(x: 0, y: 0, width: Metrics.control * 1.5, height: Metrics.control)
        let window = NSWindow(contentRect: view.frame, styleMask: .borderless, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentView = view
        defer { window.close() }
        readTheScreen()
        let isNamed = await settle(within: .seconds(5)) {
            view.layoutSubtreeIfNeeded()
            return Self.node(named: "Search", in: view) != nil
        }
        let button = try #require(isNamed ? Self.node(named: "Search", in: view) : nil, "no button names itself Search")
        let frame = try #require((button.value(forKey: "accessibilityFrame") as? NSValue)?.rectValue)
        #expect(abs(frame.width - Metrics.control) < 0.5, "folded, Search is \(frame.width) pt wide")
        _ = button.perform(NSSelectorFromString("accessibilityPerformPress"))
        #expect(presses == 1)
    }

    private static func node(named name: String, in node: NSObject) -> NSObject? {
        func read(_ key: String) -> Any? { node.responds(to: NSSelectorFromString(key)) ? node.value(forKey: key) : nil }
        if read("accessibilityRole") as? String == "AXButton", read("accessibilityLabel") as? String == name { return node }
        return (read("accessibilityChildren") as? [NSObject] ?? []).lazy.compactMap { Self.node(named: name, in: $0) }.first
    }

    @Test func aSearchOpensTakesTextAndCloses() async {
        for place in [Place.notetaker, .writtenNote] {
            let stage = await Stage(place)
            let name = place == .notetaker ? "Search" : "Search transcript"
            await stage.press(Button(name: name, number: 0))
            #expect(stage.buttons().contains(Button(name: "Close search", number: 0)))
            await stage.press(Button(name: "Close search", number: 0))
            #expect(stage.buttons().contains(Button(name: name, number: 0)))
        }
    }
}

/// Asks SwiftUI to name its buttons, as it does only while an app that reads the screen asks for it.
@MainActor private func readTheScreen() {
    _ = NSApplication.shared.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true as NSNumber, with: "AXEnhancedUserInterface" as NSString)
}

/// A button as a person knows it: its name, and which of those with that name.
struct Button: Hashable {
    let name: String
    let number: Int
}

/// The real windows on in-memory services, in one state of the app.
@MainActor struct Stage {
    private let bench: Bench
    private let shell: AppShell
    private let place: ButtonTests.Place
    /// The iPhone's app or the keyboard, where the place is one of theirs; nil: the Mac's windows.
    private let handheld: Handheld?

    init(_ place: ButtonTests.Place) async {
        self.place = place
        bench = await Bench(notes: [.emptyNotetaker, .emptyInsights, .phoneFreshNotes].contains(place) ? [] : Self.notes, canType: ![.paste, .noPaste].contains(place),
                            microphone: place == .phoneWelcomeMicrophone ? .notAsked : .granted,
                            writing: ScriptedWriting(ready: [.macOff, .macOffNote].contains(place) ? [] : [.mac]))
        shell = AppShell(app: bench.app, isUnseen: true, laysMenusOpen: true)
        handheld = Handheld(place, app: bench.app)
        readTheScreen()
        await enter()
        await draw()
    }

    /// What the phone's search is given where it shows what it finds.
    static let searched = "pricing"

    /// Made once: a line of the phone's notes says its time, so every stage shows the same names.
    static let notes: [Note] = {
        var meeting = Note(kind: .notetaker), dictation = Note(kind: .dictation), bare = Note(kind: .notetaker, date: Date().addingTimeInterval(-90_000))
        meeting.title = "Weekly design call"
        meeting.summary = "The page is ready.\n## Next steps\n- Sam: send it"
        meeting.write([Turn(who: "You", sentences: ["Send the pricing page to Anna.", "She wants it before the launch on Monday."]),
                       Turn(who: "Speaker 1", sentences: ["The pricing is fine, and the pictures come from the studio this week."])])
        dictation.text = "Move the design review to Thursday at three."
        bare.write([Turn(who: "You", sentences: ["Nobody has written a summary of this yet, though the kiln deposit and the lantern order were both settled today."])])
        // Too few words for a summary: it stays grey.
        var short = Note(kind: .notetaker, date: Date().addingTimeInterval(-180_000))
        short.title = "Hallway chat"
        short.write([Turn(who: "You", sentences: ["See you Friday."])])
        return [meeting, dictation, bare, short]
    }()

    private func enter() async {
        let app = bench.app, soon = Date().addingTimeInterval(60)
        switch place {
        case .home: app.openLibrary(page: .home)
        case .notetaker:
            bench.calendar.show([MeetingEvent(id: "a", title: "Planning", start: soon, end: soon.addingTimeInterval(1_800), guests: ["Clara Weber"], link: URL(string: "https://example.com"))])
            app.openLibrary(page: .notetaker)
        case .emptyNotetaker: app.openLibrary(page: .notetaker)
        case .insights, .emptyInsights: app.openLibrary(page: .insights)
        case .pointedNote:
            app.openLibrary(page: .notetaker)
            app.library.pointed = app.library.meetings.first { $0.summary == nil }?.id
        case .noAccount:
            bench.calendar.show([], hasAccount: false)
            app.openLibrary(page: .notetaker)
        case .writtenNote, .noteWithoutSummary, .chosenWriter, .macOffNote, .shortNote, .chosenBareNote:
            if [.chosenWriter, .shortNote, .chosenBareNote].contains(place) { app.choose(.mac) }
            let isBare = [.noteWithoutSummary, .macOffNote, .chosenBareNote].contains(place)
            let note = place == .shortNote ? app.notes.saved.first { $0.title == "Hallway chat" }
                : app.notes.saved.first { $0.kind == .notetaker && ($0.summary == nil) == isBare && $0.hasSomethingToRead }
            if let note { app.open(note) }
            app.meeting.tab = place == .writtenNote ? .transcript : .summary
        case .recording:
            app.notetaker.begin()
            app.openMeeting()
        case .finishing:
            app.notetaker.begin()
            app.openMeeting()
            app.notetaker.stop()
        case .sideChoices, .notchChoices, .sideDictating, .notchDictating, .sideNoting, .notchNoting: float()
        case .call: app.callStarted()
        case .meetingSoon: app.island.show(.call(.init(title: "Planning", when: "In 1 min", link: URL(string: "https://example.com"))))
        case .stopped: app.island.show(.stopped)
        case .keep: app.island.show(.question(.keep(app.notes.saved[0].id)))
        case .language: app.island.show(.question(.add(language: "it")))
        case .paste: app.dictation.askToPaste()
        case .notchToast:
            app.preferences.place = .notch
            app.toasts.show(.modelFailed { [recorder = app.recorder] in Task { await recorder.load() } })
        case .answer:
            if let note = app.notes.saved.first(where: { $0.kind == .notetaker }) { app.open(note) }
            app.choose(.mac)
            app.meetingTalk.ask("What did I miss?")
            _ = await bench.settle(within: .seconds(5)) { !app.meetingTalk.answer.isEmpty }
        case .homeSettings: app.openLibrary(page: .home, settings: .general)
        case .assigning:
            if let note = app.notes.saved.first(where: { $0.kind == .notetaker }) { app.open(note) }
            app.meeting.isAssigning = true
        case .toastWindow:
            app.openLibrary(page: .notetaker)
            app.windows.didBecomeKey(.library)
            app.toasts.show(.deafToCall { [access = bench.access] in access.open(.systemAudio) })
        case .toastStack:
            app.openLibrary(page: .home)
            app.windows.didBecomeKey(.library)
            for toast in [Toast.microphoneLost, .noSpeech, .copied] { app.toasts.show(toast) }
        case .noPaste: app.openLibrary(settings: .general)
        case .settings: app.openLibrary(settings: .general)
        case .longMicrophone:
            bench.sounds.connect(Bench.longMicrophone, isUsed: false)
            app.openLibrary(settings: .general)
        case .microphone:
            bench.sounds.connect(Bench.headphones, isUsed: true)
            _ = await bench.settle { app.island.card != nil }
        case .shortcuts, .shortcutListening, .shortcutConflict, .shortcutSaved: shortcuts()
        case .summaries, .claudeWaiting, .wrongCode, .chatgptWaiting, .toolMissing, .noNetwork, .connected, .opening, .tookTooLong, .codeExpired, .refused,
             .signedOut, .notChosen, .macOff:
            await signIn()
        // The microphone refused: the Mac's toast at the foot of the page, with Turn on and its cross.
        case .phoneToast:
            app.toasts.show(.noMicrophone { [access = bench.access] in access.open(.microphone) })
            await handheld?.settle()
        case .phoneAllSet: bench.calendar.show([])
        case .phoneMeetings: bench.calendar.show([MeetingEvent(id: "b", title: "Supplier call", start: soon.addingTimeInterval(-600), end: soon.addingTimeInterval(1_800))])
        case .phoneNotes, .phoneFreshNotes, .phoneRecording, .phoneBar, .phoneMistake, .phoneFolded, .keyboardReady, .keyboardGettingReady, .keyboardListening,
             .keyboardWriting, .keyboardEmail, .keyboardDigits, .keyboardBusy, .phoneNoteThoughts, .phoneNoteTranscript, .phoneNoteSummary,
             .phoneSearchEmpty, .phoneSearchResults, .phoneSearchList, .phoneDictation, .phoneDictationReady, .phoneSettings,
             .phoneWelcomeMicrophone, .phoneWelcomeKeyboard, .phoneWelcomeFullAccess, .phoneWelcomeTry:
            await handheld?.settle()  // see Handheld
        }
    }

    /// Agents, with a card in one step of its sign-in.
    private func signIn() async {
        let app = bench.app, page = URL(string: "https://example.com") ?? URL(fileURLWithPath: "/"), until = Date().addingTimeInterval(600)
        let provider: Provider = [.chatgptWaiting, .toolMissing, .codeExpired].contains(place) ? .chatgpt : .claude
        let isIn = [.connected, .signedOut, .notChosen].contains(place)
        bench.signIn.logins = [.claude: isIn ? .signedIn(Account(plan: "Claude Pro", isOwnLogin: true)) : .signedOut,
                               .chatgpt: place == .toolMissing ? .missingTool : .signedOut]
        let claude: [SignInEvent] = switch place {
        case .noNetwork: [.unreachable]
        case .opening: []
        case .tookTooLong: [.expired]
        case .refused: [.refused("Claude Code stopped.")]
        default: [.opened(.pasteCode(page: page, until: until, isRetry: false))]
        }
        bench.signIn.script = [.claude: claude, .chatgpt: place == .codeExpired ? [.expired] : [.opened(.enterCode(code: "K7QM-4DXF", page: page, until: until))]]
        bench.signIn.answer = .rejected
        app.openLibrary(settings: .summaries)
        guard ![.summaries, .macOff].contains(place) else { return }
        app.connections.connect(provider)
        // Opening never ends here: it waits until the sign-in runs. The others wait until it asks or stops.
        let step = { app.connections.step(provider) }
        let isThere = await bench.settle(within: .seconds(5)) { place == .opening ? step().isRunning : !step().isRunning || step().isWaiting }
        #expect(isThere, "\(place.rawValue): the sign-in never got to its step")
        if place == .wrongCode { app.connections.paste("old-code-0123456789abc#state-1234", isAsked: true) }
        // The card's Paste reads this test's own board, which starts empty: put an invented code there, as a person would copy it.
        if [.claudeWaiting, .wrongCode].contains(place) {
            Clipboard.board.clearContents()
            Clipboard.board.setString("pasted-code-0123456789#state-abcd", forType: .string)
        }
        if place == .notChosen { app.choose(.mac) }
        if place == .signedOut {
            bench.signIn.logins[.claude] = .signedOut
            app.connections.refresh()
            let isOut = await bench.settle(within: .seconds(5)) { app.connections.step(.claude) == .failed(.signedOut) }
            #expect(isOut, "signedOut: the sign-in never saw it")
        }
    }

    /// The sheet of shortcuts: as it opens, listening for a key, after a key another action has, and after a key was saved.
    private func shortcuts() {
        let app = bench.app, keyboard = app.keyboard
        app.openLibrary(settings: .general)
        keyboard.isShown = true
        switch place {
        case .shortcutListening: keyboard.listen(for: .init(.pushToTalk, .fn))
        case .shortcutConflict, .shortcutSaved:
            keyboard.listen(for: .init(.pasteLast, nil))
            // Keys are pressed in the window: it is in front, and the toast stands over the sheet.
            if place == .shortcutSaved { app.windows.didBecomeKey(.library) }
            bench.keys.press(place == .shortcutConflict ? .code(Shortcut.m, "M", [.option]) : .code(35, "P", [.control, .option]))
        default: break
        }
    }

    private func float() {
        let app = bench.app
        app.preferences.place = [.sideChoices, .sideDictating, .sideNoting].contains(place) ? .side : .notch
        switch place {
        case .sideDictating, .notchDictating: app.dictation.begin()
        case .sideNoting, .notchNoting:
            app.notetaker.begin()
            app.windows.hide(.meeting)
        default: break
        }
        app.island.point(isInside: true)
    }

    func press(_ button: Button) async {
        print("\(place.rawValue): \(button.name)")
        guard let found = nodes()[button] else { return }
        _ = found.perform(NSSelectorFromString("accessibilityPerformPress"))
        await draw()
    }

    /// Presses the button and fails unless it does what it is expected to; one that is turned off must change nothing.
    func check(_ button: Button, _ expected: Expected?) async {
        let before = look(), isOff = !isOn(button), app = bench.app, wasSo: Bool
        if case .leaves(_, let isSo) = expected { wasSo = isSo(app) } else { wasSo = false }
        await press(button)
        let changes = { let now = look(); return Change.allCases.filter { before[$0] != now[$0] } }, said = "\(place.rawValue): \(button.name)\(isOff ? " (off)" : "")"
        switch (expected, isOff) {
        case (nil, _): Issue.record("\(said) has no expectation; it changed \(changes().map(\.rawValue))")
        case (.nothing, _), (_, true): #expect(changes().isEmpty, "\(said) should change nothing, changed \(changes().map(\.rawValue))")
        case (.leaves(let wanted, _), false) where wasSo: #expect(Set(changes()).isSubset(of: wanted), "\(said) is so already; it changed \(changes().map(\.rawValue))")
        case (.changes(let wanted), false):
            let isSeen = await bench.settle(within: Change.bound(wanted)) { !Set(changes()).isDisjoint(with: wanted) }
            #expect(isSeen, "\(said) should change \(wanted.map(\.rawValue)), changed \(changes().map(\.rawValue))")
        case (.leaves(let wanted, let isSo), false):
            let isSeen = await bench.settle(within: Change.bound(wanted)) { isSo(app) || !Set(changes()).isDisjoint(with: wanted) }
            #expect(isSeen, "\(said) did not leave the app as its name says; it changed \(changes().map(\.rawValue))")
        }
    }

    /// Turned on: a press can do something.
    func isOn(_ button: Button) -> Bool { nodes()[button].map { Self.isTrue($0, "isAccessibilityEnabled") != false } ?? false }

    /// The buttons shown that are turned off: a press changes nothing.
    func turnedOff() -> Set<Button> { Set(nodes().filter { Self.isTrue($0.value, "isAccessibilityEnabled") == false }.keys) }

    /// How wide a button is drawn.
    func width(of button: Button) -> CGFloat? { frame(of: button)?.width }

    /// Where a button is drawn, on the screen: up is more.
    func frame(of button: Button) -> CGRect? {
        let frame = NSSelectorFromString("accessibilityFrame")
        return nodes()[button].flatMap { $0.responds(to: frame) ? ($0.value(forKey: "accessibilityFrame") as? NSValue)?.rectValue : nil }
    }

    /// A window of this size, whatever the screen: its page as large as `size`.
    func resize(_ window: WindowsModel.Window, to size: CGSize) async {
        shell.window(window)?.setContentSize(size)
        await draw()
    }

    /// What VoiceOver says a button holds: the choice of a dropdown.
    func value(of button: Button) -> String? { nodes()[button].flatMap { Self.read($0, "accessibilityValue") as? String } }

    /// A pop-up, a menu or a radio button of macOS is on a window.
    var hasSystemChoices: Bool {
        func look(in node: NSObject) -> Bool {
            if let role = Self.read(node, "accessibilityRole") as? String, ["AXPopUpButton", "AXMenuButton", "AXRadioButton"].contains(role) { return true }
            return (Self.read(node, "accessibilityChildren") as? [NSObject] ?? []).contains { look(in: $0) }
        }
        return windows.compactMap(\.contentView).contains { look(in: $0) }
    }

    /// Escape, as the key is pressed in the library.
    func escape() async {
        guard let window = shell.window(.library) else { return }
        let key = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                   windowNumber: window.windowNumber, context: nil, characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}",
                                   isARepeat: false, keyCode: 53)
        if let key { window.sendEvent(key) }
        await draw()
    }

    var app: AppModel { bench.app }

    /// Makes the main window this size, and tells where it is on the screen.
    func resize(to size: CGSize) async -> CGRect? {
        guard let window = shell.window(.library) else { return nil }
        window.setContentSize(size)
        await draw()
        return window.frame
    }

    /// A page of Settings, once the page before it has gone: a dropdown of each page stands for it.
    func show(_ page: LibraryModel.Settings) async {
        let marks: [LibraryModel.Settings: String] = [.general: "Theme", .summaries: "Who writes summaries"]
        bench.app.library.settings = page
        let isThere = await bench.settle(within: .seconds(5)) {
            let names = Set(buttons().map(\.name))
            return marks.allSatisfy { names.contains($0.value) == ($0.key == page) }
        }
        #expect(isThere, "the page \(page) does not show")
        await draw()
    }

    /// The words on the windows outside their buttons.
    func texts() -> [String] {
        var found: [String] = []
        func look(in node: NSObject) {
            let role = Self.read(node, "accessibilityRole") as? String
            if role == "AXButton" { return }
            if role == "AXStaticText" {
                found += [Self.read(node, "accessibilityValue"), Self.read(node, "accessibilityLabel")].compactMap { $0 as? String }.filter { !$0.isEmpty }
            }
            for child in Self.read(node, "accessibilityChildren") as? [NSObject] ?? [] { look(in: child) }
        }
        for window in windows { if let view = window.contentView { look(in: view) } }
        return found
    }

    /// What Share would hand over.
    var shared: String { bench.app.meeting.shared }

    /// Each thing a press can change, as it is now.
    private func look() -> [Change: String] {
        let app = bench.app, access = bench.access, signIn = bench.signIn
        return [.window: "\(app.windows.shown.map { "\($0)" }.sorted()) \(String(describing: app.windows.front))",
                .page: "\(app.library.page) \(String(describing: app.library.settings)) \(app.meeting.tab) \(String(describing: app.meeting.id))",
                .panel: "\(buttons().map(\.name)) \(String(describing: app.island.card)) \(app.island.panel)",
                .note: "\(bench.store.all()) \(bench.store.trash)",
                .clipboard: "\(Clipboard.board.changeCount)",
                .setting: Mirror(reflecting: app.preferences).children.filter { $0.label != "_$observationRegistrar" }.map { "\($0.value)" }.joined(separator: " "),
                .toast: app.toasts.all.map(\.title).joined(separator: " | "),
                .opened: "\(access.panes.count) \(access.links.count)",
                .signIn: "\(signIn.started) \(signIn.codes) \(signIn.cancelled)",
                .writing: "\(bench.writing.tasks.count)",
                .recording: "\(app.recorder.mode)",
                .calendar: "\(app.agenda.isConnected)"].merging(handheld?.look() ?? [:]) { "\($0) \($1)" }
    }

    func buttons() -> [Button] { nodes().keys.sorted { ($0.name, $0.number) < ($1.name, $1.number) } }

    func leave() { for window in windows { window.orderOut(nil) } }

    /// The window the person was in, of those that show.
    var frontWindow: WindowsModel.Window? { bench.app.windows.front }

    /// Where the toasts stand in a window, with those behind that peek out, the buttons they cover, and all those that take
    /// a click. The page makes room for them a layout or two after they come: that is waited for, the limit only to fail by.
    func underToast(in window: WindowsModel.Window) async -> (toast: CGRect?, covered: [String], buttons: [String]) {
        func look() -> (toast: CGRect?, covered: [String], buttons: [String]) {
            let (toast, buttons) = buttonsAndToast(in: window)
            return (toast, toast.map { toast in buttons.filter { $0.1.intersects(toast) }.map(\.0) } ?? [], buttons.map(\.0))
        }
        // Where it comes to rest: it rises into its place, so a read counts once the next one finds it where it was.
        var found = look()
        _ = await bench.settle(within: .seconds(2)) {
            for window in windows { window.contentView?.layoutSubtreeIfNeeded() }
            let before = found
            found = look()
            return found.toast != nil && found.toast == before.toast && found.covered.isEmpty
        }
        return found
    }

    /// Where the toasts stand in a window, and the buttons of the window outside them that take a click: those of a sheet,
    /// where one shows, as far as they show in the scroll views they are in. On the screen, up is more.
    private func buttonsAndToast(in window: WindowsModel.Window) -> (toast: CGRect?, buttons: [(String, CGRect)]) {
        var toast: CGRect?, buttons: [(name: String, frame: CGRect, isInSheet: Bool)] = []
        func frame(_ node: NSObject) -> CGRect? {
            node.responds(to: NSSelectorFromString("accessibilityFrame")) ? (node.value(forKey: "accessibilityFrame") as? NSValue)?.rectValue : nil
        }
        func look(in node: NSObject, clip: CGRect) {
            let identifier = Self.read(node, "accessibilityIdentifier") as? String, role = Self.read(node, "accessibilityRole") as? String
            if identifier == "toast" { return toast = frame(node) }
            // A row scrolled out of sight still has its frame, where the foot of the sheet is.
            let inside = role == "AXScrollArea" ? clip.intersection(frame(node) ?? clip) : clip
            if let role, ["AXButton", "AXRadioButton", "AXCheckBox"].contains(role), let box = frame(node)?.intersection(inside), !box.isEmpty {
                let name = [Self.read(node, "accessibilityLabel"), Self.read(node, "accessibilityTitle")].compactMap { $0 as? String }.first { !$0.isEmpty } ?? role
                buttons.append((name, box, identifier == "sheet"))
            }
            for child in Self.read(node, "accessibilityChildren") as? [NSObject] ?? [] { look(in: child, clip: inside) }
        }
        if let view = shell.window(window)?.contentView { look(in: view, clip: .infinite) }
        let isSheetShown = buttons.contains(where: \.isInSheet)
        return (toast, buttons.filter { $0.isInSheet || !isSheetShown }.map { ($0.name, $0.frame) })
    }

    private var windows: [NSWindow] { handheld.map { [$0.window] } ?? [shell.islandPanel, shell.window(.library), shell.window(.meeting)].compactMap(\.self).filter(\.isVisible) }

    /// Lets the windows show what changed.
    private func draw() async {
        for _ in 0..<3 {
            for window in windows { window.contentView?.layoutSubtreeIfNeeded() }
            try? await Task.sleep(for: .milliseconds(8))
        }
    }

    private func nodes() -> [Button: NSObject] {
        var found: [Button: NSObject] = [:], counts: [String: Int] = [:]
        func look(in node: NSObject) {
            if let role = Self.read(node, "accessibilityRole") as? String, ["AXButton", "AXRadioButton", "AXCheckBox"].contains(role) {
                let name = [Self.read(node, "accessibilityLabel"), Self.read(node, "accessibilityTitle")].compactMap { $0 as? String }.first { !$0.isEmpty } ?? role
                found[Button(name: name, number: counts[name, default: 0])] = node
                counts[name, default: 0] += 1
            }
            for child in Self.read(node, "accessibilityChildren") as? [NSObject] ?? [] { look(in: child) }
        }
        for window in windows { if let view = window.contentView { look(in: view) } }
        return found
    }

    /// SwiftUI's elements answer to these without saying that they are `NSAccessibilityProtocol`.
    private static func read(_ node: NSObject, _ name: String) -> Any? {
        let selector = NSSelectorFromString(name)
        return node.responds(to: selector) ? node.perform(selector)?.takeUnretainedValue() : nil
    }

    /// The same for the questions they answer with yes or no, which `perform` cannot hand back.
    private static func isTrue(_ node: NSObject, _ name: String) -> Bool? {
        let selector = NSSelectorFromString(name)
        guard node.responds(to: selector), let method = class_getInstanceMethod(type(of: node), selector) else { return nil }
        typealias Ask = @convention(c) (NSObject, Selector) -> Bool
        return unsafeBitCast(method_getImplementation(method), to: Ask.self)(node, selector)
    }
}
#endif
