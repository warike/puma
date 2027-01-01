import PumaCore
import SwiftUI

/// Everything the person can choose.
struct SettingsSheet: View {
    let app: AppModel
    @Bindable var library: LibraryModel
    @Bindable var preferences: Preferences

    init(app: AppModel) {
        self.app = app
        library = app.library
        preferences = app.preferences
    }

    private var page: LibraryModel.Settings { library.settings ?? .general }

    var body: some View {
        HStack(spacing: 0) {
            SpreadColumn(alignment: .leading, spacing: Space.xs) {
                SectionHeader("Settings").padding(.leading, Space.m).padding(.vertical, Space.m)
                SelectionGroup(page) {
                    ForEach(LibraryModel.Settings.allCases) { item in SideRow(title(item), symbol: symbol(item), isSelected: page == item) { library.settings = item } }
                }
            } bottom: {
                Text("Puma \(app.version)").textStyle(.small, .faint).padding(Space.m)
            }
            .padding(Space.s).frame(width: Metrics.settingsSidebar).pane(.side)
            Hairline(.down)
            PageScroll {
                PageSwitch(page) {
                    VStack(alignment: .leading, spacing: Space.xl) {
                        Title(title(page), .sheet)
                        VStack(spacing: 0) { rows }.padding(.horizontal, Space.l).padding(.vertical, Space.xs).surface(.side)
                    }
                }
                .padding(Metrics.largeControl)
            }
            .growsWindowToShowAll()
            .overlay(alignment: .topTrailing) { IconButton("xmark", "Close", isTipBelow: true, edge: .trailing) { library.settings = nil }.padding(Space.m) }
        }
        .pane(.page).surface(.sheet)
    }

    private func title(_ page: LibraryModel.Settings) -> String {
        switch page {
        case .general: "General"
        case .notetaker: "Notetaker"
        case .summaries: "Agents"
        case .privacy: "Data Privacy"
        }
    }

    private func symbol(_ page: LibraryModel.Settings) -> String {
        switch page {
        case .general: "slider.horizontal.3"
        case .notetaker: "record.circle"
        case .summaries: "text.bubble"
        case .privacy: "checkmark.shield"
        }
    }

    @ViewBuilder private var rows: some View {
        switch page {
        case .general: general
        case .notetaker: notetaker
        case .summaries: SummariesPage(app: app, connections: app.connections, preferences: preferences)
        case .privacy: privacy
        }
    }

    // MARK: Pages

    @ViewBuilder private var general: some View {
        let keys = app.shortcuts
        SettingRow("Shortcuts", about: "Hold \(keys.dictate) and speak, or tap it to start and again to finish. \(keys.notetaker) starts the notetaker.") {
            Button("Change") { app.keyboard.isShown = true }.buttonStyle(.filled()).settingWidth()
        }
        if !app.canPaste {
            SettingRow("Paste where you type", about: "Needs Accessibility, which is off") {
                Button("Turn on") { app.allowPasting() }.buttonStyle(.filled(isMain: true))
            }
        }
        SettingRow("Microphone", about: "What dictation and the notetaker listen to") {
            ChoicePicker("Microphone", selection: $preferences.microphone, choices: [(nil, "Same as macOS")] + app.microphones.map { ($0.id, $0.name) })
        }
        SettingRow("My languages", about: preferences.languages.map(Language.name(of:)).joined(separator: " · ")) {
            TickMenu("Change", items: Language.all, title: \.name, isOn: { preferences.languages.contains($0.code) }) { preferences.toggle(language: $0.code) }
                .settingWidth()
        }
        SettingRow("Controls", about: preferences.place == .side ? "A pill at the side. Drag it to where you want it" : "In the black around the camera") {
            ChoicePicker("Controls", selection: $preferences.place, choices: [(.side, "Side of the screen"), (.notch, "Notch")])
        }
        SettingRow("Theme") { ChoicePicker("Theme", selection: $preferences.theme, choices: Preferences.Theme.allCases.map { ($0, $0.rawValue.capitalized) }) }
        SettingRow("Live text", about: "Shows the words while you dictate") { SettingSwitch("Live text", isOn: $preferences.liveText) }
        SettingRow("Your name", about: "How you are shown in transcripts", isLast: true) {
            NameField(text: preferences.me) { preferences.me = $0 }.settingWidth()
        }
    }

    @ViewBuilder private var notetaker: some View {
        SettingRow("Hear calls", about: "Writes down the others too, not only your microphone") { SettingSwitch("Hear calls", isOn: $preferences.hearsMac) }
        SettingRow("Notice meetings", about: "Offers the notetaker when an app starts a call, and stops when the call ends") {
            SettingSwitch("Notice meetings", isOn: $preferences.noticesCalls)
        }
        SettingRow("Calendar", about: app.agenda.isConnected ? "Connected through the calendars on this Mac" : "Names notes and people, and tells you when a meeting starts",
                   isLast: true) {
            if app.agenda.isConnected { Button("Accounts") { app.openAccounts() }.buttonStyle(.filled()) }
            else { Button("Connect") { app.agenda.connect() }.buttonStyle(.filled(isMain: true)) }
        }
    }

    @ViewBuilder private var privacy: some View {
        SettingRow("Speech", about: "Turned into text on this Mac. The sound itself is never saved or sent")
        SettingRow("Voices", about: "Told apart on this Mac, for each meeting on its own. No voice is remembered")
        SettingRow("Summaries and answers", about: whoReads)
        SettingRow("Your notes", about: "One file each, on this Mac only", isLast: true) { Button("Show in Finder") { app.open(library.folder) }.buttonStyle(.filled()) }
    }

    private var whoReads: String {
        switch preferences.writer {
        case .claude, .chatgpt: preferences.writer?.provider?.sent ?? ""
        case .mac: app.isReady(.mac) ? "Written on this Mac. Nothing leaves it" : "Needs Apple Intelligence, which is off. Turn it on in System Settings"
        case nil: "Nobody reads your meetings"
        }
    }
}
