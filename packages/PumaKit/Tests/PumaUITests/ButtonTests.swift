import AppKit
import PumaCore
import PumaMocks
@testable import PumaUI
import Testing

/// Presses every button of the real windows, unseen, and then every button that comes up after it. One that stops the app
/// stops the tests; the last line that was printed names it.
@MainActor @Suite(.serialized) struct ButtonTests {
    enum Place: String, CaseIterable, Sendable {
        case home, notetaker, pointedNote, emptyNotetaker, noAccount, writtenNote, noteWithoutSummary, recording, finishing
        case sideChoices, notchChoices, sideDictating, notchDictating, sideNoting, notchNoting, call, meetingSoon, stopped, keep, language
        case summaries, claudeWaiting, wrongCode, chatgptWaiting, toolMissing, noNetwork, connected
        case opening, tookTooLong, codeExpired, refused, signedOut, notChosen, macOff
    }

    /// Opens a panel of macOS over whatever is on the screen.
    private static let opensSystemPanel: Set<String> = ["Share"]
    /// Every button found so far, in any place.
    private static var reached: Set<Button> = []

    /// What each button does, by its name, or by its place and name where the place makes it do something else. A button
    /// that is not here fails, so a new one cannot arrive untested.
    static let expected: [String: Expected] = [
        "AXButton": .nothing(because: "the arrows of a scroll bar of macOS, turned off while everything fits"),
        "Home": .leaves { $0.library.page == .home }, "Notetaker": .leaves { $0.library.page == .notetaker || $0.library.settings == .notetaker },
        "notchChoices: Notetaker": .changes([.recording]), "Settings": .leaves { $0.library.settings != nil },
        "Notetaker settings": .leaves { $0.library.settings == .notetaker }, "General": .leaves { $0.library.settings == .general },
        "Data and privacy": .leaves { $0.library.settings == .privacy }, "Summaries and answers": .leaves { $0.library.settings == .summaries },
        "Transcript": .leaves { $0.meeting.tab == .transcript }, "Summary": .leaves { $0.meeting.tab == .summary },
        "My thoughts": .leaves { $0.meeting.tab == .thoughts },
        "All notes": .leaves { $0.windows.front == .library }, "Open the note": .leaves { $0.windows.front == ($0.meeting.id == nil ? .library : .meeting) },
        "Notes": .leaves { $0.windows.front == .library && $0.library.page == .notetaker },
        "Show app": .leaves { $0.windows.front == .library && $0.library.page == .home },
        "Open": .leaves { $0.windows.front == .meeting }, "Keep": .leaves { $0.windows.front == .meeting }, "Recording…": .leaves { $0.windows.front == .meeting },
        "Weekly design call": .leaves { $0.windows.front == .meeting }, "Untitled": .leaves { $0.windows.front == .meeting },
        "Write the summary": .changes([.window, .writing]),
        "Start Notetaker": .changes([.recording]), "Start Notetaker Opt+M": .changes([.recording]), "Join and Take Notes": .changes([.recording]),
        "Dictate": .changes([.recording]), "Dictate fn": .changes([.recording]), "Resume": .changes([.recording]), "Stop": .changes([.recording]),
        "Finish and paste": .changes([.recording]), "sideDictating: Cancel": .changes([.recording]), "notchDictating: Cancel": .changes([.recording]),
        "Close": .changes([.panel]), "Close search": .changes([.panel]), "Search": .changes([.panel]), "Search transcript": .changes([.panel]),
        "Assign speakers": .changes([.panel]), "Not now": .changes([.panel]), "What did I promise?": .changes([.panel]), "What did I miss?": .changes([.panel]),
        "Write a follow-up email": .changes([.panel]),
        "Copy answer": .changes([.clipboard]), "Copy code": .changes([.clipboard]), "Copy summary": .changes([.clipboard]), "Copy transcript": .changes([.clipboard]),
        "Move to Trash": .changes([.note]), "Discard": .changes([.note]), "Save names": .changes([.note]), "Write it again": .changes([.writing]),
        "Accounts": .changes([.opened]), "Add": .changes([.opened]), "Show in Finder": .changes([.opened]), "Join": .changes([.opened]),
        "Get Codex": .changes([.opened]), "Open claude.ai": .changes([.opened]), "Open chatgpt.com": .changes([.opened]),
        "Connect calendar": .changes([.calendar]), "Connect": .changes([.calendar, .signIn]), "Cancel": .changes([.signIn, .panel]), "Paste": .changes([.signIn]),
        "Try again": .changes([.signIn]), "Get a new code": .changes([.signIn]), "Start again": .changes([.signIn]), "Use": .changes([.setting]), "Disconnect": .changes([.setting]),
        "Claude": .picks(.claude),
        "Claude, Your meetings go to Anthropic through Claude Code on this Mac: their words, titles, guests and your own notes. You connect it first.":
            .picks(.claude),
        "ChatGPT": .picks(.chatgpt),
        "ChatGPT, Your meetings go to OpenAI through Codex on this Mac: their words, titles, guests and your own notes. You connect it first.":
            .picks(.chatgpt),
        "This Mac": .leaves { $0.preferences.writer == .mac }, "This Mac, Private. Nothing leaves this Mac.": .leaves { $0.preferences.writer == .mac },
        "This Mac, Private. Needs Apple Intelligence, which is off: turn it on in System Settings.": .leaves { $0.preferences.writer == .mac },
        "No summaries": .leaves { $0.preferences.writer == nil }, "Off": .leaves { $0.preferences.writer == nil },
        "Light": .leaves { $0.preferences.theme == .light }, "Dark": .leaves { $0.preferences.theme == .dark }, "System": .leaves { $0.preferences.theme == .system },
        "Side of the screen": .leaves { $0.preferences.place == .side }, "Notch": .leaves { $0.preferences.place == .notch },
        "Desk microphone": .leaves { $0.preferences.microphone == "desk" }, "Same as macOS": .leaves { $0.preferences.microphone == nil },
        "Hear calls": .changes([.setting]), "Live text": .changes([.setting]), "Notice meetings": .changes([.setting]),
        "Add Italian": .leaves { $0.preferences.languages.contains("it") }, "Afrikaans": .changes([.setting]), "Danish": .changes([.setting]),
        "Dutch": .changes([.setting]), "English": .changes([.setting]), "Icelandic": .changes([.setting]), "Italian": .changes([.setting]),
        "Norwegian": .changes([.setting]), "Portuguese": .changes([.setting]), "Spanish": .changes([.setting]), "Swedish": .changes([.setting]),
    ]

