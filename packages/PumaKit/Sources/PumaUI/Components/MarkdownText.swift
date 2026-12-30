import SwiftUI

/// Headings, bullets and bold: what a summary is made of.
public struct MarkdownText: View {
    public enum Size { case page, small }
    enum Line: Equatable { case heading(String), bullet(String, depth: Int), text(String) }
    private struct Row: Identifiable { let id: Int, line: Line }

    private let rows: [Row]
    private let size: Size
    private let tone: Tone

    public init(_ text: String, size: Size = .page, tone: Tone = .ink) {
        rows = Self.lines(of: text).enumerated().map { Row(id: $0, line: $1) }
        self.size = size
        self.tone = tone
    }

    static func lines(of text: String) -> [Line] {
        text.split(separator: "\n").map { raw in
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("#") { return .heading(String(line.drop { $0 == "#" || $0 == " " })) }
            if line.hasPrefix("- ") || line.hasPrefix("* ") { return .bullet(String(line.dropFirst(2)), depth: raw.prefix { $0 == " " }.count) }
            return .text(line)
        }
    }

    private var style: TextStyle { size == .page ? .reading : .detail }

    public var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            ForEach(rows) { row in
                switch row.line {
                case .heading(let text): Text(Self.inline(text)).textStyle(.readingTitle, tone).padding(.top, row.id == 0 ? 0 : Space.m)
                case .bullet(let text, let depth):
                    HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                        Text("•")
                        Text(Self.inline(text))
                    }
                    .textStyle(style, tone).padding(.leading, Space.s + CGFloat(depth) * Space.xs)
                case .text(let text): Text(Self.inline(text)).textStyle(style, tone)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled)
    }

    private static func inline(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text)
    }
}
