import PumaCore
import SwiftUI

/// Who writes summaries and answers: Claude, ChatGPT or This Mac, each connected on its own card. Asks the command lines
/// whether they are signed in when it shows, never while it does not.
struct SummariesPage: View {
    let app: AppModel
    let connections: ConnectionsModel
    @Bindable var preferences: Preferences

    var body: some View {
        VStack(spacing: Space.m) {
            SettingRow("Who writes them", about: about, isLast: true) {
                ChoicePicker("Who writes them", selection: .choice(preferences.writer) { app.choose($0) },
                             choices: Provider.allCases.map { ($0.writer, $0.name) } + [(.mac, "This Mac"), (nil, "Off")])
            }
            ForEach(Provider.allCases) { provider in
                ConnectCard(provider, step: connections.step(provider), isChosen: preferences.writer == provider.writer, actions: actions(provider))
            }
            MacCard(isReady: app.isReady(.mac), isChosen: preferences.writer == .mac) { app.choose(.mac) }
        }
        .padding(.vertical, Space.l)
        .task { connections.refresh() }
    }

    private var about: String {
        guard let writer = preferences.writer else { return "Nobody reads your meetings" }
        return writer.provider.map { "\($0.name), through \($0.tool) on this Mac" } ?? "This Mac"
    }

    private func actions(_ provider: Provider) -> ConnectActions {
        ConnectActions(connect: { connections.connect(provider) }, cancel: { connections.cancel(provider) }, disconnect: { connections.disconnect(provider) },
                       use: { app.choose(provider.writer) }, getTool: { connections.getTool(provider) }, openPage: { connections.openPage(provider) },
                       paste: { connections.paste($0, isAsked: $1) })
    }
}
