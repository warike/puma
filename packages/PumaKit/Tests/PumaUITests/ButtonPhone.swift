#if os(macOS)
import AppKit
import PumaCore
import PumaMocks
@testable import PumaUI
import SwiftUI

/// The iPhone's and the iPad's app over the same app as the Mac's, or the Puma keyboard over an app played by hand, in a
/// window of its own that nothing shows and that takes no click.
@MainActor final class Handheld {
    let window: NSWindow
    private let phone: PhoneApp?
    private let keyboard: KeyboardModel?
    private let typing = TypingModel()
    private let link: HandApp
    /// What the keyboard's keys did to the field, in order, and how often its mark opened Puma on its notes.
    private var typed: [Typing.Edit] = []
    private var openedPuma = 0

    /// Nil in a place of the Mac's.
    init?(_ place: ButtonTests.Place, app: AppModel) {
        let content: AnyView, link = HandApp()
        self.link = link
        switch place {
        case .phoneNotes, .phoneFreshNotes, .phoneRecording, .phoneBar, .phoneMistake, .phoneFolded, .phoneAllSet, .phoneMeetings:
            let line = HandKeyboard(), phone = PhoneApp(app: app, line: line)
            // The keyboard has written once, so it has Full Access; a fresh phone has not heard it yet.
            if place != .phoneFreshNotes {
                line.write(KeyboardAsk(id: UUID(), act: .finish, isShowing: true, beat: Date()))
                phone.wake()
            }
            if [.phoneRecording, .phoneBar].contains(place) { phone.startNotetaker() }
            if place == .phoneBar { phone.pullDown() }
            if place == .phoneFolded { app.preferences.foldsCalendar = true }
            // A short note, as the notetaker tells it: the page asks whether it was started by mistake.
            if place == .phoneMistake, let short = app.notes.saved.first(where: { $0.title == "Hallway chat" })?.id {
                for news in [NotetakerModel.News.began(short), .stopped(short), .short(short)] { app.notetaker.onNews(news) }
            }
            self.phone = phone
            keyboard = nil
            content = AnyView(PhoneShell(phone: phone))
        case .keyboardReady, .keyboardGettingReady, .keyboardListening, .keyboardWriting, .keyboardEmail, .keyboardDigits, .keyboardBusy:
            let keyboard = KeyboardModel(link: link)
            link.say(place == .keyboardGettingReady ? .gettingReady : .ready(until: Date().addingTimeInterval(200)))
            if place == .keyboardListening || place == .keyboardWriting {
                keyboard.tapMic()
                if let id = link.asks.last?.id { link.say(.listening(id: id, levels: [0.2, 0.6, 0.4], words: "Bring the blue folder", microphone: "ACME Microphone")) }
                if place == .keyboardWriting { keyboard.finish() }
            }
            // The notetaker has the microphone: the tap started nothing, and the bar says so.
            if place == .keyboardBusy {
                keyboard.tapMic()
                link.say(.closed(.busy))
            }
            typing.enter(place == .keyboardEmail ? Field(kind: .email, returnKey: .go) : place == .keyboardDigits ? Field(kind: .digits) : Field())
            phone = nil
            self.keyboard = keyboard
            content = AnyView(KeyboardPage(keyboard: keyboard, typing: typing, needsGlobe: true))
        default: return nil
        }
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 390, height: 844), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.ignoresMouseEvents = true
        window.alphaValue = 0
        window.contentView = NSHostingView(rootView: content)
        typing.onEdit = { [weak self] in self?.typed.append($0) }
        keyboard?.onOpenPuma = { [weak self] in self?.openedPuma += 1 }
        window.orderFront(nil)
    }

    /// What a press here can change besides the app: the note that is read, the recording sheet, the keyboard's asks and its keys.
    func look() -> [Change: String] {
        [.page: "\(String(describing: phone?.reading))", .panel: "\(String(describing: phone?.recording))", .asked: "\(link.asks.map(\.act)) \(link.opened) \(openedPuma)", .typed: "\(typed) \(typing.plane)"]
    }
}
#endif
