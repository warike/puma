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
            Wings { SoundBars(app.recorder.levels, look: .dictating) } right: {
                IslandDot(.cancel) { app.dictation.cancel() }
                IslandDot(.finish) { app.dictation.finish() }
            }
        case .noting:
            Wings { SoundBars(app.recorder.levels.suffix(7), look: .noting).onTapGesture { app.openMeeting() } } right: {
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
        case .talk: IslandTalk(app: app).arrives(.veil)
        case .hint(let key): Text.finishHint(key: key).textStyle(.detail, .island).padding(.top, Space.s).arrives(.veil)
        case .words(let text): line(text).arrives(.veil)
        case .card(let card): IslandCard(app: app, card: card).padding(.top, Space.s).arrives(.veil)
        case .toast(let toast): ToastStack([toast], in: .island, act: app.toasts.act, dismiss: app.toasts.dismiss).padding(.top, Space.s).arrives(.veil)
        }
    }

    private func line(_ text: String) -> some View {
        Text(text).textStyle(.body, .island).multilineTextAlignment(.center).padding(.horizontal, Space.xl).frame(maxHeight: .infinity)
    }
}

