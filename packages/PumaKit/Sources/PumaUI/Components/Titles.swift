import SwiftUI

/// The title of a page, of a sheet, or the name of the app.
public struct Title: View {
    public enum Kind { case page, sheet, app }
    private let text: Text
    private let kind: Kind

    public init(_ key: LocalizedStringKey, _ kind: Kind) {
        text = Text(key)
        self.kind = kind
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ words: S, _ kind: Kind) {
        text = Text(words)
        self.kind = kind
    }

    public var body: some View { text.textStyle(style) }

    private var style: TextStyle {
        switch kind {
        case .page: .pageTitle
        case .sheet: .sheetTitle
        case .app: .brand
        }
    }
}

/// Small capitals over a group, such as a day.
public struct SectionHeader: View {
    private let text: Text
    private let tone: Tone

    public init(_ key: LocalizedStringKey, tone: Tone = .soft) {
        text = Text(key)
        self.tone = tone
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ words: S, tone: Tone = .soft) {
        text = Text(words)
        self.tone = tone
    }

    public var body: some View { text.textStyle(.caps, tone) }
}
