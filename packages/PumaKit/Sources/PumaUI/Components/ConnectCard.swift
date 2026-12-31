import AppKit
import PumaCore
import SwiftUI

/// What a card in Summaries and answers can do.
@MainActor public struct ConnectActions {
    let connect: () -> Void
    let cancel: () -> Void
    let disconnect: () -> Void
    let use: () -> Void
    let getTool: () -> Void
    let openPage: () -> Void
    /// What is on the clipboard. `isAsked`: the person pressed Paste.
    let paste: (String?, Bool) -> Void

    public init(connect: @escaping () -> Void, cancel: @escaping () -> Void, disconnect: @escaping () -> Void, use: @escaping () -> Void,
                getTool: @escaping () -> Void, openPage: @escaping () -> Void, paste: @escaping (String?, Bool) -> Void) {
        self.connect = connect
        self.cancel = cancel
        self.disconnect = disconnect
        self.use = use
        self.getTool = getTool
        self.openPage = openPage
        self.paste = paste
    }
}

/// One provider: its name in words, a neutral mark, where its sign-in stands and what can be done. Its height follows the step.
public struct ConnectCard: View {
    private let provider: Provider
    private let step: SignIn
    private let isChosen: Bool
    private let actions: ConnectActions
    /// What was on the clipboard when the wait for a code began: coming back reads only what was copied after it.
    @State private var seen = 0

    public init(_ provider: Provider, step: SignIn, isChosen: Bool, actions: ConnectActions) {
        self.provider = provider
        self.step = step
        self.isChosen = isChosen
        self.actions = actions
    }

    public var body: some View {
        let words = CardWords(provider, step, isChosen: isChosen)
        VStack(alignment: .leading, spacing: Space.m) {
            WriterCardTop(provider.name, symbol: "text.bubble", status: words.status, isTrouble: words.isTrouble, isGood: step.isSignedIn) {
                if step.isRunning { ProgressView().controlSize(.small) }
                if isChosen, step.isSignedIn { Text("In use").textStyle(.small, .soft) }
                ForEach(words.actions) { button($0) }
            }
            if let about = words.about { Text(about).textStyle(.detail, words.isTrouble ? .alarm : .soft).fixedSize(horizontal: false, vertical: true) }
            if case .waiting(let waiting) = step { WaitingSteps(provider: provider, waiting: waiting, actions: actions).arrives(.veil) }
        }
        .padding(Space.l).surface(.card, radius: Metrics.fieldRadius)
        .eases(with: words)
        .onChange(of: step.wantsCode, initial: true) { _, wantsCode in if wantsCode { seen = Clipboard.changes } }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            if step.wantsCode, let copied = Clipboard.copied(since: &seen) { actions.paste(copied, false) }
        }
    }

    @ViewBuilder private func button(_ action: CardWords.Action) -> some View {
        switch action {
        case .connect(let name): Button(name, action: actions.connect).buttonStyle(.filled(isMain: true))
        case .getTool(let name): Button(name, action: actions.getTool).buttonStyle(.filled(isMain: true))
        case .cancel: Button("Cancel", action: actions.cancel).buttonStyle(.filled())
        case .disconnect: Button("Disconnect", action: actions.disconnect).buttonStyle(.filled())
        case .use: Button("Use", action: actions.use).buttonStyle(.filled(isMain: true))
        }
    }
}

/// This Mac, beside the providers: Apple's model, which needs no sign-in.
public struct MacCard: View {
    private let isReady: Bool
    private let isChosen: Bool
    private let use: () -> Void

    public init(isReady: Bool, isChosen: Bool, use: @escaping () -> Void) {
        self.isReady = isReady
        self.isChosen = isChosen
        self.use = use
    }

    public var body: some View {
        WriterCardTop("This Mac", symbol: "laptopcomputer", status: isReady ? "Apple Intelligence: nothing leaves this Mac" : "Needs Apple Intelligence, which is off",
                      isTrouble: !isReady) {
            if isChosen { Text("In use").textStyle(.small, .soft) } else { Button("Use", action: use).buttonStyle(.filled(isMain: true)) }
        }
        .padding(Space.l).surface(.card, radius: Metrics.fieldRadius)
    }
}

/// What the person does on the provider's page: the steps, and the code to paste or to type there.
private struct WaitingSteps: View {
    let provider: Provider
    let waiting: SignIn.Waiting
    let actions: ConnectActions

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            ForEach(CardWords.steps(provider, waiting)) { Text($0.text).textStyle(.detail, .soft) }
            HStack(spacing: Space.s) {
                switch waiting {
                case .pasteCode:
                    Text("Waiting for the code…").textStyle(.body, .faint)
                    Spacer()
                    Button("Paste") { actions.paste(Clipboard.text, true) }.buttonStyle(.filled())
                case .enterCode(let code, _, _):
                    Text(code).textStyle(.heading).textSelection(.enabled)
                    CopyButton("Copy code") { code }
                    Spacer()
                }
                Button("Open \(provider.site)", action: actions.openPage).buttonStyle(.words())
            }
            .padding(.horizontal, Space.m).frame(minHeight: Metrics.iconBar).surface(.quiet, radius: Metrics.controlRadius)
        }
    }
}

/// The top of a card of a writer: a neutral mark, its name, where it stands, and its buttons.
public struct WriterCardTop<Buttons: View>: View {
    private let name: String
    private let symbol: String
    private let status: String
    private let isTrouble: Bool
    private let isGood: Bool
    private let buttons: Buttons

    public init(_ name: String, symbol: String, status: String, isTrouble: Bool = false, isGood: Bool = false, @ViewBuilder buttons: () -> Buttons) {
        self.name = name
        self.symbol = symbol
        self.status = status
        self.isTrouble = isTrouble
        self.isGood = isGood
        self.buttons = buttons()
    }

    public var body: some View {
        HStack(spacing: Space.m) {
            Image(systemName: symbol).font(Typeface.symbol(15)).edgeIcon(name).foregroundStyle(Palette.soft).frame(width: Metrics.glyph)
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(name).textStyle(.bodyStrong)
                Text(status).textStyle(.detail, isTrouble ? .alarm : isGood ? .ink : .soft)
            }
            Spacer()
            buttons
        }
    }
}
