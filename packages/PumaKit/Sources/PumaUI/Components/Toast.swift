import PumaCore
import SwiftUI

/// Puma's one kind of alert. In the corner of a window the newest stands in front and the others peek out behind it; in
/// the black where the cards of the pill appear, the newest stands alone. Pointing at them holds their time.
public struct ToastStack: View {
    public enum Place: Sendable { case window, island }
    private let toasts: [Toast]
    private let place: Place
    private let act: (Toast) -> Void
    private let dismiss: (UUID) -> Void
    private let hold: (Bool) -> Void
    @Environment(\.accessibilityReduceMotion) private var isStill

    /// `toasts`: newest first. `act`: its button was pressed. `hold`: the pointer came or left; the pill tells it itself.
    public init(_ toasts: [Toast], in place: Place, act: @escaping (Toast) -> Void, dismiss: @escaping (UUID) -> Void,
                hold: @escaping (Bool) -> Void = { _ in }) {
        self.toasts = place == .island ? Array(toasts.prefix(1)) : toasts
        self.place = place
        self.act = act
        self.dismiss = dismiss
        self.hold = hold
    }

    public var body: some View {
        ZStack(alignment: .bottom) {
            if let front = toasts.first {
                // Those behind show only their edge: the front one's shape, a little smaller and higher.
                ForEach(Array(toasts.dropFirst().enumerated().reversed()), id: \.element.id) { index, _ in
                    let depth = CGFloat(index + 1)
                    ToastCard(front, in: place, isBehind: true, act: {}, dismiss: {})
                        .scaleEffect(1 - depth * Opacity.toastShrink, anchor: .bottom).offset(y: -depth * Metrics.toastPeek)
                }
                ToastCard(front, in: place, isBehind: false) { act(front) } dismiss: { dismiss(front.id) }
                    .id(front.id).arrives(place == .window ? .rise : .veil)
            }
        }
        .padding(.top, CGFloat(max(toasts.count - 1, 0)) * Metrics.toastPeek)
        .animation(Motion.fade(isStill: isStill), value: toasts.map(\.id))
        .onPoint(hold)
    }
}

/// One toast: a sign for success, warning and danger, the title and one quiet line, then its button and the cross, on
/// their middle.
private struct ToastCard: View {
    private let toast: Toast
    private let place: ToastStack.Place
    private let isBehind: Bool
    private let act: () -> Void
    private let dismiss: () -> Void

    init(_ toast: Toast, in place: ToastStack.Place, isBehind: Bool, act: @escaping () -> Void, dismiss: @escaping () -> Void) {
        self.toast = toast
        self.place = place
        self.isBehind = isBehind
        self.act = act
        self.dismiss = dismiss
    }

    private var isIsland: Bool { place == .island }

    private var sign: (symbol: String, color: Color)? {
        switch toast.tone {
        case .plain: nil
        case .success: ("checkmark.circle.fill", isIsland ? Palette.Island.voice : Palette.good)
        case .warning: ("exclamationmark.triangle.fill", isIsland ? Palette.amber : Palette.caution)
        case .danger: ("exclamationmark.circle.fill", isIsland ? Palette.Island.stop : Palette.alarm)
        }
    }

    var body: some View {
        HStack(spacing: Space.m) {
            if let sign {
                // lint:allow edge-icon a sign on the card, no control: nothing to press around it
                Image(systemName: sign.symbol).font(Typeface.symbol(16)).foregroundStyle(sign.color).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(toast.title).textStyle(isIsland ? .strong : .bodyStrong, isIsland ? .island : .ink).lineLimit(2)
                if let line = toast.line { Text(line).textStyle(isIsland ? .detail : .body, isIsland ? .islandSoft : .soft).lineLimit(2) }
            }
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            if let action = toast.action {
                if isIsland { IslandAction(action.name, isMain: true, act: act) } else { Button(action.name, action: act).buttonStyle(.filled(isMain: true)) }
            }
            if isIsland { IslandDot(.close, size: Metrics.Island.close, act: dismiss) } else { IconButton("xmark", "Dismiss", edge: .trailing, act: dismiss) }
        }
        .opacity(isBehind ? 0 : 1)
        .padding(.leading, Space.l).padding(.trailing, isIsland ? Space.l : Space.m).padding(.vertical, isIsland ? Space.l : Space.m)
        .frame(width: isIsland ? Metrics.Side.callCard.width : nil)
        // A window's toast is as wide as its line beside a button, or as the phone where that is narrower.
        .frame(maxWidth: isIsland ? nil : Metrics.toast)
        .modifier(ToastGround(isIsland: isIsland))
        .accessibilityElement(children: isBehind ? .ignore : .contain).accessibilityHidden(isBehind).accessibilityIdentifier(isBehind ? "" : "toast")
        .task(id: isBehind ? nil : toast.id) {
            guard !isBehind else { return }
            AccessibilityNotification.Announcement([toast.title, toast.line].compactMap(\.self).joined(separator: ". ")).post()
        }
    }
}

private struct ToastGround: ViewModifier {
    let isIsland: Bool

    func body(content: Content) -> some View {
        // In the black of the pill the place it stands in is its ground.
        if isIsland { content } else { content.surface(.card).castShadow(.toast) }
    }
}
