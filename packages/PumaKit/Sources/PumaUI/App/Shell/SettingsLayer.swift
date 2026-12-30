import SwiftUI

/// Settings, over whichever page is open. Pages do not know each other, so the shell puts one on the other.
struct SettingsLayer: View {
    let app: AppModel
    var body: some View { SettingsSheet(app: app) }
}
