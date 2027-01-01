import PumaCore
import SwiftUI

/// "Ask anything": a field, and the arrow that sends it. The arrow stays grey, and Return sends nothing, until a question is
/// typed and there is something to read. Under the pointer the bar lifts; clicked into, it shows a ring.
public struct AskBar: View {
    private let hint: String
    private let canAsk: Bool
    private let ask: (String) -> Void
    @State private var text = ""
    @State private var isPointed = false
    @FocusState private var isTyping: Bool
    @Environment(\.accessibilityReduceMotion) private var isStill
    @Environment(\.appearsActive) private var isInFront

    /// `canAsk`: there is something to read.
    public init(hint: String, canAsk: Bool, ask: @escaping (String) -> Void) {
        self.hint = hint
        self.canAsk = canAsk
        self.ask = ask
    }

    /// What is sent: the typed words without the room around them; nothing while there are none or nothing to read.
    static func question(_ typed: String, canAsk: Bool) -> String? {
        let question = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        return canAsk && !question.isEmpty ? question : nil
    }

    /// The ring only in the window in front, as macOS draws its own: a window behind keeps the field it last typed in.
    private var look: Surface { isTyping && isInFront ? .typedBar : isPointed ? .pointedBar : .bar }

    public var body: some View {
        HStack(spacing: Space.s) {
            TextField(hint, text: $text, prompt: Text(hint).foregroundStyle(Palette.faint)).textFieldStyle(.plain).font(Typeface.row).lineLimit(1)
                .focused($isTyping).onSubmit(send)
            RoundButton("arrow.up", "Ask", isMain: true, act: send).disabled(Self.question(text, canAsk: canAsk) == nil)
        }
        .padding(.leading, Space.l).padding(.trailing, Space.s).frame(height: Metrics.bar).surface(look, radius: Metrics.bar / 2)
        .animation(Motion.fade(isStill: isStill), value: look).onPoint { isPointed = $0 }.standsUnderToasts()
    }

    private func send() {
        guard let question = Self.question(text, canAsk: canAsk) else { return }
        ask(question)
        text = ""
    }
}

/// The answer to a question, over the bar it was asked in.
public struct AnswerCard<Choice: View>: View {
    private let question: String
    private let answer: String
    private let trouble: String?
    private let isBusy: Bool
    private let close: () -> Void
    private let choice: Choice

    /// `choice`: what is shown when nobody may answer yet.
    public init(question: String, answer: String, trouble: String?, isBusy: Bool, close: @escaping () -> Void, @ViewBuilder choice: () -> Choice) {
        self.question = question
        self.answer = answer
        self.trouble = trouble
        self.isBusy = isBusy
        self.close = close
        self.choice = choice()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(alignment: .top) {
                Text(question).textStyle(.strong).padding(.top, Space.xs)
                Spacer()
                if !isBusy, !answer.isEmpty { CopyButton("Copy answer", edge: .trailing) { answer } }
                IconButton("xmark", "Close", edge: .trailing, act: close)
            }
            if let trouble { Text(trouble).textStyle(.body, .alarm) }
            else if !answer.isEmpty { ScrollView { MarkdownText(answer) }.frame(maxHeight: Metrics.answer).fixedSize(horizontal: false, vertical: true) }
            else if isBusy { Text("Reading…").textStyle(.row, .soft).shimmer() }
            else { choice }
        }
        .padding(Space.l).surface(.floating, radius: Metrics.pageRadius).standsUnderToasts()
    }
}

/// Who may read the words of a meeting. Asked once, in the app; changed in Settings. Each choice says what is sent before it
/// is made; one that is not connected yet is connected first.
public struct WriterChoice: View {
    private let isReady: (Writer) -> Bool
    private let choose: (Writer?) -> Void

    public init(isReady: @escaping (Writer) -> Bool, choose: @escaping (Writer?) -> Void) {
        self.isReady = isReady
        self.choose = choose
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text("Who writes summaries and answers?").textStyle(.prompt).padding(.bottom, Space.xs)
            ForEach(Provider.allCases) { provider in
                option(provider.name, "\(provider.sent).\(isReady(provider.writer) ? "" : " You connect it first.")", provider.writer)
            }
            option("This Mac", isReady(.mac) ? "Private. Nothing leaves this Mac." : "Private. Needs Apple Intelligence, which is off: turn it on in System Settings.", .mac)
            Button("No summaries") { choose(nil) }.buttonStyle(.words()).textStyle(.body, .soft).padding(.top, Space.xs)
        }
    }

    private func option(_ title: String, _ about: String, _ writer: Writer) -> some View {
        Button { choose(writer) } label: {
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(title).textStyle(.strong)
                Text(about).textStyle(.detail, .soft).multilineTextAlignment(.leading)
            }
            .padding(.vertical, Space.m)
        }
        .buttonStyle(.row()).surface(.card, radius: Metrics.fieldRadius)
    }
}
