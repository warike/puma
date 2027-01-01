import Foundation
import PumaCore

/// How large the parts at the side are, and where they take a click. Points are measured from the edge of the window that
/// is at the side of the screen, and from its middle, down.
enum SideLayout {
    static func size(of card: IslandModel.Card) -> CGSize {
        switch card {
        case .call: Metrics.Side.callCard
        case .stopped: Metrics.Side.stoppedCard
        case .question: Metrics.Side.questionCard
        case .microphone: Metrics.Side.microphoneCard
        }
    }

    static func size(of toast: Toast) -> CGSize { toast.line == nil ? Metrics.Side.callCard : Metrics.Side.toastCard }

    /// The pill, or the card in its place, and what is being said beside it. Labels let a click through.
    static func areas(wings: IslandModel.Wings, panel: IslandModel.Panel) -> [CGRect] {
        if case .card(let card) = panel { return [area(size(of: card), from: Metrics.Side.margin)] }
        if case .toast(let toast) = panel, wings == .none { return [area(size(of: toast), from: Metrics.Side.margin)] }
        let pill = area(pill(wings: wings, panel: panel), from: Metrics.Side.margin)
        switch panel {
        case .talk: return [pill, area(Metrics.Side.talk, from: pill.maxX + Metrics.Side.gap)]
        case .toast(let toast): return [pill, area(size(of: toast), from: pill.maxX + Metrics.Side.gap)]
        default: return [pill]
        }
    }

    private static func pill(wings: IslandModel.Wings, panel: IslandModel.Panel) -> CGSize {
        let side = Metrics.Side.self
        switch wings {
        case .none, .rest: return panel == .choices ? CGSize(width: side.width, height: side.microphone + 2 * (side.width + side.gap)) : side.rest
        case .dictating, .working: return CGSize(width: side.width, height: side.recording)
        case .noting: return CGSize(width: side.width, height: side.noting + side.gap + side.width)
        }
    }

    private static func area(_ size: CGSize, from edge: CGFloat) -> CGRect { CGRect(x: edge, y: -size.height / 2, width: size.width, height: size.height) }
}
