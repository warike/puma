import SwiftUI
#if os(iOS)
import UIKit
#endif

/// A search that closes on its cross and on Escape. It reports what was typed; the owner keeps it, or drops it when it closes.
public struct SearchField: View {
    private let prompt: String
    private let text: String
    private let edit: @MainActor (String) -> Void
    private let next: () -> Void
    private let close: () -> Void
    @FocusState private var isTyping: Bool

    /// `next`: Return was pressed.
    public init(_ prompt: String, text: String, edit: @escaping @MainActor (String) -> Void, next: @escaping () -> Void = {}, close: @escaping () -> Void) {
        self.prompt = prompt
        self.text = text
        self.edit = edit
        self.next = next
        self.close = close
    }

    public var body: some View {
        HStack(spacing: Space.s) {
            Image(systemName: "magnifyingglass").edgeIcon("Search").foregroundStyle(Palette.faint)
            TextField(prompt, text: Binding(reading: text, edit: edit)).textFieldStyle(.plain).font(Typeface.body).focused($isTyping)
                .onSubmit {
                    next()
                    isTyping = true
                }
                #if os(macOS)
                .onExitCommand(perform: close)
                #endif
            IconButton("xmark", "Close search", edge: .trailing, act: close)
        }
        .task { isTyping = true }
    }
}

/// Where the system's search field stands on the iPhone and the iPad: over a page, always out; or at the top of the list
/// at the side of a split, as the iPad's own lists have it.
public enum SearchPlace: Sendable { case page, list }

extension View {
    /// The system's search field on a page of the iPhone and the iPad, which a page hands what is typed. The Mac's pages
    /// draw `SearchField` in their header instead. It reports what was typed; the owner keeps it. With `isOpen`, the owner
    /// also keeps whether the search is open: the field shows only then, as after the header's Search, and `turn` hears
    /// the system close it, with its Cancel or a swipe. Without it the field is always out, as in the search's own sheet.
    @ViewBuilder public func pageSearch(_ prompt: String, text: String, place: SearchPlace = .page, isOpen: Bool? = nil,
                                        turn: @escaping @MainActor (Bool) -> Void = { _ in }, edit: @escaping @MainActor (String) -> Void) -> some View {
        #if os(iOS)
        let _ = SearchInk.isSet
        let typed = Binding(reading: text, edit: edit), words = Text(prompt)
        let placement: SearchFieldPlacement = place == .page ? .navigationBarDrawer(displayMode: .always) : .sidebar
        switch isOpen {
        case nil: searchable(text: typed, placement: placement, prompt: words)
        // Only while open: the system would otherwise keep the field under the header for good.
        case true?: searchable(text: typed, isPresented: .choice(true, choose: turn), placement: placement, prompt: words)
        case false?: self
        }
        #else
        // The Mac's pages draw their own SearchField.
        self
        #endif
    }
}

/// The large title of a note, edited in place. It reports what was typed; the owner keeps it.
public struct TitleField: View {
    private let prompt: String
    private let text: String
    private let edit: @MainActor (String) -> Void
    @FocusState private var isTyping: Bool

    public init(_ prompt: String, text: String, edit: @escaping @MainActor (String) -> Void) {
        self.prompt = prompt
        self.text = text
        self.edit = edit
    }

    public var body: some View {
        #if os(iOS)
        // On the phone's narrow page a long title takes a second line, and so do the first words that stand for it: the
        // system's field keeps its grey words to one line, so they are drawn under it. A return types no new line.
        ZStack(alignment: .topLeading) {
            if text.isEmpty { Text(prompt).textStyle(.noteTitle, .faint).lineLimit(2).accessibilityHidden(true) }
            TextField(prompt, text: Binding(reading: text) { typed in
                let (title, isDone) = Self.typed(typed)
                edit(title)
                if isDone { isTyping = false }
            }, prompt: Text(verbatim: ""), axis: .vertical)
                .lineLimit(1...2).textFieldStyle(.plain).textStyle(.noteTitle).submitLabel(.done).focused($isTyping)
        }
        #else
        TextField(prompt, text: Binding(reading: text, edit: edit), prompt: Text(prompt).foregroundStyle(Palette.faint))
            .textFieldStyle(.plain).textStyle(.noteTitle)
        #endif
    }

