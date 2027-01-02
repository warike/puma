import SwiftUI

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
    /// draw `SearchField` in their header instead. It reports what was typed; the owner keeps it.
    @ViewBuilder public func pageSearch(_ prompt: String, text: String, place: SearchPlace = .page, edit: @escaping @MainActor (String) -> Void) -> some View {
        #if os(iOS)
        switch place {
        case .page: searchable(text: Binding(reading: text, edit: edit), placement: .navigationBarDrawer(displayMode: .always), prompt: Text(prompt))
        case .list: searchable(text: Binding(reading: text, edit: edit), placement: .sidebar, prompt: Text(prompt))
        }
        #else
        // The Mac's pages draw their own SearchField.
        self
        #endif
    }

    /// The system's search field on a page of the iPhone, shown only while `isShown`, as after the header's search
    /// button; iOS's own Cancel hides it again through `show(false)`.
    @ViewBuilder public func pageSearch(_ prompt: String, text: String, isShown: Bool, show: @escaping @MainActor (Bool) -> Void,
                                        edit: @escaping @MainActor (String) -> Void) -> some View {
        #if os(iOS)
        // Only while shown: the system would otherwise keep the field under the header for good.
        if isShown {
            searchable(text: Binding(reading: text, edit: edit), isPresented: .choice(isShown, choose: show),
                       placement: .navigationBarDrawer(displayMode: .always), prompt: Text(prompt))
        } else {
            self
        }
        #else
        self
        #endif
    }
}

/// The large title of a note, edited in place. It reports what was typed; the owner keeps it.
public struct TitleField: View {
    private let prompt: String
    private let text: String
    private let edit: @MainActor (String) -> Void

    public init(_ prompt: String, text: String, edit: @escaping @MainActor (String) -> Void) {
        self.prompt = prompt
        self.text = text
        self.edit = edit
    }

    public var body: some View {
        TextField(prompt, text: Binding(reading: text, edit: edit), prompt: Text(prompt).foregroundStyle(Palette.faint))
            .textFieldStyle(.plain).textStyle(.noteTitle)
    }
}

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
