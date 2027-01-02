#if os(iOS)
import SwiftUI
import UIKit

/// A SwiftUI view hosted in UIKit with nothing behind it, sized by what it holds: what the system draws behind it, as
/// under a keyboard, shows through.
public class ClearHost<Content: View>: UIHostingController<Content> {
    override public init(rootView: Content) {
        super.init(rootView: rootView)
        sizingOptions = .intrinsicContentSize
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { return nil }

    override public func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
    }
}
#endif
