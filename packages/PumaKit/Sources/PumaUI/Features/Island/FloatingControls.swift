import SwiftUI

/// The controls where the person wants them.
struct FloatingControls: View {
    let app: AppModel
    /// How wide the camera area of this screen is.
    let notch: Double

    var body: some View {
        switch app.preferences.place {
        case .side: SideView(app: app)
        case .notch: IslandView(app: app, notch: notch)
        }
    }
}
