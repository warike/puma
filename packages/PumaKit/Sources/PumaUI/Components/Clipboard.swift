import AppKit
import SwiftUI

@MainActor public enum Clipboard {
    /// A test has one of its own, so it leaves the person's alone.
    static var board = NSPasteboard.general

    public static func copy(_ text: String) {
        board.clearContents()
        board.setString(text, forType: .string)
    }

    /// Read only while a sign-in waits for a code the person copied.
    public static var text: String? { board.string(forType: .string) }

    /// How many times anything was copied: a mark to read only what comes after it.
    static var changes: Int { board.changeCount }

    /// What was copied after the mark `seen`, which then moves on; nil: nothing new. What was there before is never read, and
    /// nothing is read twice.
    static func copied(since seen: inout Int, on board: NSPasteboard = board) -> String? {
        guard board.changeCount != seen else { return nil }
        seen = board.changeCount
        return board.string(forType: .string)
    }
}

/// Copies, and shows for a moment that it did.
public struct CopyButton: View {
    private let name: String
    private let edge: HorizontalAlignment
    private let text: () -> String
    @State private var copied = 0
    @State private var showsCheck = false

    public init(_ name: String, edge: HorizontalAlignment = .center, text: @escaping () -> String) {
        self.name = name
        self.edge = edge
        self.text = text
    }

    public var body: some View {
        IconButton(showsCheck ? "checkmark" : "square.on.square", showsCheck ? "Copied" : name, edge: edge) {
            Clipboard.copy(text())
            copied += 1
        }
        .task(id: copied) {
            showsCheck = copied > 0
            try? await Task.sleep(for: .seconds(1.2))
            showsCheck = false
        }
    }
}
