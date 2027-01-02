#if os(macOS)
import PumaCore
@testable import PumaUI

extension ButtonTests {
    /// What each button does, by its name, or by its place and name where the place makes it do something else. A button
    /// that is not here fails, so a new one cannot arrive untested.
    static let expected: [String: Expected] = [
        "AXButton": .nothing(because: "the arrows of a scroll bar of macOS, turned off while everything fits"),
        "Home": .leaves { $0.library.page == .home }, "Notetaker": .leaves(or: [.page, .panel]) { $0.library.page == .notetaker || $0.library.settings == .notetaker },
        "Insights": .leaves { $0.library.page == .insights }, "notchChoices: Notetaker": .changes([.recording]), "Settings": .leaves { $0.library.settings == .general },
        "Notetaker settings": .leaves { $0.library.settings == .notetaker }, "General": .leaves { $0.library.settings == .general },
        "Data Privacy": .leaves { $0.library.settings == .privacy }, "Agents": .leaves { $0.library.settings == .summaries },
        "Transcript": .leaves { $0.meeting.tab == .transcript }, "Summary": .leaves { $0.meeting.tab == .summary },
        "My thoughts": .leaves { $0.meeting.tab == .thoughts },
        "All notes": .leaves { $0.windows.front == .library }, "Open the note": .leaves { $0.windows.front == ($0.meeting.id == nil ? .library : .meeting) },
        "Notes": .leaves { $0.windows.front == .library && $0.library.page == .notetaker },
        "Show app": .leaves { $0.windows.front == .library && $0.library.page == .home },
        "Open": .leaves { $0.windows.front == .meeting }, "Keep": .leaves { $0.windows.front == .meeting }, "Recording…": .leaves { $0.windows.front == .meeting },
        "Weekly design call": .leaves { $0.windows.front == .meeting }, "Hallway chat": .leaves { $0.windows.front == .meeting },
        "Untitled": .leaves { $0.windows.front == .meeting },
        "pointedNote: Write the summary": .leaves { $0.windows.front == .meeting }, "Write the summary": .changes([.writing]),
        "Start Notetaker": .changes([.recording]), "Start Notetaker Opt+M": .changes([.recording]), "Join and Take Notes": .changes([.recording]),
        "Dictate": .changes([.recording]), "Dictate fn": .changes([.recording]), "Resume": .changes([.recording]), "Stop": .changes([.recording]),
        "Finish and paste": .changes([.recording]), "sideDictating: Cancel": .changes([.recording]), "notchDictating: Cancel": .changes([.recording]),
        "Close": .changes([.panel]), "Dismiss": .changes([.toast]), "notchToast: Try again": .changes([.toast]), "Close search": .changes([.panel]), "Search": .changes([.panel]), "Search transcript": .changes([.panel]),
        "Assign speakers": .changes([.panel]), "Not now": .changes([.panel]),
        // Nothing is typed in the ask bar of any place: its arrow is turned off.
        "Ask": .nothing(because: "it sends what is typed, and nothing is"),
        "Copy answer": .changes([.clipboard]), "Copy code": .changes([.clipboard]), "Copy summary": .changes([.clipboard]), "Copy transcript": .changes([.clipboard]),
        "Move to Trash": .changes([.note]), "Discard": .changes([.note]), "Save names": .changes([.note]), "Write it again": .changes([.writing]),
        "Accounts": .changes([.opened]), "Add": .changes([.opened]), "Show in Finder": .changes([.opened]), "Join": .changes([.opened]),
        "Get Codex": .changes([.opened]), "Open page": .changes([.opened]), "Turn on": .changes([.opened]),
        "Connect calendar": .changes([.calendar]), "Connect": .changes([.calendar, .signIn]), "Cancel": .changes([.signIn, .panel]), "Paste": .changes([.signIn]),
        "Try again": .changes([.signIn]), "Get a new code": .changes([.signIn]), "Start again": .changes([.signIn]), "Use": .changes([.setting]), "Disconnect": .changes([.setting]),
        "Claude": .picks(.claude, or: [.panel]),
        "Claude, Your meetings go to Anthropic through Claude Code on this Mac: their words, titles, guests and notes. You connect it first.":
            .picks(.claude),
        "ChatGPT": .picks(.chatgpt, or: [.panel]),
        "ChatGPT, Your meetings go to OpenAI through Codex on this Mac: their words, titles, guests and notes. You connect it first.":
            .picks(.chatgpt),
        "This Mac": .leaves(or: [.panel]) { $0.preferences.writer == .mac }, "This Mac, Private. Nothing leaves this Mac.": .leaves { $0.preferences.writer == .mac },
        "This Mac, Private. Needs Apple Intelligence, which is off: turn it on in System Settings.": .leaves { $0.preferences.writer == .mac },
        "No summaries": .leaves { $0.preferences.writer == nil && $0.preferences.hasChosenWriter },
        "Off": .leaves(or: [.panel]) { $0.preferences.writer == nil },
        // A line of a dropdown: what it says is chosen, and its list closes.
        "Light": .leaves(or: [.panel]) { $0.preferences.theme == .light }, "Dark": .leaves(or: [.panel]) { $0.preferences.theme == .dark },
        "System": .leaves(or: [.panel]) { $0.preferences.theme == .system },
        "Side of the screen": .leaves(or: [.panel]) { $0.preferences.place == .side }, "Notch": .leaves(or: [.panel]) { $0.preferences.place == .notch },
        "Desk microphone": .leaves(or: [.panel]) { $0.preferences.microphone == "desk" }, "Same as macOS": .leaves(or: [.panel]) { $0.preferences.microphone == nil },
        "Conference room array microphone with echo cancelling": .leaves(or: [.panel]) { $0.preferences.microphone == "array" },
        // A dropdown opens its list, or closes it.
        "Microphone": .changes([.panel]), "Languages": .changes([.panel]), "Controls": .changes([.panel]), "Theme": .changes([.panel]),
        "Who writes summaries": .changes([.panel]), "Close the list": .changes([.panel]),
        "Switch": .leaves { $0.preferences.microphone == "phones" }, "Don't Switch": .leaves { $0.preferences.microphone == "desk" },
        "Hear calls": .changes([.setting]), "Live text": .changes([.setting]), "Notice meetings": .changes([.setting]),
        "Add Italian": .leaves { $0.preferences.languages.contains("it") }, "Afrikaans": .changes([.setting]), "Danish": .changes([.setting]),
        "Dutch": .changes([.setting]), "English": .changes([.setting]), "Icelandic": .changes([.setting]), "Italian": .changes([.setting]),
        // The sheet of shortcuts. A field that listens hands the next key to the mock keys, which no test presses here.
        "Change": .leaves { $0.keyboard.isShown }, "Shortcuts…": .leaves { $0.keyboard.isShown }, "Done": .leaves { !$0.keyboard.isShown },
        "Edit shortcut": .leaves { $0.keyboard.listening != nil }, "Add shortcut": .leaves { $0.keyboard.listening?.key == nil && $0.keyboard.listening != nil },
        "Stop listening": .leaves { $0.keyboard.listening == nil }, "Remove shortcut": .changes([.setting]),
        "Reset to default": .leaves(or: [.setting]) { $0.preferences.shortcuts == ShortcutMap() },
        "Norwegian": .changes([.setting]), "Portuguese": .changes([.setting]), "Spanish": .changes([.setting]), "Swedish": .changes([.setting]),
        // The iPhone's and the iPad's app.
        "phoneNotes: Start Notetaker": .changes([.recording]),
        "phoneRecording: Stop": .changes([.recording]),
        // The phone's tabs, the Dictation page and its Settings.
        "Back": .changes([.page]), "Make Puma ready": .changes([.panel]), "End the ready time": .changes([.panel]),
        // On the Mac, where the phone's pages run only in tests, a dropdown's list is drawn by a window's layer, and the
        // phone's shell has none: the system's menu opens it on the phone, shown by the walk's pictures.
        "Ready in the background": .nothing(because: "its list is the system's menu on the phone, drawn by no layer on the Mac"),
        // The Dictation tab, where it is found behind another press: after Stop, or after the Notetaker's tab.
        "Built-in microphone": .changes([.setting]), "Dictation": .changes([.page]),
        "For one dictation": .leaves(or: [.panel]) { $0.preferences.readyTime == .oneDictation }, "5 minutes": .leaves(or: [.panel]) { $0.preferences.readyTime == .fiveMinutes },
        "15 minutes": .leaves(or: [.panel]) { $0.preferences.readyTime == .fifteenMinutes }, "1 hour": .leaves(or: [.panel]) { $0.preferences.readyTime == .hour },
        "Until I stop it": .leaves(or: [.panel]) { $0.preferences.readyTime == .untilStopped },
        // The black bar brings the sheet back, as does the note's own line while it is recorded.
        "phoneBar: Untitled": .changes([.panel]), "phoneBar: Untitled, Recording": .changes([.panel]),
        "Stop recording": .changes([.recording]), "phoneRecording: Untitled": .nothing(because: "the sheet it brings back is up"),
        // Right after Start Notetaker its sheet is up, so the bar and the note's line have nothing to bring back.
        "Untitled, Recording": .nothing(because: "the sheet it brings back is up"), "Supplier call": .nothing(because: "the sheet it brings back is up"),
        "Supplier call, Recording": .nothing(because: "the sheet it brings back is up"), "Untitled, Writing the summary…": .nothing(because: "its note opens once it is written"),
        "phoneMeetings: Supplier call, Now": .changes([.recording]),
        "Fold the calendar card": .changes([.setting]),
        "phoneMistake: Keep": .changes([.panel]), "phoneMistake: Discard": .changes([.note]),
        // The first start: each step on, Settings opened where the keyboard is turned on, and Done at the end.
        "Skip": .changes([.page]), "Allow the microphone": .changes([.page]), "Open Settings": .changes([.opened]), "phoneWelcomeTry: Done": .changes([.page]),
        // The Puma keyboard asks the app, which plays it here by hand; its keys type into the field without Puma.
        "keyboardReady: Dictate": .changes([.asked]), "keyboardEmail: Dictate": .changes([.asked]), "keyboardDigits: Dictate": .changes([.asked]),
        "keyboardBusy: Dictate": .changes([.asked]),
        "keyboardListening: Finish and paste": .changes([.asked]), "keyboardListening: Cancel": .changes([.asked]), "Open Puma": .changes([.asked]),
        "keyboardWriting: Finish and paste": .nothing(because: "Puma writes the words down: turned off"),
        "keyboardWriting: Cancel": .nothing(because: "Puma writes the words down: turned off"),
        // Its keys type into the field, or show other keys: shift, 123, ABC and #+=.
        "Space": .changes([.typed]), "Delete": .changes([.typed]), "Return": .changes([.typed]), "Next keyboard": .changes([.typed]),
        "Shift": .changes([.typed]), "Numbers": .changes([.typed]), "Letters": .changes([.typed]), "Symbols": .changes([.typed]),
    ].merging(phonePlaces.flatMap { place in
        // Settings open over the tab's page; Search opens its search, where it is not open already; the other tab shows.
        // Each line of the notes, named by its time, opens its note.
        [("\(place.rawValue): Settings", Expected.changes([.page])), ("\(place.rawValue): Search", search(in: place))] + tabs(in: place)
            + Stage.notes.map { ("\(place.rawValue): \($0.shortTitle), \($0.date.time)", noteLine(in: place)) }
    }) { first, _ in first }
        .merging(Self.keysThatType.map { ($0, .changes([.typed])) }) { first, _ in first }
        .merging(found) { first, _ in first }
        // A line of the notes where they show behind another press, as the Notetaker's tab.
        .merging(Stage.notes.map { ("\($0.shortTitle), \($0.date.time)", Expected.changes([.page])) }) { first, _ in first }

