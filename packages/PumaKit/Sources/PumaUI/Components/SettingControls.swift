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

    public init(_ name: String, selection: Binding<Value>, choices: [(Value, String)]) {
        self.name = name
        _selection = selection
        self.choices = choices.map { Choice(id: $0.0, name: $0.1) }
    }

    public var body: some View {
        Picker(name, selection: $selection) { ForEach(choices) { Text($0.name).tag($0.id) } }.labelsHidden().settingWidth()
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
