import SwiftUI

/// The answer to what was asked, wherever it was asked.
struct TalkAnswer: View {
    let app: AppModel
    let talk: TalkModel

    var body: some View {
        if let asked = talk.asked {
            AnswerCard(question: asked, answer: talk.answer, trouble: talk.trouble, isBusy: talk.isBusy, close: talk.close) {
                WriterChoice(isMacReady: app.isReady(.mac)) { app.choose($0) }
            }
            .arrives(.veil)
        }
    }
}
