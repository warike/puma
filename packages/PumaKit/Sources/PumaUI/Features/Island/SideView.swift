import PumaCore
import SwiftUI

/// Dictation and the notetaker, in a pill at the side of the screen. It can be dragged along it, and to the other side.
struct SideView: View {
    let app: AppModel

    private var island: IslandModel { app.island }

    var body: some View {
        HStack(spacing: Space.xs) {
            if case .card(let card) = island.panel { SideCard(size: SideLayout.size(of: card)) { IslandCard(app: app, card: card) }.transition(.veil) }
            else {
                pill.transition(.opacity)
                beside.transition(.opacity)
            }
        }
        .padding(.leading, Metrics.Side.margin).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .environment(\.layoutDirection, app.side == .left ? .leftToRight : .rightToLeft)
        .animation(.easeOut(duration: Motion.appear), value: island.wings).animation(.easeOut(duration: Motion.appear), value: island.isPointed)
        // Before the buttons: a drag that began on one is not a click.
        .highPriorityGesture(DragGesture(minimumDistance: Space.xs, coordinateSpace: .global)
            .onChanged { island.onDrag($0.translation, false) }.onEnded { island.onDrag($0.translation, true) })
    }

    @ViewBuilder private var pill: some View {
        switch island.wings {
        case .none, .rest: if island.panel == .choices { choices } else { SideMark() }
        case .dictating:
            SideCapsule(height: Metrics.Side.recording) {
                IslandDot(.cancel, size: Metrics.Side.dot) { app.dictation.cancel() }
                SoundBars(app.recorder.levels, look: .white, isStacked: true)
                IslandDot(.finish, size: Metrics.Side.dot) { app.dictation.finish() }
            }
        case .noting:
            VStack(spacing: Metrics.Side.gap) {
                SideCapsule(height: Metrics.Side.noting) {
                    SoundBars(app.recorder.levels.suffix(5), look: .green, isStacked: true)
                    IslandDot(.stop, size: Metrics.Side.dot) { app.notetaker.stop() }
                }
                SideButton("arrow.up.right", "Open the note") { app.openMeeting() }
            }
        case .working: SideCapsule(height: Metrics.Side.recording) { Spinner() }
        }
    }

    private var choices: some View {
        VStack(spacing: Metrics.Side.gap) {
            SideButton("mic.fill", "Dictate **\(app.shortcuts.dictate)**", height: Metrics.Side.microphone) { app.dictation.begin() }
            SideButton("record.circle", "Start Notetaker **\(app.shortcuts.notetaker)**") { app.notetaker.begin() }
            SideButton("note.text", "Notes") { app.openLibrary(page: .notetaker) }
        }
    }

    @ViewBuilder private var beside: some View {
        switch island.panel {
        case .none, .choices, .card: EmptyView()
        case .talk: SideCard(size: SideLayout.talk) { IslandTalk(app: app) }
        case .hint(let key): SideLabel("Press **\(key)** to finish and paste")
        case .words(let text), .notice(let text): SideLabel(words: text)
        }
    }
}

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
