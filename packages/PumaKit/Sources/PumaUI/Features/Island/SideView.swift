import PumaCore
import SwiftUI

/// Dictation and the notetaker, in a pill at the side of the screen. It can be dragged along it, and to the other side.
struct SideView: View {
    let app: AppModel

    private var island: IslandModel { app.island }

    var body: some View {
        HStack(spacing: Metrics.Side.gap) {
            if case .card(let card) = island.panel { SideCard(size: SideLayout.size(of: card)) { IslandCard(app: app, card: card) }.arrives(.veil) }
            else if case .toast(let toast) = island.panel, island.wings == .none { toastCard(toast).arrives(.veil) } else {
                pill.arrives(.fade)
                beside.arrives(.fade)
            }
        }
        .padding(.leading, Metrics.Side.margin).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .environment(\.layoutDirection, app.side == .left ? .leftToRight : .rightToLeft)
        .eases(with: island.wings).eases(with: island.isPointed)
        // Before the buttons: a drag that began on one is not a click.
        .highPriorityGesture(DragGesture(minimumDistance: Space.xs, coordinateSpace: .global)
            .onChanged { island.onDrag($0.translation, false) }.onEnded { island.onDrag($0.translation, true) })
    }

    @ViewBuilder private var pill: some View {
        switch island.wings {
        case .none, .rest: choices
        case .dictating:
            SideCapsule(height: Metrics.Side.recording) {
                IslandDot(.cancel, size: Metrics.Side.dot) { app.dictation.cancel() }
                SoundBars(app.recorder.levels, look: .dictating, isStacked: true)
                IslandDot(.finish, size: Metrics.Side.dot) { app.dictation.finish() }
            }
        case .noting:
            VStack(spacing: Metrics.Side.gap) {
                SideCapsule(height: Metrics.Side.noting) {
                    SoundBars(app.recorder.levels.suffix(5), look: .noting, isStacked: true)
                    IslandDot(.stop, size: Metrics.Side.dot) { app.notetaker.stop() }
                }
                SideButton("arrow.up.right", "Open the note") { app.openMeeting() }
            }
        case .working: SideCapsule(height: Metrics.Side.recording) { Spinner() }
        }
    }

    private var choices: some View {
        SideChoices(isOpen: island.panel == .choices, [
            SideChoice("mic.fill", "Dictate", key: app.shortcuts.dictate, height: Metrics.Side.microphone) { app.dictation.begin() },
            SideChoice("record.circle", "Start Notetaker", key: app.shortcuts.notetaker) { app.notetaker.begin() },
            SideChoice("note.text", "Notes") { app.openLibrary(page: .notetaker) },
        ])
    }

    @ViewBuilder private var beside: some View {
        switch island.panel {
        case .none, .choices, .card: EmptyView()
        // While it records the pill stays, and the toast stands beside it.
        case .toast(let toast): toastCard(toast)
        case .talk: SideCard(size: Metrics.Side.talk) { IslandTalk(app: app) }
        case .hint(let key): SideLabel(Text.finishHint(key: key))
        case .words(let text): SideLabel(words: text)
        }
    }

    private func toastCard(_ toast: Toast) -> some View {
        SideCard(size: SideLayout.size(of: toast)) { ToastStack([toast], in: .island, act: app.toasts.act, dismiss: app.toasts.dismiss) }
    }
}
