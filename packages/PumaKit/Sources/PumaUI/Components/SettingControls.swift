import SwiftUI

extension View {
    /// The room a control has at the end of a row in Settings. It stands against the edge, below the switches.
    public func settingWidth() -> some View { frame(width: Metrics.settingControl, alignment: .trailing) }
}

/// One of several, at the end of a row in Settings.
public struct ChoicePicker<Value: Hashable & Sendable>: View {
    private struct Choice: Identifiable { let id: Value, name: String }
    private let name: String
    @Binding private var selection: Value
    private let choices: [Choice]
    @Environment(\.laysMenusOpen) private var isOpen

    public init(_ name: String, selection: Binding<Value>, choices: [(Value, String)]) {
        self.name = name
        _selection = selection
        self.choices = choices.map { Choice(id: $0.0, name: $0.1) }
    }

    @ViewBuilder public var body: some View {
        let picker = Picker(name, selection: $selection) { ForEach(choices) { Text($0.name).tag($0.id) } }.labelsHidden()
        if isOpen { picker.pickerStyle(.radioGroup) } else { picker.settingWidth() }
    }
}

/// On or off, at the end of a row in Settings.
public struct SettingSwitch: View {
    private let name: String
    @Binding private var isOn: Bool

    public init(_ name: String, isOn: Binding<Bool>) {
        self.name = name
        _isOn = isOn
    }

    public var body: some View { Toggle(name, isOn: $isOn).toggleStyle(.switch).labelsHidden() }
}

/// Several of many, ticked in a menu at the end of a row in Settings.
public struct TickMenu<Item: Identifiable>: View {
    private let name: String
    private let items: [Item]
    private let title: (Item) -> String
    private let isOn: (Item) -> Bool
    private let toggle: @MainActor (Item) -> Void

    /// `title`: what a row says. `isOn`: whether it is ticked. `toggle`: ticks it, or takes the tick away.
    public init(_ name: String, items: [Item], title: @escaping (Item) -> String, isOn: @escaping (Item) -> Bool,
                toggle: @escaping @MainActor (Item) -> Void) {
        self.name = name
        self.items = items
        self.title = title
        self.isOn = isOn
        self.toggle = toggle
    }

    public var body: some View {
        OpenableMenu(title: name) {
            ForEach(items) { item in
                Toggle(title(item), isOn: .isMember(isOn(item)) { toggle(item) })
            }
        } label: { Text(name) }
    }
}
