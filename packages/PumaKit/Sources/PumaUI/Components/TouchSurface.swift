import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Fingers on a part of the screen, for keys that type as fast as two thumbs: each finger that lands is told at once,
/// even while another is still down, and from then on only the newest one is followed, to its lift or until iOS takes
/// the touch away (a swipe home, Control Centre, a call). VoiceOver does not see it: the keys under it answer VoiceOver.
struct TouchSurface: View {
    /// What the newest finger did. `moved`: where it is, and where it landed.
    enum Event: Equatable, Sendable {
        case down(CGPoint)
        case moved(CGPoint, from: CGPoint)
        case up
        /// iOS took the touch away, or the surface went away under it: nothing it held may count.
        case cancelled
    }

    let report: (Event) -> Void
    #if !os(iOS)
    /// Where the pointer went down, while it is.
    @State private var start: CGPoint?
    #endif

    var body: some View {
        #if os(iOS)
        Fingers(report: report).accessibilityHidden(true)
        #else
        // The Mac shows the keys only in tests and the walk: one pointer, whose lift or loss ends the touch.
        Color.clear.contentShape(.rect).accessibilityHidden(true)
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                if start == nil {
                    start = drag.startLocation
                    report(.down(drag.startLocation))
                } else {
                    report(.moved(drag.location, from: drag.startLocation))
                }
            }.onEnded { _ in
                start = nil
                report(.up)
            })
        #endif
    }
}

#if os(iOS)
/// UIKit's touches, which tell each finger apart and say when iOS cancels them, as a gesture of SwiftUI does not.
private struct Fingers: UIViewRepresentable {
    let report: (TouchSurface.Event) -> Void

    func makeUIView(context: Context) -> FingersView {
        let view = FingersView()
        view.report = report
        return view
    }

    func updateUIView(_ view: FingersView, context: Context) { view.report = report }

    static func dismantleUIView(_ view: FingersView, coordinator: ()) { view.letGo() }
}

private final class FingersView: UIView {
    var report: (TouchSurface.Event) -> Void = { _ in }
    /// The newest finger down, and where it landed: the only one followed.
    private var newest: (touch: UITouch, start: CGPoint)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { return nil }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
            let start = touch.location(in: self)
            newest = (touch, start)
            report(.down(start))
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let newest, touches.contains(newest.touch) else { return }
        report(.moved(newest.touch.location(in: self), from: newest.start))
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { end(touches, as: .up) }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { end(touches, as: .cancelled) }

    /// The surface leaves the screen with a finger still on it.
    func letGo() {
        guard newest != nil else { return }
        newest = nil
        report(.cancelled)
    }

    private func end(_ touches: Set<UITouch>, as event: TouchSurface.Event) {
        guard let newest, touches.contains(newest.touch) else { return }
        self.newest = nil
        report(event)
    }
}
#endif
