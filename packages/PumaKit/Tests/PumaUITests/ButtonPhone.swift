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
    private let link: HandApp
    /// The keys of the keyboard that typed into the field, in order.
    private var typed: [KeyboardModel.HostKey] = []

    /// Nil in a place of the Mac's.
    init?(_ place: ButtonTests.Place, app: AppModel) {
        let content: AnyView, link = HandApp()
        self.link = link
        switch place {
        case .phoneNotes, .phoneFreshNotes, .phoneRecording, .phoneDictation, .phoneDictationReady, .phoneSettings:
            let line = HandKeyboard(), phone = PhoneApp(app: app, line: line)
            // The keyboard has written once, so it has Full Access; a fresh phone has not heard it yet.
            if place != .phoneFreshNotes {
                line.write(KeyboardAsk(id: UUID(), act: .finish, isShowing: true, beat: Date()))
                phone.wake()
            }
            if place == .phoneRecording { phone.startNotetaker() }
            if [.phoneDictation, .phoneDictationReady, .phoneSettings].contains(place) { phone.page = .dictation }
            if place == .phoneDictationReady { phone.makeReady() }
            if place == .phoneSettings { phone.showSettings(true, over: .dictation) }
            self.phone = phone
            keyboard = nil
            content = AnyView(PhoneShell(phone: phone))
        case .phoneWelcomeMicrophone, .phoneWelcomeKeyboard, .phoneWelcomeFullAccess, .phoneWelcomeTry:
            // A store of this stage's own: a first start that finished in another test must not hide this one.
            let suite = "tech.warike.puma.tests.\(UUID().uuidString)", defaults = UserDefaults(suiteName: suite) ?? .standard
            defaults.removePersistentDomain(forName: suite)
            let phone = PhoneApp(app: app, line: HandKeyboard(), welcome: defaults)
            // Granted, it begins at the keyboard; each Skip is a step on.
            for _ in 0..<[.phoneWelcomeFullAccess: 1, .phoneWelcomeTry: 2][place, default: 0] { phone.welcome?.skip() }
            self.phone = phone
            keyboard = nil
            content = AnyView(PhoneShell(phone: phone))
        case .keyboardReady, .keyboardListening:
            let keyboard = KeyboardModel(link: link)
            link.say(.ready(until: Date().addingTimeInterval(200)))
            if place == .keyboardListening {
                keyboard.tapMic()
                if let id = link.asks.last?.id { link.say(.listening(id: id, levels: [0.2, 0.6, 0.4], words: "Bring the blue folder")) }
            }
            phone = nil
            self.keyboard = keyboard
            content = AnyView(KeyboardPage(keyboard: keyboard, needsGlobe: true))
        default: return nil
        }
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 390, height: 844), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.ignoresMouseEvents = true
        window.alphaValue = 0
        window.contentView = NSHostingView(rootView: content)
        keyboard?.onKey = { [weak self] in self?.typed.append($0) }
        window.orderFront(nil)
    }

    /// What a press here can change besides the app: the note that is read, the keyboard's asks and its keys.
    func look() -> [Change: String] {
        [.page: "\(String(describing: phone?.reading)) \(String(describing: phone?.page)) \(String(describing: phone?.settingsOver)) \(String(describing: phone?.welcome?.step))",
         .panel: "\(String(describing: phone?.dictationSearch)) \(phone?.readyUntil != nil)", .asked: "\(link.asks.map(\.act)) \(link.opened)", .typed: "\(typed)"]
    }
}
#endif
