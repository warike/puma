import PumaCore
import SwiftUI

/// An offer or a question, wherever it floats.
struct IslandCard: View {
    let app: AppModel
    let card: IslandModel.Card

    var body: some View {
        switch card {
        case .call(let call):
            CallCard(title: call.title, when: call.when, action: call.link == nil ? "Start Notetaker" : "Join and Take Notes") { app.accept(call) }
        case .stopped: StoppedCard(seconds: IslandModel.secondsToResume) { app.notetaker.resume() }
        case .question(let question):
            let words = Self.words(of: question)
            QuestionCard(title: words.title, about: words.about, no: words.no, yes: words.yes, tip: words.tip) { app.answer(question, isYes: $0) }
        case .microphone(let new):
            MicrophoneCard(title: "\(new.choice.name)\(new.choice.link == .bluetooth ? " (Bluetooth)" : "") detected", seconds: app.island.secondsToAnswer,
                           isHeld: app.island.isPointed, close: app.island.closeCard) { app.answer(new, isYes: $0) }
        }
    }

    private static func words(of question: IslandModel.Question) -> (title: String, about: String, no: String, yes: String, tip: String?) {
        switch question {
        case .keep: ("Started by mistake?", "Only a few words were captured.", "Discard", "Keep", nil)
        case .paste: ("Puma can't paste yet", "Your words are on the clipboard.", "Not now", "Turn on", "Opens Accessibility in System Settings")
        case .add(let code):
            ("Speaking \(Language.name(of: code))?", "Add it, so it is always written down right.", "Not now", "Add \(Language.name(of: code))", nil)
        }
    }
}
