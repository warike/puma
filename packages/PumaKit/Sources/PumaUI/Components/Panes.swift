import SwiftUI

/// A sheet over a page: the page dims and the sheet rises into place; both go at once. A click beside the sheet closes
/// it when `close` is given. On the iPhone and the iPad it is the system's own sheet, which a swipe down closes when
/// `close` is given, and which stays put when it is not.
public struct SheetLayer<Sheet: View>: View {
    private let isShown: Bool
    private let close: (() -> Void)?
    private let gone: (() -> Void)?
    private let sheet: Sheet

    /// `gone`: called once the sheet has gone down, after its slide; on the Mac, as soon as it is taken down.
    public init(isShown: Bool, close: (() -> Void)? = nil, gone: (() -> Void)? = nil, @ViewBuilder sheet: () -> Sheet) {
        self.isShown = isShown
        self.close = close
        self.gone = gone
        self.sheet = sheet()
    }

    #if os(macOS)
    public var body: some View {
        ZStack {
            if isShown {
                Scrim(close: close).arrives(.fade)
                // What is under the dim takes no click: a test that looks for what a toast covers looks only at what the sheet holds.
                sheet.accessibilityIdentifier("sheet").arrives(.rise)
            }
        }
        .onChange(of: isShown) { _, isUp in if !isUp { gone?() } }
    }
    #else
    public var body: some View {
        let close = close
        // An empty ground that takes no touch holds the system's sheet; the owner's `isShown` says whether it is up.
        Rectangle().fill(.clear).allowsHitTesting(false).accessibilityHidden(true)
            .sheet(isPresented: .choice(isShown) { isUp in if !isUp { close?() } }, onDismiss: gone) {
                sheet.accessibilityIdentifier("sheet").interactiveDismissDisabled(!Self.swipesAway(close: close))
            }
    }
    #endif

    /// Whether a swipe may close it: only when the owner can close it.
    static func swipesAway(close: (() -> Void)?) -> Bool { close != nil }
}

/// One place that shows one page at a time: the next comes in with the veil, the last goes at once. An open dropdown
/// closes as the page changes, not when the last page has finished going.
public struct PageSwitch<Page: Hashable, Content: View>: View {
    private let page: Page
    private let content: Content
    @Environment(Dropdowns.self) private var dropdowns: Dropdowns?

    public init(_ page: Page, @ViewBuilder content: () -> Content) {
        self.page = page
        self.content = content()
    }

    public var body: some View {
        ZStack { content.id(page).arrives(.veil) }.onChange(of: page) { dropdowns?.open = nil }
    }
}

/// Rows of which one is chosen, such as the column at the side or the tabs of a note. When the choice changes, its
/// mark slides to the new row instead of jumping there.
public struct SelectionGroup<Choice: Equatable, Content: View>: View {
    private let choice: Choice
    private let content: Content
    @Namespace private var space
    @Environment(\.accessibilityReduceMotion) private var isStill

    public init(_ choice: Choice, @ViewBuilder content: () -> Content) {
        self.choice = choice
        self.content = content()
    }

    public var body: some View {
        content.environment(\.selectionSpace, space).animation(Motion.slide(isStill: isStill), value: choice)
    }
}

/// What marks the chosen row: a lit ground, or a line under a tab. In a `SelectionGroup` it is one mark that moves.
struct SelectionMark: View {
    enum Look { case ground, line }
    let look: Look
    @Environment(\.selectionSpace) private var space

    var body: some View {
        if let space { mark.matchedGeometryEffect(id: Self.mark, in: space) } else { mark }
    }

    @ViewBuilder private var mark: some View {
        switch look {
        case .ground: RoundedRectangle(cornerRadius: Metrics.rowRadius).fill(Palette.edge)
        case .line: Rectangle().fill(Palette.ink).frame(height: Metrics.focusLine)
        }
    }

    private static let mark = "selection"
}

// A key by hand, not `@Entry`: its macro comes with Xcode only, and the app also builds with the Command Line Tools.
private struct SelectionSpace: EnvironmentKey { static let defaultValue: Namespace.ID? = nil }

extension EnvironmentValues {
    var selectionSpace: Namespace.ID? {
        get { self[SelectionSpace.self] }
        set { self[SelectionSpace.self] = newValue }
    }
}
