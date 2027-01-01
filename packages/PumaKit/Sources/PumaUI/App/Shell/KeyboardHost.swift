#if os(iOS)
import SwiftUI
import UIKit

/// The Puma keyboard's view in its extension: clear, so that the keyboard's own background shows behind it, and sized
/// by what it holds. The extension's entry point only places it.
public final class KeyboardHost: UIHostingController<KeyboardShell> {
    private let opener: Opener

    public init(keyboard: KeyboardModel) {
        let opener = Opener()
        self.opener = opener
        super.init(rootView: KeyboardShell(keyboard: keyboard) { opener.action = $0 })
        sizingOptions = .intrinsicContentSize
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { return nil }

    override public func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
    }

    /// Opens Puma, to start listening.
    public func open() { URL(string: PhoneApp.keyboardsLink).map { opener.action?($0) } }
}

/// SwiftUI's way to open a link, lent by the keyboard's view once it shows.
@MainActor private final class Opener {
    var action: OpenURLAction?
}
#endif
