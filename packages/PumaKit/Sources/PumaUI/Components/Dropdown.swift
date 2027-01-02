import SwiftUI

/// At the end of a row in Settings: the choice made, and a list to choose from. The list is Puma's own card, drawn above
/// the page by `dropdownLayer`, so no later row covers it and no sheet cuts it. One of several, or any of many ticked.
/// Every dropdown is as wide as the others; a long choice is cut, and the whole of it shows under the pointer.
/// On the iPhone and the iPad it is the system's own menu instead: the choice in grey with the up and down arrows, drawn
/// once by its label, and the choices ticked by the system.
public struct Dropdown<Value: Hashable>: View {
    private struct Choice: Identifiable { let id: Value, name: String }
    private let name: String
    private let choices: [Choice]
    private let isChosen: (Value) -> Bool
    private let pick: @MainActor (Value) -> Void
    private let isMany: Bool
    @Environment(Dropdowns.self) private var dropdowns: Dropdowns?
    @FocusState private var isFocused: Bool

    /// One of several.
    public init(_ name: String, selection: Binding<Value>, choices: [(Value, String)]) {
        let current = selection.wrappedValue
        self.init(name, choices: choices, isChosen: { $0 == current }, isMany: false) { selection.wrappedValue = $0 }
    }

    /// Any of many. `isOn`: whether it is ticked. `toggle`: ticks it, or takes the tick away; the list stays open.
    public init(_ name: String, choices: [(Value, String)], isOn: @escaping (Value) -> Bool, toggle: @escaping @MainActor (Value) -> Void) {
        self.init(name, choices: choices, isChosen: isOn, isMany: true, pick: toggle)
    }

    private init(_ name: String, choices: [(Value, String)], isChosen: @escaping (Value) -> Bool, isMany: Bool, pick: @escaping @MainActor (Value) -> Void) {
        self.name = name
        self.choices = choices.map { Choice(id: $0.0, name: $0.1) }
        self.isChosen = isChosen
        self.isMany = isMany
        self.pick = pick
    }

    private var isOpen: Bool { dropdowns?.open == name }

    /// What the button says: the choice, or the ticked ones. A choice that is no line, like a microphone that is gone,
    /// asks for one.
    private var shown: String { Self.shown(choices.filter { isChosen($0.id) }.map(\.name), isMany: isMany) }

    static func shown(_ chosen: [String], isMany: Bool) -> String {
        chosen.isEmpty ? isMany ? "None" : "Choose…" : chosen.joined(separator: ", ")
    }

    #if os(macOS)
    public var body: some View {
        Button(action: toggle) {
            HStack(spacing: Space.s) {
                Text(shown).lineLimit(1).truncationMode(.tail).frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.up.chevron.down").font(Typeface.symbol(10, .semibold)).foregroundStyle(Palette.soft).edgeIcon("The arrows of a dropdown")
            }
        }
        .buttonStyle(.filled()).settingWidth()
        .focused($isFocused)
        .onKeyPress(.return) {
            toggle()
            return .handled
        }
        // The keys go back to it when its list closes; and a list whose dropdown went, with its page, stays closed.
        .onChange(of: isOpen) { wasOpen, _ in if wasOpen { isFocused = true } }
        .onDisappear { if isOpen { dropdowns?.open = nil } }
        .help(shown)
        .accessibilityLabel(name).accessibilityValue(shown)
        .anchorPreference(key: OpenDropdownKey.self, value: .bounds, transform: list)
    }

    private func toggle() { dropdowns?.open = isOpen ? nil : name }
    #else
    /// The system adds no arrows of its own to the menu: its label already draws them, once.
    static var systemArrows: Visibility { .hidden }

    public var body: some View {
        OpenableMenu(title: name) { items } label: { SettingValue(value: shown, arrow: .menu) }
            .menuIndicator(Self.systemArrows)
            // Any of many: the menu stays open for the next tick, as the Mac's list does.
            .menuActionDismissBehavior(isMany ? .disabled : .automatic)
            .accessibilityValue(shown)
    }

    /// One of several is the system's picker, which ticks the one chosen; any of many is a switch for each, ticked while on.
    @ViewBuilder private var items: some View {
        if isMany {
            ForEach(choices) { choice in Toggle(choice.name, isOn: .choice(isChosen(choice.id)) { _ in pick(choice.id) }) }
        } else {
            let values = choices.map(\.id), pick = pick
            Picker(name, selection: .choice(choices.firstIndex { isChosen($0.id) } ?? -1) { pick(values[$0]) }) {
                ForEach(Array(choices.enumerated()), id: \.element.id) { place, choice in Text(choice.name).tag(place) }
            }
            .pickerStyle(.inline).labelsHidden()
        }
    }
    #endif

    /// The open list, handed up with where its dropdown is; none while it is closed.
    private var list: (Anchor<CGRect>) -> OpenDropdown? {
        guard isOpen else { return { _ in nil } }
        let values = choices.map(\.id), pick = pick, name = name, isMany = isMany
        let lines = choices.enumerated().map { OpenDropdown.Line(id: $0.offset, name: $0.element.name, isChosen: isChosen($0.element.id)) }
        return { anchor in
            OpenDropdown(name: name, anchor: anchor, lines: lines, isMany: isMany) { place in
                guard values.indices.contains(place) else { return false }
                pick(values[place])
                return true
            }
        }
    }
}

/// Which dropdown of a window is open, by its name: one at a time.
@MainActor @Observable public final class Dropdowns {
    public var open: String?

    public init() {}
}

/// An open list, as its dropdown hands it up to the layer that draws it.
struct OpenDropdown {
    /// `id`: its place in the list.
    struct Line: Identifiable {
        let id: Int, name: String, isChosen: Bool
    }

    let name: String
    /// Where the dropdown is.
    let anchor: Anchor<CGRect>
    let lines: [Line]
    /// Stays open after a pick: a tick more, or one less.
    let isMany: Bool
    /// Picks the line at a place; false when there is none there any more.
    let pick: @MainActor (Int) -> Bool
}

struct OpenDropdownKey: PreferenceKey {
    static var defaultValue: OpenDropdown? { nil }
    static func reduce(value: inout OpenDropdown?, nextValue: () -> OpenDropdown?) { value = value ?? nextValue() }
}
