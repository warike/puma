import SwiftUI

/// A page that scrolls. Given `scrollsTo`, it brings that part to the middle each time it changes. Its foot moves up above
/// the toasts of the window.
public struct PageScroll<Content: View, Target: Hashable>: View {
    private let target: Target?
    private let follows: Bool
    private let content: Content

    public init(scrollsTo target: Target?, @ViewBuilder content: () -> Content) {
        self.target = target
        follows = true
        self.content = content()
    }

    public var body: some View { scroll.givesWayToToasts() }

    @ViewBuilder private var scroll: some View {
        if follows {
            ScrollViewReader { proxy in
                ScrollView { content }
                    .onChange(of: target) { if let target { withAnimation { proxy.scrollTo(target, anchor: .center) } } }
            }
        } else {
            ScrollView { content }
        }
    }
}

extension PageScroll where Target == Never {
    public init(@ViewBuilder content: () -> Content) {
        target = nil
        follows = false
        self.content = content()
    }
}
