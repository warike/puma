import PumaCore
import SwiftUI

/// Dictation and the notetaker, in the black around the camera.
struct IslandView: View {
    let app: AppModel
    /// How wide the camera area of this screen is.
    let notch: Double

    private var island: IslandModel { app.island }

    var body: some View {
        LiquidStage(IslandLayout.outline(wings: island.wings, panel: island.panel, notch: notch)) {
            ZStack(alignment: .top) {
                wings.frame(height: Metrics.Island.wingHeight).padding(.horizontal, Metrics.Island.wingInset)
                panel.padding(.top, Metrics.Island.panelTop)
            }
        }
    }

    // MARK: Beside the camera

    @ViewBuilder private var wings: some View {
        switch island.wings {
        case .none: EmptyView()
        case .rest:
            Wings {
                IslandChoice("mic", "Dictate", look: .glyph) { app.dictation.begin() }
            } right: {
                IslandChoice("record.circle", "Start notetaker", look: .glyph) { app.notetaker.begin() }
            }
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
        case .none: EmptyView()
        case .choices: choices.transition(.veil)
        case .talk: talk.transition(.veil)
        case .hint(let key): Text("Press **\(key)** to finish and paste").textStyle(.detail, .island).padding(.top, Space.s).transition(.veil)
        case .words(let text), .notice(let text): line(text).transition(.veil)
        case .card(.call(let call)): CallCard(call: call) { app.accept(call) }.transition(.veil)
        case .card(.stopped): StoppedCard { app.notetaker.resume() }.transition(.veil)
        case .card(.question(let question)): QuestionCard(question: question) { app.answer(question, isYes: $0) }.transition(.veil)
        }
    }

    private var choices: some View {
        HStack(spacing: Space.s) {
            IslandChoice("mic", "Dictate") { app.dictation.begin() }
            IslandChoice("record.circle", "Notetaker") { app.notetaker.begin() }
            IslandChoice("doc.text", "Notes") { app.openLibrary() }
            IslandChoice.more { island.onMore() }
        }
        .padding(.top, Space.s)
    }

    private var talk: some View {
        Group {
            if app.meeting.turns.isEmpty { Text("Listening…").textStyle(.live, .islandSoft).frame(maxHeight: .infinity) }
            else { Conversation(app.meeting.turns, voices: app.meeting.voices).padding(.leading, Space.l) }
        }
        .environment(\.colorScheme, .dark)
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