    /// What was typed into a field of two lines: Return ends the title, as Done, and leaves nothing of itself in it.
    static func typed(_ words: String) -> (title: String, isDone: Bool) {
        words.contains("\n") ? (words.replacing("\n", with: ""), true) : (words, false)
    }
}

#if os(iOS)
/// The search field's cursor and its Cancel in Puma's ink, as the tabs are, not the system's blue. UIKit draws the field
/// and reads its tint from its appearance, not from SwiftUI's `tint`, so it is set once, before the first field shows.
@MainActor private enum SearchInk {
    static let isSet: Void = { UISearchBar.appearance().tintColor = UIColor(Palette.ink) }()
}
#endif

/// Room to write as much as one wants. `prompt`: shown in grey while nothing is written.
public struct LongTextField: View {
    private let name: String
    private let prompt: String?
    private let text: String
    private let edit: @MainActor (String) -> Void

    public init(_ name: String, prompt: String? = nil, text: String, edit: @escaping @MainActor (String) -> Void) {
        self.name = name
        self.prompt = prompt
        self.text = text
        self.edit = edit
    }

    public var body: some View {
        TextEditor(text: Binding(reading: text, edit: edit)).textStyle(.reading).scrollContentBackground(.hidden).accessibilityLabel(name)
            .overlay(alignment: .topLeading) {
                if let prompt, text.isEmpty {
                    // Where the editor puts its first letter, and no finger lands on it.
                    Text(prompt).textStyle(.reading, .faint).padding(.horizontal, Space.xs).padding(.vertical, Space.s)
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
    }
}

/// One short answer in a box that shows when it is typed in.
public struct NameField: View {
    private let text: String
    private let isLarge: Bool
    private let edit: @MainActor (String) -> Void
    private let onFocus: (Bool) -> Void
    @FocusState private var isTyping: Bool

    public init(text: String, isLarge: Bool = false, edit: @escaping @MainActor (String) -> Void, onFocus: @escaping (Bool) -> Void = { _ in }) {
        self.text = text
        self.isLarge = isLarge
        self.edit = edit
        self.onFocus = onFocus
    }

    public var body: some View {
        TextField("Name", text: Binding(reading: text, edit: edit)).textFieldStyle(.plain).font(isLarge ? Typeface.live : Typeface.body).focused($isTyping)
            .padding(.horizontal, isLarge ? Space.l : Space.m).frame(height: isLarge ? Metrics.nameField : Metrics.iconButton)
            .background(Palette.card, in: .rect(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(isTyping ? Palette.focus : Palette.edge, lineWidth: isTyping ? Metrics.focusLine : Metrics.hairline))
            .onChange(of: isTyping) { onFocus(isTyping) }
    }

    private var radius: CGFloat { isLarge ? Metrics.fieldRadius : Metrics.rowRadius }
}

extension Binding where Value == String {
    /// Shows what the owner holds and reports a change to it. A field gives its text once more when it closes, so the
    /// same text again is no change.
    @MainActor init(reading text: String, edit: @escaping @MainActor (String) -> Void) {
        self.init(get: { text }, set: { typed in MainActor.assumeIsolated { if typed != text { edit(typed) } } })
    }
}

extension Binding where Value: Equatable & Sendable {
    /// Shows a value and reports the choice of another.
    @MainActor public static func choice(_ value: Value, choose: @escaping @MainActor (Value) -> Void) -> Binding<Value> {
        Binding(get: { value }, set: { chosen in MainActor.assumeIsolated { if chosen != value { choose(chosen) } } })
    }
}
