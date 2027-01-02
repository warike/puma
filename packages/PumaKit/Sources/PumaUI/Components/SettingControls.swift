import SwiftUI

extension View {
    /// A control at the end of a row in Settings: all of them are equally wide.
    public func settingWidth() -> some View { buttonSizing(.flexible).frame(width: Metrics.settingControl, alignment: .trailing) }
}

/// On or off, at the end of a row in Settings.
public struct SettingSwitch: View {
    private let name: String
    private let tint: Color?
    @Binding private var isOn: Bool

    public init(_ name: String, isOn: Binding<Bool>) {
        self.init(name, isOn: isOn, tint: nil)
    }

    /// `tint`: the colour of the switch while it is on, over the row's, as the system's own Settings draw it in a
    /// picture of them.
    init(_ name: String, isOn: Binding<Bool>, tint: Color?) {
        self.name = name
        self.tint = tint
        _isOn = isOn
    }

    public var body: some View {
        if let tint { toggle.tint(tint) } else { toggle }
    }

    private var toggle: some View { Toggle(name, isOn: $isOn).toggleStyle(.switch).labelsHidden() }
}

/// The rows of a group of Settings on their ground. On the Mac the group stands on the sheet's side colour; on the iPhone
/// and the iPad on a card with its edge, as the lists' cards, so that it shows in dark too.
public struct SettingsCard<Rows: View>: View {
    private let rows: Rows

    public init(@ViewBuilder rows: () -> Rows) { self.rows = rows() }

    public var body: some View {
        VStack(spacing: 0) { rows }.padding(.horizontal, Space.l).padding(.vertical, Space.xs).surface(Self.ground)
    }

    static var ground: Surface {
        #if os(macOS)
        .side
        #else
        .card
        #endif
    }
}

/// What a row of Settings is set to, in grey, and the arrow after it: `next` for a row that leads to a page of its own,
/// `menu` for the up and down arrows of a menu. It takes a finger's room on touch. Made by `SettingRow` and `Dropdown`.
public struct SettingValue: View {
    enum Arrow {
        case next, menu

        var symbol: String { self == .next ? "chevron.right" : "chevron.up.chevron.down" }
    }

    let value: String
    let arrow: Arrow

    public var body: some View {
        HStack(spacing: Space.xs) {
            if !value.isEmpty { Text(value).textStyle(.body, .soft).lineLimit(1) }
            Image(systemName: arrow.symbol).font(Typeface.symbol(12, .semibold)).foregroundStyle(Palette.faint).edgeIcon("The arrow of a setting")
                .accessibilityHidden(true)
        }
        .touchRoom()
    }
}