    private static let phonePlaces = ButtonTests.Place.allCases.filter { $0.rawValue.hasPrefix("phone") }

    /// A note's line opens it; while one is recorded, any line brings the sheet back, or finds it up already.
    private static func noteLine(in place: ButtonTests.Place) -> Expected {
        switch place {
        case .phoneBar: .changes([.panel])
        case .phoneRecording: .nothing(because: "the sheet it brings back is up")
        default: .changes([.page])
        }
    }

    /// Every key that types what it shows, in every plane and every field.
    private static let keysThatType: Set<String> = {
        let planes: [KeyPlane] = [.capitals, .small, .figures, .symbols]
        let fields: [Field.Kind] = [.letters, .email, .web, .search, .digits, .decimal]
        return Set(planes.flatMap { plane in fields.flatMap { kind in KeyLayout.lines(plane, kind: kind, showsGlobe: true).flatMap(\.keys) } }.compactMap {
            if case .text(let text) = $0.key { text } else { nil }
        })
    }()

    /// The tab on show stays; the other one shows.
    private static func tabs(in place: ButtonTests.Place) -> [(String, Expected)] {
        let isDictation = [.phoneDictation, .phoneDictationReady, .phoneSettings].contains(place)
        return [("\(place.rawValue): Notetaker", isDictation ? .changes([.page]) : .nothing(because: "the tab on show")),
                ("\(place.rawValue): Dictation", isDictation ? .nothing(because: "the tab on show") : .changes([.page]))]
    }

