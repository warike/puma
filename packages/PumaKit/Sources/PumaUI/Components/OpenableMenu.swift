import SwiftUI

/// A menu. macOS opens it over the screen and waits for a choice, so for a test it lies open on the page.
struct OpenableMenu<Items: View, Label: View>: View {
    /// What VoiceOver calls it.
    let title: String
    @ViewBuilder let items: Items
    @ViewBuilder let label: Label
    @Environment(\.laysMenusOpen) private var isOpen

    var body: some View { if isOpen { VStack { items } } else { Menu { items } label: { label }.accessibilityLabel(title) } }
}

private struct LaysMenusOpen: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// For a test that presses everything.
    var laysMenusOpen: Bool {
        get { self[LaysMenusOpen.self] }
        set { self[LaysMenusOpen.self] = newValue }
    }
}