    @Test(arguments: Place.allCases) func everyButtonDoesWhatItsNameSays(in place: Place) async {
        Clipboard.board = NSPasteboard(name: .init("puma-tests"))
        // How to get to each button: the ones to press before it. What a place shows is pressed there; what comes up later
        // is pressed the first time it is found, or each place would walk through the whole app.
        var ways: [[Button]] = [[]], here: Set<Button> = []
        while !ways.isEmpty {
            let way = ways.removeFirst(), stage = await Stage(place)
            for button in way.dropLast() { await stage.press(button) }
            if let last = way.last { await stage.check(last, Self.expected["\(place.rawValue): \(last.name)"] ?? Self.expected[last.name]) }
            for button in stage.buttons() where !Self.opensSystemPanel.contains(button.name) && here.insert(button).inserted {
                if Self.reached.insert(button).inserted || way.isEmpty { ways.append(way + [button]) }
            }
            stage.leave()
        }
        #expect(!here.isEmpty)
        if place == .pointedNote { #expect(here.isSuperset(of: ["Open", "Copy transcript", "Move to Trash", "Write the summary"].map { Button(name: $0, number: 0) })) }
    }

    /// Share is not pressed: it would open a panel of macOS. What it hands over is the meeting, with its summary and its words.
    @Test func shareHandsOverTheMeeting() async {
        let stage = await Stage(.writtenNote), shared = stage.shared
        #expect(stage.buttons().contains(Button(name: "Share", number: 0)))
        #expect(["Weekly design call", "Sam: send it", "Send the pricing page to Anna."].allSatisfy(shared.contains))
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

/// A button as a person knows it: its name, and which of those with that name.
struct Button: Hashable {
    let name: String
    let number: Int
}

/// What a person sees change, or what a port of the app is asked to do.
enum Change: String, CaseIterable {
    /// A window opens or closes.
    case window
    /// Another page, tab or note in a window.
    case page
    /// Something shows or goes away: a menu, a field, a card, a button.
    case panel
    /// A note is written, changed or deleted.
    case note
    case clipboard
    case setting
    case notice
    /// A calendar is connected.
    case calendar
    /// macOS is asked to open a link or a pane of System Settings.
    case opened
    case signIn
    case writing
    /// The recorder starts or stops.
    case recording
}

enum Expected {
    /// One of these changes; more than one only where one name stands for several buttons: Connect a calendar or a provider,
    /// Cancel a sign-in or the naming of speakers.
    case changes([Change])
    /// What is so after the press, whether or not it was before: the page, the tab, the window in front, a choice.
    case leaves(@MainActor @Sendable (AppModel) -> Bool)
    /// Nothing a person can see; the reason says why the button is there.
    case nothing(because: String)
}

extension Expected {
    /// A provider writes from now on, or its sign-in starts and its card says how it went.
    static func picks(_ provider: Provider) -> Self { .leaves { $0.preferences.writer == provider.writer || $0.connections.step(provider) != .idle } }
}

/// The real windows on in-memory services, in one state of the app.
@MainActor private struct Stage {
    private let bench: Bench
    private let shell: AppShell
    private let place: ButtonTests.Place

    init(_ place: ButtonTests.Place) async {
        self.place = place
        bench = await Bench(notes: place == .emptyNotetaker ? [] : Self.notes, writing: ScriptedWriting(ready: place == .macOff ? [] : [.mac]))
        shell = AppShell(app: bench.app, isUnseen: true, laysMenusOpen: true)
        // SwiftUI names its buttons only while an app that reads the screen asks for it.
        _ = NSApplication.shared.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true as NSNumber, with: "AXEnhancedUserInterface" as NSString)
        await enter()
        await draw()
    }

    private static var notes: [Note] {
        var meeting = Note(kind: .notetaker), dictation = Note(kind: .dictation), bare = Note(kind: .notetaker, date: Date().addingTimeInterval(-90_000))
        meeting.title = "Weekly design call"
        meeting.summary = "The page is ready.\n## Next steps\n- Sam: send it"
        meeting.write([Turn(who: "You", sentences: ["Send the pricing page to Anna."]), Turn(who: "Speaker 1", sentences: ["The pricing is fine."])])
        dictation.text = "Move the design review to Thursday at three."
        bare.write([Turn(who: "You", sentences: ["Nobody has written a summary of this yet."])])
        return [meeting, dictation, bare]
    }

    private func enter() async {
        let app = bench.app, soon = Date().addingTimeInterval(60)
        switch place {
        case .home: app.openLibrary(page: .home)
        case .notetaker:
            bench.calendar.show([MeetingEvent(id: "a", title: "Planning", start: soon, end: soon.addingTimeInterval(1_800), guests: ["Clara Weber"], link: URL(string: "https://example.com"))])
            app.openLibrary(page: .notetaker)
        case .emptyNotetaker: app.openLibrary(page: .notetaker)
        case .pointedNote:
            app.openLibrary(page: .notetaker)
            app.library.pointed = app.library.meetings.first { $0.summary == nil }?.id
        case .noAccount:
            bench.calendar.show([], hasAccount: false)
            app.openLibrary(page: .notetaker)
        case .writtenNote, .noteWithoutSummary:
            if let note = app.notes.saved.first(where: { $0.kind == .notetaker && ($0.summary == nil) == (place == .noteWithoutSummary) }) { app.open(note) }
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
        case .summaries, .claudeWaiting, .wrongCode, .chatgptWaiting, .toolMissing, .noNetwork, .connected, .opening, .tookTooLong, .codeExpired, .refused,
             .signedOut, .notChosen, .macOff:
            await signIn()
        }
    }

    /// Summaries and answers, with a card in one step of its sign-in.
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
        _ = await bench.settle { place == .opening ? step().isRunning : !step().isRunning || step().isWaiting }
        if place == .wrongCode { app.connections.paste("old-code-0123456789abc#state-1234", isAsked: true) }
        if place == .notChosen { app.choose(.mac) }
        if place == .signedOut {
            bench.signIn.logins[.claude] = .signedOut
            app.connections.refresh()
            _ = await bench.settle { app.connections.step(.claude) == .failed(.signedOut) }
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
        let node = nodes()[button], before = look(), isOff = node.flatMap { Self.isTrue($0, "isAccessibilityEnabled") } == false
        await press(button)
        let changes = { let now = look(); return Change.allCases.filter { before[$0] != now[$0] } }, said = "\(place.rawValue): \(button.name)\(isOff ? " (off)" : "")"
        switch (expected, isOff) {
        case (nil, _): Issue.record("\(said) has no expectation; it changed \(changes().map(\.rawValue)); \(node.map { "\($0)" } ?? "")")
        case (.nothing, _), (_, true): #expect(changes().isEmpty, "\(said) should change nothing, changed \(changes().map(\.rawValue))")
        case (.changes(let wanted), false):
            let isSeen = await bench.settle(seconds: 1) { !Set(changes()).isDisjoint(with: wanted) }
            #expect(isSeen, "\(said) should change \(wanted.map(\.rawValue)), changed \(changes().map(\.rawValue))")
        case (.leaves(let isSo), false):
            let app = bench.app, isSeen = await bench.settle(seconds: 1) { isSo(app) }
            #expect(isSeen, "\(said) did not leave the app as its name says; it changed \(changes().map(\.rawValue))")
        }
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
                .notice: app.notices.text ?? "",
                .opened: "\(access.panes.count) \(access.links.count)",
                .signIn: "\(signIn.started) \(signIn.codes) \(signIn.cancelled)",
                .writing: "\(bench.writing.tasks.count)",
                .recording: "\(app.recorder.mode)",
                .calendar: "\(app.agenda.isConnected)"]
    }

    func buttons() -> [Button] { nodes().keys.sorted { ($0.name, $0.number) < ($1.name, $1.number) } }

    func leave() { for window in windows { window.orderOut(nil) } }

    private var windows: [NSWindow] { [shell.islandPanel, shell.window(.library), shell.window(.meeting)].compactMap(\.self).filter(\.isVisible) }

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
