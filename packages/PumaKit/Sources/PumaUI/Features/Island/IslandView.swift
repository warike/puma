import PumaCore
import SwiftUI

/// Dictation and the notetaker, in the black around the camera.
struct IslandView: View {
    let app: AppModel
    /// How wide the camera area of this screen is.
    let notch: Double

    private var island: IslandModel { app.island }

    var body: some View {
        LiquidStage(IslandLayout.outline(wings: island.wings, panel: island.panel, pointed: island.pointed, notch: notch), icons: icons) {
            ZStack(alignment: .top) {
                wings.frame(height: Metrics.Island.wingHeight).padding(.horizontal, Metrics.Island.wingInset)
                panel.padding(.top, Metrics.Island.panelTop)
            }
        }
    }

    private var icons: [LiquidIcon] {
        guard island.panel == .choices || (island.panel == .none && island.wings == .rest) else { return [] }
        return [
            LiquidIcon(0, "mic", "Dictate", rest: .left) { app.dictation.begin() },
            LiquidIcon(1, "doc.text", "Notes", rest: .behindCamera) { app.openLibrary(page: .notetaker) },
            LiquidIcon(2, "macwindow", "Show app", rest: .behindCamera) { app.openLibrary(page: .home) },
            LiquidIcon(3, "record.circle", "Notetaker", rest: .right) { app.notetaker.begin() },
        ]
    }

    // MARK: Beside the camera

    @ViewBuilder private var wings: some View {
        switch island.wings {
        case .none, .rest: EmptyView()
        case .dictating:
            Wings { SoundBars(app.recorder.levels, look: .white) } right: {
                IslandDot(.cancel) { app.dictation.cancel() }
                IslandDot(.finish) { app.dictation.finish() }
            }
        case .noting:
            Wings { SoundBars(app.recorder.levels.suffix(7), look: .green).onTapGesture { app.openMeeting() } } right: {
                IslandDot(.stop) { app.notetaker.stop() }
                IslandDot(.open) { app.openMeeting() }
            }
        case .working: Wings { Spinner() } right: { EmptyView() }
        }
    }

    // MARK: Under it

    @ViewBuilder private var panel: some View {
        switch island.panel {
        case .none, .choices: EmptyView()
        case .talk: IslandTalk(app: app).transition(.veil)
        case .hint(let key): Text("Press **\(key)** to finish and paste").textStyle(.detail, .island).padding(.top, Space.s).transition(.veil)
        case .words(let text), .notice(let text): line(text).transition(.veil)
        case .card(let card): IslandCard(app: app, card: card).padding(.top, Space.s).transition(.veil)
        }
    }

    private func line(_ text: String) -> some View {
        Text(text).textStyle(.body, .island).multilineTextAlignment(.center).padding(.horizontal, Space.xl).frame(maxHeight: .infinity)
    }
}

/// Two sides with the camera between them.
private struct Wings<Left: View, Right: View>: View {
    @ViewBuilder let left: Left
    @ViewBuilder let right: Right

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: Space.s) { left }.frame(width: Metrics.Island.wing)
            Spacer(minLength: 0)
            HStack(spacing: Space.s) { right }.frame(width: Metrics.Island.wing)
        }
        .transition(.veil)
    }
}
