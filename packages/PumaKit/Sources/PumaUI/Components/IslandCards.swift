import SwiftUI

/// "Meeting detected", or the meeting that is about to start.
public struct CallCard: View {
    private let title: String
    private let when: String
    private let action: String
    private let accept: () -> Void

    /// `action`: the name of the button that accepts.
    public init(title: String, when: String, action: String, accept: @escaping () -> Void) {
        self.title = title
        self.when = when
        self.action = action
        self.accept = accept
    }

    public var body: some View {
        HStack(spacing: Space.m) {
            CallMark()
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(title).textStyle(.strong, .island).lineLimit(1)
                Text(when).textStyle(.detail, .islandSoft)
            }
            Spacer(minLength: 0)
            IslandAction(action, isMain: true, act: accept)
        }
        .padding(.horizontal, Space.l)
    }
}

/// "Notetaker stopped", with the time left to change your mind.
public struct StoppedCard: View {
    private let seconds: Double
    private let resume: () -> Void

    public init(seconds: Double, resume: @escaping () -> Void) {
        self.seconds = seconds
        self.resume = resume
    }

    public var body: some View {
        VStack(spacing: Space.s) {
            HStack {
                Text("Notetaker stopped").textStyle(.strong, .island)
                Spacer()
                IslandAction("Resume", act: resume)
            }
            TimeLeft(seconds: seconds)
        }
        .padding(.horizontal, Space.xl)
    }
}

/// A question with two answers.
public struct QuestionCard: View {
    private let title: String
    private let about: String
    private let no: String
    private let yes: String
    private let answer: (_ isYes: Bool) -> Void

    public init(title: String, about: String, no: String, yes: String, answer: @escaping (_ isYes: Bool) -> Void) {
        self.title = title
        self.about = about
        self.no = no
        self.yes = yes
        self.answer = answer
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(title).textStyle(.strong, .island)
            Text(about).textStyle(.detail, .islandSoft)
            Spacer(minLength: 0)
            HStack(spacing: Space.s) {
                Spacer()
                IslandAction(no) { answer(false) }
                IslandAction(yes, isMain: true) { answer(true) }
            }
        }
        .padding(.horizontal, Space.l).padding(.top, Space.xs).padding(.bottom, Space.l)
    }
}

/// What is being said, light on the black: "Listening…" until the first words.
public struct IslandTalkPane<Talk: View>: View {
    private let isListening: Bool
    private let talk: () -> Talk

    /// `talk` is made only once there are words.
    public init(isListening: Bool, @ViewBuilder talk: @escaping () -> Talk) {
        self.isListening = isListening
        self.talk = talk
    }

    public var body: some View {
        Group {
            if isListening { Text("Listening…").textStyle(.live, .islandSoft).frame(maxHeight: .infinity) }
            else { talk().padding(.leading, Space.l) }
        }
        .environment(\.colorScheme, .dark)
    }
}
