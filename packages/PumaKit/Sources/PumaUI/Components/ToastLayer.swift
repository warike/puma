import Observation
import SwiftUI

/// Where the toasts of a window stand: the bottom of the stack and its right edge, from the top left of the window. No
/// right edge: as far from the window's as from its bottom.
private struct ToastCorner: Equatable {
    var bottom: CGFloat
    var trailing: CGFloat?
    /// The room a sheet makes: it wins over what is on the page under the sheet.
    var isSlot = false
}

/// What says where the toasts stand: the room of the sheet on top, drawn last; else the highest of what they stand above,
/// like an answer over the bar to ask anything.
private struct ToastFloor: PreferenceKey {
    static let defaultValue: ToastCorner? = nil

    static func reduce(value: inout ToastCorner?, nextValue: () -> ToastCorner?) {
        guard let next = nextValue() else { return }
        guard let now = value else { return value = next }
        if next.isSlot || (!now.isSlot && next.bottom < now.bottom) { value = next }
    }
}

/// How tall the toasts of the window stand now: a sheet makes that much room for them.
@MainActor @Observable final class ToastRoom {
    var height: CGFloat = 0
}

/// Puts the toasts in the bottom right corner of the window, as far from its edges as from what they stand above.
private struct ToastLayer<Stack: View>: ViewModifier {
    let toasts: Stack
    @State private var window: CGSize = .zero
    @State private var room = ToastRoom()

    func body(content: Content) -> some View {
        content
            .environment(room)
            .overlayPreferenceValue(ToastFloor.self, alignment: .bottomTrailing) { corner in
                toasts.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { room.height = $0 }
                    .padding(.trailing, corner?.trailing.map { max(window.width - $0, 0) } ?? Space.xl)
                    .padding(.bottom, corner.map { max(window.height - $0.bottom, 0) } ?? Space.xl)
            }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { window = $0 }
    }
}

/// A bar at the foot of a page: the toasts stand above it, as far from it as from the edge of the window.
private struct StandsUnderToasts: ViewModifier {
    @State private var top: CGFloat?

    func body(content: Content) -> some View {
        content.onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { top = $0 }
            .preference(key: ToastFloor.self, value: top.map { ToastCorner(bottom: $0 - Space.xl) })
    }
}

/// The room in a sheet where the toasts of its window stand, above its foot: as tall as they are, and nothing without
/// them. What is above it gives way, so they cover no button of the sheet.
public struct ToastSlot: View {
    @Environment(ToastRoom.self) private var room: ToastRoom?
    @State private var frame: CGRect = .zero

    public init() {}

    private var height: CGFloat { (room?.height ?? 0) > 0 ? (room?.height ?? 0) + 2 * Space.m : 0 }

    public var body: some View {
        Color.clear.frame(height: height)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
            .preference(key: ToastFloor.self, value: ToastCorner(bottom: frame.maxY - Space.m, trailing: frame.maxX - Space.xxl, isSlot: true))
    }
}

extension View {
    /// On the whole page of a window: `toasts` stand in its bottom right corner.
    public func toastLayer(@ViewBuilder _ toasts: () -> some View) -> some View { modifier(ToastLayer(toasts: toasts())) }

    /// A bar at the foot of a page: the toasts of the window stand above it, never over its buttons.
    func standsUnderToasts() -> some View { modifier(StandsUnderToasts()) }
}
