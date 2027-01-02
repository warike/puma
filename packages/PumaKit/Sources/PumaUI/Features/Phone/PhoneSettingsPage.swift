import PumaCore
import SwiftUI

/// Settings on the iPhone and the iPad: Puma's own page and cards, under the lists' small headings. The tab bar goes
/// while it is open, so it covers no line.
struct PhoneSettingsPage: View {
    @Bindable var preferences: Preferences

    var body: some View {
        PageScroll {
            VStack(alignment: .leading, spacing: Space.s) {
                SectionHeader("Dictation").padding(.leading, Space.l)
                SettingsCard {
                    SettingRow("Languages", about: "What you speak, in the order you use them") {
                        Dropdown("Languages", choices: Language.all.map { ($0.code, $0.name) }, isOn: { preferences.languages.contains($0) }) { preferences.toggle(language: $0) }
                    }
                    SettingRow("Ready in the background", about: "How long Puma keeps listening for the keyboard") {
                        Dropdown("Ready in the background", selection: $preferences.readyTime, choices: ReadyTime.allCases.map { ($0, $0.name) })
                    }
                    SettingRow("Built-in microphone", about: "Even when headphones are in", isLast: true) {
                        SettingSwitch("Built-in microphone", isOn: $preferences.builtInMicrophone)
                    }
                }
                Text("Everything Puma hears and writes stays on this phone.").textStyle(.body).padding(.horizontal, Space.l).padding(.top, Space.l)
            }
            .padding(Space.page).frame(maxWidth: Metrics.Phone.page).frame(maxWidth: .infinity)
        }
        .pageBar("Settings").tabBarHidden()
    }
}
