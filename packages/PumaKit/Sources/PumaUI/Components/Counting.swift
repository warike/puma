import SwiftUI

/// Counts from nothing up to `value` once, as it comes on the screen, and then stands still; at once for someone who
/// asked for less motion. A later change of `value` jumps to it.
public struct CountUp<Content: View>: View {
    private let value: Double
    private let content: (Double) -> Content
    @State private var shown = 0.0
    @Environment(\.accessibilityReduceMotion) private var isStill

    public init(to value: Double, @ViewBuilder content: @escaping (Double) -> Content) {
        self.value = value
        self.content = content
    }

    public var body: some View {
        // A new identity when less motion is asked for ends a count on its way.
        CountStep(at: isStill ? value : shown, content: content).id(isStill)
            .task {
                if isStill { shown = value } else { withAnimation(.easeOut(duration: Motion.count)) { shown = value } }
            }
            .onChange(of: value) { shown = value }
    }
}

/// What `CountUp` shows at each step of the way.
private struct CountStep<Content: View>: View, @MainActor Animatable {
    var at: Double
    let content: (Double) -> Content

    var animatableData: Double {
        get { at }
        set { at = newValue }
    }

    var body: some View { content(at) }
}

/// A large number that counts up as it comes on the screen, with `words` made of it; read out whole.
public struct CountingNumber: View {
    private let value: Int
    private let words: (Int) -> String

    public init(_ value: Int, words: @escaping (Int) -> String = { $0.formatted() }) {
        self.value = value
        self.words = words
    }

    public var body: some View {
        CountUp(to: Double(value)) { Text(words(Int($0.rounded()))) }
            .textStyle(.bigFigure).steadyNumbers().lineLimit(1)
            .accessibilityElement(children: .ignore).accessibilityLabel(words(value))
    }
}
