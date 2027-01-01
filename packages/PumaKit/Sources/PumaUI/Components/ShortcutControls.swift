import SwiftUI

/// The keys of a shortcut, each on a cap of its own.
public struct KeyCaps: View {
    private let caps: [String]

    public init(_ caps: [String]) { self.caps = caps }

    public var body: some View {
        HStack(spacing: Space.xs) {
            // lint:allow foreach-self-id each key of one shortcut is there once
            ForEach(caps, id: \.self) { cap in
                Text(cap).textStyle(.detailStrong).padding(.horizontal, Space.s).frame(minWidth: Metrics.tag, minHeight: Metrics.tag)
                    .background(Palette.side, in: .rect(cornerRadius: Metrics.rowRadius))
                    .overlay(RoundedRectangle(cornerRadius: Metrics.rowRadius).strokeBorder(Palette.edge))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// One shortcut in a field: its keys, a pencil to change it, and a bin when it may go. `keys` nil: an empty field.
/// While it listens, it asks for the keys.
public struct ShortcutField: View {
    private let keys: [String]?
    private let isListening: Bool
    private let edit: () -> Void
    private let remove: (() -> Void)?

    public init(keys: [String]?, isListening: Bool, edit: @escaping () -> Void, remove: (() -> Void)? = nil) {
        self.keys = keys
        self.isListening = isListening
        self.edit = edit
        self.remove = remove
    }

    public var body: some View {
        HStack(spacing: Space.xxs) {
            if isListening { Text("Press the keys, or Esc").textStyle(.body, .soft) }
            else if let keys { KeyCaps(keys) }
            else { Text("Click to add a shortcut").textStyle(.body, .faint) }
            Spacer(minLength: Space.s)
            IconButton(isListening ? "xmark" : "pencil", isListening ? "Stop listening" : "Edit shortcut", edge: .trailing, act: edit)
            if let remove, !isListening { IconButton("trash", "Remove shortcut", edge: .trailing, act: remove) }
        }
        .padding(.leading, Space.m).padding(.trailing, Space.edge).frame(width: Metrics.shortcutField, height: Metrics.iconBar)
        .background(Palette.card, in: .rect(cornerRadius: Metrics.fieldRadius))
        .overlay(RoundedRectangle(cornerRadius: Metrics.fieldRadius).strokeBorder(isListening ? Palette.focus : Palette.edge, lineWidth: isListening ? Metrics.focusLine : Metrics.hairline))
    }
}

/// A line that says, for a moment, that something was done, with a green tick.
public struct DoneNote: View {
    private let text: String

    public init(_ text: String) { self.text = text }

    public var body: some View {
        HStack(spacing: Space.s) {
            Image(systemName: "checkmark").font(Typeface.symbol(13)).edgeIcon("The tick of a note").foregroundStyle(Palette.hearing)
            Text(text).textStyle(.bodyStrong, .onGreen)
        }
        .padding(.horizontal, Space.l).frame(height: Metrics.bar)
        .background(Palette.tip, in: .rect(cornerRadius: Metrics.cardRadius))
        .overlay(RoundedRectangle(cornerRadius: Metrics.cardRadius).strokeBorder(Palette.tipEdge))
        .accessibilityElement(children: .combine)
    }
}
