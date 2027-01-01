import SwiftUI

extension View {
    /// A control at the end of a row in Settings: all of them are equally wide.
    public func settingWidth() -> some View { buttonSizing(.flexible).frame(width: Metrics.settingControl, alignment: .trailing) }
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
