#if os(macOS)
import AppKit
#else
import UIKit
#endif
import PumaCore
import SwiftUI

/// What a card in Agents can do.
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

/// One provider: its name in words, a neutral mark, where its sign-in stands and what can be done.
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
        WriterCard(provider.name, symbol: "text.bubble", status: words.status, sign: words.sign, isTrouble: words.isTrouble) {
            if step.isRunning, !step.isWaiting { ProgressView().controlSize(.small) }
            ForEach(words.actions) { button($0) }
        }
        .eases(with: words)
        .onChange(of: step.wantsCode, initial: true) { _, wantsCode in if wantsCode { seen = Clipboard.changes } }
        .onReceive(NotificationCenter.default.publisher(for: becameActive)) { _ in
            if step.wantsCode, let copied = Clipboard.copied(since: &seen) { actions.paste(copied, false) }
        }
    }

    @ViewBuilder private func button(_ action: CardWords.Action) -> some View {
        switch action {
        case .connect(let name): Button(name, action: actions.connect).buttonStyle(.filled(isMain: true))
        case .getTool(let name): Button(name, action: actions.getTool).buttonStyle(.filled(isMain: true))
        case .copyCode(let code): CopyButton("Copy code", edge: .trailing) { code }
        case .paste: Button("Paste") { actions.paste(Clipboard.text, true) }.buttonStyle(.filled(isMain: true))
        case .openPage: IconButton("arrow.up.right", "Open page", edge: .trailing, act: actions.openPage)
        case .cancel: IconButton("xmark", "Cancel", edge: .trailing, act: actions.cancel)
        case .disconnect: IconButton("rectangle.portrait.and.arrow.right", "Disconnect", edge: .trailing, act: actions.disconnect)
        case .use: Button("Use", action: actions.use).buttonStyle(.filled(isMain: true))
        }
    }
}

/// An offer to connect something, on one line: its tile, what it is and why, and its button. The Mac's card of meetings
/// and the phone's folded calendar card both show it.
public struct ConnectOffer: View {
    private let title: String
    private let about: String
    private let action: String
    private let act: () -> Void

    public init(_ title: String, about: String = "", action: String, act: @escaping () -> Void) {
        self.title = title
        self.about = about
        self.action = action
        self.act = act
    }

    public var body: some View {
        SpreadRow(spacing: Space.m) {
            RowIcon("calendar", look: .calendar)
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(title).textStyle(.row)
                if !about.isEmpty { Text(about).textStyle(.detail, .soft) }
            }
        } trailing: {
            Button(action, action: act).buttonStyle(.filled(isMain: true))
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
        WriterCard("This Mac", symbol: "laptopcomputer", status: isReady ? "Apple Intelligence: nothing leaves this Mac" : "Needs Apple Intelligence, which is off",
                   sign: !isReady ? nil : isChosen ? .inUse : .about, isTrouble: !isReady) {
            if !isChosen || !isReady { Button(isChosen ? "Turn on" : "Use", action: use).buttonStyle(.filled(isMain: true)) }
        }
    }
}

/// The card of a writer: a neutral mark, its name, where it stands, and its buttons. Every one is equally high, whatever it
/// says.
private struct WriterCard<Buttons: View>: View {
    private let name: String
    private let symbol: String
    private let status: String
    private let sign: CardWords.Sign?
    private let isTrouble: Bool
    private let buttons: Buttons

    init(_ name: String, symbol: String, status: String, sign: CardWords.Sign?, isTrouble: Bool = false, @ViewBuilder buttons: () -> Buttons) {
        self.name = name
        self.symbol = symbol
        self.status = status
        self.sign = sign
        self.isTrouble = isTrouble
        self.buttons = buttons()
    }

    var body: some View {
        HStack(spacing: Space.m) {
            Image(systemName: symbol).font(Typeface.symbol(15)).edgeIcon(name).foregroundStyle(Palette.soft).frame(width: Metrics.glyph)
            VStack(alignment: .leading, spacing: Space.xxs) {
                HStack(spacing: Space.s) {
                    Text(name).textStyle(.bodyStrong)
                    if let sign { SignMark(sign: sign, words: status) }
                }
                if sign == nil { Text(status).textStyle(.detail, isTrouble ? .alarm : .soft).lineLimit(1).textSelection(.enabled).help(status) }
            }
            Spacer(minLength: 0)
            HStack(spacing: Space.s) { buttons }.fixedSize()
        }
        .padding(.horizontal, Space.l).frame(height: Metrics.writerCard).surface(.card, radius: Metrics.fieldRadius)
    }
}

/// Where a writer stands, in one sign beside its name. Its words come up under the pointer.
private struct SignMark: View {
    let sign: CardWords.Sign
    let words: String

    private var symbol: String {
        switch sign {
        case .about: "info.circle"
        case .connected: "checkmark.circle"
        case .inUse: "checkmark.circle.fill"
        }
    }

    private var colour: Color {
        switch sign {
        case .about, .connected: Palette.soft
        case .inUse: Palette.toggle
        }
    }

    var body: some View { Image(systemName: symbol).font(Typeface.symbol(13)).edgeIcon(words).foregroundStyle(colour).tip(words, edge: .leading) }
}

/// The app came to the front again.
@MainActor private var becameActive: Notification.Name {
    #if os(macOS)
    NSApplication.didBecomeActiveNotification
    #else
    UIApplication.didBecomeActiveNotification
    #endif
}
