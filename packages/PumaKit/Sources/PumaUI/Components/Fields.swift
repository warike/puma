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

/// Room to write as much as one wants.
public struct LongTextField: View {
    private let name: String
    private let text: String
    private let edit: @MainActor (String) -> Void

    public init(_ name: String, text: String, edit: @escaping @MainActor (String) -> Void) {
        self.name = name
        self.text = text
        self.edit = edit
    }

    public var body: some View {
        TextEditor(text: Binding(reading: text, edit: edit)).textStyle(.reading).scrollContentBackground(.hidden).accessibilityLabel(name)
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

extension Binding where Value == Bool {
    /// A switch for one member of a set.
    @MainActor public static func isMember(_ isOn: Bool, toggle: @escaping @MainActor () -> Void) -> Binding<Bool> { choice(isOn) { _ in toggle() } }
}
