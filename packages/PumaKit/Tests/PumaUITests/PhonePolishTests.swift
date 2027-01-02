#if os(macOS)
import AppKit
import PumaCore
import PumaMocks
@testable import PumaUI
import SwiftUI
import Testing

/// The phone's Notetaker: a coming meeting names its note, one of the sheet and the black bar at a time, and the Mac's
/// toasts where the microphone is refused or nothing is heard.
@MainActor @Suite struct PhonePolishTests {
    /// A tap on a meeting still to come starts a note with that meeting's name and people, not a plain one.
    @Test func aComingMeetingStartsItsNamedNote() async {
        let bench = await Bench(), phone = PhoneApp(app: bench.app, line: HandKeyboard())
        let event = MeetingEvent(id: "c", title: "Supplier call", start: Date().addingTimeInterval(1_800), end: Date().addingTimeInterval(3_600),
                                 guests: ["Anna Smit", "Clara Weber"])
        phone.startNotetaker(for: event)
        #expect(bench.app.notes.draft?.title == "Supplier call")
        #expect(bench.app.notes.draft?.guests == ["Anna Smit", "Clara Weber"])
        #expect(phone.isSheetUp)
    }

    /// The foot of the Notetaker shows the record button, or the black bar once the sheet is pulled into it; while the
    /// sheet is up, neither, so the iPad never shows the bar under the sheet.
    @Test func theSheetAndTheBarShowOneAtATime() async {
        let bench = await Bench(), phone = PhoneApp(app: bench.app, line: HandKeyboard())
        #expect(phone.foot == .start)
        phone.startNotetaker()
        let id = bench.app.notes.draft?.id ?? UUID()
        #expect(phone.foot == .hidden)
        phone.pullDown()
        #expect(phone.foot == .bar(id))
        phone.openSheet()
        #expect(phone.foot == .hidden)
    }

    /// The microphone refused: the phone says so with the Mac's toast, drawn by the shared ToastStack.
    @Test func aRefusedMicrophoneSaysSoOnThePhone() async {
        let bench = await Bench(microphone: .denied), phone = PhoneApp(app: bench.app, line: HandKeyboard())
        let shown = Shown(phone)
        phone.startNotetaker()
        #expect(await shown.toast(saying: Toast.noMicrophoneTitle))
    }

    /// Nothing heard: the phone says so with the Mac's toast.
    @Test func nothingHeardSaysSoOnThePhone() async {
        let bench = await Bench(speech: ScriptedSpeech("")), phone = PhoneApp(app: bench.app, line: HandKeyboard())
        let shown = Shown(phone)
        phone.startNotetaker()
        phone.stopNotetaker()
        #expect(await bench.settle { phone.recording == .none })
        #expect(await shown.toast(saying: Toast.noSpeech.title))
    }

    /// A toast raised away from the Notetaker, as by a dictation from the keyboard, shows on the page that stands.
    @Test func aToastShowsOnTheDictationTabToo() async {
        let bench = await Bench(), phone = PhoneApp(app: bench.app, line: HandKeyboard())
        phone.page = .dictation
        let shown = Shown(phone)
        bench.app.toasts.show(.noSpeech)
        #expect(await shown.toast(saying: Toast.noSpeech.title))
    }

    /// The microphone refused while the recording sheet is up: the toast stands in the sheet, over it, and only there,
    /// not on the page the system's sheet hides.
    @Test func aToastWhileTheSheetIsUpShowsAboveIt() async {
        let bench = await Bench(), phone = PhoneApp(app: bench.app, line: HandKeyboard())
        let shown = Shown(phone)
        phone.startNotetaker()
        #expect(phone.isSheetUp)
        bench.app.toasts.show(.noMicrophone {})
        #expect(await shown.toast(saying: Toast.noMicrophoneTitle, inSheet: true))
    }

    /// VoiceOver says a toast once: not again when the other tab's stack shows it, nor when the sheet rises over it.
    @Test func voiceOverSaysAToastOnce() async {
        let bench = await Bench(), phone = PhoneApp(app: bench.app, line: HandKeyboard())
        let shown = Shown(phone)
        // One that waits for the person, so it is still there at the end.
        bench.app.toasts.show(Toast(.warning, "The speech model did not load", line: "Try again in a moment.", isSticky: true))
        #expect(await shown.toast(saying: "The speech model did not load"))
        phone.page = .dictation
        #expect(await shown.toast(saying: "The speech model did not load"))
        phone.page = .notetaker
        phone.startNotetaker()
        #expect(await shown.toast(saying: "The speech model did not load", inSheet: true))
        #expect(shown.heard.count == 1, "VoiceOver said: \(shown.heard)")
    }
}

/// The phone's app in a window of its own that nothing shows, read through what VoiceOver reads.
@MainActor private final class Shown {
    private let window: NSWindow
    /// What VoiceOver was told, in turn.
    private(set) var heard: [String] = []

    init(_ phone: PhoneApp) {
        window = Unseen.window(size: CGSize(width: 390, height: 844))
        let heard = Announce { [weak self] in self?.heard.append($0) }
        window.contentView = NSHostingView(rootView: PhoneShell(phone: phone).environment(\.announce, heard))
        window.orderFront(nil)
    }

    isolated deinit { window.orderOut(nil) }

    /// One toast with these words comes, within a few layouts: in the sheet when `inSheet`, on the page when not.
    func toast(saying words: String, inSheet: Bool = false) async -> Bool {
        await settle(within: .seconds(5)) {
            window.contentView?.layoutSubtreeIfNeeded()
            let toasts = Self.toasts(in: window.contentView, inSheet: false)
            return toasts.count == 1 && toasts.allSatisfy { $0.inSheet == inSheet && $0.texts.contains { $0.contains(words) } }
        }
    }

    /// Each toast shown, its words and whether it stands in a sheet.
    private static func toasts(in node: NSObject?, inSheet: Bool) -> [(texts: [String], inSheet: Bool)] {
        guard let node else { return [] }
        let identifier = read(node, "accessibilityIdentifier") as? String, isInSheet = inSheet || identifier == "sheet"
        if identifier == "toast" { return [(texts(in: node), isInSheet)] }
        return (read(node, "accessibilityChildren") as? [NSObject] ?? []).flatMap { toasts(in: $0, inSheet: isInSheet) }
    }

    private static func texts(in node: NSObject) -> [String] {
        [read(node, "accessibilityLabel"), read(node, "accessibilityValue")].compactMap { $0 as? String }
            + (read(node, "accessibilityChildren") as? [NSObject] ?? []).flatMap(texts(in:))
    }

    private static func read(_ node: NSObject, _ name: String) -> Any? {
        let selector = NSSelectorFromString(name)
        return node.responds(to: selector) ? node.perform(selector)?.takeUnretainedValue() : nil
    }
}
#endif