    /// The header's Search opens the search of its page.
    private static func search(in place: ButtonTests.Place) -> Expected {
        [.phoneSearchEmpty, .phoneSearchResults].contains(place) ? .nothing(because: "the search is open already") : .changes([.panel])
    }

    /// Each note the phone's search finds opens, named by its day and the words around what was searched for.
    private static var found: [String: Expected] {
        let search = MeetingSearch(Stage.searched)
        return Dictionary(uniqueKeysWithValues: search.found(Stage.notes).map { found in
            ("\(found.note.shortTitle), \(NoteRow.Stage.found(day: found.note.date.dayTitle, glimpse: found.glimpse).words)", Expected.changes([.page]))
        })
    }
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
    /// A toast comes or goes.
    case toast
    /// A calendar is connected.
    case calendar
    /// macOS is asked to open a link or a pane of System Settings.
    case opened
    case signIn
    case writing
    /// The recorder starts or stops.
    case recording
    /// The Puma keyboard asks the app for a dictation, or opens it.
    case asked
    /// A key of the Puma keyboard types into the field.
    case typed

    /// How long a press may take to show: a press changes the app at once, but a sign-in, a writer, a calendar and the
    /// recorder are ports whose mocks answer on a task of their own. A limit only to fail by.
    static func bound(_ changes: [Change]) -> Duration {
        changes.contains { [.signIn, .writing, .calendar, .recording].contains($0) } ? .seconds(5) : .seconds(1)
    }
}

enum Expected {
    /// One of these changes; more than one only where one name stands for several buttons: Connect a calendar or a provider,
    /// Cancel a sign-in or the naming of speakers.
    case changes([Change])
    /// What is so after the press: the page, the tab, the window in front, a choice. Where it was so already, nothing changes;
    /// unless one of `or` changes: a choice that starts something that can end at once, like a sign-in with no network, or one
    /// name for two pages, like Notetaker in the window and in Settings.
    case leaves(or: [Change] = [], _ isSo: @MainActor @Sendable (AppModel) -> Bool)
    /// Nothing a person can see; the reason says why the button is there.
    case nothing(because: String)
}

extension Expected {
    /// A provider writes from now on, or its sign-in runs, or it started and its card says how it went.
    /// `or`: what else may change, like the list of a dropdown that closes.
    static func picks(_ provider: Provider, or more: [Change] = []) -> Self {
        .leaves(or: [.signIn] + more) { $0.preferences.writer == provider.writer || $0.connections.step(provider).isRunning }
    }
}
#endif
