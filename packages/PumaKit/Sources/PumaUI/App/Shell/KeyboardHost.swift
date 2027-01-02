#if os(iOS)
import SwiftUI

/// The Puma keyboard's view in its extension, clear over the keyboard's own background. The extension's entry point only
/// places it.
public final class KeyboardHost: ClearHost<KeyboardShell> {
    private let keyboard: KeyboardModel
    private let opener: Opener

    /// iOS draws no globe of its own under this keyboard (`needsInputModeSwitchKey`), so the keyboard shows one. A fact
    /// of the field the keyboard is in, read each time it shows, and no step of the dictation: the model does not keep it.
    public var needsGlobe = true {
        didSet { if needsGlobe != oldValue { rootView = KeyboardHost.shell(keyboard, needsGlobe: needsGlobe, opener) } }
    }

    public init(keyboard: KeyboardModel) {
        let opener = Opener()
        self.keyboard = keyboard
        self.opener = opener
        super.init(rootView: KeyboardHost.shell(keyboard, needsGlobe: true, opener))
    }

    private static func shell(_ keyboard: KeyboardModel, needsGlobe: Bool, _ opener: Opener) -> KeyboardShell {
        KeyboardShell(keyboard: keyboard, needsGlobe: needsGlobe) { opener.action = $0 }
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { return nil }

    /// Opens Puma, to start listening.
    public func open() { URL(string: PhoneApp.keyboardsLink).map { opener.action?($0) } }
}

/// SwiftUI's way to open a link, lent by the keyboard's view once it shows: the one way a keyboard may open Puma.
@MainActor private final class Opener {
    var action: OpenURLAction?
}
#endif
