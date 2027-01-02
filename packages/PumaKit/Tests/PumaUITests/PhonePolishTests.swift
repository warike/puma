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
}

/// The phone's app in a window of its own that nothing shows, read through what VoiceOver reads.
@MainActor private final class Shown {
    private let window: NSWindow

    init(_ phone: PhoneApp) {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 390, height: 844), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.ignoresMouseEvents = true
        window.alphaValue = 0
        window.contentView = NSHostingView(rootView: PhoneShell(phone: phone))
        window.orderFront(nil)
    }

    isolated deinit { window.orderOut(nil) }

    /// A toast with these words comes, within a few layouts.
    func toast(saying words: String) async -> Bool {
        await settle(within: .seconds(5)) {
            window.contentView?.layoutSubtreeIfNeeded()
            return Self.texts(in: window.contentView, underToast: false).contains { $0.contains(words) }
        }
    }

    private static func texts(in node: NSObject?, underToast: Bool) -> [String] {
        guard let node else { return [] }
        let isToast = underToast || (read(node, "accessibilityIdentifier") as? String) == "toast"
        let own = isToast ? [read(node, "accessibilityLabel"), read(node, "accessibilityValue")].compactMap { $0 as? String } : []
        return own + (read(node, "accessibilityChildren") as? [NSObject] ?? []).flatMap { texts(in: $0, underToast: isToast) }
    }

    private static func read(_ node: NSObject, _ name: String) -> Any? {
        let selector = NSSelectorFromString(name)
        return node.responds(to: selector) ? node.perform(selector)?.takeUnretainedValue() : nil
    }
}
#endif
