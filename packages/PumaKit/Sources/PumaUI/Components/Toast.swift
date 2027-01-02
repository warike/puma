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
    private let say: (UUID) -> Bool
    @Environment(\.accessibilityReduceMotion) private var isStill

    /// `toasts`: newest first. `act`: its button was pressed. `hold`: the pointer came or left; the pill tells it itself.
    /// `say`: whether VoiceOver says the one in front as it shows; where the same toast can show again, in another tab or
    /// over a sheet, the one who keeps them answers yes once.
    public init(_ toasts: [Toast], in place: Place, act: @escaping (Toast) -> Void, dismiss: @escaping (UUID) -> Void,
                hold: @escaping (Bool) -> Void = { _ in }, say: @escaping (UUID) -> Bool = { _ in true }) {
        self.toasts = place == .island ? Array(toasts.prefix(1)) : toasts
        self.place = place
        self.act = act
        self.dismiss = dismiss
        self.hold = hold
        self.say = say
    }

    public var body: some View {
        ZStack(alignment: .bottom) {
            if let front = toasts.first {
                // Those behind show only their edge: the front one's shape, a little smaller and higher.
                ForEach(Array(toasts.dropFirst().enumerated().reversed()), id: \.element.id) { index, _ in
                    let depth = CGFloat(index + 1)
                    ToastCard(front, in: place, isBehind: true, act: {}, dismiss: {}, say: { _ in false })
                        .scaleEffect(1 - depth * Opacity.toastShrink, anchor: .bottom).offset(y: -depth * Metrics.toastPeek)
                }
                ToastCard(front, in: place, isBehind: false, act: { act(front) }, dismiss: { dismiss(front.id) }, say: say)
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
extension ToastStack {
    /// The height of a toast's button: a finger's target on the phone, the Mac's control beside the pointer.
    #if os(iOS)
    static let actionHeight: CGFloat = Metrics.touch
    #else
    static let actionHeight: CGFloat = Metrics.control
    #endif
}

private struct ToastCard: View {
    private let toast: Toast
    private let place: ToastStack.Place
    private let isBehind: Bool
    private let act: () -> Void
    private let dismiss: () -> Void
    private let say: (UUID) -> Bool
    @Environment(\.announce) private var announce
    @Environment(\.dynamicTypeSize) private var textSize

    init(_ toast: Toast, in place: ToastStack.Place, isBehind: Bool, act: @escaping () -> Void, dismiss: @escaping () -> Void,
         say: @escaping (UUID) -> Bool) {
        self.toast = toast
        self.place = place
        self.isBehind = isBehind
        self.act = act
        self.dismiss = dismiss
        self.say = say
    }

    /// At the largest sizes of the phone's text: every word, and the button under them, so they keep their width.
    private var isLarge: Bool { textSize.isAccessibilitySize && !isIsland }
    /// Two lines each, as on the Mac; at the largest sizes, every word.
    private var lines: Int? { isLarge ? nil : 2 }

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
                Text(toast.title).textStyle(isIsland ? .strong : .bodyStrong, isIsland ? .island : .ink).lineLimit(lines)
                if let line = toast.line { Text(line).textStyle(isIsland ? .detail : .body, isIsland ? .islandSoft : .soft).lineLimit(lines) }
                if isLarge, let action = toast.action { Button(action.name, action: act).buttonStyle(.filled(isMain: true, height: ToastStack.actionHeight)).padding(.top, Space.s) }
            }
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            if !isLarge, let action = toast.action {
                if isIsland { IslandAction(action.name, isMain: true, act: act) } else { Button(action.name, action: act).buttonStyle(.filled(isMain: true, height: ToastStack.actionHeight)) }
            }
            if isIsland { IslandDot(.close, size: Metrics.Island.close, act: dismiss) } else { IconButton("xmark", "Dismiss", edge: .trailing, act: dismiss) }
        }
        .opacity(isBehind ? 0 : 1)
        .padding(.leading, Space.l).padding(.trailing, isIsland ? Space.l : Space.m).padding(.vertical, isIsland ? Space.l : Space.m)
        .modifier(ToastWidth(isIsland: isIsland))
        .modifier(ToastGround(isIsland: isIsland))
        .accessibilityElement(children: isBehind ? .ignore : .contain).accessibilityHidden(isBehind).accessibilityIdentifier(isBehind ? "" : "toast")
        .task(id: isBehind ? nil : toast.id) {
            guard !isBehind, say(toast.id) else { return }
            announce.say([toast.title, toast.line].compactMap(\.self).joined(separator: ". "))
        }
    }
}

/// The Mac's toast is as wide as its line beside a button; the phone's as wide, or as the phone where that is narrower.
private struct ToastWidth: ViewModifier {
    let isIsland: Bool

    func body(content: Content) -> some View {
        #if os(macOS)
        content.frame(width: isIsland ? Metrics.Side.callCard.width : Metrics.toast)
        #else
        if isIsland { content.frame(width: Metrics.Side.callCard.width) } else { content.frame(maxWidth: Metrics.toast) }
        #endif
    }
}

/// How VoiceOver is told a toast: as an announcement of the system. A test hears it instead.
struct Announce: Sendable {
    let say: @MainActor @Sendable (String) -> Void
}

// A key by hand, not `@Entry`: its macro comes with Xcode only, and the app also builds with the Command Line Tools.
private struct AnnounceKey: EnvironmentKey {
    static let defaultValue = Announce { AccessibilityNotification.Announcement($0).post() }
}

extension EnvironmentValues {
    var announce: Announce {
        get { self[AnnounceKey.self] }
        set { self[AnnounceKey.self] = newValue }
    }
}

private struct ToastGround: ViewModifier {
    let isIsland: Bool

    func body(content: Content) -> some View {
        // In the black of the pill the place it stands in is its ground.
        if isIsland { content } else { content.surface(.card).castShadow(.toast) }
    }
}
