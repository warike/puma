import PumaCore
import SwiftUI

/// An offer or a question, wherever it floats.
struct IslandCard: View {
    let app: AppModel
    let card: IslandModel.Card

    var body: some View {
        switch card {
        case .call(let call): CallCard(call: call) { app.accept(call) }
        case .stopped: StoppedCard { app.notetaker.resume() }
        case .question(let question): QuestionCard(question: question) { app.answer(question, isYes: $0) }
        }
    }
}

/// What is being said, while the notetaker runs and the note itself is not open.
struct IslandTalk: View {
    let app: AppModel

    var body: some View {
        Group {
            if app.meeting.turns.isEmpty { Text("Listening…").textStyle(.live, .islandSoft).frame(maxHeight: .infinity) }
            else { Conversation(app.meeting.turns, voices: app.meeting.voices).padding(.leading, Space.l) }
        }
        .environment(\.colorScheme, .dark)
    }
}

/// "Meeting detected", or the meeting that is about to start.
private struct CallCard: View {
    let call: IslandModel.CallOffer
    let accept: () -> Void

    var body: some View {
        HStack(spacing: Space.m) {
            CallMark()
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(call.title).textStyle(.strong, .island).lineLimit(1)
                Text(call.when).textStyle(.detail, .islandSoft)
            }
            Spacer(minLength: 0)
            IslandAction(call.link == nil ? "Start Notetaker" : "Join and Take Notes", isMain: true, act: accept)
        }
        .padding(.horizontal, Space.l)
    }
}

/// "Notetaker stopped", with the time left to change your mind.
private struct StoppedCard: View {
    let resume: () -> Void

    var body: some View {
        VStack(spacing: Space.s) {
            HStack {
                Text("Notetaker stopped").textStyle(.strong, .island)
                Spacer()
                IslandAction("Resume", act: resume)
            }
            TimeLeft(seconds: IslandModel.secondsToResume)
        }
        .padding(.horizontal, Space.xl)
    }
}

private struct QuestionCard: View {
    let question: IslandModel.Question
    let answer: (_ isYes: Bool) -> Void

    private var words: (title: String, about: String, no: String, yes: String) {
        switch question {
        case .keep: ("Started by mistake?", "Only a few words were captured.", "Discard", "Keep")
        case .add(let code):
            ("Speaking \(Language.name(of: code))?", "Add it, so it is always written down right.", "Not now", "Add \(Language.name(of: code))")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(words.title).textStyle(.strong, .island)
            Text(words.about).textStyle(.detail, .islandSoft)
            Spacer(minLength: 0)
            HStack(spacing: Space.s) {
                Spacer()
                IslandAction(words.no) { answer(false) }
                IslandAction(words.yes, isMain: true) { answer(true) }
            }
        }
        .padding(.horizontal, Space.l).padding(.top, Space.xs).padding(.bottom, Space.l)
    }
}
