import Foundation

/// How large the black shape is for what it shows. Widths grow with the camera area, so both wings always fit.
enum IslandLayout {
    private static let lettersInLine = 50

    /// `pointed`: the icon of the open row that the pointer is on.
    static func outline(wings: IslandModel.Wings, panel: IslandModel.Panel, pointed: Int, notch: Double) -> LiquidOutline {
        let island = Metrics.Island.self
        switch panel {
        case .none where wings == .rest: return outline(island.rest, past: notch)
        case .none: return outline(island.recording, past: notch)
        case .choices:
            let form = island.choices
            return LiquidOutline(width: max(form.width, notch + island.choicesPast), depth: form.depth, softness: form.softness, content: form.content,
                                 bump: island.choicesBump, bumpAt: LiquidRow.place(of: pointed, in: IslandModel.choices))
        case .hint: return outline(island.hint, past: notch)
        case .words(let text): return outline(island.words, deeper: island.lineDepth * lines(text))
        case .talk: return outline(island.talk)
        case .card(.call): return outline(island.callCard)
        case .card(.stopped): return outline(island.stoppedCard)
        case .card(.question): return outline(island.questionCard)
        case .card(.microphone): return outline(island.microphoneCard)
        case .toast: return outline(island.toastCard)
        }
    }

    /// `past`: the camera area, which the form is wider than. `deeper`: what it hangs lower.
    private static func outline(_ form: Metrics.Island.Form, past notch: Double = 0, deeper: Double = 0) -> LiquidOutline {
        LiquidOutline(width: notch + form.width, depth: form.depth + deeper, softness: form.softness, content: notch + form.content)
    }

    private static func lines(_ text: String) -> Double { Double((text.count + lettersInLine - 1) / lettersInLine) }
}
