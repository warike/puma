#if os(iOS)
import PumaCore
import SwiftUI

/// The Puma keyboard's view in its extension, clear over the keyboard's own background, joined to the field its
/// controller types in. The extension's entry point only places it and tells it when it shows.
public final class KeyboardHost: ClearHost<KeyboardShell> {
    private let keyboard: KeyboardModel
    private let typing: TypingModel
    private let opener: Opener
    private weak var controller: UIInputViewController?

    /// iOS draws no globe of its own under this keyboard (`needsInputModeSwitchKey`), so the keyboard shows one. A fact
    /// of the field the keyboard is in, read each time it shows, and no step of the dictation: the model does not keep it.
    private var needsGlobe = true {
        didSet { if needsGlobe != oldValue { rootView = shell } }
    }

    /// `controller`: the keyboard's own, whose field the keys type in and whose view this stands on.
    public init(keyboard: KeyboardModel, in controller: UIInputViewController) {
        let typing = TypingModel(), opener = Opener()
        self.keyboard = keyboard
        self.typing = typing
        self.opener = opener
        self.controller = controller
        super.init(rootView: KeyboardShell(keyboard: keyboard, typing: typing, needsGlobe: true) { opener.action = $0 })
        keyboard.onOpenPuma = { if let notes = URL(string: PhoneApp.notesLink) { opener.action?(notes) } }
        keyboard.onInsert = { [weak controller] in controller?.textDocumentProxy.insertText($0) }
        typing.before = { [weak controller] in controller?.textDocumentProxy.documentContextBeforeInput ?? "" }
        typing.onEdit = { [weak controller] edit in if let controller { Self.edit(edit, in: controller) } }
        typing.onClick = { Self.click() }
    }

    private var shell: KeyboardShell {
        let opener = opener
        return KeyboardShell(keyboard: keyboard, typing: typing, needsGlobe: needsGlobe) { opener.action = $0 }
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { return nil }

    /// iOS keeps the input view of a keyboard that went, and makes a new controller each time the keyboard shows again,
    /// in the same process: this view leaves it, so the keys, their models and what SwiftUI built for them go too.
    isolated deinit { viewIfLoaded?.removeFromSuperview() }

    /// Opens Puma, to start listening.
    public func open() { URL(string: PhoneApp.keyboardsLink).map { opener.action?($0) } }

    /// The keyboard is about to show in a field: its globe where iOS draws none, the keys the field asks for.
    public func willShow() {
        guard let controller else { return }
        needsGlobe = controller.needsInputModeSwitchKey
        typing.enter(Self.field(of: controller.textDocumentProxy))
        keyboard.show(true)
    }

    /// The keyboard went away: a key still held types nothing more, and the app ends a dictation whose keyboard is gone.
    public func didHide() {
        typing.stop()
        keyboard.show(false)
    }

    /// Another field, or the text or the cursor moved by the app: the keys follow.
    public func fieldChanged() {
        guard let controller else { return }
        typing.read(Self.field(of: controller.textDocumentProxy))
    }

    /// The ground under the keyboard's view: an input view that lets iOS click its keys (`UIInputViewAudioFeedback`).
    public static func ground() -> UIInputView { ClickingGround(frame: .zero, inputViewStyle: .keyboard) }

    /// What the field asks for, in UIKit's own numbers.
    private static func field(of proxy: any UITextDocumentProxy) -> Field {
        Field(capitals: proxy.autocapitalizationType?.rawValue, keyboard: proxy.keyboardType?.rawValue, returnKey: proxy.returnKeyType?.rawValue)
    }

    private static func edit(_ edit: Typing.Edit, in controller: UIInputViewController) {
        let proxy = controller.textDocumentProxy
        switch edit {
        case .insert(let text): proxy.insertText(text)
        case .delete(let characters): for _ in 0..<characters { proxy.deleteBackward() }
        case .move(let characters): proxy.adjustTextPosition(byCharacterOffset: characters)
        case .nextKeyboard: controller.advanceToNextInputMode()
        }
    }

    /// iOS's key click, when the person turned key clicks on. Never on the simulator, whose sound is the Mac's own.
    private static func click() {
        #if !targetEnvironment(simulator)
        UIDevice.current.playInputClick()
        #endif
    }
}

/// SwiftUI's way to open a link, lent by the keyboard's view once it shows: the one way a keyboard may open Puma.
@MainActor private final class Opener {
    var action: OpenURLAction?
}

/// An input view whose keys click as the system's do, when the person turned key clicks on.
private final class ClickingGround: UIInputView, UIInputViewAudioFeedback {
    var enableInputClicksWhenVisible: Bool { true }
}
#endif
